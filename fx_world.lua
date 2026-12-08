-- Reef Reaper -- the world as drawn: the camera pull-back, the water's
-- filter over the playfield (shockwaves, the colour split, caustics),
-- swimming and the motes, the rescue window, the tide's current, the dark
-- and the lights, the clouds, the creature's own fade and marker, the
-- chitin pips, and the world, the giant's shadow, the gape and the playfield
-- composed. Split from main.lua (2026-12-05); its functions fill app.fx.

local app = require("app")
local Effects = require("effects")
local Boss = require("boss")
local Game = require("game")
local Traits = require("traits")
local Waves = require("waves")
local Sprites = require("sprites")
local Clarity = require("clarity")
local Util = require("util")
local Enemies = require("fx_enemies")
local Shots = require("fx_shots")
local Player = require("fx_player")
local Hud = require("ui_hud")
local VIEW_W, VIEW_H, HUD_H, FOOT_H, BG, VOID = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H, app.BG, app.VOID
local IVORY, MINT, CORAL, AMBER, VIOLET, now = app.IVORY, app.MINT, app.CORAL, app.AMBER, app.VIOLET, app.now
local fx, ui, fonts, prompts = app.fx, app.ui, app.fonts, app.prompts
local lcg = Util.lcg
local GORE = Effects.GORE
local drawTelegraphs, drawShadows, drawAliens = Enemies.drawTelegraphs, Enemies.drawShadows, Enemies.drawAliens
local poolHash, drawBullets = Shots.poolHash, Shots.drawBullets
local drawPickups, drawGhosts, drawJaw = Player.drawPickups, Player.drawGhosts, Player.drawJaw
local drawPlayer = Player.drawPlayer
local drawToast = Hud.drawToast

-- The camera pull-back (Stage B). The simulation's world grows at each molt
-- (game.world.scale); the world is drawn into a canvas at its full size and
-- shrunk onto the screen by fx.viewScale, which glides toward the world's scale,
-- anchored at the bottom centre. Linear filtering keeps the shrunk pixel art
-- from shimmering. At scale 1 the world is drawn straight to the screen.

-- The water's filter over the whole playfield (the user's playtest notes,
-- 2026-11-29: "add shaders, filters and other effects to everything on
-- screen"): the water, the world, its motes and flashes render into a
-- window-sized canvas (love.draw), drawn back through this shader; the HUD,
-- footer and menus stay crisp above it.
-- - shockwaves: a big impact (a boss part or boss falling, the Jaw, a shell
--   breaking, a level-up, a death) sends a ring through the water that
--   bends what is behind it, its edge split into colour;
-- - a colour split from the screen's edges as the shake (trauma) runs high;
-- - caustics: faint filaments of light drifting over everything in the
--   water, worked out per art pixel so they stay pixel art.
-- Reduced motion turns all three off.
fx.WORLD_SHADER = [[
uniform vec2 res;
uniform float unit;
uniform vec2 cell;
uniform float time;
uniform float aberr;
uniform float caustic;
uniform vec4 shocks[6];
uniform vec4 view;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 off = vec2(0.0);
    float edge = 0.0;
    for (int i = 0; i < 6; i++) {
        vec4 s = shocks[i];
        if (s.w > 0.0) {
            vec2 d = (uv - s.xy) * res;
            float r = length(d);
            float ring = s.z * 640.0 * unit;
            float b = (r - ring) / (22.0 * unit);
            float fade = 1.0 - clamp(s.z / 0.65, 0.0, 1.0);
            float amp = s.w * exp(-b * b) * fade;
            off += (d / max(r, 1.0)) * amp * 10.0 * unit / res;
            edge += amp;
        }
    }
    vec2 u = uv - off;
    vec2 mid = (view.xy + view.zw * 0.5) / res;
    vec2 split = (uv - mid) * aberr / res + off * 0.6 * min(edge, 1.0);
    vec4 c = Texel(tex, u);
    if (aberr > 0.0 || edge > 0.01) {
        c.r = Texel(tex, u + split).r;
        c.b = Texel(tex, u - split).b;
    }
    if (caustic > 0.0) {
        // A web of light: bright where two warped waves cancel, brightest
        // near the surface, fading with depth.
        vec2 q = floor((uv * res - view.xy) / (3.0 * cell));
        vec2 p = q * 0.07;
        float w1 = sin(p.x + time * 0.7 + sin(p.y * 1.3 + time * 0.5));
        float w2 = sin(p.y * 1.1 - time * 0.6 + sin(p.x * 0.9 - time * 0.4));
        float ridge = 1.0 - abs(w1 + w2) * 0.5;
        float lit = floor(smoothstep(0.86, 0.98, ridge) * 2.0) / 2.0;
        float depth = clamp((uv.y * res.y - view.y) / view.w, 0.0, 1.0);
        c.rgb += lit * caustic * (0.15 + pow(1.0 - depth, 1.5)) * c.a * vec3(0.55, 0.9, 1.0);
    }
    return c * color;
}
]]
fx.shocks = {}
fx.SHOCK = { bossdead = 1, bosspart = 0.7, gameover = 0.9, jaw = 0.5, shieldbreak = 0.45, levelup = 0.4, bossslam = 0.6,
    gape = 1, mineburst = 0.25, riftstrike = 0.35, moltpick = 0.8 }
fx.SHOCK_LIFE = 0.65
function fx.shock(x, y, k)
    if app.settings.reducedMotion or not (x and y) then return end
    if fx.toView and app.game then x, y = fx.toView(x, y) end
    fx.shocks[#fx.shocks + 1] = { x = x, y = y, t0 = now(), k = k }
    while #fx.shocks > 6 do table.remove(fx.shocks, 1) end
end
-- The filter's canvas: love.draw draws the playfield into it, then back
-- through the shader. Off (drawn straight) with reduced motion, as all its
-- effects are, or without shaders.
-- How the 1280 x 720 view (16:9) fits a w x h window: the x scale, the x and y
-- offsets, the y scale (the same scale: Util.fit). Windowed or fullscreen the
-- picture keeps its shape, with bars in VOID (the window's background) at the
-- sides or top and bottom (the owner, 2026-12-05, the Steam Deck's 16:10 and
-- an ultrawide: bars, not a stretch; this reverses 2026-11-30's "stretch to
-- fill the screen"). The y scale stays a return value for the callers that
-- read it.
function fx.letterbox(w, h)
    w, h = w or love.graphics.getWidth(), h or love.graphics.getHeight()
    local scale, offX, offY = Util.fit(w, h, VIEW_W, VIEW_H)
    return scale, offX, offY, scale
end

function fx.screenBegin()
    if app.settings.reducedMotion or not fx.screenShader() then return false end
    local w, h = love.graphics.getDimensions()
    if not fx.screenCanvas or fx.screenCanvas:getWidth() ~= w or fx.screenCanvas:getHeight() ~= h then
        fx.screenCanvas = love.graphics.newCanvas(w, h)
    end
    fx.screenPrev = love.graphics.getCanvas()
    love.graphics.setCanvas(fx.screenCanvas)
    love.graphics.clear(0, 0, 0, 1)
    return true
end
function fx.screenEnd(caustics)
    love.graphics.setCanvas(fx.screenPrev)
    local sh = fx.screenShader()
    local t = now()
    for i = #fx.shocks, 1, -1 do
        if t - fx.shocks[i].t0 > fx.SHOCK_LIFE then table.remove(fx.shocks, i) end
    end
    local w, h = fx.screenCanvas:getDimensions()
    local scale, offX, offY, scaleY = fx.letterbox(w, h)       -- (stretched in fullscreen)
    local list = {}
    for i = 1, 6 do
        local S = fx.shocks[i]
        list[i] = S and { (offX + S.x * scale) / w, (offY + S.y * scaleY) / h, t - S.t0, S.k } or { 0, 0, 0, 0 }
    end
    sh:send("shocks", unpack(list))
    sh:send("res", { w, h })
    sh:send("view", { offX, offY, VIEW_W * scale, VIEW_H * scaleY })
    sh:send("unit", scaleY)
    sh:send("cell", { scale, scaleY })                       -- an art pixel's screen size, each way
    sh:send("time", t)
    sh:send("aberr", 3.5 * scale * fx.trauma * fx.trauma)
    sh:send("caustic", caustics and 0.07 or 0)
    love.graphics.push()
    love.graphics.origin()
    love.graphics.setShader(sh)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(fx.screenCanvas, 0, 0)
    love.graphics.setShader()
    love.graphics.pop()
end
function fx.screenShader()
    local sh = fx.worldShader
    if sh == nil then
        local ok, made = pcall(love.graphics.newShader, fx.WORLD_SHADER)
        fx.worldShader = ok and made or false
        if not ok then print("world shader: " .. tostring(made)) end
        sh = fx.worldShader
    end
    return sh or nil
end

-- Swimming in water (presentation only; the simulation never reads it).
-- A swimmer's state: its smoothed velocity, its lean into sideways motion,
-- and a phase so idle fish bob out of step with each other.
function fx.swimOf(e, x, y)
    local st = fx.swim[e]
    if not st then
        st = { x = x, y = y, vx = 0, vy = 0, lean = 0, phase = love.math.random() * 6.2831853 }
        fx.swim[e] = st
    end
    return st
end

function fx.stepSwim(st, x, y, dt, leanMax, speedRef)
    -- A jump (a wave spawning, a molt moving everything) is not swimming.
    if math.abs(x - st.x) > 80 or math.abs(y - st.y) > 80 then
        st.x, st.y = x, y
        return
    end
    local k = math.min(1, dt * 8)
    st.vx = st.vx + ((x - st.x) / dt - st.vx) * k
    st.vy = st.vy + ((y - st.y) / dt - st.vy) * k
    st.x, st.y = x, y
    local target = math.max(-1, math.min(1, st.vx / speedRef)) * leanMax
    st.lean = st.lean + (target - st.lean) * math.min(1, dt * 7)
end

fx.levelGlow = 0          -- 1 at a level-up, fading: the body ripples and lights up
fx.levelTexts = {}        -- the "+1 LVL" texts drifting off: { wx, wy, t0, n }
fx.LEVEL_TEXT_TIME = 1.3

function fx.updateSwim(dt)
    if not app.game or dt <= 0 then return end
    local p = app.game.player
    if p and p.w then
        local x, y = p.x + p.w / 2, p.y + p.h / 2
        local st = fx.swimOf(p, x, y)
        fx.stepSwim(st, x, y, dt, 0.42, 520)
        local rig = fx.rigFor(app.playerArt(app.game), x, y)
        if rig then
            fx.stepRig(rig, st, x, y, dt)
            -- The wake: bubbles shed from the tail tip while it swims (the
            -- art's wake specks, bent past the tail, read as a torn-off piece).
            fx.wakeT = (fx.wakeT or 0) + dt * math.min(1, (rig.speed or 0) / 300)
            if (rig.speed or 0) > 60 and fx.wakeT > 0.05 and app.game.mode ~= "title" then
                fx.wakeT = 0
                local e = app.sprites.entities[rig.art]
                local tx, ty = fx.rigPoint(rig, e.ax, e.h - 2, false)
                Effects.spawn(tx, ty, 1, IVORY, 30, 2 + love.math.random(0, 2), -45, "bubble")
            end
        end
        -- Parallax follows the creature's place on screen, eased.
        local sx, sy = fx.toScreen(app.game, x, y)
        local tx, ty = sx - VIEW_W / 2, sy - VIEW_H * 0.72
        if app.settings.reducedMotion or app.game.mode == "title" then tx, ty = 0, 0 end
        local e = math.min(1, dt * 3)
        fx.parX = fx.parX + (tx - fx.parX) * e
        fx.parY = fx.parY + (ty - fx.parY) * e
    end
    local aliens = app.game.aliens
    for i = 1, #(aliens or {}) do
        local a = aliens[i]
        fx.stepSwim(fx.swimOf(a, a.cx, a.cy), a.cx, a.cy, dt, 0.3, 240)
        if a.venom and love.math.random() < dt * 6 then
            Effects.spawn(a.cx + (love.math.random() - 0.5) * 16, a.cy, 1, fx.ACID, 20, 2, 70, "speck")
        end
    end
    local boss = app.game.boss
    for _, part in ipairs((boss and boss.list) or {}) do
        if part.venom and not part.dead and love.math.random() < dt * 3 * (part.venomStacks or 1) then
            local px, py, pw, ph = Boss.box(boss, part)
            Effects.spawn(px + love.math.random() * pw, py + ph * 0.8, 1, fx.ACID, 20, 2, 70, "speck")
        end
    end
end

-- A swimmer's hover and lean: (bob px, rotation). Idle fish bob and sway;
-- everything leans into sideways motion. Reduced motion keeps only the lean.
function fx.pose(e, t, bobAmp)
    local st = fx.swim[e]
    if not st then return 0, 0 end
    if app.settings.reducedMotion then return 0, st.lean end
    return (bobAmp or 2.5) * math.sin(t * 2.3 + st.phase), st.lean + 0.05 * math.sin(t * 1.7 + st.phase)
end

-- Near-camera motes: a few large, faint flecks drifting past the lens. They
-- shift against the creature's movement, the opposite way to the far water,
-- which is what makes the depth read.
function fx.buildMotes()
    local rnd = lcg(7741)
    for i = 1, 14 do
        fx.motes[i] = { x = rnd() * VIEW_W, y = rnd() * VIEW_H, size = 4 + math.floor(rnd() * 3) * 3,
            speed = 6 + rnd() * 10, sway = 4 + rnd() * 8, phase = rnd() * 6.2831853,
            a = 0.04 + rnd() * 0.06, glow = rnd() < 0.35 }
    end
end

function fx.updateMotes(dt)
    local t = now()
    for _, m in ipairs(fx.motes) do
        m.y = m.y - m.speed * dt
        m.x = m.x + math.sin(t * 0.4 + m.phase) * m.sway * dt
        if m.y < -20 then m.y = m.y + VIEW_H + 40 end
        if m.x < -20 then m.x = m.x + VIEW_W + 40 elseif m.x > VIEW_W + 20 then m.x = m.x - VIEW_W - 40 end
    end
end

function fx.drawMotes()
    local ox, oy = -fx.parX * 0.09, -fx.parY * 0.09
    -- Soft, round glints of light, like specks out of focus close to the lens.
    for _, m in ipairs(fx.motes) do
        local c = m.glow and MINT or IVORY
        local x, y = math.floor(m.x + ox), math.floor(m.y + oy)
        love.graphics.setColor(c[1], c[2], c[3], m.a * 0.45)
        love.graphics.circle("fill", x, y, m.size, 16)
        love.graphics.setColor(c[1], c[2], c[3], m.a * 0.8)
        love.graphics.circle("fill", x, y, m.size * 0.5, 12)
    end
end

-- The rescue window: coral tint, a shrinking timer ring and a key prompt.
local function cameraActive(state)
    return (state.world and state.world.scale > 1) or fx.viewScale > 1.0005
end

-- Where the world canvas sits on screen: shrunk by fx.viewScale around the
-- bottom centre.
local function cameraOrigin(state)
    local W = state.world
    return VIEW_W / 2 - W.w / 2 / fx.viewScale, VIEW_H - W.h / fx.viewScale
end

-- A world point on screen.
local function toScreen(state, x, y)
    if not cameraActive(state) then return x, y end
    local ox, oy = cameraOrigin(state)
    return ox + x / fx.viewScale, oy + y / fx.viewScale
end

-- Eaten meat: a morsel flies from the bite into the growth bar.
fx.toScreen = toScreen            -- for code defined above this point (fx.updateSwim)

fx.drawMorsels = function(state)
    for _, mo in ipairs(fx.morsels) do
        local sx, sy = toScreen(state, mo.wx, mo.wy)
        local k = mo.t / fx.MORSEL_TIME
        local e = k * k                                     -- ease in: it snaps into the bar
        local x = sx + (fx.hudBarX - sx) * e
        local y = sy + (fx.hudBarY - sy) * e
        local size = (mo.feast and 9 or 6) - 3 * k          -- a feast's morsels: bigger, amber
        local c = mo.feast and AMBER or GORE.blood
        love.graphics.setColor(c[1], c[2], c[3], 1)
        love.graphics.rectangle("fill", x - size / 2, y - size / 2, size, size)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
        love.graphics.rectangle("fill", x - size / 2, y - size / 2, size / 2, size / 2)
    end
end

local function drawRescue(state)
    local p = state.player
    local cx, cy = toScreen(state, p.x + p.w / 2, p.y + p.h / 2)
    local k = math.max(0, (state.rescueTimer or 0) / Game.RESCUE_WINDOW)

    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.12)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.85)
    love.graphics.setLineWidth(6)
    love.graphics.rectangle("line", 3, 3, VIEW_W - 6, VIEW_H - 6)
    love.graphics.setLineWidth(3)
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9)
    love.graphics.circle("line", cx, cy, 24 + 56 * k)
    love.graphics.setLineWidth(1)

    if app.settings.reducedMotion or math.floor(now() * 14) % 2 == 0 then
        local S = app.settings.hudScale
        love.graphics.push()
        love.graphics.translate(cx, cy - 90)
        love.graphics.scale(S, S)
        love.graphics.setFont(fonts.mid)
        ui.shadowPrintf(prompts().bombShort .. "!", -120, -10, 240, "center", IVORY, 1)
        love.graphics.pop()
    end
end

-- Tides on screen (tides.lua). fx.current and fx.dark ease 0..1 toward the
-- tide's state, so nothing pops in or out.
fx.current, fx.currentDir, fx.dark, fx.streaks = 0, 1, 0, {}
local TIDE_LIVE = { playing = true, waveclear = true, rescue = true }
function fx.updateTide(dt)
    local c = app.game and TIDE_LIVE[app.game.mode] and app.game.current
    local target = c and ((c.phase == "flow") and 1 or ((c.phase == "warn") and 0.35 or 0)) or 0
    if c then fx.currentDir = c.dir end
    fx.current = fx.current + (target - fx.current) * math.min(1, dt * 3)
    local dark = app.game and app.game.tideRules and app.game.tideRules.dark
        and (TIDE_LIVE[app.game.mode] or app.game.mode == "paused")
    fx.dark = fx.dark + ((dark and 1 or 0) - fx.dark) * math.min(1, dt * 1.5)
    if #fx.streaks == 0 then
        local rnd = lcg(5113)
        for i = 1, 40 do
            fx.streaks[i] = { x = rnd() * VIEW_W, y = HUD_H + rnd() * (VIEW_H - HUD_H - FOOT_H),
                len = 24 + rnd() * 56, speed = 0.6 + rnd() * 0.8, a = 0.4 + rnd() * 0.6 }
        end
    end
    if fx.current > 0.01 and not app.settings.reducedMotion then
        for _, s in ipairs(fx.streaks) do
            s.x = s.x + fx.currentDir * (60 + 300 * fx.current) * s.speed * dt
            if s.x < -s.len then s.x = s.x + VIEW_W + s.len elseif s.x > VIEW_W then s.x = s.x - VIEW_W - s.len end
        end
    end
end

-- Riptide: streaks in the water (behind the world) that stir in the warning
-- and stream in the surge.
function fx.drawCurrent()
    if fx.current < 0.01 then return end
    for _, s in ipairs(fx.streaks) do
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.16 * fx.current * s.a)
        love.graphics.rectangle("fill", math.floor(s.x), math.floor(s.y), math.floor(s.len), 3)
    end
end

-- Chevrons down both edges pointing with the current: blinking while it is
-- warned, steady while it flows. Shape and motion carry it, not colour.
function fx.drawCurrentEdge()
    local c = app.game and TIDE_LIVE[app.game.mode] and app.game.current
    if not c or c.phase == "calm" then return end
    local warn = c.phase == "warn"
    local on = warn and (app.settings.reducedMotion and 0.8 or ((math.floor(now() * 6) % 2 == 0) and 1 or 0.25)) or 0.45
    local d = c.dir
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85 * on)
    for _, ex in ipairs({ 30, VIEW_W - 30 }) do
        for row = 0, 2 do
            local cy = VIEW_H / 2 - 90 + row * 90
            for k = -1, 1 do
                local cx = ex + k * 16 * d
                love.graphics.polygon("fill", cx - 6 * d, cy - 16, cx + 6 * d, cy, cx - 6 * d, cy + 16,
                    cx - 12 * d, cy + 16, cx, cy, cx - 12 * d, cy - 16)
            end
        end
    end
end

-- Deep Dark: the water goes dark but for a soft pool round the creature. The
-- living light is drawn again over it (the enemies' glow, every shot, the
-- snipers' aim lines), so nothing that can hurt you is hidden.
fx.DARK_ALPHA, fx.DARK_R = 0.88, 150
function fx.darkTex()
    if not fx.darkImg then
        local n = 128
        local d = love.image.newImageData(n, n)
        d:mapPixel(function(x, y)
            local dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
            local k = math.max(0, math.min(1, (math.sqrt(dx * dx + dy * dy) - 0.45) / 0.55))
            return 1, 1, 1, k * k * (3 - 2 * k)
        end)
        fx.darkImg = love.graphics.newImage(d)
        fx.darkImg:setFilter("linear", "linear")
    end
    return fx.darkImg
end
function fx.drawDark(state)
    local p, W = state.player, state.world
    if not (p and p.w) then return end
    local R = math.floor(fx.DARK_R * (W.scale or 1))
    local px, py = math.floor(p.x + p.w / 2), math.floor(p.y + p.h / 2)
    local x0, y0, x1, y1 = -400, -400, math.ceil(W.w) + 400, math.ceil(W.h) + 400
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], fx.DARK_ALPHA * fx.dark)
    love.graphics.draw(fx.darkTex(), px - R, py - R, 0, 2 * R / 128, 2 * R / 128)
    love.graphics.rectangle("fill", x0, y0, x1 - x0, py - R - y0)
    love.graphics.rectangle("fill", x0, py + R, x1 - x0, y1 - py - R)
    love.graphics.rectangle("fill", x0, py - R, px - R - x0, 2 * R)
    love.graphics.rectangle("fill", px + R, py - R, x1 - px - R, 2 * R)
    local t = now()
    love.graphics.setBlendMode("add")
    fx.drawCarcassGlow(state, t, "halo")
    for _, a in ipairs(state.aliens or {}) do
        if a.state ~= "queued" then fx.drawEnemyGlow(a, t, "halo") end
    end
    fx.drawCarcassGlow(state, t, "glow")
    for _, a in ipairs(state.aliens or {}) do
        if a.state ~= "queued" then fx.drawEnemyGlow(a, t, "glow") end
    end
    if Traits.rank(state, "LIGHT", 2) then              -- Abyssal Lantern: the lures cast light
        local tex = fx.glowTex()
        for _, L in ipairs(state.lures or {}) do
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35)
            love.graphics.draw(tex, L.x, L.y, 0, 220 / 32, 220 / 32, 16, 16)
        end
    end
    -- Lamp Crest III: its flash lights the dark a while, fading.
    for i = #(fx.crestLights or {}), 1, -1 do
        local L = fx.crestLights[i]
        local k = (t - L.t0) / L.life
        if k >= 1 or k < 0 then
            table.remove(fx.crestLights, i)
        else
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.45 * (1 - k))
            love.graphics.draw(fx.glowTex(), L.x, L.y, 0, 260 / 32, 260 / 32, 16, 16)
        end
    end
    love.graphics.setBlendMode("alpha")
    fx.drawBossLight(state, t)
    drawTelegraphs(state)
end

-- A boss in the dark (the owner, 2026-12-01: "the body light of the bosses
-- does not light up to give the proper atmosphere to the fight"): its light
-- over the dark, as the fish's is. A pool of its hue round it, lighting the
-- water and swelling on the beat; then its own light: the jellyfish's
-- tentacles, its dome lit from within and its crackle (what can hurt you is
-- never hidden); the eel and the squid shown dimly in their own light, a
-- jaw or a striking limb near full, their glow layers bright over them.
function fx.drawBossLight(state, t)
    local b = state.boss
    if not (b and b.rig and b.cx) then return end
    local rig = b.def.rig
    local L, k = fx.light, fx.strobeK()
    local S = b.S or 3
    local cx, cy, size = b.cx, b.cy, 100 * S
    if rig == "squid" and not b.dread then
        cx, cy = require("squid").at(b, 0, -30)
        size = 90 * S
    elseif rig == "eel" then size = 80 * S end
    local r, g, bb = fx.hostileRainbow(L.hue + t * 0.05)
    local d = size * (1.2 + 0.2 * L.beat * k) / 32
    love.graphics.setBlendMode("add")
    love.graphics.setColor(r, g, bb, math.min(1, 0.16 + 0.2 * L.beat * k))
    love.graphics.draw(fx.glowTex(), cx, cy, 0, d, d, 16, 16)
    love.graphics.setBlendMode("alpha")
    if not app.sprites then return end
    if rig == "eel" then
        if b.gulper then fx.drawGulperArt(b, t, true) elseif fx.eelArt() then fx.drawEelArt(b, t, true) end
        fx.drawBossCrackle(b, t)
    elseif rig == "squid" then
        if b.dread then fx.drawDreadGlow(b, t) elseif fx.squidArt() then fx.drawSquidArt(b, t, true) end
        fx.drawBossCrackle(b, t)
    elseif b.tents then
        fx.drawJellyTentacles(b, t, true)
        if app.sprites.entities.boss_jelly_bell then fx.drawJellyBellArt(b, t, true) end
        fx.drawJellyCrackle(b, t)
    end
end

-- The depth light map (the visual polish plan D13; the owner's pick): the
-- water darkens sector by sector to a deep blue (DEPTH_AMBIENT), eased as
-- you dive, and the lights cut it: your creature, the lures, every fish,
-- your shots, the meat, a boss. Drawn as a light canvas multiplied over the
-- world. The fish's own glow layers are drawn again over the dark (the Abyss
-- dark and alive with light), and the enemy shots and telegraphs last, so
-- they stay the clearest thing. The Deep Dark tide keeps its own (fx.drawDark).
fx.DEPTH_AMBIENT = { 1, 0.74, 0.52 }          -- the Shallows, the Twilight, the Abyss (waves.lua sectors)
function fx.drawDepthLight(state)
    local W, p = state.world, state.player
    if not (W and p and p.w) then return end
    local target = (state.mode == "title") and 1 or (fx.DEPTH_AMBIENT[Waves.sector(state.wave or 1)] or 1)
    local dread = state.boss and state.boss.dread and state.boss.dark   -- (the Dread Squid's acts: its darkness)
    if dread and state.mode ~= "title" then target = math.max(0.08, 1 - (1 - target) * dread) end
    fx.ambient = (fx.ambient or 1) + (target - (fx.ambient or 1)) * math.min(1, love.timer.getDelta() * (dread and 3 or 1.2))
    local a = fx.ambient
    if a > 0.985 or fx.dark > 0.01 then return end
    local cw, ch = math.ceil(W.w), math.ceil(W.h)
    if not fx.lightCanvas or fx.lightCanvas:getWidth() ~= cw or fx.lightCanvas:getHeight() ~= ch then
        fx.lightCanvas = love.graphics.newCanvas(cw, ch)
    end
    love.graphics.push("all")
    love.graphics.setCanvas(fx.lightCanvas)
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.clear(a * 0.78, a * 0.86, a, 1)          -- the deep blue the water falls to
    love.graphics.setBlendMode("add")
    local tex, lit = fx.glowTex(), 1 - a                   -- a light fills the dark it is in
    local function light(x, y, r, k, c)
        love.graphics.setColor(c[1] * lit * k, c[2] * lit * k, c[3] * lit * k, 1)
        love.graphics.draw(tex, x, y, 0, r / 16, r / 16, 16, 16)
    end
    light(p.x + p.w / 2, p.y + p.h / 2, 170, 1.6, MINT)
    for _, L in ipairs(state.lures or {}) do light(L.x, L.y, 120, 1.4, AMBER) end
    for _, e in ipairs(state.aliens or {}) do
        if e.state ~= "queued" and not e.dead then light(e.cx, e.cy, math.max(e.w, e.h) * 1.6, 1.1, IVORY) end
    end
    for _, b in ipairs(state.bullets or {}) do
        if b.owner == "player" then light(b.x + b.w / 2, b.y + b.h / 2, 40, 0.9, MINT) end
    end
    for _, k in ipairs(state.pickups or {}) do
        if k.cx then light(k.cx, k.cy, 26, 0.7, AMBER) end      -- (amber, as the HUD shows meat: never a shot's colour)
    end
    local b = state.boss
    if b and b.dread then
        -- Its own lights only: the eye (wide when open), the Gaze's spot,
        -- the decoy eyes, the photophores in Last Light.
        light(b.cx, b.cy, ((b.open or 0) > 0) and 260 or 150, 1.3, AMBER)
        if b.gaze then light(b.gaze.x, b.gaze.y, b.gaze.r * 2.4, 2.2, AMBER) end
        for _, d in ipairs(b.decoys or {}) do light(d.x, d.y, 110, 1.2, AMBER) end
        if b.act >= 3 then
            local e = app.sprites and app.sprites.entities.boss_dread_mantle
            local ph = e and e.meta and e.meta.photophores
            if ph then                                          -- (the drawn lenses: frame px from its pivot)
                local S = b.S
                for _, q in ipairs(ph) do
                    light(b.cx + (q[1] - e.pivot[1]) * S, b.cy - 10 * S + (q[2] - e.pivot[2]) * S, 60, 1.0, fx.DREAD.photo)
                end
            else
                for i = 0, 5 do light(b.cx, b.cy - (40 + i * 60) * b.k, 70, 1.0, fx.DREAD.photo) end
            end
        end
    elseif b and b.cx then light(b.cx, b.cy or W.h * 0.25, 320, 1.2, IVORY) end
    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("multiply", "premultiplied")
    love.graphics.draw(fx.lightCanvas, 0, 0)
    love.graphics.setBlendMode("add")
    local t = now()
    fx.drawCarcassGlow(state, t, "glow")                   -- (the Whale Fall's mats, as the fish's)
    for _, e in ipairs(state.aliens or {}) do
        if e.state ~= "queued" then fx.drawEnemyGlow(e, t, "glow") end
    end
    love.graphics.setBlendMode("alpha")
    drawTelegraphs(state)
end

-- Everything that lives in the world: drawn straight to the screen at scale
-- 1, or into the world canvas when the camera has pulled back.
-- Venom clouds (a Venomous elite's death: they grow until they sting) and
-- ink (an Ink elite's: it swallows globs), from hazards.lua. Each is heaped
-- from hand-drawn lobes (art/src/cloud_venom.lua, cloud_ink.lua): a ring of
-- outward-facing lobes (`edge`, or `diag` on the diagonals, in quarter
-- turns), then `core` lobes over the middle. The lobes are drawn at 1x into
-- a small canvas, so every one sits on the same art-pixel grid, and the
-- canvas is laid over the water at 3x, translucent. The lights (`*_glow`
-- with their baked halos; `*_dim` while a venom cloud is still arming) are
-- added on that grid. The ring's phases are staggered, so the armed rim
-- light runs round the cloud like the Crown Jelly's pinwheel.
fx.CLOUD_ART = { venom = "cloud_venom", ink = "cloud_ink" }
fx.cloudCanvases, fx.cloudLobeList, fx.cloudOrder = {}, {}, {}
fx.CLOUD_LIGHT = {
    _glow = { edge = "edge_glow", diag = "diag_glow", core = "core_glow" },
    _dim = { edge = "edge_dim", diag = "diag_dim", core = "core_dim" },
}

-- The lobes of cloud c at radius R (art px) at time t, as reused tables
-- { anim, x, y, rot, phase }: the ring first, then the core lobes. Returns
-- the list, how many, and how many of them are the ring.
function fx.cloudLobe(n, anim, x, y, rot, phase)
    local list = fx.cloudLobeList
    local o = list[n] or {}
    list[n] = o
    o.anim, o.x, o.y, o.rot, o.phase = anim, x, y, rot, phase
end

function fx.cloudLobes(c, art, R, t, calm)
    local n = 0
    local loop = app.sprites:duration(art, "edge")
    local d = math.max(1, R - 6)                     -- ring lobes reach the rim
    local ring = math.max(8, math.floor(2 * math.pi * d / 9 + 0.5))
    local turn = poolHash(c, 1) * 6.283 + t * 0.15
    for k = 0, ring - 1 do
        -- Each lobe a little off the even ring (from the cloud's hash), so the
        -- outline billows unevenly instead of scalloping like a flower.
        local a = turn + (k + 0.6 * (poolHash(c, k + 40) - 0.5)) / ring * 6.283
        local dk = d + 3 * (poolHash(c, k + 60) - 0.5)
            + (calm and 0 or 0.8 * math.sin(t * 1.7 + k * 2.1))       -- breathing
        local dir = math.floor((a + math.pi / 2) / (math.pi / 4) + 0.5) % 8  -- 0 faces up, clockwise
        n = n + 1
        fx.cloudLobe(n, (dir % 2 == 0) and "edge" or "diag", math.floor(math.cos(a) * dk + 0.5),
            math.floor(math.sin(a) * dk + 0.5), math.floor(dir / 2) * math.pi / 2, (1 - k / ring) * loop)
    end
    local d2 = d * 0.5
    local inner = (d2 >= 3) and math.max(3, math.floor(2 * math.pi * d2 / 9 + 0.5)) or 0
    for k = 0, inner - 1 do
        local a = (k + 0.5) / inner * 6.283 - turn * 0.7
        n = n + 1
        fx.cloudLobe(n, "core", math.floor(math.cos(a) * d2 + 0.5), math.floor(math.sin(a) * d2 + 0.5), 0,
            poolHash(c, k + 10) * 2)
    end
    n = n + 1
    fx.cloudLobe(n, "core", 0, 0, 0, poolHash(c, 3) * 2)
    return fx.cloudLobeList, n, ring
end

-- Painter's order for the lobes: the ring top to bottom, then the core, each
-- by y and then by place, as one number to sort (lobe i of a cloud whose
-- first ring lobes make the ring, at whole y art px within +-50000; fewer
-- than 4096 lobes). A comparator called from table.sort for every pair cost
-- more than the lobes (W79); key % 4096 is the lobe, as every other term is
-- a multiple of 4096.
fx.CLOUD_CORE = 2 ^ 30
function fx.cloudKey(i, y, ring)
    return ((i > ring) and fx.CLOUD_CORE or 0) + (y + 50000) * 4096 + i
end

-- A canvas for a cloud of half-size half (art px), kept per size.
function fx.cloudCanvas(half)
    local cv = fx.cloudCanvases[half]
    if not cv then
        cv = love.graphics.newCanvas(2 * half + 1, 2 * half + 1)
        cv:setFilter("nearest", "nearest")
        fx.cloudCanvases[half] = cv
    end
    return cv
end

-- Without the art: the old drawn shapes.
function fx.drawCloudShape(c, t)
    local fade = math.min(1, (c.life - c.t) / 0.5)
    local col, fill, edge
    local r = c.r
    if c.kind == "venom" then
        local grow = math.min(1, c.t / math.max(c.arm or 0.01, 0.01))
        local armed = c.t >= (c.arm or 0)
        r = c.r * (0.45 + 0.55 * grow)
        col, fill, edge = fx.ACID, armed and 0.3 or 0.12, armed and 0.75 or 0.3
    else
        col, fill, edge = { 0.13, 0.09, 0.22 }, 0.62, 0.35
    end
    for k = 0, 5 do
        local ang = k * 1.047 + t * 0.6
        local ox, oy = math.cos(ang) * r * 0.35, math.sin(ang) * r * 0.3
        love.graphics.setColor(col[1], col[2], col[3], fill * fade)
        love.graphics.circle("fill", c.x + ox, c.y + oy, r * 0.62, 18)
    end
    local ec = (c.kind == "venom") and fx.ACID or VIOLET
    love.graphics.setColor(ec[1], ec[2], ec[3], edge * fade)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", c.x, c.y, r, 28)
    love.graphics.setLineWidth(1)
end

-- list, tint: your own ink's clouds (ink.lua; the owner's Ink rework,
-- 2026-12-04), drawn from the ink lobes as a stand-in until their art:
-- thinner, so you show through, and lit in Ink's colour at the rim, unlike
-- an Ink elite's dark ink.
function fx.drawClouds(state, list, tint)
    local clouds = list or state.clouds
    if not clouds or #clouds == 0 then return end
    local calm = app.settings.reducedMotion
    local t = calm and 0 or now()
    local S, L = Sprites.SCALE, fx.light
    for _, c in ipairs(clouds) do
        if tint then c.kind = c.kind or "ink" end
        local art = fx.CLOUD_ART[c.kind]
        if not (app.sprites and art and app.sprites:has(art)) then
            fx.drawCloudShape(c, t)
        else
            local e = app.sprites.entities[art]
            local fade = math.min(1, (c.life - c.t) / 0.5)
            local r, armed, body, flash = c.r, true, 0.86, 0
            if tint then body = 0.5 end                   -- (yours: you show through it)
            if c.kind == "venom" then
                local grow = math.min(1, c.t / math.max(c.arm or 0.01, 0.01))
                armed = c.t >= (c.arm or 0)
                r = c.r * (0.45 + 0.55 * grow)
                body = armed and 0.8 or 0.55              -- it thickens as it arms
                flash = armed and math.max(0, 1 - (c.t - (c.arm or 0)) / 0.25) or 0
            end
            local list, n, ring = fx.cloudLobes(c, art, r / S, t, calm)
            local order = fx.cloudOrder
            for i = 1, n do order[i] = fx.cloudKey(i, list[i].y, ring) end
            for i = n + 1, #order do order[i] = nil end
            table.sort(order)
            for i = 1, n do order[i] = order[i] % 4096 end
            local half = math.ceil(c.r / S) + 8
            local cv = fx.cloudCanvas(half)
            love.graphics.push("all")
            love.graphics.setCanvas(cv)
            love.graphics.origin()
            love.graphics.setShader()
            love.graphics.setScissor()
            love.graphics.clear(0, 0, 0, 0)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(1, 1, 1, 1)
            for k = 1, n do
                local o = list[order[k]]
                local quads = e.anims[o.anim].quads
                love.graphics.draw(e.image, quads[app.sprites:frameAt(art, o.anim, t + o.phase)],
                    half + o.x + 0.5, half + o.y + 0.5, o.rot, 1, 1, e.ax, e.ay)
            end
            love.graphics.pop()
            local x0 = math.floor(c.x - (half + 0.5) * S + 0.5)
            local y0 = math.floor(c.y - (half + 0.5) * S + 0.5)
            love.graphics.setColor(1, 1, 1, body * fade)
            love.graphics.draw(cv, x0, y0, 0, S, S)
            if tint then                                  -- yours: Ink's colour at the rim
                love.graphics.setColor(tint[1], tint[2], tint[3], 0.55 * fade)
                love.graphics.setLineWidth(S)
                love.graphics.circle("line", c.x, c.y, c.r, 24)
                love.graphics.setLineWidth(1)
            end
            -- The lights: armed, the rim and specks with their halos, crackling;
            -- arming, only the dim specks.
            local glow = armed and "_glow" or "_dim"
            local ga, ha
            if not armed then
                ga, ha = 0.75 * fade, 0
            elseif c.kind == "venom" then
                local crackle = calm and 1 or (0.72 + 0.28 * (math.floor(t * 12 + poolHash(c, 5) * 4) % 2))
                ga = math.min(1, (L.glow * crackle + flash) * fade)
                ha = math.min(1, (L.halo + 0.6 * flash) * fade)
            else
                ga, ha = 0.7 * L.glow * fade, 0.45 * L.halo * fade    -- ink stays dark
            end
            love.graphics.setBlendMode("add")
            for pass = 1, 2 do
                local img, a = e.image, ga
                if pass == 1 then img, a = e.halo, ha end
                if img and a > 0 then
                    love.graphics.setColor(1, 1, 1, a)
                    for k = 1, n do
                        local i = order[k]
                        local o = list[i]
                        local anim = fx.CLOUD_LIGHT[glow][o.anim]
                        -- The ring and the centre carry the light; the inner
                        -- ring's specks would only sprinkle the middle.
                        if e.anims[anim] and (i <= ring or i == n) then
                            local quads = e.anims[anim].quads
                            love.graphics.draw(img, quads[app.sprites:frameAt(art, anim, t + o.phase)],
                                x0 + (half + o.x + 0.5) * S, y0 + (half + o.y + 0.5) * S, o.rot, S, S, e.ax, e.ay)
                        end
                    end
                end
            end
            love.graphics.setBlendMode("alpha")
        end
    end
end

-- The creature's readability (clarity.lua; 2026-12-05). In a wave-9 frame
-- the creature was lost under its own pools, bursts and rings and the enemy
-- fire, its chitin a small gem in the corner, and each molt drew it smaller.
-- Three settings, on unless turned off (the marker, fading your effects, the
-- chitin pips), and the growth at each molt, which is the game's rule. The
-- design library: make the most important thing the most salient, and quiet
-- its competitors rather than only enlarging it (hierarchy.md). All of it is
-- drawn in code from the rig's mesh (the marker's rim) or as drawn sprites
-- (the core: creature_core), with the rectangles that stood in for it kept
-- when its sprite is missing (PLAN.md, the readability entry); the health
-- and chitin bars over it are drawn rectangles (W52).
fx.markPose, fx.growK, fx.drawNo, fx.pips = {}, 1, 0, Clarity.newPips()

-- World units per screen px (more once a molt pulls the camera back).
local function worldPerPx(state)
    return cameraActive(state) and fx.viewScale or 1
end

-- Grown at each molt: the creature drawn fx.growK times its size, about its
-- middle (its hurt box grows half as much: clarity.lua hurtK).
local function growPush(cx, cy, k)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.scale(k)
    love.graphics.translate(-cx, -cy)
end

-- FADE YOUR EFFECTS NEAR YOU: a run of the creature's own effects is drawn
-- into its own canvas (fx.ownBegin), then laid where it would have gone
-- through this shader (fx.ownEnd), thinned to Clarity.FADE_FLOOR inside
-- FADE_INNER screen px of the creature and whole by FADE_RADIUS, measured on
-- the art-pixel grid so the edge steps as pixel art. The canvas holds
-- premultiplied colour, so an added glow (alpha 0) fades with the rest.
-- Enemy shots, telegraphs and hostile clouds are never in a run.
-- The canvas goes in only at a run's first draw (fx.ownWatch): most runs are
-- empty (bare, four of the five), and each cost two canvas switches and a
-- screen-wide shader pass for nothing.
fx.OWN_FADE_SHADER = [[
extern vec2 centre;
extern number radius;
extern number inner;
extern number floorK;
extern number cell;
extern vec2 size;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 at = (floor(tc * size / cell) + 0.5) * cell;
    float u = clamp((distance(at, centre) - inner) / max(radius - inner, 0.001), 0.0, 1.0);
    float k = floorK + (1.0 - floorK) * u * u * (3.0 - 2.0 * u);
    return Texel(tex, tc) * k * color;
}
]]
-- Every love.graphics call that puts something on the target; while a run
-- waits for its first draw each goes through fx.ownOpen first. So does
-- push("all"), whose pop would otherwise put the old canvas back over ours.
fx.OWN_DRAWS = { "draw", "rectangle", "circle", "ellipse", "line", "polygon", "arc", "points", "print", "printf" }
function fx.ownWatch(on)
    if not fx.ownHooks then
        fx.ownReal, fx.ownHooks = {}, {}
        for _, name in ipairs(fx.OWN_DRAWS) do
            local real = love.graphics[name]
            fx.ownReal[name] = real
            fx.ownHooks[name] = function(...) fx.ownOpen(); return real(...) end
        end
        local push = love.graphics.push
        fx.ownReal.push = push
        fx.ownHooks.push = function(...)
            if (...) == "all" then fx.ownOpen() end
            return push(...)
        end
    end
    for name, f in pairs(on and fx.ownHooks or fx.ownReal) do love.graphics[name] = f end
    fx.ownWaiting = on
end
-- The run's first draw: its canvas in. A draw into a canvas of the effect's
-- own (a cloud's, a glow's) passes by, as does one after the target was reset
-- (the crash screen).
function fx.ownOpen()
    if not fx.ownWaiting or love.graphics.getCanvas() ~= fx.ownPrev then return end
    fx.ownWatch(false)
    love.graphics.setCanvas(fx.ownCanvas)
    love.graphics.clear(0, 0, 0, 0)
end
function fx.ownBegin(state)
    local p = state.player
    if fx.ownOn or not (app.settings.fadeOwnFx and p and p.w) or state.mode == "title" then return false end
    local sh = ui.shader("ownFade", fx.OWN_FADE_SHADER)
    if not sh then return false end
    local prev = love.graphics.getCanvas()
    local w, h
    if prev then w, h = prev:getDimensions() else w, h = love.graphics.getDimensions() end
    if not fx.ownCanvas or fx.ownCanvas:getWidth() ~= w or fx.ownCanvas:getHeight() ~= h then
        fx.ownCanvas = love.graphics.newCanvas(w, h)
    end
    -- The creature, the radius and an art pixel, in the target's pixels (a
    -- grown creature's radius grows with it on screen).
    local v = worldPerPx(state)
    local R = Clarity.FADE_RADIUS * v * math.max(1, fx.growK / v)
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local x0, y0 = love.graphics.transformPoint(cx, cy)
    local x1, y1 = love.graphics.transformPoint(cx + R, cy)
    local x2, y2 = love.graphics.transformPoint(cx + Sprites.SCALE, cy)
    local r = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
    sh:send("centre", { x0, y0 })
    sh:send("radius", r)
    sh:send("inner", r * Clarity.FADE_INNER / Clarity.FADE_RADIUS)
    sh:send("floorK", Clarity.FADE_FLOOR)
    sh:send("cell", math.max(1, math.sqrt((x2 - x0) ^ 2 + (y2 - y0) ^ 2)))
    sh:send("size", { w, h })
    fx.ownPrev, fx.ownOn = prev, true
    fx.ownWatch(true)
    return true
end
function fx.ownEnd(on)
    if not on then return end
    if fx.ownWaiting then                            -- (nothing was drawn: nothing to lay down)
        fx.ownWatch(false)
        fx.ownPrev, fx.ownOn = nil, false
        return
    end
    love.graphics.setCanvas(fx.ownPrev)
    fx.ownPrev, fx.ownOn = nil, false
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setShader(ui.shader("ownFade", fx.OWN_FADE_SHADER))
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(fx.ownCanvas)
    love.graphics.pop()
end

-- CREATURE MARKER: the creature's outline (its body's silhouette one art
-- pixel out in mint, in a dark rim two out) with its body and light redrawn
-- over it in this frame's pose, over every effect, the depths' dark and the
-- Deep Dark ("body"); then, last of all the world, a mint core on the
-- hitbox's middle, kept two wave-1 art pixels across on screen at every
-- depth ("core"). Enemy shots and hazards still draw over the body (the
-- shots' rule, research/projectile-clarity.md R1: a shot is never hidden,
-- and a grown body is wider than its hurt box), so only the core is over
-- them. Its own blink and the gulper's skin still show on the body; the
-- outline and core stay whole.
fx.SILHOUETTE_SHADER = [[
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    return vec4(color.rgb, Texel(tex, tc).a * color.a);
}
]]
fx.MARK_RIM = { { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 },
    { 2, 1 }, { 2, -1 }, { -2, 1 }, { -2, -1 }, { 1, 2 }, { -1, 2 }, { 1, -2 }, { -1, -2 } }
fx.MARK_LINE = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- A readability sprite's entity when it and every anim named are loaded, else
-- nil (the art is missing: the drawing falls back to rectangles).
function fx.readabilityArt(name, anims)
    local e = app.sprites and app.sprites.entities and app.sprites.entities[name]
    if not e then return nil end
    for _, a in ipairs(anims) do
        if not (e.anims[a] and e.anims[a].quads[1]) then return nil end
    end
    return e
end
function fx.drawCreatureMarker(state, part)
    local p = state.player
    if not (app.settings.creatureMarker and p and p.w) then return end
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local v, S = worldPerPx(state), Sprites.SCALE
    if part == "core" then
        -- (The drawn bead: creature_core's frame middle on the hitbox's middle, an art
        -- pixel k world units across. The rectangles are the fallback.)
        local art = fx.readabilityArt("creature_core", { "core" })
        if art then
            local k = S * v
            local x, y = Clarity.corePlace(cx, cy, k)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(art.image, art.anims.core.quads[1], x, y, 0, k, k)
            return
        end
        local size = math.max(2, math.floor(2 * S * v + 0.5))
        local rim = math.max(1, math.floor(v + 0.5))
        local x, y = math.floor(cx - size / 2 + 0.5), math.floor(cy - size / 2 + 0.5)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
        love.graphics.rectangle("fill", x - rim, y - rim, size + 2 * rim, size + 2 * rim)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
        love.graphics.rectangle("fill", x, y, size, size)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
        love.graphics.rectangle("fill", x, y, rim, rim)
        return
    end
    local M = fx.markPose
    local sh = ui.shader("silhouette", fx.SILHOUETTE_SHADER)
    growPush(cx, cy, fx.growK)
    if M.n == fx.drawNo and M.rig and sh then
        local rig = M.rig
        love.graphics.setShader(sh)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85)
        for _, d in ipairs(fx.MARK_RIM) do love.graphics.draw(rig.mesh, d[1] * S, d[2] * S) end
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
        for _, d in ipairs(fx.MARK_LINE) do love.graphics.draw(rig.mesh, d[1] * S, d[2] * S) end
        love.graphics.setShader()
        love.graphics.setColor(1, 1, 1, M.alpha)
        love.graphics.draw(rig.mesh)
        if rig.glowMesh then
            love.graphics.setBlendMode("add")
            love.graphics.setShader(M.famSh)
            love.graphics.setColor(1, 1, 1, 0.95 * M.alpha)
            love.graphics.draw(rig.glowMesh)
            love.graphics.setShader()
            love.graphics.setBlendMode("alpha")
        end
        fx.drawRigMutations(rig, M.anim, M.frame, M.flip, M.over, M.t, M.alpha)
        if M.shield and rig.shieldMesh then
            love.graphics.setColor(1, 1, 1, 0.9)
            love.graphics.draw(rig.shieldMesh)
        end
    else
        -- (No rig: a mint ring round it in a dark rim.)
        local r = math.max(p.w, p.h) / 2 + 2 * S
        love.graphics.setLineWidth(2 * S)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85)
        love.graphics.circle("line", cx, cy, r, 24)
        love.graphics.setLineWidth(S)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
        love.graphics.circle("line", cx, cy, r, 24)
        love.graphics.setLineWidth(1)
    end
    love.graphics.pop()
end

-- CHITIN AT YOUR CREATURE (W52: health and chitin as two thin bars, a pip a
-- chitin layer before): over the creature's head, just above where the dash
-- bar shows (the creature mostly swims on the seabed's edge, so a row under
-- it would fall off the screen), Clarity.BAR_W wave-1 art pixels wide at
-- every depth: the chitin's ivory bar over the health's coral one. Faint at
-- rest (Clarity.REST_A) and drawn under enemy shots, so it hides none; lit
-- after a hit or a heal, the bars flashing with the hit (steady with reduced
-- flashes or motion); lit at low health, the health bar pulsing, and at
-- critical health its empty part in coral. The art is creature_bars (its
-- `frame` whole, each fill clipped to its share, an art pixel k world units);
-- rectangles stand in when the sheet is missing.
local function barFill(anim, left, top, k, x, y, fw, h, alpha)
    if fw <= 0 then return end
    local sx, sy, sw, sh = love.graphics.getScissor()
    local x1, y1 = love.graphics.transformPoint(x, y)
    local x2, y2 = love.graphics.transformPoint(x + fw, y + h)
    love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
        math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
    app.sprites:drawTopLeftAt("creature_bars", anim, 1, left, top, k, alpha)
    love.graphics.setScissor(sx, sy, sw, sh)
end

function fx.drawChitinPips(state)
    local p = state.player
    local hpMax = state.stats and state.stats.hpMax or 0
    if not (app.settings.chitinPips and p and p.w) or hpMax <= 0 then return end
    local P, hp = fx.pips, state.hp or hpMax
    local chMax, chitin = state.stats.chitinMax or 0, state.chitin or 0
    local v, S = worldPerPx(state), Sprites.SCALE
    local low = Clarity.low(hp, hpMax)
    local a = Clarity.pipAlpha(P, hp, hpMax)
    local t = now()
    local beat = app.settings.reducedMotion and 1 or (0.55 + 0.45 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 1.5)) * fx.strobeK())
    local gap = math.max(1, math.floor(S * v + 0.5))
    local rim = math.max(1, math.floor(v + 0.5))
    local above = ((fx.rig and fx.rig.headDist) or p.h / 2) * fx.growK
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    -- (fx.drawDashBar's row is at - above - 4 * S, the Deepshell's shells'
    -- at - above - 8 * S: fx.drawShellPips.)
    local bottom = math.floor(cy - above - (state.absorbs and 8 or 4) * S - 2 * gap + 0.5)
    local k = S * v
    local x, hy, chy, w, hh, chh = Clarity.barPlace(k, cx, bottom)
    local flash = Clarity.flashOn(P, t, fx.flickerK())
    local ha = (low >= 1) and beat or a
    local art = app.sprites and app.sprites:has("creature_bars", "frame")
    local left, top = x - k, chy - k              -- (the sheet's 1 px rim)
    -- The backing, under both bars.
    if art then
        app.sprites:drawTopLeftAt("creature_bars", "frame", 1, left, top, k, 0.7 * a)
    else
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7 * a)
        love.graphics.rectangle("fill", x - rim, chy - rim, w + 2 * rim, hy + hh - chy + 2 * rim)
    end
    -- Health: ember, its empty part the trough (faint without the art; coral
    -- at critical health).
    local hw = math.floor(w * math.max(0, math.min(1, hp / hpMax)) + 0.5)
    if low >= 2 or not art then
        if low >= 2 then
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.35 * beat)
        else
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.12 * a)
        end
        love.graphics.rectangle("fill", x + hw, hy, w - hw, hh)
    end
    if art and not flash then
        barFill("health", left, top, k, x, hy, hw, hh, ha)
    else
        local c = flash and IVORY or GORE.blood
        love.graphics.setColor(c[1], c[2], c[3], flash and 1 or ha)
        love.graphics.rectangle("fill", x, hy, hw, hh)
    end
    -- Chitin: ivory over it (a spare layer: the whole bar mint).
    if chMax > 0 then
        local cw = math.floor(w * math.max(0, math.min(1, chitin / chMax)) + 0.5)
        local spareOn = (state.spare or 0) > 0
        if art and not flash then
            barFill(spareOn and "chitin_spare" or "chitin", left, top, k, x, chy, cw, chh, a)
        else
            local cc = spareOn and MINT or IVORY
            love.graphics.setColor(cc[1], cc[2], cc[3], flash and 1 or a)
            love.graphics.rectangle("fill", x, chy, cw, chh)
        end
    end
end

local function drawWorld(state)
    fx.drawNo = fx.drawNo + 1
    fx.growK = (state.mode ~= "title") and Clarity.growK(fx.viewScale) or 1
    if state.carcass then fx.drawCarcass(state, now()) end   -- (the Whale Fall: on the seabed, behind all)
    drawShadows(state)
    -- (Each run of the creature's own effects in its own pass: fx.ownBegin,
    -- FADE YOUR EFFECTS NEAR YOU; nothing when off. Your ink lies under the
    -- hostile clouds, as yours lie under theirs everywhere.)
    local own = fx.ownBegin(state)
    fx.drawBlood(state)
    fx.drawArsenal(state, "ground")
    fx.drawExpansion(state, "ground")
    if not own then fx.drawClouds(state) end          -- (off: the hostile clouds where they always were)
    fx.drawClouds(state, state.inkClouds, ui.TAG_COLOR.INK)   -- your ink (ink.lua)
    fx.ownEnd(own)
    if own then fx.drawClouds(state) end
    drawTelegraphs(state)
    drawPickups(state)
    fx.drawBoss(state)
    -- (The creature drawn in the water: not in the menus over it, nor while it
    -- swims home from the shop's window. What clings to it is then drawn over
    -- its body: fx.clingsOver.)
    local m = state.mode
    local shown = m ~= "title" and m ~= "gameover" and m ~= "draft" and m ~= "shop" and state.player
    fx.overBody = (shown and not ui.win.home) and true or false
    drawAliens(state)
    drawBullets(state)
    own = fx.ownBegin(state)
    fx.drawShots(state)
    fx.drawArcs()
    fx.drawSnaps()
    fx.drawChunks()
    fx.ownEnd(own)

    -- Hidden behind the draft, where it would sit under the mutation row.
    if shown then
        own = fx.ownBegin(state)
        if own then                                   -- (faded: your ghosts and aura under the Jaw and the warnings)
            drawGhosts(state)
            fx.drawAnglerAura(state)
            fx.ownEnd(own)
            drawJaw(state)
            fx.drawEntryWarns(state)
        else
            drawJaw(state)
            drawGhosts(state)
            fx.drawEntryWarns(state)
            fx.drawAnglerAura(state)
        end
        fx.drawLures(state)
        if not ui.win.home then                       -- (swimming home from its window: drawn over the water)
            local p = state.player
            growPush(p.x + p.w / 2, p.y + p.h / 2, fx.growK)
            drawPlayer(state)
            love.graphics.pop()
        end
        fx.drawFamiliars(state)
        own = fx.ownBegin(state)
        fx.drawArsenal(state)
        fx.drawExpansion(state)
        fx.ownEnd(own)
        fx.drawThralls(state)
        fx.drawDashBar(state)
        fx.drawShellPips(state)
        fx.drawTrophyMarks(state)
    end
    own = fx.ownBegin(state)
    Effects.drawSprites()
    Effects.draw()
    fx.ownEnd(own)
    fx.drawDepthLight(state)                          -- the depths darken; the lights cut them
    if fx.dark > 0.01 then fx.drawDark(state) end
    if shown then fx.drawAllyLight(state) end         -- (the allies lit and marked over the dark: art job 35, W56)
    fx.drawDamage(state)                              -- (damage numbers, fish bars: over the dark, under the shots; W78)
    local marked = shown and not ui.win.home
    if marked then fx.drawCreatureMarker(state, "body") end   -- (over every effect and the dark)
    if shown then fx.drawChitinPips(state) end        -- (under what can hurt you)
    fx.drawClinging(state)                            -- (what clings to you, over your body)
    fx.drawBossHazards(state)                         -- what can hurt you, over everything
    fx.drawEnemyShots(state)
    if marked then fx.drawCreatureMarker(state, "core") end   -- (over even that)
end

-- Draw the world into its canvas (before the screen transform is set).
local function renderWorld(state)
    if not (state and cameraActive(state)) then return end
    local W = state.world
    local cw, ch = math.ceil(W.w), math.ceil(W.h)
    if not fx.worldCanvas or fx.worldCanvas:getWidth() ~= cw or fx.worldCanvas:getHeight() ~= ch then
        fx.worldCanvas = love.graphics.newCanvas(cw, ch)
        fx.worldCanvas:setFilter("linear", "linear")
    end
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setCanvas(fx.worldCanvas)
    love.graphics.clear(0, 0, 0, 0)
    drawWorld(state)
    love.graphics.pop()
    love.graphics.setCanvas(previous)
end

-- A world point in view coordinates (the water's shockwaves).
fx.toView = function(x, y) return toScreen(app.game, x, y) end

-- The giant shadow (hazards.lua): a leviathan crossing the far water behind
-- everything, dimming it as it passes; at a gape it turns to the viewer.
function fx.drawGiantShadow(state)
    local S = state.shadow
    if not S then return end
    local u = math.min(1, S.t / S.dur)
    local dim = math.sin(math.pi * u)
    if S.gape then dim = 1 end
    love.graphics.setColor(0, 0, 0, 0.28 * dim)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    local x = S.gape and VIEW_W / 2 or (S.dir > 0 and (-0.35 + 1.7 * u) or (1.35 - 1.7 * u)) * VIEW_W
    local y = VIEW_H * 0.42
    local k = 4
    if app.sprites and app.sprites.entities.leviathan_shadow then
        local anim = S.gape and "gape" or "swim"
        if not app.sprites:has("leviathan_shadow", anim) then anim = "swim" end
        local tt = S.gape and S.gape.t or now()
        app.sprites.tint = { 0.25, 0.3, 0.38 }
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.scale(k / Sprites.SCALE, k / Sprites.SCALE)
        app.sprites:draw("leviathan_shadow", anim, app.sprites:frameAt("leviathan_shadow", anim, tt), 0, 0, S.dir < 0, 0.7)
        love.graphics.pop()
        app.sprites.tint = nil
    else
        -- Until its art: a dark body and two pale eyes.
        love.graphics.setColor(0.02, 0.03, 0.05, 0.7)
        love.graphics.ellipse("fill", x, y, 240, 80, 40)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.5)
        love.graphics.circle("fill", x + S.dir * 150, y - 18, 6, 10)
        love.graphics.circle("fill", x + S.dir * 120, y - 22, 4, 10)
    end
end

-- The gape over the world: everything outside the safe lane darkens red
-- through the warning, the lane's edges lit; then the snap's flash.
function fx.drawGape(state)
    local S = state.shadow
    local G = S and S.gape
    if not G then return end
    local W = state.world
    local x0 = toScreen(state, G.x - G.half, 0)
    local x1 = toScreen(state, G.x + G.half, 0)
    local t = now()
    if G.stage == "tell" then
        local k = math.min(1, G.t / 1.5)
        local pulse = app.settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 10))
        love.graphics.setColor(CORAL[1] * 0.6, 0.05, 0.08, (0.18 + 0.22 * k) * (0.7 + 0.3 * pulse))
        love.graphics.rectangle("fill", 0, 0, x0, VIEW_H)
        love.graphics.rectangle("fill", x1, 0, VIEW_W - x1, VIEW_H)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.5 + 0.4 * k)
        love.graphics.setLineWidth(3)
        love.graphics.line(x0, 0, x0, VIEW_H)
        love.graphics.line(x1, 0, x1, VIEW_H)
        love.graphics.setLineWidth(1)
    else
        local f = math.max(0, 1 - G.t / 0.8)
        if not app.settings.reducedMotion then
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.55 * f)
            love.graphics.rectangle("fill", 0, 0, x0, VIEW_H)
            love.graphics.rectangle("fill", x1, 0, VIEW_W - x1, VIEW_H)
        end
    end
end

local function drawPlayfield(state)
    if app.background then
        app.background:draw(fx.parX, fx.parY)      -- the far water drifts a little with the creature
    else
        love.graphics.setColor(BG[1], BG[2], BG[3], 1)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    fx.drawGiantShadow(state)
    local m = fx.trauma * fx.trauma * fx.SHAKE_MAX
    local tt = now()
    local sx = m * (math.sin(tt * 47) + 0.5 * math.sin(tt * 83)) / 1.5
    local sy = m * (math.sin(tt * 53 + 1.3) + 0.5 * math.sin(tt * 71)) / 1.5
    fx.drawCurrent()
    love.graphics.push()
    love.graphics.translate(math.floor(sx + 0.5), math.floor(sy + 0.5))
    if cameraActive(state) and fx.worldCanvas then
        local ox, oy = cameraOrigin(state)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setBlendMode("alpha", "premultiplied")
        love.graphics.draw(fx.worldCanvas, ox, oy, 0, 1 / fx.viewScale, 1 / fx.viewScale)
        love.graphics.setBlendMode("alpha")
    else
        drawWorld(state)
    end
    love.graphics.pop()
    fx.drawGape(state)
    fx.drawMotes()
    fx.drawCurrentEdge()
    if state.mode == "playing" then drawToast(); fx.drawThemeBanner() end

    if app.flash > 0 and not app.settings.reducedMotion then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], app.settings.reduceFlash and math.min(app.flash, 0.05) or app.flash)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    local cold = 1 - (now() - fx.coldFlash) / 0.5
    if cold > 0 then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.31, 0.85, 1, (app.settings.reducedMotion and 0.08 or 0.22) * cold)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
        love.graphics.setBlendMode("alpha")
    end
    if state.mode == "rescue" then drawRescue(state) end
end

return {
    renderWorld = renderWorld,
    drawPlayfield = drawPlayfield,
}
