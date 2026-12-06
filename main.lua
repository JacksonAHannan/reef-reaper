-- Reef Reaper -- presentation layer.
--
-- Owns keyboard and gamepad input, the fixed-step driver for the simulation
-- in game.lua, all rendering, and audio. Sprites come from assets/sprites (see
-- sprites.lua); sound effects and music from assets/sfx and assets/music (see
-- audio/AUDIO.md). Missing art falls back to drawn shapes, and a missing sound
-- effect falls back to a synthesised one.

local Game = require("game")
local Sprites = require("sprites")
local Controls = require("controls")
local Waves = require("waves")
local Tips = require("tips")
local Champions = require("champions")
local Descent = require("descent")
local Attackers = require("attackers")
local Families = require("families")
local Inspect = require("inspect")
local Pool = require("pool")
local Cards = require("cards")
local Traits = require("traits")
local Threat = require("threat")
local Creatures = require("creatures")
local Boss = require("boss")
local Save = require("save")
local RunSave = require("runsave")
local Milestones = require("milestones")   -- Phase 6: goals across runs
local Workshop = require("workshop")
local Dev = require("dev")
local Settings = require("settings")
local Swim = require("swim")
local Sound = require("sound")
local Util = require("util")
local Background = require("background")
local Effects = require("effects")
local Clarity = require("clarity")   -- the creature's readability and growth (fx.drawCreatureMarker)

local VIEW_W = Game.WIDTH
local VIEW_H = Game.HEIGHT

local FIXED_DT     = 1 / 120   -- simulation tick
local MAX_FRAME_DT = 0.1       -- frame time clamp (seconds)
local MAX_STEPS    = 24        -- steps per frame ceiling (0.1s needs 12)
local HUD_H        = 44
local FOOT_H       = 34
local RESCUE_FX_SPEED = 0.2    -- effects crawl during the rescue window

-- Palette ------------------------------------------------------------------
local BG    = { 0.063, 0.086, 0.161 }  -- #101629 midnight navy
local VOID  = { 0.024, 0.035, 0.063 }  -- letterbox bars
local IVORY = { 0.929, 0.941, 0.875 }  -- #EDF0DF
local MINT  = { 0.502, 0.878, 0.635 }  -- #80E0A2
local CORAL = { 1.000, 0.518, 0.486 }  -- #FF847C
local AMBER = { 0.945, 0.776, 0.416 }  -- #F1C66A
local PANEL = { 0.055, 0.075, 0.141 }
local RULE  = { 0.145, 0.184, 0.290 }
local VIOLET = { 0.616, 0.498, 0.949 } -- #9D7FF2

local function tint(c, a)
    return c[1], c[2], c[3], a or 1
end

-- Module state -------------------------------------------------------------
local game          -- simulation handle (Game.new())
-- An error saves a report and shows it (crash.lua), in place of LOVE's screen.
love.errorhandler = require("crash").handler(function() return game end)
local sprites       -- Sprites set, or nil when the art is unavailable
local acc = 0        -- fractional leftover of a fixed step
local prevMode       -- mode observed by the driver, for accumulator resets
local flash = 0      -- full-screen flash alpha after a bomb
local dashFx         -- { start, dirX } of the latest dash, for the smear frames
local playerPose     -- (t, art) -> anim, frame, flip of the creature's body; set below
local playerArt      -- (state) -> the creature's sprite entity; set below
local toast          -- { text, color, t0 }: a short line after a pick or a molt
local comboPop = 0   -- 1 -> 0 after the combo multiplier rises, for a HUD pop
-- Presentation-only feel and camera state, kept in one table (Lua allows at
-- most 200 locals in this file's main chunk).
--   Feel (research/ui-feel.md): freeze frames (hitstop, with a
--   cooldown so freezes never chain), screen shake (trauma; the offset grows
--   with its square, up to SHAKE_MAX px; the HUD never shakes), hit flashes,
--   eaten meat flying into the growth bar (morsels), the feeding-streak
--   slurp ladder and HUD pops.
--   Dash afterimages (ghosts) and the bubble trail.
--   The camera pull-back: viewScale glides toward the world's scale; the
--   world canvas; adult and elder tints until their art exists.
local fx = {
    hitstop = 0, hitstopCool = 0,
    trauma = 0, SHAKE_MAX = 8,
    hitFlash = setmetatable({}, { __mode = "k" }),   -- [enemy] = seconds of white flash left
    morsels = {}, MORSEL_TIME = 0.38,                -- { wx, wy, t }
    eatStreak = 0, lastEat = -10,
    barPop = 0, lvPop = 0, barShown = 0,
    hudBarX = 0, hudBarY = 0,                        -- where morsels land (set by drawHUD)
    drawMorsels = nil,                               -- (state); set with the camera helpers
    ghosts = {}, GHOST_LIFE = 0.18, GHOST_ALPHA = 0.45, trailTimer = 0,
    viewScale = 1, worldCanvas = nil,
    scoreShown = 0,                  -- the HUD score, rolling up to the real one
    -- Swimming in water: each swimmer's smoothed velocity, lean and bob phase
    -- ([entity] = state); the parallax offset (the camera seems to follow the
    -- creature a little); near-camera motes; seabed shadows.
    swim = setmetatable({}, { __mode = "k" }),
    parX = 0, parY = 0,
    motes = {},
    SHADOW_DX = 8, SHADOW_DY = 16,   -- the seabed shadow's offset (light from the upper left)
    FORM_TINT = { nil, { 1, 0.8, 0.8 }, { 0.85, 0.62, 0.7 } },
}

local bankDir, bankTime = 0, 0
local fonts = {}
local settings = Settings.defaults()   -- player options (settings.lua); loaded in love.load

-- Input: one slot per physical key, so releasing one of two keys bound to the
-- same direction never cancels the other one, which may still be held.
local KEY_SLOT = {
    left = "leftArrow", a = "leftA",
    right = "rightArrow", d = "rightD",
    up = "upArrow", w = "upW",
    down = "downArrow", s = "downS",
}
local keys = {}
local input = { moveX = 0, moveY = 0, dash = false, bomb = false }
-- Dash and Bomb fire once per key press; a press waits here until a
-- simulation tick consumes it.
local pending = { dash = false, bomb = false }

-- On-screen prompts follow the device used most recently.
local lastDevice = "keyboard"   -- "keyboard" or "gamepad"
local padFamily = "xbox"        -- prompt family of the last gamepad used
local lastPad                   -- the last gamepad used (for rumble)
local triggerHeld = {}          -- [joystick id] = { rt = bool, lt = bool }

local function releaseAllKeys()
    for _, slot in pairs(KEY_SLOT) do keys[slot] = false end
    pending.dash, pending.bomb = false, false
end

local function axis(neg, pos)
    if neg and not pos then return -1 end
    if pos and not neg then return 1 end
    return 0
end

local function prompts()
    return Controls.PROMPTS[lastDevice == "gamepad" and padFamily or "keyboard"]
end

local function useGamepad(joystick)
    lastDevice = "gamepad"
    padFamily = Controls.family(joystick:getName())
    lastPad = joystick
end

-- A short rumble on the pad in use, where the pad and driver support it
-- and the settings' RUMBLE is on.
local function rumble(left, right, seconds)
    if settings.rumble == false then return end
    if lastDevice ~= "gamepad" or not lastPad or not lastPad:isConnected() then return end
    local okSupported, supported = pcall(lastPad.isVibrationSupported, lastPad)
    if okSupported and supported then pcall(lastPad.setVibration, lastPad, left, right, seconds) end
end

-- Reads every connected gamepad: returns the strongest movement (D-pad
-- first, then left stick) and turns trigger pulls into Dash/Bomb presses.
local function pollGamepads()
    if not love.joystick then return 0, 0 end
    local bx, by, best = 0, 0, 0
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local x = axis(js:isGamepadDown("dpleft"), js:isGamepadDown("dpright"))
            local y = axis(js:isGamepadDown("dpup"), js:isGamepadDown("dpdown"))
            if x == 0 and y == 0 then
                x, y = Controls.stick(js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty"))
            end
            local m = x * x + y * y
            if m > best then bx, by, best = x, y, m end
            if m > 0 then useGamepad(js) end

            local id = js:getID()
            local held = triggerHeld[id] or {}
            triggerHeld[id] = held
            local rt = js:getGamepadAxis("triggerright") > Controls.TRIGGER_PRESS
            local lt = js:getGamepadAxis("triggerleft") > Controls.TRIGGER_PRESS
            local d, b, body = Controls.triggerActions(rt and not held.rt, lt and not held.lt)   -- (the pad's map)
            if d then pending.dash = true; useGamepad(js) end
            if b then pending.bomb = true; useGamepad(js) end
            if body then pending.body = true; useGamepad(js) end      -- (opened in love.update)
            held.rt, held.lt = rt, lt
        end
    end
    return bx, by
end

local function now() return love.timer.getTime() end

local lcg = Util.lcg

-- The art grid: 320x240 art pixels drawn 3x, shared by the water, the menu
-- backdrop and every sprite. Helpers from util.lua.
local ART_SCALE = 3
local ART_W, ART_H = VIEW_W / ART_SCALE, VIEW_H / ART_SCALE
local hex = Util.hex
local background         -- Background (background.lua), made in love.load

-- The camera pull-back (Stage B). The simulation's world grows at each molt
-- (game.world.scale); the world is drawn into a canvas at its full size and
-- shrunk onto the screen by fx.viewScale, which glides toward the world's scale,
-- anchored at the bottom centre. Linear filtering keeps the shrunk pixel art
-- from shimmering. At scale 1 the world is drawn straight to the screen.

-- Particles, gore, sprite effects and rings live in effects.lua.
local GORE = Effects.GORE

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
    if settings.reducedMotion or not (x and y) then return end
    if fx.toView and game then x, y = fx.toView(x, y) end
    fx.shocks[#fx.shocks + 1] = { x = x, y = y, t0 = now(), k = k }
    while #fx.shocks > 6 do table.remove(fx.shocks, 1) end
end
-- The filter's canvas: love.draw draws the playfield into it, then back
-- through the shader. Off (drawn straight) with reduced motion, as all its
-- effects are, or without shaders.
-- How the 1280 x 720 view (16:9) fits a w x h window: the x scale, the x and y
-- offsets, the y scale. Fullscreen stretches it to fill the screen, whatever
-- its shape (the owner, 2026-11-30: "automatically stretch to fill the screen
-- on any sized monitor for fullscreen mode"); a window keeps the picture's
-- shape, letterboxed.
function fx.letterbox(w, h)
    w, h = w or love.graphics.getWidth(), h or love.graphics.getHeight()
    if settings.fullscreen then return w / VIEW_W, 0, 0, h / VIEW_H end
    local scale = math.min(w / VIEW_W, h / VIEW_H)
    return scale, math.floor((w - VIEW_W * scale) / 2), math.floor((h - VIEW_H * scale) / 2), scale
end

function fx.screenBegin()
    if settings.reducedMotion or not fx.screenShader() then return false end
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

-- Freeze the world for a heartbeat (a hit-stop); never chains into a stutter.
local function freeze(d)
    if fx.hitstopCool > 0 then return end
    fx.hitstop = math.max(fx.hitstop, d)
    fx.hitstopCool = d + 0.1
end

local function shake(v)
    if settings.reducedMotion then return end
    fx.trauma = math.min(1, fx.trauma + v * (settings.motion or 1))     -- the motion scale (settings.lua)
end

-- Simulation events --------------------------------------------------------
-- (Declared before the event handler, which reads both: ui is filled in
-- below, at "Kept in one table".)
local ROMAN = { "I", "II", "III", "IV", "V" }
local ui

local function handleEvent(e)
    local kind = e.kind
    if fx.SHOCK[kind] then fx.shock(e.x, e.y, fx.SHOCK[kind]) end
    local x, y = e.x, e.y
    if x == nil or y == nil then
        x, y = VIEW_W * 0.5, VIEW_H * 0.5
    end

    if kind == "shoot" then
        if e.owner == "player" then
            Sound.play("shoot")
            Effects.addSprite("muzzle_flash", "flash", x, y)
        else
            Sound.play("enemyshoot")
        end
        if e.owner == "player" then Effects.spawn(x, y, 2, MINT, 60, 2, -40) end
    elseif kind == "tide" then
        -- A risky tide named in its lamp's colour as the wave begins, with
        -- what it costs and what it pays under it.
        local def = ui.TIDES.DEFS[e.tide]
        if e.tide ~= "calm" then
            toast = { text = def.name, color = ui.LUMEN[def.lamp][2], t0 = now(), life = 3.4,
                danger = "DANGER: " .. (def.dangerShort or def.danger:upper()),
                reward = "REWARD: " .. select(2, ui.tideReward(e.tide)) }
            Sound.play("bombready")
        else
            Sound.play("pickup")
        end
    elseif kind == "currentwarn" then
        toast = { text = (e.dir > 0) and "THE CURRENT TURNS  >>>" or "<<<  THE CURRENT TURNS", color = AMBER, t0 = now() }
        Sound.play("wave", 0.6)
    elseif kind == "currentflow" then
        Sound.play("dash", 0.55)
        shake(0.2)
    elseif kind == "brood" then
        -- (e.kind is the event's own kind; the fish that burst out is e.fish.)
        local c = (e.fish == "parasite") and hex("#CFF5A6") or hex("#9BFF3C")
        Effects.spawn(x, y, 12, c, 150, 2)
        Effects.gore(x, y, 0.6)
        Sound.play("hit", 0.7)
    elseif kind == "swap" then
        -- An organ swapped (body.lua): the new card took the old one's slot and tier.
        toast = { text = Pool.def(e.to).name:upper() .. " " .. ROMAN[e.tier] .. " REPLACES " .. Pool.def(e.from).name:upper(),
            color = AMBER, t0 = now() }
    elseif kind == "rank" then
        ui.tip("families")
        -- A family rank reached (the item overhaul: families.lua).
        toast = { text = e.family .. " " .. e.rank .. ": " .. e.name:upper(), color = AMBER, t0 = now() }
        Sound.play("bombready")
        Sound.play("wave", 1.2)
        Effects.spawn(x, y, 30, AMBER, 240, 3)
    elseif kind == "graft" then                      -- a boss's part grafted on (grafts.lua)
        local d = Pool.def(e.id)
        toast = { text = "GRAFTED: " .. (d and d.name:upper() or "?"), color = AMBER, t0 = now() }
        Sound.play("bombready", 0.8)
        Effects.spawn(x, y, 40, AMBER, 280, 3)
    elseif kind == "bellhit" then                    -- the bell took a hit (graftfx.lua)
        Effects.addRing(x, y, 70, 0.3)
        Sound.play("shieldup", e.broke and 0.8 or 1.2)
    elseif kind == "bellsnap" then
        Effects.addRing(x, y, e.radius or 150, 0.35)
        Effects.spawn(x, y, 24, AMBER, 220, 3)
        Sound.play("bomb", 1.2)
    elseif kind == "belllit" then
        Effects.spawn(x, y, 10, AMBER, 90, 2)
        Sound.play("shieldup", 1.5)
    elseif kind == "overcharge" then                 -- three dash bites: overcharged
        toast = { text = "OVERCHARGED", color = AMBER, t0 = now() }
        Effects.addRing(x, y, 90, 0.3)
        Effects.spawn(x, y, 30, AMBER, 240, 3)
        Sound.play("bombready", 1.3)
    elseif kind == "lash" then                       -- a graft's tentacle lashes
        Effects.addRing(x, y, e.r or 60, 0.2)
    elseif kind == "fusion" then                     -- a pair fused, both at III (fuse.lua): its fanfare
        ui.queueFusion(e)
    elseif kind == "phantom" then
        Effects.spawn(x, y, 16, hex("#9D7FF2"), 160, 3)
        Sound.play("shieldup", 1.4)
    elseif kind == "reefstun" then
        Effects.addRing(x, y, e.radius or 200, 0.35)
    elseif kind == "crestflash" then                 -- a crest flash (the shop's Crest: crestfx.lua)
        Effects.addRing(x, y, e.radius or 90, 0.25)
        Effects.spawn(x, y, 12, ui.TAG_COLOR[e.family] or IVORY, 150, 2)
        Sound.play("hit", 1.5, fx.panX(x))
        if e.light then
            fx.crestLights = fx.crestLights or {}
            table.insert(fx.crestLights, { x = x, y = y, t0 = now(), life = e.light })
        end
    elseif kind == "sporemother" then
        Effects.spawn(x, y, 10, hex("#9BFF3C"), 120, 2)
        Sound.play("spore_puff", 1, fx.panX(x))
    elseif kind == "jet" then
        Sound.play("snipershot", 1.4)
    elseif kind == "spines" then
        Sound.play("shoot", 0.8)
    elseif kind == "coil" then
        Sound.play("snipercharge", 1.6)
    elseif kind == "lob" then
        Sound.play("pounce", 1.3)
    elseif kind == "lash" then
        Sound.play("dash", 1.5)
    elseif kind == "mortar" then
        Effects.addRing(x, y, e.radius or 70, 0.3)
        Effects.spawn(x, y, 16, hex("#FFB35C"), 220, 3)
        Effects.gore(x, y, 1.2)
        Sound.play("bomb", 1.3)
        shake(0.25)
    elseif kind == "arc" then
        Sound.play("zap", 2.2, fx.panX(x))                     -- (Light's arcs: a tiny crack)
        -- (The Spine's cards name the far end x2, y2; the others tx, ty.)
        local x2, y2 = e.tx or e.x2, e.ty or e.y2
        if x2 and y2 then fx.arcs[#fx.arcs + 1] = { x1 = x, y1 = y, x2 = x2, y2 = y2, t0 = now() } end
    -- Phase 5 (arsenal.lua): more sources of damage.
    elseif kind == "crit" then                       -- Predator's Eye
        Effects.spawn(x, y, 7, AMBER, 150, 2, -30)
        Sound.play("hit", 1.45)
    elseif kind == "arsenalburst" then
        local c = fx.BURST_COLOR[e.burst] or AMBER
        Effects.addRing(x, y, e.radius or 60, 0.22)
        Effects.spawn(x, y, 12, c, 200, 3)
        if e.burst == "bloom" or e.burst == "scent" then Effects.gore(x, y, 1.2) end
        Sound.play("kill", e.burst == "bloom" and 0.6 or 0.85)
        if e.burst == "bloom" then shake(0.2) end
    elseif kind == "flare" then                      -- Flare Gland: kept faint (photosensitivity)
        flash = math.max(flash, 0.06)
        Sound.play("shieldup", 0.7)
    elseif kind == "reefheart" then
        Effects.addRing(x, y, e.radius or 160, 0.3)
        Effects.spawn(x, y, 20, CORAL, 230, 3)
        Sound.play("bomb", 1.4)
        shake(0.15)
    elseif kind == "plant" then                      -- Anemone Seed
        Effects.spawn(x, y, 8, MINT, 80, 2, -20)
        Sound.play("pickup", 0.8)
    -- Pack Hunter's lunge. (It was "shadow", the leviathan's own event, so a
    -- crossing leviathan drew a bolt with no end and crashed: playtest
    -- 2026-11-30, main.lua drawArcs.)
    elseif kind == "packshadow" then
        fx.arcs[#fx.arcs + 1] = { x1 = x, y1 = y, x2 = e.tx, y2 = e.ty, t0 = now(), shadow = true }
        Effects.gore(e.tx, e.ty, 0.8)
        Sound.play("dash", 1.3)
    elseif kind == "leviathan" then                  -- Leviathan's Call
        fx.leviathan = { x = x, y = y, width = e.width or 110, t0 = now() }
        Sound.play("bomb", 0.55)
        shake(0.5)
        rumble(0.8, 1, 0.3)
    elseif kind == "vent" then                       -- Hydrothermal Vent
        Effects.spawn(x, y, 14, fx.EMBER, 260, 3, -200)
        Sound.play("bomb", 1.7)
    elseif kind == "undertow" then                   -- Undertow (keystone): a shot turns back
        Effects.addRing(x, y, 26, 0.18)
        Effects.spawn(x, y, 8, fx.INK, 160, 2)
        Sound.play("pickup", 0.7)
    elseif kind == "livingjaw" then                  -- Living Jaw (keystone): a phantom strike
        Effects.addRing(x, y, 70, 0.25)
        Sound.play("dash", 0.55)
    elseif kind == "thrallrise" then                 -- Thrall (keystone): a kill rises, mint
        Effects.spawn(x, y, 14, MINT, 150, 3)
        Effects.addRing(x, y, 30, 0.2)
        Sound.play("shieldup", 1.6)
    elseif kind == "meatshield" then                 -- Meat Shield (keystone): purse meat takes the hit
        Effects.gore(x, y, 1.6)
        Effects.addRing(x, y, 120, 0.3)
        Sound.play("shieldbreak", 1.25)
        shake(0.25)
    elseif kind == "cloak" then                      -- Vampire Squid
        Effects.addRing(x, y, e.radius or 120, 0.35)
        Effects.spawn(x, y, 30, fx.INK, 180, 4)
        Sound.play("dash", 0.6)
        Sound.play("hit", 1.9)
    elseif kind == "caustic" then
        if e.bubble then Effects.addSprite("cardfx_bits", "bubble_pop", x, y, false, 0, { glow = 0.9 }) end   -- (an Acid Bubble bursting: art job 7)
        Effects.spawn(x, y, 10, MINT, 140, 2)
        Sound.play("acid_sizzle", 1, fx.panX(x))
    elseif kind == "ghost" then
        Effects.spawn(x, y, 5, IVORY, 90, 2)
    elseif kind == "rebound" then
        Effects.spawn(x, y, 3, MINT, 70, 2)
    elseif kind == "pilotblock" then
        Effects.spawn(x, y, 8, IVORY, 120, 2)
        Sound.play("hit", 1.3)
    elseif kind == "baitnip" then
        Effects.gore(x, y, 0.25)
    elseif kind == "coldlight" then
        fx.coldFlash = now()
        Sound.play("bombready", 0.7)
    elseif kind == "kill" then
        fx.dissolveFrom(e.enemy)                        -- its body burns away (fx.drawDying)
        -- The chain climbs the kill sound up to an octave.
        Sound.play("kill", 1 + math.min(game and game.chain or 0, 30) / 30)
        if e.type == "drone" or e.type == "diver" then
            Effects.addSprite("explosion_small", "burst", x, y)
            Effects.gore(x, y, 1)
        else
            Effects.addSprite("explosion_medium", "burst", x, y)
            Effects.gore(x, y, 1.6)
        end
        if e.type == "mothership" then
            Sound.motherActive = false
            Sound.stopHum()
            Effects.gore(x, y, 3.5)
            freeze(0.05)
            shake(0.3)
        end
    elseif kind == "mothership" then
        Sound.motherActive = true
    elseif kind == "mothergone" then
        Sound.motherActive = false
        Sound.stopHum()
    elseif kind == "dive" then
        Sound.play("enemy_dive", 1, fx.panX(x))                -- (a fish attacking you: its own sound)
    elseif kind == "warp" then
        Sound.play("warp")
    elseif kind == "entrywarn" then
        -- A flight is about to swim in here (swarm.lua queueFlight): a whoosh
        -- from its side.
        Sound.play("entry_whoosh", 1, fx.panX(x))
        fx.entryWarns[#fx.entryWarns + 1] = { x = x, y = y, side = e.side, path = e.path, t0 = now(), dur = e.t or 0.8 }
    elseif kind == "snipercharge" then
        Sound.play("snipercharge")
    elseif kind == "snipershot" then
        Sound.play("snipershot")
        Effects.spawn(x, y, 3, GORE.blood, 90, 2)
    elseif kind == "pickup" then
        -- Eating: each bite in a feeding streak slurps a note higher, and
        -- the morsel flies into the growth bar.
        local t = now()
        fx.eatStreak = (t - fx.lastEat < 0.6) and math.min(fx.eatStreak + 1, 14) or 0
        fx.lastEat = t
        Sound.play("pickup", 2 ^ (fx.eatStreak / 12))
        Effects.addSprite("scrap_sparkle", "sparkle", x, y)
        if settings.reducedMotion then
            fx.barPop = math.min(1, fx.barPop + 0.35)    -- straight into the bar
        elseif e.kind ~= "shield" and #fx.morsels < 40 then
            fx.morsels[#fx.morsels + 1] = { wx = x, wy = y, t = 0 }
        end
    elseif kind == "aurapulse" then
        fx.auraAt = now()                              -- the Anglerfish's aura swells (fx.drawAnglerAura)
    elseif kind == "skippearls" then
        -- A skip, or Calm Waters, at full chitin pays Pearls.
        toast = { text = "+" .. (e.pearls or 0) .. " PEARLS", color = AMBER, t0 = now() }
        Sound.play("pickup", 1.3)
    elseif kind == "moltpick" then
        -- The molt (the design review, 2026-11-30): the creature grows into the
        -- next depth, and a pick of four opens with it. A low
        -- bell and a chime, a shake, a flash, a shockwave (fx.SHOCK), and the
        -- pick screen's MOLT banner swells in (drawDraft).
        Sound.play("levelup", 0.6)
        Sound.play("bombready", 0.8)
        shake(0.3)
        flash = math.max(flash, 0.3)
        fx.moltAt = now()
    elseif kind == "levelup" then
        -- A bell, a "+1 LVL" that glows and drifts off, and a wave of light
        -- down the creature's body as it ripples (fx.levelGlow).
        Sound.play("levelup")
        fx.lvPop, fx.barPop = 1, 1
        fx.levelGlow = 1
        local last = fx.levelTexts[#fx.levelTexts]
        if last and now() - last.t0 < 0.25 then
            last.n = last.n + 1                         -- several levels at once: one "+2 LVL"
        else
            fx.levelTexts[#fx.levelTexts + 1] = { wx = x, wy = y, t0 = now(), n = 1 }
        end
        Effects.spawn(x, y, 14, MINT, 140, 2, -60)
        Effects.spawn(x, y, 8, IVORY, 110, 2, -80)
    elseif kind == "bite" then
        -- A dash bite: a growl as it pounces, the prey torn apart, and the
        -- meat (four times a pickup's) streaming into the growth bar.
        if now() - (fx.lastPounce or -1) > 0.08 then
            Sound.play("pounce")
            fx.lastPounce = now()
        end
        Effects.gore(x, y, 1.8)
        freeze(0.03)
        shake(0.12)
        local m = e.meat or 0
        if m > 0 then
            -- Make the bonus plain: "+N MEAT  X4 FEAST" joins the stream under
            -- the growth bar with a bling (bites in one dash add up), and
            -- big amber morsels fly into the bar.
            fx.addFeast(m)
            fx.barPop = 1
            if not settings.reducedMotion then
                for k = 1, math.min(m, 8) do
                    if #fx.morsels >= 40 then break end
                    fx.morsels[#fx.morsels + 1] = { wx = x + (k - 4) * 5, wy = y + ((k % 2) * 2 - 1) * 4,
                        t = -0.03 * k, feast = true }
                end
            end
        end
    elseif kind == "barbs" then
        Effects.spawn(x, y, 10, IVORY, 220, 2)
    elseif kind == "ink" then
        Effects.spawn(x, y, 18, VOID, 120, 4, -30)
        Sound.play("ink_whoosh", 1, fx.panX(x))
    elseif kind == "shieldup" then
        Sound.play("shieldup")
        Effects.addSprite("scrap_sparkle", "sparkle", x, y)
        Effects.spawn(x, y, 14, MINT, 160, 3)
    elseif kind == "bossenter" then
        ui.tip("boss")
        toast = { text = (e.name or "BOSS"):upper(), color = CORAL, t0 = now() }
        Sound.play("wave", 0.6)
        shake(0.45)
        rumble(0.6, 0.8, 0.5)
    elseif kind == "bosstell" and e.rig == "eel" then
        Sound.duck(0.7, 0.5)                                   -- (the music dips under a tell)
        -- The eel's voice (deep, throaty): its jaw's creak, the lunge's
        -- coil, the gulp's suction.
        local mv = e.move
        if mv == "lunge" or mv == "lungefeed" or mv == "lungefeed2" then Sound.play("eel_coil")
        elseif mv == "gulp" or mv == "engulf" then Sound.play("eel_gulp")
        elseif mv == "coil" then Sound.play("eel_creak", 0.8)
        else Sound.play("eel_creak") end
    elseif kind == "bosstell" and e.rig == "squid" then
        Sound.duck(0.7, 0.5)
        -- The squid's (its clock ticks the rest: squidtick): the spear's
        -- whine, the ball's and the ink's suck, the jet's pressure.
        local mv = e.move
        if mv == "spear" or mv == "gaze" then Sound.play("squid_whine")
        elseif mv == "ball" or mv == "ink" or mv == "inklanes" or mv == "beak" then Sound.play("squid_suck")
        elseif mv == "lunge" then Sound.play("eel_coil", 1.25)
        elseif mv == "jet" then Sound.play("eel_coil", 1.25) end
    elseif kind == "squidtick" then
        Sound.duck(0.75, 0.3)
        Sound.play("squid_tick", e.last and 1.5 or 1)
    elseif kind == "bosstell" then
        Sound.duck(0.7, 0.5)
        -- (the jellyfish's tells their own: its charge gathering, its overcharge)
        local mv = e.move
        if mv == "overcharge" or (mv == "spin" and e.live) then Sound.play("overcharge")
        elseif mv == "lash" or mv == "double" or mv == "grab" then Sound.play("jelly_charge")
        else Sound.play("snipercharge", 0.8) end
    elseif kind == "jellycrack" then                     -- a lash's crack
        Sound.play("zap", 1.3)
    elseif kind == "jellyzap" then                       -- the overcharge spent: the discharge
        Sound.play("zap", 0.8)
        flash = math.max(flash, 0.08)
    elseif kind == "bossfire" then
        Sound.play("enemyshoot", 0.8)
    elseif kind == "bosshit" then
        fx.bossFlash = 0.6
        Effects.gore(x, y, 0.5)
        Sound.play("hit", 0.8)
    elseif kind == "bossblock" then
        if e.parry then                                  -- a parry: a dash bite on a limb mid-strike
            Effects.addRing(x, y, 120, 0.35)
            Effects.spawn(x, y, 22, IVORY, 320, 3)
            Effects.spawn(x, y, 10, fx.EMBER, 220, 2)
            toast = { text = "PARRIED", color = AMBER, t0 = now() }
            Sound.play("parry"); Sound.duck(0.6, 0.08)
            flash = math.max(flash, 0.12)
            freeze(0.08)
            shake(0.35)
        else
            Effects.spawn(x, y, 3, IVORY, 120, 2)
            Sound.play("hit", 1.9)
        end
    elseif kind == "closedodge" then                     -- a dash through a strike as it lands
        Effects.addRing(x, y, 90, 0.3)
        Effects.spawn(x, y, 14, MINT, 260, 2)
        toast = { text = "CLOSE DODGE", color = MINT, t0 = now() }
        Sound.play("closedodge")
        freeze(0.05)
    elseif kind == "bosspart" then
        Sound.play("bomb")
        if e.boss then fx.breakPart(e.boss, e.boss.parts[e.part], 1) end
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.gore(x, y, 3)
        freeze(0.06)
        shake(0.4)
        rumble(0.7, 0.9, 0.2)
    elseif kind == "bossarmor" then                    -- (its armor took the hit: bosskit.lua)
        Effects.spawn(x, y, 3, IVORY, 110, 2)
        Sound.play("hit", 1.4)
    elseif kind == "armorcrack" then                   -- a Jaw cracked a boss's armor off (bosskit.lua)
        Effects.addRing(x, y, 110, 0.25)
        Effects.spawn(x, y, 16, IVORY, 260, 3)
        Sound.play("parry", 0.8)
    elseif kind == "channelbite" then                  -- a dash bite on a channelling boss
        Effects.addRing(x, y, 70, 0.2)
        Sound.play("zap", 1.6)
    elseif kind == "swallowed" then                    -- the gulper's snap caught the creature (gulper.lua)
        Sound.play("eel_gulp", 0.8); Sound.duck(0.5, 0.3)
        Effects.addRing(x, y, 120, 0.3)
        toast = { text = "SWALLOWED: DASH TO BITE OUT", color = CORAL, t0 = now() }
        shake(0.5)
        rumble(0.7, 0.9, 0.4)
    elseif kind == "swallowburst" then                 -- it bit its way out
        Effects.gore(x, y, 3, Effects.world)
        Effects.addRing(x, y, 200, 0.45)
        toast = { text = "BURST OUT", color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        flash = math.max(flash, 0.16)
        freeze(0.1)
        shake(0.5)
    elseif kind == "channelbreak" then                 -- three: the channel broken, the boss stunned and open
        Effects.addRing(x, y, 160, 0.4)
        Effects.spawn(x, y, 28, MINT, 340, 3)
        toast = { text = "BROKEN", color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        flash = math.max(flash, 0.14)
        freeze(0.1)
        shake(0.4)
    elseif kind == "bossenrage" then                   -- the channel completed: it enrages
        toast = { text = "ENRAGED", color = CORAL, t0 = now() }
        Sound.play("bossdeath", 1.6)
        shake(0.3)
    elseif kind == "bossmarks" then                    -- a salvo of marks is coming
        Sound.play("tell_mine", 1.2)
    elseif kind == "markburst" then
        Sound.play("zap", 1.8)
    elseif kind == "bossbeams" then
        Sound.play("overcharge", 0.7)
    elseif kind == "bossvolley" then
        Sound.play("tell_pulse", 0.8)
    elseif kind == "laneburst" then
        Sound.play("zap", e.look == "ink" and 0.8 or 1.5)
    elseif kind == "jellycurtain" then
        Sound.play("jelly_charge", 1.3)
    elseif kind == "bosssummon" then
        Effects.addRing(x, y, 50, 0.25)
        Sound.play("warp", 0.7)
    elseif kind == "bossphase" then
        Sound.play("bombready", 0.7)
        flash = math.max(flash, 0.12)
        shake(0.3)
    elseif kind == "bosscharge" then
        Sound.play("pounce", 0.8)
        shake(0.2)
    -- The content pass: mines, hooks, shoals, rifts, elites, the shadow.
    elseif kind == "minefuse" or kind == "hooklock" then
        Sound.play(kind == "minefuse" and "tell_mine" or "tell_hook")
    elseif kind == "mineburst" then
        Sound.play("bomb", 0.5)
        shake(0.12)
    elseif kind == "hookrush" or kind == "riftstrike" then
        Sound.play("pounce", 1)
        shake(kind == "riftstrike" and 0.2 or 0.1)
    elseif kind == "scatter" or kind == "blink" then
        Sound.play("warp", 0.6)
    elseif kind == "congasplit" then                       -- (a Conga chain cut: the fish behind leads)
        Sound.play("warp", 0.5, fx.panX(x))
        Effects.addRing(x, y, 26, 0.18)
    elseif kind == "rifttell" then
        Sound.play("dive", 0.6)
    -- The new attackers (attackers.lua).
    elseif kind == "lobthrow" or kind == "ambushrise" then
        Sound.play("enemy_dive", kind == "lobthrow" and 1.3 or 0.8, fx.panX(x))
    elseif kind == "lobburst" then
        if not e.harmless then Sound.play("bomb", 0.45); shake(0.1) end
        -- (Its burst, bombardier_sac's, sized to its ring: the art fills 58 px.)
        Effects.addSprite("bombardier_sac", "burst", x, y, false, 0,
            { k = (e.r or 58) / 58, alpha = 0.75, glow = fx.light.glow })
    elseif kind == "pulsecharge" or kind == "beamcharge" or kind == "ambushtell" then
        -- (each attack's tell its own: research/sound-design.md, Tier 1)
        Sound.play((kind == "pulsecharge" and "tell_pulse") or (kind == "beamcharge" and "tell_beam") or "tell_ambush")
    elseif kind == "pulsering" or kind == "beamfire" then
        Sound.play("snipershot", kind == "pulsering" and 0.7 or 0.5)
        if kind == "beamfire" then shake(0.08) end
    elseif kind == "ambushstrike" then
        Sound.play("pounce", 1)
        shake(0.2)
    elseif kind == "sweepwarn" then
        Sound.play("entry_whoosh", 0.9, fx.panX(x))
    elseif kind == "pilferin" or kind == "pilfer" then
        Sound.play("enemy_dive", kind == "pilfer" and 1.6 or 1.2, fx.panX(x))
    elseif kind == "pilferescape" then
        if (e.loot or 0) > 0 then Sound.play("hit", 0.5) end
    elseif kind == "broodswell" then
        Sound.play("tell_brood")
    elseif kind == "cloud" then
        Sound.play("hit", 0.6)
    elseif kind == "shadow" or kind == "gapetell" then
        Sound.play("bombready", kind == "shadow" and 0.5 or 0.9)
    elseif kind == "gape" then
        Sound.play("bossdeath", 0.8)
        shake(0.7)
        flash = math.max(flash, 0.25)
    elseif kind == "bossslam" then
        Sound.play("bomb", 0.8)
        shake(0.45)
        Effects.spawn(x, y, 22, CORAL, 260, 3)
    elseif kind == "bossdead" then
        -- It breaks apart (playtest 2026-11-29): every part still on it
        -- (the core, any armour) shatters into chunks, under a white flash,
        -- two shockwaves and a rainbow burst, as its meat cloud bursts out.
        toast = { text = (e.name or "BOSS"):upper() .. " FALLS", color = AMBER, t0 = now() }
        Sound.play("bossdeath")
        fx.bossFellAt = now()
        local b = e.boss
        if b then
            for _, part in ipairs(b.list) do
                if part.core or not part.dead then fx.breakPart(b, part, 1.5) end
            end
        end
        Effects.gore(x, y, 5)
        Effects.gore(x - 50, y + 10, 3)
        Effects.gore(x + 50, y + 10, 3)
        Effects.spawn(x, y, 40, IVORY, 320, 3)
        for k = 0, 11 do Effects.spawn(x, y, 5, { fx.rainbow(k / 12) }, 460, 3, 40) end
        Effects.addRing(x, y, 300, 0.55)
        Effects.addRing(x, y, 160, 0.3)
        flash = math.max(flash, 0.45)
        freeze(0.2)
        shake(1.0)
        rumble(1, 1, 0.8)
    elseif kind == "locked" then
        fx.lockedAt = now()
        Sound.play("hit", 0.6)
    elseif kind == "rupture" then
        Effects.gore(x, y, 1.2)
        Effects.addRing(x, y, e.radius or 60, 0.2)
        Sound.play("kill", 0.7)
    elseif kind == "plague" then
        Effects.spawn(x, y, 6, VIOLET, 60, 2, -20)
    elseif kind == "pulse" then
        Effects.addRing(x, y, e.radius or 150, 0.3)
        Effects.spawn(x, y, 24, { 1, 0.45, 0.8 }, 260, 3)
        Sound.play("bomb", 1.3)
        flash = math.max(flash, 0.1)
        shake(0.3)
    elseif kind == "beat" then                       -- Pounding Heart: the beat (a stand-in cue)
        Effects.addRing(x, y, 44, 0.2)
        Sound.play("bombready", 0.8)
    elseif kind == "refund" then
        Effects.spawn(x, y, 8, MINT, 120, 2)
        Sound.play("bombready", 1.5)
    elseif kind == "lurecast" then
        Sound.play("dash", 1.45)                          -- the Anglerfish flicks a lure out
    elseif kind == "lurebite" then
        Effects.gore(x, y, 0.6)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Sound.play("hit", 1.25)
    elseif kind == "lureblock" then
        Effects.spawn(x, y, 6, AMBER, 110, 2, -20)
        Sound.play("pickup", 1.6)
    elseif kind == "ventrumble" then                    -- (a vent about to erupt: attackers.lua)
        ui.tip("vent")
        Sound.play("tell_vent", nil, fx.panX(x))
    elseif kind == "venterupt" then
        Sound.play("vent_erupt", nil, fx.panX(x))
        shake(0.12)
    elseif kind == "raycharge" then                     -- (an Electric Ray charging: attackers.lua)
        Sound.play("tell_ray", nil, fx.panX(x))
    elseif kind == "rayfire" then
        ui.tip("ray")
        Sound.play("ray_line", nil, fx.panX(x))
        shake(0.15)
    elseif kind == "convoy" then                        -- (a Convoy's carrier sets out: attackers.lua)
        ui.tip("convoy")
        toast = { text = "A CARRIER CROSSES", color = AMBER, t0 = now() }
        Sound.play("convoy_horn", nil, fx.panX(x))
    elseif kind == "convoyescape" then
        toast = { text = "THE CARRIER GOT AWAY", color = CORAL, t0 = now() }
        Sound.play("warp", 0.6, fx.panX(x))
    elseif kind == "convoyloot" then
        toast = { text = "ITS HOLD: A FREE UPGRADE", color = MINT, t0 = now() }
        Sound.play("levelup", 0.8)
        Effects.gore(x, y, 2)
    elseif kind == "latch" then                         -- (a Latcher clinging: attackers.lua)
        Sound.play("latch_on", nil, fx.panX(x))
        ui.tip("latch")
    elseif kind == "unlatch" then
        Sound.play("latch_off", nil, fx.panX(x))
        Effects.spawn(x, y, 4, IVORY, 140, 2)
    elseif kind == "descent" then                       -- (an event taken between depths: descent.lua)
        toast = { text = Descent.DEFS[e.id].name, color = AMBER, t0 = now() }
        Sound.play("pickup")
    elseif kind == "biome" then                         -- (a new depth's first wave: waves.lua Waves.BIOMES)
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("tell_pulse", 0.7)
    elseif kind == "carcassbite" then                   -- (a dash bite into the Whale Fall: attackers.lua)
        fx.carcassBite = now()
        Sound.play("eel_gulp", 0.9, fx.panX(x))
        Effects.spawn(x, y, 10, CORAL, 170, 3)
        Effects.spawn(x, y, 6, AMBER, 120, 2)
        shake(0.12)
    elseif kind == "netdrop" then                       -- (a Ghost Net sinks in: attackers.lua)
        Sound.play("entry_whoosh", 0.6, fx.panX(x))
        ui.tip("net")
    elseif kind == "netcatch" then                      -- (a fish caught in it)
        Effects.spawn(x, y, 3, IVORY, 60, 2)
    elseif kind == "nettear" then                       -- (a dash tears through it)
        Sound.play("latch_off", 1, fx.panX(x))
        Effects.spawn(x, y, 12, IVORY, 180, 2)
        shake(0.1)
    elseif kind == "seeps" then                         -- (the Cold Seep's columns: attackers.lua)
        ui.tip("seep")
    elseif kind == "seepride" then                      -- (a dash carried up a column)
        Sound.play("ink_whoosh", 0.9, fx.panX(x))
        Effects.spawn(x, y, 10, IVORY, 160, 2)
    elseif kind == "baitball" then                      -- (the Sardine Run's ball streams in: attackers.lua)
        Sound.play("entry_whoosh", 0.8, fx.panX(x))
        ui.tip("sardines")
    elseif kind == "scavenge" then                      -- (a scavenger settles on the carcass)
        Effects.spawn(x, y, 3, MINT, 60, 2)
        ui.tip("whale")
    elseif kind == "champion" then                      -- (a depth's champion arrives: champions.lua)
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("wave", 0.8)
        shake(0.35)
        ui.tip("champion")
    elseif kind == "championdown" then
        toast = { text = "CHAMPION EATEN", color = MINT, t0 = now() }
        Sound.play("bossdeath", 0.7)
        Effects.gore(x, y, 2.5)
        shake(0.5)
    elseif kind == "championtell" then
        Sound.play((e.move == "lunge") and "tell_hook" or ((e.move == "flare") and "snipercharge" or "tell_pulse"), 0.9, fx.panX(x))
    elseif kind == "championtoll" then
        Sound.play("bomb", 0.55, fx.panX(x))
    elseif kind == "championflare" then
        Sound.play("snipershot", 0.9, fx.panX(x))
    elseif kind == "championlunge" then
        Sound.play("pounce", 0.9, fx.panX(x))
    elseif kind == "chaindrift" then                    -- (a Chain pair leaving its slots: attackers.lua)
        ui.tip("chain")
        Sound.play("tell_chain", nil, fx.panX(x))
    elseif kind == "chainlive" then
        Sound.play("chain_live", nil, fx.panX(x))
    elseif kind == "coilrear" then                      -- (a Coiler rearing in its slot: attackers.lua)
        Sound.play("tell_coil", nil, fx.panX(x))
    elseif kind == "coilstart" then
        ui.tip("coil")
        Sound.play("coil_ring", nil, fx.panX(x))
    elseif kind == "coilbreak" then                     -- (dashed out of its ring)
        Sound.play("coil_break", nil, fx.panX(x))
        Effects.addRing(x, y, 40, 0.2)
    elseif kind == "mend" then                          -- (a Cleaner Wrasse mending a fish: attackers.lua)
        Effects.spawn(x, y, 2, MINT, 60, 2)
    elseif kind == "mendstart" then
        ui.tip("mend")
        Sound.play("mend", nil, fx.panX(x))
    elseif kind == "shellreflect" then                -- (an elder's shell turns a glob back: game.lua)
        Sound.play("shell_reflect", nil, fx.panX(x))
    elseif kind == "shellcrack" then                    -- (a Shieldback's shell cracked open by spit)
        Sound.play("shell_crack", nil, fx.panX(x))
        Effects.spawn(x, y, 10, IVORY, 200, 3)
    elseif kind == "shieldblock" then                   -- (a glob glancing off a Shieldback's shell)
        ui.tip("shell")
        Sound.play("shell_glance", nil, fx.panX(x))
        Effects.spawn(x, y, 4, IVORY, 120, 2)
        for _, a in ipairs(game and game.aliens or {}) do
            if a.type == "shieldback" and math.abs(a.cx - x) < a.w and math.abs(a.cy - y) < a.h then fx.shellFlash[a] = now() end
        end
    elseif kind == "absorb" then
        -- The Deepshell swallows a shot (or a bitten fish) and loads a shell.
        Effects.spawn(x, y, 8, AMBER, 120, 2, -30)
        Sound.play("pickup", 1.2 + 0.15 * (e.charges or 1))
    elseif kind == "shell" then
        Sound.play("bomb", 1.5)
        Effects.spawn(x, y, 14, AMBER, 200, 3, 40)
        shake(0.12)
        rumble(0.4, 0.6, 0.1)
    elseif kind == "frenzybite" then
        -- A frenzied fish tears into its neighbour.
        Effects.gore(x, y, 0.7)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Sound.play("hit", 0.75)
    elseif kind == "frenzy" then
        Effects.spawn(x, y, 10, fx.EMBER, 120, 2, -40)
        Sound.play("snipercharge", 1.5)
    elseif kind == "paralyse" then
        Effects.spawn(x, y, 8, IVORY, 90, 2, -20)
        Sound.play("shieldup", 1.6)
    elseif kind == "combo" then
        comboPop = 1
        shake(0.1)
    elseif kind == "hit" then
        Sound.play("hit")
        Effects.addSprite("hit_spark", "spark", x, y)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Effects.spawn(x, y, 3, GORE.blood, 90, 2, 80)
    elseif kind == "shieldbreak" then
        Sound.play("shieldbreak")
        Sound.duck(0.7, 0.15)                                  -- (a hit on you: the music dips)
        Effects.addSprite("deflector", "break", x, y, false, fx.rig and (fx.rig.heading - fx.UP) or nil,
            { k = fx.growK })                                  -- (as big as the creature has grown)
        Effects.spawn(x, y, 18, MINT, 215, 3)
        Effects.spawn(x, y, 8, IVORY, 150, 2)
        freeze(0.08)
        shake(0.5)
    elseif kind == "rescue" then
        Sound.play("rescue")
    elseif kind == "bomb" then
        Sound.play("bomb")
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.addRing(x, y, e.radius or 260, 0.45)
        -- Kept gentle and brief: big full-screen flashes are harsh and can
        -- affect photosensitive players. Living Carapace's free blasts can
        -- come often, so theirs is fainter still.
        flash = e.rescue and 0.28 or (e.free and 0.08 or 0.18)
        Effects.gore(x, y, 3)
        shake(0.35)
    elseif kind == "jaw" then
        Sound.play("dash")
        Effects.spawn(x, y, 8, GORE.blood, 160, 3)
        rumble(0.5, 0.7, 0.15)
    elseif kind == "jawbite" then
        -- The second jaw closes on everything around it.
        Sound.play("bomb")
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.addRing(x, y, e.radius or 120, 0.3)
        flash = math.max(flash, 0.1)
        Effects.gore(x, y, 3.2)
        freeze(0.06)
        shake(0.35)
        rumble(0.8, 1.0, 0.2)
    elseif kind == "dashburst" then
        if e.gorge then
            Sound.play("bomb")
            flash = math.max(flash, 0.12)
            Effects.gore(x, y, 3.5)
            freeze(0.07)
            shake(0.4)
            rumble(0.8, 1.0, 0.2)
        else
            Sound.play("kill")
            Effects.gore(x, y, 1.2)
            shake(0.08)
        end
        if e.ang then                                  -- the Eel's snap (fx.drawSnaps)
            fx.snaps[#fx.snaps + 1] = { x = x, y = y, ang = e.ang, half = e.half or 0.6, r = e.radius or 150,
                gorge = e.gorge, t0 = now() }
        else
            Effects.addRing(x, y, e.radius or 80, e.gorge and 0.35 or 0.2)
        end
    elseif kind == "gorge" then
        Sound.play("bombready")
        Effects.spawn(x, y, 16, GORE.blood, 140, 3, -40)
    elseif kind == "molt" then
        local name = (e.form == 3) and "LEVIATHAN" or "ADULT"
        toast = { text = "MOLT: " .. name .. " FORM", color = AMBER, t0 = now() }
        Sound.play("wave")
        flash = math.max(flash, 0.2)
        Effects.spawn(x, y, 40, MINT, 300, 3)
        Effects.spawn(x, y, 24, IVORY, 220, 2)
        freeze(0.1)
        shake(0.5)
        rumble(0.7, 0.9, 0.35)
    elseif kind == "bombready" then
        Sound.play("bombready")
    elseif kind == "dash" then
        Sound.play("dash")
        if fx.rig then
            local d = e.dirX or 0
            fx.rig.kickSide = (d < 0 and -1) or (d > 0 and 1) or -fx.rig.kickSide
            fx.rig.kick = 1
        end
        dashFx = { start = now(), dirX = e.dirX or 0 }
        -- A burst of rising bubbles where the dash left from.
        Effects.spawn(x, y, 10, IVORY, 110, 2, -80)
        Effects.spawn(x, y, 5, MINT, 150, 3, -60)
        rumble(0.35, 0.55, 0.12)
    elseif kind == "dashghost" then
        if sprites then
            local art = playerArt(game)
            local anim, frame, flip = playerPose(now(), art)
            local st = game.player and fx.swim[game.player]
            local rot = st and st.lean or 0
            if fx.rig and fx.rig.art == art then
                anim, frame, flip = "idle", sprites:frameAt(art, "idle", now()), false
                rot = fx.rig.heading - fx.UP
            end
            fx.ghosts[#fx.ghosts + 1] = { x = x, y = y, anim = anim, frame = frame, flip = flip, age = 0,
                art = art, rot = rot }
        end
    elseif kind == "theme" then                         -- a themed wave begins (waves.lua THEMES): its banner
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("tell_pulse", 0.8)
    elseif kind == "wave" then
        Sound.motherActive = false                         -- a crossing mothership leaves with the wave
        Sound.stopHum()
        Sound.play("wave")
        Effects.spawn(x, y, 12, IVORY, 145, 3)
    elseif kind == "splash" then
        Effects.spawn(x, y, 5, MINT, 120, 2)
    elseif kind == "sporering" then
        Sound.play("spore_puff", 0.8, fx.panX(x))
        Effects.spawn(x, y, 16, MINT, 200, 2)
    elseif kind == "victory" then
        fx.bankRun()
        Sound.play("wave")
        Effects.gore(x, y, 4)
        Effects.spawn(x, y, 24, MINT, 220, 3)
    elseif kind == "gameover" then
        fx.bankRun()
        Sound.motherActive = false
        Sound.stopHum()
        Sound.play("gameover")
        Sound.play("shieldbreak", 0.7)
        fx.shatterCreature(game, x, y)
        Effects.addSprite("hurt_burst", "burst", x, y)
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.gore(x, y, 3)
        Effects.spawn(x, y, 14, MINT, 170, 2)
        shake(0.7)
    end
end

-- Drawing helpers ----------------------------------------------------------
-- Text roles (art/STYLE.md, "UI standard"): the caps pixel font for the HUD,
-- labels, buttons and minor headings (hud, mid); the mixed-case small font
-- for body copy and small print (body, small); the large font for headings
-- (big). All at 3x. Vector fonts stand in when the art cannot load.
local function buildFonts()
    local caps = sprites and sprites:font("font_pixel")
    local small = sprites and sprites:font("font_pixel_small")
    local large = sprites and sprites:font("font_pixel_large")
    if caps and small and large then
        fonts.hud, fonts.mid = caps, caps
        fonts.body, fonts.small = small, small
        fonts.big = large
        fonts.pixel = true
        return
    end
    fonts.hud   = love.graphics.newFont(19)
    fonts.body  = love.graphics.newFont(17)
    fonts.small = love.graphics.newFont(14)
    fonts.mid   = love.graphics.newFont(26)
    fonts.big   = love.graphics.newFont(48)
    fonts.pixel = false
end

-- The UI kit (art/STYLE.md, "UI standard"): bone panels and buttons, the jaw
-- focus cursor, bars, pips and shadowed text. Each draws a plain shape when
-- the art is missing. Kept in one table (main.lua's chunk is near Lua's
-- 200-local limit).
ui = { footerKey = nil, footerText = nil,
    settingsOpen = false, settingsFocus = 1 }

-- Motion gates for reduced motion: ui.wave is a -1..1 pulse that holds at 1
-- (steady, fully lit) when motion is reduced; ui.t() is the animation clock,
-- held at 0 (first frame) when motion is reduced.
function ui.wave(speed, phase)
    if settings.reducedMotion then return 1 end
    return math.sin(now() * speed + (phase or 0))
end

function ui.t()
    return settings.reducedMotion and 0 or now()
end

-- Menu motion (research/ui-feel.md). All of
-- it holds still under reduced motion.

-- Ease-out with overshoot (0..1 -> 0..1, peaking a little past 1).
function ui.back(k)
    k = math.max(0, math.min(1, k))
    local c1 = 1.70158
    return 1 + (c1 + 1) * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end

-- A panel's pop-in scale since t0: 0.86 -> 1 with a small overshoot.
function ui.pop(t0)
    if settings.reducedMotion then return 1 end
    return 0.86 + 0.14 * ui.back((now() - (t0 or 0)) / 0.32)
end

-- Tilted layers: content drawn crisp (nearest) into its own canvas at the
-- window's pixel density, then drawn smoothly (linear) with a lean, a scale
-- and a drop shadow that is the same canvas darkened.
-- Rotating pixel art directly with nearest sampling shears it.
-- fn(a, b, c) draws the content at its usual absolute position (x, y, w, h).
ui.layers = {}
ui.LAYER_MARGIN = 44                      -- room for jaw cursors and wobble
-- look (optional, a card's): { variant, tx, ty, holes, dim } draws the layer
-- through the card shader (fx.CARD_SHADER): the variant's effect over the
-- whole card, a tilt toward tx/ty, holes (rects) left unshaded, dimmed by dim.
function ui.layer(key, x, y, w, h, fn, a, b, c, rot, sc, dy, lift, alpha, look)
    local m, k = ui.LAYER_MARGIN, ui.screenScale or 1
    local cw, ch = math.ceil((w + 2 * m) * k), math.ceil((h + 2 * m) * k)
    local L = ui.layers[key]
    if not L or L.w ~= cw or L.h ~= ch then
        L = { canvas = love.graphics.newCanvas(cw, ch), w = cw, h = ch }
        L.canvas:setFilter("linear", "linear")
        ui.layers[key] = L
    end
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.setCanvas(L.canvas)
    -- Drop the screen's letterbox scissor before clearing: a clear obeys the
    -- scissor, and the letterbox's offset left the canvas's first offX
    -- columns (and offY rows) uncleared, so old frames piled up there (a
    -- stale rainbow strip beside a menu button in a wide window).
    love.graphics.setScissor()
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.origin()
    love.graphics.scale(k, k)
    love.graphics.translate(m - x, m - y)
    fn(a, b, c)
    love.graphics.pop()
    love.graphics.setCanvas(previous)

    rot, sc, dy, lift, alpha = rot or 0, sc or 1, dy or 0, lift or 0, alpha or 1
    local ox, oy = (m + w / 2) * k, (m + h / 2) * k
    local cx, cy = x + w / 2, y + h / 2
    love.graphics.setBlendMode("alpha", "premultiplied")
    if lift > 0 then
        -- A fake light at the screen centre: the shadow falls away from it,
        -- further the higher the layer is lifted.
        local sx = (cx - VIEW_W / 2) * 0.02 + 2 + 5 * lift
        local sy = 4 + 9 * lift
        love.graphics.setColor(0, 0, 0, 0.42 * alpha)
        love.graphics.draw(L.canvas, cx + sx, cy + dy + sy, rot, sc / k, sc / k, ox, oy)
    end
    love.graphics.setColor(alpha, alpha, alpha, alpha)
    if not (look and fx.drawCardLayer(L, look, x, y, w, h, m, k, cx, cy + dy, rot, sc)) then
        love.graphics.draw(L.canvas, cx, cy + dy, rot, sc / k, sc / k, ox, oy)
    end
    love.graphics.setBlendMode("alpha")
end

-- A card's tilt (fx.CARD_SHADER): the focused card leans toward the mouse
-- when it is over it, as if pressed there; otherwise every card sways
-- gently, the focused one more. Eased; none with reduced motion. Radians.
ui.tilts, ui.TILT_MAX = {}, 0.16
function ui.cardTilt(key, cx, cy, w, h, focused, seed)
    if settings.reducedMotion then return 0, 0 end
    local t = now()
    local tx, ty
    local mv = ui.mouseView
    if focused and mv and (t - (ui.mouseAt or -99)) < 3
       and math.abs(mv[1] - cx) < w / 2 + 30 and math.abs(mv[2] - cy) < h / 2 + 30 then
        tx = math.max(-1, math.min(1, (mv[1] - cx) / (w / 2)))
        ty = math.max(-1, math.min(1, (mv[2] - cy) / (h / 2)))
    else
        local amp = focused and 0.55 or 0.25
        tx, ty = amp * math.sin(t * 0.9 + seed), amp * 0.7 * math.sin(t * 0.7 + seed * 1.7)
    end
    local st = ui.tilts[key] or { 0, 0 }
    local e = math.min(1, love.timer.getDelta() * 8)
    st[1], st[2] = st[1] + (tx - st[1]) * e, st[2] + (ty - st[2]) * e
    ui.tilts[key] = st
    return st[1] * ui.TILT_MAX, st[2] * ui.TILT_MAX
end

-- The menu backdrop: a slow psychedelic swirl of bioluminescent ink behind
-- the draft, pause, settings and summary. A domain-warped field, posterised
-- into a few bands with glowing veins where it folds, rendered at art
-- resolution so it stays pixel art. Colours per screen; ui.spin rises when
-- a card is taken and eases back.
ui.BACKDROP_SHADER = [[
extern number time;
extern vec2 res;
extern number swirl;
extern vec3 c1;
extern vec3 c2;
extern vec3 c3;
extern vec3 glow;

float wave(vec2 p, float t) {
    return sin(p.x * 1.7 + t) + sin(p.y * 1.3 - t * 0.8) + sin((p.x + p.y) * 0.9 + t * 0.6);
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 uv = (sc - 0.5 * res) / res.y;
    float r = length(uv);
    float a = atan(uv.y, uv.x) + swirl * (1.2 - r) * 2.5 + time * 0.05;
    vec2 p = vec2(cos(a), sin(a)) * r * 6.0;
    vec2 q = vec2(wave(p, time * 0.7), wave(p + vec2(4.3, 1.7), time * 0.6));
    vec2 w = p + 1.4 * q;
    float v = 0.5 + 0.5 * sin(wave(w, time * 0.5) * 1.3);
    v = floor(v * 6.0) / 5.0;
    vec3 col = mix(c1, c2, smoothstep(0.15, 0.55, v));
    col = mix(col, c3, smoothstep(0.6, 0.95, v));
    float vein = 1.0 - smoothstep(0.0, 0.08, abs(sin(wave(w * 1.3, time * 0.9))));
    col += glow * vein * 0.55;
    col *= 1.0 - 0.6 * r * r;
    return vec4(col, 1.0) * color;
}
]]
-- From the bioluminescent palette (art/STYLE.md): deep water bands with one
-- signal colour in the veins.
ui.BACKDROPS = {
    draft   = { c1 = hex("#070A1A"), c2 = hex("#0A2E5C"), c3 = hex("#2C2466"), glow = hex("#D63BD0") },  -- glow_deep, violet_deep; magenta_mid
    pause   = { c1 = hex("#060814"), c2 = hex("#0A2E5C"), c3 = hex("#16183C"), glow = hex("#1FA0E6") },  -- glow_deep; glow_mid
    death   = { c1 = hex("#0E030A"), c2 = hex("#3D1A47"), c3 = hex("#7A0F22"), glow = hex("#FF2E3F") },  -- coral_deep, ember_dark; ember
    victory = { c1 = hex("#03121A"), c2 = hex("#0A2E5C"), c3 = hex("#183A55"), glow = hex("#4FD8FF") },  -- glow_deep, mint_deep; glow
}
ui.spin = 0.4

-- The draft's focus: a deep-sea rainbow rim, like the iridescent comb rows
-- of a comb jelly, with light travelling round it. It hugs a rounded box of
-- size w x h (the card) in the card's own transform, sampled in art pixels
-- so it stays pixel art. Drawn additively. With reduced motion the colours
-- hold still.
ui.RIM_MARGIN = 30
ui.RIM_SHADER = [[
extern vec2 size;
extern vec2 halfSize;
extern number radius;
extern number time;
extern number power;
const vec3 C0 = vec3(0.310, 0.847, 1.000);   // glow #4FD8FF
const vec3 C1 = vec3(0.502, 0.878, 0.635);   // mint #80E0A2
const vec3 C2 = vec3(0.945, 0.776, 0.416);   // amber #F1C66A
const vec3 C3 = vec3(0.839, 0.231, 0.816);   // magenta #D63BD0
const vec3 C4 = vec3(0.616, 0.498, 0.949);   // violet #9D7FF2
vec3 rainbow(float u) {
    u = fract(u) * 5.0;
    float f = fract(u);
    if (u < 1.0) return mix(C0, C1, f);
    if (u < 2.0) return mix(C1, C2, f);
    if (u < 3.0) return mix(C2, C3, f);
    if (u < 4.0) return mix(C3, C4, f);
    return mix(C4, C0, f);
}
float sdRound(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 p = (tc - 0.5) * size;
    p = (floor(p / 3.0) + 0.5) * 3.0;
    float d = sdRound(p, halfSize, radius);
    float u = atan(p.y / halfSize.y, p.x / halfSize.x) / 6.2831853;
    vec3 c = rainbow(u + time * 0.12) * 1.1;
    // A band of light two art px outside the frame (clear of its pale
    // border, so the colours stay saturated), in a glow that pulses along
    // the rows like beating comb plates.
    float rim = 1.0 - smoothstep(1.5, 4.5, abs(d - 6.0));
    float halo = (d > 0.0) ? exp(-d / 12.0) : 0.0;
    float combs = 0.55 + 0.45 * sin(u * 6.2831853 * 16.0 - time * 6.0);
    float a = (rim * 1.0 + halo * 1.0 * combs) * power;
    return vec4(c * a, a) * color;
}
]]

function ui.rainbowRim(cx, cy, w, h, rot, sc, power)
    if power <= 0.01 then return end
    if ui.rimShader == nil then
        local ok, shader = pcall(love.graphics.newShader, ui.RIM_SHADER)
        ui.rimShader = ok and shader or false
        local d = love.image.newImageData(1, 1)
        d:setPixel(0, 0, 1, 1, 1, 1)
        ui.whitePixel = love.graphics.newImage(d)
    end
    local m = ui.RIM_MARGIN
    local sw, sh = w + 2 * m, h + 2 * m
    if ui.rimShader then
        local s = ui.rimShader
        s:send("size", { sw, sh })
        s:send("halfSize", { w / 2, h / 2 })
        s:send("radius", 9)
        s:send("time", settings.reducedMotion and 0 or now())
        s:send("power", power)
        love.graphics.setShader(s)
        -- Added on screen; inside a layer canvas, plain (premultiplied) alpha,
        -- so the layer never holds colour without alpha (see ui.splitBlend).
        love.graphics.setBlendMode(love.graphics.getCanvas() and "alpha" or "add", "premultiplied")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(ui.whitePixel, cx, cy, rot or 0, sw * (sc or 1), sh * (sc or 1), 0.5, 0.5)
        love.graphics.setBlendMode("alpha")
        love.graphics.setShader()
        return
    end
    -- Without shaders: an outline whose colour cycles.
    local k = settings.reducedMotion and 0 or (now() * 0.5) % 1
    local c = (k < 0.33) and MINT or ((k < 0.66) and AMBER or VIOLET)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.rotate(rot or 0)
    love.graphics.scale(sc or 1, sc or 1)
    love.graphics.setColor(c[1], c[2], c[3], power)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", -w / 2 - 3, -h / 2 - 3, w + 6, h + 6, 9, 9)
    love.graphics.setLineWidth(1)
    love.graphics.pop()
end

function ui.backdrop(kind, alpha)
    if ui.backdropShader == nil then
        local ok, shader = pcall(love.graphics.newShader, ui.BACKDROP_SHADER)
        ui.backdropShader = ok and shader or false
        if ok then
            ui.backdropCanvas = love.graphics.newCanvas(ART_W, ART_H)
            ui.backdropCanvas:setFilter("nearest", "nearest")
        end
    end
    if not ui.backdropShader then
        love.graphics.setColor(0, 0, 0, alpha)        -- no shader support: a plain dim
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
        return
    end
    local pal = ui.BACKDROPS[kind] or ui.BACKDROPS.pause
    local sh = ui.backdropShader
    sh:send("time", settings.reducedMotion and 7 or now())
    sh:send("res", { ART_W, ART_H })
    sh:send("swirl", settings.reducedMotion and 0.4 or ui.spin)
    sh:send("c1", pal.c1); sh:send("c2", pal.c2); sh:send("c3", pal.c3); sh:send("glow", pal.glow)
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.setCanvas(ui.backdropCanvas)
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setShader(sh)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", 0, 0, ART_W, ART_H)
    love.graphics.pop()
    love.graphics.setCanvas(previous)
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(ui.backdropCanvas, 0, 0, 0, ART_SCALE, ART_SCALE)
end

-- A wave heading in the current font: each letter rides a wave, the
-- colour swings between c and c2, and magenta and cyan ghosts split either
-- side. Centred in [x, x + w].
-- How the split copies blend: added (they glow) when drawn straight to the
-- screen, but plain alpha inside a layer canvas. An added copy leaves colour
-- with no alpha in the canvas, and when the layer is drawn tilted and scaled
-- with smooth sampling those pixels smear into bright outlines that drift
-- with the sway (the white outline seen on the logo's first letters, which
-- came and went too fast for screenshots).
function ui.splitBlend()
    local cv = love.graphics.getCanvas()
    if cv and cv == fx.ownCanvas then cv = fx.ownPrev end    -- (fading your effects: as drawn where they land)
    return cv and "alpha" or "add"
end

ui.SPLIT_A = { 1, 0.25, 0.7 }
ui.SPLIT_B = { 0.25, 0.95, 1 }
function ui.heading(text, x, y, w, c, c2, amp)
    local font = love.graphics.getFont()
    local motion = not settings.reducedMotion
    local t = now()
    local mix = motion and (0.5 + 0.5 * math.sin(t * 2.2)) or 0
    c2 = c2 or c
    local r, g, b = c[1] + (c2[1] - c[1]) * mix, c[2] + (c2[2] - c[2]) * mix, c[3] + (c2[3] - c[3]) * mix
    amp = amp or 4
    local x0 = math.floor(x + (w - font:getWidth(text)) / 2)
    local split = motion and (2 + math.floor(1.5 + 1.5 * math.sin(t * 3.7))) or 3
    local splitBlend = ui.splitBlend()
    for pass = 1, 4 do
        local cx = x0
        if pass == 2 or pass == 3 then love.graphics.setBlendMode(splitBlend) end
        for i = 1, #text do
            local ch = text:sub(i, i)
            local dy = motion and math.floor(math.sin(t * 5 + i * 0.55) * amp + 0.5) or 0
            if ch ~= " " then
                if pass == 1 then
                    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
                    love.graphics.print(ch, cx + 3, y + dy + 3)
                elseif pass == 2 then
                    love.graphics.setColor(ui.SPLIT_A[1], ui.SPLIT_A[2], ui.SPLIT_A[3], 0.55)
                    love.graphics.print(ch, cx - split, y + dy)
                elseif pass == 3 then
                    love.graphics.setColor(ui.SPLIT_B[1], ui.SPLIT_B[2], ui.SPLIT_B[3], 0.55)
                    love.graphics.print(ch, cx + split, y + dy)
                else
                    love.graphics.setColor(r, g, b, 1)
                    love.graphics.print(ch, cx, y + dy)
                end
            end
            cx = cx + font:getWidth(ch)
        end
        if pass == 2 or pass == 3 then love.graphics.setBlendMode("alpha") end
    end
end

-- Fullscreen fills the screen's height; windowed, the window is maximized,
-- so it fills the monitor above the taskbar on any screen (the user,
-- 2026-11-29: "scale the window so that it fits the full monitor").
function ui.applyFullscreen()
    pcall(love.window.setFullscreen, settings.fullscreen, "desktop")
    if not settings.fullscreen then pcall(love.window.maximize) end
end

function ui.loadSettings()
    local ok, text = pcall(love.filesystem.read, Settings.FILE)
    settings = Settings.parse(ok and text or nil)
    Controls.applyKeys(Settings.keys(settings))
    Controls.setPadMap(Controls.parsePadMap(settings.padMap))
    ui.applyFamilyColours()
    if love.keyboard and love.keyboard.getKeyFromScancode then Controls.applyLayout(love.keyboard.getKeyFromScancode) end
    ui.applyFullscreen()
    Sound.setCombatSong(settings.music)
    Sound.setVolumes(settings.musicVol, settings.sfxVol)
end

function ui.saveSettings()
    pcall(love.filesystem.write, Settings.FILE, Settings.serialize(settings))
end

-- The profile (save.lua): Cores and records, kept between runs.
function ui.loadProfile()
    local ok, p = pcall(Save.load, love.filesystem)
    ui.profile = ok and p or Save.defaults()
    -- The old shared Workshop carries over to every creature's tree, once.
    local moved = Workshop.migrate(ui.profile, Creatures.ORDER)
    -- Achievements already earned are awarded now and the platform started;
    -- later ones at each save of the profile (achievements.lua).
    local earned = require("achievements").start(ui.profile)
    -- Milestones already reached (before they existed, or since) pay now.
    if #Milestones.claim(ui.profile) > 0 or moved or earned then pcall(Save.write, love.filesystem, ui.profile) end
end

-- First-time tips (tips.lua): a short note beside each part of the game the
-- first time it appears, never pausing the game or taking input; once a
-- profile, and off in the settings. One at a time, queued; a tip waits for
-- its screen. In play it shows Tips.PLAY_TIME s; on a menu screen until the
-- screen changes (or Tips.MENU_MIN s when another waits).
ui.tipQueue, ui.tipNow = {}, nil
ui.TIP_W = 340

-- The screen's kind (the shop's or draft's), as tips.lua names them.
function ui.tipKind(g)
    if g.mode == "draft" then return g.draft and g.draft.kind end
    if g.mode == "shop" and g.shop then
        return g.shop.keystones and "keystones" or g.shop.spoils and "spoils" or g.shop.molt and "molt" or "shop"
    end
    return nil
end

-- Queue tip id if this profile has yet to see it.
function ui.tip(id)
    if not Tips.due(ui.profile, settings.tips ~= false, id) then return end
    if ui.tipNow and ui.tipNow.id == id then return end
    for _, q in ipairs(ui.tipQueue) do if q == id then return end end
    ui.tipQueue[#ui.tipQueue + 1] = id
end

-- The tips a screen brings the first time (love.update, on a mode change).
function ui.tipsForScreen(g)
    local kind = ui.tipKind(g)
    if g.mode == "playing" and (g.wave or 1) <= 1 then
        ui.tip("eat"); ui.tip("dash")
    elseif g.mode == "descent" then
        ui.tip("descent")
    elseif g.mode == "draft" then
        if kind == "stat" then ui.tip("levels") elseif kind == "graft" then ui.tip("graft") end
    elseif g.mode == "shop" then
        if kind ~= "shop" and Tips.applies("variants", g) then ui.tip("variants") end   -- (a boss's shops too)
        if kind == "shop" then
            for _, id in ipairs(Tips.SHOP_ORDER) do                -- (one a visit)
                if Tips.applies(id, g) and Tips.due(ui.profile, settings.tips ~= false, id) then ui.tip(id); break end
            end
        elseif kind == "molt" then
            ui.tip("molt")
        elseif kind == "keystones" then
            ui.tip("keystone")
        end
    end
end

function ui.updateTips(dt)
    if not game then return end
    local cur = ui.tipNow
    local kind = ui.tipKind(game)
    if cur then
        if not Tips.fits(cur.id, game.mode, kind) then
            -- Its screen has gone (a pause keeps it, hidden).
            if game.mode ~= "paused" then ui.tipNow = nil end
        else
            if not (ui.tipHidden and game.mode == "shop") then cur.t = cur.t + dt end
            local waiting = false
            for _, q in ipairs(ui.tipQueue) do if Tips.fits(q, game.mode, kind) then waiting = true end end
            if (game.mode == "playing" and cur.t >= Tips.PLAY_TIME + Tips.FADE)
                or (game.mode ~= "playing" and (cur.t >= Tips.MENU_TIME + Tips.FADE or (waiting and cur.t >= Tips.MENU_MIN))) then
                ui.tipNow = nil
            end
        end
    end
    -- (In play a tip waits out a theme's or a champion's banner, which it
    -- would cover at a big HUD: fx.themeBanner.)
    local banner = game.mode == "playing" and fx.themeBanner and (now() - fx.themeBanner.t0) < fx.THEME_TIME
    if not ui.tipNow and settings.tips ~= false and not banner then
        for i, id in ipairs(ui.tipQueue) do
            if Tips.fits(id, game.mode, kind) then
                table.remove(ui.tipQueue, i)
                if Tips.due(ui.profile, true, id) then
                    local first = not next(ui.profile and ui.profile.tips or {})
                    Tips.mark(ui.profile, id)
                    if ui.profile then pcall(Save.write, love.filesystem, ui.profile) end
                    ui.tipNow = { id = id, t = 0, first = first, text = Tips.text(id, prompts(), game) }
                end
                break
            end
        end
    end
end

-- A tip as drawn. In play, a card under the HUD at the top right (at the
-- HUD's scale): its title over its text. On a menu screen, a strip in the
-- screen's free band (ui.tipPlace, by the screens' layouts below): the
-- title run into the text. The mint rule down its left marks a tip.
function ui.drawTip(g)
    local cur = ui.tipNow
    if not cur or g.mode == "paused" or ui.settingsOpen or ui.body.open or settings.tips == false
        or (ui.tipHidden and g.mode == "shop") then return end
    local d = Tips.DEFS[cur.id]
    local pad, fh = 12, fonts.small:getHeight()
    local foot = cur.first and "  (Tips can be turned off in the settings.)" or ""
    local a = math.min(1, cur.t / Tips.FADE)
    local life = (g.mode == "playing") and Tips.PLAY_TIME or Tips.MENU_TIME
    a = math.max(0, math.min(a, (life + Tips.FADE - cur.t) / Tips.FADE))
    if settings.reducedMotion then a = (a > 0) and 1 or 0 end
    local x, y, w, S, stacked = ui.tipPlace(g)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.scale(S, S)
    local h
    if stacked then
        local _, lines = fonts.small:getWrap(cur.text .. foot, w - 2 * pad)
        h = pad + fonts.hud:getHeight() + 6 + #lines * fh + pad
        ui.button("normal", 0, 0, w, h, a)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], a)
        love.graphics.print(d.title, pad + 2, pad)
        love.graphics.setFont(fonts.small)
        love.graphics.printf({ { IVORY[1], IVORY[2], IVORY[3], 0.92 * a }, cur.text, { IVORY[1], IVORY[2], IVORY[3], 0.55 * a }, foot },
            pad + 2, pad + fonts.hud:getHeight() + 6, w - 2 * pad, "left")
    else
        love.graphics.setFont(fonts.small)
        local head = d.title .. ":  "
        local _, lines = fonts.small:getWrap(head .. cur.text .. foot, w - 2 * pad)
        h = #lines * fh + 2 * pad - 2
        ui.button("normal", 0, 0, w, h, a)
        love.graphics.printf({ { AMBER[1], AMBER[2], AMBER[3], a }, head, { IVORY[1], IVORY[2], IVORY[3], 0.92 * a }, cur.text,
            { IVORY[1], IVORY[2], IVORY[3], 0.55 * a }, foot }, pad + 2, pad - 1, w - 2 * pad, "left")
    end
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.9 * a)            -- (a tip's mark: the mint rule)
    love.graphics.rectangle("fill", 0, 5, 3, h - 10)
    love.graphics.pop()
end

ui.LOCKED_TINT = { 0.22, 0.25, 0.4 }             -- a locked creature: a dim slate silhouette
ui.SWIM_FLY = 0.55                               -- s: the start screen's creature to its well

-- The title's swimmer: the chosen creature wanders its window in the title
-- panel, eased toward random points with now and then a dart. It drives the
-- game's real player (Game:placePlayer), whose swim rig follows as in play,
-- so when a run starts the same creature, bent the same way, is yours.
-- ui.titleRegion (the window, in screen pixels) is set by drawTitle.
function ui.updateTitleSwim(dt)
    local r = ui.titleRegion
    if not (r and game and game.mode == "title" and game.player and game.player.w) then return end
    local s = ui.swim
    if not s then
        s = { x = r.x, y = r.y, vx = 0, vy = 0, retarget = 0 }
        ui.swim = s
    end
    local locked = game.unlocked and not game.unlocked[game.creatureId]
    local f = ui.swimFly
    if f and not r.roster then ui.swimFly, f = nil, nil end           -- (back to the start screen first)
    if f then                                                         -- (to its well: ui.drawRoster)
        local k = math.min(1, (now() - f.t0) / ui.SWIM_FLY)
        local e = k * k * (3 - 2 * k)
        s.x, s.y = f.x0 + (r.x - f.x0) * e, f.y0 + (r.y - f.y0) * e
        s.vx, s.vy = 0, 0
        if k >= 1 then ui.swimFly = nil end
        game:placePlayer(s.x, s.y)
        return
    end
    if settings.reducedMotion or locked then
        s.x, s.y, s.vx, s.vy = r.x, r.y, 0, 0           -- still menus, or a locked silhouette: it holds
    else
        local rnd = love.math.random
        s.retarget = s.retarget - dt
        if s.retarget <= 0 then
            s.tx = r.x + (rnd() * 2 - 1) * r.hw
            s.ty = r.y + (rnd() * 2 - 1) * r.hh
            s.retarget = 1.1 + rnd() * 1.9
            s.dart = (rnd() < 0.22) and 0.22 or nil      -- now and then a dash-quick dart
        end
        if s.dart then
            s.dart = s.dart - dt
            if s.dart <= 0 then s.dart = nil end
        end
        local outside = math.abs(s.x - r.x) > r.hw + 1 or math.abs(s.y - r.y) > r.hh + 1
        if outside then s.tx, s.ty, s.dart = r.x, r.y, 0.1 end   -- the window moved: swim to it
        local dx, dy = s.tx - s.x, s.ty - s.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 1 then
            s.vx, s.vy = s.vx + dx / d * 420 * dt, s.vy + dy / d * 420 * dt
        end
        -- Glide in to the point: the closer, the slower (a dart overrides).
        local cap = s.dart and 380 or math.min(115, d * 2.2 + 25)
        local sp = math.sqrt(s.vx * s.vx + s.vy * s.vy)
        if sp > cap then s.vx, s.vy = s.vx / sp * cap, s.vy / sp * cap end
        s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
        if not outside then
            s.x = math.max(r.x - r.hw, math.min(r.x + r.hw, s.x))
            s.y = math.max(r.y - r.hh, math.min(r.y + r.hh, s.y))
        end
    end
    game:placePlayer(s.x, s.y)
end

-- A run began from the title. The title slides away around the creature
-- (ui.TITLE_OUT seconds) while it swims from where it was down to its home
-- band (the spawn point the game just chose), out of the incoming school's
-- path; then the controls are yours. With reduced motion the title simply
-- goes and the run starts at the spawn point.
ui.TITLE_OUT = 0.65

function ui.titleToRun()
    local s = ui.swim
    ui.swim = nil
    if settings.reducedMotion or not s then return end
    local p = game.player
    local hx, hy = p.x + p.w / 2, p.y + p.h / 2
    game:placePlayer(s.x, s.y)
    ui.handoff = { x0 = s.x, y0 = s.y, x1 = hx, y1 = hy, t0 = now() }
    ui.titleOutT0 = now()
end

-- During the handoff: steer the creature home and hold the controls back.
function ui.steerHandoff(input)
    local h = ui.handoff
    if not h then return end
    local k = (now() - h.t0) / ui.TITLE_OUT
    if k >= 1 or game.mode ~= "playing" then
        ui.handoff = nil
        return
    end
    local e = k * k * (3 - 2 * k)
    game:placePlayer(h.x0 + (h.x1 - h.x0) * e, h.y0 + (h.y1 - h.y0) * e)
    input.moveX, input.moveY, input.dash, input.bomb = 0, 0, false, false
end

-- The systems the profile has yet to open (milestones.lua Milestones.closed),
-- or nil for none: none under the dev cheat.
function ui.closedSystems()
    if ui.devAllCreatures then return nil end
    return Milestones.closed(ui.profile)
end

-- Hand the game the creatures the profile has unlocked (all of them while
-- the dev cheat says so).
function ui.syncUnlocks()
    if game then game:setAimAssist(settings.aimAssist ~= false) end
    if game then game:setUnlocked((not ui.devAllCreatures) and Creatures.unlocked(ui.profile) or nil) end
    if game then game:setLockedItems((not ui.devAllCreatures) and Milestones.locked(ui.profile) or nil) end
    if game then game:setPerks(Milestones.perks(ui.profile, ui.devAllCreatures)) end
    if game then game:setGates(ui.closedSystems()) end        -- (the next run's: a new profile's steps)
    if game then game:setAspects(ui.aspects()) end
    if game then game:setThreat(ui.threatLevel()) end
end

-- Aspects (the owner's pick, 2026-12-02): a creature's first prestige opens
-- its aspect, a family kept in its water every run (families.lua), chosen on
-- the creature screen (F, or the pad's Square/X): none, then each family not
-- native to it.
function ui.aspectOpen(creature)
    return ui.profile and Workshop.prestigeOf(ui.profile, creature) >= 1 or false
end
function ui.aspects()
    local out = {}
    for _, id in ipairs(Creatures.ORDER) do
        local fam = ui.profile and ui.profile.aspect and ui.profile.aspect[id]
        if fam and ui.aspectOpen(id) then out[id] = fam end
    end
    return out
end
function ui.cycleAspect()
    local id = game and game.creatureId
    if not (id and ui.aspectOpen(id)) then return false end
    local choices = Families.aspectChoices(id)
    ui.profile.aspect = ui.profile.aspect or {}
    local cur, at = ui.profile.aspect[id], 0
    for i, f in ipairs(choices) do if f == cur then at = i end end
    ui.profile.aspect[id] = choices[at + 1]                      -- (past the last: none)
    pcall(Save.write, love.filesystem, ui.profile)
    ui.syncUnlocks()
    Sound.play("hit", 1.4)
    return true
end

-- Threat (threat.lua): the level the next run is played at, chosen on the
-- creature screen with up/down among the levels the profile has opened
-- (all of them with the F10 cheat). The choice is kept for the session.
function ui.threatOpen()
    if ui.devAllCreatures then return Threat.MAX end
    return (ui.profile and ui.profile.threat) or 0
end

function ui.threatLevel()
    local open = ui.threatOpen()
    if ui.threatChoice == nil then ui.threatChoice = open end
    return math.max(0, math.min(ui.threatChoice, open))
end

function ui.stepThreat(dir)
    local open = ui.threatOpen()
    if open <= 0 then return false end
    local before = ui.threatLevel()
    ui.threatChoice = math.max(0, math.min(open, before + dir))
    if game then game:setThreat(ui.threatChoice) end
    if ui.threatChoice ~= before then Sound.play("hit", 1.5 - 0.15 * ui.threatChoice) end   -- deeper, lower
    return true
end

-- The depth picker on the creature screen (the owner, 2026-11-30: five
-- zones, "a bar going down indicating what the difficulty is set to and
-- detailed pixel art for each layer"). The water column, surface to trench,
-- one band a zone (the depth_zones art; plain bands of the zone's water until
-- it is drawn), each band two levels, its I above and its II below (the
-- owner, 2026-12-04: ten levels); the chosen half bracketed and the levels
-- not yet opened dimmed.
-- Beside it: the zone's name, its Pearls bonus, and the rules it adds to the
-- zones above (deeper holds everything above it). The pixel font draws a
-- little taller than it reports, so each line keeps GAP clear of the next.
ui.THREAT_GAP = 6
ui.DEPTH_BAND = { w = 108, h = 39 }           -- a band: 36 x 13 art px at 3x
ui.DEPTH_ANIM = { [0] = "sunlight", "twilight", "midnight", "abyssal", "hadal" }
ui.DEPTH_WATER = { [0] = hex("#5CC2EB"), hex("#2159A0"), hex("#0F1F4D"), hex("#0D0A24"), hex("#07050F") }
function ui.threatPickLayout(w)
    local open, level = ui.threatOpen(), ui.threatLevel()
    local smallH = fonts.small:getHeight()
    local G = ui.THREAT_GAP
    local tw = w - ui.DEPTH_BAND.w - 20
    -- The text column, as lines: { text, font, color, alpha }.
    local lines = {}
    local function add(text, font, color, alpha) lines[#lines + 1] = { text, font, color, alpha } end
    add(Threat.name(level):upper(), fonts.mid, level > 0 and CORAL or IVORY, 1)
    add(level > 0 and string.format("+%d%% PEARLS", math.floor((Threat.coreMul(level) - 1) * 100 + 0.5))
        or "THE BASE GAME", fonts.small, AMBER, level > 0 and 1 or 0.75)
    -- What it adds to the zones above, a few words a rule (threat.lua short).
    local rules = Threat.added(level)
    if #rules > 0 then
        add(level > 1 and "ADDS, TO ALL ABOVE:" or "ADDS:", fonts.small, IVORY, 0.45)
        for _, r in ipairs(rules) do add("+ " .. r.short, fonts.small, IVORY, 0.9) end
    end
    if level == open and open < Threat.MAX then add("WIN HERE TO DIVE DEEPER.", fonts.small, AMBER, 0.6) end
    -- Each wrapped line printed on its own (the pixel font draws taller than
    -- it reports: the big name's two lines overlapped).
    local textH = 0
    for k, l in ipairs(lines) do
        local _, wrapped = l[2]:getWrap(l[1], tw)
        l.wrapped, l.lineH = wrapped, l[2]:getHeight() + ((l[2] == fonts.mid) and 6 or 2)
        l.h = #wrapped * l.lineH
        textH = textH + l.h + ((k <= 2) and G or 2)
    end
    local barH = (Threat.ZONES[Threat.MAX].zone + 1) * ui.DEPTH_BAND.h
    local h = smallH + G + math.max(barH, textH)
    return { h = h, open = open, level = level, tw = tw, lines = lines, barH = barH }
end

function ui.drawThreatPick(x, y, w)
    local L = ui.threatPickLayout(w)
    local level, open = L.level, L.open
    local smallH = fonts.small:getHeight()
    local G = ui.THREAT_GAP
    local B = ui.DEPTH_BAND
    local t = now()
    -- The label and the hint.
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.print("DEPTH", x, y)
    if open > 0 then
        love.graphics.setColor(tint(AMBER, 0.85))
        love.graphics.printf((lastDevice == "keyboard") and "UP / DOWN" or "D-PAD UP / DOWN", x, y, w, "right")
    end
    y = y + smallH + G
    -- The water column: a band a zone, surface to trench.
    local art = sprites and sprites.entities.depth_zones and sprites or nil
    local zones = Threat.ZONES[Threat.MAX].zone
    local half = B.h / 2
    for z = 0, zones do
        local by = y + z * B.h
        local anim = ui.DEPTH_ANIM[z]
        local dim = (2 * z > open) and 0.35 or 1
        if art and art:has("depth_zones", anim) then
            -- (Its pivot is its top-left corner: drawn from there.)
            art:drawTopLeft("depth_zones", anim, art:frameAt("depth_zones", anim, t), x, by, false, dim)
            if art:has("depth_zones", anim .. "_glow") and z <= open then
                love.graphics.setBlendMode("add")
                art:drawTopLeft("depth_zones", anim .. "_glow", art:frameAt("depth_zones", anim .. "_glow", t),
                    x, by, false, 0.8)
                love.graphics.setBlendMode("alpha")
            end
        else
            local c = ui.DEPTH_WATER[z]
            love.graphics.setColor(c[1], c[2], c[3], dim)
            love.graphics.rectangle("fill", x, by, B.w, B.h)
        end
    end
    -- Each level, a half band: its I or II, a faint line between them, and
    -- dark water over the levels not yet opened ("LOCKED" once a zone, or on
    -- its II alone when its I is open).
    love.graphics.setFont(fonts.small)
    local P0 = Sprites.SCALE
    for lv = 0, Threat.MAX do
        local hy = y + lv * half
        if lv > open then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.5)
            love.graphics.rectangle("fill", x, hy, B.w, half)
            local first = (lv % 2 == 0) or (lv - 1 <= open)    -- (its zone's first locked half)
            if first then
                local hh = (lv % 2 == 0) and B.h or half
                love.graphics.setColor(tint(IVORY, 0.4))
                love.graphics.printf("LOCKED", x, hy + (hh - smallH) / 2, B.w, "center")
            end
        else
            love.graphics.setColor(tint(IVORY, 0.75))
            love.graphics.print(Threat.ZONES[lv].half, x + 4, hy + (half - smallH) / 2)
        end
        if lv % 2 == 1 then                            -- (the line between a zone's I and II)
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.45)
            love.graphics.rectangle("fill", x, hy - math.floor(P0 / 2), B.w, P0 - 1)
        end
    end
    -- A bone rim round the column, an art pixel wide, lit top and left and
    -- steel bottom and right: the deep bands are the panel's own dark, and
    -- without it the Midnight down to the trench melted into it (the art
    -- agent's note, 2026-11-30).
    local P, H = Sprites.SCALE, (zones + 1) * B.h
    love.graphics.setColor(fx.CRUST[1], fx.CRUST[2], fx.CRUST[3], 0.9)
    love.graphics.rectangle("fill", x - P, y - P, B.w + 2 * P, P)
    love.graphics.rectangle("fill", x - P, y, P, H)
    love.graphics.setColor(0.35, 0.39, 0.53, 0.9)                  -- steel
    love.graphics.rectangle("fill", x - P, y + H, B.w + 2 * P, P)
    love.graphics.rectangle("fill", x + B.w, y, P, H)
    -- The chosen level: an amber bracket round its half band and a pointer at its side.
    local pulse = settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(3))
    local sy = y + level * half
    love.graphics.setLineWidth(3)
    love.graphics.setColor(tint(AMBER, pulse))
    love.graphics.rectangle("line", x - 1, sy - 1, B.w + 2, half + 2)
    love.graphics.setLineWidth(1)
    love.graphics.polygon("fill", x + B.w + 4, sy + half / 2, x + B.w + 12, sy + half / 2 - 7, x + B.w + 12, sy + half / 2 + 7)
    -- Beside it: the zone, its bonus, the rules it adds.
    local tx, ty = x + B.w + 20, y
    for k, l in ipairs(L.lines) do
        love.graphics.setFont(l[2])
        love.graphics.setColor(tint(l[3], l[4]))
        for m, line in ipairs(l.wrapped) do love.graphics.print(line, tx, ty + (m - 1) * l.lineH) end
        ty = ty + l.h + ((k <= 2) and G or 2)
    end
    love.graphics.setFont(fonts.small)
    return y + math.max(L.barH, ty - y)
end

-- The last run, written to lastrun.txt in the save folder (the owner,
-- 2026-12-03, after a run they could not lose and could not say why): its
-- creature and end, graft, cards, stat buffs and family ranks, and what
-- reached the creature and what became of it (game.lua logHit).
function ui.writeRunLog(state)
    local run = state and state.run
    if not run then return end
    local L = {}
    local function line(text) L[#L + 1] = text end
    local function sorted(t)
        local list = {}
        for k, n in pairs(t or {}) do list[#list + 1] = { k, n } end
        table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
        local out = {}
        for _, e in ipairs(list) do out[#out + 1] = e[1] .. " " .. e[2] end
        return (#out > 0) and table.concat(out, ", ") or "none"
    end
    local c = Creatures.get(state.creatureId)
    local secs = math.floor(run.time or 0)
    line("Reef Reaper: the last run, " .. os.date("%Y-%m-%d %H:%M"))
    line(string.format("%s: %s at wave %d, depth %d, %d:%02d, %d kills%s", c.name,
        (run.result == "won") and "won" or "ended", state.wave or 0, run.threat or 0, math.floor(secs / 60), secs % 60,
        run.kills or 0, state.devGod and "  (dev god mode on at the end)" or ""))
    local gd = require("grafts").current(state)
    line("Graft: " .. (gd and gd.name or "none"))
    local cards = {}
    for _, id in ipairs(ui.heldItems(state)) do
        local v = state.variants and state.variants[id]
        cards[#cards + 1] = Pool.def(id).name .. " " .. (ROMAN[Pool.tier(state, id)] or "") .. (v and (" (" .. v .. ")") or "")
    end
    line("Cards: " .. ((#cards > 0) and table.concat(cards, ", ") or "none"))
    local SB = require("statbuffs")
    local buffs = {}
    for _, k in ipairs(SB.ORDER) do
        local n = SB.count(state, k)
        if n > 0 then buffs[#buffs + 1] = SB.def(k, state).name .. ((n > 1) and (" x" .. n) or "") end
    end
    line("Stat buffs: " .. ((#buffs > 0) and table.concat(buffs, ", ") or "none"))
    local fams = {}
    for _, f in ipairs(Families.ORDER) do
        local n = (state.ranks or {})[f] or 0
        if n > 0 then fams[#fams + 1] = f .. " " .. n end
    end
    line("Families: " .. ((#fams > 0) and table.concat(fams, ", ") or "none"))
    local H = run.hits or {}
    line("")
    line("What reached the creature: " .. sorted(H.causes))
    line("What became of it: " .. sorted(H.counts))
    -- Wave by wave, and the playtest log every run adds to (pacelog.lua; the
    -- owner, 2026-12-05: measurement tools for pacing and balance).
    local PaceLog = require("pacelog")
    if run.paceCur then PaceLog.endWave(state, "") end      -- (a run left mid-wave)
    line("")
    for _, l in ipairs(PaceLog.table(run)) do line(l) end
    line(PaceLog.timeLine(run))
    pcall(love.filesystem.write, "lastrun.txt", table.concat(L, "\n") .. "\n")
    local meta = { date = os.date("%Y-%m-%d %H:%M"), build = require("version"), seed = state.runSeed or "",
        creature = state.creatureId, threat = run.threat or 0, result = run.result or "quit", wave = state.wave or 0,
        release = require("build").release and "yes" or "no",
        time = math.floor((run.time or 0) * 10 + 0.5) / 10, kills = run.kills or 0,
        cause = (run.result == "dead") and Game.causeCode(run.cause) or "", cards = #ui.heldItems(state),
        endless = state.endless and "yes" or "", speed = settings.gameSpeed or 1 }
    pcall(function()
        love.filesystem.createDirectory("playtest")
        local function append(path, header, lines)
            if #lines == 0 then return end
            if not love.filesystem.getInfo(path) then love.filesystem.write(path, header .. "\n") end
            love.filesystem.append(path, table.concat(lines, "\n") .. "\n")
        end
        -- (Each wave once: a won run that dives on into endless is written again
        -- at its end, with only its new waves.)
        append(PaceLog.WAVES_FILE, PaceLog.header(), PaceLog.waveRows(run, meta, (run.paceWritten or 0) + 1))
        run.paceWritten = #(run.waves or {})
        append(PaceLog.CHOICES_FILE, PaceLog.choiceHeader(), PaceLog.choiceRows(run, meta, (run.choicesWritten or 0) + 1))
        run.choicesWritten = #(run.choices or {})
        append(PaceLog.RUNS_FILE, PaceLog.runHeader(), { PaceLog.runRow(run, meta) })
    end)
end

-- Bank a finished run once (on its gameover or victory event) and keep what
-- it earned for the summary, including any creature it unlocked. On fx, not ui: handleEvent, which calls it, is
-- defined above ui.
function fx.bankRun()
    ui.discardSavedRun()                               -- (a run that ended is not continued)
    if game and game.endless and ui.bankedRun == game.run and ui.bankedEndless ~= game.run then
        -- An endless dive ends: its win was banked when it was won; the
        -- deeper waves are their own record and pay their own Pearls.
        ui.bankedEndless = game.run
        ui.writeRunLog(game)
        local earned, record = Save.recordEndless(ui.profile, game.run, game.wave, Threat.coreMul(game.run.threat or 0))
        ui.payout = { earned = earned, beat = { endless = record }, unlocked = {}, milestones = {} }
        pcall(Save.write, love.filesystem, ui.profile)
        return
    end
    if not (game and game.run) or ui.bankedRun == game.run then return end
    ui.bankedRun = game.run
    local before = Creatures.unlocked(ui.profile)
    local earned, beat = Save.record(ui.profile, game.run, game.score, game.creatureId)
    ui.writeRunLog(game)
    local reached = Milestones.claim(ui.profile)
    local opened = {}
    for _, id in ipairs(Creatures.ORDER) do
        if Creatures.unlocked(ui.profile)[id] and not before[id] then opened[#opened + 1] = Creatures.get(id).name end
    end
    -- (The systems the run went without and the profile has opened since: this
    -- run's end, or a quit part way through it.)
    ui.payout = { earned = earned, beat = beat, unlocked = opened, milestones = reached,
        systems = Milestones.namesOf(Milestones.newlyOpen(game.run.closed, Milestones.closed(ui.profile))) }
    ui.syncUnlocks()
    pcall(Save.write, love.filesystem, ui.profile)
    ui.syncUnlocks()
    if #opened > 0 then Sound.play("bombready") end
end

function ui.has(name, anim)
    return sprites ~= nil and sprites:has(name, anim)
end

-- An entity's "idle" animation, or its first by name (for art like bg_title
-- whose animation name the code need not know).
function ui.firstAnim(name)
    local e = sprites and sprites.entities[name]
    if not e then return nil end
    if e.anims.idle then return "idle" end
    local best
    for k in pairs(e.anims) do
        if not best or k < best then best = k end
    end
    return best
end

-- A bone button: look is "normal", "focus" or "disabled".
function ui.button(look, x, y, w, h, alpha)
    if ui.has("ui_button", look) then
        sprites:drawNineSlice("ui_button", look, x, y, w, h, alpha or 1)
        return
    end
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], alpha or 1)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    local c = (look == "disabled") and RULE or ((look == "focus") and CORAL or IVORY)
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 8, 8)
end

-- A bar centred on cy: the bone tube, then the fill (kind "fill_meat" or
-- "fill_jaw") clipped to fill (0..1). flash (0..1) brightens the fill.
function ui.bar(fill, x, cy, w, kind, flash)
    fill = math.max(0, math.min(1, fill))
    if not ui.has("ui_bar", "frame") then
        love.graphics.setColor(tint(RULE, 1))
        love.graphics.rectangle("fill", x, cy - 4, w, 8)
        local c = (flash and flash > 0.3) and IVORY or ((kind == "fill_jaw") and CORAL or GORE.blood)
        love.graphics.setColor(tint(c, 0.95))
        love.graphics.rectangle("fill", x, cy - 4, math.floor(w * fill), 8)
        return
    end
    local h = sprites.entities.ui_bar.h * Sprites.SCALE
    local y = math.floor(cy - h / 2)
    sprites:drawNineSlice("ui_bar", "frame", x, y, w, h, 1)
    if fill <= 0 then return end
    -- The scissor works in screen pixels, so clip through the transform.
    local sx, sy, sw, sh = love.graphics.getScissor()
    local x1, y1 = love.graphics.transformPoint(x, y)
    local x2, y2 = love.graphics.transformPoint(x + w * fill, y + h)
    love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
        math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
    sprites:drawNineSlice("ui_bar", kind, x, y, w, h, 1)
    if flash and flash > 0 then
        love.graphics.setBlendMode("add")
        sprites:drawNineSlice("ui_bar", kind, x, y, w, h, 0.7 * flash)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setScissor(sx, sy, sw, sh)
end

-- A level pip centred on (cx, cy): kind "empty", "filled" or "next".
function ui.pip(kind, cx, cy)
    if ui.has("ui_pips", kind) then
        sprites:draw("ui_pips", kind, sprites:frameAt("ui_pips", kind, ui.t()), cx, cy)
        return
    end
    if kind == "filled" then
        love.graphics.setColor(tint(MINT, 1))
    elseif kind == "next" then
        love.graphics.setColor(tint(MINT, 0.55 + 0.45 * ui.wave(7)))
    else
        love.graphics.setColor(tint(RULE, 1))
    end
    love.graphics.rectangle("fill", cx - 7, cy - 7, 14, 14)
end

-- Text over the playfield or art: a VOID copy 1 art px down-right first.
function ui.shadowPrintf(text, x, y, limit, align, c, a)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85 * (a or 1))
    love.graphics.printf(text, x + 3, y + 3, limit, align)
    love.graphics.setColor(c[1], c[2], c[3], a or 1)
    love.graphics.printf(text, x, y, limit, align)
end


-- Fallback shape for the ship, used only when the sprite art cannot load ----
local function drawShipShape(cx, cy, a)
    local w, h = 46, 20
    local x, y = cx - w / 2, cy - h / 2
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
    love.graphics.polygon("fill",
        x + w * 0.50, y,
        x + w * 0.78, y + h * 0.62,
        x + w,      y + h * 0.82,
        x + w * 0.72, y + h,
        x + w * 0.28, y + h,
        x,          y + h * 0.82,
        x + w * 0.22, y + h * 0.62)
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], a)
    love.graphics.polygon("fill",
        x + w * 0.50, y + h * 0.22,
        x + w * 0.62, y + h * 0.60,
        x + w * 0.38, y + h * 0.60)
end

-- Entities -----------------------------------------------------------------
local FLIGHT_STATES = { entering = true, diving = true, returning = true, crawling = true, feeding = true,
    frenzied = true, hooking = true, rushing = true, scatter = true, sweeping = true, rising = true,
    pilfering = true, fleeing = true, conga = true, mending = true, coilswim = true, coiling = true, coildazed = true,
    lungetell = true, lunging = true, flung = true }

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
    if not game or dt <= 0 then return end
    local p = game.player
    if p and p.w then
        local x, y = p.x + p.w / 2, p.y + p.h / 2
        local st = fx.swimOf(p, x, y)
        fx.stepSwim(st, x, y, dt, 0.42, 520)
        local rig = fx.rigFor(playerArt(game), x, y)
        if rig then
            fx.stepRig(rig, st, x, y, dt)
            -- The wake: bubbles shed from the tail tip while it swims (the
            -- art's wake specks, bent past the tail, read as a torn-off piece).
            fx.wakeT = (fx.wakeT or 0) + dt * math.min(1, (rig.speed or 0) / 300)
            if (rig.speed or 0) > 60 and fx.wakeT > 0.05 and game.mode ~= "title" then
                fx.wakeT = 0
                local e = sprites.entities[rig.art]
                local tx, ty = fx.rigPoint(rig, e.ax, e.h - 2, false)
                Effects.spawn(tx, ty, 1, IVORY, 30, 2 + love.math.random(0, 2), -45, "bubble")
            end
        end
        -- Parallax follows the creature's place on screen, eased.
        local sx, sy = fx.toScreen(game, x, y)
        local tx, ty = sx - VIEW_W / 2, sy - VIEW_H * 0.72
        if settings.reducedMotion or game.mode == "title" then tx, ty = 0, 0 end
        local e = math.min(1, dt * 3)
        fx.parX = fx.parX + (tx - fx.parX) * e
        fx.parY = fx.parY + (ty - fx.parY) * e
    end
    local aliens = game.aliens
    for i = 1, #(aliens or {}) do
        local a = aliens[i]
        fx.stepSwim(fx.swimOf(a, a.cx, a.cy), a.cx, a.cy, dt, 0.3, 240)
        if a.venom and love.math.random() < dt * 6 then
            Effects.spawn(a.cx + (love.math.random() - 0.5) * 16, a.cy, 1, fx.ACID, 20, 2, 70, "speck")
        end
    end
    local boss = game.boss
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
    if settings.reducedMotion then return 0, st.lean end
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

fx.SHADOW = { 0, 0, 0 }

-- Statuses on screen: a tint per status (it wins over the form tint),
-- paralysed fish hang still, frenzied ones jitter, venomed ones drip.
fx.STATUS = {
    para   = { 0.78, 0.9, 1.0 },      -- frost white
    frenzy = { 1.0, 0.52, 0.56 },     -- ember
    venom  = { 0.72, 1.0, 0.5 },      -- acid
}
-- A statused jelly's lights burn the status colour (light follows events),
-- and a translucent wash of it lies over the body. The recolour shader keeps
-- each pixel's brightness and swaps its colour.
fx.STATUS_SHINE = { para = { 0.85, 0.95, 1.0 }, frenzy = hex("#FF2E3F"), venom = hex("#9BFF3C") }
function fx.statusShine(a)
    if a.para then return fx.STATUS_SHINE.para, 0.5 end
    if a.frenzy then return fx.STATUS_SHINE.frenzy, 0.3 + 0.2 * ui.wave(14) end
    if a.venom then return fx.STATUS_SHINE.venom, 0.35 end
    return nil
end

fx.RECOLOR_SHADER = [[
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 p = Texel(tex, tc);
    float l = max(p.r, max(p.g, p.b));
    return vec4(color.rgb * (0.35 + 0.65 * l), p.a * color.a);
}
]]
-- Dissolving deaths (the visual polish plan C9; the owner's pick): a dead
-- fish keeps its last pose for DISSOLVE_TIME and burns away art pixel by
-- art pixel (noise on the sheet's own texels, so it stays pixel art), a
-- glowing edge in the water's light running ahead of the hole.
fx.DISSOLVE_TIME, fx.DISSOLVE_MAX = 0.42, 40
fx.DISSOLVE_SHADER = [[
extern number k;
extern vec2 texel;
extern vec3 edge;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc) * color;
    if (c.a <= 0.0) return c;
    vec2 p = floor(tc / texel);
    float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    if (n < k) return vec4(0.0);
    if (n < k + 0.16) return vec4(edge, c.a);
    return c;
}
]]
fx.dying = {}
-- A fish died: its pose now, to dissolve (the kill event's enemy).
function fx.dissolveFrom(a)
    if not (sprites and a) or a.type == "mothership" or #fx.dying >= fx.DISSOLVE_MAX then return end
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, now())
    if not name or warp or not sprites.entities[name] then return end
    local c = fx.lightTint(cx)
    fx.dying[#fx.dying + 1] = { name = name, anim = anim, frame = frame, x = cx, y = cy, flip = flip, rot = rot,
        t0 = now(), edge = { 0.45 + 0.25 * c[1], 0.8 + 0.2 * c[2], 0.9 + 0.1 * c[3] } }   -- (bioluminescent, the light's tint on it)
end
-- The dissolve batched (the performance pass, 2026-12-04: a shader switch
-- and three sends a dying fish made a mass kill's frame 25-35 ms): the
-- progress rides on each draw's alpha and the edge's light on its colour,
-- so the shader's one uniform is the sheet's texel, and a sheet's dying
-- fish draw in one batch.
fx.DISSOLVE_BATCH_SHADER = [[
extern vec2 texel;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc);
    if (c.a <= 0.0) return c;
    vec2 p = floor(tc / texel);
    float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    if (n < color.a) return vec4(0.0);
    if (n < color.a + 0.16) return vec4(color.rgb, c.a);
    return c;
}
]]
-- A sheet's texel size, kept (no table a draw).
fx.texels = setmetatable({}, { __mode = "k" })
function fx.texelOf(img)
    local v = fx.texels[img]
    if not v then v = { 1 / img:getWidth(), 1 / img:getHeight() }; fx.texels[img] = v end
    return v
end

-- Group list's items by key(item), those keep(item) allows, into the reused
-- G: G.names in first-seen order, G.groups[name] = { n = count, items... }.
-- (Reused tables: no garbage a frame once warm.)
function fx.groupInto(G, list, key, keep)
    local names, groups = G.names, G.groups
    for i = 1, #names do
        local g = groups[names[i]]
        for k = 1, g.n do g[k] = nil end
        g.n = 0
    end
    for i = #names, 1, -1 do names[i] = nil end
    for i = 1, #list do
        local it = list[i]
        if not keep or keep(it) then
            local name = key(it)
            if name then
                local g = groups[name]
                if not g then g = { n = 0 }; groups[name] = g end
                if g.n == 0 then names[#names + 1] = name end
                g.n = g.n + 1
                g[g.n] = it
            end
        end
    end
    return G
end
fx.dyingGroups = { names = {}, groups = {} }
function fx.dyingKey(d) return d.name end

function fx.drawDying()
    local list = fx.dying
    if #list == 0 then return end
    local t = now()
    for i = #list, 1, -1 do
        if (t - list[i].t0) / fx.DISSOLVE_TIME >= 1 then table.remove(list, i) end
    end
    if #list == 0 then return end
    local sh = ui.shader("dissolveBatch", fx.DISSOLVE_BATCH_SHADER)
    if not sh then return end
    local G = fx.groupInto(fx.dyingGroups, list, fx.dyingKey)
    love.graphics.setShader(sh)
    local saved = sprites.tint
    for _, name in ipairs(G.names) do
        sh:send("texel", fx.texelOf(sprites.entities[name].image))
        local g = G.groups[name]
        for k = 1, g.n do
            local d = g[k]
            sprites.tint = d.edge                      -- (the edge's light, and the progress as alpha)
            sprites:draw(d.name, d.anim, d.frame, d.x, d.y, d.flip, (t - d.t0) / fx.DISSOLVE_TIME, d.rot)
        end
    end
    sprites.tint = saved
    love.graphics.setShader()
end

-- A fish warping in dissolves in from the dark (the polish plan C9): its
-- body, the dissolve run backwards over the warp (1 at the start, 0 when
-- it has arrived), under the warp's own ring.
function fx.drawSpawnIn(a, t)
    if not (sprites and a.state == "warping") then return end
    local name = fx.formArt(a)
    if not (sprites.entities[name] and sprites:has(name, "idle")) then return end
    local sh = ui.shader("dissolve", fx.DISSOLVE_SHADER)
    if not sh then return end
    local img = sprites.entities[name].image
    sh:send("k", math.max(0, math.min(1, (a.warp or 0) / Game.WARP_TIME)))
    sh:send("texel", { 1 / img:getWidth(), 1 / img:getHeight() })
    sh:send("edge", { 0.45, 0.9, 1 })
    love.graphics.setShader(sh)
    sprites:draw(name, "idle", sprites:frameAt(name, "idle", t), a.cx, a.cy, false, 1, 0)
    love.graphics.setShader()
end

function fx.recolor()
    if fx.recolorShader == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.RECOLOR_SHADER)
        fx.recolorShader = ok and sh or false
    end
    return fx.recolorShader or nil
end
fx.ACID = hex("#9BFF3C")
fx.EMBER = hex("#FF2E3F")

-- Card variants (cards.lua VARIANTS; the user's playtest notes, 2026-11-29):
-- a mode per variant. A card wears its variant through the card shader
-- (fx.CARD_SHADER, below); a held item's small icon through this one, the
-- same looks in miniature: shiny richer with a glint, foil metal under a
-- sheen, holographic a rainbow, negative inverted.
fx.VARIANT_MODE = { shiny = 1, foil = 2, holo = 3, negative = 4 }
-- (The deep-sea looks, 2026-11-30: Glowing a bioluminescent pulse, Nacre a
-- pearl sheen, Iridescent a comb jelly's running rainbow, Abyssal dark and
-- inverted, edged in pale light.)
fx.VARIANT_COLOR = { shiny = { 0.55, 1, 0.85 }, foil = { 0.96, 0.9, 0.94 }, holo = { 0.7, 0.85, 1 }, negative = { 0.2, 0.2, 0.3 } }
fx.VARIANT_SHADER = [[
extern number mode;
extern number time;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float band(float s, float pos, float w) {
    float d = (s - pos) / w;
    return floor(exp(-d * d) * 5.0) / 5.0;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc) * color;
    if (c.a <= 0.0) return c;
    vec2 cell = floor(sc / 3.0);
    float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
    float s = fract((cell.x * 0.75 + cell.y * 0.45) / 40.0 - time * 0.25);
    if (mode < 1.5) {
        // Glowing: a bioluminescent pulse.
        float pulse = floor((0.5 + 0.5 * sin(time * 2.2)) * 4.0) / 4.0;
        c.rgb += (0.12 + 0.22 * pulse) * smoothstep(0.25, 0.9, l) * vec3(0.4, 1.0, 0.8);
    } else if (mode < 2.5) {
        // Nacre: a pearl sheen.
        vec3 pearl = mix(vec3(1.0, 0.86, 0.92), vec3(0.86, 1.0, 0.93), 0.5 + 0.5 * sin(s * 12.0 + time));
        c.rgb = mix(c.rgb, vec3(l) * pearl * 1.2 + 0.06, 0.6) + band(s, 0.5, 0.12) * 0.45 * pearl;
    } else if (mode < 3.5) {
        // Iridescent: a comb jelly's running rainbow.
        vec3 rb = hue(fract(cell.y / 6.0 - time * 0.5));
        float comb = (mod(cell.y, 3.0) < 1.0) ? 1.0 : 0.35;
        c.rgb = 1.0 - (1.0 - c.rgb) * (1.0 - rb * (0.25 + 0.45 * l) * comb);
    } else {
        // Abyssal: opposite colours at the same brightness, cold.
        vec3 inv = vec3(1.0) - c.rgb;
        inv += l - dot(inv, vec3(0.299, 0.587, 0.114));
        c.rgb = mix(vec3(l), inv, 0.75) * vec3(0.8, 0.88, 1.05) * 0.85;
    }
    c.rgb = clamp(c.rgb, 0.0, 1.0);
    return c;
}
]]
-- The card shader (the user, 2026-11-29: card effects "should be done
-- through lua filters and shaders"). A card is drawn into its layer's canvas
-- (ui.layer), then the canvas through this shader on a subdivided mesh:
-- - the vertex stage tilts the card in perspective (ui.cardTilt);
-- - the pixel stage lays the variant's effect over the whole card (frame,
--   art, text): its pattern snapped to the art's pixels, its light moving
--   with the tilt and a slow drift. Shiny: richer colour, a glint sweeping
--   across, pixel stars twinkling. Foil: brushed metal under two bands of
--   light. Holographic: a rainbow that shifts as the card tilts, on a fine
--   grid. Negative: inverted, a cool shine across it.
-- Holes (the variant pill, the FUSION mark) stay unshaded; dim darkens it.
fx.CARD_SHADER = [[
uniform vec2 tilt;
uniform vec2 res;
uniform vec2 pivot;
#ifdef VERTEX
uniform float focal;
vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vec2 p = (vertex_position.xy - pivot) * res;
    float cy = cos(tilt.x), sy = sin(tilt.x);
    float cx = cos(tilt.y), sx = sin(tilt.y);
    vec3 q = vec3(p.x * cy, p.y, p.x * sy);
    q = vec3(q.x, q.y * cx - q.z * sx, q.y * sx + q.z * cx);
    float k = focal / (focal + q.z);
    vertex_position.xy = pivot + q.xy * k / res;
    return transform_projection * vertex_position;
}
#endif
#ifdef PIXEL
uniform float mode;
uniform float time;
uniform float px;
uniform float dim;
uniform vec4 rect;
uniform vec4 hole1;
uniform vec4 hole2;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float band(float s, float pos, float w) {
    float d = (s - pos) / w;
    return floor(exp(-d * d) * 5.0) / 5.0;
}
bool inside(vec2 uv, vec4 r) { return uv.x >= r.x && uv.y >= r.y && uv.x <= r.z && uv.y <= r.w; }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
    vec4 t = Texel(tex, uv);
    if (mode < 0.5 || t.a <= 0.003 || !inside(uv, rect) || inside(uv, hole1) || inside(uv, hole2)) {
        return vec4(t.rgb * (1.0 - dim), t.a) * color;
    }
    vec2 rel = (uv - rect.xy) * res / px;
    vec2 cell = floor(rel);
    vec2 size = max(vec2(1.0), (rect.zw - rect.xy) * res / px);
    vec2 q = cell / size;
    vec3 c = t.rgb / t.a;
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    float lt = tilt.x * 2.6 + tilt.y * 1.4 + sin(time * 0.45) * 0.2;
    float s = q.x * 0.75 + q.y * 0.45;
    // How near the card's edge this pixel is (0 at the edge).
    float edge = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
    if (mode < 1.5) {
        // Glowing: a bioluminescent pulse, strongest round the edges, the
        // bright parts lit from within, and motes of light drifting up.
        float lift = smoothstep(0.3, 0.85, l);
        float pulse = floor((0.5 + 0.5 * sin(time * 2.2 + lt)) * 5.0) / 5.0;
        float rim = 1.0 - smoothstep(0.0, 0.16, edge);
        c += (0.1 + 0.25 * pulse) * lift * vec3(0.45, 1.0, 0.82);
        c += rim * (0.15 + 0.45 * pulse) * vec3(0.3, 0.95, 0.8);
        vec2 home = floor(cell / 9.0);
        float h = hash(home);
        float rise = fract(time * 0.12 + h);
        vec2 mote = vec2(home.x * 9.0 + 2.0 + floor(hash(home + 5.7) * 5.0), (home.y + 1.0 - rise) * 9.0);
        vec2 mq = mote / size;
        bool clear = mq.y < 0.33 || mq.y > 0.8 || mq.x < 0.1 || mq.x > 0.9;
        if (h > 0.55 && clear && abs(cell.x - mote.x) < 0.5 && abs(cell.y - floor(mote.y)) < 0.5) {
            c += (1.0 - lift) * vec3(0.55, 1.0, 0.85) * (1.0 - abs(rise - 0.5) * 2.0);
        }
    } else if (mode < 2.5) {
        // Nacre: mother-of-pearl, the colours softened toward pale pearl, a
        // pink-and-green sheen sweeping across as the card tilts.
        vec3 pearl = mix(vec3(1.0, 0.86, 0.92), vec3(0.86, 1.0, 0.93), 0.5 + 0.5 * sin(q.x * 9.0 - q.y * 6.0 + time * 0.8));
        vec3 m = mix(c, vec3(l) * pearl * 1.2 + 0.06, 0.62);
        float pos = 0.55 + lt * 0.8 + sin(time * 0.6) * 0.15;
        float s2 = q.x * 0.6 - q.y * 0.55 + 0.3;
        float b = band(s2, pos, 0.18) * 0.6 + band(s2, pos - 0.28, 0.05) * 0.45;
        c = m + b * pearl * (0.4 + 0.6 * l);
    } else if (mode < 3.5) {
        // Iridescent: a comb jelly's rainbow running in bands down its comb
        // rows, brighter on the bright parts.
        vec3 rb = hue(fract(q.y * 2.5 + q.x * 0.3 - time * 0.35 + lt * 0.5));
        float comb = (mod(cell.y, 4.0) < 1.0) ? 1.0 : 0.45;
        float w = (0.2 + 0.5 * l) * comb;
        c = 1.0 - (1.0 - c) * (1.0 - rb * w);
        c += band(fract(q.y * 1.2 - time * 0.25), 0.5, 0.06) * rb * 0.4;
    } else {
        // Abyssal: its colours turned to their opposites but each pixel as
        // dark or bright as it was (so it stays dark and its text reads),
        // cold and dimmed, its edges lit pale and a few slow motes.
        vec3 inv = vec3(1.0) - c;
        inv += l - dot(inv, vec3(0.299, 0.587, 0.114));
        inv = mix(vec3(l), inv, 0.75) * vec3(0.8, 0.88, 1.05) * 0.85;
        c = clamp(inv, 0.0, 1.0) + vec3(0.01, 0.015, 0.04);
        float rim = 1.0 - smoothstep(0.0, 0.07, edge);
        c += rim * (0.35 + 0.15 * sin(time * 1.3)) * vec3(0.75, 0.85, 1.0);
        vec2 home = floor(cell / 12.0);
        float h = hash(home + 2.3);
        vec2 mote = home * 12.0 + floor(vec2(hash(home + 9.1), fract(hash(home + 4.4) + time * 0.05)) * 12.0);
        if (h > 0.6 && abs(cell.x - mote.x) < 0.5 && abs(cell.y - mote.y) < 0.5) c += vec3(0.5, 0.6, 0.8) * 0.6;
    }
    c = clamp(c, 0.0, 1.0) * (1.0 - dim);
    return vec4(c * t.a, t.a) * color;
}
#endif
]]
function fx.cardShader()
    if fx.cardShaderObj == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.CARD_SHADER)
        fx.cardShaderObj = ok and sh or false
        if not ok then print("card shader: " .. tostring(sh)) end
    end
    return fx.cardShaderObj or nil
end
-- A unit square in n x n cells, so the tilt's perspective bends smoothly.
function fx.cardMesh()
    if not fx.cardMeshObj then
        local n, verts, map = 12, {}, {}
        for j = 0, n do
            for i = 0, n do verts[#verts + 1] = { i / n, j / n, i / n, j / n, 1, 1, 1, 1 } end
        end
        for j = 0, n - 1 do
            for i = 0, n - 1 do
                local a = j * (n + 1) + i + 1
                local b, c = a + 1, a + n + 1
                local d = c + 1
                for _, v in ipairs({ a, b, c, b, d, c }) do map[#map + 1] = v end
            end
        end
        fx.cardMeshObj = love.graphics.newMesh(verts, "triangles", "static")
        fx.cardMeshObj:setVertexMap(map)
    end
    return fx.cardMeshObj
end
-- Draw a layer's canvas (ui.layer) through the card shader. Returns false
-- when the shader is unavailable (the caller draws it plain).
-- (The sends' vectors, reused: a send copies them into the shader. The
-- performance pass, 2026-12-04: two closures and six tables a card a frame.)
fx.cardScratch = { tilt = { 0, 0 }, res = { 0, 0 }, pivot = { 0, 0 }, rect = { 0, 0, 0, 0 },
    hole1 = { 0, 0, 0, 0 }, hole2 = { 0, 0, 0, 0 }, none = { -1, -1, -1, -1 } }
function fx.cardSend(sh, name, value)
    if sh:hasUniform(name) then sh:send(name, value) end
end
-- The card-space rect (x0, y0)-(x1, y1) into out.
function fx.cardUV(out, m, x, y, k, cw, ch, x0, y0, x1, y1)
    out[1], out[2] = (m + x0 - x) * k / cw, (m + y0 - y) * k / ch
    out[3], out[4] = (m + x1 - x) * k / cw, (m + y1 - y) * k / ch
    return out
end
function fx.drawCardLayer(L, look, x, y, w, h, m, k, cx, cy, rot, sc)
    local sh = fx.cardShader()
    if not sh then return false end
    local cw, ch = L.w, L.h
    local V, send, uv = fx.cardScratch, fx.cardSend, fx.cardUV
    local px, py = (m + w / 2) * k / cw, (m + h / 2) * k / ch
    send(sh, "mode", fx.VARIANT_MODE[look.variant] or 0)
    send(sh, "time", settings.reducedMotion and 0 or now())
    V.tilt[1], V.tilt[2] = look.tx or 0, look.ty or 0
    send(sh, "tilt", V.tilt)
    V.res[1], V.res[2] = cw, ch
    send(sh, "res", V.res)
    V.pivot[1], V.pivot[2] = px, py
    send(sh, "pivot", V.pivot)
    send(sh, "focal", 1.8 * math.max(cw, ch))
    send(sh, "px", Sprites.SCALE * k)
    send(sh, "dim", look.dim or 0)
    send(sh, "rect", uv(V.rect, m, x, y, k, cw, ch, x, y, x + w, y + h))
    local holes = look.holes
    local h1, h2 = holes and holes[1], holes and holes[2]
    send(sh, "hole1", h1 and uv(V.hole1, m, x, y, k, cw, ch, h1[1], h1[2], h1[3], h1[4]) or V.none)
    send(sh, "hole2", h2 and uv(V.hole2, m, x, y, k, cw, ch, h2[1], h2[2], h2[3], h2[4]) or V.none)
    local mesh = fx.cardMesh()
    mesh:setTexture(L.canvas)
    love.graphics.setShader(sh)
    love.graphics.draw(mesh, cx, cy, rot, sc / k * cw, sc / k * ch, px, py)
    love.graphics.setShader()
    return true
end

-- Set the variant's shader (nil: none) for a small icon (a held item's).
-- Returns whether one was set.
function fx.useVariant(v)
    if not v then return false end
    if fx.variantShader == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.VARIANT_SHADER)
        fx.variantShader = ok and sh or false
    end
    local sh = fx.variantShader
    if not sh then return false end
    sh:send("mode", fx.VARIANT_MODE[v] or 1)
    sh:send("time", settings.reducedMotion and 0 or now())
    love.graphics.setShader(sh)
    return true
end

-- What a variant does, in words (the pick screen and the views).
function fx.variantText(v)
    local V = Cards.VARIANTS[v]
    if not V then return "" end
    return V.name .. ": " .. V.job .. "."
end

-- What a variant does, short (the Collection's column).
function fx.variantShort(v)
    local V = Cards.VARIANTS[v]
    if not V then return "" end
    return V.name .. ": " .. V.short .. "."
end

-- The Collection's marks for the variants found: a dot each, in the
-- variant's colour, lit when found (a ring when not).
function ui.drawVariantDots(found, cx, y)
    local step = 9
    local x0 = cx - step * (#Cards.VARIANT_ORDER - 1) / 2
    for k, v in ipairs(Cards.VARIANT_ORDER) do
        local c = fx.VARIANT_COLOR[v]
        if v == "negative" then c = IVORY end
        local x = x0 + (k - 1) * step
        if found[v] then
            love.graphics.setColor(c[1], c[2], c[3], 1)
            love.graphics.circle("fill", x, y, 3, 8)
        else
            love.graphics.setColor(c[1], c[2], c[3], 0.3)
            love.graphics.circle("line", x, y, 3, 8)
        end
    end
end

-- The variant's pill at a card's foot (ui.variantMarkY).
function ui.drawVariantMark(v, cx, y)
    local V = Cards.VARIANTS[v]
    if not V then return end
    local font = fonts.small
    local w = font:getWidth(V.name) + 24
    local h = font:getHeight() + 8
    local neg = v == "negative"
    love.graphics.setColor(neg and 0.92 or VOID[1], neg and 0.92 or VOID[2], neg and 0.88 or VOID[3], 0.95)
    love.graphics.rectangle("fill", cx - w / 2, y - h / 2, w, h, h / 2, h / 2)
    if v == "holo" then
        ui.rainbowText(V.name, cx, y - font:getHeight() / 2 + (fonts.pixel and 1 or 0), font, 1, 0.4)
    else
        local c = fx.VARIANT_COLOR[v]
        love.graphics.setFont(font)
        love.graphics.setColor(c[1], c[2], c[3], 1)
        love.graphics.printf(V.name, cx - w / 2, y - font:getHeight() / 2 + (fonts.pixel and 1 or 0), w, "center")
    end
end
function fx.statusTint(a)
    if a.para then return fx.STATUS.para end
    if a.frenzy then return fx.STATUS.frenzy end
    if a.venom then return fx.STATUS.venom end
    return nil
end

-- The dash recharge bar (user request): a thin see-through bar over the
-- creature's head while a dash charge regrows. It fades in, fills as the
-- charge comes back, flashes when it does, and fades out once every charge
-- is full. It stays above the creature on screen whichever way it faces.
fx.dashBarA, fx.dashBarPop, fx.lastDashCharges = 0, 0, 0
function fx.updateDashBar(dt)
    if not (game and game.stats) then return end
    local have = game.dashCharges or 0
    local recharging = have < (game.stats.dashCharges or 1)
    fx.dashBarA = fx.dashBarA + ((recharging and 1 or 0) - fx.dashBarA) * math.min(1, dt * 10)
    if have > fx.lastDashCharges then fx.dashBarPop = 1 end
    fx.lastDashCharges = have
    fx.dashBarPop = math.max(0, fx.dashBarPop - dt * 4)
end

-- The Anglerfish's lures: bioluminescent orbs on a faint filament, flickering
-- irregularly (research/bioluminescence-visuals.md: lures pulse unevenly).
-- Phase 2 (research/items-design.md) -----------------------------------------
fx.arcs, fx.coldFlash = {}, -9

-- Phase 3, the shot types (shots.lua): the beam, the rings, the roe sacs and
-- the tongue, drawn in the world.
fx.ACID_BEAM = hex("#9BFF3C")
function fx.drawShots(state)
    local S = state.shots
    if not S then return end
    local t = now()
    local calm = settings.reducedMotion
    love.graphics.setBlendMode("add")
    -- Acid Jet: a flickering column with a bright core.
    local beam = S.beam
    if beam and beam.x then
        local top = state.world.top
        local flick = calm and 1 or (0.85 + 0.15 * math.sin(t * 47))
        local c = fx.ACID_BEAM
        -- Along the aim (shots.lua): drawn as a column in its own frame,
        -- turned from straight up to the aim.
        local ax, ay = beam.ax or 0, beam.ay or -1
        local len = beam.len or (beam.bottom - top)
        love.graphics.push()
        love.graphics.translate(beam.ox or beam.x, beam.oy or beam.bottom)
        love.graphics.rotate(math.atan2(ax, -ay))
        for _, ox in ipairs(beam.offsets or { 0 }) do          -- Twin Maws: beams side by side
            love.graphics.setColor(c[1], c[2], c[3], 0.22 * flick)
            love.graphics.rectangle("fill", ox - beam.width, -len, beam.width * 2, len)
            love.graphics.setColor(c[1], c[2], c[3], 0.55 * flick)
            love.graphics.rectangle("fill", ox - beam.width / 2, -len, beam.width, len)
            love.graphics.setColor(MINT[1], 1, MINT[3], 0.9)
            love.graphics.rectangle("fill", ox - beam.width / 6, -len, beam.width / 3, len)
        end
        love.graphics.pop()
    end
    -- Shock Coil: a jagged electric ring.
    for _, c in ipairs(S.coils) do
        if c.x then
            local fade = 1 - c.r / c.max
            local pts = {}
            local n = 40
            for k = 0, n do
                local a = k / n * 2 * math.pi
                local jag = calm and 0 or (math.sin(a * 9 + t * 30) * 4 + math.sin(a * 17 - t * 41) * 3)
                pts[#pts + 1] = c.x + math.cos(a) * (c.r + jag)
                pts[#pts + 1] = c.y + math.sin(a) * (c.r + jag)
            end
            love.graphics.setLineWidth(6)
            love.graphics.setColor(0.31, 0.85, 1, 0.3 * fade)
            love.graphics.line(pts)
            love.graphics.setLineWidth(2)
            love.graphics.setColor(0.9, 0.97, 1, 0.9 * fade)
            love.graphics.line(pts)
            love.graphics.setLineWidth(1)
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- One arc as hand-drawn lightning (art/src/bolt.lua): segments chained
-- along its jagged path, on one art-pixel grid; the channel flashes, kinks
-- the other way and fades over the arc's 0.15 s (k, 0..1). A Pack Hunter
-- lunge (shadow) is the same channel dark and violet, its light faint.
function fx.drawBolt(a, pts, k, t)
    local S = Sprites.SCALE
    local cx, cy = (a.x1 + a.x2) / 2, (a.y1 + a.y2) / 2
    local frame = (k < 0.33) and 1 or ((k < 0.7) and 2 or 3)
    if (a.t0 * 7) % 1 < 0.5 and frame < 3 then frame = 3 - frame end    -- some arcs kink the other way first
    local n = 0
    for i = 1, #pts - 2, 2 do
        n = Effects.chainPieces(n, "bolt", (pts[i] - cx) / S, (pts[i + 1] - cy) / S,
            (pts[i + 2] - cx) / S, (pts[i + 3] - cy) / S, a.t0 + i, frame)
    end
    Effects.varyPieces(1, n, a.t0, frame)
    local fade = 1 - 0.5 * k
    if a.shadow then
        Effects.drawPieces("bolt", n, cx, cy, t, 0.9 * fade, 0.35 * fade, 0.2 * fade, VIOLET)
    else
        Effects.drawPieces("bolt", n, cx, cy, t, 0.7 * fade, fade, 0.7 * fade)
    end
end

-- The Tiger's bite as its hand-drawn jaws (art/src/tiger_bite.lua and
-- tiger_gorge.lua, art/QUEUE.md job 19), by the sheets' contract: turned to
-- the bite's aim, k = its reach over the drawn reach. The open frames are
-- stretched across so the jaws lie on the cone's edges; the shut ones lie on
-- the midline, so they scale evenly. A bite much wider than its drawing
-- (Heavy Pearls, Hunter's Eye, Thrashing Jaw II's echo) opens as its two
-- halves turned outward instead, so the jaws keep their shape. False
-- without the art.
fx.biteQuads = {}
function fx.drawBiteSprite(s, age)
    local name, anim = s.gorge and "tiger_gorge" or "tiger_bite", s.gorge and "gorge" or "bite"
    if not (sprites and sprites:has(name, anim)) then return false end
    local e = sprites.entities[name]
    local M = e.meta
    local frame = sprites:frameAt(name, anim, age)
    local S = Sprites.SCALE
    local k = s.r / (M.reach * S)
    local e1, ef = math.rad(M.edge[1]), math.rad(M.edge[frame] or 0)
    local open = ef > 0
    local halves = open and s.half > e1 + math.rad(s.gorge and 2 or 20)
    local sy = k
    if open and not halves and e1 < math.rad(60) then                -- (the gorge's 90-degree gape is never stretched)
        sy = k * math.tan(math.min(s.half, e1 + math.rad(20))) / math.tan(e1)
    end
    local L = fx.light
    for _, layer in ipairs({ anim, anim .. "_glow" }) do
        local a = e.anims[layer]
        if a then
            local quad = a.quads[frame] or a.quads[1]
            if layer == anim then
                love.graphics.setColor(1, 1, 1, 0.92)
            else
                love.graphics.setBlendMode("add")
                love.graphics.setColor(1, 1, 1, L.glow)
            end
            if halves then
                local turn = (s.half - e1) * ef / e1
                local key = name .. layer .. frame
                local hq = fx.biteQuads[key]
                if not hq then
                    local qx, qy, qw, qh = quad:getViewport()
                    local iw, ih = e.image:getDimensions()
                    local sp = M.split
                    hq = { love.graphics.newQuad(qx, qy, qw, sp + 1, iw, ih),
                           love.graphics.newQuad(qx, qy + sp, qw, qh - sp, iw, ih) }
                    fx.biteQuads[key] = hq
                end
                love.graphics.draw(e.image, hq[1], s.x, s.y, s.ang - turn, S * k, S * k, e.ax, e.ay)
                love.graphics.draw(e.image, hq[2], s.x, s.y, s.ang + turn, S * k, S * k, e.ax, e.ay - M.split)
            else
                love.graphics.draw(e.image, quad, s.x, s.y, s.ang, S * k, S * sy, e.ax, e.ay)
            end
        end
    end
    love.graphics.setBlendMode("alpha")
    return true
end

-- The Tiger's bite (game.lua dashBurst; the owner, 2026-12-04: "a cone
-- extended out for a 'bite' on each dash"): its sprite (fx.drawBiteSprite);
-- without the art, its cone flashes, its jaws open along its edges, then
-- snap shut down its middle and fade, on the art-pixel grid.
fx.snaps = {}
function fx.drawSnaps()
    local t = now()
    for i = #fx.snaps, 1, -1 do
        local s = fx.snaps[i]
        local k = (t - s.t0) / (s.gorge and 0.32 or 0.22)
        if k >= 1 then
            table.remove(fx.snaps, i)
        elseif fx.drawBiteSprite(s, t - s.t0) then
            -- (drawn)
        else
            local close = (k < 0.35) and 0 or math.min(1, (k - 0.35) / 0.25)
            local fade = (k < 0.6) and 1 or (1 - (k - 0.6) / 0.4)
            local h = s.half * (1 - 0.85 * close)
            local c = s.gorge and AMBER or IVORY
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.22 * fade)
            fx.tellWedge(s.x, s.y, s.ang - h, s.ang + h, s.r)
            love.graphics.setColor(c[1], c[2], c[3], 0.9 * fade)
            for _, side in ipairs({ -1, 1 }) do
                local a = s.ang + side * h
                fx.tellLine(s.x + math.cos(a) * s.r * 0.2, s.y + math.sin(a) * s.r * 0.2,
                    s.x + math.cos(a) * s.r, s.y + math.sin(a) * s.r, 2, 1, 0)
            end
            love.graphics.setColor(c[1], c[2], c[3], 0.6 * fade)
            fx.tellRing(s.x, s.y, s.r, 1, 1, 0, nil, s.ang - h, s.ang + h)
        end
    end
end

-- Arc Nerve: a jagged bolt from fish to fish, gone in 0.15 s.
function fx.drawArcs()
    local t = now()
    for i = #fx.arcs, 1, -1 do
        local a = fx.arcs[i]
        local k = (t - a.t0) / 0.15
        if k >= 1 then
            table.remove(fx.arcs, i)
        else
            local pts = { a.x1, a.y1 }
            for s = 1, 4 do
                local u = s / 5
                local jx = (math.sin(a.t0 * 97 + s * 13.1) * 10)
                local jy = (math.sin(a.t0 * 71 + s * 7.3) * 10)
                pts[#pts + 1] = a.x1 + (a.x2 - a.x1) * u + jx
                pts[#pts + 1] = a.y1 + (a.y2 - a.y1) * u + jy
            end
            pts[#pts + 1], pts[#pts + 2] = a.x2, a.y2
            if sprites and sprites:has("bolt") then
                fx.drawBolt(a, pts, k, t)
            elseif a.shadow then
                love.graphics.setLineWidth(9)
                love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.55 * (1 - k))
                love.graphics.line(a.x1, a.y1, a.x2, a.y2)
                love.graphics.setLineWidth(2)
                love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.7 * (1 - k))
                love.graphics.line(a.x1, a.y1, a.x2, a.y2)
                love.graphics.setLineWidth(1)
            else
                love.graphics.setBlendMode("add")
                love.graphics.setLineWidth(5)
                love.graphics.setColor(0.31, 0.85, 1, 0.35 * (1 - k))
                love.graphics.line(pts)
                love.graphics.setLineWidth(2)
                love.graphics.setColor(0.9, 0.97, 1, 0.95 * (1 - k))
                love.graphics.line(pts)
                love.graphics.setLineWidth(1)
                love.graphics.setBlendMode("alpha")
            end
        end
    end
end

-- The pools (they stack freely), each with its own look (the user,
-- 2026-11-30: "each should have an interesting and unique visual effect"):
--   blood  Blood in the Water: a dark-red cloud billowing outward in lobes,
--          motes of blood sinking through it
--   acid   Corrosive Maw: a sickly green pool, bubbles rising and popping
--   wake   Scalding Wake: a small hot pool, its rim shimmering, steam wisps
--          rising off it
--   crush  Bone Crusher: crushed bone hanging in the water, splinters
--          glinting as they turn and sink (water doesn't crack)
-- Each pool's shape comes from a hash of where it lies (no rng: the
-- simulation's streams are untouched). Reduced motion holds them still.
local function poolHash(p, k)
    local v = math.sin((p.x or 0) * 12.9898 + (p.y or 0) * 78.233 + k * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function drawBloodPool(p, r, a, t)
    local c = GORE.blood
    for k = 0, 4 do                                   -- five lobes, turning slowly
        local ang = poolHash(p, k) * 6.283 + t * 0.25 * (k % 2 == 0 and 1 or -1)
        local d = r * (0.4 + 0.25 * poolHash(p, k + 9)) * (1 + 0.1 * math.sin(t * 1.3 + k))
        local lr = r * (0.45 + 0.2 * poolHash(p, k + 3))
        love.graphics.setColor(c[1] * 0.8, c[2] * 0.3, c[3] * 0.3, 0.26 * a)
        love.graphics.circle("fill", p.x + math.cos(ang) * d, p.y + math.sin(ang) * d, lr, 18)
    end
    love.graphics.setColor(c[1], c[2] * 0.35, c[3] * 0.35, 0.4 * a)
    love.graphics.circle("fill", p.x, p.y, r * 0.5, 18)
    for k = 0, 3 do                                   -- motes sinking through it
        local u = (poolHash(p, k + 20) + t * 0.35) % 1
        local mx = p.x + (poolHash(p, k + 30) - 0.5) * r * 1.4
        local my = p.y - r * 0.6 + u * r * 1.2
        love.graphics.setColor(c[1], c[2] * 0.6, c[3] * 0.6, 0.55 * a * (1 - u))
        love.graphics.rectangle("fill", math.floor(mx), math.floor(my), 3, 3)
    end
end

local function drawAcidPool(p, r, a, t)
    local c = fx.ACID
    love.graphics.setColor(c[1] * 0.35, c[2] * 0.5, c[3] * 0.15, 0.32 * a)
    love.graphics.circle("fill", p.x, p.y, r, 28)
    love.graphics.setColor(c[1], c[2], c[3], 0.16 * a)
    love.graphics.circle("fill", p.x, p.y, r * 0.7, 24)
    love.graphics.setLineWidth(2)
    for k = 0, 5 do                                   -- bubbles: swell, then pop as a ring
        local u = (poolHash(p, k) + t * (0.6 + 0.4 * poolHash(p, k + 7))) % 1
        local bx = p.x + (poolHash(p, k + 11) - 0.5) * r * 1.3
        local by = p.y + (poolHash(p, k + 17) - 0.5) * r * 1.3
        if u < 0.75 then
            love.graphics.setColor(c[1], c[2], c[3], 0.55 * a)
            love.graphics.circle("fill", bx, by, 1.5 + 4 * u, 10)
        else
            local k2 = (u - 0.75) / 0.25
            love.graphics.setColor(c[1], 1, c[3], 0.6 * a * (1 - k2))
            love.graphics.circle("line", bx, by, 4 + 6 * k2, 12)
        end
    end
    love.graphics.setLineWidth(1)
end

local function drawWakePool(p, r, a, t)
    local pts = {}
    for k = 0, 23 do                                  -- a rim that shimmers with heat
        local ang = k / 24 * 6.283
        local rr = r * (0.88 + 0.06 * math.sin(ang * 9 + t * 9 + poolHash(p, 1) * 6) + 0.04 * math.sin(ang * 4 - t * 6))
        pts[#pts + 1] = p.x + math.cos(ang) * rr
        pts[#pts + 1] = p.y + math.sin(ang) * rr
    end
    love.graphics.setBlendMode("add")                -- hot water glows
    love.graphics.setColor(1, 0.4, 0.08, 0.75 * a)
    love.graphics.polygon("fill", pts)
    love.graphics.setColor(1, 0.85, 0.4, 0.8 * a)
    love.graphics.circle("fill", p.x, p.y, r * 0.38, 14)
    for k = 0, 2 do                                   -- steam wisps rising off it
        local u = (poolHash(p, k + 40) + t * 0.8) % 1
        local wx = p.x + (poolHash(p, k + 50) - 0.5) * r + math.sin(t * 3 + k) * 3
        local wy = p.y - u * r * 1.6
        love.graphics.setColor(0.95, 0.95, 0.9, 0.35 * a * (1 - u))
        love.graphics.circle("fill", wx, wy, 2 + 3 * u, 8)
    end
    love.graphics.setBlendMode("alpha")
end

local function drawCrushPool(p, r, a, t, age)
    -- Crushed bone hanging in the water (interim, until the art agent's
    -- sprite): splinters glinting as they turn and slowly sink, over a pale haze.
    love.graphics.setColor(IVORY[1] * 0.5, IVORY[2] * 0.48, IVORY[3] * 0.45, 0.14 * a)
    love.graphics.circle("fill", p.x, p.y, r * 0.85, 24)
    local spread = math.min(1, age / 0.2)
    for k = 0, 13 do
        local ang = poolHash(p, k) * 6.283
        local d = r * (0.15 + 0.8 * poolHash(p, k + 20)) * spread
        local sx = p.x + math.cos(ang) * d
        local sy = p.y + math.sin(ang) * d + age * 6 * (0.5 + poolHash(p, k + 40))
        local spin = t * (1 + 2 * poolHash(p, k + 60)) + k
        local glint = 0.55 + 0.45 * math.max(0, math.sin(spin * 2))
        love.graphics.push()
        love.graphics.translate(math.floor(sx), math.floor(sy))
        love.graphics.rotate(spin)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.75 * a * glint)
        love.graphics.rectangle("fill", -3, -1, 6, 2)
        love.graphics.pop()
    end
end

-- The hand-drawn pools (art/src/pool_blood.lua, pool_acid.lua, pool_wake.lua)
-- at their own radius, translucent, and their moving bits (pool_bits.lua):
-- blood motes sinking, acid bubbles swelling and popping, steam rising off
-- the wake, and Bone Crusher's splinters and chips turning as they sink
-- (crush has no pool, only its bits). The functions above stay as the
-- fallback when the art is missing.
fx.POOL_ART = { blood = "pool_blood", acid = "pool_acid", wake = "pool_wake" }
fx.POOL_BODY = { blood = 0.75, acid = 0.7, wake = 0.85 }     -- how opaque
fx.POOL_LIGHT = { blood = 0.15, acid = 0.6, wake = 0.8 }     -- how bright its light
fx.POOL_BIT_GLOW = { bubble = "bubble_glow", splinter = "splinter_glow", speck = "speck_glow" }

-- One bit (dx, dy) from pool p's centre, on the pool's art-pixel grid; with
-- glow, its light instead (if it has one).
function fx.drawPoolBit(p, anim, frame, dx, dy, alpha, glow)
    if glow then
        anim = fx.POOL_BIT_GLOW[anim]
        if not anim then return end
    end
    local S = Sprites.SCALE
    sprites:draw("pool_bits", anim, frame, p.x + S * math.floor(dx / S + 0.5),
        p.y + S * math.floor(dy / S + 0.5), false, alpha)
end

-- A pool's bits, placed by its position hash as before.
function fx.poolBits(p, kind, r, a, t, age, glow)
    local anims = sprites.entities.pool_bits.anims
    if kind == "blood" then
        for k = 0, 3 do                                   -- motes sinking through it
            local u = (poolHash(p, k + 20) + t * 0.35) % 1
            fx.drawPoolBit(p, "mote", sprites:frameAt("pool_bits", "mote", t + k * 0.13),
                (poolHash(p, k + 30) - 0.5) * r * 1.4, -r * 0.6 + u * r * 1.2, 0.85 * a * (1 - u), glow)
        end
    elseif kind == "acid" then
        local n = #anims.bubble.quads
        for k = 0, 5 do                                   -- bubbles: swell, then pop
            local u = (poolHash(p, k) + t * (0.6 + 0.4 * poolHash(p, k + 7))) % 1
            fx.drawPoolBit(p, "bubble", math.min(n, 1 + math.floor(u * n)), (poolHash(p, k + 11) - 0.5) * r * 1.2,
                (poolHash(p, k + 17) - 0.5) * r * 1.2 - u * 4, 0.9 * a, glow)
        end
    elseif kind == "wake" then
        local n = #anims.steam.quads
        for k = 0, 2 do                                   -- steam rising off it
            local u = (poolHash(p, k + 40) + t * 0.8) % 1
            fx.drawPoolBit(p, "steam", math.min(n, 1 + math.floor(u * n)),
                (poolHash(p, k + 50) - 0.5) * r + math.sin(t * 3 + k) * 3, -u * r * 1.6, 0.8 * a * (1 - 0.4 * u), glow)
        end
    elseif kind == "crush" then
        local spread = math.min(1, age / 0.2)
        for k = 0, 13 do                                  -- splinters and chips turning as they sink
            local ang = poolHash(p, k) * 6.283
            local d = r * (0.15 + 0.8 * poolHash(p, k + 20)) * spread
            local anim = (k % 3 == 2) and "chip" or "splinter"
            fx.drawPoolBit(p, anim, sprites:frameAt("pool_bits", anim, t * (0.7 + 0.6 * poolHash(p, k + 60)) + k * 0.37),
                math.cos(ang) * d, math.sin(ang) * d + age * 6 * (0.5 + poolHash(p, k + 40)), 0.9 * a, glow)
        end
    end
end

function fx.drawBlood(state)
    local pools = state.trait and state.trait.pools
    if not pools or #pools == 0 then return end
    local calm = settings.reducedMotion
    local t = calm and 0 or now()
    if not (sprites and sprites:has("pool_bits")) then
        for _, p in ipairs(pools) do
            local r = p.r or Traits.BLOOD_RADIUS
            local a = math.min(1, p.t / 0.6)
            local age = (p.life or p.t) - p.t
            local kind = p.kind or (p.crush and "crush") or (p.acid and "acid") or "blood"
            if kind == "crush" then drawCrushPool(p, r, a, t, calm and 1 or age)
            elseif kind == "wake" then drawWakePool(p, r, a, t)
            elseif kind == "acid" then drawAcidPool(p, r, a, t)
            else drawBloodPool(p, r, a, t) end
        end
        return
    end
    -- The pools, then their bits, then every light added on top (each pass
    -- keeps its draws together).
    for pass = 1, 3 do
        if pass == 3 then love.graphics.setBlendMode("add") end
        for _, p in ipairs(pools) do
            local r = p.r or Traits.BLOOD_RADIUS
            local a = math.min(1, p.t / 0.6)
            local age = calm and 1 or ((p.life or p.t) - p.t)
            local kind = p.kind or (p.crush and "crush") or (p.acid and "acid") or "blood"
            local art = fx.POOL_ART[kind]
            if pass ~= 2 and art then
                -- Blood is lit from overhead, so it may turn; acid and the
                -- wake keep their top-left light and only change phase.
                local rot = (kind == "blood") and math.floor(poolHash(p, 2) * 4) * math.pi / 2 or nil
                local f = sprites:frameAt(art, "pool", t + poolHash(p, 3) * sprites:duration(art, "pool"))
                if pass == 1 then
                    sprites:draw(art, "pool", f, p.x, p.y, false, fx.POOL_BODY[kind] * a, rot)
                else
                    local la = fx.POOL_LIGHT[kind] * a
                    if kind ~= "blood" then sprites:drawHalo(art, "pool_glow", f, p.x, p.y, false, 0.35 * la, rot) end
                    sprites:draw(art, "pool_glow", f, p.x, p.y, false, la, rot)
                end
            end
            if pass >= 2 then fx.poolBits(p, kind, r, a, t, age, pass == 3) end
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- One familiar: its own art (the art agent's), turned to its heading, with
-- its glow; until that art exists, a fry tinted in the creature's mint.
-- A card's small effect from its own art (art/src/cardfx_bits.lua, art job
-- 7: an Acid Bubble, Roe Drop's sac), lit with its glow. False when the art
-- is missing, so the caller draws its old shapes.
local function drawBit(anim, x, y)
    if not (sprites and sprites:has("cardfx_bits", anim)) then return false end
    local f = sprites:frameAt("cardfx_bits", anim, settings.reducedMotion and 0 or now())
    sprites:draw("cardfx_bits", anim, f, x, y, false, 1, 0)
    if sprites:has("cardfx_bits", anim .. "_glow") then
        love.graphics.setBlendMode(ui.splitBlend())
        sprites:draw("cardfx_bits", anim .. "_glow", f, x, y, false, 0.9 * fx.light.glow, 0)
        love.graphics.setBlendMode("alpha")
    end
    return true
end

local function drawFamiliar(name, x, y, heading, small)
    local t = now()
    local art = (sprites and sprites:has(name, "idle")) and name or nil
    if art then
        local f = sprites:frameAt(art, "idle", t)
        sprites:draw(art, "idle", f, x, y, false, 1, heading)
        if sprites:has(art, "idle_glow") then
            love.graphics.setBlendMode(ui.splitBlend())
            sprites:draw(art, "idle_glow", f, x, y, false, 0.9, heading)
            love.graphics.setBlendMode("alpha")
        end
    elseif sprites and sprites:has("fry", "idle") then
        sprites.tint = MINT
        local f = sprites:frameAt("fry", "idle", t)
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.scale(small and 0.8 or 1.2)
        sprites:draw("fry", "idle", f, 0, 0, false, 1, heading)
        if sprites:has("fry", "idle_glow") then            -- lit, so it reads as a friend, not a shadow
            love.graphics.setBlendMode(ui.splitBlend())
            sprites.tint = IVORY
            sprites:draw("fry", "idle_glow", f, 0, 0, false, 1, heading)
            love.graphics.setBlendMode("alpha")
        end
        love.graphics.pop()
        sprites.tint = nil
    else
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
        love.graphics.circle("fill", x, y, small and 5 or 8, 12)
    end
end

function fx.drawFamiliars(state)
    local f = state.familiars
    if not f then return end
    if f.remora then drawFamiliar("remora", f.remora.x, f.remora.y, f.remora.aim + math.pi / 2) end
    if f.pilot then
        drawFamiliar("pilot_fish", f.pilot.x, f.pilot.y, 0)
        if f.pilot.t <= 0 then                      -- ready: a small light over it
            love.graphics.setBlendMode("add")
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.25 + 0.15 * fx.light.beat)
            love.graphics.circle("fill", f.pilot.x, f.pilot.y, 16, 16)
            love.graphics.setBlendMode("alpha")
        end
    end
    if f.bait then
        for _, fish in ipairs(f.bait.fish) do drawFamiliar("bait_fish", fish.x, fish.y, fish.heading or 0, true) end
    end
end

-- Phase 5 (arsenal.lua). On the sea floor ("ground", under the fish):
-- anemones, mines, quills, decoys, vents, whirlpools. Over the creature:
-- auras, orbiters, hatchlings, lice, tendrils, the cloak and the Leviathan.
fx.INK = { 0.16, 0.1, 0.24 }
fx.BURST_COLOR = { roe = { 1, 0.6, 0.25 }, decoy = { 0.42, 0.3, 0.6 }, mine = VIOLET, bloom = VIOLET,
    scent = GORE.blood }
-- Thrall (keystone): each risen fish is its own kind, drawn as a mint ghost
-- of itself, facing its prey, fading as its time runs out.
function fx.drawThralls(state)
    local S = state.keystone
    if not (S and sprites and #S.thralls > 0) then return end
    -- Additive, so the dark bodies turn to light: a soft mint glow, then the
    -- fish itself lit mint (a multiplied tint left them nearly black).
    local tex = fx.glowTex()
    love.graphics.setBlendMode("add")
    for _, h in ipairs(S.thralls) do
        local fade = math.min(1, h.life / 1.0)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.35 * fade)
        love.graphics.draw(tex, h.x, h.y, 0, 64 / 32, 64 / 32, 16, 16)
    end
    sprites.tint = MINT
    for _, h in ipairs(S.thralls) do
        local name = fx.formArt({ type = h.type, form = h.form })
        -- Its swimming art; an armoured fish has only its plated idles, the
        -- mothership its "fly" (a risen fish of any kind must draw).
        local anim
        if sprites.entities[name] then
            for _, try in ipairs({ "flight", "idle", "idle_intact", "fly" }) do
                if sprites:has(name, try) then anim = try; break end
            end
        end
        if anim then
            sprites:draw(name, anim, sprites:frameAt(name, anim, now()), h.x, h.y, false,
                0.9 * math.min(1, h.life / 1.0), h.heading or 0)
        end
    end
    sprites.tint = nil
    love.graphics.setBlendMode("alpha")
end

-- The card expansion's things in the water (cardfx2.lua), drawn in code
-- until their art (art/QUEUE.md): on the ground, the venom streamers' and
-- ink lines' trails; over the fish, the lamprey globs latched on.
function fx.drawExpansion(state, layer)
    local s = state.cardfx2
    if not s then return end
    if layer == "ground" then
        local trails = s.trails
        if trails and #trails > 0 then
            for i = 1, #trails do
                local tr = trails[i]
                local k = math.min(1, tr.t / 0.4)
                if tr.kind == "venom" then
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.55 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 3, math.floor(tr.y) - 3, 6, 6)
                elseif tr.kind == "cloud" then              -- Toxic Carcass: a venom cloud
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.16 * k)
                    love.graphics.circle("fill", tr.x, tr.y, tr.r or 50, 24)
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4 * k)
                    love.graphics.circle("line", tr.x, tr.y, tr.r or 50, 24)
                elseif tr.kind == "coral" then
                    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.75 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 5, math.floor(tr.y) - 5, 10, 10)
                    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 2, math.floor(tr.y) - 4, 3, 3)
                else
                    love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.7 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 4, math.floor(tr.y) - 4, 8, 8)
                end
            end
        end
        for _, f in ipairs(s.fruits or {}) do                -- Fruiting Body: a bulb swelling to burst
            local k = 1 + 0.6 * math.max(0, 1 - f.t / 2)
            love.graphics.setColor(0.55, 0.25, 0.45, 1)
            love.graphics.rectangle("fill", f.x - 2, f.y, 4, 10)
            love.graphics.setColor(1, 0.55, 0.8, 1)
            love.graphics.circle("fill", f.x, f.y, 7 * k, 12)
        end
        for _, L in ipairs(s.lures or {}) do                 -- Lure Gut: a hunting lure
            love.graphics.setBlendMode("add")
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.45)
            love.graphics.draw(fx.glowTex(), L.x, L.y, 0, 1.2, 1.2, 16, 16)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(1, 0.95, 0.7, 1)
            love.graphics.circle("fill", L.x, L.y, 4, 8)
        end
        for _, pod in ipairs(s.pods or {}) do                -- Seed Pod: an egg swelling to hatch
            local k = 1 + 0.25 * math.max(0, 1 - pod.t)
            love.graphics.setColor(0.45, 0.3, 0.08, 1)
            love.graphics.circle("fill", pod.x, pod.y, 7 * k, 10)
            love.graphics.setColor(1, 0.86, 0.45, 1)
            love.graphics.circle("fill", pod.x - 1, pod.y - 1, 5 * k, 10)
        end
        local t = now()
        for _, sp in ipairs(s.sparks or {}) do               -- Spark Trail: a flickering spark
            local f = settings.reducedMotion and 0.8 or (0.6 + 0.4 * math.sin(t * 20 + sp.x))
            love.graphics.setColor(0.55, 0.85, 1, f)
            love.graphics.polygon("fill", sp.x, sp.y - 6, sp.x + 4, sp.y, sp.x, sp.y + 6, sp.x - 4, sp.y)
        end
        return
    end
    -- The Gills' companions (cardfx2.lua X.gillsTick), round the creature.
    local g = s.gills
    local p = state.player
    if g and p then
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local t = now()
        if g.mist then
            love.graphics.setColor(fx.ACID[1], fx.ACID[2], fx.ACID[3], 0.07)
            love.graphics.circle("fill", px, py, g.mist, 32)
        end
        if g.halo then
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.25)
            love.graphics.setLineWidth(6)
            love.graphics.circle("line", px, py, g.halo, 40)
            love.graphics.setLineWidth(1)
        end
        if g.ring then
            love.graphics.setColor(0.55, 0.85, 1, 0.35 + 0.2 * fx.light.beat)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", px, py, g.ring, 48)
            love.graphics.setLineWidth(1)
        end
        for _, u in ipairs(g.urchin or {}) do
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 1)
            for k = 0, 7 do
                local a = k / 8 * 2 * math.pi + t
                love.graphics.line(u.x, u.y, u.x + math.cos(a) * 10, u.y + math.sin(a) * 10)
            end
            love.graphics.setColor(0.2, 0.08, 0.3, 1)
            love.graphics.circle("fill", u.x, u.y, 6, 10)
        end
        if g.puffer then
            local r = (g.puffer.puff or 0) > 0 and 14 or 9
            love.graphics.setColor(0.95, 0.85, 0.45, 1)
            love.graphics.circle("fill", g.puffer.x, g.puffer.y, r, 14)
            love.graphics.setColor(0.3, 0.2, 0.05, 1)
            love.graphics.circle("fill", g.puffer.x + r * 0.4, g.puffer.y - 2, 2, 6)
        end
        if g.cucumber then
            love.graphics.setColor(fx.ACID[1] * 0.6, fx.ACID[2] * 0.6, fx.ACID[3] * 0.4, 1)
            love.graphics.ellipse("fill", g.cucumber.x, g.cucumber.y, 12, 6)
        end
        if g.firefly then
            love.graphics.setBlendMode("add")
            love.graphics.setColor(0.45, 0.75, 1, 0.5)
            love.graphics.draw(fx.glowTex(), g.firefly.x, g.firefly.y, 0, 1, 1, 16, 16)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(0.8, 0.95, 1, 1)
            love.graphics.circle("fill", g.firefly.x, g.firefly.y, 3, 8)
        end
        for _, pl in ipairs(g.polyps and g.polyps.list or {}) do
            if pl.x then
                love.graphics.setColor(1, 0.55, 0.8, 1)
                love.graphics.circle("fill", pl.x, pl.y, 6, 10)
                love.graphics.setColor(1, 0.85, 0.95, 1)
                love.graphics.circle("fill", pl.x, pl.y - 2, 2, 6)
            end
        end
        for _, e in ipairs(g.eggs or {}) do
            if e.x then
                local a = (e.regrow or 0) > 0 and 0.25 or 1
                love.graphics.setColor(0.45, 0.3, 0.08, a)
                love.graphics.circle("fill", e.x, e.y, 6, 10)
                love.graphics.setColor(1, 0.86, 0.45, a)
                love.graphics.circle("fill", e.x - 1, e.y - 1, 4, 10)
            end
        end
        if g.hare then
            love.graphics.setColor(0.55, 0.35, 0.7, 1)
            love.graphics.ellipse("fill", g.hare.x, g.hare.y, 11 + 3 * (g.hare.squirt or 0), 7)
        end
        for _, l in ipairs(g.lampreys or {}) do
            if l.x then
                love.graphics.setColor(0.35, 0.12, 0.15, 1)
                love.graphics.setLineWidth(3)
                love.graphics.line(l.x - 6, l.y + 4, l.x + 6, l.y - 4)
                love.graphics.setLineWidth(1)
            end
        end
        if g.cookie then
            love.graphics.setColor(0.6, 0.65, 0.7, 1)
            love.graphics.ellipse("fill", g.cookie.x, g.cookie.y, 9, 4)
        end
        for _, pe in ipairs(g.pearls or {}) do
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.circle("fill", pe.x, pe.y, 6, 12)
            love.graphics.setColor(0.75, 0.7, 0.85, 1)
            love.graphics.circle("line", pe.x, pe.y, 6, 12)
        end
        if g.turtle then
            love.graphics.setColor(0.25, 0.55, 0.35, 1)
            love.graphics.circle("fill", g.turtle.x, g.turtle.y, 10, 12)
            love.graphics.setColor(0.6, 0.85, 0.5, 1)
            love.graphics.circle("line", g.turtle.x, g.turtle.y, 6, 6)
        end
    end
    if g and p and s.beam and s.beam.angle then          -- Lighthouse: the sweeping beam
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local a = s.beam.angle
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.55, 0.85, 1, 0.35)
        love.graphics.setLineWidth(10)
        love.graphics.line(px, py, px + math.cos(a) * 420, py + math.sin(a) * 420)
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.setLineWidth(2)
        love.graphics.line(px, py, px + math.cos(a) * 420, py + math.sin(a) * 420)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
    end
    if p and (s.clamShut or 0) > 0 then                 -- Clam Heart: the shut shell
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.5)
        love.graphics.setLineWidth(4)
        love.graphics.circle("line", px, py, 34, 24)
        love.graphics.setLineWidth(1)
    end
    local latches = s.latches
    if latches and #latches > 0 then
        love.graphics.setLineWidth(3)
        for i = 1, #latches do
            local L = latches[i]
            if not L.a.dead then
                love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.85)
                love.graphics.arc("line", "open", L.a.cx, L.a.cy, math.max(L.a.w, L.a.h) * 0.45, -2.4, -0.7, 8)
            end
        end
        love.graphics.setLineWidth(1)
    end
end

function fx.drawArsenal(state, layer)
    local S = state.arsenal
    if not (S and state.player) then return end
    local t = now()
    local spin = settings.reducedMotion and 0 or t
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    if layer == "ground" then
        for _, an in ipairs(S.anemones) do
            local fade = math.min(1, an.life / 0.6)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.06 * fade)
            love.graphics.circle("fill", an.x, an.y, 90, 32)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.16 * fade)
            love.graphics.circle("line", an.x, an.y, 90, 32)
            drawFamiliar("anemone_sprout", an.x, an.y, 0)
        end
        for _, m in ipairs(S.mines) do
            -- Roe Drop's sac in its art (art job 7); an ink mine (or no art), drawn.
            if not (m.roe and drawBit("roe", m.x, m.y)) then
                local pulse = 0.5 + 0.5 * math.sin(spin * 6)
                love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.9)
                love.graphics.circle("fill", m.x, m.y, 9, 14)
                love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.5 + 0.4 * pulse)
                for k = 0, 5 do
                    local ang = k * math.pi / 3 + spin
                    love.graphics.line(m.x + math.cos(ang) * 8, m.y + math.sin(ang) * 8,
                        m.x + math.cos(ang) * 14, m.y + math.sin(ang) * 14)
                end
                love.graphics.circle("line", m.x, m.y, 9, 14)
            end
        end
        love.graphics.setLineWidth(2)
        for _, q in ipairs(S.quills) do
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], math.min(1, q.life / 0.4))
            love.graphics.line(q.x, q.y + 6, q.x, q.y - 8)
        end
        for _, d in ipairs(S.decoys) do
            local u = 1 - d.t / (d.t0 or 0.8)        -- (a glowing decoy's own delay: cardfx.lua)
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.5 + 0.3 * u)
            love.graphics.circle("fill", d.x, d.y, 14 + 6 * u, 16)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.3 * u)
            love.graphics.circle("line", d.x, d.y, d.r * u, 24)
        end
        local W = state.world
        for _, v in ipairs(S.vents) do
            local a = math.min(1, v.life / 0.3)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.22 * a)
            love.graphics.rectangle("fill", v.x - 22, W.top, 44, W.zoneBottom - W.top)
            love.graphics.setColor(1, 0.85, 0.5, 0.3 * a)
            love.graphics.rectangle("fill", v.x - 7, W.top, 14, W.zoneBottom - W.top)
            love.graphics.setBlendMode("alpha")
        end
        for _, m in ipairs(S.maelstroms) do
            local a = math.min(1, m.life / 0.5, (m.max - m.life) / 0.3)
            for k = 0, 2 do
                love.graphics.setColor(fx.INK[1] + 0.2, fx.INK[2] + 0.3, fx.INK[3] + 0.4, 0.35 * a)
                local pts = {}
                for s = 0, 24 do
                    local u = s / 24
                    local ang = -spin * 4 + k * 2 * math.pi / 3 + u * 5
                    pts[#pts + 1] = m.x + math.cos(ang) * 110 * u
                    pts[#pts + 1] = m.y + math.sin(ang) * 110 * u
                end
                love.graphics.line(pts)
            end
        end
        love.graphics.setLineWidth(1)
        return
    end
    -- Stinging Cells: a faint, twitching halo of nettles.
    local n = Cards.tier(state.items, "stinging_cells")
    if n > 0 then
        local r = require("arsenal").T.stinging_cells.r[n]
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.08)
        love.graphics.circle("fill", px, py, r, 28)
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4)
        for k = 0, 11 do
            local ang = k * math.pi / 6 + spin * 0.7
            love.graphics.points(px + math.cos(ang) * r, py + math.sin(ang) * r)
        end
    end
    -- Leech Tendrils.
    love.graphics.setLineWidth(3)
    for _, l in ipairs(S.links) do
        love.graphics.setColor(GORE.blood[1], GORE.blood[2], GORE.blood[3], math.min(1, l.t / 0.1))
        local mx, my = (px + l.x) / 2 + math.sin(t * 20) * 10, (py + l.y) / 2
        love.graphics.line(love.math.newBezierCurve(px, py, mx, my, l.x, l.y):render(3))
    end
    love.graphics.setLineWidth(1)
    -- Orbiters: Bone Shards (ivory splinters), the Jellyfish Halo.
    for _, o in ipairs(S.orbit) do
        if o.kind == "shard" then
            love.graphics.push()
            love.graphics.translate(o.x, o.y)
            love.graphics.rotate(o.ang + math.pi / 2)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.polygon("fill", 0, -8, 3, 0, 0, 8, -3, 0)
            love.graphics.pop()
        elseif o.kind == "bubble" then
            -- Acid Bubbles (cardfx.lua) in their art (art job 7); without it, drawn shapes.
            if not drawBit("bubble", o.x, o.y) then
                love.graphics.setColor(0.55, 0.95, 0.35, 0.35)
                love.graphics.circle("fill", o.x, o.y, 7, 14)
                love.graphics.setColor(0.75, 1, 0.5, 0.9)
                love.graphics.circle("line", o.x, o.y, 7, 14)
                love.graphics.points(o.x - 2, o.y - 3)
            end
        else
            drawFamiliar("halo_jelly", o.x, o.y, 0, true)
        end
    end
    -- The Gills' other stand-ins (cardfx.lua) until their art is drawn: the
    -- Ink Veil's ring, the Shadow Twin (your creature in ink).
    local cf = state.cardfx
    if cf and cf.veil then
        if sprites and sprites:has("cardfx_bits", "veil_n") then
            -- The veil's ring of ink laid from its pieces (art job 7), as the
            -- Anglerfish's glow lays aura_rim's: translucent, the crest on the radius.
            local n = Effects.ringPieces(0, "veil", cf.veil / Sprites.SCALE, 8, 0, 3)
            Effects.drawPieces("cardfx_bits", n, px, py, settings.reducedMotion and 0 or now(), 0.45,
                0.6 * fx.light.glow, 0.25 * fx.light.halo)
        else
            love.graphics.setLineWidth(3)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.12)
            love.graphics.circle("line", px, py, cf.veil, 48)
            love.graphics.setLineWidth(1)
        end
    end
    if cf and cf.twin and not cf.twin.gone and sprites then
        local art = playerArt(state)
        if art and sprites.entities[art] and sprites:has(art, "idle") then
            sprites.tint = fx.INK
            sprites:draw(art, "idle", sprites:frameAt(art, "idle", t), cf.twin.x, cf.twin.y, false, 0.7, 0)
            sprites.tint = nil
        end
    end
    -- The Hide's (cardfx.lua): Cuttle Ghost's double (your creature in ink,
    -- as the twin), Husk Pod's husks (your creature, pale and still).
    if cf and (cf.ghost or (cf.husks and #cf.husks > 0)) and sprites then
        local art = playerArt(state)
        if art and sprites.entities[art] and sprites:has(art, "idle") then
            if cf.ghost then
                sprites.tint = fx.INK
                sprites:draw(art, "idle", sprites:frameAt(art, "idle", t), cf.ghost.x, cf.ghost.y, false,
                    0.7 * math.min(1, cf.ghost.t / 0.4), 0)
            end
            sprites.tint = IVORY
            for _, h in ipairs(cf.husks or {}) do sprites:draw(art, "idle", 1, h.x, h.y, false, 0.45, 0) end
            sprites.tint = nil
        end
    end
    for _, h in ipairs(S.hatch) do drawFamiliar("hatchling", h.x, h.y, h.heading or 0, true) end
    for _, l in ipairs(S.lice) do drawFamiliar("louse", l.x, l.y, l.heading or 0, true) end
    -- Vampire Squid: the ink cloak.
    if S.cloak then
        love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.35 * math.min(1, S.cloak / 0.4))
        love.graphics.circle("fill", px, py, 40, 24)
    end
    -- Hidden in your ink (ink.lua): a ring in Ink's colour round you, fading
    -- as the fish find you again. (A stand-in until its art.)
    local hide = state.inkHide
    if hide then
        local k = hide.inside and 1 or math.max(0, 1 - (hide.out or 0) / require("ink").SEEN)
        local c = ui.TAG_COLOR.INK
        love.graphics.setColor(c[1], c[2], c[3], 0.6 * k)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", px, py, 30, 20)
        love.graphics.setLineWidth(1)
    end
    -- Leviathan's Call: a huge jaw rises through the column above you.
    local L = fx.leviathan
    if L then
        local k = (t - L.t0) / 0.5
        if k >= 1 then
            fx.leviathan = nil
        else
            local top = state.world.top
            local h = (L.y - top) * math.min(1, k * 2.5)
            local w = L.width
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.45 * (1 - k))
            love.graphics.rectangle("fill", L.x - w / 2, L.y - h, w, h)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9 * (1 - k))
            local close = math.min(1, k * 3)
            for yy = L.y - h, L.y - 20, 34 do
                local gap = (1 - close) * w * 0.4
                love.graphics.polygon("fill", L.x - w / 2, yy, L.x - gap, yy + 8, L.x - w / 2, yy + 16)
                love.graphics.polygon("fill", L.x + w / 2, yy, L.x + gap, yy + 8, L.x + w / 2, yy + 16)
            end
        end
    end
end

function fx.drawLures(state)
    local lures = state.lures
    if not (lures and #lures > 0 and state.player) then return end
    local p = state.player
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    -- The filament hangs from the esca, the tip of the stalk on the snout
    -- (about 11 art px ahead of the hitbox centre), wherever the head points.
    local heading = (fx.rig and fx.rig.heading) or fx.UP
    local ex, ey = cx + math.cos(heading) * 33, cy + math.sin(heading) * 33
    local t = now()
    -- Three or more lures make a ring (the Anglerfish's: the user, 2026-11-29,
    -- "an orbital circle around him"): a glowing circle through them, and
    -- one filament from the esca to the nearest. Fewer hang on filaments.
    local ring = #lures >= 3
    local nearest = 1
    if ring then
        local orbit = (state.stats and state.stats.lureOrbit) or math.sqrt((lures[1].x - cx) ^ 2 + (lures[1].y - cy) ^ 2)
        local best = math.huge
        for i, L in ipairs(lures) do
            local d = (L.x - ex) ^ 2 + (L.y - ey) ^ 2
            if d < best then best, nearest = d, i end
        end
        love.graphics.setBlendMode("add")
        love.graphics.setLineWidth(8)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.08 + 0.06 * fx.light.beat)
        love.graphics.circle("line", cx, cy, orbit, 48)
        love.graphics.setLineWidth(2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.28 + 0.12 * fx.light.beat)
        love.graphics.circle("line", cx, cy, orbit, 48)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setLineWidth(2)
    for i, L in ipairs(lures) do
        if not ring or i == nearest or L.cast then
            -- A cast lure's filament glows brighter while it is out.
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], L.cast and 0.55 or 0.22)
            love.graphics.line(ex, ey, L.x, L.y)
        end
        local flick = settings.reducedMotion and 1
            or (0.75 + 0.15 * math.sin(t * 11 + i) + 0.1 * math.sin(t * 23.7 + i * 2))
        love.graphics.setBlendMode("add")
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.16 * flick)
        local g = (state.lureGrow or 1) * (L.size or 1)  -- grown at a boss; Kingly Esca's great orb
        if L.storm and not settings.reducedMotion and (math.floor(t * 9 + i) % 3 == 0) then
            love.graphics.setColor(0.6, 0.95, 1.0, 0.5 * flick)  -- the Storm Lure crackles
            love.graphics.circle("line", L.x, L.y, 14 * g, 12)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.16 * flick)
        end
        love.graphics.circle("fill", L.x, L.y, 18 * g, 20)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.45 * flick)
        love.graphics.circle("fill", L.x, L.y, 9 * g, 16)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.95 * flick)
        love.graphics.circle("fill", L.x, L.y, 4 * g, 12)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setLineWidth(1)
end

-- A boss part's animation and frame: its stub once broken, its tell while
-- telegraphing, damaged below half HP, else idle. Each part keeps its own
-- clock (offset by its slot) so the parts move out of step.
function fx.bossPose(b, part, t, slot)
    local name, base = b.def.art, part.art
    if part.dead then
        local stub = base .. "_stub"
        if sprites:has(name, stub) then return stub, 1 end
        return nil
    end
    if part.tell and sprites:has(name, base .. "_tell") then
        return base .. "_tell", (sprites:frameAt(name, base .. "_tell", part.tellT))
    end
    local anim = (part.hp < part.max * 0.5 and sprites:has(name, base .. "_damaged")) and (base .. "_damaged")
        or (base .. "_idle")
    return anim, (sprites:frameAt(name, anim, t + slot * 0.37))
end

fx.bossAnims, fx.bossFrames = {}, {}          -- per draw slot, reused each frame

-- A charge's lane (boss.lua, jelly.lua): a band from the boss to where the
-- creature was, brightening through the tell (steady once it locks: the
-- dash's cue), chevrons running down it toward the end.
function fx.drawBossLane(b, t)
    local L = b.lane
    local dx, dy = L.x1 - L.x0, L.y1 - L.y0
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    local ux, uy = dx / len, dy / len
    local nx, ny = -uy * L.w / 2, ux * L.w / 2
    local lu = b.lunge or b.move
    local k = (lu and lu.stage == "tell" and lu.tell) and math.min(1, lu.t / math.max(lu.tell, 0.01)) or 1
    if L.locked then k = 1 end
    local pulse = settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 14))
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], (0.08 + 0.1 * k) * (0.7 + 0.3 * pulse))
    love.graphics.polygon("fill", L.x0 + nx, L.y0 + ny, L.x1 + nx, L.y1 + ny, L.x1 - nx, L.y1 - ny, L.x0 - nx, L.y0 - ny)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.35 + 0.4 * k)
    love.graphics.setLineWidth(2)
    love.graphics.line(L.x0 + nx, L.y0 + ny, L.x1 + nx, L.y1 + ny)
    love.graphics.line(L.x0 - nx, L.y0 - ny, L.x1 - nx, L.y1 - ny)
    local step, run = 46, settings.reducedMotion and 0 or (t * 120) % 46
    for d = run, len - 10, step do
        local px, py = L.x0 + ux * d, L.y0 + uy * d
        local cw = L.w * 0.22
        love.graphics.line(px - uy * cw - ux * 10, py + ux * cw - uy * 10, px, py, px + uy * cw - ux * 10, py - ux * cw - uy * 10)
    end
    love.graphics.setLineWidth(1)
end

-- The giant jellyfish (jelly.lua). Its tentacles: flowing chains drawn as
-- the small jellies' are (one mesh), in its art's violet, a wave of colour
-- running down them and coral photophores chasing it. Only what crackles
-- hurts (the owner, 2026-12-01): their tips crackle, ivory sparks in a
-- magenta halo (the colour of hostile fire), flaring as a lash tells; the
-- overcharge's light runs down them, then they crackle root to tip. Its bell
-- (the art, or a drawn stand-in) glows and strobes with the music (fx.light;
-- the owner: "it needs to be glowing and strobing more with color").
fx.JELLY = { body = hex("#123A4A"), rim = hex("#4FD8FF"), canal = hex("#1FA0E6"), core = hex("#FFB35C"),
    lit = hex("#FF5FE0"), lethal = hex("#FFC4CC"), tent = hex("#5A3FB0"), tentDark = hex("#2C2466"),
    bead = hex("#FF847C"), spark = hex("#EDF0DF") }
fx.HALO4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
fx.jellyTint = { { 1, 1, 1 }, { 1, 1, 1 } }

-- How loud the jellyfish's crackle is (Sound.loop "crackle"): its live
-- stretches, louder the nearer one is to the creature; loud all round while
-- it is overcharged. 0 with no jellyfish.
function fx.crackleLevel(state)
    local b = state and state.boss
    if b and not b.tents and b.def and b.def.rig and b.parts and state.player and state.mode == "playing"
        and (b.entering or 0) <= 0 then
        -- the eel's jaw, the squid's limbs: louder as a lethal stretch nears
        local p = state.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local best, lit = math.huge, false
        for _, z in ipairs(fx.bossLethal(b)) do
            local d = (z.x1 - px) ^ 2 + (z.y1 - py) ^ 2
            if d < best then best = d end
            lit = lit or z.lit
        end
        if not lit then return 0 end
        local near = math.max(0, 1 - math.sqrt(best) / 260)
        return math.max(0.7 * near * near, 0.25)
    end
    if not (b and b.tents and state.player and state.mode == "playing") or (b.entering or 0) > 0 then return 0 end
    local Jelly = require("jelly")
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local best = math.huge
    for _, tt in ipairs(b.tents) do
        local from = Jelly.liveFrom(b, tt)
        if from then
            for i = from, tt.n, 3 do
                local d = (tt.x[i] - px) ^ 2 + (tt.y[i] - py) ^ 2
                if d < best then best = d end
            end
        end
    end
    local near = math.max(0, 1 - math.sqrt(best) / 260)
    return math.max(0.7 * near * near, b.live and 0.6 or 0, 0.08)
end

-- The crackle on the other bosses (the owner: "some kind of consistent
-- visual cue for where bosses do and don't do damage"): the jellyfish's own
-- arcs (fx.drawJellyCrackle) along whatever kills: the eel's jaw, its outer
-- stretch, while it swings (faint through the tell); the squid's arms and
-- club while they strike. Each stretch: from (x0, y0) to (x1, y1).
function fx.bossLethal(b)
    local out = {}
    local rig = b.def and b.def.rig
    if rig == "eel" and not b.parts.jaw.dead then
        local Eel = b.rig                                   -- (the eel's, or the gulper's: Boss.GULPER)
        local m = b.move
        local tell = b.parts.jaw.tell
        if b.jawArmed or tell then
            local hx, hy, a, L = Eel.jaw(b)
            local f = 1 - Eel.T.jaw.lethal
            out[#out + 1] = { x0 = hx + math.cos(a) * L * f, y0 = hy + math.sin(a) * L * f,
                x1 = hx + math.cos(a) * L, y1 = hy + math.sin(a) * L, lit = b.jawArmed }
        end
    elseif rig == "squid" then
        for _, p in ipairs(b.list) do
            local c = p.chain
            if c and p.armed and not p.dead then
                -- a tentacle kills along its club (its last third), an arm all along
                local from = p.tentacle and math.max(1, math.floor(c.n * 0.66)) or 1
                for i = from, c.n - 1 do
                    out[#out + 1] = { x0 = c.x[i], y0 = c.y[i], x1 = c.x[i + 1], y1 = c.y[i + 1], lit = true }
                end
            end
        end
    end
    return out
end

function fx.drawBossCrackle(b, t)
    if not (b and b.def and b.parts) or (b.entering or 0) > 0 then return end
    local L = fx.bossLethal(b)
    if #L == 0 then return end
    local J, G = fx.JELLY, fx.SHOT_GLOW
    local calm = settings.reducedMotion
    local seed = calm and 0 or math.floor(t * (settings.reduceFlash and 6 or 18))
    local pack, quad, hash = fx.packColor, fx.tentQuad, fx.hash01
    local halo = pack(G[1], G[2], G[3], 0.5)
    local dim = pack(G[1], G[2], G[3], 0.25)
    local core = pack(J.spark[1], J.spark[2], J.spark[3], 0.95)
    local k = b.k or 1
    local floor = math.floor
    fx.tentBegin()
    for j, z in ipairs(L) do
        local dx, dy = z.x1 - z.x0, z.y1 - z.y0
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 1 then
            local nx, ny = -dy / len, dx / len
            local steps = math.max(2, floor(len / 14))
            local bow = (z.lit and 12 or 6) * k
            local px, py = floor(z.x0), floor(z.y0)
            for s = 1, steps do
                local u = s / steps
                local h0 = j * 131 + s * 7 + seed * 17
                local off = (s < steps) and (hash(h0) - 0.5) * bow or 0
                local qx, qy = floor(z.x0 + dx * u + nx * off), floor(z.y0 + dy * u + ny * off)
                if z.lit then
                    quad(px, py, qx, qy, 2.5 * k, halo)
                    quad(px, py, qx, qy, 0.9 * k, core)
                elseif hash(h0 + 5) < 0.5 then
                    quad(px, py, qx, qy, 1.6 * k, dim)
                end
                px, py = qx, qy
            end
            if z.lit then                                  -- sparks off the end
                for s = 1, 2 do
                    local h0 = j * 53 + s * 11 + seed * 29
                    local a = hash(h0) * 2 * math.pi
                    local r = (6 + 10 * hash(h0 + 3)) * k
                    quad(floor(z.x1), floor(z.y1), floor(z.x1 + math.cos(a) * r), floor(z.y1 + math.sin(a) * r), 0.9 * k, core)
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- Where a sound sits left to right (-1..1) for a point in the water.
function fx.panX(x)
    local W = game and game.world
    local w = (W and W.w) or 1280
    return math.max(-1, math.min(1, (x or w / 2) / w * 2 - 1))
end

-- The low-chitin heartbeat's level (research/sound-design.md: a slow
-- thud-thud under the mix): loud with no chitin left, soft with one of
-- several, silent otherwise.
function fx.heartLevel(state)
    if not (state and state.mode == "playing" and state.stats) then return 0 end
    local s, max = state.shields or 0, state.stats.shieldMax or 1
    if s <= 0 then return 0.75 end
    if s == 1 and max > 1 then return 0.3 end
    return 0
end

-- A pseudo-random 0..1 from a whole number (the crackle's kinks: the same
-- for a frame, new the next).
function fx.hash01(n)
    local x = math.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end

-- How strongly the music's light swings things (reduced motion and reduced
-- flashes, less).
function fx.strobeK()
    return settings.reducedMotion and 0.25 or (settings.reduceFlash and 0.45 or 1)
end

-- A fast flicker's share (the currents' 6 Hz glow pulse): none with reduced
-- flashes or reduced motion (2026-12-05, overnight: a 1.0 accessibility check).
function fx.flickerK()
    return (settings.reducedMotion or settings.reduceFlash) and 0 or 1
end

function fx.drawJelly(state, ox, oy, alpha)
    local b = state.boss
    local T = require("jelly").T
    local t = now()
    if ox then                                                  -- (its seabed shadow)
        local x, y, w, h = Boss.box(b, b.parts.bell)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", x + w / 2 + ox, y + h / 2 + oy, w / 2, h / 2)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.bell.w * b.S * 0.95)
    love.graphics.setBlendMode("alpha")
    fx.drawJellyTentacles(b, t)
    if sprites and sprites.entities.boss_jelly_bell then fx.drawJellyBellArt(b, t) else fx.drawJellyBellStandIn(b, t) end
    fx.drawJellyCrackle(b, t)
end

-- The tentacles: their bodies, then their light added (lightOnly: the light
-- alone, over the dark).
function fx.drawJellyTentacles(b, t, lightOnly)
    local Jelly = require("jelly")
    local J, n = fx.JELLY, Jelly.T.tent.n
    local L, k = fx.light, fx.strobeK()
    local pack, quad = fx.packColor, fx.tentQuad
    local G = fx.SHOT_GLOW
    if not lightOnly then
        fx.tentBegin()
        for _, tt in ipairs(b.tents) do
            local X, Y = tt.x, tt.y
            local dim = (tt.state == "limp") and 0.6 or 1
            for i = 2, n do
                local f = (i - 2) / (n - 2)
                local c = (f < 0.6) and J.tent or J.tentDark
                quad(X[i - 1], Y[i - 1], X[i], Y[i], (4.5 - 2.6 * f) * b.k, pack(c[1] * dim, c[2] * dim, c[3] * dim, 0.92))
            end
        end
        fx.tentFlush()
    end
    fx.tentBegin()
    local charge = b.charge or 0
    for _, tt in ipairs(b.tents) do
        local X, Y = tt.x, tt.y
        local from = Jelly.liveFrom(b, tt)
        local limp = tt.state == "limp"
        local flare = (tt.lit and 1 or 0) + 0.6 * (tt.charge or 0)   -- a lash's or grab's tip, telling
        -- (coiling, its charge held in: the tip glows, building, no crackle)
        local gather = (not from and tt.state == "coil") and (tt.charge or 0) or nil
        local tip = Jelly.tipFrom()
        for i = 2, n do
            local f = (i - 2) / (n - 2)
            local x1, y1, x2, y2 = X[i - 1], Y[i - 1], X[i], Y[i]
            if from and i > from then
                -- crackling: a magenta halo, an ivory core
                local flick = settings.reducedMotion and 0.85 or (0.65 + 0.35 * math.sin(t * 47 + i * 2.3 + tt.j))
                local a = math.min(1, (0.75 + 0.25 * flare) * flick)
                quad(x1, y1, x2, y2, (5 + 3 * flare) * b.k, pack(G[1], G[2], G[3], 0.42 * a))
                quad(x1, y1, x2, y2, (1.2 + 0.8 * flare) * b.k, pack(J.spark[1], J.spark[2], J.spark[3], a))
            elseif gather and i > tip then
                quad(x1, y1, x2, y2, (3 + 5 * gather) * b.k, pack(G[1], G[2], G[3], 0.2 + 0.45 * gather))
            elseif charge > 0 and f <= charge then
                -- the overcharge's light, run down so far, brightest at its front
                local front = math.max(0, 1 - (charge - f) * 6)
                quad(x1, y1, x2, y2, (2 + 4 * front) * b.k, pack(G[1], G[2], G[3], 0.25 + 0.35 * front))
                quad(x1, y1, x2, y2, (1 + 1.5 * front) * b.k, pack(J.spark[1], J.spark[2], J.spark[3], 0.4 + 0.6 * front))
            elseif not limp then
                -- a wave of colour running root to tip, the hue walking round with the beat
                local wave = 0.5 + 0.5 * math.sin(t * 5 - i * 0.35 + tt.j)
                local r, g, bb = fx.rainbow(L.hue + f * 0.35 - t * 0.12)
                local a = math.min(1, (0.2 + 0.4 * wave * (0.4 + 0.6 * L.beat * k)) * (1 - 0.3 * f))
                quad(x1, y1, x2, y2, 1.5 * b.k, pack(r, g, bb, a))
                if i % 5 == 0 then                              -- a coral photophore
                    local ba = math.min(1, 0.35 + 0.65 * math.max(0, math.sin(t * 6 - i * 0.5)) * (0.5 + 0.5 * L.beat * k))
                    quad(x2, y2 - 2 * b.k, x2, y2 + 2 * b.k, 2 * b.k, pack(J.bead[1], J.bead[2], J.bead[3], ba))
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- The crackle: kinked arcs leaping along each crackling stretch (new kinks
-- many times a second; still with reduced motion), sparks off the tips, and
-- round the bell as it jets. Pixel-snapped.
function fx.drawJellyCrackle(b, t)
    local Jelly = require("jelly")
    local n = Jelly.T.tent.n
    local J, G = fx.JELLY, fx.SHOT_GLOW
    local calm = settings.reducedMotion
    local seed = calm and 0 or math.floor(t * (settings.reduceFlash and 6 or 18))
    local pack, quad, hash = fx.packColor, fx.tentQuad, fx.hash01
    local halo = pack(G[1], G[2], G[3], 0.5)
    local core = pack(J.spark[1], J.spark[2], J.spark[3], 0.95)
    local floor = math.floor
    local function arc(x0, y0, x3, y3, h0, bow)
        local dx, dy = x3 - x0, y3 - y0
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1 then return end
        local nx, ny = -dy / len, dx / len
        local px, py = floor(x0), floor(y0)
        for s = 1, 3 do
            local u = s / 3
            local off = (s < 3) and (hash(h0 + s) - 0.5) * bow or 0
            local qx, qy = floor(x0 + dx * u + nx * off), floor(y0 + dy * u + ny * off)
            quad(px, py, qx, qy, 2.5 * b.k, halo)
            quad(px, py, qx, qy, 0.9 * b.k, core)
            px, py = qx, qy
        end
    end
    fx.tentBegin()
    for _, tt in ipairs(b.tents) do
        local from = Jelly.liveFrom(b, tt)
        if from then
            local X, Y = tt.x, tt.y
            local step = b.live and 6 or 3
            for i = from + (seed + tt.j) % step, n - 3, step do
                local h0 = i * 7 + tt.j * 131 + seed * 17
                if hash(h0) < (tt.lit and 0.9 or 0.6) then
                    arc(X[i], Y[i], X[i + 3], Y[i + 3], h0, (10 + (tt.lit and 8 or 0)) * b.k)
                end
            end
            -- sparks off the tip
            for s = 1, (tt.lit and 4 or 2) do
                local h0 = tt.j * 53 + s * 11 + seed * 29
                local a = hash(h0) * 2 * math.pi
                local r = (6 + 10 * hash(h0 + 3)) * b.k
                arc(X[n], Y[n], X[n] + math.cos(a) * r, Y[n] + math.sin(a) * r, h0, 4 * b.k)
            end
        end
    end
    local m = b.move
    if m and m.kind == "jet" and m.stage == "go" then
        local x, y, w, h = Boss.box(b, b.parts.bell)
        for s = 1, 7 do
            local h0 = s * 37 + seed * 13
            local a1, a2 = hash(h0) * 2 * math.pi, hash(h0 + 1) * 2 * math.pi
            arc(x + w / 2 + math.cos(a1) * w / 2, y + h / 2 + math.sin(a1) * h / 2,
                x + w / 2 + math.cos(a2) * w / 2, y + h / 2 + math.sin(a2) * h / 2, h0, 18 * b.k)
        end
    end
    -- The curtain: the tips' crackle, wall to wall but its gap (two
    -- strands, the same cue as a live tip).
    local z = m and m.kind == "curtain" and m.wall
    if z then
        local W = game and game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        local g0, g1 = z.gapY - z.gap / 2, z.gapY + z.gap / 2
        for strand = 0, 1 do
            for y = top, bottom - 20, 20 do
                if y + 20 < g0 or y > g1 then
                    local h0 = floor(y) * 3 + strand * 977 + seed * 19
                    local x0 = z.x + (hash(h0) - 0.5) * z.thick
                    local x1 = z.x + (hash(h0 + 20 * 3) - 0.5) * z.thick
                    arc(x0, y, x1, y + 20, h0, z.thick * 0.6)
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- The bell drawn in code (until the art loads): a dome, radial canals, the
-- core (burning amber while open) and the rim's photophores.
function fx.drawJellyBellStandIn(b, t)
    local J = fx.JELLY
    local bell = b.parts.bell
    local x, y, w, h = Boss.box(b, bell)
    local cx, cy = x + w / 2, y + h * 0.42
    local sq = b.squeeze or 0
    local rx, ry = w / 2 * (1 - 0.12 * sq), h * 0.5 * (1 + 0.08 * sq)
    local L = fx.light
    love.graphics.setColor(J.body[1], J.body[2], J.body[3], 0.82)
    love.graphics.arc("fill", "pie", cx, cy, rx, ry > 0 and -math.pi or 0, 0, 40)
    love.graphics.ellipse("fill", cx, cy, rx, ry * 0.22)
    love.graphics.setColor(J.canal[1], J.canal[2], J.canal[3], 0.35 + 0.25 * L.body)
    love.graphics.setLineWidth(2)
    for k = 1, 9 do
        local a = math.pi + k / 10 * math.pi
        love.graphics.line(cx, cy - ry * 0.15, cx + math.cos(a) * rx * 0.92, cy + math.sin(a) * ry * 0.92)
    end
    love.graphics.setLineWidth(1)
    local open = require("jelly").isOpen(b)
    local cc = open and J.core or J.canal
    love.graphics.setColor(cc[1], cc[2], cc[3], open and (0.65 + 0.35 * math.sin(t * 10)) or 0.45)
    love.graphics.circle("fill", cx, cy - ry * 0.35, rx * 0.2, 24)
    love.graphics.setBlendMode("add")
    for k = 0, 23 do
        local a = math.pi + (k + 0.5) / 24 * math.pi
        local px, py = cx + math.cos(a) * rx, cy + math.sin(a) * ry
        local r, g, bb = fx.rainbow(L.hue + k / 24 + t * 0.15)
        love.graphics.setColor(r, g, bb, 0.35 + 0.65 * L.beat * ((k + math.floor(t * 8)) % 3 == 0 and 1 or 0.4))
        love.graphics.rectangle("fill", math.floor(px) - 3, math.floor(py) - 3, 6, 6)
    end
    love.graphics.setBlendMode("alpha")
    if bell.flash then
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.arc("fill", "pie", cx, cy, rx, -math.pi, 0, 40)
    end
end

-- The gulping eel (eel.lua), drawn in code until its art (art/QUEUE.md job
-- 2): its body coils off to its side, the tail lure glowing (flashing as it
-- tells, dark through the gulp), the head with its skull plate and maw (the
-- maw burning amber when open), and the jaw, the oar, its lethal outer
-- stretch lit magenta through a tell and ember while it swings.
fx.EEL = { body = hex("#173B3A"), belly = hex("#2C6B5E"), canal = hex("#4FD8FF"), plate = hex("#3A3550"),
    maw = hex("#0B0E16"), core = hex("#FFB35C"), lure = hex("#FF5FE0"), tooth = hex("#EDF0DF") }
-- The eel's hand-drawn pieces (art/QUEUE.md job 2; STYLE.md "Eel boss"):
-- the body's links turned along its chain (their backs kept up), the coils
-- armoured, the tail thin; the lure at the tail; the head (its pose by the
-- move: rearing for the slam, gaping for the gulp, the throat bulging,
-- stunned, plateless once the plate breaks); the jaw from its hinge (lit
-- through its tell, swinging, lodged). Each piece's glow added over it at
-- the music's light; a hit flashes it ivory.
function fx.eelArt()
    local E = sprites and sprites.entities
    return E and E.boss_eel_head and E.boss_eel_jaw and E.boss_eel_body and E.boss_eel_lure and true or false
end

function fx.drawEelArt(b, t, glowOnly)
    local Eel = require("eel")
    local T = Eel.T
    local P = b.parts
    local face = -b.side
    local k = b.k
    local L = fx.light
    local px = Sprites.SCALE * k
    -- (glowOnly: over the dark, each piece shows dimly in its own light, a
    -- dangerous one, strong, near full)
    local function piece(name, anim, frame, x, y, rot, fX, fY, flash, strong)
        sprites:drawScaled(name, anim, frame, x, y, rot, k, glowOnly and (strong and 0.85 or 0.4) or 1, fX, fY)
        if sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, k, math.min(1, L.glow * (glowOnly and 1.4 or 1.1)), fX, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            sprites.tint = IVORY
            sprites:drawScaled(name, anim, frame, x, y, rot, k, 0.6, fX, fY)
            sprites.tint = nil
        end
    end
    -- The body, tail first, each link pointing toward the head.
    local c = b.body
    local n = c.n
    local function coilOf(i)
        for q, span in ipairs(T.coils) do
            if i >= span[1] and i <= span[2] then return P["coil" .. q] end
        end
    end
    for i = n, 1, -1 do
        local j = (i > 1) and i - 1 or 2
        local a = (i > 1) and math.atan2(c.y[j] - c.y[i], c.x[j] - c.x[i]) or math.atan2(c.y[1] - c.y[2], c.x[1] - c.x[2])
        local coil = coilOf(i)
        local anim = (i > n - 3) and "thin" or "link"
        if coil then anim = coil.dead and "broken" or "coil" end
        if not sprites:has("boss_eel_body", anim) then anim = "link" end
        local frame = sprites:frameAt("boss_eel_body", anim, t + i * 0.11)
        piece("boss_eel_body", anim, frame, c.x[i], c.y[i], a, false, math.cos(a) < 0, coil and coil.flash)
    end
    -- The lure, its tail end on the last link, pointing up the body.
    if not P.lure.dead then
        local a = math.atan2(c.y[n - 1] - c.y[n], c.x[n - 1] - c.x[n])
        local anim = b.lureDark and "dark" or (b.lureFlash and "flash" or "idle")
        if not sprites:has("boss_eel_lure", anim) then anim = "idle" end
        local lx, ly = c.x[n] - math.cos(a) * 9 * px, c.y[n] - math.sin(a) * 9 * px
        local frame = sprites:frameAt("boss_eel_lure", anim, t)
        piece("boss_eel_lure", anim, frame, lx, ly, a, false, math.cos(a) < 0, P.lure.flash)
    end
    -- The head.
    local m = b.move
    local anim = "idle"
    if P.plate.dead then anim = "plateless"
    elseif (b.stunned or 0) > 0 or (not m and (b.recover or 0) > 0 and (b.lastMove == "lunge" or b.lastMove == "lunge2")) then
        anim = "stunned"                                   -- (a channel broken; a lunge string's recovery)
    elseif m and m.kind == "gulp" then anim = "gape"
    elseif (b.bulge or 0) > 0 then anim = "bulge"
    elseif m and m.kind == "slam" and m.stage == "tell" then anim = "rear" end
    if not sprites:has("boss_eel_head", anim) then anim = "idle" end
    local hf = sprites:frameAt("boss_eel_head", anim, m and m.t or t)
    piece("boss_eel_head", anim, hf, b.cx, b.cy, 0, face < 0, false, P.maw.flash or P.plate.flash)
    -- The maw open: the core burning amber in its gullet ring.
    if (b.open or 0) > 0 then
        local mx, my = Eel.at(b, T.maw[1] + T.maw[3] / 2, T.maw[2] + T.maw[4] / 2)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(fx.EEL.core[1], fx.EEL.core[2], fx.EEL.core[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.draw(fx.glowTex(), mx, my, 0, 1.6 * k, 1.6 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    -- The jaw, the oar.
    if not P.jaw.dead then
        local hx, hy, a = Eel.jaw(b)
        local ja = b.jawArmed and "swing" or (P.jaw.tell and "tell") or (b.lodged and "lodged") or "idle"
        if not sprites:has("boss_eel_jaw", ja) then ja = "idle" end
        local jf = sprites:frameAt("boss_eel_jaw", ja, (ja == "tell" and m) and m.t or t)
        piece("boss_eel_jaw", ja, jf, hx, hy, a, false, face < 0, P.jaw.flash, true)
    end
end

-- The gulper (gulper.lua; research/gulper-rework.md section 6). Each piece
-- is drawn from its own sheet once it lands (boss_gulper_*), and until then
-- from the eel's pictures and stand-ins drawn in code:
--   the body: one strip bent along the spine (a mesh, as the creatures'),
--     widened round a swallowed bulge; the stand-in: the eel's links, swelled;
--   the organ clusters (the coils) and the tail organ on it;
--   the pouch: the membrane mapped onto a fan from the hinge to its rim; the
--     stand-in: a dark polygon with a violet rim;
--   the head, turned to aim the mouth; the jaw's two bones, each stretched
--     from joint to joint (the outer one lengthens as it unfolds); the
--     throat burning when open.
fx.GULPER = { pouch = hex("#07060D"), inner = hex("#7A3CFF"), rim = hex("#9B6BFF"), bone = hex("#1B2333"),
    boneLit = hex("#FF6B6B"), tooth = hex("#EDF0DF") }
fx.gulperMeshes = {}
local function gulperMesh(key, n)
    local m = fx.gulperMeshes[key]
    if not m or m.n ~= n then
        m = { n = n, mesh = love.graphics.newMesh(n, "strip", "stream") }
        fx.gulperMeshes[key] = m
    end
    return m.mesh
end

function fx.drawGulperArt(b, t, glowOnly)
    local G, C, E = b.rig, fx.GULPER, fx.EEL
    local T = G.T
    local P = b.parts
    local face = -b.side
    local k = b.k
    local L = fx.light
    local px = Sprites.SCALE * k
    local ents = sprites.entities
    local function has(name, anim) return ents[name] ~= nil and sprites:has(name, anim) end
    local glowAlpha = math.min(1, L.glow * (glowOnly and 1.4 or 1.1))
    local function piece(name, anim, frame, x, y, rot, fX, fY, flash, strong, sc)
        local s = k * (sc or 1)
        sprites:drawScaled(name, anim, frame, x, y, rot, s, glowOnly and (strong and 0.85 or 0.4) or 1, fX, fY)
        if sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, s, glowAlpha, fX, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            sprites.tint = IVORY
            sprites:drawScaled(name, anim, frame, x, y, rot, s, 0.6, fX, fY)
            sprites.tint = nil
        end
    end
    -- A sheet's frame drawn with its own x and y scales (the bones stretch).
    local function stretched(name, anim, frame, x, y, rot, sx, sy, alpha)
        local e = ents[name]
        local q = e.anims[anim].quads
        love.graphics.setColor(1, 1, 1, alpha)
        love.graphics.draw(e.image, q[frame] or q[1], x, y, rot, sx, sy, e.ax, e.ay)
    end
    local c = b.body
    local n = c.n
    local _, _, bulgeAt = G.inside(b)
    local function swell(i)
        return bulgeAt and (1 + 0.75 * math.exp(-((i - bulgeAt) / 1.3) ^ 2)) or 1
    end
    -- The body.
    if has("boss_gulper_body", "idle") then
        -- One strip, the head end at its top row, its left edge the back
        -- (kept up whichever way it faces).
        -- Each cross-section as wide as the strip is drawn there (from 26
        -- art px at the neck to 6 at the tail: the art agent's note), its
        -- texture cut to the same width, so the tail's empty margins never
        -- fold; and each turns at most a step from the one before, so a
        -- tight bend never folds the skin over itself (as fillRigMesh).
        local e = ents.boss_gulper_body
        local frame = sprites:frameAt("boss_gulper_body", "idle", t)
        -- The spine smoothed for drawing (two passes of neighbour averaging,
        -- the neck and the tail kept): the chain kinks when the head darts.
        local sx, sy = fx.gulperSpine or {}, fx.gulperSpineY or {}
        fx.gulperSpine, fx.gulperSpineY = sx, sy
        for i = 1, n do sx[i], sy[i] = c.x[i], c.y[i] end
        for _ = 1, 2 do
            local px0, py0 = sx[1], sy[1]
            for i = 2, n - 1 do
                local nxp, nyp = (px0 + 2 * sx[i] + sx[i + 1]) / 4, (py0 + 2 * sy[i] + sy[i + 1]) / 4
                px0, py0 = sx[i], sy[i]
                sx[i], sy[i] = nxp, nyp
            end
        end
        local c = { x = sx, y = sy, n = n }
        local function fill(mesh, anim)
            local q = e.anims[anim].quads
            local qx, qy, qw, qh = (q[frame] or q[1]):getViewport()
            local iw, ih = e.image:getDimensions()
            local prev
            for i = 1, n do
                local i0, i1 = math.max(1, i - 1), math.min(n, i + 1)
                local a = math.atan2(c.y[i1] - c.y[i0], c.x[i1] - c.x[i0])
                if prev then
                    local d = (a - prev + math.pi) % (2 * math.pi) - math.pi
                    local dmax = 0.55
                    if d > dmax then a = prev + dmax elseif d < -dmax then a = prev - dmax end
                end
                prev = a
                local nx, ny = -math.sin(a), math.cos(a)
                local artHalf = 13 - 10 * (i - 1) / (n - 1)       -- (the drawn taper: 13 to 3 art px either side)
                local w = artHalf * px * swell(i)
                local cut = artHalf / (e.w / 2)                    -- (the share of the row the drawing spans)
                local uMid = (qx + qw / 2) / iw
                local uBack, uBelly = uMid - qw / 2 * cut / iw, uMid + qw / 2 * cut / iw
                if face < 0 then uBack, uBelly = uBelly, uBack end
                local v = (qy + (i - 1) / (n - 1) * qh) / ih
                mesh:setVertex(2 * i - 1, c.x[i] + nx * w, c.y[i] + ny * w, uBack, v)
                mesh:setVertex(2 * i, c.x[i] - nx * w, c.y[i] - ny * w, uBelly, v)
            end
            mesh:setTexture(e.image)
            love.graphics.draw(mesh)
        end
        love.graphics.setColor(1, 1, 1, glowOnly and 0.4 or 1)
        fill(gulperMesh("body", 2 * n), "idle")
        if sprites:has("boss_gulper_body", "idle_glow") then
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, glowAlpha)
            fill(gulperMesh("bodyGlow", 2 * n), "idle_glow")
            love.graphics.setBlendMode("alpha")
        end
    else
        -- The stand-in: the eel's links, tail first, swelling round the bulge.
        local function coilOf(i)
            for q, span in ipairs(T.coils) do
                if i >= span[1] and i <= span[2] then return P["coil" .. q] end
            end
        end
        for i = n, 1, -1 do
            local j = (i > 1) and i - 1 or 2
            local a = (i > 1) and math.atan2(c.y[j] - c.y[i], c.x[j] - c.x[i]) or math.atan2(c.y[1] - c.y[2], c.x[1] - c.x[2])
            local coil = coilOf(i)
            local anim = (i > n - 3) and "thin" or "link"
            if coil then anim = coil.dead and "broken" or "coil" end
            if not sprites:has("boss_eel_body", anim) then anim = "link" end
            local frame = sprites:frameAt("boss_eel_body", anim, t + i * 0.11)
            piece("boss_eel_body", anim, frame, c.x[i], c.y[i], a, false, math.cos(a) < 0, coil and coil.flash, false, swell(i))
        end
    end
    -- The organ clusters (the three coils), on the strip.
    if has("boss_gulper_organ", "idle") then
        for q, span in ipairs(T.coils) do
            local p = P["coil" .. q]
            local i = math.floor((span[1] + span[2]) / 2)
            local a = math.atan2(c.y[i - 1] - c.y[i], c.x[i - 1] - c.x[i])
            local anim = (p.dead and has("boss_gulper_organ", "broken")) and "broken" or "idle"
            piece("boss_gulper_organ", anim, sprites:frameAt("boss_gulper_organ", anim, t + q * 0.3), c.x[i], c.y[i], a,
                false, math.cos(a) < 0, p.flash)
        end
    end
    -- The bulge's sheen.
    if bulgeAt and has("boss_gulper_bulge", "idle") then
        local x, y = G.inside(b)
        local i = math.max(2, math.min(n, math.floor(bulgeAt + 0.5)))
        local a = math.atan2(c.y[i - 1] - c.y[i], c.x[i - 1] - c.x[i])
        piece("boss_gulper_bulge", "idle", sprites:frameAt("boss_gulper_bulge", "idle", t), x, y, a, false, math.cos(a) < 0)
    end
    -- The tail organ.
    if not P.lure.dead then
        local a = math.atan2(c.y[n - 1] - c.y[n], c.x[n - 1] - c.x[n])
        local name = has("boss_gulper_lure", "idle") and "boss_gulper_lure" or "boss_eel_lure"
        local anim = b.lureFlash and "flash" or "idle"
        if not sprites:has(name, anim) then anim = "idle" end
        local lx, ly = c.x[n] - math.cos(a) * 9 * px, c.y[n] - math.sin(a) * 9 * px
        piece(name, anim, sprites:frameAt(name, anim, t), lx, ly, a, false, math.cos(a) < 0, P.lure.flash)
    end
    -- The pouch.
    local open = b.gape / T.jaw.gape
    if not P.jaw.dead and (open > 0.03 or b.inflate > 0.03 or has("boss_gulper_pouch", "idle")) then
        local poly = G.pouch(b)                              -- (drawn shut too: its folded skin fills the mouth)
        local anim = (b.inflate > 0.5 and has("boss_gulper_pouch", "full")) and "full" or "idle"
        if has("boss_gulper_pouch", anim) then
            -- The membrane on a fan: each rim point (the snout round to the
            -- jaw's tip) joined to the hinge; u around the rim, v outward.
            local e = ents.boss_gulper_pouch
            local frame = sprites:frameAt("boss_gulper_pouch", anim, t)
            local hx, hy = poly[1], poly[2]
            local m = #poly / 2 - 2                                   -- (the rim: all but the hinge and the joint)
            local function fill(mesh, a2)
                local q = e.anims[a2].quads
                local qx, qy, qw, qh = (q[frame] or q[1]):getViewport()
                local iw, ih = e.image:getDimensions()
                for j = 1, m do
                    local u = (qx + (j - 1) / (m - 1) * qw) / iw
                    mesh:setVertex(2 * j - 1, hx, hy, u, qy / ih)
                    mesh:setVertex(2 * j, poly[2 * j + 1], poly[2 * j + 2], u, (qy + qh) / ih)
                end
                mesh:setTexture(e.image)
                love.graphics.draw(mesh)
            end
            love.graphics.setColor(1, 1, 1, glowOnly and 0.4 or 1)
            fill(gulperMesh("pouch", 2 * m), anim)
            if sprites:has("boss_gulper_pouch", anim .. "_glow") then
                love.graphics.setBlendMode("add")
                love.graphics.setColor(1, 1, 1, glowAlpha * math.max(0.35, b.inflate))
                fill(gulperMesh("pouchGlow", 2 * m), anim .. "_glow")
                love.graphics.setBlendMode("alpha")
            end
        else
            local ok, tris = pcall(love.math.triangulate, poly)
            if ok and tris and not glowOnly then
                love.graphics.setColor(C.pouch[1], C.pouch[2], C.pouch[3], 0.94)
                for _, tri in ipairs(tris) do love.graphics.polygon("fill", tri) end
                if b.inflate > 0.02 then
                    love.graphics.setBlendMode("add")
                    love.graphics.setColor(C.inner[1], C.inner[2], C.inner[3], (0.10 + 0.08 * L.beat) * b.inflate)
                    for _, tri in ipairs(tris) do love.graphics.polygon("fill", tri) end
                    love.graphics.setBlendMode("alpha")
                end
            end
            love.graphics.setLineWidth(2 * k)
            love.graphics.setColor(C.rim[1], C.rim[2], C.rim[3], glowOnly and 0.5 or 0.85)
            love.graphics.polygon("line", poly)
            love.graphics.setLineWidth(1)
        end
    end
    -- The head, turned to aim its mouth.
    local m = b.move
    local headName = has("boss_gulper_head", "idle") and "boss_gulper_head" or "boss_eel_head"
    local anim = "idle"
    if P.plate.dead then anim = "plateless"
    elseif (b.stunned or 0) > 0 then anim = "stunned"
    elseif m and m.stage == "tell" and headName == "boss_gulper_head" then anim = "tell" end
    if not sprites:has(headName, anim) then anim = "idle" end
    piece(headName, anim, sprites:frameAt(headName, anim, t), b.cx, b.cy, face * b.tilt, face < 0, false,
        P.maw.flash or P.plate.flash)
    -- The throat open: the core burning amber.
    if (b.open or 0) > 0 then
        local mx, my = G.at(b, T.throat[1], T.throat[2])
        love.graphics.setBlendMode("add")
        love.graphics.setColor(E.core[1], E.core[2], E.core[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.draw(fx.glowTex(), mx, my, 0, 1.6 * k, 1.6 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    -- The jaw's two bones (lit while they kill).
    if not P.jaw.dead then
        local Hx, Hy, Jx, Jy, Tx, Ty = G.jawPoints(b)
        local lit = b.jawArmed or P.jaw.tell
        if has("boss_gulper_jaw1", "idle") and has("boss_gulper_jaw2", "idle") then
            local banim = b.jawArmed and "lit" or (P.jaw.tell and "tell") or "idle"
            local sy = (face < 0) and -px or px                        -- (its teeth toward the snout)
            local function bone(name, x0, y0, x1, y1, artLen)
                local a2 = sprites:has(name, banim) and banim or "idle"
                local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
                local rot = math.atan2(y1 - y0, x1 - x0)
                local frame = sprites:frameAt(name, a2, t)
                local sx = len / artLen                                -- (screen px an art px, along it)
                stretched(name, a2, frame, x0, y0, rot, sx, sy, glowOnly and (lit and 0.9 or 0.35) or 1)
                if sprites:has(name, a2 .. "_glow") then
                    love.graphics.setBlendMode("add")
                    stretched(name, a2 .. "_glow", frame, x0, y0, rot, sx, sy, glowAlpha)
                    love.graphics.setBlendMode("alpha")
                end
            end
            bone("boss_gulper_jaw1", Hx, Hy, Jx, Jy, T.jaw.bone1)
            bone("boss_gulper_jaw2", Jx, Jy, Tx, Ty, T.jaw.bone2)
        else
            local w = T.jaw.r * b.S * 0.9
            local col = lit and C.boneLit or C.bone
            love.graphics.setColor(col[1], col[2], col[3], glowOnly and (lit and 0.9 or 0.35) or 1)
            love.graphics.setLineWidth(w)
            love.graphics.line(Hx, Hy, Jx, Jy, Tx, Ty)
            love.graphics.setLineWidth(1)
            love.graphics.circle("fill", Hx, Hy, w / 2)
            love.graphics.circle("fill", Jx, Jy, w / 2)
            love.graphics.circle("fill", Tx, Ty, w / 2)
            if not glowOnly then
                love.graphics.setColor(C.tooth[1], C.tooth[2], C.tooth[3], 1)
                local dx, dy = Tx - Jx, Ty - Jy
                local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
                local ux, uy = dx / d, dy / d
                local nx, ny = -uy, ux
                local hx0, hy0 = G.at(b, 0, 0)
                if (nx * (hx0 - Jx) + ny * (hy0 - Jy)) < 0 then nx, ny = -nx, -ny end   -- (teeth toward the snout)
                for q = 1, 5 do
                    local s = q / 6
                    local x, y = Jx + dx * s + nx * w * 0.6, Jy + dy * s + ny * w * 0.6
                    love.graphics.polygon("fill", x - ux * 2 * k, y - uy * 2 * k, x + ux * 2 * k, y + uy * 2 * k,
                        x + nx * 5 * k, y + ny * 5 * k)
                end
            end
            if P.jaw.flash and not glowOnly then
                love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
                love.graphics.setLineWidth(w)
                love.graphics.line(Hx, Hy, Jx, Jy, Tx, Ty)
                love.graphics.setLineWidth(1)
            end
        end
    end
end

-- The gulper's water (boss_gulper_fx): the jets out of its gills as they
-- fire (gulper.lua b.jetFx), and while it balloons the water streaking into
-- its mouth.
function fx.drawGulperFx(b)
    if not (sprites and sprites:has("boss_gulper_fx", "jet")) then return end
    local G = b.rig
    local function sheet(anim, fr, x, y, a, alpha)
        sprites:drawScaled("boss_gulper_fx", anim, fr, x, y, a, b.k, alpha)
        if sprites:has("boss_gulper_fx", anim .. "_glow") then
            love.graphics.setBlendMode("add")
            sprites:drawScaled("boss_gulper_fx", anim .. "_glow", fr, x, y, a, b.k, fx.light.glow * alpha)
            love.graphics.setBlendMode("alpha")
        end
    end
    local j = b.jetFx
    if j then
        local age = b.t - j.at
        local dur = sprites:duration("boss_gulper_fx", "jet")
        if age >= 0 and age < math.max(0.2, dur) then
            local fr = sprites:frameAt("boss_gulper_fx", "jet", age)
            local d = 14 * b.S
            sheet("jet", fr, j.x + math.cos(j.ang) * d, j.y + math.sin(j.ang) * d, j.ang, 1)
        end
    end
    local m = b.move
    if m and m.kind == "engulf" and m.stage == "balloon" and sprites:has("boss_gulper_fx", "suck") then
        local mx, my = G.mouthCentre(b)
        local a0 = G.mouthDir(b)
        local u = math.min(1, m.t / G.T.engulf.balloon)
        local t = now()
        for i = 1, 5 do
            local spread = (i - 3) * 0.32
            local ph = (t * 1.6 + i * 0.23) % 1                 -- (each streak drawn in, again)
            local r = (1 - ph) * 150 * b.k + 30 * b.k
            local a = a0 + spread
            local x, y = mx + math.cos(a) * r, my + math.sin(a) * r
            local fr = sprites:frameAt("boss_gulper_fx", "suck", t + i * 0.11)
            sheet("suck", fr, x, y, a + math.pi, math.min(1, u * 1.5) * (0.4 + 0.6 * ph))
        end
    end
end

function fx.drawGulper(state, ox, oy, alpha)
    local b = state.boss
    local T = b.rig.T
    local S = b.S
    if ox then                                                  -- (its seabed shadow)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy + 30, T.head.w * S * 0.5, T.head.h * S * 0.25)
        return
    end
    local t = now()
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.head.w * S * 0.8)
    love.graphics.setBlendMode("alpha")
    fx.drawGulperArt(b, t)
    fx.drawGulperFx(b)
    -- Swallowed: how many bites to burst out, over the bulge.
    if state.swallowed and b.swallow then
        local x, y = b.rig.inside(b)
        local need = T.swallow.bites
        local left = math.max(0, T.swallow.digest - b.swallow.t)
        local text = string.format("DASH: BITE OUT %d/%d", b.swallow.bites, need)
        love.graphics.setFont(fonts.small)
        local tx = math.max(8, math.min(VIEW_W - 248, x - 120))             -- (on the screen)
        local ty = math.max(40, y - 70 * b.k)
        ui.shadowPrintf(text, tx, ty, 240, "center", (left < 0.8) and CORAL or AMBER, 1)
    end
end

function fx.drawEel(state, ox, oy, alpha)
    local b = state.boss
    if b.gulper then return fx.drawGulper(state, ox, oy, alpha) end
    local E, T = fx.EEL, require("eel").T
    local Eel = require("eel")
    local t = now()
    local S = b.S
    if ox then                                                  -- (its seabed shadow)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy + 30, T.head.w * S * 0.5, T.head.h * S * 0.25)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.head.w * S * 0.8)
    love.graphics.setBlendMode("alpha")
    if fx.eelArt() then return fx.drawEelArt(b, t) end
    -- The body, tail first (the coils' links thicker).
    local c = b.body
    for i = c.n, 1, -1 do
        local f = 1 - (i - 1) / c.n
        local r = T.body.r * S * (0.45 + 0.55 * f)
        local coil
        for k, span in ipairs(T.coils) do
            if i >= span[1] and i <= span[2] then coil = b.parts["coil" .. k] end
        end
        local col = E.body
        if coil and coil.dead then col = { E.body[1] * 0.6, E.body[2] * 0.6, E.body[3] * 0.6 } end
        love.graphics.setColor(col[1], col[2], col[3], 1)
        love.graphics.circle("fill", c.x[i], c.y[i], r, 16)
        love.graphics.setColor(E.belly[1], E.belly[2], E.belly[3], 1)
        love.graphics.circle("fill", c.x[i], c.y[i] + r * 0.35, r * 0.55, 12)
        if coil and coil.flash then
            love.graphics.setColor(1, 1, 1, 0.6)
            love.graphics.circle("fill", c.x[i], c.y[i], r, 16)
        end
        if i % 2 == 0 then                                     -- canal lights pulsing down the body
            local L = fx.light
            love.graphics.setColor(E.canal[1], E.canal[2], E.canal[3], 0.35 + 0.4 * L.body * (0.5 + 0.5 * math.sin(t * 4 - i * 0.6)))
            love.graphics.rectangle("fill", math.floor(c.x[i]) - 2, math.floor(c.y[i] - r * 0.55), 4, 4)
        end
    end
    -- The tail lure.
    if not b.parts.lure.dead then
        local lx, ly = c.x[c.n], c.y[c.n]
        -- (Its flash is a tell: with reduced flashes it pulses slowly, not at 5 Hz.)
        local flashW = (fx.flickerK() > 0) and 30 or 8
        local on = b.lureDark and 0.15 or (b.lureFlash and (0.6 + 0.4 * math.sin(t * flashW)) or (0.55 + 0.35 * fx.light.beat))
        love.graphics.setBlendMode("add")
        love.graphics.setColor(E.lure[1], E.lure[2], E.lure[3], 0.6 * on)
        love.graphics.draw(fx.glowTex(), lx, ly, 0, 2.2 * b.k, 2.2 * b.k, 16, 16)
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(1, 0.75 + 0.25 * on, 0.9, 1)
        love.graphics.circle("fill", lx, ly, T.lure.r * S * 0.5, 12)
        if b.parts.lure.flash then love.graphics.setColor(1, 1, 1, 0.8); love.graphics.circle("fill", lx, ly, T.lure.r * S * 0.5, 12) end
    end
    -- The head.
    local face = -b.side
    love.graphics.setColor(E.body[1], E.body[2], E.body[3], 1)
    love.graphics.ellipse("fill", b.cx, b.cy, T.head.w * S / 2, T.head.h * S / 2, 28)
    love.graphics.setColor(E.belly[1], E.belly[2], E.belly[3], 1)
    love.graphics.ellipse("fill", b.cx + face * 6 * S, b.cy + 10 * S, T.head.w * S * 0.36, T.head.h * S * 0.22, 20)
    -- the maw, burning when open
    local mx, my = Eel.at(b, T.maw[1] + T.maw[3] / 2, T.maw[2] + T.maw[4] / 2)
    local open = (b.open or 0) > 0
    local gape = (b.move and b.move.kind == "gulp") and 1.4 or 1
    love.graphics.setColor(E.maw[1], E.maw[2], E.maw[3], 1)
    love.graphics.ellipse("fill", mx, my, T.maw[3] * S * 0.55 * gape, T.maw[4] * S * 0.45 * gape, 18)
    if open then
        love.graphics.setColor(E.core[1], E.core[2], E.core[3], 0.65 + 0.35 * math.sin(t * 10))
        love.graphics.circle("fill", mx, my, T.maw[4] * S * 0.25, 14)
    end
    if (b.bulge or 0) > 0 then                                -- the throat bulging (the second jaw's tell)
        love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * b.bulge)
        love.graphics.circle("line", mx, my, T.maw[4] * S * (0.4 + 0.3 * b.bulge), 16)
    end
    if b.parts.maw.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", mx, my, T.maw[3] * S * 0.55, T.maw[4] * S * 0.45, 18) end
    -- the eye
    local ex, ey = Eel.at(b, 6, -10)
    love.graphics.setColor(1, 0.85, 0.4, 1)
    love.graphics.circle("fill", ex, ey, 3 * S, 10)
    love.graphics.setColor(0.05, 0.05, 0.08, 1)
    love.graphics.circle("fill", ex + face * S, ey, 1.4 * S, 8)
    -- the skull plate
    if not b.parts.plate.dead then
        local px, py = Eel.at(b, T.plate[1] + T.plate[3] / 2, T.plate[2] + T.plate[4] / 2)
        love.graphics.setColor(E.plate[1], E.plate[2], E.plate[3], 1)
        love.graphics.ellipse("fill", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16)
        love.graphics.setColor(0.6, 0.55, 0.8, 0.7)
        love.graphics.ellipse("line", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16)
        if b.parts.plate.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16) end
    end
    -- The jaw, the oar.
    if not b.parts.jaw.dead then
        local hx, hy, a, L, jx, jy = Eel.jaw(b)
        local r = T.jaw.r * S
        local cut = 1 - T.jaw.lethal
        local kx, ky = hx + math.cos(a) * L * cut, hy + math.sin(a) * L * cut
        love.graphics.setLineWidth(r * 2)
        love.graphics.setColor(E.body[1] * 1.2, E.body[2] * 1.2, E.body[3] * 1.2, 1)
        love.graphics.line(hx, hy, kx, ky)
        local lc = E.belly
        if b.jawArmed then lc = fx.EMBER elseif b.parts.jaw.tell then lc = fx.SHOT_GLOW end
        love.graphics.setColor(lc[1], lc[2], lc[3], 1)
        love.graphics.line(kx, ky, jx, jy)
        love.graphics.setLineWidth(1)
        -- teeth along the lethal stretch
        love.graphics.setColor(E.tooth[1], E.tooth[2], E.tooth[3], 1)
        local nx, ny = -math.sin(a), math.cos(a)
        for k = 0, 5 do
            local u = cut + (1 - cut) * k / 5
            local x, y = hx + math.cos(a) * L * u, hy + math.sin(a) * L * u
            love.graphics.polygon("fill", x - math.cos(a) * 3, y - math.sin(a) * 3, x + math.cos(a) * 3, y + math.sin(a) * 3,
                x + nx * r * 1.6, y + ny * r * 1.6)
        end
        if b.parts.jaw.flash then
            love.graphics.setLineWidth(r * 2)
            love.graphics.setColor(1, 1, 1, 0.7)
            love.graphics.line(hx, hy, jx, jy)
            love.graphics.setLineWidth(1)
        end
    end
end

-- The eel's markers and hazards (drawn over everything: drawWorld).
function fx.drawEelHazards(b, t)
    local J = fx.JELLY
    local calm = settings.reducedMotion
    for _, z in ipairs(b.hazards) do
        local fade = 1 - z.t / math.max(z.life, 1e-6)
        if z.kind == "ring" then
            local n = math.max(12, math.floor(z.r / 6))
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                love.graphics.setColor(J.lethal[1], J.lethal[2], J.lethal[3], 0.85 * fade)
                love.graphics.rectangle("fill", math.floor(z.x + math.cos(a) * z.r) - 2, math.floor(z.y + math.sin(a) * z.r) - 2, 4, 4)
            end
        elseif z.kind == "clap" and b.gulper and sprites and sprites:has("boss_gulper_fx", "snap") then
            -- The gulper's snap: crescents of water round where its lips meet
            -- (the sheet's snapFrom), along its mouth's way.
            local e = sprites.entities.boss_gulper_fx
            local from = e.meta and e.meta.snapFrom or { 24, 24 }
            local a = b.rig.mouthDir(b)
            local s = Sprites.SCALE * b.k
            local ox, oy = (e.ax - from[1] - 0.5) * s, (e.ay - from[2] - 0.5) * s
            local x = z.x + math.cos(a) * ox - math.sin(a) * oy
            local y = z.y + math.sin(a) * ox + math.cos(a) * oy
            local fr = sprites:frameAt("boss_gulper_fx", "snap", z.t * 3 / math.max(0.05, z.life))
            sprites:drawScaled("boss_gulper_fx", "snap", fr, x, y, a, b.k, 1)
            if sprites:has("boss_gulper_fx", "snap_glow") then
                love.graphics.setBlendMode("add")
                sprites:drawScaled("boss_gulper_fx", "snap_glow", fr, x, y, a, b.k, fx.light.glow)
                love.graphics.setBlendMode("alpha")
            end
        elseif (z.kind == "impact" or z.kind == "clap") and sprites and sprites:has("boss_eel_fx", z.kind) then
            -- (the art: the impact drawn about 45 px across, the clap 40; scaled to the hazard)
            local across = (z.kind == "impact") and 45 or 40
            local sc = (2 * z.r) / (across * Sprites.SCALE)
            local fr = sprites:frameAt("boss_eel_fx", z.kind, z.t)
            sprites:drawScaled("boss_eel_fx", z.kind, fr, z.x, z.y, 0, sc, 1)
            if sprites:has("boss_eel_fx", z.kind .. "_glow") then
                love.graphics.setBlendMode("add")
                sprites:drawScaled("boss_eel_fx", z.kind .. "_glow", fr, z.x, z.y, 0, sc, fx.light.glow)
                love.graphics.setBlendMode("alpha")
            end
        elseif z.kind == "impact" or z.kind == "clap" then
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5 * fade)
            love.graphics.circle("fill", z.x, z.y, z.r, 32)
        elseif z.kind == "inner" then
            -- The second jaw shoots out of the maw: a stalk, and the jaw's
            -- art at its end when drawn.
            local u = math.min(1, z.t / math.max(0.06, z.life * 0.3))
            local ex, ey = z.x0 + (z.x1 - z.x0) * u, z.y0 + (z.y1 - z.y0) * u
            love.graphics.setLineWidth(z.r * 0.7)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.9)
            love.graphics.line(z.x0, z.y0, ex, ey)
            love.graphics.setLineWidth(1)
            if sprites and sprites:has("boss_eel_innerjaw", "bite") then
                local a = math.atan2(z.y1 - z.y0, z.x1 - z.x0)
                local fr = sprites:frameAt("boss_eel_innerjaw", "bite", z.t)
                local back = 22 * Sprites.SCALE * b.k                -- (its gape, anchors.gape, on the end)
                local sx, sy = ex - math.cos(a) * back, ey - math.sin(a) * back
                sprites:drawScaled("boss_eel_innerjaw", "bite", fr, sx, sy, a, b.k, 1, false, math.cos(a) < 0)
                if sprites:has("boss_eel_innerjaw", "bite_glow") then
                    love.graphics.setBlendMode("add")
                    sprites:drawScaled("boss_eel_innerjaw", "bite_glow", fr, sx, sy, a, b.k, fx.light.glow, false, math.cos(a) < 0)
                    love.graphics.setBlendMode("alpha")
                end
            end
        elseif z.kind == "shadow" and sprites and sprites:has("boss_shadow", "grow") then
            -- the triple slam's, in its art: growing where the jaw will strike
            local u = math.min(1, z.t / math.max(z.life, 1e-6))
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, u), z.x, z.y + 6, 0, z.r / 45, z.r / 45, 0.6)
            local n = Effects.ringPieces(0, "lock", z.r * (0.4 + 0.6 * u) / Sprites.SCALE, 7.5, 0, math.floor(z.x))
            Effects.drawPieces("boss_ring", n, z.x, z.y, t, 0.8, fx.light.glow, 0.4)
        elseif z.kind == "shadow" then
            -- the triple slam's: growing where the jaw will strike
            local u = math.min(1, z.t / math.max(z.life, 1e-6))
            love.graphics.setColor(0, 0, 0, 0.25 + 0.35 * u)
            love.graphics.ellipse("fill", z.x, z.y + 6, z.r * (0.3 + 0.7 * u), z.r * (0.12 + 0.3 * u))
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * u)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", z.x, z.y, z.r * (0.4 + 0.6 * u), 24)
            love.graphics.setLineWidth(1)
        elseif z.kind == "coilring" then
            local n = 48
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                local off = (a - z.gapA + math.pi) % (2 * math.pi) - math.pi
                if math.abs(off) > z.gap / 2 then
                    love.graphics.setColor(fx.EEL.body[1], fx.EEL.body[2], fx.EEL.body[3], 0.95)
                    love.graphics.circle("fill", z.x + math.cos(a) * z.r, z.y + math.sin(a) * z.r, z.thick / 2, 10)
                end
            end
        end
    end
    local m = b.marker
    if m and sprites and sprites:has("boss_ring", "track_n")
        and (m.kind == "arc" or m.kind == "slam" or m.kind == "gulp" or m.kind == "coil") then
        -- In the drawn ring pieces (the plain lines below without the sheet).
        if m.kind == "arc" then
            local base = (m.face > 0) and 0 or math.pi
            local A0, A1 = base + m.face * m.a0, base + m.face * m.a1
            fx.markerArc(m.x, m.y, m.r, A0, A1, m.locked, t, 5)
            fx.markerArc(m.x, m.y, m.r * m.from, A0, A1, m.locked, t, 9)
        elseif m.kind == "coil" then
            fx.markerArc(m.x, m.y, m.r, m.gapA + m.gap / 2, m.gapA + 2 * math.pi - m.gap / 2, m.locked, t, 7)
        else
            fx.markerRing(m.x, m.y, m.r, m.locked, t, 11)
        end
        m = nil
    end
    if m then
        local c = m.locked and fx.SHOT_GLOW or IVORY
        love.graphics.setColor(c[1], c[2], c[3], m.locked and 0.9 or 0.5)
        love.graphics.setLineWidth(m.locked and 3 or 2)
        if m.kind == "arc" then
            local base = (m.face > 0) and 0 or math.pi
            local steps = 24
            for k = 0, steps - 1 do
                local a1 = m.a0 + (m.a1 - m.a0) * k / steps
                local a2 = m.a0 + (m.a1 - m.a0) * (k + 1) / steps
                local A1, A2 = base + m.face * a1, base + m.face * a2
                love.graphics.line(m.x + math.cos(A1) * m.r, m.y + math.sin(A1) * m.r, m.x + math.cos(A2) * m.r, m.y + math.sin(A2) * m.r)
                love.graphics.line(m.x + math.cos(A1) * m.r * m.from, m.y + math.sin(A1) * m.r * m.from,
                    m.x + math.cos(A2) * m.r * m.from, m.y + math.sin(A2) * m.r * m.from)
            end
        elseif m.kind == "slam" or m.kind == "gulp" then
            love.graphics.circle("line", m.x, m.y, m.r, 32)
        elseif m.kind == "coil" then
            local n = 48
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                local off = (a - m.gapA + math.pi) % (2 * math.pi) - math.pi
                if math.abs(off) > m.gap / 2 and k % 2 == 0 then
                    local a2 = a + 2 * math.pi / n
                    love.graphics.line(m.x + math.cos(a) * m.r, m.y + math.sin(a) * m.r, m.x + math.cos(a2) * m.r, m.y + math.sin(a2) * m.r)
                end
            end
        end
        love.graphics.setLineWidth(1)
    end
end

-- The giant squid (squid.lua), drawn in code until its art (art/QUEUE.md
-- job 3): the arms and feeding tentacles hanging and swaying (lit ember in
-- a strike, magenta through a tell), the mantle flashing red on the clock
-- of its tells (faster and faster to the move), the eye covered by the arms
-- except in windows, when it burns amber.
fx.SQUID = { mantle = hex("#5A1A2E"), skin = hex("#8C2F45"), arm = hex("#6E2236"), sucker = hex("#F2B8C0"),
    eye = hex("#FFB35C"), lid = hex("#3A0F1C") }
-- The squid's hand-drawn pieces (art/QUEUE.md job 3; STYLE.md "Squid boss
-- (rigged parts)"): each arm and feeding tentacle a chain of link pieces
-- turned along it (magenta through a tell, ember in a strike), a club on
-- each tentacle (spread as it strikes); the body (flashing on the clock of
-- its tells, its bands running down for the rain, blanched, jetting,
-- stunned) with the eye drawn over it, open (burning) in its windows. Each
-- piece's glow added at the music's light; a hit flashes it ivory.
function fx.squidArt()
    local E = sprites and sprites.entities
    return E and E.boss_squid_body and E.boss_squid_arm and E.boss_squid_tentacle and E.boss_squid_club and true or false
end

function fx.drawSquidArt(b, t, glowOnly)
    local P = b.parts
    local k = b.k
    local L = fx.light
    -- (glowOnly: over the dark, each piece shows dimly in its own light, a
    -- limb telling or striking near full)
    local function piece(name, anim, frame, x, y, rot, fY, flash, strong)
        sprites:drawScaled(name, anim, frame, x, y, rot, k, glowOnly and (strong and 0.85 or 0.4) or 1, false, fY)
        if sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, k, math.min(1, L.glow * (glowOnly and 1.4 or 1.1)), false, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            sprites.tint = IVORY
            sprites:drawScaled(name, anim, frame, x, y, rot, k, 0.6, false, fY)
            sprites.tint = nil
        end
    end
    -- The limbs, behind the body.
    for _, p in ipairs(b.list) do
        local c = p.chain
        if c then
            local name = p.tentacle and "boss_squid_tentacle" or "boss_squid_arm"
            local pose = p.armed and "strike" or (p.tell and "tell") or "link"
            local last = p.dead and 1 or c.n - 1
            for i = 1, last do
                local a = math.atan2(c.y[i + 1] - c.y[i], c.x[i + 1] - c.x[i])
                local anim = p.dead and "stump" or ((p.arm and i == c.n - 1 and pose == "link") and "tip" or pose)
                if not sprites:has(name, anim) then anim = "link" end
                local frame = sprites:frameAt(name, anim, t + i * 0.09)
                piece(name, anim, frame, c.x[i], c.y[i], a, math.cos(a) < 0, p.flash, p.armed or p.tell)
            end
            if p.tentacle and not p.dead then
                local a = math.atan2(c.y[c.n] - c.y[c.n - 1], c.x[c.n] - c.x[c.n - 1])
                local anim = p.armed and "spread" or "club"
                if not sprites:has("boss_squid_club", anim) then anim = "club" end
                piece("boss_squid_club", anim, sprites:frameAt("boss_squid_club", anim, t), c.x[c.n], c.y[c.n], a,
                    math.cos(a) < 0, p.flash, p.armed or p.tell)
            end
        end
    end
    -- The body.
    local m = b.move
    local anim = "idle"
    if m and m.kind == "jet" and m.stage == "go" then anim = "jet"
    elseif (b.stunned or 0) > 0 or (not m and (b.recover or 0) > 0 and b.lastMove == "jet") then
        anim = "stunned"                                   -- (a channel broken; a jet string's recovery)
    elseif (b.blanch or 0) > 0.5 then anim = "blanch"
    elseif b.bands then anim = "bands"
    elseif (b.flash or 0) > 0.5 then anim = "flash" end
    if not sprites:has("boss_squid_body", anim) then anim = "idle" end
    local frame = (anim == "bands") and math.max(1, math.min(5, math.ceil((b.bands or 0) * 5)))
        or sprites:frameAt("boss_squid_body", anim, t)
    -- (turned with its swimming, b.rot; its mantle narrowing a little as it
    -- squeezes: squid.lua swim)
    local sq = b.squeeze or 0
    love.graphics.push()
    love.graphics.translate(b.cx, b.cy)
    love.graphics.rotate(b.rot or 0)
    love.graphics.scale(1 - 0.08 * sq, 1 + 0.03 * sq)
    piece("boss_squid_body", anim, frame, 0, 0, 0, false, P.mantle.flash)
    -- The eye over it: open in its windows, burning amber.
    local open = (b.open or 0) > 0
    local ea = open and "eye_open" or "eye_shut"
    if sprites:has("boss_squid_body", ea) then
        piece("boss_squid_body", ea, 1, 0, 0, 0, false, P.eye.flash)
    end
    love.graphics.pop()
    if open then
        local Squid = require("squid")
        local T = Squid.T
        local ex, ey = Squid.at(b, T.eye[1] + T.eye[3] / 2, T.eye[2] + T.eye[4] / 2)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(fx.SQUID.eye[1], fx.SQUID.eye[2], fx.SQUID.eye[3], 0.55 + 0.35 * math.sin(t * 9))
        love.graphics.draw(fx.glowTex(), ex, ey, 0, 1.8 * k, 1.8 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
end

-- The Dread Squid reworked (dreadsquid.lua; research/squid-rework.md), drawn
-- in code until its art lands (stand-ins, as the gulper's were): the mantle
-- (from the Grapple: its skin's pattern running the way the sweep comes, its
-- photophores in Last Light), the arms hanging from it, the gripping arms on
-- the walls, the reaching arms and clubs, the beak, the eye (its lids, its
-- pupil a slit that follows you), the decoy eyes, the finale's burst.
fx.DREAD = { mantle = hex("#4A1226"), skin = hex("#7A2338"), arm = hex("#5E1A2E"), sucker = hex("#F2B8C0"),
    iris = hex("#FFB35C"), sclera = hex("#1A0A12"), lid = hex("#2A0C18"), photo = hex("#7FF5FF"), beak = hex("#14080C"),
    code = hex("#FFE3EA") }

-- The Dread Squid's drawn sheets (art/QUEUE.md job 15), each in place of its
-- stand-in once it lands: the eye (its lids by the moment; its pupil under
-- the lids, following you, narrowed as the Gaze locks), the mantle (its
-- skin's pattern running the sweep's way; its photophores lit in Last
-- Light), the arms (the arm strip on a line), the gripping walls, the clubs.
-- The bodies are drawn before the dark; glowOnly, their glow over it
-- (drawBossLight), so in Last Light only its lights are seen.
fx.dreadMeshes = {}
local function dreadMesh(key, n)
    local m = fx.dreadMeshes[key]
    if not m or m.n ~= n then
        m = { n = n, mesh = love.graphics.newMesh(2 * n, "strip", "stream") }
        fx.dreadMeshes[key] = m
    end
    return m.mesh
end
-- The arm strip (its base at row 0, its lit back the left edge, its suckers
-- the right) laid along the points xs, ys (n of them), hw px either side.
function fx.dreadStrip(key, xs, ys, n, anim, t, hw, mirror, alpha, glow)
    local e = sprites.entities.boss_dread_arm
    local name = glow and (anim .. "_glow") or anim
    if not (e and e.anims[anim] and e.anims[name]) then return end
    local fr = sprites:frameAt("boss_dread_arm", anim, t)
    local q = e.anims[name].quads[fr] or e.anims[name].quads[1]
    local qx, qy, qw, qh = q:getViewport()
    local iw, ih = e.image:getDimensions()
    local uL, uR = qx / iw, (qx + qw) / iw
    if mirror then uL, uR = uR, uL end
    local mesh = dreadMesh(key, n)
    for i = 1, n do
        local i0, i1 = math.max(1, i - 1), math.min(n, i + 1)
        local dx, dy = xs[i1] - xs[i0], ys[i1] - ys[i0]
        local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / d, dx / d
        local v = (qy + (i - 1) / (n - 1) * qh) / ih
        mesh:setVertex(2 * i - 1, xs[i] + nx * hw, ys[i] + ny * hw, uL, v)
        mesh:setVertex(2 * i, xs[i] - nx * hw, ys[i] - ny * hw, uR, v)
    end
    mesh:setTexture(e.image)
    if glow then love.graphics.setBlendMode("add") end
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(mesh)
    if glow then love.graphics.setBlendMode("alpha") end
end
-- A straight arm from (x0, y0) to (x1, y1): its suckers toward the seabed.
local dreadXs, dreadYs = {}, {}
function fx.dreadArmLine(key, x0, y0, x1, y1, anim, t, hw, alpha, glow)
    local n = 8
    for i = 1, n do
        local u = (i - 1) / (n - 1)
        dreadXs[i], dreadYs[i] = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
    end
    -- (the strip's sucker side is the right of its run: below when it runs left)
    fx.dreadStrip(key, dreadXs, dreadYs, n, anim, t, hw, x1 > x0, alpha, glow)
end
function fx.dreadArt() return sprites and sprites:has("boss_dread_eye", "watch") end
function fx.drawDreadArt(state, b, glowOnly, px, py)
    local D = require("dreadsquid")
    local T = D.T
    local P = b.parts
    local t = now()
    local k, S = b.k, b.S
    local W = b.world
    local ents = sprites.entities
    local function has(name, anim) return ents[name] ~= nil and sprites:has(name, anim) end
    local fade = b.finale and math.max(0, 1 - b.finale.t / T.finale) or 1
    local glowA = math.min(1, fx.light.glow * 1.2) * fade
    -- One sheet's frame (its body, or glowOnly its glow, added).
    local function piece(name, anim, fr, x, y, rot, sc, flipX, a)
        if glowOnly then
            local g = anim .. "_glow"
            if not has(name, g) then return end
            love.graphics.setBlendMode("add")
            sprites:drawScaled(name, g, fr, x, y, rot, k * (sc or 1), glowA * (a or 1), flipX)
            love.graphics.setBlendMode("alpha")
        else
            sprites:drawScaled(name, anim, fr, x, y, rot, k * (sc or 1), fade * (a or 1), flipX)
        end
    end
    local inView = (b.act >= 2 and not b.trans) or (b.trans and b.trans.kind == "rise") or b.embrace or b.finale
    local lastLight = b.act >= 3 or b.embrace
    local armAnim = lastLight and "dark" or "idle"
    local ARM = 0.8                                             -- (the arms a little under its scale: their reach)
    -- The mantle, the head's base just above the eye.
    if inView and has("boss_dread_mantle", "idle") then
        local anim = b.flare and "flare" or (b.code and (((b.code.dir or 1) < 0) and "code_left" or "code_right")) or "idle"
        if glowOnly and lastLight and anim ~= "flare" then anim = "idle" end      -- (its photophores lit)
        local fr = sprites:frameAt("boss_dread_mantle", anim, t)
        piece("boss_dread_mantle", anim, fr, b.cx, b.cy - 10 * S, 0)
    end
    -- The arms hanging round the beak.
    if inView and has("boss_dread_arm", armAnim) then
        for i = 1, 6 do
            local a0 = (i - 3.5) * 0.28
            local xs, ys = {}, {}
            xs[1], ys[1] = b.cx + math.sin(a0) * 40 * S, b.cy + 30 * S
            for s = 1, 6 do
                xs[s + 1] = xs[1] + math.sin(a0) * s * 14 * S + math.sin(t * 1.3 + i + s * 0.6) * 10 * k
                ys[s + 1] = ys[1] + s * 16 * S
            end
            fx.dreadStrip("hang" .. i, xs, ys, 7, armAnim, t + i * 0.3, 12 * S * ARM, i > 3, fade, glowOnly)
        end
    end
    -- The gripping arms along the walls (the sheet drawn for the left wall).
    if b.arena and has("boss_dread_wall", "idle") then
        local tileH = 64 * S
        for i = 1, 2 do
            local x = (i == 1) and b.arena.left or b.arena.right
            if x > 1 and x < W.w - 1 and not P["arm" .. i].dead then
                local hit = P["arm" .. i].flash
                local anim = (hit and has("boss_dread_wall", "flash")) and "flash" or "idle"
                local j = 0
                for y = W.top - tileH, W.bottom, tileH do
                    local fr = hit and 2 or sprites:frameAt("boss_dread_wall", anim, t + j * 0.37)
                    piece("boss_dread_wall", anim, fr, x, y, 0, 1, i == 2)
                    j = j + 1
                end
            end
        end
    end
    -- The reaching arms (the Gaze's): their suckers lit as they lodge.
    if has("boss_dread_arm", "idle") then
        for i = 1, 2 do
            local a = b.arms[i]
            if a then
                local anim = a.lodged and "lodged" or armAnim
                fx.dreadArmLine("reach" .. i, a.x0, a.y0, a.x1, a.y1, anim, t, 12 * S * ARM, fade, glowOnly)
            end
        end
    end
    -- The clubs on their stalks, lit as they draw back (the parry).
    if has("boss_dread_club", "idle") then
        local i = 0
        for _, c in pairs(b.clubs or {}) do
            i = i + 1
            local ang = math.atan2(c.y - c.y0, c.x - c.x0)
            local sx, sy = c.x - math.cos(ang) * 16 * S, c.y - math.sin(ang) * 16 * S
            fx.dreadArmLine("stalk" .. i, c.x0, c.y0, sx, sy, armAnim, t, 12 * S * 0.4, fade, glowOnly)
            local anim = c.retracting and "retract" or "idle"
            piece("boss_dread_club", anim, sprites:frameAt("boss_dread_club", anim, t), c.x, c.y, ang)
        end
    end
    -- The beak, under the eye (its lower lid over the beak's top rows):
    -- opening as it pulls, its chomp, broken.
    if inView and has("boss_dread_beak", "closed") then
        local bx, by = b.cx + T.beak[1] * S, b.cy + T.beak[2] * S
        local m = b.move
        local anim, fr = "closed", nil
        if P.beak.dead then
            anim = has("boss_dread_beak", "broken") and "broken" or "closed"
        elseif m and m.kind == "beak" and m.stage == "tell" and has("boss_dread_beak", "opening") then
            anim, fr = "opening", math.min(3, 1 + math.floor(m.t / math.max(1e-6, m.tell) * 3))
        elseif m and m.kind == "beak" and m.stage == "chomp" and has("boss_dread_beak", "chomp") then
            anim, fr = "chomp", sprites:frameAt("boss_dread_beak", "chomp", m.t)
        end
        fr = fr or sprites:frameAt("boss_dread_beak", anim, t)
        piece("boss_dread_beak", anim, fr, bx, by, 0)
        if not glowOnly and P.beak.flash then
            sprites.tint = IVORY
            sprites:drawScaled("boss_dread_beak", anim, fr, bx, by, 0, k, 0.6)
            sprites.tint = nil
        end
    end
    -- The decoy eyes (Ink Bloom): their slits fixed where the real one's
    -- follows you; gazing as one marks where it strikes.
    if has("boss_dread_decoy", "idle") then
        for i, d in ipairs(b.decoys or {}) do
            local anim = (d.strike and has("boss_dread_decoy", "gaze")) and "gaze" or "idle"
            piece("boss_dread_decoy", anim, sprites:frameAt("boss_dread_decoy", anim, t + i * 0.29), d.x, d.y, 0)
        end
    end
    -- The eye, and its pupil under the lids.
    local Kit = require("bosskit")
    local open = (b.open or 0) > 0 or b.embrace
    local anim
    if b.finale then anim = "burst"
    elseif Kit.stunned(b) then anim = "stunned"
    elseif b.entering > 0 then anim = ((b.eyeOpen or 0) < 0.25) and "shut" or (((b.eyeOpen or 0) < 0.85) and "watch" or "open")
    elseif open then anim = "open"
    else anim = "watch" end
    if not has("boss_dread_eye", anim) then anim = "watch" end
    local fr
    if anim == "burst" then
        fr = math.min(4, 1 + math.floor(b.finale.t / T.finale * 4))
    else
        fr = sprites:frameAt("boss_dread_eye", anim, t)
    end
    piece("boss_dread_eye", anim, fr, b.cx, b.cy, 0)
    local meta = ents.boss_dread_eye.meta
    local ap = meta and meta.aperture and meta.aperture[anim]
    local pe = ents.boss_dread_pupil
    if ap and pe and anim ~= "burst" then
        local dx, dy = (px or b.cx) - b.cx, (py or b.cy + 1) - b.cy
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local ox, oy = math.floor(dx / d * 6 + 0.5), math.floor(dy / d * 4 + 0.5)
        local panim = (b.gaze and b.gaze.locked and has("boss_dread_pupil", "narrow")) and "narrow" or "idle"
        local name = glowOnly and (panim .. "_glow") or panim
        if pe.anims[name] then
            -- Its rows that show between the lids (the eye's aperture rows).
            local r0 = math.max(0, ap[1] - 10 - oy)
            local r1 = math.min(pe.h - 1, ap[2] - 10 - oy)
            if r1 >= r0 then
                local q = pe.anims[name].quads[sprites:frameAt("boss_dread_pupil", panim, t)] or pe.anims[name].quads[1]
                local qx, qy = q:getViewport()
                local iw, ih = pe.image:getDimensions()
                fx.pupilQuad = fx.pupilQuad or love.graphics.newQuad(0, 0, 1, 1, iw, ih)
                fx.pupilQuad:setViewport(qx, qy + r0, pe.w, r1 - r0 + 1, iw, ih)
                if glowOnly then love.graphics.setBlendMode("add") end
                love.graphics.setColor(1, 1, 1, glowOnly and glowA or fade)
                love.graphics.draw(pe.image, fx.pupilQuad, b.cx + ox * S, b.cy + oy * S, 0, S, S, pe.ax, pe.ay - r0)
                if glowOnly then love.graphics.setBlendMode("alpha") end
            end
        end
    end
    if not glowOnly and P.eye.flash then
        sprites.tint = IVORY
        sprites:drawScaled("boss_dread_eye", anim, fr, b.cx, b.cy, 0, k, 0.55)
        sprites.tint = nil
    end
end

function fx.drawDread(state, ox, oy, alpha)
    local b = state.boss
    if ox then return end                                       -- (no seabed shadow: it is the dark)
    local art = fx.dreadArt()
    if art then
        local p = state.player
        fx.dreadLook = { p.x + p.w / 2, p.y + p.h / 2 }
    end
    local D = require("dreadsquid")
    local T = D.T
    local C = fx.DREAD
    local t = now()
    local k, S = b.k, b.S
    local P = b.parts
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local W = state.world
    local inView = (b.act >= 2 and not b.trans) or (b.trans and b.trans.kind == "rise") or b.embrace or b.finale
    local fade = b.finale and math.max(0, 1 - b.finale.t / T.finale) or 1
    local function col(c, a) love.graphics.setColor(c[1], c[2], c[3], (a or 1) * fade) end
    -- The mantle, up out of the water's top, and the arms hanging round the beak.
    if inView and not (art and sprites:has("boss_dread_mantle", "idle")) then
        local top = W.top - 200 * k
        local wHead, wTop = 46 * S, 30 * S
        col(C.mantle)
        love.graphics.polygon("fill", b.cx - wHead, b.cy - 10 * S, b.cx + wHead, b.cy - 10 * S, b.cx + wTop, top, b.cx - wTop, top)
        if b.code then                                          -- its skin's pattern: chevrons running the sweep's way
            local n, d = 5, b.code.dir
            for i = 0, n - 1 do
                local u = ((i / n) + (b.code.k or 0) * d * 1.5) % 1
                local x = b.cx + (u - 0.5) * 1.6 * wTop
                local y = b.cy - 30 * S
                col(C.code, 0.75)
                love.graphics.setLineWidth(4 * k)
                love.graphics.line(x - d * 8 * k, y - 12 * k, x + d * 8 * k, y, x - d * 8 * k, y + 12 * k)
                love.graphics.setLineWidth(1)
            end
        end
        if b.act >= 3 or b.embrace then                          -- its photophores
            for i = 0, 7 do
                local y = b.cy - 20 * S - i * 22 * S
                for sd = -1, 1, 2 do
                    local x = b.cx + sd * (wHead - (wHead - wTop) * (i / 8)) * 0.85
                    col(C.photo, 0.5 + 0.5 * math.sin(t * 5 + i))
                    love.graphics.circle("fill", x, y, 4 * k)
                end
            end
        end
        for i = 1, (art and sprites:has("boss_dread_arm", "idle")) and 0 or 6 do   -- the hanging arms
            local a0 = (i - 3.5) * 0.28
            local x0, y0 = b.cx + math.sin(a0) * 40 * S, b.cy + 30 * S
            local px2, py2 = x0, y0
            col(C.arm)
            love.graphics.setLineWidth(9 * k)
            for s = 1, 6 do
                local x = x0 + math.sin(a0) * s * 14 * S + math.sin(t * 1.3 + i + s * 0.6) * 10 * k
                local y = y0 + s * 16 * S
                love.graphics.line(px2, py2, x, y)
                px2, py2 = x, y
            end
            love.graphics.setLineWidth(1)
        end
    end
    if art then fx.drawDreadArt(state, b, false, px, py) end
    -- The gripping arms on the walls.
    if b.arena and not (art and sprites:has("boss_dread_wall", "idle")) then
        for i = 1, 2 do
            local x = (i == 1) and b.arena.left or b.arena.right
            if x > 1 and x < W.w - 1 and not P["arm" .. i].dead then
                local r = T.walls.r * S
                col(C.arm)
                love.graphics.rectangle("fill", x - r, W.top - 20, 2 * r, W.bottom - W.top + 40)
                col(C.sucker, 0.8)
                for y = W.top, W.bottom, 26 * k do love.graphics.circle("fill", x + ((i == 1) and r * 0.6 or -r * 0.6), y, 5 * k) end
                if P["arm" .. i].flash then col(IVORY, 0.5); love.graphics.rectangle("fill", x - r, W.top, 2 * r, W.bottom - W.top) end
            end
        end
    end
    -- The reaching arms (the Gaze's) and the clubs.
    for i = 1, 2 do
        local a = not (art and sprites:has("boss_dread_arm", "idle")) and b.arms[i]
        if a then
            col(C.arm)
            love.graphics.setLineWidth(18 * k)
            love.graphics.line(a.x0, a.y0, a.x1, a.y1)
            love.graphics.setLineWidth(1)
            col(a.lodged and C.sucker or C.skin, 1)
            love.graphics.circle("fill", a.x1, a.y1, 16 * k)
        end
    end
    for _, c in pairs((art and sprites:has("boss_dread_club", "idle")) and {} or (b.clubs or {})) do
        col(C.arm)
        love.graphics.setLineWidth(8 * k)
        love.graphics.line(c.x0, c.y0, c.x, c.y)
        love.graphics.setLineWidth(1)
        col(c.retracting and C.sucker or C.skin)
        love.graphics.circle("fill", c.x, c.y, T.spear.r * k)
    end
    -- The beak (from the Grapple), opening as it pulls.
    if inView and not P.beak.dead and not (art and sprites:has("boss_dread_beak", "closed")) then
        local bx, by, br = b.cx + T.beak[1] * S, b.cy + T.beak[2] * S, T.beak[3] * S
        local m = b.move
        local gape = (m and m.kind == "beak" and m.stage == "tell") and math.min(1, m.t / m.tell) or 0
        col(C.beak)
        love.graphics.polygon("fill", bx - br, by - br * 0.2 - gape * br * 0.6, bx + br, by - br * 0.2 - gape * br * 0.6, bx, by + br * 0.3 - gape * br)
        love.graphics.polygon("fill", bx - br * 0.8, by + br * 0.2 + gape * br * 0.6, bx + br * 0.8, by + br * 0.2 + gape * br * 0.6, bx, by + br + gape * br)
        if P.beak.flash then col(IVORY, 0.6); love.graphics.circle("fill", bx, by, br) end
    end
    -- The decoy eyes (Ink Bloom).
    local function eye(x, y, r, open, real)
        col(C.sclera)
        love.graphics.ellipse("fill", x, y, r * 1.35, r)
        col(C.iris, real and 1 or 0.55)
        love.graphics.circle("fill", x, y, r * 0.75 * open)
        local dx, dy = px - x, py - y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        col(C.sclera)
        love.graphics.ellipse("fill", x + dx / d * r * 0.3, y + dy / d * r * 0.3, r * 0.14, r * 0.6 * open)
        if open < 1 then                                          -- its lids
            col(C.lid)
            love.graphics.rectangle("fill", x - r * 1.4, y - r * 1.05, r * 2.8, r * (1 - open))
            love.graphics.rectangle("fill", x - r * 1.4, y + r * 1.05 - r * (1 - open), r * 2.8, r * (1 - open))
        end
    end
    if not (art and sprites:has("boss_dread_decoy", "idle")) then
        for _, d in ipairs(b.decoys or {}) do eye(d.x, d.y, T.eye.r * S * 0.6, 1, false) end
    end
    -- The eye: lidded but for its openings, wide when open.
    local open = (b.open or 0) > 0 or b.embrace or b.finale
    local lidK = (b.entering > 0) and b.eyeOpen or (open and 1 or 0.45)
    if not art then eye(b.cx, b.cy, T.eye.r * S, lidK, true) end
    if open then
        love.graphics.setBlendMode("add")
        col(C.iris, 0.5 + 0.4 * math.sin(t * 9))
        love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, 3 * k, 3 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    if P.eye.flash and not art then col(IVORY, 0.55); love.graphics.circle("fill", b.cx, b.cy, T.eye.r * S) end
    -- The finale: the eye bursts in light.
    if b.finale then
        local u = b.finale.t / T.finale
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 0.95, 0.85, math.max(0, 1 - u))
        love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, (4 + u * 40) * k, (4 + u * 40) * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
end

-- What can hurt you, over the dark: the Gaze's light and its mark, the
-- beak's pull, the slams and their shadows, the spear, the sweeps (only the
-- suckers of the arms in the dark), the Embrace's ring with its gaps.
function fx.drawDreadHazards(b, t)
    local C = fx.DREAD
    local k = b.k
    if b.gaze then
        local g = b.gaze
        local dx, dy = g.x - b.cx, g.y - b.cy
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / d, dx / d
        local e = sprites and sprites.entities.boss_dread_fx
        local cone = e and (e.anims.cone_glow or e.anims.cone)
        if cone then
            -- The drawn light (its meta.beam: apex at frame (24, 0), base at
            -- (24, 160), half 24 across), from the eye to the mark.
            local fr = sprites:frameAt("boss_dread_fx", "cone", t)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, g.locked and 1 or 0.7)
            love.graphics.draw(e.image, cone.quads[fr] or cone.quads[1], b.cx, b.cy, math.atan2(dy, dx) - math.pi / 2,
                g.r / 24, d / 160, 24, 0)
            love.graphics.setBlendMode("alpha")
        else
            love.graphics.setBlendMode("add")
            love.graphics.setColor(C.iris[1], C.iris[2], C.iris[3], g.locked and 0.22 or 0.12)
            love.graphics.polygon("fill", b.cx, b.cy, g.x + nx * g.r, g.y + ny * g.r, g.x - nx * g.r, g.y - ny * g.r)
            love.graphics.setBlendMode("alpha")
        end
        if not fx.markerRing(g.x, g.y, g.r, g.locked, t, 17) then
            local c = g.locked and CORAL or AMBER
            love.graphics.setColor(c[1], c[2], c[3], 0.9)
            love.graphics.setLineWidth(3)
            love.graphics.circle("line", g.x, g.y, g.r)
            love.graphics.setLineWidth(1)
        end
    end
    if b.marker and b.marker.kind == "beak" and fx.markerRing(b.marker.x, b.marker.y, b.marker.r, b.marker.locked, t, 19) then
        -- (drawn in the ring pieces)
    elseif b.marker and b.marker.kind == "beak" then
        local m = b.marker
        local c = m.locked and CORAL or AMBER
        love.graphics.setColor(c[1], c[2], c[3], 0.85)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", m.x, m.y, m.r)
        love.graphics.setLineWidth(1)
    end
    for _, z in ipairs(b.hazards) do
        local u = z.life > 0 and math.min(1, z.t / z.life) or 0
        if z.kind == "shadow" and sprites and sprites:has("boss_shadow", "grow") then
            -- where an arm (or a decoy's strike) lands: the shadow growing,
            -- the lock ring tightening (as the eel's slams)
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, u), z.x, z.y + 6, 0, z.r / 45, z.r / 45, 0.6)
            local n = Effects.ringPieces(0, "lock", z.r * (0.4 + 0.6 * u) / Sprites.SCALE, 7.5, 0, math.floor(z.x))
            Effects.drawPieces("boss_ring", n, z.x, z.y, t, 0.8, fx.light.glow, 0.4)
        elseif z.kind == "spear" and fx.bandTiles("live", z.x0, z.y0, z.x1, z.y1, z.r * 2 / 72, t, 23) then
            -- (the club's spear: the live lane's crackle along its line)
        elseif z.kind == "shadow" then
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.25 + 0.35 * u)
            love.graphics.circle("fill", z.x, z.y, z.r * (0.4 + 0.6 * u))
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.9)
            love.graphics.circle("line", z.x, z.y, z.r)
        elseif (z.kind == "slam" or z.kind == "chomp") and sprites and sprites:has("boss_dread_fx", z.kind) then
            -- (drawn about 23 px across the slam, 19 the chomp: scaled to the
            -- hazard, played once over its life)
            local across = (z.kind == "slam") and 23 or 19
            local sc = z.r / (across * Sprites.SCALE)
            local tt = u * sprites:duration("boss_dread_fx", z.kind)
            local fr = sprites:frameAt("boss_dread_fx", z.kind, tt)
            sprites:drawScaled("boss_dread_fx", z.kind, fr, z.x, z.y, 0, sc, 1)
            if sprites:has("boss_dread_fx", z.kind .. "_glow") then
                love.graphics.setBlendMode("add")
                sprites:drawScaled("boss_dread_fx", z.kind .. "_glow", fr, z.x, z.y, 0, sc, math.min(1, fx.light.glow * 1.3))
                love.graphics.setBlendMode("alpha")
            end
        elseif z.kind == "slam" or z.kind == "chomp" then
            love.graphics.setColor(1, 0.35, 0.35, 0.7 * (1 - u))
            love.graphics.circle("fill", z.x, z.y, z.r)
        elseif z.kind == "spear" then
            love.graphics.setColor(1, 0.35, 0.35, 0.8 * (1 - u))
            love.graphics.setLineWidth(z.r * 2)
            love.graphics.line(z.x0, z.y0, z.x1, z.y1)
            love.graphics.setLineWidth(1)
        elseif z.kind == "sweep" and sprites and sprites:has("boss_dread_arm", "idle") then
            local anim = z.dark and "dark" or "idle"
            local top, bottom = b.world.top - 20, b.world.bottom + 20
            fx.dreadArmLine("sweep" .. tostring(_), z.x, top, z.x, bottom, anim, t, z.w / 2, 1, false)
            fx.dreadArmLine("sweep" .. tostring(_), z.x, top, z.x, bottom, anim, t, z.w / 2, math.min(1, fx.light.glow * 1.3), true)
        elseif z.kind == "sweep" then
            if not z.dark then
                love.graphics.setColor(C.arm[1], C.arm[2], C.arm[3], 0.95)
                love.graphics.rectangle("fill", z.x - z.w / 2, b.world.top, z.w, b.world.bottom - b.world.top)
            end
            love.graphics.setColor(C.sucker[1], C.sucker[2], C.sucker[3], 0.9)
            for y = b.world.top, b.world.bottom, 24 * k do love.graphics.circle("fill", z.x, y, 5 * k) end
        elseif z.kind == "ring" then
            local n = 72
            love.graphics.setLineWidth(z.thick)
            love.graphics.setColor(C.arm[1], C.arm[2], C.arm[3], 0.95)
            for i = 0, n - 1 do
                local a = i / n * 2 * math.pi
                local inGap = false
                for g = 0, z.gaps - 1 do
                    local off = (a - (z.gapA + g * 2 * math.pi / z.gaps) + math.pi) % (2 * math.pi) - math.pi
                    if math.abs(off) <= z.gap / 2 then inGap = true end
                end
                if not inGap then
                    local a2 = (i + 1) / n * 2 * math.pi
                    love.graphics.line(z.x + math.cos(a) * z.r, z.y + math.sin(a) * z.r, z.x + math.cos(a2) * z.r, z.y + math.sin(a2) * z.r)
                end
            end
            love.graphics.setLineWidth(1)
            love.graphics.setColor(C.sucker[1], C.sucker[2], C.sucker[3], 0.9)
            for i = 0, n - 1, 3 do
                local a = i / n * 2 * math.pi
                love.graphics.circle("fill", z.x + math.cos(a) * (z.r - z.thick * 0.3), z.y + math.sin(a) * (z.r - z.thick * 0.3), 4 * k)
            end
        end
    end
end

-- Its light over the dark (the boss's glow pass): the eye, the photophores.
function fx.drawDreadGlow(b, t)
    local C = fx.DREAD
    if fx.dreadArt() then
        local look = fx.dreadLook or {}
        fx.drawDreadArt(nil, b, true, look[1], look[2])
    end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(C.iris[1], C.iris[2], C.iris[3], 0.35)
    love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, 2.2 * b.k, 2.2 * b.k, 16, 16)
    love.graphics.setBlendMode("alpha")
end

function fx.drawSquid(state, ox, oy, alpha)
    local b = state.boss
    if b and b.dread then return fx.drawDread(state, ox, oy, alpha) end
    local Q, T = fx.SQUID, require("squid").T
    local Squid = require("squid")
    local t = now()
    local S = b.S
    if ox then
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy, T.mantle.w * S * 0.5, T.mantle.w * S * 0.2)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    local mx, my = Squid.at(b, 0, -30)                         -- (the mantle, turned with it)
    fx.drawAura(mx, my, T.mantle.h * S * 0.8)
    love.graphics.setBlendMode("alpha")
    if fx.squidArt() then return fx.drawSquidArt(b, t) end
    -- The limbs.
    for _, p in ipairs(b.list) do
        if p.chain and not p.dead then
            local c = p.chain
            local base = (p.tentacle and T.tentacles.r or T.arms.r) * S
            for i = 2, c.n do
                local f = (i - 2) / math.max(1, c.n - 2)
                local w = base * (1.1 - 0.6 * f)
                local col = Q.arm
                if p.armed then col = fx.EMBER elseif p.tell then col = fx.SHOT_GLOW end
                love.graphics.setLineWidth(w * 2)
                love.graphics.setColor(col[1], col[2], col[3], 1)
                love.graphics.line(c.x[i - 1], c.y[i - 1], c.x[i], c.y[i])
                if i % 2 == 0 then
                    love.graphics.setColor(Q.sucker[1], Q.sucker[2], Q.sucker[3], 0.8)
                    love.graphics.circle("fill", c.x[i], c.y[i], math.max(1.5, w * 0.35), 6)
                end
            end
            if p.tentacle then                                -- the club
                love.graphics.setColor((p.armed and fx.EMBER or Q.skin)[1], (p.armed and fx.EMBER or Q.skin)[2], (p.armed and fx.EMBER or Q.skin)[3], 1)
                love.graphics.circle("fill", c.x[c.n], c.y[c.n], T.tentacles.club * S * 0.6, 12)
            end
            if p.flash then
                love.graphics.setColor(1, 1, 1, 0.7)
                love.graphics.setLineWidth(base * 2)
                love.graphics.line(c.x[1], c.y[1], c.x[c.n], c.y[c.n])
            end
            love.graphics.setLineWidth(1)
        end
    end
    -- The mantle, its fins, flashing on the clock.
    local mx, my, mw, mh = b.cx + T.mantleBox[1] * S, b.cy + T.mantleBox[2] * S, T.mantleBox[3] * S, T.mantleBox[4] * S
    local fl = b.flash or 0
    local blanch = b.blanch or 0
    local r = Q.mantle[1] + (1 - Q.mantle[1]) * (fl * 0.6 + blanch)
    local g = Q.mantle[2] + (0.9 - Q.mantle[2]) * (fl * 0.2 + blanch)
    local bl = Q.mantle[3] + (0.9 - Q.mantle[3]) * (fl * 0.25 + blanch)
    for i = 1, 2 do
        local f = b.parts["fin" .. i]
        if not f.dead then
            local x, y, w, h = b.cx + T.fins[i][1] * S, b.cy + T.fins[i][2] * S, T.fins[i][3] * S, T.fins[i][4] * S
            love.graphics.setColor(Q.skin[1], Q.skin[2], Q.skin[3], 1)
            love.graphics.polygon("fill", x, y + h, x + w / 2, y, x + w, y + h)
        end
    end
    love.graphics.setColor(r, g, bl, 1)
    love.graphics.ellipse("fill", mx + mw / 2, my + mh / 2, mw / 2, mh / 2, 28)
    -- chromatophore bands (the rain's tell runs them down the mantle)
    for k = 1, 5 do
        local y = my + mh * (k / 6)
        local lit = b.bands and (k / 5 <= b.bands) and 1 or 0.35
        love.graphics.setColor(Q.skin[1], Q.skin[2] * 0.8, Q.skin[3], lit)
        love.graphics.ellipse("fill", mx + mw / 2, y, mw * 0.42, mh * 0.04, 16)
    end
    if b.parts.mantle.flash then love.graphics.setColor(1, 1, 1, 0.5); love.graphics.ellipse("fill", mx + mw / 2, my + mh / 2, mw / 2, mh / 2, 28) end
    -- The head and eye.
    local ex, ey, ew, eh = b.cx + T.eye[1] * S, b.cy + T.eye[2] * S, T.eye[3] * S, T.eye[4] * S
    love.graphics.setColor(Q.skin[1], Q.skin[2], Q.skin[3], 1)
    love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.75, eh * 0.9, 20)
    local open = (b.open or 0) > 0
    if open then
        love.graphics.setColor(Q.eye[1], Q.eye[2], Q.eye[3], 0.75 + 0.25 * math.sin(t * 9))
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.42, 16)
        love.graphics.setColor(0.05, 0.02, 0.03, 1)
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.12, eh * 0.32, 10)
    else
        love.graphics.setColor(Q.lid[1], Q.lid[2], Q.lid[3], 1)
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.18, 16)
    end
    if b.parts.eye.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.42, 16) end
    -- the funnel
    if not b.parts.funnel.dead then
        local fx0, fy0, fw, fh = b.cx + T.funnel[1] * S, b.cy + T.funnel[2] * S, T.funnel[3] * S, T.funnel[4] * S
        love.graphics.setColor(Q.mantle[1], Q.mantle[2], Q.mantle[3], 1)
        love.graphics.rectangle("fill", fx0, fy0, fw, fh, 4, 4)
    end
end

-- The squid's markers and hazards (over everything: drawWorld).
-- One of the squid's hazard sprites (art/src/boss_squid_*.lua), its glow
-- added over it; false when the sheet is not loaded (then the shapes below).
function fx.squidHazardArt(name, anim, fr, x, y, sc, flipX)
    if not (sprites and sprites:has(name, anim)) then return false end
    sprites:drawScaled(name, anim, fr, x, y, 0, sc, 1, flipX)
    if sprites:has(name, anim .. "_glow") then
        love.graphics.setBlendMode("add")
        sprites:drawScaled(name, anim .. "_glow", fr, x, y, 0, sc, fx.light.glow, flipX)
        love.graphics.setBlendMode("alpha")
    end
    return true
end

function fx.drawSquidHazards(b, t)
    if b.dread then return fx.drawDreadHazards(b, t) end
    local S = Sprites.SCALE
    for _, z in ipairs(b.hazards) do
        -- The art (boss_squid_bar, _ink, _fx): the sweep's arm in tiles with
        -- its tip leading, the ink decoy churning and then popping, the
        -- beak's snap, the club's hit; scaled to each hazard.
        local drawn = false
        if z.kind == "bar" and sprites and sprites:has("boss_squid_bar", "tile") then
            local e = sprites.entities.boss_squid_bar
            local sc = z.thick / (e.h or 24) / S
            local tw = 60 * S * sc                                    -- (a tile: 60 art px)
            local left = z.vx < 0                                     -- (leading to the left: mirrored)
            local n = math.max(1, math.floor((z.len - tw) / tw + 0.5))
            local fr = sprites:frameAt("boss_squid_bar", "tile", z.t)
            local x0 = left and (z.x + z.len / 2) or (z.x - z.len / 2)
            local step = left and -tw or tw
            for i = 0, n - 1 do fx.squidHazardArt("boss_squid_bar", "tile", fr, x0 + i * step, z.y, sc, left) end
            fx.squidHazardArt("boss_squid_bar", "tip", sprites:frameAt("boss_squid_bar", "tip", z.t), x0 + n * step, z.y, sc, left)
            drawn = true
        elseif z.kind == "ink" and sprites and sprites:has("boss_squid_ink", "churn") then
            -- (its ellipse, r x 1.4r, fills the art's 40 x 56 frame)
            local sc = (2 * z.r) / (40 * S)
            local pop = sprites.entities.boss_squid_ink.anims.pop
            local popT = (pop and pop.total) or 0.3
            if pop and z.life - z.t <= popT then
                drawn = fx.squidHazardArt("boss_squid_ink", "pop", sprites:frameAt("boss_squid_ink", "pop", popT - (z.life - z.t)), z.x, z.y, sc)
            else
                drawn = fx.squidHazardArt("boss_squid_ink", "churn", sprites:frameAt("boss_squid_ink", "churn", z.t), z.x, z.y, sc)
            end
        elseif z.kind == "snap" then
            drawn = fx.squidHazardArt("boss_squid_fx", "snap", sprites and sprites:has("boss_squid_fx", "snap")
                and sprites:frameAt("boss_squid_fx", "snap", z.t) or 1, z.x, z.y, z.r / (40 * S))
        elseif z.kind == "club" and z.t >= 0 then
            drawn = fx.squidHazardArt("boss_squid_fx", "club_hit", sprites and sprites:has("boss_squid_fx", "club_hit")
                and sprites:frameAt("boss_squid_fx", "club_hit", z.t) or 1, z.x, z.y, z.r / (9 * S))
        end
        if drawn then
            -- (the art)
        elseif z.kind == "bar" then
            local Q = fx.SQUID
            love.graphics.setColor(Q.arm[1], Q.arm[2], Q.arm[3], 1)
            love.graphics.rectangle("fill", z.x - z.len / 2, z.y - z.thick / 2, z.len, z.thick, 12, 12)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.9)
            love.graphics.setLineWidth(3)
            love.graphics.rectangle("line", z.x - z.len / 2, z.y - z.thick / 2, z.len, z.thick, 12, 12)
            love.graphics.setLineWidth(1)
            love.graphics.setColor(Q.sucker[1], Q.sucker[2], Q.sucker[3], 0.9)
            for k = 0, 9 do
                love.graphics.circle("fill", z.x - z.len / 2 + (k + 0.5) / 10 * z.len, z.y + z.thick * 0.25, 4, 8)
            end
        elseif z.kind == "club" then
            if z.t < 0 then
                local u = 1 + z.t / 0.6
                love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * u)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", z.x, z.y, z.r, 20)
                love.graphics.setLineWidth(1)
            else
                love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.8)
                love.graphics.circle("fill", z.x, z.y, z.r, 20)
            end
        elseif z.kind == "snap" then
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5)
            love.graphics.circle("fill", z.x, z.y, z.r, 32)
        elseif z.kind == "ink" then
            local fade = math.min(1, (z.life - z.t) / 0.5)
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.85 * fade)
            love.graphics.ellipse("fill", z.x, z.y, z.r, z.r * 1.4, 20)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4 * fade)
            love.graphics.ellipse("line", z.x, z.y, z.r, z.r * 1.4, 20)
        end
    end
    local m = b.marker
    if m and m.kind == "ball" and fx.markerRing(m.x, m.y, m.r, m.locked, now(), 13) then m = nil end
    if m and m.kind == "ball" then
        local c = m.locked and fx.SHOT_GLOW or IVORY
        love.graphics.setColor(c[1], c[2], c[3], m.locked and 0.9 or 0.5)
        love.graphics.setLineWidth(m.locked and 3 or 2)
        love.graphics.circle("line", m.x, m.y, m.r, 40)
        love.graphics.setLineWidth(1)
    end
end

-- A rigged boss's hazards, markers and lane, drawn with the enemy shots over
-- everything (drawWorld).
function fx.drawBossHazards(state)
    local b = state.boss
    if not (b and b.rig and b.hazards) then return end
    local t = now()
    local rig = b.def.rig
    if rig == "eel" then fx.drawEelHazards(b, t)
    elseif rig == "squid" then fx.drawSquidHazards(b, t)
    else fx.drawJellyHazards(b, t) end
    if rig == "eel" or rig == "squid" then fx.drawBossCrackle(b, t) end   -- (where it kills)
    if b.lane then fx.drawBossLane(b, t) end
    fx.drawBossLanes(b, t)
    fx.drawBossMarks(b, t)
    fx.drawBossChannel(b, t)
end

-- The bosses' painted lanes (bosskit.lua): through the warning a line that
-- brightens, ticked along its length; live, a band that crackles (an ink
-- lane dark, with a magenta rim).
function fx.drawBossLanes(b, t)
    if not (b.lanes and #b.lanes > 0) then return end
    if sprites and sprites:has("boss_lane", "warn") then
        -- (the art: warning tiles by progress, then the live crackle, or ink)
        for i, z in ipairs(b.lanes) do
            local ux, uy = math.cos(z.a), math.sin(z.a)
            local x0, y0, x1, y1 = z.x - ux * z.half, z.y - uy * z.half, z.x + ux * z.half, z.y + uy * z.half
            local sy = z.w / 72
            if not z.on then
                local fr = fx.progressFrame(4, z.t / math.max(z.warn, 1e-6))
                local dx, dy = x1 - x0, y1 - y0
                local len = math.sqrt(dx * dx + dy * dy)
                local step, a = 32 * Sprites.SCALE, z.a
                for k = 0, math.ceil(len / step) - 1 do
                    fx.bossFx("boss_lane", "warn", fr, x0 + ux * k * step, y0 + uy * k * step, a, 1, sy)
                end
            else
                fx.bandTiles((z.look == "ink") and "ink" or "live", x0, y0, x1, y1, sy, t, i * 31)
            end
        end
        return
    end
    local G = fx.SHOT_GLOW
    local seed = settings.reducedMotion and 0 or math.floor(t * 18)
    for _, z in ipairs(b.lanes) do
        local ux, uy = math.cos(z.a), math.sin(z.a)
        local x0, y0, x1, y1 = z.x - ux * z.half, z.y - uy * z.half, z.x + ux * z.half, z.y + uy * z.half
        local nx, ny = -uy * z.w / 2, ux * z.w / 2
        if not z.on then
            local u = math.min(1, z.t / math.max(z.warn, 1e-6))
            love.graphics.setColor(G[1], G[2], G[3], 0.12 + 0.28 * u)
            love.graphics.polygon("fill", x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny)
            love.graphics.setColor(G[1], G[2], G[3], 0.35 + 0.6 * u)
            love.graphics.setLineWidth(2)
            love.graphics.line(x0 + nx, y0 + ny, x1 + nx, y1 + ny)
            love.graphics.line(x0 - nx, y0 - ny, x1 - nx, y1 - ny)
            love.graphics.setLineWidth(1)
        else
            local ink = z.look == "ink"
            local body = ink and fx.INK or G
            love.graphics.setColor(body[1], body[2], body[3], ink and 0.85 or 0.6)
            love.graphics.polygon("fill", x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny)
            love.graphics.setColor(ink and G[1] or IVORY[1], ink and G[2] or IVORY[2], ink and G[3] or IVORY[3], 0.95)
            local len = 2 * z.half
            for d = 0, len, 18 do
                local px, py = x0 + ux * d, y0 + uy * d
                local j = (fx.hash01(math.floor(d) + seed * 13) - 0.5) * z.w * 0.7
                love.graphics.rectangle("fill", math.floor(px - uy * j) - 2, math.floor(py + ux * j) - 2, 4, 4)
            end
        end
    end
end

-- The bosses' marks (bosskit.lua): through the fuse a ring that fills
-- toward its burst, then the burst crackles (what hurts crackles).
-- The bosses' effects in their hand-drawn art (art/src/boss_mark, boss_lane,
-- boss_shadow, boss_ring; their headers hold each contract): a frame, its
-- glow added at the music's light. False when the sheet is not loaded (then
-- the shapes as before).
function fx.bossFx(name, anim, frame, x, y, rot, sx, sy, alpha)
    if not (sprites and sprites:has(name, anim)) then return false end
    local e = sprites.entities[name]
    local a = e.anims[anim]
    local q = a.quads[frame] or a.quads[1]
    local S = Sprites.SCALE
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(e.image, q, x, y, rot or 0, S * sx, S * (sy or sx), e.ax, e.ay)
    local g = e.anims[anim .. "_glow"]
    if g then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 1, 1, (alpha or 1) * fx.light.glow)
        love.graphics.draw(e.image, g.quads[frame] or g.quads[1], x, y, rot or 0, S * sx, S * (sy or sx), e.ax, e.ay)
        love.graphics.setBlendMode("alpha")
    end
    return true
end
-- A progress frame: 1..n as u runs 0..1 (the sheets' "picked by progress").
function fx.progressFrame(n, u) return math.max(1, math.min(n, 1 + math.floor(n * u))) end

-- A boss's marker in the drawn ring pieces (boss_ring; STYLE.md "Boss area
-- effects"; art/QUEUE.md job 11): track pieces while it follows you, lock
-- pieces once it is set; turn spins it. False when the sheet is missing.
function fx.markerRing(x, y, r, locked, t, seed, turn)
    if not (sprites and sprites:has("boss_ring", "track_n")) then return false end
    local n = Effects.ringPieces(0, locked and "lock" or "track", r / Sprites.SCALE, 7.5, turn or 0, seed or 0)
    Effects.drawPieces("boss_ring", n, x, y, t, locked and 0.9 or 0.7, fx.light.glow, locked and 0.5 or 0.3)
    return true
end
-- The same along an arc from angle a0 to a1 (rad, in the water).
function fx.markerArc(x, y, r, a0, a1, locked, t, seed)
    if not (sprites and sprites:has("boss_ring", "track_n")) then return false end
    local R = r / Sprites.SCALE
    local count = math.max(2, math.floor(math.abs(a1 - a0) * R / 7.5 + 0.5))
    local n = 0
    for k = 0, count do
        local a = a0 + (a1 - a0) * k / count
        n = Effects.piece(n + 1, locked and "lock" or "track", a + math.pi / 2, math.cos(a) * R, math.sin(a) * R,
            Effects.hash(seed or 0, k) * 2)
    end
    Effects.drawPieces("boss_ring", n, x, y, t, locked and 0.9 or 0.7, fx.light.glow, locked and 0.5 or 0.3)
    return true
end

-- Tiles laid along a band from (x0, y0) to (x1, y1), turned to it, scaled
-- across by sy (the boss_lane tiles: 32 art px each).
function fx.bandTiles(anim, x0, y0, x1, y1, sy, t, seed)
    local dx, dy = x1 - x0, y1 - y0
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 or not (sprites and sprites:has("boss_lane", anim)) then return false end
    local ux, uy, a = dx / len, dy / len, math.atan2(dy, dx)
    local step = 32 * Sprites.SCALE
    local n = math.ceil(len / step)
    for i = 0, n - 1 do
        local fr = sprites:frameAt("boss_lane", anim, t + fx.hash01(i * 7 + (seed or 0)) * 0.6)
        fx.bossFx("boss_lane", anim, fr, x0 + ux * i * step, y0 + uy * i * step, a, 1, sy)
    end
    return true
end

function fx.drawBossMarks(b, t)
    if not (b.marks and #b.marks > 0) then return end
    if sprites and sprites:has("boss_mark", "fuse") then
        -- (the art: the fuse by its progress, then the burst played once)
        local M = require("bosskit").T.marks
        for _, m in ipairs(b.marks) do
            local k = m.r / 60
            if not m.live then
                fx.bossFx("boss_mark", "fuse", fx.progressFrame(4, m.t / M.fuse), m.x, m.y, 0, k)
            else
                fx.bossFx("boss_mark", "burst", sprites:frameAt("boss_mark", "burst", m.t - M.fuse), m.x, m.y, 0, k)
            end
        end
        return
    end
    local M = require("bosskit").T.marks
    local G = fx.SHOT_GLOW
    local calm = settings.reducedMotion
    for _, m in ipairs(b.marks) do
        local x, y, r = math.floor(m.x), math.floor(m.y), m.r
        if not m.live then
            local u = math.min(1, m.t / M.fuse)
            love.graphics.setColor(G[1], G[2], G[3], 0.12 + 0.2 * u)
            love.graphics.circle("fill", x, y, r * u, 28)
            love.graphics.setLineWidth(2)
            love.graphics.setColor(G[1], G[2], G[3], 0.55 + 0.45 * u)
            love.graphics.circle("line", x, y, r, 28)
            love.graphics.setLineWidth(1)
        else
            local k = 1 - (m.t - M.fuse) / M.burst
            love.graphics.setColor(G[1], G[2], G[3], 0.55 * k)
            love.graphics.circle("fill", x, y, r, 28)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9 * k)
            local seed = calm and 0 or math.floor(t * 20)
            for a = 1, 7 do
                local h = fx.hash01(a * 13 + seed + math.floor(m.x))
                local ang = h * 2 * math.pi
                local rr = r * (0.4 + 0.6 * fx.hash01(a * 7 + seed))
                love.graphics.line(x, y, math.floor(x + math.cos(ang) * rr), math.floor(y + math.sin(ang) * rr))
            end
        end
    end
end

-- A boss channelling (bosskit.lua): a ring round it, filling as the
-- channel runs, with a pip for each dash bite still needed to break it.
function fx.drawBossChannel(b, t)
    local c = b.channel
    if not c then return end
    local need = require("bosskit").T.channel.bites
    local x, y, w, h = Boss.box(b, b.parts.core)
    local cx, cy, r = x + w / 2, y + h / 2, math.max(w, h) * 0.62
    if sprites and sprites:has("boss_ring", "bite") then
        -- the art: the channel's ember ring, a fang over it a bite to break it
        local n = Effects.ringPieces(0, "channel", r / Sprites.SCALE, 8, t * 0.3, 3)
        Effects.drawPieces("boss_ring", n, cx, cy, t, 0.9, fx.light.glow, 0.5)
        for i = 1, need do
            local a = -math.pi / 2 + (i - (need + 1) / 2) * 0.32
            fx.bossFx("boss_ring", (i <= c.bites) and "bite_done" or "bite", 1, cx + math.cos(a) * (r + 16),
                cy + math.sin(a) * (r + 16), 0, 1)
        end
        return
    end
    love.graphics.setLineWidth(3)
    love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5 + 0.4 * math.sin(t * 9))
    love.graphics.circle("line", cx, cy, r, 40)
    love.graphics.setLineWidth(1)
    for i = 1, need do
        local a = -math.pi / 2 + (i - (need + 1) / 2) * 0.32
        local px, py = cx + math.cos(a) * (r + 14), cy + math.sin(a) * (r + 14)
        local done = i <= c.bites
        local col = done and MINT or IVORY
        love.graphics.setColor(col[1], col[2], col[3], done and 1 or 0.75)
        love.graphics.rectangle(done and "fill" or "line", math.floor(px) - 5, math.floor(py) - 5, 10, 10)
    end
end

-- The jellyfish's marker: where a grab's tips will close (tracking, then
-- locked: the dash's cue).
function fx.drawJellyHazards(b, t)
    local J = fx.JELLY
    local mv = b.move
    -- The curtain: a column of crackling tips, wall to wall, but its gap.
    local z = mv and mv.kind == "curtain" and mv.wall
    if z then
        local W = game and game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        local g0, g1 = z.gapY - z.gap / 2, z.gapY + z.gap / 2
        local seed = settings.reducedMotion and 0 or math.floor(t * 18)
        -- (its crackle is drawn with the tips': fx.drawJellyCrackle)
        if sprites and sprites:has("boss_lane", "curtain") then
            -- the art: the column from each wall to the gap, frayed at it
            local sy = z.thick / 26
            local step = 32 * Sprites.SCALE
            local function column(ya, yb, dir)              -- (dir: +1 down toward the gap from the top)
                local len = math.abs(yb - ya) - 12 * Sprites.SCALE
                if len <= 0 then return end
                local n = math.max(1, math.floor(len / step))
                local a = (dir > 0) and math.pi / 2 or -math.pi / 2
                for k = 0, n - 1 do
                    local fr = sprites:frameAt("boss_lane", "curtain", t + fx.hash01(k * 5 + dir) * 0.4)
                    fx.bossFx("boss_lane", "curtain", fr, z.x, ya + dir * k * step, a, 1, sy)
                end
                fx.bossFx("boss_lane", "curtain_end", sprites:frameAt("boss_lane", "curtain_end", t), z.x,
                    ya + dir * n * step, a, 1, sy)
            end
            column(top, g0, 1)
            column(bottom, g1, -1)
        else
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.22)
            love.graphics.rectangle("fill", z.x - z.thick / 2, top, z.thick, g0 - top)
            love.graphics.rectangle("fill", z.x - z.thick / 2, g1, z.thick, bottom - g1)
        end
        -- the gap's edges: bright ticks
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.9)
        love.graphics.rectangle("fill", z.x - 18, g0 - 3, 36, 3)
        love.graphics.rectangle("fill", z.x - 18, g1, 36, 3)
    end
    -- The stabs' shadows: growing where each will land.
    for _, sh in ipairs((mv and mv.shadows) or {}) do
        if sh.u and sh.x and sprites and sprites:has("boss_shadow", "grow") then
            -- the art: the shadow growing, the lock ring round where it lands
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, sh.u), sh.x, sh.y + 6, 0, 1, 1, 0.6)
            local n = Effects.ringPieces(0, "lock", (10 + 34 * sh.u) / Sprites.SCALE, 7.5, 0, math.floor(sh.x))
            Effects.drawPieces("boss_ring", n, sh.x, sh.y, t, 0.8, fx.light.glow, 0.4)
        elseif sh.u and sh.x then
            love.graphics.setColor(0, 0, 0, 0.25 + 0.3 * sh.u)
            love.graphics.ellipse("fill", sh.x, sh.y + 6, 14 + 30 * sh.u, 6 + 12 * sh.u)
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * sh.u)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", sh.x, sh.y, 10 + 34 * sh.u, 20)
            love.graphics.setLineWidth(1)
        end
    end
    local m = b.marker
    if not m then return end
    local c = m.locked and J.lit or IVORY
    love.graphics.setColor(c[1], c[2], c[3], m.locked and 1 or 0.55)
    love.graphics.setLineWidth(m.locked and 3 or 2)
    if m.kind == "gap" then
        -- the curtain's start and gap, shown through its tell
        local W = game and game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        for y = top, bottom, 24 do
            if y < m.y - m.gap / 2 or y > m.y + m.gap / 2 then love.graphics.line(m.x, y, m.x, y + 12) end
        end
        love.graphics.line(m.x - 24, m.y - m.gap / 2, m.x + 24, m.y - m.gap / 2)
        love.graphics.line(m.x - 24, m.y + m.gap / 2, m.x + 24, m.y + m.gap / 2)
        love.graphics.setLineWidth(1)
        return
    end
    local r = m.r or 52
    love.graphics.setLineWidth(1)
    if fx.markerRing(m.x, m.y, r, m.locked, t, 15, (m.locked or settings.reducedMotion) and 0 or t * 2) then return end
    love.graphics.setLineWidth(m.locked and 3 or 2)
    local n = 16
    for k = 0, n - 1 do
        if m.locked or k % 2 == 0 then
            local a1 = k / n * 2 * math.pi + ((m.locked or settings.reducedMotion) and 0 or t * 2)
            local a2 = a1 + math.pi / n
            love.graphics.line(m.x + math.cos(a1) * r, m.y + math.sin(a1) * r, m.x + math.cos(a2) * r, m.y + math.sin(a2) * r)
        end
    end
    love.graphics.setLineWidth(1)
end

-- The bell (art: boss_jelly_bell): under it a bloom of the beat's hue,
-- swelling on each kick; over the dome a wash of that hue, strobing (and
-- building as the overcharge tells); its glow layer haloed a pixel round in
-- the opposite hue; its core a bloom of its own, amber and burning while
-- open.
function fx.drawJellyBellArt(b, t, lightOnly)
    local Jelly = require("jelly")
    local name = "boss_jelly_bell"
    local m = b.move
    local anim = "idle"
    if m and m.kind == "jet" then anim = (m.stage == "tell") and "squeeze" or (m.stage == "go") and "jet" or "recoil"
    elseif (b.charge or 0) > 0 and not b.live then anim = "squeeze"
    elseif b.parts.bell.hp < b.parts.bell.max * 0.5 then anim = "damaged" end
    if not sprites:has(name, anim) then anim = "idle" end
    local frame = sprites:frameAt(name, anim, t)
    local L, k = fx.light, fx.strobeK()
    local open = Jelly.isOpen(b)
    local B = Jelly.T.bell
    local tex = fx.glowTex()
    local hue = L.hue + t * 0.05
    local c1, c2 = fx.jellyTint[1], fx.jellyTint[2]
    c1[1], c1[2], c1[3] = fx.rainbow(hue)
    c2[1], c2[2], c2[3] = fx.rainbow(hue + 0.5)
    local charge = b.charge or 0
    love.graphics.setBlendMode("add")
    local sw = B.w * b.S * (1.1 + 0.25 * L.beat * k) / 32 * 0.6
    local sh = B.h * b.S * (1.1 + 0.25 * L.beat * k) / 32 * 0.6
    love.graphics.setColor(c1[1], c1[2], c1[3], math.min(1, 0.22 + 0.3 * L.beat * k + 0.3 * charge))
    love.graphics.draw(tex, b.cx, b.cy, 0, sw, sh, 16, 16)
    if not lightOnly then
        love.graphics.setBlendMode("alpha")
        sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k, 1)
        love.graphics.setBlendMode("add")
    end
    -- (in the dark the wash is the dome's own light: stronger, so its body shows)
    sprites.tint = c1
    sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k,
        math.min(1, (lightOnly and 0.3 or 0.1) + 0.3 * L.beat * k + 0.4 * charge))
    if sprites:has(name, anim .. "_glow") then
        local px = Sprites.SCALE * b.k
        sprites.tint = c2
        for _, o in ipairs(fx.HALO4) do
            sprites:drawScaled(name, anim .. "_glow", frame, b.cx + o[1] * px, b.cy + o[2] * px, 0, b.k, 0.45 * L.glow)
        end
        sprites.tint = nil
        sprites:drawScaled(name, anim .. "_glow", frame, b.cx, b.cy, 0, b.k, math.min(1, L.glow * (open and 1.5 or 1.15)))
    end
    sprites.tint = nil
    local cx, cy = Jelly.socket(b, "core")
    local cc = open and fx.JELLY.core or c1
    love.graphics.setColor(cc[1], cc[2], cc[3], open and (0.6 + 0.4 * math.sin(t * 12)) or math.min(1, 0.35 + 0.4 * L.beat * k))
    local cs = (open and 2.4 or (1.4 + 0.5 * L.beat * k)) * b.k
    love.graphics.draw(tex, cx, cy, 0, cs, cs, 16, 16)
    love.graphics.setBlendMode("alpha")
    if b.parts.bell.flash and not lightOnly then
        sprites.tint = IVORY
        sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k, 0.6)
        sprites.tint = nil
    end
end

-- The boss (art/STYLE.md, "Bosses (part-based)"): every part's frame at the
-- shared origin, back to front, mirrored parts flipped about the centre
-- column. ox, oy and alpha draw its shadow instead.
function fx.drawBoss(state, ox, oy, alpha)
    local b = state.boss
    if b and b.rig then
        local rig = b.def.rig
        return ((rig == "eel" and fx.drawEel) or (rig == "squid" and fx.drawSquid) or fx.drawJelly)(state, ox, oy, alpha)
    end
    if not (b and sprites and sprites.entities[b.def.art]) then return end
    local name, t = b.def.art, now()
    local shadow = ox ~= nil
    if not shadow and b.lane then fx.drawBossLane(b, t) end
    if not shadow then
        -- Its beat aura, behind it (music-synced light).
        love.graphics.setBlendMode(ui.splitBlend())
        fx.drawAura(b.cx, b.cy, b.def.frameW * b.S * 0.7)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.push()
    love.graphics.translate(b.cx + (ox or 0), b.cy + (oy or 0))
    love.graphics.scale(b.k, b.k)
    local poseAnim, poseFrame = fx.bossAnims, fx.bossFrames
    for slot, id in ipairs(b.def.draw) do
        local part = b.parts[id]
        local anim, frame = fx.bossPose(b, part, t, slot)
        poseAnim[slot], poseFrame[slot] = anim or false, frame
        if anim then
            sprites:draw(name, anim, frame, 0, 0, part.flip, alpha or 1)
            if not shadow and part.flash then
                love.graphics.setBlendMode("add")
                sprites.tint = IVORY
                sprites:draw(name, anim, frame, 0, 0, part.flip, 0.85)
                sprites.tint = nil
                love.graphics.setBlendMode("alpha")
            elseif not shadow and part.venom then
                -- Poisoned (the Glass Medusa): an acid wash, deeper per stack.
                love.graphics.setBlendMode("add")
                sprites.tint = fx.ACID
                sprites:draw(name, anim, frame, 0, 0, part.flip, 0.12 + 0.07 * (part.venomStacks or 1))
                sprites.tint = nil
                love.graphics.setBlendMode("alpha")
            end
        end
    end
    if not shadow then
        -- The emissive layer (each part's X_glow): every halo, then every
        -- glow, so each texture's draws stay consecutive; added.
        local anims = sprites.entities[name].anims
        love.graphics.setBlendMode("add")
        for pass = 1, 2 do
            for slot, id in ipairs(b.def.draw) do
                local anim = poseAnim[slot]
                local glow = anim and anims[anim].glow
                if glow then
                    local flip = b.parts[id].flip
                    if pass == 1 then
                        sprites.tint = fx.lightTint(b.cx)
                        sprites:drawHalo(name, glow, poseFrame[slot], 0, 0, flip, fx.light.halo)
                        sprites.tint = nil
                    else
                        sprites:draw(name, glow, poseFrame[slot], 0, 0, flip, fx.light.glow)
                    end
                end
            end
        end
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.pop()
    if shadow then return end
    love.graphics.setBlendMode("add")
    for _, part in ipairs(b.list) do
        local px, py, pw, ph = Boss.box(b, part)
        local x, y = px + pw / 2, py + ph / 2
        if part.tell and not part.dead then
            -- The tell: light gathering into the part, a ring closing on it.
            local tell = (part.attack and part.attack.tell) or 0.6
            local k = math.min(1, part.tellT / tell)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 * k)
            love.graphics.circle("fill", x, y, 10 + 14 * k, 20)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.6 * k)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", x, y, 18 + 50 * (1 - k), 28)
            love.graphics.setLineWidth(1)
        elseif part.core and b.entering <= 0 and Boss.shielded(b, part) then
            -- The core is out of reach while a guard lives: a faint shimmer.
            local wob = settings.reducedMotion and 0 or 0.06 * math.sin(t * 5)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.14 + wob)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", x, y, math.max(pw, ph) * 0.62, 32)
            love.graphics.setLineWidth(1)
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- Boss break-up (playtest 2026-11-29: "the boss would literally break apart
-- into different chunks"). A breaking part's art is cut into chunks of about
-- 7 art px, each a piece of its frame and of its glow, flung outward from
-- the boss's centre to tumble and sink. They hang through the freeze frame.
fx.chunks, fx.chunkMasks = {}, {}
fx.BOSS_PANEL_DELAY = 1.2         -- s the wave-clear panel waits after a boss falls

-- The share (0..1) of an art rect on a sheet that is opaque.
function fx.opaqueShare(e, x, y, w, h)
    local d = fx.chunkMasks[e.file]
    if d == nil then
        local ok, img = pcall(love.image.newImageData, e.file)
        d = ok and img or false
        fx.chunkMasks[e.file] = d
    end
    if not d then return 1 end
    local n = 0
    for j = y, y + h - 1 do
        for i = x, x + w - 1 do
            local _, _, _, a = d:getPixel(i, j)
            if a > 0.1 then n = n + 1 end
        end
    end
    return n / math.max(1, w * h)
end

function fx.breakPart(b, part, power)
    local name = b and b.def.art
    if not (sprites and part and sprites.entities[name]) then return end
    local e = sprites.entities[name]
    local anim = part.art .. "_damaged"
    if not sprites:has(name, anim) then anim = part.art .. "_idle" end
    if not sprites:has(name, anim) then return end
    local a = e.anims[anim]
    local qx, qy = a.quads[1]:getViewport()
    local glow = a.glow and e.anims[a.glow]
    local gx, gy = 0, 0
    if glow then gx, gy = glow.quads[1]:getViewport() end
    local iw, ih = e.image:getDimensions()
    local bx = part.flip and (e.w - part.bx - part.bw) or part.bx    -- a mirror part's art is its twin's
    local S = Sprites.SCALE * (b.k or 1)
    local cols = math.max(1, math.floor(part.bw / 7 + 0.5))
    local rows = math.max(1, math.floor(part.bh / 7 + 0.5))
    for i = 0, cols - 1 do
        for j = 0, rows - 1 do
            local sx = math.floor(bx + i * part.bw / cols)
            local sy = math.floor(part.by + j * part.bh / rows)
            local sw = math.floor(bx + (i + 1) * part.bw / cols) - sx
            local sh = math.floor(part.by + (j + 1) * part.bh / rows) - sy
            if sw > 0 and sh > 0 and fx.opaqueShare(e, qx + sx, qy + sy, sw, sh) > 0.15 then
                local mid = sx + sw / 2
                local x = part.flip and (b.cx + (e.ax - mid) * S) or (b.cx + (mid - e.ax) * S)
                local y = b.cy + (sy + sh / 2 - e.ay) * S
                local ang = math.atan2(y - b.cy, x - b.cx) + (love.math.random() - 0.5) * 0.9
                local v = (130 + love.math.random() * 230) * power
                fx.chunks[#fx.chunks + 1] = {
                    image = e.image, quad = love.graphics.newQuad(qx + sx, qy + sy, sw, sh, iw, ih),
                    glow = glow and love.graphics.newQuad(gx + sx, gy + sy, sw, sh, iw, ih),
                    x = x, y = y, vx = math.cos(ang) * v, vy = math.sin(ang) * v - 60 * power,
                    rot = 0, spin = (love.math.random() * 2 - 1) * 7, S = S, flip = part.flip,
                    ox = sw / 2, oy = sh / 2, t = 0, life = 1.5 + love.math.random() * 0.9,
                    hue = love.math.random(),
                }
            end
        end
    end
end

function fx.updateChunks(dt)
    if fx.hitstop > 0 then return end
    local list = fx.chunks
    for i = #list, 1, -1 do
        local c = list[i]
        c.t = c.t + dt
        if c.t >= c.life or (c.corpse and fx.eatChunk(c)) then
            table.remove(list, i)
        elseif c.corpse then
            -- A piece of the dead creature drifts, slowing, sinking a little.
            local drag = math.min(1, dt * 2.4)
            c.vx = c.vx * (1 - drag)
            c.vy = c.vy * (1 - drag) + 40 * dt
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            c.rot = c.rot + c.spin * dt
            c.spin = c.spin * (1 - math.min(1, dt * 1.5))
        else
            local drag = math.min(1, dt * 1.3)
            c.vx = c.vx * (1 - drag)
            c.vy = c.vy * (1 - drag) + 170 * dt                -- sinking through the water
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            c.rot = c.rot + c.spin * dt
            if not settings.reducedMotion and love.math.random() < dt * 14 then
                Effects.spawn(c.x, c.y, 1, { fx.rainbow(c.hue + c.t * 0.5) }, 40, 2, 30)   -- shed glowing motes
            end
        end
    end
end

-- The dead creature breaks apart (the user's idea, 2026-11-29): its body,
-- with its glow, cut into chunks of about 4 art px that burst gently apart
-- and hang in the water for the swarm (Game.stepFeeding) to eat.
function fx.shatterCreature(state, x, y)
    if not (sprites and state) then return end
    local name = playerArt(state)
    local e = sprites.entities[name]
    local a = e and e.anims.idle
    if not a then return end
    local qx, qy = a.quads[1]:getViewport()
    local glow = a.glow and e.anims[a.glow]
    local gx, gy = 0, 0
    if glow then gx, gy = glow.quads[1]:getViewport() end
    local iw, ih = e.image:getDimensions()
    local S, cell = Sprites.SCALE * Clarity.growK(fx.viewScale), 4     -- (as big as it had grown)
    for sx = 0, e.w - 1, cell do
        for sy = 0, e.h - 1, cell do
            local sw, sh = math.min(cell, e.w - sx), math.min(cell, e.h - sy)
            if fx.opaqueShare(e, qx + sx, qy + sy, sw, sh) > 0.2 then
                local cx = x + (sx + sw / 2 - e.ax) * S
                local cy = y + (sy + sh / 2 - e.ay) * S
                local ang = math.atan2(cy - y, cx - x) + (love.math.random() - 0.5) * 1.2
                local v = 40 + love.math.random() * 110
                fx.chunks[#fx.chunks + 1] = {
                    image = e.image, quad = love.graphics.newQuad(qx + sx, qy + sy, sw, sh, iw, ih),
                    glow = glow and love.graphics.newQuad(gx + sx, gy + sy, sw, sh, iw, ih),
                    x = cx, y = cy, vx = math.cos(ang) * v, vy = math.sin(ang) * v,
                    rot = 0, spin = (love.math.random() * 2 - 1) * 4, S = S, flip = false,
                    ox = sw / 2, oy = sh / 2, t = 0, life = 3.4 + love.math.random() * 0.8,
                    hue = love.math.random(), corpse = true,
                }
            end
        end
    end
end

-- A feeding fish within reach of a corpse chunk eats it: a puff of blood and
-- a crunch (the crunches thinned so a frenzy does not roar). True if eaten.
function fx.eatChunk(c)
    if not game then return false end
    for _, a in ipairs(game.aliens) do
        if a.state == "feeding" then
            local dx, dy = a.cx - c.x, a.cy - c.y
            if dx * dx + dy * dy < 24 * 24 then
                Effects.gore(c.x, c.y, 0.45)
                if now() - (fx.lastChomp or -1) > 0.06 then
                    Sound.play("kill", 0.85 + love.math.random() * 0.4)
                    fx.lastChomp = now()
                end
                return true
            end
        end
    end
    return false
end

-- Each chunk, then (added) its glow and, as it breaks off, a white-hot flash.
function fx.drawChunks()
    local list = fx.chunks
    if #list == 0 then return end
    for _, c in ipairs(list) do
        love.graphics.setColor(1, 1, 1, math.min(1, (c.life - c.t) / 0.5))
        love.graphics.draw(c.image, c.quad, c.x, c.y, c.rot, c.flip and -c.S or c.S, c.S, c.ox, c.oy)
    end
    love.graphics.setBlendMode(ui.splitBlend())
    for _, c in ipairs(list) do
        local fade = math.min(1, (c.life - c.t) / 0.5)
        local sx = c.flip and -c.S or c.S
        if c.glow then
            love.graphics.setColor(1, 1, 1, 0.95 * fade)
            love.graphics.draw(c.image, c.glow, c.x, c.y, c.rot, sx, c.S, c.ox, c.oy)
        end
        if c.t < 0.18 then
            love.graphics.setColor(1, 1, 1, 0.9 * (1 - c.t / 0.18))
            love.graphics.draw(c.image, c.quad, c.x, c.y, c.rot, sx, c.S, c.ox, c.oy)
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- A champion's name and health under the HUD bar (champions.lua), where a
-- boss's bar goes (there is never both).
function fx.drawChampionBar(state)
    local e = state.championAt
    if not e or e.dead or state.boss or state.mode ~= "playing" or e.state == "queued" then return end
    local w = math.min(360, VIEW_W - 200)
    local x = math.floor((VIEW_W - w) / 2)
    local y = math.floor(HUD_H * settings.hudScale) + 34     -- (the bar's middle: it stands 21 tall)
    ui.bar(math.max(0, e.hp / math.max(1e-9, e.maxHp)), x, y, w, "fill_meat", 0)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf(Champions.DEFS[e.champion].name, x, y - 26, w, "center")   -- (clear above the bar)
end

-- The boss's name and health under the HUD bar (screen space).
function fx.drawBossBar(state)
    local b = state.boss
    if not b then return end
    local w = math.min(420, VIEW_W - 160)
    local x = math.floor((VIEW_W - w) / 2)
    local y = math.floor(HUD_H * settings.hudScale) + 22
    local fill = Boss.healthFraction(b)
    local arrive = 1 - b.entering / Boss.ENTER_TIME
    fx.bossFlash = math.max(0, (fx.bossFlash or 0) - 0.08)
    ui.bar(fill * arrive, x, y, w, "fill_meat", fx.bossFlash)
    -- Its armor (bosskit.lua), a steel strip under the health: it regrows
    -- after a second unhit; in an opening hits pass it by (mint, "OPEN").
    if b.armorMax and b.armorMax > 0 then
        local ay = y + 14
        local open = (b.open or 0) > 0
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7)
        love.graphics.rectangle("fill", x - 1, ay - 1, w + 2, 6)
        local c = open and MINT or IVORY
        love.graphics.setColor(c[1], c[2], c[3], open and (0.55 + 0.35 * math.sin(now() * 10)) or 0.85)
        love.graphics.rectangle("fill", x, ay, math.floor(w * math.max(0, b.armor or 0) / b.armorMax * arrive), 4)
        if open then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
            love.graphics.printf("OPEN", x, ay + 6, w, "center")
        elseif (b.enraged or 0) > 0 then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.7 + 0.3 * math.sin(now() * 12))
            love.graphics.printf("ENRAGED", x, ay + 6, w, "center")
        end
    end
end

-- The Deepshell's stored shells: three amber pips over its head, just above
-- the dash bar (filled when loaded).
function fx.drawShellPips(state)
    local p = state.player
    if not (state.absorbs and p and p.w) then return end
    local S = Sprites.SCALE
    local above = ((fx.rig and fx.rig.headDist) or p.h / 2) * fx.growK
    local y = math.floor(p.y + p.h / 2 - above - 8 * S + 0.5)
    local n = (state.stats and state.stats.shellMax) or Game.SHELL_MAX   -- Deep Store adds
    local x0 = math.floor(p.x + p.w / 2 - (n * 2 * S + (n - 1) * S) / 2 + 0.5)
    for i = 1, n do
        local x = x0 + (i - 1) * 3 * S
        local loaded = i <= (state.shellCharges or 0)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.5)
        love.graphics.rectangle("fill", x - 1, y - 1, 2 * S + 2, 2 * S + 2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], loaded and 1 or 0.25)
        love.graphics.rectangle("fill", x, y, 2 * S, 2 * S)
    end
end

function fx.drawDashBar(state)
    local a, pop = fx.dashBarA, fx.dashBarPop
    local p = state.player
    if (a < 0.02 and pop <= 0) or not (p and p.w and state.stats) then return end
    local S = Sprites.SCALE
    local w, h = 12 * S, S
    local above = ((fx.rig and fx.rig.headDist) or p.h / 2) * fx.growK      -- (over the grown head)
    local x = math.floor(p.x + p.w / 2 - w / 2 + 0.5)
    local y = math.floor(p.y + p.h / 2 - above - 4 * S + 0.5)
    local total = math.max(1e-6, state.stats.dashCooldown or 1)
    -- One segment per charge: the charges held are full; the spent ones
    -- fill together (one timer, which every dash restarts: game.lua
    -- Game.spendDash).
    local n = math.max(1, state.stats.dashCharges or 1)
    local have = state.dashCharges or 0
    local regen = {}
    for i, s in ipairs(state.dashRegen or {}) do regen[i] = s end
    table.sort(regen)
    local gap = (n > 1) and S or 0
    local segW = (w - gap * (n - 1)) / n
    -- A dark edge and a pale trough keep the empty part visible on any water.
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.5 * a)
    love.graphics.rectangle("fill", x - 2, y - 2, w + 4, h + 4)
    for k = 1, n do
        local sx = math.floor(x + (k - 1) * (segW + gap))
        local fill = (k <= have) and 1 or math.max(0, math.min(1, 1 - (regen[k - have] or total) / total))
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.22 * a)
        love.graphics.rectangle("fill", sx, y, math.floor(segW), h)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.9 * a)
        love.graphics.rectangle("fill", sx, y, math.floor(segW * fill), h)
    end
    if pop > 0 then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.85 * pop)
        love.graphics.rectangle("fill", x, y, w, h)
    end
end

-- The creature's swimming rig: its sprite bent along a spine (swim.lua;
-- research/swim-animation.md). The creature faces wherever it is actually
-- going, all the way round, and turns fast (the user: tight turns, no
-- resistance); its globs still fly straight up the screen. The body follows
-- as a chain and whips through turns, a travelling wave runs down it, a dash
-- kicks a C-start bend, and at rest it settles back to facing up.
fx.RIGS = {
    interceptor = { joints = 6, bend = 0.5, kind = "fish" },    -- Spitfin
    hornet      = { joints = 6, bend = 0.5, kind = "fish" },    -- Glass Medusa
    bulwark     = { joints = 5, bend = 0.45, kind = "fish" },   -- Deepshell
    lancer      = { joints = 9, bend = 0.4, kind = "eel" },     -- the Tiger's stand-in (and the Moray's)
    tiger_shark = { joints = 7, bend = 0.45, kind = "fish" },   -- Tiger: a shark's tail-driven swim
    moray       = { joints = 10, bend = 0.4, kind = "eel" },    -- Moray (until its art: lancer)
    anglerfish  = { joints = 6, bend = 0.5, kind = "fish" },    -- Anglerfish (until its art: interceptor)
}
-- The body shows the build (Phase 5; the systems review 4.10, the owner's
-- picks): the creature's own light turns toward its leading family's colour,
-- more as that family grows (FAMILY_GLOW: its share at 2, 4 and 6 gems); a
-- tie keeps the leader it had. A draw-time recolour of its hand-drawn glow,
-- as the card variants' looks are, not new pixels. (Rank 6's patterns wait
-- for their art.)
fx.FAMILY_GLOW = { [2] = 0.3, [4] = 0.58, [6] = 0.85 }
fx.FAMILY_GLOW_SHADER = [[
extern vec3 fam;
extern number k;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 p = Texel(tex, tc);
    float l = max(p.r, max(p.g, p.b));
    vec3 lit = fam * min(1.0, l * 1.15);
    return vec4(mix(p.rgb, lit, k), p.a) * color;
}
]]
fx.glowK, fx.glowCol = 0, { 1, 1, 1 }
-- A family's light on the creature, where its colour (ui.TAG_COLOR) would
-- vanish into the body's own: Acid's is the creatures' mint (the owner,
-- 2026-12-03: its patterns read softest of the seven).
fx.GLOW_COLOR = { ACID = { 0.80, 1.0, 0.16 } }        -- chartreuse (lime drifted to Spore, yellow to Light)
fx.GLOW_ACID = fx.GLOW_COLOR.ACID
function fx.glowColor(fam) return fx.GLOW_COLOR[fam] or ui.TAG_COLOR[fam] or IVORY end
-- The shader for the creature's light now, or nil (no family leads yet);
-- its share and colour ease toward the leader's.
function fx.familyGlow(state)
    local counts = state.ranks or {}
    local lead = fx.glowFam
    local n = (lead and counts[lead]) or 0
    for _, fam in ipairs(Families.ORDER) do
        if (counts[fam] or 0) > n then lead, n = fam, counts[fam] end
    end
    if n < 2 then lead = nil end
    fx.glowFam = lead
    local F = fx.FAMILY_GLOW
    local want = lead and ((n >= 6 and F[6]) or (n >= 4 and F[4]) or F[2]) or 0
    local dt = math.min(0.1, love.timer.getDelta())
    fx.glowK = fx.glowK + (want - fx.glowK) * math.min(1, dt * 3)
    if lead then
        local c = fx.glowColor(lead)
        for i = 1, 3 do fx.glowCol[i] = fx.glowCol[i] + (c[i] - fx.glowCol[i]) * math.min(1, dt * 3) end
    end
    if fx.glowK < 0.01 then return nil end
    local sh = ui.shader("familyGlow", fx.FAMILY_GLOW_SHADER)
    if not sh then return nil end
    sh:send("fam", fx.glowCol)
    sh:send("k", fx.glowK)
    return sh
end

-- Rank 6 changes the glow's pattern (the body shows the build; research/
-- systems-review.md 4.10, Phase 5): the leading family at rank 6 draws the
-- creature's glow as its own pattern (the owner's pick, 2026-12-03: one for
-- each family), rows <anim>_<family> hand-drawn on the creature's own sheet
-- (idle_venom, bank_left_ink, ...), tinted to the family by the same shader.
-- Each pattern stands in for the plain glow where it is drawn.
function fx.glowPattern(state, art, anim)
    local lead = fx.glowFam
    if not lead or ((state.ranks or {})[lead] or 0) < 6 then return nil end
    local name = anim .. "_" .. lead:lower()
    local e = sprites.entities[art]
    return (e and e.anims[name]) and name or nil
end

-- More than one family at rank 6 (the owner, 2026-12-03: "When more than
-- one family set is complete, I want the glowing effects to overlap"): each
-- complete family's pattern, in its own colour, added over the others in
-- Families order (where they cross, brighter); one newly complete fades in
-- (GLOW_FADE s). One alone keeps the leader's eased tint (fx.familyGlow).
-- Returns { { fam, row, a } } for those whose rows this art has.
fx.glowFade, fx.GLOW_FADE = {}, 0.5
function fx.glowPatterns(state, art, anim)
    local out, e = {}, sprites.entities[art]
    if not e then return out end
    local dt = math.min(0.1, love.timer.getDelta())
    for _, fam in ipairs(Families.ORDER) do
        local name = anim .. "_" .. fam:lower()
        local done = ((state.ranks or {})[fam] or 0) >= 6 and e.anims[name] ~= nil
        local f = done and math.min(1, (fx.glowFade[fam] or 0) + dt / fx.GLOW_FADE) or 0
        if settings.reducedMotion and done then f = 1 end
        fx.glowFade[fam] = f
        if done then out[#out + 1] = { fam = fam, row = name, a = f } end
    end
    return out
end

fx.UP = -math.pi / 2
fx.TURN_RATE = 22        -- rad/s toward the way it is moving: an about-face in ~0.14 s
fx.SETTLE_RATE = 7       -- rad/s back to facing up, once it has rested SETTLE_AFTER s
fx.SETTLE_AFTER = 0.35

-- The rig for an art name (rebuilt when the creature changes or molts into
-- a new form), or nil. A form (<art>_adult, <art>_leviathan) bends on its
-- base creature's spine and, where its own sockets are missing, borrows the
-- base's (a form keeps the base's frame, pivot and pose).
function fx.rigFor(art, cx, cy)
    local base = art:match("^(.-)_adult$") or art:match("^(.-)_leviathan$")
    local spec = fx.RIGS[art] or (base and fx.RIGS[base])
    if not (spec and sprites and sprites.entities[art]) then return nil end
    local rig = fx.rig
    if rig and rig.art == art then return rig end
    local e = sprites.entities[art]
    local s = Sprites.SCALE
    rig = { art = art, base = base, spec = spec, heading = fx.UP, kick = 0, kickSide = 1, gain = 0.6, cx = cx, cy = cy,
        headDist = e.ay * s,
        chain = Swim.new(spec.joints, e.h * s / (spec.joints - 1), spec.bend, cx, cy - e.ay * s, fx.UP),
        mesh = love.graphics.newMesh(spec.joints * 2, "strip", "stream") }
    rig.mesh:setTexture(e.image)
    -- The glowing creatures' light (<anim>_glow) and its baked halo bend on
    -- the same spine as the body, so the light stays on its organs.
    if e.anims.idle and e.anims.idle.glow then
        rig.glowMesh = love.graphics.newMesh(spec.joints * 2, "strip", "stream")
        rig.glowMesh:setTexture(e.image)
        if e.halo then
            rig.haloMesh = love.graphics.newMesh(spec.joints * 2, "strip", "stream")
            rig.haloMesh:setTexture(e.halo)
        end
    end
    fx.rig = rig
    return rig
end

-- Steer and step the rig for the creature at (cx, cy) with swim state st.
function fx.stepRig(rig, st, cx, cy, dt)
    local c = rig.chain
    local dx, dy = cx - rig.cx, cy - rig.cy
    rig.cx, rig.cy = cx, cy
    local jump = math.abs(dx) > 80 or math.abs(dy) > 80
    -- This frame's movement, not a smoothed velocity: the facing answers the
    -- controls at once.
    local speed = jump and 0 or math.sqrt(dx * dx + dy * dy) / dt
    rig.speed = speed
    local desired, rate = rig.heading, 0
    if speed > 30 then
        desired, rate = math.atan2(dy, dx), fx.TURN_RATE
        rig.idle = 0
    else
        rig.idle = (rig.idle or 0) + dt
        if rig.idle > fx.SETTLE_AFTER then desired, rate = fx.UP, fx.SETTLE_RATE end
    end
    if rig.kick > 0 then
        -- C-start: the head swings past the new course to one side, bending
        -- the body into a C, then lets go.
        desired = desired + rig.kickSide * 0.7 * math.sin(math.pi * (1 - rig.kick))
        rate = fx.TURN_RATE
        rig.kick = math.max(0, rig.kick - dt / 0.22)
    end
    rig.heading = Swim.turnToward(rig.heading, desired, rate * dt)
    local hx = cx + math.cos(rig.heading) * rig.headDist
    local hy = cy + math.sin(rig.heading) * rig.headDist
    if jump then
        -- A jump (a molt moving everything), not swimming: start straight.
        rig.chain = Swim.new(c.n, c.link, c.maxBend, hx, hy, rig.heading)
        c = rig.chain
    end
    -- The body moves with the creature (the tail trailing a little); only
    -- the head's turning drags the chain into curves. A dash kick bends
    -- freely (the C-start); otherwise the body firms back up quickly.
    Swim.translate(c, dx, dy, 0.1)
    Swim.resolve(c, hx, hy, rig.heading, dt, (rig.kick > 0) and 2 or 12)
    -- (In the shop it swims up in place, as if at fx.inPlace px/s.)
    local feel = math.max(speed, fx.inPlace or 0)
    local effort = math.min(1, feel / 340)
    local lv = settings.reducedMotion and 0 or fx.levelGlow       -- a level-up ripples the body
    rig.gain = 0.55 + 0.45 * effort + ((rig.kick > 0) and 0.4 or 0) + 1.1 * lv
    Swim.advance(c, dt, 1.3 + 3.2 * math.min(1, feel / 520) + 5 * lv)
end

-- A point of the creature's art (pixel centre col, row, unflipped) on the
-- bent body: screen x, y and the body's rotation there.
function fx.rigPoint(rig, col, row, flip)
    local e = sprites.entities[rig.art]
    local c = rig.chain
    local n = c.n
    local tt = math.max(0, math.min(n - 1, row / e.h * (n - 1)))
    local i = math.min(n - 1, math.floor(tt)) + 1
    local f = tt - (i - 1)
    local a = c.ang[i] + Swim.wrap(c.ang[i + 1] - c.ang[i]) * f
    local len = (n - 1) * c.link
    local kind = rig.spec.kind
    local off = Swim.offset(c, i, kind, len, rig.gain) * (1 - f) + Swim.offset(c, i + 1, kind, len, rig.gain) * f
    local nx, ny = -math.sin(a), math.cos(a)
    local lat = (col - e.ax) * Sprites.SCALE
    if flip then lat = -lat end
    local x = c.x[i] + (c.x[i + 1] - c.x[i]) * f + nx * (off + lat)
    local y = c.y[i] + (c.y[i + 1] - c.y[i]) * f + ny * (off + lat)
    return x, y, a - fx.UP
end

-- A level-up lights the creature from inside: a band of light runs from the
-- head down to the tail over its own pixels (the paler organs brightest),
-- with a soft glow round it, both fading with fx.levelGlow.
fx.BODY_LIGHT_SHADER = [[
extern number head;
extern number span;
extern number front;
extern number power;
extern vec3 tint;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 px = Texel(tex, tc);
    float along = (tc.y - head) / span;
    float band = exp(-pow((along - front) / 0.18, 2.0));
    float lum = dot(px.rgb, vec3(0.3, 0.59, 0.11));
    float a = px.a * power * (band * (0.6 + lum) + 0.18);
    return vec4(tint * a, a) * color;
}
]]

function fx.drawBodyLight(rig, art, anim, frame, mx, my)
    local g = fx.levelGlow
    local k = 1 - g                                       -- 0 at the level-up, 1 when done
    if fx.bodyLight == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.BODY_LIGHT_SHADER)
        fx.bodyLight = ok and sh or false
    end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(0.31, 0.85, 1, 0.22 * g)       -- glow #4FD8FF round the body
    love.graphics.circle("fill", mx, my, 30 + 18 * k, 28)
    if fx.bodyLight then
        local e = sprites.entities[art]
        local _, qy, _, qh = (e.anims[anim].quads[frame] or e.anims[anim].quads[1]):getViewport()
        local ih = e.image:getHeight()
        local sh = fx.bodyLight
        sh:send("head", qy / ih)
        sh:send("span", qh / ih)
        sh:send("front", -0.2 + 1.5 * k)
        sh:send("power", math.min(1, g * 1.6))
        sh:send("tint", { 0.45, 0.95, 0.85 })             -- between glow cyan and mint
        love.graphics.setShader(sh)
        love.graphics.setBlendMode("add", "premultiplied")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(rig.mesh)
        love.graphics.setShader()
    end
    love.graphics.setBlendMode("alpha")
end

-- The feast stream: under the growth bar, each dash bite's "+N MEAT  X4
-- FEAST" slides in at the top with a bling, the newer ones pushing the older
-- down, and fades after FEAST_TIME. The tag strobes through a rainbow (held
-- still with reduced motion). Bites within FEAST_MERGE s add up.
fx.feastStream = {}
fx.FEAST_TIME, fx.FEAST_MERGE, fx.FEAST_MAX = 1.8, 0.3, 4

function fx.addFeast(meat)
    local top = fx.feastStream[1]
    if top and now() - top.t0 < fx.FEAST_MERGE then
        top.n, top.t0 = top.n + meat, now()
    else
        table.insert(fx.feastStream, 1, { n = meat, t0 = now() })
        fx.feastStream[fx.FEAST_MAX + 1] = nil
    end
    Sound.play("feast")
end

-- A colour round the hue wheel (h in 0..1), bright and a little pale.
function fx.rainbow(h)
    h = (h % 1) * 6
    local i, f = math.floor(h), h % 1
    local r, g, b
    if i == 0 then r, g, b = 1, f, 0
    elseif i == 1 then r, g, b = 1 - f, 1, 0
    elseif i == 2 then r, g, b = 0, 1, f
    elseif i == 3 then r, g, b = 0, 1 - f, 1
    elseif i == 4 then r, g, b = f, 0, 1
    else r, g, b = 1, 0, 1 - f end
    return 0.35 + 0.65 * r, 0.35 + 0.65 * g, 0.35 + 0.65 * b
end

-- Drawn inside the HUD's transform, from (x, y) down.
function fx.drawFeastStream(x, y)
    local list = fx.feastStream
    for i = #list, 1, -1 do
        if now() - list[i].t0 > fx.FEAST_TIME then table.remove(list, i) end
    end
    if #list == 0 then return end
    local motion = not settings.reducedMotion
    local t = now()
    local rowH = fonts.hud:getHeight() + 4
    local tag = "X" .. Game.BITE_XP .. " FEAST"
    for i, e in ipairs(list) do
        local age = t - e.t0
        local a = (age < fx.FEAST_TIME - 0.45) and 1 or math.max(0, (fx.FEAST_TIME - age) / 0.45)
        local slide = motion and math.max(0, 1 - age / 0.12) or 0
        local pop = motion and (1 + 0.35 * math.max(0, 1 - age / 0.15)) or 1
        local ex = x - 40 * slide
        local ey = y + (i - 1) * rowH
        love.graphics.push()
        love.graphics.translate(math.floor(ex + 0.5), math.floor(ey + 0.5))
        love.graphics.scale(pop, pop)
        -- "+N MEAT" in amber on a shadow.
        love.graphics.setFont(fonts.hud)
        local text = "+" .. e.n .. " MEAT"
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.8 * a)
        love.graphics.print(text, 2, 2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], a)
        love.graphics.print(text, 0, 0)
        -- The tag, each letter its own colour, strobing round the wheel.
        love.graphics.setFont(fonts.small)
        local tx = fonts.hud:getWidth(text) + 10
        local ty = math.floor((fonts.hud:getHeight() - fonts.small:getHeight()) / 2) + (fonts.pixel and 3 or 0)
        for k = 1, #tag do
            local ch = tag:sub(k, k)
            local r, g, b = fx.rainbow((motion and t * 2.5 or 0) + k * 0.09 + i * 0.3)
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.8 * a)
            love.graphics.print(ch, tx + 2, ty + 2)
            love.graphics.setColor(r, g, b, a)
            love.graphics.print(ch, tx, ty)
            tx = tx + fonts.small:getWidth(ch)
        end
        love.graphics.pop()
    end
end

-- "+1 LVL" where the level came: it pops, glows, drifts up and fades (in
-- screen pixels, so it stays crisp under the depth camera).
function fx.drawLevelTexts(state)
    if #fx.levelTexts == 0 then return end
    local motion = not settings.reducedMotion
    love.graphics.setFont(fonts.hud)
    local fh = fonts.hud:getHeight()
    for _, L in ipairs(fx.levelTexts) do
        local k = (now() - L.t0) / fx.LEVEL_TEXT_TIME
        local sx, sy = fx.toScreen(state, L.wx, L.wy)
        local ease = 1 - (1 - k) ^ 2
        local x = sx + (motion and 8 * math.sin(k * 5) or 0)
        local y = sy - 34 - (motion and 50 * ease or 0)
        local a = (k < 0.55) and 1 or math.max(0, 1 - (k - 0.55) / 0.45)
        local pop = motion and (1 + 0.45 * math.max(0, 1 - k * 7)) or 1
        local text = "+" .. L.n .. " LVL"
        local glow = { 0.31, 0.85, 1 }
        local face = { MINT[1] * 0.5 + 0.5, MINT[2] * 0.5 + 0.5, MINT[3] * 0.5 + 0.5 }
        love.graphics.setFont(fonts.hud)
        local w = fonts.hud:getWidth(text)
        love.graphics.push()
        love.graphics.translate(math.floor(x + 0.5), math.floor(y + 0.5))
        love.graphics.scale(pop, pop)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(glow[1], glow[2], glow[3], 0.28 * a)    -- the glow: copies around it
        for _, o in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }) do
            love.graphics.print(text, -w / 2 + o[1], -fh / 2 + o[2])
        end
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7 * a)
        love.graphics.print(text, -w / 2 + 2, -fh / 2 + 2)
        love.graphics.setColor(face[1], face[2], face[3], a)
        love.graphics.print(text, -w / 2, -fh / 2)
        love.graphics.pop()
    end
end

-- Fill a strip mesh with one frame of the creature bent along its spine.
function fx.fillRigMesh(rig, mesh, anim, frame, flip)
    local e = sprites.entities[rig.art]
    local quads = e.anims[anim].quads
    local qx, qy, qw, qh = (quads[frame] or quads[1]):getViewport()
    local iw, ih = e.image:getDimensions()
    local s = Sprites.SCALE
    local leftW, rightW = e.ax * s, (e.w - e.ax) * s
    local uL, uR = qx / iw, (qx + qw) / iw
    if flip then leftW, rightW, uL, uR = rightW, leftW, uR, uL end
    local c = rig.chain
    local n = c.n
    local len = (n - 1) * c.link
    -- Each cross-section turns at most dmax from the one before it, so on a
    -- tight bend (a full reversal, a dash's C-start) the inner edges never
    -- cross: the texture would fold over itself and the tail look torn off.
    -- Drawing only; the spine bends as before.
    local dmax = 0.8 * c.link / math.max(leftW, rightW)
    local prev
    for i = 1, n do
        local a = c.ang[i]
        if prev then
            local d = Swim.wrap(a - prev)
            if d > dmax then a = prev + dmax elseif d < -dmax then a = prev - dmax end
        end
        prev = a
        local nx, ny = -math.sin(a), math.cos(a)
        local off = Swim.offset(c, i, rig.spec.kind, len, rig.gain)
        local px, py = c.x[i] + nx * off, c.y[i] + ny * off
        local v = (qy + (i - 1) / (n - 1) * qh) / ih
        mesh:setVertex(2 * i - 1, px - nx * leftW, py - ny * leftW, uL, v)
        mesh:setVertex(2 * i, px + nx * rightW, py + ny * rightW, uR, v)
    end
end

-- The chitin shell (the user, 2026-11-29: "Can we get the chitin shield
-- around the creatures to orient the direction the creature is facing or
-- otherwise have it conform to the creatures body while moving?"): the
-- deflector's frame laid along the same spine as the body, reaching
-- SHIELD_PAD past the head and the tail (stretched for a long eel), so it
-- turns, curls and ripples with the creature. Same swim wave and the same
-- limit on how sharply one cross-section turns from the next as the body.
fx.SHIELD_PAD = 14
function fx.fillShieldMesh(rig, mesh, frame)
    local d = sprites.entities.deflector
    local quads = d.anims.pulse.quads
    local qx, qy, qw, qh = (quads[frame] or quads[1]):getViewport()
    local iw, ih = d.image:getDimensions()
    local s = Sprites.SCALE
    local leftW, rightW = d.ax * s, (d.w - d.ax) * s
    local uL, uR = qx / iw, (qx + qw) / iw
    local c = rig.chain
    local n = c.n
    local len = (n - 1) * c.link
    local shellLen = math.max(d.h * s, len + 2 * fx.SHIELD_PAD)
    local margin = (shellLen - len) / 2
    local dmax = 0.8 * c.link / math.max(leftW, rightW)
    local prev
    local k = 0
    local function section(px, py, a, along)
        local nx, ny = -math.sin(a), math.cos(a)
        local v = (qy + along / shellLen * qh) / ih
        k = k + 1
        mesh:setVertex(2 * k - 1, px - nx * leftW, py - ny * leftW, uL, v)
        mesh:setVertex(2 * k, px + nx * rightW, py + ny * rightW, uR, v)
    end
    -- The body's spine with its swim wave, then smoothed twice: chitin is
    -- stiffer than flesh, so the shell follows the body's bend without
    -- kinking (a dash's C-start would fold the wide shell over itself).
    local xs, ys = {}, {}
    for i = 1, n do
        local off = Swim.offset(c, i, rig.spec.kind, len, rig.gain)
        local a = c.ang[i]
        xs[i], ys[i] = c.x[i] - math.sin(a) * off, c.y[i] + math.cos(a) * off
    end
    for _ = 1, 2 do
        local sx, sy = { xs[1] }, { ys[1] }
        for i = 2, n - 1 do
            sx[i] = (xs[i - 1] + 2 * xs[i] + xs[i + 1]) / 4
            sy[i] = (ys[i - 1] + 2 * ys[i] + ys[i + 1]) / 4
        end
        sx[n], sy[n] = xs[n], ys[n]
        xs, ys = sx, sy
    end
    local as = {}
    for i = 1, n do
        local h, tl = math.max(1, i - 1), math.min(n, i + 1)
        local a = math.atan2(ys[h] - ys[tl], xs[h] - xs[tl])     -- toward the head
        if h == tl then a = c.ang[i] end
        if prev then
            local dd = Swim.wrap(a - prev)
            if dd > dmax then a = prev + dmax elseif dd < -dmax then a = prev - dmax end
        end
        prev = a
        as[i] = a
    end
    -- Past the head (joint 1 faces the way it swims), the joints, past the tail.
    section(xs[1] + math.cos(as[1]) * margin, ys[1] + math.sin(as[1]) * margin, as[1], 0)
    for i = 1, n do section(xs[i], ys[i], as[i], margin + (i - 1) * c.link) end
    section(xs[n] - math.cos(as[n]) * margin, ys[n] - math.sin(as[n]) * margin, as[n], shellLen)
end

-- Mutations ride the bent body: each is drawn at its socket's point on the
-- spine, turned with it (the same placement as Sprites:drawMutation, with
-- the pivot pixel's centre on the socket pixel's centre). An overlay with a
-- glow layer (<anim>_glow: the cards' and the grafts', the owner's pick,
-- 2026-12-03) adds its light over it, pulsing with the music as the bosses'.
function fx.drawRigMutations(rig, anim, frame, flip, list, t, alpha)
    local s = Sprites.SCALE
    for _, mu in ipairs(list) do
        local m = sprites.entities[mu.name]
        if m and m.pivot then
            local mf = sprites:frameAt(mu.name, mu.anim, t)
            local quad = m.anims[mu.anim].quads[mf] or m.anims[mu.anim].quads[1]
            local g = m.anims[mu.anim .. "_glow"]
            local gquad = g and (g.quads[mf] or g.quads[1])
            for _, key in ipairs(m.sockets or {}) do
                local pair = key:match("^(.*)_l$")
                for side = 1, pair and 2 or 1 do
                    local target, mirror = key, false
                    if side == 2 then target, mirror = pair .. "_r", true end
                    local sx, sy = sprites:socket(rig.art, anim, frame, target)
                    if not sx and rig.base and sprites.entities[rig.base] then
                        sx, sy = sprites:socket(rig.base, anim, frame, target)
                    end
                    if sx then
                        local x, y, rot = fx.rigPoint(rig, sx + 0.5, sy + 0.5, flip)
                        local mflip = (mirror and not flip) or (flip and not mirror) or false
                        love.graphics.setColor(1, 1, 1, alpha)
                        love.graphics.draw(m.image, quad, x, y, rot, mflip and -s or s, s,
                            m.pivot[1] + 0.5, m.pivot[2] + 0.5)
                        if gquad then
                            love.graphics.setBlendMode("add")
                            love.graphics.setColor(1, 1, 1, alpha * math.min(1, fx.light.glow * 1.1))
                            love.graphics.draw(m.image, gquad, x, y, rot, mflip and -s or s, s,
                                m.pivot[1] + 0.5, m.pivot[2] + 0.5)
                            love.graphics.setBlendMode("alpha")
                        end
                    end
                end
            end
        end
    end
end
local PLATED_ANIM = { "idle_broken", "idle_cracked", "idle_intact" }   -- by thirds of its HP

-- One enemy, by type and state. Flyers in the air turn to their heading.
-- Glow colours for code-drawn parts (tentacles), by palette ramp name: dark,
-- mid, bright (art/palette.lua and art/STYLE.md, "Bioluminescent enemies").
fx.RAMPS = {
    glow    = { hex("#0F5A99"), hex("#1FA0E6"), hex("#4FD8FF") },
    magenta = { hex("#7A1A7E"), hex("#D63BD0"), hex("#FF5FE0") },
    acid    = { hex("#2E6A1E"), hex("#5FC22A"), hex("#9BFF3C") },
    ember   = { hex("#7A0F22"), hex("#FF2E3F"), hex("#FFC4CC") },
}
fx.RAMPS.prism = fx.RAMPS.glow

-- A jellyfish's pulse: 0 at rest, rising fast through the bell's contraction
-- (the first third of the cycle) and sinking slowly as it relaxes.
function fx.pulseLift(phase)
    if phase < 0.33 then return math.sin(phase / 0.33 * math.pi / 2) end
    return 1 - (phase - 0.33) / 0.67
end

-- How an enemy is drawn this frame: entity, animation, frame, centre,
-- mirror, rotation, and whether it is a warp-in. Enemies whose art faces up
-- (meta.faces = "up", the bioluminescent redesign) turn to their heading in
-- flight and pulse instead of bobbing; older art keeps its heading frames.
function fx.enemyPose(a, t)
    -- Each pass (tentacles, shadow, body, flash, glow) asks; work it out once
    -- per drawn frame and keep it on the swimmer's state.
    local st = fx.swim[a]
    if st and st.poseFrame == fx.frameNo then
        return st.pN, st.pA, st.pF, st.pX, st.pY, st.pFl, st.pR, st.pW
    end
    local n, an, f, x, y, fl, r, w = fx.poseOf(a, t)
    if n and not sprites.entities[n] then
        n = "drone"
        an, f = "idle", sprites:frameAt("drone", "idle", t)
    elseif n and not sprites:has(n, an) then
        an, f = "idle", sprites:frameAt(n, "idle", t)
    end
    if st then
        st.poseFrame = fx.frameNo
        st.pN, st.pA, st.pF, st.pX, st.pY, st.pFl, st.pR, st.pW = n, an, f, x, y, fl, r, w
    end
    return n, an, f, x, y, fl, r, w
end

-- An enemy's art for its form (fx.formSheet, below). fx.formArt returns the
-- entity name and whether the base art is standing in for a form (then it is
-- tinted).
fx.formNames = {}
-- A new fish's art not yet drawn: an older fish's, tinted (game.lua
-- Game.ART_STANDIN). The third return is the stand-in, when one is used.
fx.STANDIN_TINT = { shieldback = { 0.75, 0.95, 1.0 },       -- (the Bonehelm's helm, paled to nacre)
    wrasse = { 0.55, 1.0, 0.7 },                             -- (a Lanternfish, mint: the mender)
    coiler = { 1.0, 0.72, 0.55 },                            -- (a Hookfang, warm: the constrictor)
    chainjelly = { 0.75, 0.8, 1.0 },                         -- (a Pulse Jelly, cold: the current)
    latcher = { 0.85, 1.0, 0.75 },                           -- (a Pilferer, pale green: the remora)
    eray = { 1.0, 0.95, 0.55 } }                             -- (a Bombardier, electric yellow: the ray)
-- A kind's art for a form: <kind>_elder for form 3, <kind>_adult for form 2,
-- falling back (elder, then adult, then the base). Also a fish's body parts
-- (coiler_body: fx.drawCoil).
function fx.formSheet(kind, form)
    local names = fx.formNames[kind]
    if not names then
        names = { kind, kind .. "_adult", kind .. "_elder" }
        fx.formNames[kind] = names
    end
    for f = math.min(form or 1, 3), 2, -1 do
        if sprites.entities[names[f]] then return names[f] end
    end
    return kind
end

-- The fish a sheet is of, by its name: a form's base (latcher_elder is a
-- latcher), any other name itself. Every pose, facing and body rule matches
-- a form by this, so a new form's art needs no code of its own.
fx.baseNames = {}
function fx.baseName(name)
    local base = fx.baseNames[name]
    if not base then
        base = name:match("^(.+)_adult$") or name:match("^(.+)_elder$") or name
        fx.baseNames[name] = base
    end
    return base
end

-- The sheet `name` plays `anim` from: its own when it has it, else its base
-- fish's; nil when neither does.
function fx.sheetFor(name, anim)
    if sprites:has(name, anim) then return name end
    local base = fx.baseName(name)
    if base ~= name and sprites:has(base, anim) then return base end
    return nil
end
-- (For a pose the code plays without asking: its own sheet when neither has it.)
function fx.sheet(name, anim) return fx.sheetFor(name, anim) or name end

function fx.formArt(a)
    if a.champArt and sprites.entities[a.champArt] then return a.champArt, false end   -- (a champion's own art)
    if a.ownArt and sprites.entities[a.ownArt] then return a.ownArt, false end         -- (a Convoy's carrier: job 28)
    local stand = Game.ART_STANDIN[a.type]
    if stand and not sprites.entities[a.type] then return stand, false, stand end
    local kind, form = a.type, a.form or 1
    local name = fx.formSheet(kind, form)
    return name, name == kind and form > 1
end

function fx.poseOf(a, t)
    local s = a.state
    if s == "queued" then return nil end
    if s == "warping" then
        local progress = Game.WARP_TIME - (a.warp or 0)
        return "warp_in", "warp", sprites:frameAt("warp_in", "warp", progress), a.cx, a.cy, false, 0, true
    end
    local kind = a.type
    local name = fx.formArt(a)                       -- the adult or elder art, when drawn
    local e = sprites.entities[name]
    local up = e and e.faces == "up"
    local st = fx.swim[a]
    local tt = t + (st and st.phase or 0)            -- schools pulse out of step
    local bob, lean = fx.pose(a, t)
    if up and not settings.reducedMotion and e.anims.idle and e.anims.idle.total > 0 then
        bob = -3 * fx.pulseLift((tt % e.anims.idle.total) / e.anims.idle.total)
    end
    if a.para then
        bob, tt = 0, 0                               -- held still: no pulse, frozen frame
    end
    -- A champion in its own art (job 25): its attacks' poses when drawn
    -- (the toll, the flare, the lunge turned to its heading, the rear), its
    -- idle otherwise.
    if a.champion and name == a.champArt and e then
        local function has(an) return e.anims[an] ~= nil end
        if a.tollT and has("toll") then
            return name, "toll", sprites:frameAt(name, "toll", Champions.TOLL.TELL - a.tollT), a.cx, a.cy, false, 0
        elseif a.flareT and has("flare") then
            return name, "flare", sprites:frameAt(name, "flare", Champions.FLARE.TELL - a.flareT), a.cx, a.cy, false, 0
        elseif (s == "lunging" or s == "lungetell") and has("lunge") then
            local rot = (s == "lunging") and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or ((a.lungeAim or 0) + math.pi / 2)
            return name, "lunge", sprites:frameAt(name, "lunge", tt), a.cx, a.cy, false, rot
        elseif s == "coilrear" and has("rear") then
            return name, "rear", sprites:frameAt(name, "rear", Attackers.COIL.REAR - (a.rearT or 0)), a.cx, a.cy, false, 0
        end
    end
    -- The Latcher (its art, job 26): clinging, flat in profile with its
    -- disc (+y) pressed into the creature; flung, tumbling.
    -- (Its forms too, by base name: fx.baseName.)
    if kind == "latcher" and fx.baseName(name) == kind and e then
        local cling = s == "latched" and fx.sheetFor(name, "cling")
        local flung = s == "flung" and fx.sheetFor(name, "flung")
        if cling then
            return cling, "cling", sprites:frameAt(cling, "cling", tt), a.cx, a.cy, false, (a.latchA or 0) + math.pi / 2
        elseif flung then
            return flung, "flung", sprites:frameAt(flung, "flung", tt), a.cx, a.cy, false, settings.reducedMotion and 0 or (t * 12)
        end
    end
    -- The Shieldback (its own art, drawn facing down: art/QUEUE.md job 21)
    -- turned to its face; a glob glancing off plays its block once.
    if kind == "shieldback" and a.face and fx.baseName(name) == kind and e then
        local since = fx.shellFlash[a] and (t - fx.shellFlash[a]) or 99
        local rot = a.face - math.pi / 2
        local cracked = (a.shellOpen or 0) > 0 and fx.sheetFor(name, "cracked")
        if cracked then                                      -- (cracked open: its shell split, job 21)
            return cracked, "cracked", sprites:frameAt(cracked, "cracked", tt), a.cx, a.cy, false, rot
        end
        local block = fx.sheetFor(name, "block")
        if block and since < sprites:duration(block, "block") then
            return block, "block", sprites:frameAt(block, "block", since), a.cx, a.cy, false, rot
        end
        return name, "idle", sprites:frameAt(name, "idle", tt), a.cx, a.cy, false, rot
    end
    local cx, cy = a.cx, a.cy + bob
    if a.frenzy and not settings.reducedMotion then
        cx = cx + math.floor(math.sin(t * 61 + (st and st.phase or 0)) * 2 + 0.5)
    end
    -- Swimming free, every up-facing fish turns crown first to its heading,
    -- the anchored and the mothership too (the user's playtest notes,
    -- 2026-11-29: in the rush to feed after a game over, plated and sniper
    -- fish slid in backwards and motherships flew sideways).
    local heading = (up and FLIGHT_STATES[s]) and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or nil
    -- A fish in its own art (a Convoy's carrier): its idle, turned to the
    -- way it swims (it faces up).
    if a.ownArt and name == a.ownArt then
        local rot = up and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or 0
        return name, "idle", sprites:frameAt(name, "idle", tt), cx, cy, false, rot
    end
    if kind == "mothership" then
        if up then
            local rot = (s == "feeding" and heading) or ((a.vx > 0) and math.pi / 2 or -math.pi / 2)
            local sh = fx.sheet(name, "fly")
            return sh, "fly", sprites:frameAt(sh, "fly", tt), cx, cy, false, rot
        end
        -- The old art faces left; mirror it when crossing to the right.
        local sh = fx.sheet(name, "fly")
        return sh, "fly", sprites:frameAt(sh, "fly", t), cx, cy, a.vx > 0, 0
    elseif kind == "plated" then
        -- Damage can be fractional (Heavy Rounds, Skewer splash): round up.
        local anim = PLATED_ANIM[math.max(1, math.min(3, math.ceil(a.hp / (a.maxHp or 3) * 3)))]
        local sh = fx.sheet(name, anim)
        return sh, anim, sprites:frameAt(sh, anim, tt), cx, cy, false, heading or lean
    elseif kind == "sniper" then
        if a.charge then
            local el = (a.chargeTotal or Game.SNIPER_CHARGE) - a.charge
            local sh = fx.sheet(name, "charge")
            return sh, "charge", sprites:frameAt(sh, "charge", el), cx, cy, false, heading or lean
        elseif a.recoil then
            local sh = fx.sheet(name, "recoil")
            return sh, "recoil", sprites:frameAt(sh, "recoil", 0.24 - a.recoil), cx, cy, false, heading or lean
        end
        return name, "idle", sprites:frameAt(name, "idle", tt), cx, cy, false, heading or lean
    elseif kind == "spineburr" and (s == "burst" or s == "fusing") then
        -- Spent (its elder's second ring still to come), or swelling on its fuse.
        if s == "burst" then return nil end
        local el = Game.ENEMY_TYPES.spineburr.mine.fuse - (a.fuse or 0)
        local sh = fx.sheet(name, "swell")
        return sh, "swell", sprites:frameAt(sh, "swell", el), cx, cy, false, 0
    elseif kind == "hookfang" and (s == "locking" or s == "rushing") then
        -- Jaw first down its lane (up again on an adult's second rush).
        if s == "locking" then
            local el = Game.ENEMY_TYPES.hookfang.hook.lock - (a.lock or 0)
            local sh = fx.sheet(name, "open")
            return sh, "open", sprites:frameAt(sh, "open", el), a.cx, a.cy, false, math.pi
        end
        local sh = fx.sheet(name, "rush")
        return sh, "rush", sprites:frameAt(sh, "rush", t), a.cx, a.cy, false, ((a.vy or 0) > 0) and math.pi or 0
    -- The newer attackers' moves, in their own art (art/QUEUE.md job 9,
    -- 2026-12-01): each plays through its move's timer (attackers.lua).
    elseif kind == "bombardier" and a.recoil and fx.sheetFor(name, "throw") then
        local sh = fx.sheet(name, "throw")
        return sh, "throw", sprites:frameAt(sh, "throw", 0.5 - a.recoil), cx, cy, false, heading or lean
    elseif kind == "pulsejelly" and a.pulseT and fx.sheetFor(name, "swell") then
        local P = require("attackers").PULSE
        local sh = fx.sheet(name, "swell")
        return sh, "swell", sprites:frameAt(sh, "swell", P.WINDUP - a.pulseT), cx, cy, false, heading or lean
    elseif kind == "torchfin" and a.sweep and fx.sheetFor(name, "beam") then
        local sh = fx.sheet(name, "beam")
        return sh, "beam", sprites:frameAt(sh, "beam", t), cx, cy, false, heading or lean
    elseif kind == "torchfin" and a.beamT and fx.sheetFor(name, "charge") then
        local B = require("attackers").BEAM
        local sh = fx.sheet(name, "charge")
        return sh, "charge", sprites:frameAt(sh, "charge", B.CHARGE - a.beamT), cx, cy, false, heading or lean
    elseif kind == "shadowfin" and s == "ambushstrike" and fx.sheetFor(name, "strike") then
        local A = require("attackers").AMBUSH
        local sh = fx.sheet(name, "strike")
        return sh, "strike", sprites:frameAt(sh, "strike", A.STRIKE - (a.strikeT or 0)), a.cx, a.cy, false, 0
    elseif kind == "brooder" and a.swellT and fx.sheetFor(name, "swell") then
        local Br = require("attackers").BROOD
        local sh = fx.sheet(name, "swell")
        return sh, "swell", sprites:frameAt(sh, "swell", Br.SWELL - a.swellT), cx, cy, false, heading or lean
    elseif s == "lurking" then
        return nil                                   -- a Shadowfin under the water: only its shadow shows
    elseif kind == "riftworm" then
        -- Drawn up from the seabed (its pivot is its foot); unseen while it
        -- telegraphs.
        if s == "rifttell" then return nil end
        local foot = a.cy + a.h / 2
        if s == "riftstrike" then
            local sh = fx.sheet(name, "strike")
            return sh, "strike", sprites:frameAt(sh, "strike", 0.3 - (a.riftT or 0)), a.cx, foot, false, 0
        end
        local sh = fx.sheet(name, "exposed")
        return sh, "exposed", sprites:frameAt(sh, "exposed", t), a.cx, foot, false, 0
    elseif FLIGHT_STATES[s] then
        if up then
            -- Swimming free: the art turns to its heading, crown first. (The
            -- small fish have no flight animation: they swim in their idle.)
            local sh = fx.sheetFor(name, "flight")
            local fly = sh and "flight" or "idle"
            sh = sh or name
            return sh, fly, sprites:frameAt(sh, fly, tt), a.cx, a.cy, false,
                math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2
        end
        -- Older art: one of its drawn headings, no bob.
        local frame, rot = Sprites.heading(a.vx, a.vy)
        return fx.sheet(name, "flight"), "flight", frame, a.cx, a.cy, false, rot
    elseif s == "windup" and kind == "sporepuff" and fx.sheetFor(name, "puff") then
        local el = Game.ENEMY_TYPES.sporepuff.windup - (a.windup or 0)
        local sh = fx.sheet(name, "puff")
        return sh, "puff", sprites:frameAt(sh, "puff", el), cx, cy, false, lean
    elseif s == "windup" and kind == "diver" then
        local el = Game.ENEMY_TYPES.diver.windup - (a.windup or 0)
        local sh = fx.sheet(name, "windup")
        return sh, "windup", sprites:frameAt(sh, "windup", el), cx, cy, false, lean
    elseif s == "windup" and kind == "lanternfish" then
        -- A Lantern Shoal brightens before it dives.
        local el = Game.ENEMY_TYPES.lanternfish.windup - (a.windup or 0)
        local sh = fx.sheet(name, "bright")
        return sh, "bright", sprites:frameAt(sh, "bright", el), cx, cy, false, lean
    end
    -- A Coiler rearing (art job 23) and a Chain Jelly's current running (24).
    local rear = kind == "coiler" and s == "coilrear" and fx.sheetFor(name, "rear")
    if rear then
        return rear, "rear", sprites:frameAt(rear, "rear", Attackers.COIL.REAR - (a.rearT or 0)), cx, cy, false, lean
    end
    local live = kind == "chainjelly" and a.drift and fx.sheetFor(name, "live")
    if live and Attackers.chainLiveAt(a.drift, a) then
        return live, "live", sprites:frameAt(live, "live", tt), cx, cy, false, lean
    end
    local charge = kind == "eray" and a.rayT and fx.sheetFor(name, "charge")
    if charge then                                          -- (an Electric Ray charging: job 27)
        return charge, "charge", sprites:frameAt(charge, "charge", tt), cx, cy, false, lean
    end
    -- (A stand-in drawn with poses of its own, such as the Bonehelm's helm
    -- for the Shieldback: its whole one.)
    local idle = (e and not e.anims.idle and e.anims.idle_intact) and "idle_intact" or "idle"
    return name, idle, sprites:frameAt(name, idle, tt), cx, cy, false, lean
end

-- The enemy's body, offset (for its seabed shadow) and faded by alpha.
local function drawEnemy(a, t, ox, oy, alpha)
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, t)
    if not name then return end
    ox, oy = ox or 0, oy or 0
    if warp and ox ~= 0 then return end              -- no shadow under a warp-in
    if a.drawK and not warp and name ~= a.champArt and name ~= a.ownArt then   -- (a champion or a carrier: its fish grown huge, till its own art)
        sprites:drawScaled(name, anim, frame, cx + ox, cy + oy, rot or 0, a.drawK, alpha or 1, flip)
        return
    end
    sprites:draw(name, anim, frame, cx + ox, cy + oy, flip, alpha or 1, rot)
end

-- The enemy's emissive layer (its X_glow animation), drawn additively by the
-- caller, with a soft halo hugging each lit pixel, baked at load (a scale-up
-- about the centre pushed the halo of far-out lights, such as the
-- siphonophore's float, away from them; four offset draws cost too much).
-- part "halo" or "glow": the caller draws every enemy's halo first, then
-- every glow, so each texture's draws stay consecutive and batch (the halo is
-- a separate baked sheet; alternating them per enemy broke every batch).
function fx.drawEnemyGlow(a, t, part)
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, t)
    if not name or warp then return end
    local glow = sprites.entities[name].anims[anim].glow
    if not glow then return end
    local L = fx.light
    if a.drawK and name ~= a.champArt and name ~= a.ownArt then   -- (a champion grown: its light scaled with it, no halo)
        if part ~= "halo" then sprites:drawScaled(name, glow, frame, cx, cy, rot or 0, a.drawK, L.glow, flip) end
        return
    end
    if part == "halo" then
        sprites.tint = fx.lightTint(cx)
        sprites:drawHalo(name, glow, frame, cx, cy, flip, L.halo + ((a.type == "parasite") and 0.35 or 0), rot)
        sprites.tint = nil
    else
        sprites:draw(name, glow, frame, cx, cy, flip, L.glow, rot)
    end
end

-- Elite tells (elites.lua; research/enemy-design.md 2.5: each affix has a
-- visible tell, read by shape and light, not colour alone).
fx.CRUST = hex("#A3ABC6")                    -- haze: bone
fx.EMBER = hex("#FF2E3F")
fx.SICK = hex("#CFF5A6")                     -- mint_light: pale, sickly
function fx.drawEliteCrust(a, t)
    -- Armoured: a barnacled bone rim, the body drawn in bone one step out.
    sprites.tint = fx.CRUST
    for _, o in ipairs({ { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }) do drawEnemy(a, t, o[1], o[2], 1) end
    sprites.tint = nil
end
-- Every elite also wears a ring in its affix's colour, pulsing, so it is
-- picked out of a dense school at a glance (drawn under the bodies).
fx.ELITE_RING = { armoured = fx.CRUST, frenzied = fx.EMBER, parasitic = fx.SICK,
    venomous = hex("#9BFF3C"), ink = hex("#7A5CC8"), flashstep = hex("#BFF3FF") }
function fx.drawEliteRing(a, t)
    local c = fx.ELITE_RING[a.elite]
    if not c then return end
    local pulse = settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 5 + a.cx * 0.05))
    local r = math.max(a.w, a.h) * (0.72 + 0.08 * pulse)
    love.graphics.setColor(c[1], c[2], c[3], 0.25 + 0.2 * pulse)
    love.graphics.circle("fill", a.cx, a.cy, r, 24)
    love.graphics.setColor(c[1], c[2], c[3], 0.65 + 0.3 * pulse)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", a.cx, a.cy, r, 24)
    love.graphics.setLineWidth(1)
end
function fx.drawEliteTell(a, t)
    local calm = settings.reducedMotion
    if a.elite == "frenzied" then
        -- An ember flicker over the body.
        local on = calm and 0.5 or ((math.floor(t * 12) % 2 == 0) and 0.85 or 0.35)
        love.graphics.setBlendMode(ui.splitBlend())
        sprites.tint = fx.EMBER
        drawEnemy(a, t, 0, 0, on)
        sprites.tint = nil
        love.graphics.setBlendMode("alpha")
    elseif a.elite == "venomous" then
        -- A slow green pulse washing over it.
        local on = calm and 0.4 or (0.25 + 0.35 * (0.5 + 0.5 * math.sin(t * 4)))
        love.graphics.setBlendMode(ui.splitBlend())
        sprites.tint = fx.ELITE_RING.venomous
        drawEnemy(a, t, 0, 0, on)
        sprites.tint = nil
        love.graphics.setBlendMode("alpha")
    elseif a.elite == "ink" then
        -- A dark stain dripping off it.
        for i = 0, 2 do
            local y = a.cy + a.h * 0.4 + ((calm and i * 8 or (t * 30 + i * 8)) % 24)
            love.graphics.setColor(0.13, 0.09, 0.22, 0.85)
            love.graphics.circle("fill", a.cx + (i - 1) * 6, y, 3, 8)
        end
    elseif a.elite == "flashstep" then
        -- Its afterimage; a bright flash before it hops.
        local off = calm and 0 or math.sin(t * 9) * 5
        sprites.tint = fx.ELITE_RING.flashstep
        drawEnemy(a, t, off, 0, a.blinkTell and 0.75 or 0.25)
        sprites.tint = nil
    elseif a.elite == "parasitic" then
        -- Pale growths creeping round it.
        local k = calm and 0 or t * 0.8
        for i = 0, 3 do
            local ang = k + i * 1.57
            local gx = math.floor(a.cx + math.cos(ang) * a.w * 0.42)
            local gy = math.floor(a.cy + math.sin(ang) * a.h * 0.42)
            love.graphics.setColor(fx.SICK[1], fx.SICK[2], fx.SICK[3], 1)
            love.graphics.rectangle("fill", gx - 4, gy - 4, 9, 9)
            love.graphics.setColor(fx.CRUST[1], fx.CRUST[2], fx.CRUST[3], 1)
            love.graphics.rectangle("fill", gx - 4, gy + 5, 9, 3)
        end
    end
end

-- Music-synced light (the user's idea, 2026-11-29): the enemies' and the
-- bosses' bioluminescence follows the playing song's pulse map
-- (Sound.pulse), whichever song it is. Each kick flares their halos, the
-- song's body sets how bright they breathe, hats glint in their glow, and
-- each kick turns their colour one step round the rainbow, washing across
-- the school by position. Reduced motion keeps a gentle glow and one hue.
fx.light = { beat = 0, body = 0.5, spark = 0, hue = 0, halo = 0.5, glow = 0.95 }
fx.lightTintBuf = { 1, 1, 1 }

function fx.updateLight()
    local beat, body, spark = Sound.pulse()
    local L = fx.light
    local calm = settings.reducedMotion
    -- (Reduced flashes: the colour changes at most three times a second, and
    -- the beat's light swings less.)
    local soft = settings.reduceFlash
    if beat > 0.6 and L.beat <= 0.6 and not calm and (not soft or now() - (L.hueAt or -1) >= 1 / 3) then
        L.hue, L.hueAt = (L.hue + 1 / 7) % 1, now()
    end
    L.beat, L.body, L.spark = beat, body, spark
    local k = calm and 0.25 or (soft and 0.45 or 1)
    L.halo = 0.3 + 0.12 * body + k * 0.55 * beat
    L.glow = 0.7 + 0.15 * body + k * 0.3 * math.max(beat, 0.6 * spark)
    if sprites then sprites.glowLevel = math.min(1, L.glow * 1.1) end   -- (the overlays' glow layers: sprites.lua)
end

-- The beat aura: a soft bloom of the current hue behind something glowing,
-- swelling and brightening on each kick. Callers draw every aura in one pass
-- (one texture, so the draws batch), in the canvas-safe blend.
function fx.drawAura(x, y, size)
    local L = fx.light
    local tex = fx.glowTex()
    local calm = settings.reducedMotion
    local r, g, b = fx.rainbow(L.hue + x / 900)
    local a = calm and (0.07 + 0.06 * L.beat) or (0.06 + 0.1 * L.body + 0.34 * L.beat)
    local d = size * (calm and 1.4 or (1.3 + 0.45 * L.beat)) / 32
    love.graphics.setColor(r, g, b, a)
    love.graphics.draw(tex, x, y, 0, d, d, 16, 16)
end

-- The halo's colour for something at x: white, washed toward the current
-- hue (shifted along the screen) as much as the kick is strong. Reused table.
function fx.lightTint(x)
    local L, c = fx.light, fx.lightTintBuf
    local r, g, b = fx.rainbow(L.hue + x / 900)
    local w = settings.reducedMotion and 0.15 or (0.2 + 0.6 * L.beat)
    c[1], c[2], c[3] = 1 + (r - 1) * w, 1 + (g - 1) * w, 1 + (b - 1) * w
    return c
end

-- Tentacles: Verlet chains (research/swim-animation.md 3) hung from the
-- roots in meta.tentacles, trailing behind the body as it moves and swaying
-- in the current, drawn as glowing pixel lines that fade toward the tip.
function fx.updateTentacles(a, t, dt)
    local name, anim, frame, cx, cy, flip, rot = fx.enemyPose(a, t)
    if not name then return nil end
    local e = sprites.entities[name]
    local defs = e.tentacles
    if not defs then return nil end
    local st = fx.swim[a]
    if not st then return nil end
    local S = Sprites.SCALE
    local c, sn = math.cos(rot), math.sin(rot)
    local bx, by = -sn, c                            -- "behind" the crown
    local tents = st.tents
    if not tents or st.tentsOf ~= name then
        tents = {}
        for k, d in ipairs(defs) do tents[k] = { x = {}, y = {}, px = {}, py = {} } end
        st.tents, st.tentsOf = tents, name
    end
    for k, d in ipairs(defs) do
        local T = tents[k]
        local lx, ly = (d.x + 0.5 - e.ax) * S, (d.y + 0.5 - e.ay) * S
        local rx, ry = cx + lx * c - ly * sn, cy + lx * sn + ly * c
        local gap = (d.spacing or 2) * S
        local n = d.n or 5
        if not T.x[1] or math.abs(T.x[1] - rx) > 80 or math.abs(T.y[1] - ry) > 80 then
            for i = 1, n do
                T.x[i], T.y[i] = rx + bx * gap * (i - 1), ry + by * gap * (i - 1)
                T.px[i], T.py[i] = T.x[i], T.y[i]
            end
        end
        T.x[1], T.y[1] = rx, ry
        local hang = 900 * dt * dt
        for i = 2, n do
            local vx, vy = (T.x[i] - T.px[i]) * 0.86, (T.y[i] - T.py[i]) * 0.86   -- water drag
            T.px[i], T.py[i] = T.x[i], T.y[i]
            local sway = settings.reducedMotion and 0 or 14 * dt * math.sin(t * 2.1 + i * 0.7 + k * 1.3 + st.phase)
            T.x[i] = T.x[i] + vx + bx * hang + c * sway
            T.y[i] = T.y[i] + vy + by * hang + sn * sway
        end
        for i = 2, n do                              -- inextensible: each link keeps its length
            local dx, dy = T.x[i] - T.x[i - 1], T.y[i] - T.y[i - 1]
            local d2 = math.sqrt(dx * dx + dy * dy)
            if d2 > 1e-6 then
                T.x[i], T.y[i] = T.x[i - 1] + dx / d2 * gap, T.y[i - 1] + dy / d2 * gap
            end
        end
    end
    return tents, defs
end

-- All tentacles are drawn in one call: every segment's quad is written
-- straight into one vertex buffer through LuaJIT's FFI (plain memory writes the
-- JIT compiles), then uploaded once. Per-segment love.graphics calls were
-- most of a wave-12 frame: ~6000 C calls that LuaJIT cannot compile.
fx.TENT_MAX = 8000                       -- segments per frame (48000 vertices)
fx.tentColors = setmetatable({}, { __mode = "k" })   -- [tentacle def] = packed colour per segment

-- Vertex layout: float x, float y, then r, g, b, a bytes (12 bytes), viewed as
-- floats and int32s. Indexing a cdata pointer by number never allocates;
-- pointer arithmetic and struct references do (45 KB of garbage per frame
-- in the first try). The views live in this block so they stay upvalues.
do
    local ffi, bit = require("ffi"), require("bit")
    local F, I
    function fx.tentBegin()
        if not F then
            local count = fx.TENT_MAX * 6
            fx.tentData = love.data.newByteData(count * 12)
            local ptr = fx.tentData:getFFIPointer()
            F, I = ffi.cast("float*", ptr), ffi.cast("int32_t*", ptr)
            fx.tentMesh = love.graphics.newMesh({ { "VertexPosition", "float", 2 }, { "VertexColor", "byte", 4 } },
                count, "triangles", "stream")
        end
        fx.tentUsed = 0
    end

    -- A colour (0..1 channels) as the packed bytes of one vertex.
    function fx.packColor(r, g, b, a)
        return bit.bor(math.floor(r * 255 + 0.5), bit.lshift(math.floor(g * 255 + 0.5), 8),
            bit.lshift(math.floor(b * 255 + 0.5), 16), bit.lshift(math.floor(a * 255 + 0.5), 24))
    end

    -- One segment: a quad hw either side of p1 -> p2, overlapping its
    -- neighbours by half a pixel, in one packed colour.
    function fx.tentQuad(x1, y1, x2, y2, hw, c)
        local i = fx.tentUsed
        if i >= fx.TENT_MAX then return end
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1e-6 then return end
        local ux, uy = dx / len, dy / len
        local nx, ny = -uy * hw, ux * hw
        local sx, sy, ex, ey = x1 - ux * 0.5, y1 - uy * 0.5, x2 + ux * 0.5, y2 + uy * 0.5
        local o = i * 18
        F[o], F[o + 1], I[o + 2] = sx + nx, sy + ny, c
        F[o + 3], F[o + 4], I[o + 5] = sx - nx, sy - ny, c
        F[o + 6], F[o + 7], I[o + 8] = ex + nx, ey + ny, c
        F[o + 9], F[o + 10], I[o + 11] = ex + nx, ey + ny, c
        F[o + 12], F[o + 13], I[o + 14] = sx - nx, sy - ny, c
        F[o + 15], F[o + 16], I[o + 17] = ex - nx, ey - ny, c
        fx.tentUsed = i + 1
    end
end

function fx.drawTentacles(tents, defs)
    for k, d in ipairs(defs) do
        local T = tents[k]
        local ramp = fx.RAMPS[d.ramp or "glow"] or fx.RAMPS.glow
        local n = d.n or 5
        local hw = (d.width or 1) * Sprites.SCALE / 2
        local packed = fx.tentColors[d]
        if not packed then
            -- Bright ramp step on the first half, mid on the rest, fading out.
            packed = {}
            for i = 2, n do
                local f = (i - 2) / math.max(1, n - 2)
                local col = (f < 0.5) and ramp[3] or ramp[2]
                packed[i] = fx.packColor(col[1], col[2], col[3], 0.85 * (1 - 0.75 * f))
            end
            fx.tentColors[d] = packed
        end
        local X, Y = T.x, T.y
        for i = 2, n do
            fx.tentQuad(X[i - 1], Y[i - 1], X[i], Y[i], hw, packed[i])
        end
    end
end

function fx.tentFlush()
    if fx.tentUsed == 0 then return end
    fx.tentMesh:setVertices(fx.tentData, 1)
    fx.tentMesh:setDrawRange(1, fx.tentUsed * 6)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(fx.tentMesh)
end

local SHAPE_COLOR = { drone = CORAL, diver = AMBER, plated = IVORY, sniper = CORAL, mothership = CORAL }

-- Seabed shadows: each swimmer and piece of meat as a dark silhouette on the
-- seabed far below, offset away from a light at the upper left. The seabed is
-- part of the far water, so the shadows drift with its parallax. Bullets cast
-- none, so shots stay the clearest thing on screen.
local function drawShadows(state)
    if not sprites then return end
    local t = now()
    local ox = fx.SHADOW_DX + fx.parX * 0.035
    local oy = fx.SHADOW_DY + fx.parY * 0.035
    sprites.tint = fx.SHADOW
    for _, k in ipairs(state.pickups or {}) do
        if k.kind ~= "shield" and k.src and sprites:has("meat_chunks", k.src) then
            local n = #sprites.entities.meat_chunks.anims[k.src].quads
            sprites:draw("meat_chunks", k.src, math.floor(k.phase * 100) % n + 1, k.cx + ox, k.cy + oy, false, 0.22)
        end
    end
    local aliens = state.aliens or {}
    for i = 1, #aliens do
        drawEnemy(aliens[i], t, ox, oy, 0.3)
    end
    fx.drawBoss(state, ox * 1.6, oy * 1.6, 0.3)       -- it floats higher: a farther shadow
    local m = state.mode
    local p = state.player
    if p and p.w and m ~= "title" and m ~= "gameover" and m ~= "draft" then
        local art = playerArt(state)
        love.graphics.push()                         -- (grown as the creature is, about its middle)
        love.graphics.translate(p.x + p.w / 2 + ox, p.y + p.h / 2 + oy)
        love.graphics.scale(fx.growK)
        love.graphics.translate(-(p.x + p.w / 2), -(p.y + p.h / 2))
        if fx.rig and fx.rig.art == art then
            love.graphics.setColor(0, 0, 0, 0.3)
            love.graphics.draw(fx.rig.mesh)          -- last frame's body: a frame late is invisible
        else
            local anim, frame, flip = playerPose(t, art)
            local bob, lean = fx.pose(p, t, 2)
            sprites:draw(art, anim, frame, p.x + p.w / 2, p.y + p.h / 2 + bob, flip, 0.3, lean)
        end
        love.graphics.pop()
    end
    sprites.tint = nil
end

-- Does fish a cling to you where it is drawn over your body (drawWorld's
-- fx.drawClinging) rather than with the swarm? Not while the body is hidden.
function fx.clingsOver(a) return a.state == "latched" and fx.overBody == true end

-- One fish's body: its elite crust and tell, its tints, a hit's flash.
function fx.drawEnemyBody(a, t)
    local _, tinted, stand = fx.formArt(a)
    if a.elite == "armoured" then fx.drawEliteCrust(a, t) end
    sprites.tint = fx.statusTint(a) or (stand and fx.STANDIN_TINT[a.type])
        or (tinted and fx.FORM_TINT[a.form]) or nil
    fx.drawSpawnIn(a, t)                      -- a warping fish's body, dissolving in
    drawEnemy(a, t)
    if a.elite then fx.drawEliteTell(a, t) end
    local f = fx.hitFlash[a]
    if f and f > 0 then
        love.graphics.setBlendMode("add")
        sprites.tint = IVORY
        drawEnemy(a, t)
        love.graphics.setBlendMode("alpha")
    end
    local shine, shineA = fx.statusShine(a)
    local sh = shine and fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        sprites.tint = shine
        drawEnemy(a, t, 0, 0, shineA)
        love.graphics.setShader()
    end
    sprites.tint = nil
end

-- The coral arc filling round a clinging fish as its bite comes.
function fx.drawLatchTell(a)
    if not a.latchT then return end
    local k = math.min(1, a.latchT / Attackers.latchBiteOf(a))
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
    fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * 0.7, 1, 0, 0, nil, -math.pi / 2, -math.pi / 2 + 2 * math.pi * k)
end

-- The fish clinging to you, over the grown body and its marker, with the arc
-- of the bite coming: under the enemy shots and the hazards (2026-12-05, the
-- owner's pick: under the body they were lost from the second depth on).
-- Drawn here only, so their light is added once.
function fx.drawClinging(state)
    if not (sprites and fx.overBody and state.aliens) then return end
    local t = now()
    for i = 1, #state.aliens do
        local a = state.aliens[i]
        if a.state == "latched" then
            if a.elite then fx.drawEliteRing(a, t) end
            fx.drawEnemyBody(a, t)
            love.graphics.setBlendMode("add")
            local shine = fx.statusShine(a)
            local sh = shine and fx.recolor()
            if sh then love.graphics.setShader(sh) end
            sprites.tint = sh and shine or nil
            fx.drawEnemyGlow(a, t, "halo")
            fx.drawEnemyGlow(a, t, "glow")
            sprites.tint = nil
            if sh then love.graphics.setShader() end
            love.graphics.setBlendMode("alpha")
            fx.drawLatchTell(a)
            love.graphics.setColor(1, 1, 1, 1)
        end
    end
end

fx.glowGroups = { names = {}, groups = {} }
function fx.glowKey(a) return (fx.formArt(a)) end
function fx.glowKeep(a) return a.state ~= "queued" and not fx.statusShine(a) and not fx.clingsOver(a) end

local function drawAliens(state)
    local aliens = state.aliens
    if not aliens then return end
    local t = now()
    if not sprites then
        for i = 1, #aliens do
            local a = aliens[i]
            if a.state ~= "queued" then
                local c = SHAPE_COLOR[a.type] or CORAL
                love.graphics.setColor(c[1], c[2], c[3], a.state == "warping" and 0.4 or 1)
                love.graphics.rectangle("fill", a.x, a.y, a.w, a.h, 6, 6)
            end
        end
        return
    end
    -- Three passes so draws still batch: glowing tentacles under the bodies,
    -- the bodies (with hit flashes), then the emissive layers, both added.
    local dt = math.min(1 / 30, math.max(0, t - (fx.tentT or t)))
    fx.tentT = t
    fx.tentBegin()
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and a.state ~= "warping" and sprites.entities[fx.formArt(a)].tentacles then
            local tents, defs = fx.updateTentacles(a, t, dt)
            if tents then fx.drawTentacles(tents, defs) end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    -- Under the bodies, each glowing fish's beat aura (music-synced light).
    love.graphics.setBlendMode(ui.splitBlend())
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and a.state ~= "warping" then fx.drawAura(a.cx, a.cy, math.max(a.w, a.h)) end
    end
    love.graphics.setBlendMode("alpha")
    for i = 1, #aliens do
        local a = aliens[i]
        if a.elite and a.state ~= "queued" and a.state ~= "warping" and not fx.clingsOver(a) then fx.drawEliteRing(a, t) end
    end
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and not fx.clingsOver(a) then fx.drawEnemyBody(a, t) end
    end
    fx.drawDying()                                   -- the dead, dissolving (fx.dissolveFrom)
    love.graphics.setBlendMode("add")
    -- The lights, sheet by sheet (the performance pass, 2026-12-04: added
    -- light shows no order, and drawn fish by fish the sheets took turns,
    -- one draw call a fish; 134 of a wave 12 frame's 350).
    local anyStatus = false
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and fx.statusShine(a) then anyStatus = true; break end
    end
    local G = fx.groupInto(fx.glowGroups, aliens, fx.glowKey, fx.glowKeep)
    for _, name in ipairs(G.names) do
        local g = G.groups[name]
        for k = 1, g.n do fx.drawEnemyGlow(g[k], t, "halo") end
        for k = 1, g.n do fx.drawEnemyGlow(g[k], t, "glow") end
    end
    -- Statused fish: their lights burn the status colour.
    local sh = anyStatus and fx.recolor()
    if anyStatus then
        if sh then love.graphics.setShader(sh) end
        for i = 1, #aliens do
            local a = aliens[i]
            local shine = a.state ~= "queued" and not fx.clingsOver(a) and fx.statusShine(a)
            if shine then
                sprites.tint = sh and shine or nil
                fx.drawEnemyGlow(a, t, "halo")
                fx.drawEnemyGlow(a, t, "glow")
            end
        end
        sprites.tint = nil
        if sh then love.graphics.setShader() end
    end
    love.graphics.setBlendMode("alpha")
    -- The Vent Field's vents (attackers.lua).
    if state.vents then fx.drawVents(state, t) end
    -- The Cold Seep's columns (attackers.lua).
    if state.seeps then fx.drawSeeps(state, t) end
    -- The Ghost Net (attackers.lua).
    if state.net then fx.drawNet(state, t) end
    -- The Electric Rays' lines of current, edge to edge (attackers.lua).
    for _, L in ipairs(state.rayLines or {}) do fx.drawRayLine(L, state.world, t) end
    -- The Shieldbacks' shells, over everything of theirs (the tentacles too),
    -- and each Cleaner Wrasse's mending: mint motes crawling to its patient,
    -- the patient ringed (interim, on the art-pixel grid, until its art).
    for i = 1, #aliens do
        local a = aliens[i]
        if a.type == "shieldback" and a.face and a.state ~= "queued" and a.state ~= "warping" then fx.drawShell(a, t) end
        if a.type == "coiler" then fx.drawCoil(a, t) end
        if a.champion then fx.drawChampionLight(a, t); fx.drawChampionTell(a, t) end
        if a.rayT then                                       -- (an Electric Ray charging: sparks round it)
            local k = 1 - a.rayT / Attackers.RAY.CHARGE
            love.graphics.setColor(0.31, 0.85, 1, 0.4 + 0.6 * k)
            fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * (0.9 - 0.25 * k), 1, 2, math.floor(t * 20))
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.3 + 0.6 * k)
            fx.tellLine(a.cx - a.w, a.cy + a.h / 2, a.cx + a.w, a.cy + a.h / 2, 1, 1, math.floor(t * 30))
        end
        if a.carrier and a.state == "carrier" and a.maxHp then   -- (a carrier's health, over it: the chase)
            local S = Sprites.SCALE
            local bw, by = math.max(a.w, 60), a.cy - a.h / 2 - 4 * S
            local bx = a.cx - bw / 2
            love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.85)
            love.graphics.rectangle("fill", fx.tellSnap(bx - S), fx.tellSnap(by - S), bw + 2 * S, 3 * S)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            love.graphics.rectangle("fill", fx.tellSnap(bx), fx.tellSnap(by), math.max(S, bw * math.max(0, a.hp / a.maxHp)), S)
        end
        if a.state == "latched" and not fx.clingsOver(a) then fx.drawLatchTell(a) end   -- (its bite coming)
        if a.type == "chainjelly" and a.drift and Attackers.chainLead(a.drift) == a then fx.drawChain(a.drift, t) end
        local pt = a.type == "wrasse" and a.state == "mending" and a.patient
        if pt and not pt.dead then
            local d = math.sqrt((pt.cx - a.cx) ^ 2 + (pt.cy - a.cy) ^ 2)
            if d < Attackers.MEND.NEAR * 1.5 and sprites and sprites:has("mend_motes", "mote") then
                -- Its art (mend_motes, art job 22): motes chained from it to
                -- the patient, each on its own phase, drifting toward it; the
                -- ring scaled round the patient.
                local S = Sprites.SCALE
                local gap = 5 * S
                local nm = math.max(1, math.floor(d / gap))
                local drift = (t * 2.5) % 1
                for m = 0, nm - 1 do
                    local u = math.min(1, (m + drift) / nm)
                    local fr = sprites:frameAt("mend_motes", "mote", t + m * 0.13)
                    local x, y = a.cx + (pt.cx - a.cx) * u, a.cy + (pt.cy - a.cy) * u
                    sprites:draw("mend_motes", "mote", fr, x, y, false, 0.9)
                    love.graphics.setBlendMode("add")
                    sprites:draw("mend_motes", "mote_glow", fr, x, y, false, fx.light.glow)
                    love.graphics.setBlendMode("alpha")
                end
                local rk = math.max(pt.w, pt.h) * 1.25 / (13 * S)
                local fr = sprites:frameAt("mend_motes", "ring", t)
                sprites:drawScaled("mend_motes", "ring", fr, pt.cx, pt.cy, 0, rk, 0.9)
                love.graphics.setBlendMode("add")
                sprites:drawScaled("mend_motes", "ring_glow", fr, pt.cx, pt.cy, 0, rk, fx.light.glow)
                love.graphics.setBlendMode("alpha")
            elseif d < Attackers.MEND.NEAR * 1.5 then
                love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.85)
                fx.tellLine(a.cx, a.cy, pt.cx, pt.cy, 1, 2, fx.tellCrawl(t, 1))
                love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.4 + 0.3 * math.sin(t * 9))
                fx.tellRing(pt.cx, pt.cy, math.max(pt.w, pt.h) * 0.6, 1, 2, fx.tellCrawl(t, 1))
            end
        end
    end
end

-- A charging sniper paints its locked aim: a pulsing line that brightens as
-- the shot approaches.
-- The content pass's telegraphs (research/enemy-design.md 2.8: every threat
-- shows before it lands): a Hookfang's lane, a Riftworm's seam, a
-- Spineburr's fuse.
function fx.drawNewTells(state, a, t)
    local T = fx.TELL
    if a.type == "hookfang" and a.state == "locking" and a.laneX then
        -- Medium: the lane it will rush down, outlined; filled in its last half second.
        local lock = Game.ENEMY_TYPES.hookfang.hook.lock
        local left = a.lock or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / lock, left, t)
        local w, top, bottom = a.w, a.cy + a.h / 2, state.world.h
        local E = fx.EMBER
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(a.laneX - w / 2, top, w, bottom - top)
        end
        -- (Its way: chevrons down the lane, the way it rushes; without the
        -- art, its edges' dashes crawl that way.)
        local chev = fx.tellChevrons(a.laneX, top, a.laneX, bottom, fx.CHEVRON_GAP, t, E, edge)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        local crawl = chev and 0 or fx.tellCrawl(t, 1)
        fx.tellLine(a.laneX - w / 2, top, a.laneX - w / 2, bottom, 3, 2, crawl)
        fx.tellLine(a.laneX + w / 2, top, a.laneX + w / 2, bottom, 3, 2, crawl)
    elseif a.type == "riftworm" and a.state == "rifttell" then
        -- Medium: the column it strikes up, outlined from a crack in the
        -- seabed under you; filled in its last half second.
        local left = a.riftT or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / 1.0, left, t)
        local foot = a.cy + a.h / 2
        local reach = a.fullH or 120
        local x0, x1 = a.cx - a.w / 2, a.cx + a.w / 2
        local E = fx.EMBER
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(x0, foot - reach, a.w, reach)
        end
        -- (Its way: chevrons up the column, the way it strikes.)
        local chev = fx.tellChevrons(a.cx, foot, a.cx, foot - reach, fx.CHEVRON_GAP, t, E, edge)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        local crawl = chev and 0 or fx.tellCrawl(t, -1)
        fx.tellLine(x0, foot, x0, foot - reach, 3, 2, crawl)
        fx.tellLine(x1, foot, x1, foot - reach, 3, 2, crawl)
        fx.tellLine(x0, foot - reach, x1, foot - reach, 1, 1, 0)
        -- The crack: a jagged bright seam on the seabed, wider than the worm
        -- (rift_crack; the vector seam without the art).
        local ca = math.min(1, edge + 0.15)
        if not fx.effectSprite("rift_crack", "tell", sprites and sprites:frameAt("rift_crack", "tell", t), a.cx, foot, 0, 1, ca) then
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], ca)
            fx.tellCrack(a.cx, foot, a.w * 2.4, t)
        end
    elseif a.type == "spineburr" and a.state == "fusing" then
        -- Low: a ring closing on the burr as its fuse burns.
        local fuse = Game.ENEMY_TYPES.spineburr.mine.fuse
        local left = a.fuse or 0
        local k = 1 - left / fuse
        local edge = fx.tellAlpha("low", k, left, t)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], edge)
        fx.tellRing(a.cx, a.cy, a.w * (1.5 - 0.6 * k), 2, 1, 0)
    else
        fx.drawAttackTells(state, a, t)
    end
end

-- The new attackers' telegraphs and attacks (attackers.lua). Each flashes in
-- its last half second (the telegraph rule for special attacks, 2026-11-30).
local function flashing(left, t)
    if settings.reducedMotion or left > 0.5 then return 1 end
    return (math.floor(t * 14) % 2 == 0) and 1 or 0.45
end

-- The warning language (the owner's pick, 2026-12-04: "re-evaluate the
-- indicator to the scale of the attack ... more visually coherent with the
-- rest of the style of the game"). A warning marks where the attack will hit,
-- as loud as the attack is hard to avoid:
--   low     an outline (the Bombardier's ring, the Pulse Jelly's, a mine's)
--   medium  an outline, filled in its last half second (the Hookfang's lane,
--           the Riftworm's column, a flank sweep's lane, the Shadowfin's spot)
--   high    a filled footprint, a bright edge and its direction (the
--           Torchfin's sweep)
-- Ember marks where it hits, amber once its aim is locked; every one flashes
-- in its last half second; dashes crawl the way the attack moves (still, with
-- reduced motion). Drawn on the art-pixel grid (Sprites.SCALE) as stand-ins
-- until the art agent's pixel tiles.
fx.TELL = { fill = { medium = 0.20, high = 0.20 } }   -- (drawn up to three times a frame: under the fish, over the dark)
-- A warning's edge and fill alpha now: tier, k its progress (0 to 1), left
-- its seconds to go.
function fx.tellAlpha(tier, k, left, t)
    local f = flashing(left, t)
    if tier == "high" then return (0.6 + 0.35 * k) * f, (0.08 + fx.TELL.fill.high * k) * f end
    if tier == "medium" then return (0.45 + 0.4 * k) * f, (left <= 0.5 and fx.TELL.fill.medium or 0) * f end
    return (0.3 + 0.35 * k) * f, 0
end
-- How far the dashes have crawled (art pixels), dir +1 or -1; none with reduced motion.
function fx.tellCrawl(t, dir)
    if settings.reducedMotion then return 0 end
    return math.floor(t * 12) * -(dir or 1)
end
-- A value on the art-pixel grid.
function fx.tellSnap(v)
    local S = Sprites.SCALE
    return math.floor(v / S + 0.5) * S
end
-- A filled rectangle on the art-pixel grid.
function fx.tellRect(x, y, w, h)
    local x0, y0 = fx.tellSnap(x), fx.tellSnap(y)
    love.graphics.rectangle("fill", x0, y0, fx.tellSnap(x + w) - x0, fx.tellSnap(y + h) - y0)
end
-- A dashed line of art pixels from (x1, y1) to (x2, y2): dash pixels on, gap
-- off (gap 0: solid), shifted by phase pixels.
function fx.tellLine(x1, y1, x2, y2, dash, gap, phase)
    local S = Sprites.SCALE
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return end
    local n = math.floor(len / S)
    local ux, uy = dx / len * S, dy / len * S
    local period = dash + gap
    phase = phase or 0
    if dx ~= 0 and dy ~= 0 then
        for i = 0, n do
            if gap == 0 or (i + phase) % period < dash then
                love.graphics.rectangle("fill", fx.tellSnap(x1 + ux * i - S / 2), fx.tellSnap(y1 + uy * i - S / 2), S, S)
            end
        end
        return
    end
    -- Level or upright (a lane, a column's edge): each dash's art pixels,
    -- a whole art pixel apart on the grid, as one rectangle, the same
    -- pixels in a third of the draws (the frame benchmark, 2026-12-05: a
    -- wave of flank sweeps drew 6,800 squares a frame here).
    local from = nil
    for i = 0, n + 1 do
        local on = i <= n and (gap == 0 or (i + phase) % period < dash)
        if on then
            if not from then from = i end
        elseif from then
            local xa, ya = fx.tellSnap(x1 + ux * from - S / 2), fx.tellSnap(y1 + uy * from - S / 2)
            local xb, yb = fx.tellSnap(x1 + ux * (i - 1) - S / 2), fx.tellSnap(y1 + uy * (i - 1) - S / 2)
            local x, y = math.min(xa, xb), math.min(ya, yb)
            love.graphics.rectangle("fill", x, y, math.max(xa, xb) - x + S, math.max(ya, yb) - y + S)
            from = nil
        end
    end
end
-- A dashed ellipse of art pixels (rx, ry; ry nil: a ring), from angle a0 to a1.
-- A champion in its own art (art job 25), lit as the jelly boss's bell is
-- (fx.drawJellyBellArt): its body washed in the beat's hue, strobing, its
-- glow haloed a pixel round in the opposite hue, so its patterns change
-- with the music.
fx.champTint = { { 1, 1, 1 }, { 1, 1, 1 } }
function fx.drawChampionLight(a, t)
    if a.state == "queued" or a.state == "warping" then return end
    local name, anim, frame, x, y, _, rot = fx.enemyPose(a, t)
    if not name or name ~= a.champArt then return end
    local L, k = fx.light, fx.strobeK()
    local hue = L.hue + t * 0.05
    local c1, c2 = fx.champTint[1], fx.champTint[2]
    c1[1], c1[2], c1[3] = fx.rainbow(hue)
    c2[1], c2[2], c2[3] = fx.rainbow(hue + 0.5)
    love.graphics.setBlendMode("add")
    sprites.tint = c1
    sprites:drawScaled(name, anim, frame, x, y, rot or 0, 1, math.min(1, 0.1 + 0.3 * L.beat * k))
    if sprites:has(name, anim .. "_glow") then
        local px = Sprites.SCALE
        sprites.tint = c2
        for _, o in ipairs(fx.HALO4) do
            sprites:drawScaled(name, anim .. "_glow", frame, x + o[1] * px, y + o[2] * px, rot or 0, 1, 0.45 * L.glow)
        end
    end
    sprites.tint = nil
    love.graphics.setBlendMode("alpha")
end

-- A champion's tells (champions.lua), on the art-pixel grid: the
-- Bellwether's toll a coral ring drawing in on it; the Tyrant's flare its
-- fan's lines brightening toward the creature; its lunge the lane in coral
-- chevrons, crawling the way it will come.
function fx.drawChampionTell(a, t)
    local r = math.max(a.w, a.h)
    if a.tollT then
        local k = 1 - a.tollT / Champions.TOLL.TELL
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.4 + 0.6 * k)
        fx.tellRing(a.cx, a.cy, r * (1.6 - 0.8 * k), 2, 1, fx.tellCrawl(t, 1))
    elseif a.flareT and game then
        local k = 1 - a.flareT / Champions.FLARE.TELL
        local px, py = game.player.x + game.player.w / 2, game.player.y + game.player.h / 2
        local aim = math.atan2(py - a.cy, px - a.cx)
        local F = Champions.FLARE
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.25 + 0.6 * k)
        for i = 1, F.BOLTS do
            local ang = aim + (i - (F.BOLTS + 1) / 2) * F.SPREAD
            fx.tellLine(a.cx, a.cy, a.cx + math.cos(ang) * 260, a.cy + math.sin(ang) * 260, 1, 3, fx.tellCrawl(t, 1))
        end
    elseif a.state == "lungetell" and a.lungeAim then
        local k = 1 - a.lungeT / Champions.LUNGE.TELL
        local x2, y2 = a.cx + math.cos(a.lungeAim) * 1400, a.cy + math.sin(a.lungeAim) * 1400
        if not fx.tellChevrons(a.cx, a.cy, x2, y2, 10, t, CORAL, 0.5 + 0.5 * k) then
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
            fx.tellLine(a.cx, a.cy, x2, y2, 2, 2, fx.tellCrawl(t, 1))
        end
    end
end

-- The Vent Field's vents (attackers.lua Attackers.VENT), interim on the
-- art-pixel grid until their art: each mouth a mound on the seabed; a
-- rumble its column marked in coral dashes, bubbles rising up it and the
-- mouth brightening; an eruption a column of scalding water, amber and
-- ivory, its edges wavering, to the top of the water.
-- The Whale Fall's carcass (attackers.lua Attackers.WHALE; art job 29):
-- its pivot on the seabed, its mats' light additive; bitten once a bite.
function fx.drawCarcass(state, t)
    local c = state.carcass
    if not (sprites and sprites:has("whale_fall", "idle")) then return end
    local anim, ft = "idle", t
    if fx.carcassBite and t - fx.carcassBite < sprites:duration("whale_fall", "bitten") then
        anim, ft = "bitten", t - fx.carcassBite
    end
    local f = sprites:frameAt("whale_fall", anim, ft)
    sprites:draw("whale_fall", anim, f, c.x, c.y, c.flip, 1, 0)
    if sprites:has("whale_fall", anim .. "_glow") then
        love.graphics.setBlendMode("add")
        sprites:draw("whale_fall", anim .. "_glow", f, c.x, c.y, c.flip, 0.9 * fx.light.glow, 0)
        love.graphics.setBlendMode("alpha")
    end
end

-- The seabed as seen: the world's bottom less the control bar that covers
-- it (drawFooter, FOOT_H at the HUD's scale), in world units. What sits on
-- the seabed is drawn here, or the bar hides it.
function fx.floorY(W)
    return W.bottom - FOOT_H * (settings.hudScale or 1) * (fx.viewScale or W.scale or 1)
end

-- The Ghost Net (attackers.lua Attackers.NET): a square mesh of art-pixel
-- cords, pale and frayed, its torn holes left open; floats along its top.
function fx.drawNet(state, t)
    local net, N, S = state.net, Attackers.NET, Sprites.SCALE
    local k = state.world.scale or 1
    local mesh = N.MESH * k
    local x0, y0 = net.x - net.w / 2, net.y
    local x1, y1 = x0 + net.w, y0 + net.h
    local holes = {}
    for _, h in ipairs(net.holes) do holes[#holes + 1] = { h.x - h.half, h.x + h.half } end
    table.sort(holes, function(a, b) return a[1] < b[1] end)
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.06)
    love.graphics.rectangle("fill", fx.tellSnap(x0), fx.tellSnap(y0), net.w, net.h)
    -- The upright cords.
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.42)
    local x = x0
    while x <= x1 do
        if not Attackers.netHole(net, x) then
            love.graphics.rectangle("fill", fx.tellSnap(x), fx.tellSnap(y0), S, fx.tellSnap(y1) - fx.tellSnap(y0))
        end
        x = x + mesh
    end
    -- The level cords, broken where it is torn.
    local y = y0
    while y <= y1 do
        local from = x0
        for _, h in ipairs(holes) do
            if h[2] > from and h[1] < x1 then
                if h[1] > from then love.graphics.rectangle("fill", fx.tellSnap(from), fx.tellSnap(y), fx.tellSnap(h[1]) - fx.tellSnap(from), S) end
                from = math.max(from, h[2])
            end
        end
        if from < x1 then love.graphics.rectangle("fill", fx.tellSnap(from), fx.tellSnap(y), fx.tellSnap(x1) - fx.tellSnap(from), S) end
        y = y + mesh
    end
    -- The head rope and its floats.
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", fx.tellSnap(x0), fx.tellSnap(y0) - S, fx.tellSnap(x1) - fx.tellSnap(x0), S)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85)
    local fx0 = x0
    while fx0 <= x1 do
        love.graphics.rectangle("fill", fx.tellSnap(fx0) - S, fx.tellSnap(y0 + math.sin(t * 1.6 + fx0 * 0.02) * S) - 2 * S, 2 * S, 2 * S)
        fx0 = fx0 + mesh * 4
    end
end

-- The Cold Seep's columns (attackers.lua Attackers.SEEP): a faint column of
-- water from the seabed as seen to the top, bubbles of an art pixel or two
-- rising up it, wobbling, faster near the seabed; a mound at its foot.
function fx.drawSeeps(state, t)
    local W, Sp, S = state.world, Attackers.SEEP, Sprites.SCALE
    local half = Sp.WIDTH * (W.scale or 1) / 2
    local floor = fx.floorY(W)
    for i, c in ipairs(state.seeps) do
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.09)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half), W.top, half * 2, floor - W.top)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.3)
        fx.tellLine(c.x - half, floor, c.x - half, W.top, 1, 4, fx.tellCrawl(t, 1))
        fx.tellLine(c.x + half, floor, c.x + half, W.top, 1, 4, fx.tellCrawl(t, 1))
        love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half * 0.7), fx.tellSnap(floor - 2 * S), half * 1.4, 2 * S)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half * 0.4), fx.tellSnap(floor - 3 * S), half * 0.8, S)
        for b = 0, 29 do
            local speed = 0.18 + 0.05 * (b % 4)
            local u = (t * speed + b * 0.0337 + c.phase) % 1
            local y = floor - u * (floor - W.top)
            local x = c.x + math.sin(t * 2.3 + b * 1.7 + c.phase) * half * 0.6
            local big = b % 3 == 0
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.8 * (1 - u * 0.5))
            if big then
                love.graphics.rectangle("line", fx.tellSnap(x) + 0.5, fx.tellSnap(y) + 0.5, 2 * S - 1, 2 * S - 1)
            else
                love.graphics.rectangle("fill", fx.tellSnap(x), fx.tellSnap(y), S, S)
            end
        end
    end
end

function fx.drawVents(state, t)
    local W, V, S = state.world, Attackers.VENT, Sprites.SCALE
    local half = V.WIDTH / 2
    local floor = fx.floorY(W)
    for i, v in ipairs(state.vents) do
        local glow = (v.phase == "rumble") and (1 - v.t / V.RUMBLE) or ((v.phase == "erupt") and 1 or 0.15)
        -- The mouth.
        love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
        love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.8), fx.tellSnap(floor - 3 * S), half * 1.6, 3 * S)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 + 0.65 * glow)
        love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.35), fx.tellSnap(floor - 4 * S), half * 0.7, S)
        if v.phase == "rumble" then
            local k = 1 - v.t / V.RUMBLE
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.35 + 0.55 * k)
            fx.tellLine(v.x - half, W.bottom, v.x - half, W.top, 2, 3, fx.tellCrawl(t, -1))
            fx.tellLine(v.x + half, W.bottom, v.x + half, W.top, 2, 3, fx.tellCrawl(t, -1))
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
            for b = 0, 5 do
                local u = ((t * (0.6 + 0.2 * b) + b * 0.37 + i * 0.13) % 1) * k
                local bx = v.x + math.sin(t * 3 + b * 2.1) * half * 0.5
                love.graphics.rectangle("fill", fx.tellSnap(bx), fx.tellSnap(floor - u * (floor - W.top) * 0.6), S, S)
            end
        elseif v.phase == "erupt" then
            local k = math.min(1, (V.ERUPT - v.t) / 0.15, v.t / 0.25)
            love.graphics.setBlendMode("add")
            for row = W.top, W.bottom, 4 * S do
                local wob = math.sin(row * 0.05 + t * 14) * S * 1.5
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 * k)
                love.graphics.rectangle("fill", fx.tellSnap(v.x - half + wob), fx.tellSnap(row), V.WIDTH, 4 * S)
                love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.45 * k)
                love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.35 - wob), fx.tellSnap(row), half * 0.7, 4 * S)
            end
            love.graphics.setBlendMode("alpha")
        end
    end
end

-- An Electric Ray's line of current (attackers.lua Attackers.RAY): the
-- hand-drawn lightning (bolt) chained edge to edge, flickering, over a cyan
-- glow: a hazard across the whole water, dashed through.
function fx.drawRayLine(L, W, t)
    local x1, x2, y = W.left, W.right, L.y
    local n = 14
    local seed = math.floor(t * 14)
    local pts = {}
    for s = 0, n do
        local u = s / n
        local jy = (s == 0 or s == n) and 0 or math.sin(seed * 5.3 + s * 9.7) * 7
        pts[#pts + 1] = x1 + (x2 - x1) * u
        pts[#pts + 1] = y + jy
    end
    love.graphics.setBlendMode("add")
    love.graphics.setLineWidth(12)
    love.graphics.setColor(0.31, 0.85, 1, 0.22 + 0.1 * fx.flickerK() * math.sin(t * 40))
    love.graphics.line(pts)
    love.graphics.setLineWidth(4)
    love.graphics.setColor(0.31, 0.85, 1, 0.45)
    love.graphics.line(pts)
    love.graphics.setLineWidth(1)
    love.graphics.setBlendMode("alpha")
    if sprites and sprites:has("bolt") then
        fx.drawBolt({ x1 = x1, y1 = y, x2 = x2, y2 = y, t0 = seed / 14 }, pts, (t * 7) % 0.5, t)
    else
        love.graphics.setColor(0.9, 0.97, 1, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.line(pts)
        love.graphics.setLineWidth(1)
    end
end

-- A Chain pair's current (attackers.lua Attackers.CHAIN): live, the
-- hand-drawn lightning (bolt) chained between them, flickering; dim, a
-- dotted violet line where it will be (brightening through its first
-- warning). Nothing once one end is eaten.
function fx.drawChain(D, t)
    if D.broken then return end
    for _, sg in ipairs(Attackers.chainSegments(D)) do      -- (an elder's three: two currents)
        fx.drawChainSegment(D, sg[1].cx, sg[1].cy, sg[2].cx, sg[2].cy, t)
    end
end

function fx.drawChainSegment(D, x1, y1, x2, y2, t)
    if Attackers.chainLive(D) then
        local pts = { x1, y1 }
        for s = 1, 5 do
            local u = s / 6
            local seed = math.floor(t * 14)
            pts[#pts + 1] = x1 + (x2 - x1) * u + math.sin(seed * 7.1 + s * 3.3) * 6
            pts[#pts + 1] = y1 + (y2 - y1) * u + math.sin(seed * 5.3 + s * 9.7) * 10
        end
        pts[#pts + 1], pts[#pts + 2] = x2, y2
        local arc = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, t0 = math.floor(t * 14) / 14 }
        -- (A hazard line: a cyan glow under the bolt so it stands out of a
        -- crowded formation.)
        love.graphics.setBlendMode("add")
        love.graphics.setLineWidth(10)
        love.graphics.setColor(0.31, 0.85, 1, 0.28 + 0.12 * fx.flickerK() * math.sin(t * 40))
        love.graphics.line(pts)
        love.graphics.setLineWidth(4)
        love.graphics.setColor(0.31, 0.85, 1, 0.45)
        love.graphics.line(pts)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
        if sprites and sprites:has("bolt") then
            fx.drawBolt(arc, pts, (t * 7) % 0.5, t)
        else
            love.graphics.setColor(0.9, 0.97, 1, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.line(pts)
            love.graphics.setLineWidth(1)
        end
    else
        local C = Attackers.CHAIN
        local warm = (D.t < C.WARN) and (D.t / C.WARN) or 0.4
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.25 + 0.5 * warm)
        fx.tellLine(x1, y1, x2, y2, 1, 2, fx.tellCrawl(t, 1))
    end
end

-- The sheets a Coiler's body plays its segments and its tail from: its
-- form's body, as its head picks its art (fx.formSheet), the base's for an
-- animation that lacks; the Great Coiler keeps the base's.
function fx.coilBody(a)
    local body = fx.formSheet("coiler_body", a.champArt and 1 or a.form)
    return fx.sheet(body, "segment"), fx.sheet(body, "tail")
end

-- A Coiler (attackers.lua Attackers.COIL), interim on the art-pixel grid:
-- rearing, a coral ring pulsing round it; ringing the creature, the ring it
-- closes along (coral dashes crawling its way, brighter as it tightens) and
-- its body trailing round behind its head; dazed, a few stars of ivory.
function fx.drawCoil(a, t)
    local s = a.state
    if s == "coilrear" then
        local k = 1 - (a.rearT or 0) / Attackers.COIL.REAR
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
        fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * (0.9 - 0.3 * k), 2, 1, 0)
    elseif s == "coiling" and a.ringR then
        local k = 1 - a.ringR / math.max(1, a.ringR0 or a.ringR)
        local S = Sprites.SCALE
        -- (A hard attack, loudly warned: two rows of dashes, brightening
        -- as it closes.)
        -- (One row of dashes: the body makes it loud. The benchmark, 2026-12-04:
        -- two rows and a body a segment every 2 art px cost the frames a
        -- Coiler rang in, about 4 ms at their slowest.)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.6 + 0.4 * k)
        fx.tellRing(a.ringX, a.ringY, a.ringR, 3, 2, fx.tellCrawl(t, a.coilDir or 1))
        -- Its body from its art (coiler_body, art job 23, or its form's
        -- coiler_body_adult or _elder when drawn): segments laid round the
        -- ring behind the head (the first meta.neck art px back, then one
        -- every meta.link), each turned along the ring, its light phased down
        -- the coil, then the tail; a champion's at its size.
        if sprites and sprites:has("coiler_body", "segment") then
            local ents = sprites.entities
            local kk = a.drawK or 1
            local head = ents[fx.formArt(a)]
            local neck = (head and head.meta.neck or ents.coiler and ents.coiler.meta.neck or 10) * S * kk
            local own = a.champArt and ents[a.champArt]            -- (the Great Coiler's own head: its spacing, job 25)
            if own then
                kk = own.meta.bodyK or kk
                neck = (own.meta.neck or 22) * S
            end
            local seg, tail = fx.coilBody(a)
            local link = (ents[seg].meta.link or ents.coiler_body.meta.link or 4) * S * kk
            local dir = a.coilDir or 1
            local run = math.min(a.ringR * 4.4, 2 * math.pi * a.ringR - neck)
            local count = math.max(4, math.floor((run - neck) / link))
            local base = sprites:frameAt(seg, "segment", t)
            local nf = #ents[seg].anims.segment.quads
            for i = count, 0, -1 do
                local along = neck + i * link
                local ang = a.coilA - dir * along / math.max(1, a.ringR)
                local x, y = a.ringX + math.cos(ang) * a.ringR, a.ringY + math.sin(ang) * a.ringR
                local rot = ang + dir * math.pi / 2 + math.pi / 2     -- (its up toward the head, along the ring)
                local anim = (i == count) and "tail" or "segment"
                local sheet = (i == count) and tail or seg
                local fr = (anim == "tail") and 1 or ((base - 1 + i) % nf + 1)
                sprites:drawScaled(sheet, anim, fr, x, y, rot, kk, 1)
                local glow = ents[sheet].anims[anim].glow
                if glow then
                    love.graphics.setBlendMode("add")
                    sprites:drawScaled(sheet, glow, fr, x, y, rot, kk, fx.light.glow)
                    love.graphics.setBlendMode("alpha")
                end
            end
            return
        end
        -- Its body: segments trailing back round the ring from its head,
        -- thick near the head, banded amber.
        local n = math.max(10, math.floor(a.ringR * 4.4 / (3 * S)))
        local stepA = math.min(0.34, 3 * S / math.max(1, a.ringR))
        for i = 1, n do
            local ang = a.coilA - (a.coilDir or 1) * i * stepA
            local x, y = a.ringX + math.cos(ang) * a.ringR, a.ringY + math.sin(ang) * a.ringR
            local c = (i % 4 == 0) and AMBER or IVORY
            love.graphics.setColor(c[1], c[2], c[3], 0.95 * (1 - 0.6 * i / n))
            local sz = S * ((i < n * 0.6) and 3 or 2)
            love.graphics.rectangle("fill", fx.tellSnap(x - sz / 2), fx.tellSnap(y - sz / 2), sz, sz)
        end
    elseif s == "coildazed" then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.8)
        for i = 0, 2 do
            local ang = t * 4 + i * 2.1
            local S = Sprites.SCALE
            love.graphics.rectangle("fill", fx.tellSnap(a.cx + math.cos(ang) * 16 - S / 2), fx.tellSnap(a.cy - 18 + math.sin(ang) * 5 - S / 2), S, S)
        end
    end
end

-- A Shieldback's shell (game.lua Game.SHIELD), on the art-pixel grid: a
-- thick arc over its face, the way it turns, pale nacre with a teal rim that
-- flashes when a glob glances off it (fx.shellFlash). Interim, until its art
-- (art/QUEUE.md).
fx.shellFlash = setmetatable({}, { __mode = "k" })
function fx.drawShell(a, t)
    if sprites and sprites:has("shieldback", "cracked") then return end   -- (its shell, cracked or not, is in its art)
    if (a.shellOpen or 0) > 0 then                       -- (cracked open: a few shards, dim)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.35)
        fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * 0.78, 1, 3, 0, nil, a.face - Game.SHIELD.ARC, a.face + Game.SHIELD.ARC)
        return
    end
    if sprites and sprites:has("shieldback", "idle") then return end   -- (its shell is in its art now)
    local A = Game.SHIELD.ARC
    local chips = a.shellChips or 0
    local r = math.max(a.w, a.h) * 0.78
    local f = fx.shellFlash[a]
    local k = f and math.max(0, 1 - (t - f) / 0.18) or 0
    for layer = 0, 2 do
        local c = (layer == 1) and IVORY or { 0.31, 0.85, 1 }        -- (the bolts' cyan)
        local alpha = (layer == 1) and 1 or (0.7 + 0.3 * k)
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        -- (chipped: gaps open in it as it nears cracking)
        local crack = Game.shellCrack(a)
        local gap = (chips >= crack * 0.6) and 2 or ((chips >= crack * 0.3) and 1 or 0)
        fx.tellRing(a.cx, a.cy, r + layer * Sprites.SCALE, (gap > 0) and 3 or 1, gap, layer, nil, a.face - A, a.face + A)
    end
end

function fx.tellRing(cx, cy, rx, dash, gap, phase, ry, a0, a1)
    local S = Sprites.SCALE
    ry, a0, a1 = ry or rx, a0 or 0, a1 or 2 * math.pi
    local n = math.max(8, math.floor(math.abs(a1 - a0) * math.max(rx, ry) / S))
    local period = dash + gap
    phase = phase or 0
    for i = 0, n do
        if gap == 0 or (i + phase) % period < dash then
            local a = a0 + (a1 - a0) * i / n
            love.graphics.rectangle("fill", fx.tellSnap(cx + math.cos(a) * rx - S / 2), fx.tellSnap(cy + math.sin(a) * ry - S / 2), S, S)
        end
    end
end
-- A filled wedge from (cx, cy), angles a0 to a1, out to len.
function fx.tellWedge(cx, cy, a0, a1, len)
    local pts = { cx, cy }
    local n = 14
    for i = 0, n do
        local a = a0 + (a1 - a0) * i / n
        pts[#pts + 1] = cx + math.cos(a) * len
        pts[#pts + 1] = cy + math.sin(a) * len
    end
    love.graphics.polygon("fill", pts)
end
-- An effect sprite's frame (art/QUEUE.md job 18, hand-drawn): its body at
-- alpha, then its light added (its baked halo and its glow) at the depth's
-- light; k scales it, flipY mirrors it across its row. False without the art.
function fx.effectSprite(name, anim, frame, x, y, rot, k, alpha, flipY)
    if not (sprites and sprites:has(name, anim)) then return false end
    sprites:drawScaled(name, anim, frame, x, y, rot or 0, k or 1, alpha, false, flipY)
    local glow = anim .. "_glow"
    if sprites:has(name, glow) then
        love.graphics.setBlendMode("add")
        local L = fx.light
        if (k or 1) == 1 and not flipY then sprites:drawHalo(name, glow, frame, x, y, false, L.halo * (alpha or 1), rot) end
        sprites:drawScaled(name, glow, frame, x, y, rot or 0, k or 1, L.glow * (alpha or 1), false, flipY)
        love.graphics.setBlendMode("alpha")
    end
    return true
end
-- Direction chevrons (tell_chevron) from (x1, y1) toward (x2, y2), every gap
-- art pixels, crawling that way as the dashes do (still, with reduced
-- motion); tinted c (the art is neutral, so the tint multiplies). False
-- without the art.
function fx.tellChevrons(x1, y1, x2, y2, gap, t, c, alpha)
    if not (sprites and sprites:has("tell_chevron", "mark")) then return false end
    local S = Sprites.SCALE
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return true end
    local ux, uy = dx / len, dy / len
    local rot = math.atan2(dy, dx)
    local f = sprites:frameAt("tell_chevron", "mark", t)
    local off = settings.reducedMotion and 0 or (-fx.tellCrawl(t, 1) % gap) * S
    sprites.tint = c
    for d = off + gap * S / 2, len - S, gap * S do
        sprites:draw("tell_chevron", "mark", f, fx.tellSnap(x1 + ux * d), fx.tellSnap(y1 + uy * d), false, alpha, rot)
    end
    sprites.tint = nil
    return true
end
-- The same along an arc round (cx, cy) at radius r, from angle a0 to a1,
-- pointing the way it runs.
function fx.tellChevronArc(cx, cy, r, a0, a1, gap, t, c, alpha)
    if not (sprites and sprites:has("tell_chevron", "mark")) then return false end
    local S = Sprites.SCALE
    local span = math.abs(a1 - a0) * r
    local dir = (a1 >= a0) and 1 or -1
    local f = sprites:frameAt("tell_chevron", "mark", t)
    local off = settings.reducedMotion and 0 or (-fx.tellCrawl(t, 1) % gap) * S
    sprites.tint = c
    for d = off + gap * S / 2, span - S, gap * S do
        local a = a0 + dir * d / r
        sprites:draw("tell_chevron", "mark", f, fx.tellSnap(cx + math.cos(a) * r), fx.tellSnap(cy + math.sin(a) * r), false, alpha,
            a + dir * math.pi / 2)
    end
    sprites.tint = nil
    return true
end
fx.CHEVRON_GAP = 12                                  -- art px between direction chevrons

-- A crack: a jagged seam of art pixels w wide, centred on (cx, y), flickering.
function fx.tellCrack(cx, y, w, t)
    local S = Sprites.SCALE
    local n = math.floor(w / S)
    local flick = settings.reducedMotion and 0 or math.floor(t * 10)
    for i = 0, n do
        local h = ((i * 7 + flick) % 3 == 0) and 2 or 1
        love.graphics.rectangle("fill", fx.tellSnap(cx - w / 2 + i * S), fx.tellSnap(y) - h * S, S, h * S)
    end
end

function fx.drawAttackTells(state, a, t)
    local A = Attackers
    local E = fx.EMBER
    if a.type == "torchfin" and a.beamT and a.beamAim then
        -- High: the whole wedge it will sweep (centred on its aim, following
        -- you until it locks), filling as it charges; the edge it starts from
        -- bright, amber once locked; dashes running the way it will sweep.
        local Bm = A.BEAM
        local k = 1 - a.beamT / Bm.CHARGE
        local locked = a.beamT <= Bm.LOCK
        local half = (((a.form or 1) >= 2) and Bm.ADULT_SWEEP or Bm.SWEEP) / 2
        local dir = a.beamDir or 1
        local a0, a1 = a.beamAim - dir * half, a.beamAim + dir * half
        local len = Bm.LEN
        local edge, fill = fx.tellAlpha("high", k, a.beamT, t)
        love.graphics.setColor(E[1], E[2], E[3], fill)
        fx.tellWedge(a.cx, a.cy, a0, a1, len)
        local c = locked and AMBER or E
        love.graphics.setColor(c[1], c[2], c[3], edge)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a0) * len, a.cy + math.sin(a0) * len, 1, 0, 0)          -- where it starts
        love.graphics.setColor(E[1], E[2], E[3], edge * 0.6)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a1) * len, a.cy + math.sin(a1) * len, 2, 3, 0)          -- where it ends
        love.graphics.setColor(c[1], c[2], c[3], edge * 0.8)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a.beamAim) * len, a.cy + math.sin(a.beamAim) * len, 1, 3, 0)   -- through you
        -- The sweep's way: chevrons along two arcs, from start to end
        -- (without the art, dashes crawling along them).
        local crawl = fx.tellCrawl(t, 1)
        love.graphics.setColor(c[1], c[2], c[3], edge)
        for _, r in ipairs({ 150, 330 }) do
            if not fx.tellChevronArc(a.cx, a.cy, r, a0, a1, fx.CHEVRON_GAP, t, c, edge) then
                love.graphics.setColor(c[1], c[2], c[3], edge)
                if dir > 0 then fx.tellRing(a.cx, a.cy, r, 2, 3, crawl, nil, a0, a1)
                else fx.tellRing(a.cx, a.cy, r, 2, 3, crawl, nil, a1, a0) end
            end
        end
    elseif a.type == "torchfin" and a.sweep and a.beamAng then
        -- The beam, and the rest of its sweep still to come, faintly.
        local sw = a.sweep
        love.graphics.setColor(E[1], E[2], E[3], 0.12)
        fx.tellWedge(a.cx, a.cy, a.beamAng, sw.a1, A.BEAM.LEN)
        local w = A.BEAM.WIDTH
        if sprites and sprites:has("torchfin_beam", "segment") then
            -- The beam in pixels (torchfin_beam): its muzzle at the fish,
            -- segments end to end out to its length, every other one flipped
            -- across the beam so the pour never repeats.
            local S = Sprites.SCALE
            local tile = 16 * S
            local ux, uy = math.cos(a.beamAng), math.sin(a.beamAng)
            local fr = sprites:frameAt("torchfin_beam", "segment", t)
            local i = 0
            for d = tile, A.BEAM.LEN, tile do
                i = i + 1
                fx.effectSprite("torchfin_beam", "segment", fr, a.cx + ux * d, a.cy + uy * d, a.beamAng, 1, 0.85, i % 2 == 0)
            end
            fx.effectSprite("torchfin_beam", "muzzle", sprites:frameAt("torchfin_beam", "muzzle", t), a.cx, a.cy, a.beamAng, 1, 1)
        else
            love.graphics.push()
            love.graphics.translate(a.cx, a.cy)
            love.graphics.rotate(a.beamAng)
            love.graphics.setColor(E[1], E[2], E[3], 0.25)
            love.graphics.rectangle("fill", 0, -w, A.BEAM.LEN, w * 2)
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.85)
            love.graphics.rectangle("fill", 0, -w / 2, A.BEAM.LEN, w)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.95)
            love.graphics.rectangle("fill", 0, -w / 6, A.BEAM.LEN, w / 3)
            love.graphics.pop()
        end
    elseif a.type == "pulsejelly" and a.pulseT then
        -- Low: a ring closing on the jelly as it swells.
        local k = 1 - a.pulseT / A.PULSE.WINDUP
        local edge = fx.tellAlpha("low", k, a.pulseT, t)
        love.graphics.setColor(0.78, 0.56, 1, edge)
        fx.tellRing(a.cx, a.cy, a.w * (2.2 - 1.4 * k), 2, 1, 0)
    elseif a.type == "shadowfin" and a.state == "lurking" and a.spotX then
        -- Medium: its shadow on you, growing; ringed once it holds, filled
        -- with ember in its last half second.
        local k = 1 - a.tell / a.tellTotal
        local rx = 34 * (0.4 + 0.6 * k)
        -- (Its shadow: the ray's shape sharpening as it rises, shadowfin_shadow;
        -- an ellipse without the art.)
        if not fx.effectSprite("shadowfin_shadow", "grow", math.min(4, 1 + math.floor(4 * k)), a.spotX, a.spotY, 0, 1, 0.3 + 0.4 * k) then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.3 + 0.4 * k)
            love.graphics.ellipse("fill", a.spotX, a.spotY, rx, rx * 0.62)
        end
        if a.tellTotal - a.tell >= A.AMBUSH.TRACK then
            local edge, fill = fx.tellAlpha("medium", k, a.tell, t)
            if fill > 0 then
                love.graphics.setColor(E[1], E[2], E[3], fill)
                love.graphics.ellipse("fill", a.spotX, a.spotY, rx + 4, rx * 0.62 + 3)
            end
            love.graphics.setColor(E[1], E[2], E[3], edge)
            fx.tellRing(a.spotX, a.spotY, rx + 4, 2, 1, 0, rx * 0.62 + 3)
        end
    elseif a.type == "bellshell" and a.state ~= "warping" then
        -- Its ward (not an attack): a faint dotted ring, no fill, so it never
        -- competes with a warning.
        love.graphics.setColor(0.7, 0.85, 1, 0.3 + 0.08 * math.sin(t * 3))
        fx.tellRing(a.cx, a.cy, A.WARD.RADIUS, 1, 2, 0)
    elseif a.type == "brooder" and a.swellT then
        local k = 1 - a.swellT / A.BROOD.SWELL
        love.graphics.setColor(0.55, 1, 0.6, fx.tellAlpha("low", k, a.swellT, t))
        fx.tellRing(a.cx, a.cy, a.w * (1.8 - 1.0 * k), 2, 1, 0)
    elseif a.type == "pilferer" and (a.loot or 0) > 0 then
        -- Carrying meat: catch it.
        for k = 1, math.min(3, a.loot) do
            love.graphics.setColor(0.85, 0.25, 0.25, 1)
            love.graphics.circle("fill", a.cx - 8 + (k - 1) * 8, a.cy + a.h / 2 + 4, 3, 8)
        end
        love.graphics.setColor(E[1], E[2], E[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.circle("line", a.cx, a.cy, a.w * 0.9, 20)
    elseif a.state == "sweepwind" then
        -- Medium: the lane it will sweep, across the water at its height,
        -- once a row (its fish share it); dashes running the way it comes.
        local key = math.floor(a.cy / 8)
        local seen = fx.laneSeen
        if seen and seen[key] then return end
        if seen then seen[key] = true end
        local W = state.world
        local left = a.sweepT or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / A.SWEEP.WINDUP, left, t)
        local y0, y1 = a.cy - a.h / 2, a.cy + a.h / 2
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(W.left, y0, W.right - W.left, a.h)
        end
        local dir = (a.slot and a.slot.zone == "left") and 1 or -1
        -- (Its way: chevrons along the lane, the way it comes.)
        local xa, xb = (dir > 0) and W.left or W.right, (dir > 0) and W.right or W.left
        local chev = fx.tellChevrons(xa, a.cy, xb, a.cy, fx.CHEVRON_GAP, t, E, edge)
        local crawl = chev and 0 or fx.tellCrawl(t, dir)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        fx.tellLine(W.left, y0, W.right, y0, 3, 2, crawl)
        fx.tellLine(W.left, y1, W.right, y1, 3, 2, crawl)
    end
end

-- Bombardier sacs: the ring where each will land, and the sac on its arc.
function fx.drawLobs(state)
    local L = Attackers.LOB
    for _, l in ipairs(state.lobs or {}) do
        -- Low (the warning language, 2026-12-04: step out of it): where it
        -- lands, outlined; filled only while its fuse burns.
        local total = L.FLIGHT + L.FUSE
        local k = math.min(1, l.t / total)
        local E = fx.EMBER
        local edge = fx.tellAlpha("low", k, total - l.t, now())
        if l.t >= L.FLIGHT then
            love.graphics.setColor(E[1], E[2], E[3], 0.22 * flashing(total - l.t, now()))
            love.graphics.circle("fill", l.x1, l.y1, l.r, 32)
        end
        love.graphics.setColor(E[1], E[2], E[3], edge)
        fx.tellRing(l.x1, l.y1, l.r, 2, 2, 0)
        local x, y, h = Attackers.lobPos(l)
        if h > 0.5 then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.35)
            love.graphics.ellipse("fill", x, y, 7, 4)
        end
        -- The sac: a lit shot (a magenta glow, an ember rim), never a lump
        -- of meat (research/projectile-clarity.md R4); bombardier_sac's, or
        -- vector circles without the art.
        local art = sprites and sprites:has("bombardier_sac", "fly")
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.6)
        love.graphics.draw(fx.glowTex(), x, y - h, 0, 40 / 32, 40 / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        if art then
            fx.effectSprite("bombardier_sac", "fly", sprites:frameAt("bombardier_sac", "fly", l.t), x, y - h, 0, 1, 1)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
            love.graphics.circle("fill", x, y - h, 10, 14)
            love.graphics.setColor(E[1], E[2], E[3], 1)
            love.graphics.circle("fill", x, y - h, 8, 12)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.circle("fill", x - 1, y - h - 1, 4, 10)
        end
    end
end

local function drawTelegraphs(state)
    local t = now()
    fx.laneSeen = {}                                  -- (a flank sweep's lane: once a row)
    fx.drawLobs(state)
    for _, a in ipairs(state.aliens or {}) do
        fx.drawNewTells(state, a, t)
        if a.charge and a.aimX then
            local dx, dy = a.aimX - a.cx, a.aimY - a.cy
            local len = math.sqrt(dx * dx + dy * dy)
            if len > 1 then
                dx, dy = dx / len, dy / len
                local k = 1 - a.charge / (a.chargeTotal or Game.SNIPER_CHARGE)
                local alpha = (0.3 + 0.6 * k) * flashing(a.charge, t)   -- (its last half second flashes)
                -- An elder's fan draws all three lines.
                local angles = a.fan and { 0, -math.rad(12), math.rad(12) } or { 0 }
                for _, ang in ipairs(angles) do
                    local c, sn = math.cos(ang), math.sin(ang)
                    local ux, uy = dx * c - dy * sn, dx * sn + dy * c
                    if sprites then
                        local rot = math.atan2(-ux, uy)     -- the tile's long axis points south
                        local frame = sprites:frameAt("sniper_telegraph", "pulse", t)
                        for d = 30, 1150, 12 do
                            sprites:draw("sniper_telegraph", "pulse", frame, a.cx + ux * d, a.cy + uy * d, false, alpha, rot)
                        end
                    else
                        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], alpha)
                        love.graphics.line(a.cx, a.cy, a.cx + ux * 1150, a.cy + uy * 1150)
                    end
                end
            end
        end
    end
end

-- A HUD icon name, or its older stand-in while the new art is missing.
local function hudIconName(preferred, fallback)
    if sprites and sprites:has("hud_icons", "icons") and sprites:named("hud_icons", "icons", preferred) then
        return preferred
    end
    return fallback
end

-- Meat tumbles as it sinks; chitin shards pulse with a soft ring. Older art
-- stands in until the meat and shard sprites exist.
local function drawPickups(state)
    local t = now()
    for _, k in ipairs(state.pickups or {}) do
        if k.kind == "shield" then
            local pulse = 0.6 + 0.4 * math.sin(t * 6 + k.phase)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.35 * pulse)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", k.cx, k.cy, 16 + 3 * pulse)
            love.graphics.setLineWidth(1)
            if sprites and sprites:has("chitin_shard", "pulse") then
                sprites:draw("chitin_shard", "pulse", sprites:frameAt("chitin_shard", "pulse", t + k.phase), k.cx, k.cy)
            elseif sprites then
                sprites:draw("hud_icons", "icons", sprites:named("hud_icons", "icons", "deflector_charge"), k.cx, k.cy, false, 0.8 + 0.2 * pulse)
            end
        elseif sprites and k.src and sprites:has("meat_chunks", k.src) then
            -- A chunk of the fish it came from: each piece keeps one of its
            -- type's variants, and only drifts (no tumbling).
            local n = #sprites.entities.meat_chunks.anims[k.src].quads
            sprites:draw("meat_chunks", k.src, math.floor(k.phase * 100) % n + 1, k.cx, k.cy)
        elseif sprites and sprites:has("meat", "tumble") then
            sprites:draw("meat", "tumble", 1, k.cx, k.cy)
        elseif sprites then
            sprites:draw("scrap", "spin", sprites:frameAt("scrap", "spin", t + k.phase), k.cx, k.cy)
        else
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            love.graphics.rectangle("fill", k.cx - 6, k.cy - 6, 12, 12)
        end
    end
end

-- The simulation stores invulnerability as a countdown (0 = vulnerable), so a
-- bare truth test would keep the ship blinking forever: 0 is truthy in Lua.
local function isBlinking(p)
    local inv = p.invulnerable
    if type(inv) == "number" and inv > 0 then
        -- Reduced motion: a steady see-through body instead of a flicker.
        return settings.reducedMotion or math.floor(now() * 9) % 2 == 0
    end
    return false
end

-- The body frame: dash smear, bank, or idle. The art banks left and is
-- mirrored for the right.
playerPose = function(t, art)
    art = art or "interceptor"
    local dashT = dashFx and (t - dashFx.start)
    local dashing = dashT and dashT < sprites:duration(art, "dash_left")
        and math.abs(dashFx.dirX) >= 0.3
    if dashing then
        return "dash_left", sprites:frameAt(art, "dash_left", dashT), dashFx.dirX > 0
    elseif bankDir ~= 0 then
        return "bank_left", sprites:frameAt(art, "bank_left", bankTime), bankDir > 0
    end
    return "idle", sprites:frameAt(art, "idle", t), false
end

-- The sprite entity of the run's creature (the Spitfin's if its art is
-- missing). In a run, once their art exists, its adult form (<art>_adult) in
-- the Twilight and its leviathan form (<art>_leviathan) in the Abyss, as the
-- enemies' forms do (fx.formArt). The title and the roster show the hatchling.
fx.playerForms = {}
playerArt = function(state)
    local c = Creatures.get(state and state.creatureId)
    if not sprites then return "interceptor" end
    local base = (sprites:has(c.art, "idle") and c.art)
        or (c.fallbackArt and sprites:has(c.fallbackArt, "idle") and c.fallbackArt)
    if not base then return "interceptor" end
    local form = (state and state.wave and state.mode and state.mode ~= "title") and Waves.sector(state.wave) or 1
    if form > 1 then
        local names = fx.playerForms[base]
        if not names then
            names = { base, base .. "_adult", base .. "_leviathan" }
            fx.playerForms[base] = names
        end
        for f = form, 2, -1 do
            if sprites:has(names[f], "idle") then return names[f] end
        end
    end
    return base
end

-- The cards that show on the creature's body (mut_<id> art: the cards that
-- kept an old mutation's id), split by layer. Each shows the stage for its
-- tier, or the highest stage drawn so far if that art is still missing.
-- Where a stage 3 drew an old evolution, the card stops at stage 2 until it
-- is redrawn (fx.BODY_STAGE_CAP).
fx.BODY_CARDS = { "pierce", "spread", "twin_cannons", "evasive", "venom_glands", "razor_fins", "feeding_frenzy",
    "rupture_cysts", "lantern_bulb" }
fx.BODY_STAGE_CAP = {}       -- (all seven redrawn as their cards' tier III, 2026-12-03: art/QUEUE.md job 8)
local function mutationLayers(state)
    local under, over = {}, {}
    for _, id in ipairs(fx.BODY_CARDS) do
        local n = state.items and Pool.tier(state, id) or 0
        local name = "mut_" .. id
        if n > 0 and sprites:has(name) then
            local anim
            for s = math.min(n, fx.BODY_STAGE_CAP[id] or 3), 1, -1 do
                if sprites:has(name, "stage" .. s) then anim = "stage" .. s; break end
            end
            if anim then
                local list = (sprites.entities[name].layer == "under") and under or over
                list[#list + 1] = { name = name, anim = anim }
            end
        end
    end
    -- The run's graft (grafts.lua), drawn on as mutations are: graft_<creature>_<path>,
    -- stage1 the path, stage2 its variant a, stage3 its variant b (each
    -- falling back to the path's own while its art is missing).
    local _, path, v = require("grafts").current(state)
    if path then
        local name = "graft_" .. state.creatureId .. "_" .. path
        if sprites:has(name) then
            local want = (v == "a") and "stage2" or ((v == "b") and "stage3" or "stage1")
            local anim = sprites:has(name, want) and want or (sprites:has(name, "stage1") and "stage1" or nil)
            if anim then
                local list = (sprites.entities[name].layer == "under") and under or over
                list[#list + 1] = { name = name, anim = anim }
            end
        end
    end
    return under, over
end

local function drawPlayer(state)
    local p = state.player
    if not p or not p.w then return end
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local alpha = state.swallowed and 0.42 or (isBlinking(p) and 0.35 or 1)   -- (swallowed: through its skin)
    local t = now()

    if not sprites then
        drawShipShape(cx, cy, alpha)
        return
    end

    local art = playerArt(state)
    local anim, frame, flip = playerPose(t, art)
    local rig = (fx.rig and fx.rig.art == art) and fx.rig or nil
    if rig then
        -- Swimming: the body, its wake and its mutations bent along the spine,
        -- in the swim frames (the bank and dash-smear frames were drawn for an
        -- upright creature; the spine does that work now).
        anim, frame, flip = "idle", sprites:frameAt(art, "idle", t), false
        local under, over = mutationLayers(state)
        fx.drawRigMutations(rig, anim, frame, flip, under, t, alpha)
        fx.fillRigMesh(rig, rig.mesh, anim, frame, flip)
        love.graphics.setColor(1, 1, 1, alpha)
        love.graphics.draw(rig.mesh)
        local e = sprites.entities[art]
        -- Its light, added: the halo first, then the glow itself, in its
        -- leading family's colour (fx.familyGlow); at rank 6 that family's
        -- pattern, and two or more complete: each one's, overlapping.
        local famSh = fx.familyGlow(state)
        local layers = fx.glowPatterns(state, art, anim)
        if #layers < 2 then
            local glow = fx.glowPattern(state, art, anim) or (e.anims[anim] and e.anims[anim].glow)   -- (rank 6: its pattern)
            layers = glow and { { row = glow } } or {}
        end
        if #layers > 0 and rig.glowMesh then
            love.graphics.setBlendMode("add")
            -- (Overlapping, they share the light: each pattern 1/sqrt(n), each
            -- halo 1/n, so four do not wash the body out white.)
            local n = #layers
            local gk, hk = 1 / math.sqrt(n), 1 / n
            for _, L in ipairs(layers) do
                local sh = famSh
                if L.fam then                                -- (each its own colour, at rank 6's share)
                    sh = ui.shader("familyGlow", fx.FAMILY_GLOW_SHADER)
                    if sh then
                        local c = fx.glowColor(L.fam)
                        sh:send("fam", { c[1], c[2], c[3] })
                        sh:send("k", fx.FAMILY_GLOW[6])
                    end
                end
                love.graphics.setShader(sh)
                local a = alpha * (L.a or 1)
                if rig.haloMesh then
                    fx.fillRigMesh(rig, rig.haloMesh, L.row, frame, flip)
                    love.graphics.setColor(1, 1, 1, 0.5 * a * hk)
                    love.graphics.draw(rig.haloMesh)
                end
                fx.fillRigMesh(rig, rig.glowMesh, L.row, frame, flip)
                love.graphics.setColor(1, 1, 1, 0.95 * a * gk)
                love.graphics.draw(rig.glowMesh)
            end
            love.graphics.setShader()
            love.graphics.setBlendMode("alpha")
        end
        local mx, my = fx.rigPoint(rig, e.ax, e.ay, flip)
        if fx.levelGlow > 0 then fx.drawBodyLight(rig, art, anim, frame, mx, my) end
        if state.gorgeReady then
            local pulse = 0.5 + 0.5 * math.sin(t * 10)
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.4 + 0.4 * pulse)
            love.graphics.setLineWidth(3)
            love.graphics.circle("line", mx, my, 30 + 4 * pulse)
            love.graphics.setLineWidth(1)
        end
        fx.drawRigMutations(rig, anim, frame, flip, over, t, alpha)
        -- (This frame's pose, for CREATURE MARKER's redraw over everything:
        -- fx.drawCreatureMarker.)
        local M = fx.markPose
        M.n, M.rig, M.anim, M.frame, M.flip, M.over, M.t, M.alpha = fx.drawNo, rig, anim, frame, flip, over, t, alpha
        M.famSh, M.shield = famSh, false
        if (state.shields or 0) > 0 and sprites:has("deflector", "pulse") then
            if not rig.shieldMesh then
                rig.shieldMesh = love.graphics.newMesh((rig.chain.n + 2) * 2, "strip", "stream")
                rig.shieldMesh:setTexture(sprites.entities.deflector.image)
            end
            fx.fillShieldMesh(rig, rig.shieldMesh, sprites:frameAt("deflector", "pulse", t))
            love.graphics.setColor(1, 1, 1, 0.9)
            love.graphics.draw(rig.shieldMesh)
            M.shield = true
        end
        return
    end
    -- The whole creature hovers and leans into its swimming.
    local bob, lean = fx.pose(p, t, 2)
    love.graphics.push()
    love.graphics.translate(cx, cy + bob)
    love.graphics.rotate(lean)
    love.graphics.translate(-cx, -cy)
    if anim ~= "idle" and sprites:has(art, "flame") then
        sprites:draw(art, "flame", sprites:frameAt(art, "flame", t), cx, cy, flip, alpha)
    end

    -- Mutations grow at the body's sockets, under or over it.
    local under, over = mutationLayers(state)
    local function grow(list)
        for _, m in ipairs(list) do
            sprites:drawMutation(art, anim, frame, cx, cy, flip,
                m.name, m.anim, sprites:frameAt(m.name, m.anim, t), alpha)
        end
    end
    grow(under)
    sprites:draw(art, anim, frame, cx, cy, flip, alpha)

    -- A primed gorge dash: a pulsing blood ring around the creature.
    if state.gorgeReady then
        local pulse = 0.5 + 0.5 * math.sin(t * 10)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.4 + 0.4 * pulse)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", cx, cy, 30 + 4 * pulse)
        love.graphics.setLineWidth(1)
    end
    grow(over)

    if (state.shields or 0) > 0 then
        sprites:draw("deflector", "pulse", sprites:frameAt("deflector", "pulse", t), cx, cy, false, 0.9)
    end
    love.graphics.pop()
end

-- Dash afterimages: the creature (with its mutations) at the start, middle
-- and end of a dash, added on as a mint glow that fades out.
local function drawGhosts(state)
    if not sprites or #fx.ghosts == 0 then return end
    local under, over = mutationLayers(state)
    love.graphics.setBlendMode("add")
    sprites.tint = MINT
    for _, g in ipairs(fx.ghosts) do
        local a = fx.GHOST_ALPHA * (1 - g.age / fx.GHOST_LIFE)
        love.graphics.push()
        love.graphics.translate(g.x, g.y)
        love.graphics.rotate(g.rot or 0)
        if fx.growK ~= 1 then love.graphics.scale(fx.growK) end       -- (grown, as the creature is)
        love.graphics.translate(-g.x, -g.y)
        for _, m in ipairs(under) do
            sprites:drawMutation(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, m.name, m.anim, 1, a)
        end
        sprites:draw(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, a)
        for _, m in ipairs(over) do
            sprites:drawMutation(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, m.name, m.anim, 1, a)
        end
        love.graphics.pop()
    end
    sprites.tint = nil
    love.graphics.setBlendMode("alpha")
end

local function updateGhosts(dt)
    for i = #fx.ghosts, 1, -1 do
        local g = fx.ghosts[i]
        g.age = g.age + dt
        if g.age >= fx.GHOST_LIFE then table.remove(fx.ghosts, i) end
    end
end

-- The Jaw: a sinew stalk from the maw to the striking head. While it snaps
-- back, the head eases home over Game.JAW_RETRACT. Shapes stand in until the
-- inner_jaw and jaw_tether art exists.
local JAW_FLESH = { 0.553, 0.157, 0.224 }
local drawOneJaw
local function drawJaw(state)
    drawOneJaw(state, state.jaw)
    for _, j in ipairs(state.jawsExtra or {}) do drawOneJaw(state, j) end   -- (the Moray's other Maws')
end
drawOneJaw = function(state, j)
    local p = state.player
    if not (j and p and p.w) then return end
    -- (The maw as drawn, grown with the creature, following the camera's
    -- glide; the simulation's Jaw leaves from it too: clarity.lua mouthY.)
    local mawX, mawY = Clarity.maw(p, fx.growK)
    local hx, hy, anim = j.x, j.y, "strike"
    if j.phase ~= "out" then
        local k = math.min(1, j.t / Game.JAW_RETRACT)
        hx, hy = j.x + (mawX - j.x) * k * k, j.y + (mawY - j.y) * k * k
        anim = "snap"
    end
    -- The inner_jaw art opens 9 art px above its pivot (where the stalk
    -- attaches), so the head is drawn that much lower: the visible bite then
    -- lands on the strike point the simulation devours around.
    local headArt = sprites and sprites:has("inner_jaw", anim)
    if headArt then hy = math.min(mawY, hy + 9 * Sprites.SCALE) end
    local dx, dy = hx - mawX, hy - mawY
    local len = math.sqrt(dx * dx + dy * dy)
    if sprites and sprites:has("jaw_tether") and len > 1 then
        local tAnim = next(sprites.entities.jaw_tether.anims)
        local step = sprites.entities.jaw_tether.h * Sprites.SCALE
        local rot = math.atan2(dx, -dy)
        for d = 0, len, step do
            sprites:draw("jaw_tether", tAnim, 1, mawX + dx / len * d, mawY + dy / len * d, false, 1, rot)
        end
    else
        love.graphics.setColor(JAW_FLESH[1], JAW_FLESH[2], JAW_FLESH[3], 1)
        love.graphics.setLineWidth(6)
        love.graphics.line(mawX, mawY, hx, hy)
        love.graphics.setLineWidth(1)
    end
    if headArt then
        sprites:draw("inner_jaw", anim, sprites:frameAt("inner_jaw", anim, j.t), hx, hy)
    else
        local open = (anim == "strike") and 10 or 3
        love.graphics.setColor(JAW_FLESH[1], JAW_FLESH[2], JAW_FLESH[3], 1)
        love.graphics.circle("fill", hx, hy + 6, 12)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
        love.graphics.polygon("fill", hx - 14, hy, hx - 4, hy - open, hx - 9, hy + 2)
        love.graphics.polygon("fill", hx + 14, hy, hx + 4, hy - open, hx + 9, hy + 2)
    end
end

local GLOB_ART = { basic = "shot_basic", heavy = "shot_heavy", pierce = "shot_pierce", spread = "shot_spread" }

-- Enemy shots must never read as meat (playtest 2026-11-29: they blended in
-- with it at depth). Meat is matte and drifts; a shot glows hot magenta (no
-- meat or pickup glows that colour), has a white-hot core and streaks back
-- along its flight, so luminance and motion set it apart, not hue alone.
fx.SHOT_GLOW = hex("#FF5FE0")                  -- magenta: hostile fire (research/projectile-clarity.md R4)
fx.SHOT_BODY = hex("#FF5FE0")                  -- the pellet's body, tinted until its magenta repaint (art/QUEUE.md)
-- How strongly enemy shots stand out (the ENEMY SHOTS setting): the dark
-- halo's alpha and the radius it grows by, the dark rim's offset in screen
-- px (one art pixel at 3x), and how much the player's own glob glow and
-- glob bodies are quieted. HIGH CONTRAST draws every enemy shot one way
-- (an ivory body), whatever its boss.
fx.SHOT_LEVELS = {
    { halo = 0.6, grow = 0, rim = 3, globGlow = 0.6, globAlpha = 1 },
    { halo = 0.75, grow = 4, rim = 4, globGlow = 0.45, globAlpha = 0.8 },
    { halo = 0.85, grow = 8, rim = 4, globGlow = 0.2, globAlpha = 0.6, plain = true },
}
function fx.shotLevel() return fx.SHOT_LEVELS[settings.shotContrast or 1] or fx.SHOT_LEVELS[1] end

-- A soft round glow (white, its alpha falling off to the rim), made once.
-- Where a flight will swim in (the "entrywarn" event): ripples spreading
-- from the edge for its warning time. Interim look, until its sprite.
fx.entryWarns = {}
function fx.drawEntryWarns(state)
    local W = state.world
    local t = now()
    for i = #fx.entryWarns, 1, -1 do
        local w = fx.entryWarns[i]
        local age = t - w.t0
        if age > w.dur + 0.2 or (game and game.mode == "title") then
            table.remove(fx.entryWarns, i)
        else
            -- Pinned just inside the edge it comes through (a rising
            -- flight's at the seabed, its column marked up the water).
            local x = math.max(W.left + 6, math.min(W.right - 6, w.x))
            local y = math.max(W.top + 6, math.min(W.zoneBottom, w.y))
            local fade = math.min(1, (w.dur + 0.2 - age) / 0.25)
            if w.path == "rise" then
                y = fx.floorY(W) - 8
                fx.tellChevrons(x, y - 10, x, y - 230, 9, t, CORAL, 0.75 * fade)
            end
            love.graphics.setLineWidth(2)
            for k = 0, 2 do
                local p = ((age / 0.45) + k / 3) % 1
                love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.7 * (1 - p) * fade)
                love.graphics.circle("line", x, y, 6 + p * 34)
            end
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.9 * fade)
            love.graphics.circle("fill", x, y, 3)
            love.graphics.setLineWidth(1)
        end
    end
end

-- The glow as hand-drawn pieces (art/src/aura_rim.lua, effects.lua
-- Effects.drawPieces): the circle is a band of lure light round the reach,
-- its glints shimmering, plankton motes flashing as they drift out through
-- it; each pulse (fx.auraAt) swells it, brightens it and sends a wave of
-- light out to the rim. Lit by the music like the fish (fx.light). Without
-- the art, the old drawn shapes (fx.drawAuraShape).
function fx.drawAnglerAura(state)
    if not Creatures.get(state.creatureId).aura then return end
    local p = state.player
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    local r = Game.auraReach(state)
    local calm = settings.reducedMotion
    local k = calm and 0 or math.max(0, 1 - (now() - (fx.auraAt or -9)) / 0.3)
    local shape = state.auraShape
    local art = (shape == "beam" and "aura_beam") or (shape == "ring" and "bolt") or "aura_rim"
    if not (sprites and sprites:has(art)) then return fx.drawAuraShape(state, x, y, r, k) end
    local t, L, S = calm and 0 or now(), fx.light, Sprites.SCALE
    if shape == "beam" then return fx.drawAuraBeam(state, x, y, r / S, k, t) end
    if shape == "ring" then return fx.drawAuraRings(state, x, y, k, t) end
    local R = r * (1 + 0.04 * k) / S
    local n = Effects.ringPieces(0, "rim", R, 8, 0, 1)
    -- Motes: as many as the area holds, each drifting out from the middle
    -- (u) and turning slowly, on its own flash clock; resting, each is a
    -- faint speck, so together they light the water inside the reach.
    local motes = math.min(90, math.floor(R * R / 50))
    for i = 1, motes do
        local u = (Effects.hash(2, i) + t * (0.05 + 0.04 * Effects.hash(3, i))) % 1
        local d = (R - 4) * math.sqrt(u)
        local a = Effects.hash(4, i) * 6.283 + t * 0.12 * (Effects.hash(5, i) - 0.5)
        n = Effects.piece(n + 1, "mote", nil, math.cos(a) * d, math.sin(a) * d, Effects.hash(6, i) * 1.1)
    end
    Effects.drawPieces("aura_rim", n, x, y, t, 0.55, math.min(1, 0.85 * L.glow + 0.4 * k),
        math.min(1, 0.35 * L.halo + 0.3 * k))
    if k > 0 then
        -- The pulse: a wave of light out to the rim, faint as it leaves the
        -- creature (the owner, 2026-11-30: "tone the inner rim down"),
        -- brightest halfway out, gone as it reaches the rim.
        local w = math.sin(math.pi * (1 - k))
        n = Effects.ringPieces(0, "rim", R * (0.45 + 0.55 * (1 - k)), 8, 0.2, 7)
        Effects.drawPieces("aura_rim", n, x, y, t, 0, 0.45 * w, 0.25 * w)
    end
end

-- Acid Jet's beam (art/src/aura_beam.lua): its sides and rounded ends lined
-- with acid edge pieces round the band cardfx.lua inBeam burns (from 0.2 of
-- the reach behind the creature to 3 reaches ahead, 0.45 of the reach
-- either side of the aim), streaks of acid streaming out along it, and on
-- each pulse a front of light running down it. R is the reach in art px.
function fx.drawAuraBeam(state, x, y, R, k, t)
    local B, L = require("cardfx").S.beam, fx.light
    local ax, ay = state.aimX or 0, state.aimY or -1
    local a = math.atan2(ay, ax)
    local px, py = -ay, ax
    local len, W, s0 = R * B.reach, R * B.width, -0.2 * R
    local gap, n = 8, 0
    -- The two sides, then the far and near caps.
    local steps = math.max(1, math.floor((len - s0 - 2 * W) / gap + 0.5))
    for side = -1, 1, 2 do
        local th = math.atan2(side * py, side * px) + math.pi / 2
        for i = 0, steps do
            local s = s0 + W + (len - s0 - 2 * W) * i / steps
            n = Effects.piece(n + 1, "edge", th, ax * s + side * px * W, ay * s + side * py * W,
                Effects.hash(8 + side, i) * 2)
        end
    end
    local caps = math.max(2, math.floor(math.pi * W / gap + 0.5))
    for c = 0, 1 do
        local cs = (c == 0) and (len - W) or (s0 + W)
        for i = 1, caps - 1 do
            local phi = a - math.pi / 2 + math.pi * i / caps + c * math.pi
            n = Effects.piece(n + 1, "edge", phi + math.pi / 2, ax * cs + math.cos(phi) * W,
                ay * cs + math.sin(phi) * W, Effects.hash(11 + c, i) * 2)
        end
    end
    -- Streaks of acid pouring out along it.
    local dashes = math.min(60, math.floor((len - s0) * W / 45))
    for i = 1, dashes do
        local u = (Effects.hash(13, i) + t * (0.5 + 0.4 * Effects.hash(14, i))) % 1
        local s = s0 + W * 0.5 + u * (len - s0 - W)
        local off = (2 * Effects.hash(15, i) - 1) * (W - 4)
        n = Effects.piece(n + 1, "dash", a, ax * s + px * off, ay * s + py * off, Effects.hash(16, i))
    end
    Effects.drawPieces("aura_beam", n, x, y, t, 0.5, math.min(1, 0.85 * L.glow + 0.4 * k),
        math.min(1, 0.35 * L.halo + 0.3 * k))
    if k > 0 then
        -- The pulse: a front of light running out along the jet.
        local s, m = s0 + (1 - k) * (len - s0), 0
        for off = -W + 3, W - 3, 6 do
            m = Effects.piece(m + 1, "dash", a + math.pi / 2, ax * s + px * off, ay * s + py * off, 0, 2)
        end
        Effects.drawPieces("aura_beam", m, x, y, t, 0, k, 0.6 * k)
    end
end

-- Shock Coil's rings (cardfx.lua ringPulse): each a ring of lightning
-- (art/src/bolt.lua) rolling out from where the pulse began, its segments
-- crackling on their own clocks and fading as it reaches its end.
function fx.drawAuraRings(state, x, y, k, t)
    local S, L = Sprites.SCALE, fx.light
    for gi, g in ipairs((state.cardfx and state.cardfx.rings) or {}) do
        local fade = math.max(0, 1 - g.r / g.max)
        if g.r > 3 and fade > 0 then
            local n = Effects.ringPieces(0, "bolt", g.r / S, 10, gi * 0.7, 20 + gi)
            Effects.varyPieces(1, n, 30 + gi)
            Effects.drawPieces("bolt", n, g.x, g.y, t * 1.6, 0.6 * fade, math.min(1, (0.8 + 0.2 * L.glow) * fade),
                0.6 * fade)
        end
    end
end

-- The glow's old drawn shapes (the fallback without the art).
function fx.drawAuraShape(state, x, y, r, k)
    local c = AMBER                                  -- the lure's light (art/STYLE.md)
    love.graphics.setBlendMode("add")
    if state.auraShape == "beam" then
        -- Acid Jet's: the glow pours into a beam ahead (cardfx.lua inBeam).
        local ax, ay = state.aimX or 0, state.aimY or -1
        local B = require("cardfx").S.beam
        local len, wid = r * B.reach, r * B.width
        local rot = math.atan2(ay, ax)
        love.graphics.setColor(c[1], c[2], c[3], 0.22 + 0.3 * k)
        love.graphics.draw(fx.glowTex(), x + ax * len / 2, y + ay * len / 2, rot, len * 1.2 / 32, wid * 2.4 / 32, 16, 16)
    elseif state.auraShape == "ring" then
        -- Shock Coil's: rings rolling outward (cardfx.lua ringPulse).
        love.graphics.setLineWidth(3)
        for _, g in ipairs((state.cardfx and state.cardfx.rings) or {}) do
            love.graphics.setColor(c[1], c[2], c[3], 0.7 * (1 - g.r / g.max))
            love.graphics.circle("line", g.x, g.y, g.r, 48)
        end
        love.graphics.setLineWidth(1)
        love.graphics.setColor(c[1], c[2], c[3], 0.12)
        love.graphics.draw(fx.glowTex(), x, y, 0, r * 2.4 / 32, r * 2.4 / 32, 16, 16)
    else
        love.graphics.setColor(c[1], c[2], c[3], 0.24 + 0.25 * k)
        love.graphics.draw(fx.glowTex(), x, y, 0, r * 2.4 / 32, r * 2.4 / 32, 16, 16)
        love.graphics.setColor(c[1], c[2], c[3], 0.3 + 0.35 * k)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", x, y, r * (1 + 0.04 * k), 56)
        love.graphics.setLineWidth(1)
    end
    love.graphics.setBlendMode("alpha")
end

function fx.glowTex()
    if not fx.glowImage then
        local n = 32
        local d = love.image.newImageData(n, n)
        for y = 0, n - 1 do
            for x = 0, n - 1 do
                local dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
                local a = math.max(0, 1 - math.sqrt(dx * dx + dy * dy))
                d:setPixel(x, y, 1, 1, 1, a * a)
            end
        end
        fx.glowImage = love.graphics.newImage(d)
        fx.glowImage:setFilter("linear", "linear")
    end
    return fx.glowImage
end

-- Under the enemy shots: a streak back along each one's flight, then a
-- pulsing halo (pass "glow"); over them, the white-hot core (pass "core").
function fx.drawShotGlow(bullets, pass)
    local tex = fx.glowTex()
    local motion = not settings.reducedMotion
    -- The whole pattern swells together on the music's kick (fx.light).
    local beat = motion and math.min(1, 0.3 + 0.7 * fx.light.beat) or 0.5
    love.graphics.setBlendMode(ui.splitBlend())
    for i = 1, #bullets do
        local b = bullets[i]
        if b.owner == "alien" then
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            local bolt = b.kind == "bolt"
            local c = bolt and fx.EMBER or fx.SHOT_GLOW     -- (the aimed shot: ember)
            if pass == "core" then
                love.graphics.setColor(1, 1, 1, 0.9)
                love.graphics.draw(tex, cx, cy, 0, 11 / 32, 11 / 32, 16, 16)
            else
                local vx, vy = b.vx or 0, b.vy or 0
                local speed = math.sqrt(vx * vx + vy * vy)
                if speed > 1 then
                    local len = math.max(12, math.min(bolt and 64 or 38, speed * (bolt and 0.13 or 0.1)))
                    love.graphics.setColor(c[1], c[2], c[3], 0.75)
                    love.graphics.draw(tex, cx - vx / speed * len * 0.55, cy - vy / speed * len * 0.55,
                        math.atan2(vy, vx), len * 1.5 / 32, (bolt and 12 or 15) / 32, 16, 16)
                end
                local pulse = beat
                local r = (bolt and 40 or 38) + 7 * pulse
                love.graphics.setColor(c[1], c[2], c[3], 0.55 + 0.25 * pulse)
                love.graphics.draw(tex, cx, cy, 0, r / 32, r / 32, 16, 16)
            end
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- Each glob effect shows on the glob (the user's playtest notes,
-- 2026-11-29: "Each glob effect should have a visual effect utilizing lua
-- filters and shading"): a colour and a motif per effect, from the items
-- that shape it (traits.lua decorateGlob: b.mods) and a stinging creature's
-- venom. The glob gets an outline in its first effect's colour (the recolor
-- shader over offset copies), a glow per effect, a tapering trail (longer for
-- the homing, weaving and bouncing ones) and each effect's motif. Reduced
-- motion stills the pulse, the flicker and the drips.
fx.GLOB_FX = {                          -- in order: the first one outlines the glob
    { key = "caustic", color = fx.ACID },             -- Caustic Burst: acid, dripping
    { key = "arc", color = hex("#6F9BFF") },          -- Arc Nerve: crackling sparks
    { key = "seek", color = hex("#7FE8FF") },         -- Seeker Barbs: a long cyan trail
    { key = "ghost", color = { 0.78, 0.82, 1 } },     -- Ghostwater: pale, with afterimages
    { key = "wave", color = MINT },                   -- Eel Wave: a weaving trail
    { key = "bounces", color = AMBER },               -- Rebound: a springing ring
    { key = "brood", color = hex("#F7D26B") },        -- Brood Sacs: eggs circling it
    { key = "eggs", color = hex("#FFC9A8") },         -- Orbit Eggs: a shell coming
    { key = "egg", color = hex("#FFC9A8") },          --   ...and come back, circling you
}
fx.globTrails = setmetatable({}, { __mode = "k" })

-- The jagged spark of Arc Nerve, from angle a around (cx, cy).
local function globSpark(cx, cy, a, r0, r1)
    local pts = { cx + math.cos(a) * r0, cy + math.sin(a) * r0 }
    for k = 1, 3 do
        local r = r0 + (r1 - r0) * k / 3
        local j = (k % 2 == 0) and 0.35 or -0.35
        pts[#pts + 1] = cx + math.cos(a + j) * r
        pts[#pts + 1] = cy + math.sin(a + j) * r
    end
    love.graphics.line(pts)
end

-- The globs that carry effects, drawn under their sprites in passes (every
-- trail, then every glow, then the eggs, then every outline), so the draw
-- calls stay flat however many globs fly: each pass is one blend mode, one
-- texture, one shader. drawBullets draws the sprites after.
local function isGlob(b)
    return b.owner ~= "alien" and b.kind ~= "bolt" and not (b.shell and sprites:has("shot_heavy", "fly"))
end
local function globPose(b)
    local art = GLOB_ART[b.look or "basic"]
    if not (art and sprites:has(art, "fly")) then art = "shot_basic" end
    -- Turned to its flight (the art points up): homing and angled globs
    -- point where they go (the user's playtest notes, 2026-11-29: homing
    -- shots stayed pointing up).
    local vx, vy = b.vx or 0, b.vy or 0
    return art, (vx * vx > 1) and (math.atan2(vy, vx) + math.pi / 2) or 0
end
function fx.drawGlobsUnder(state, bullets)
    local venom = state.sting ~= nil
    local t = now()
    local motion = not settings.reducedMotion
    local list = {}
    for i = 1, #bullets do
        local b = bullets[i]
        if isGlob(b) and (b.mods or venom) then
            local m = b.mods or {}
            local fxs = {}
            for _, e in ipairs(fx.GLOB_FX) do
                if m[e.key] then fxs[#fxs + 1] = e end
            end
            if venom then fxs[#fxs + 1] = { key = "venom", color = VIOLET } end
            if #fxs > 0 then
                local cx, cy = b.x + b.w / 2, b.y + b.h / 2
                local tr = fx.globTrails[b]
                if not tr then tr = {}; fx.globTrails[b] = tr end
                if tr[#tr - 1] ~= cx or tr[#tr] ~= cy then    -- still while paused
                    tr[#tr + 1], tr[#tr + 2] = cx, cy
                end
                local keep = (m.seek or m.wave or m.bounces or m.egg) and 24 or 10
                while #tr > keep do table.remove(tr, 1); table.remove(tr, 1) end
                local art, rot = globPose(b)
                list[#list + 1] = { b = b, m = m, fx = fxs, c = fxs[1].color, cx = cx, cy = cy, tr = tr,
                    art = art, rot = rot, seed = (b.x or 0) * 0.37 }
            end
        end
    end
    if #list == 0 then return end
    -- Additive, untextured: the trails and the line motifs.
    love.graphics.setBlendMode("add")
    for _, g in ipairs(list) do
        local c, tr, m, cx, cy = g.c, g.tr, g.m, g.cx, g.cy
        local n = #tr / 2
        for k = 2, n do
            local f = k / n
            love.graphics.setLineWidth(1 + 5 * f)
            love.graphics.setColor(c[1], c[2], c[3], 0.35 * f)
            love.graphics.line(tr[2 * k - 3], tr[2 * k - 2], tr[2 * k - 1], tr[2 * k])
        end
        love.graphics.setLineWidth(2)
        if m.arc and (not motion or math.floor(t * 24 + g.seed) % 3 ~= 0) then
            love.graphics.setColor(0.85, 0.97, 1, 1)
            local a = (motion and math.floor(t * 24) * 2.39 or 0) + g.seed
            globSpark(cx, cy, a, 7, 19)
            globSpark(cx, cy, a + 2.6, 7, 16)
        end
        if m.bounces and m.bounces > 0 then
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85)
            love.graphics.circle("line", cx, cy, 12 + (motion and 2.5 * math.sin(t * 14 + g.seed) or 0), 14)
        end
        if m.egg then
            love.graphics.setColor(1, 0.79, 0.66, 0.7)
            love.graphics.circle("line", cx, cy, 11, 10)
        end
        love.graphics.setLineWidth(1)
    end
    -- Additive, the glow texture: a glow per effect, each pulsing out of step.
    local tex = fx.glowTex()
    local quiet = fx.shotLevel().globGlow                -- (enemy shots read first: R6)
    for _, g in ipairs(list) do
        for k, e in ipairs(g.fx) do
            if k > 3 then break end
            local pulse = motion and (0.5 + 0.5 * math.sin(t * 9 + k * 1.7 + g.seed)) or 0.5
            love.graphics.setColor(e.color[1], e.color[2], e.color[3], quiet * (0.55 + 0.25 * pulse) / k)
            local r = (28 + 8 * pulse - (k - 1) * 6) / 32
            love.graphics.draw(tex, g.cx, g.cy, 0, r, r, 16, 16)
        end
    end
    love.graphics.setBlendMode("alpha")
    -- Brood Sacs' eggs, and the drips (acid, venom).
    for _, g in ipairs(list) do
        local m, cx, cy = g.m, g.cx, g.cy
        if m.brood then
            for k = 0, 2 do
                local a = (motion and t * 7 or 0) + k * 2 * math.pi / 3 + g.seed
                local ex, ey = cx + math.cos(a) * 13, cy + math.sin(a) * 13
                love.graphics.setColor(0.45, 0.3, 0.08, 1)
                love.graphics.circle("fill", ex, ey, 3.6, 8)
                love.graphics.setColor(1, 0.86, 0.45, 1)
                love.graphics.circle("fill", ex - 0.6, ey - 0.6, 2.6, 8)
            end
        end
        if motion and m.caustic and love.math.random() < 0.3 then
            Effects.spawn(cx + love.math.random(-4, 4), cy + 4, 1, fx.ACID, 40, 2.5, 90)
        end
        if motion and venom and love.math.random() < 0.15 then
            Effects.spawn(cx, cy + 4, 1, VIOLET, 30, 2, 70)
        end
    end
    -- The sprite sheet: Ghostwater's pale afterimages along the trail, then
    -- (the recolor shader) the outline, each glob recoloured at four offsets.
    for _, g in ipairs(list) do
        if g.m.ghost then
            local tr, n = g.tr, #g.tr / 2
            sprites.tint = { 0.78, 0.82, 1 }
            for k = 1, 3 do
                local i = n - 2 * k
                if i >= 1 then sprites:draw(g.art, "fly", 1, tr[2 * i - 1], tr[2 * i], false, 0.32 - 0.08 * k, g.rot) end
            end
            sprites.tint = nil
        end
    end
    local sh = fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        for _, g in ipairs(list) do
            sprites.tint = g.c
            local o, cx, cy = 2, g.cx, g.cy
            sprites:draw(g.art, "fly", 1, cx - o, cy, false, 1, g.rot)
            sprites:draw(g.art, "fly", 1, cx + o, cy, false, 1, g.rot)
            sprites:draw(g.art, "fly", 1, cx, cy - o, false, 1, g.rot)
            sprites:draw(g.art, "fly", 1, cx, cy + o, false, 1, g.rot)
        end
        sprites.tint = nil
        love.graphics.setShader()
    end
end

-- Enemy shots (research/projectile-clarity.md): drawn last in the world, over
-- every fish, effect and the depth's dark, so nothing hides them; each on a
-- soft dark halo and a dark rim (VOID), so its glow and white-hot core read
-- against anything behind it, whatever its colour. Hostile fire is magenta;
-- the aimed bolt ember. A boss's pattern shots keep their boss's tint (shape
-- and size tell them apart too: a heavy orb twice the size, a hanging pollen
-- shot pulsing before it turns on the creature). Meat is lit amber, never a
-- shot's colour.
fx.enemyShots = {}
-- A boss's pattern shots, in its depth's colour (on the palette: petal pink,
-- ember, abyss violet; research/projectile-clarity.md R4). By depth, as the
-- boss that leads it changes (they were keyed by retired bosses' ids).
fx.PAT_TINT = Boss.byDepth({ hex("#FFB8F0"), fx.EMBER, hex("#E9CCFA") })
local function enemyPose(b, frame, t)
    if b.kind == "bolt" then
        local f, rot = Sprites.heading(b.vx or 0, b.vy)
        return "sniper_bolt", f, rot, 1
    end
    local k = 1
    local p = b.pat
    if p then
        if p.big then k = 2 end
        if p.wait and not p.waited and (p.t or 0) >= (p.stop or 0) then
            k = k * (1.15 + (settings.reducedMotion and 0 or 0.2 * math.sin(t * 18)))
        end
    end
    return "enemy_pellet", frame, 0, k
end
local function drawEnemySprite(name, frame, x, y, rot, k)
    if k ~= 1 then
        sprites:drawScaled(name, "fly", frame, x, y, rot, k, 1)
    else
        sprites:draw(name, "fly", frame, x, y, false, 1, rot)
    end
end
function fx.drawEnemyShots(state)
    local bullets = state.bullets
    if not bullets then return end
    local list, n = fx.enemyShots, 0
    for i = 1, #bullets do
        local b = bullets[i]
        if b.owner == "alien" then n = n + 1; list[n] = b end
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    if n == 0 then return end
    local L = fx.shotLevel()
    local t = now()
    if not sprites then
        for i = 1, n do
            local b = list[i]
            love.graphics.setColor(fx.SHOT_BODY[1], fx.SHOT_BODY[2], fx.SHOT_BODY[3], 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
        return
    end
    -- The dark halo (alpha blended; lighter in a dense pattern).
    local tex = fx.glowTex()
    local a = L.halo
    if n > 120 and not L.plain then a = math.min(a, 0.35) end
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], a)
    for i = 1, n do
        local b = list[i]
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        local r
        if b.kind == "bolt" then
            r = 22 + L.grow
            local vx, vy = b.vx or 0, b.vy or 0
            local sp = math.sqrt(vx * vx + vy * vy)
            if sp > 1 then
                local ox, oy = vx / sp * 7, vy / sp * 7
                love.graphics.draw(tex, cx - ox, cy - oy, 0, r / 16, r / 16, 16, 16)
                cx, cy = cx + ox, cy + oy
            end
        else
            r = ((b.pat and b.pat.big) and 30 or 16) + L.grow
        end
        love.graphics.draw(tex, cx, cy, 0, r / 16, r / 16, 16, 16)
    end
    -- The magenta (ember) glow and streak.
    fx.drawShotGlow(list, "glow")
    -- The dark rim, then the bodies, through the recolor shader.
    local frame = sprites:frameAt("enemy_pellet", "fly", t)
    local sh = fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        sprites.tint = VOID
        local o = L.rim
        for i = 1, n do
            local b = list[i]
            local name, f, rot, k = enemyPose(b, frame, t)
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            drawEnemySprite(name, f, cx - o, cy, rot, k)
            drawEnemySprite(name, f, cx + o, cy, rot, k)
            drawEnemySprite(name, f, cx, cy - o, rot, k)
            drawEnemySprite(name, f, cx, cy + o, rot, k)
        end
        for i = 1, n do
            local b = list[i]
            if b.kind ~= "bolt" or L.plain then
                local name, f, rot, k = enemyPose(b, frame, t)
                if L.plain then
                    sprites.tint = IVORY
                else
                    sprites.tint = (b.pat and fx.PAT_TINT[b.pat.tint]) or fx.SHOT_BODY
                end
                drawEnemySprite(name, f, b.x + b.w / 2, b.y + b.h / 2, rot, k)
            end
        end
        sprites.tint = nil
        love.graphics.setShader()
    end
    for i = 1, n do
        local b = list[i]
        if (b.kind == "bolt" and not L.plain) or not sh then
            local name, f, rot, k = enemyPose(b, frame, t)
            drawEnemySprite(name, f, b.x + b.w / 2, b.y + b.h / 2, rot, k)
        end
    end
    fx.drawShotGlow(list, "core")
end

-- The player's shots (globs, the shell): drawn in the world's
-- order, under the fish's light; enemy shots come last (fx.drawEnemyShots).
local function drawBullets(state)
    local bullets = state.bullets
    if not bullets then return end
    if sprites then fx.drawGlobsUnder(state, bullets) end
    local globAlpha = fx.shotLevel().globAlpha
    for i = 1, #bullets do
        local b = bullets[i]
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        if b.owner == "alien" then
            -- (fx.drawEnemyShots)
        elseif sprites then
            if b.shell and sprites:has("shot_heavy", "fly") then
                -- The Deepshell's shell: the heavy glob, huge, in its own glow.
                love.graphics.setBlendMode("add")
                local k = b.shellScale or 1             -- (Thicker Nacre: a bigger shell)
                sprites:drawScaled("shot_heavy", "fly", 1, cx, cy, 0, 2.4 * k, 0.3)
                love.graphics.setBlendMode("alpha")
                sprites:drawScaled("shot_heavy", "fly", 1, cx, cy, 0, 1.6 * k, 1)
            else
                local art, rot = globPose(b)
                local alpha = ((b.mods and b.mods.ghost) and 0.6 or 1) * globAlpha
                if b.scale then                       -- Heavy Pearls (cardfx2.lua): a bigger glob
                    sprites:drawScaled(art, "fly", 1, cx, cy, rot, b.scale, alpha)
                else
                    sprites:draw(art, "fly", 1, cx, cy, false, alpha, rot)
                end
            end
        else
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end
end

-- HUD ----------------------------------------------------------------------
local function drawHudIcon(name, cx, cy, alpha)
    if sprites then
        sprites:draw("hud_icons", "icons", sprites:named("hud_icons", "icons", name), cx, cy, false, alpha)
    else
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], alpha)
        love.graphics.circle("fill", cx, cy, 9)
    end
end

local function drawHUD(state)
    local capsH = fonts.hud:getHeight()
    local scoreText = string.format("%06d", math.floor(fx.scoreShown))
    local charges = state.dashCharges or 1
    local maxCharges = (state.stats and state.stats.dashCharges) or 1
    local jawCharges = state.bombCharges or 0
    local jawMax = (state.stats and state.stats.bombMax) or 3
    local shields = state.shields or 0
    local slots = math.max(shields, (state.stats and state.stats.shieldMax) or 1, 1)

    -- Fit: the full layout (a slot per chitin layer and Jaw charge, a SCORE
    -- label) when it fits at the chosen scale, else compact counters ("X3");
    -- and never a scale whose layout would overrun the screen.
    local labelW, countW = fonts.small:getWidth("SCORE") + 9, fonts.small:getWidth("X0") + 6
    local core = 22 + fonts.hud:getWidth(scoreText) + 26 + 30 + fonts.hud:getWidth("LV 00") + 10 + 72 + 10
        + fonts.small:getWidth("+00") + 24 + 22 + 24 * maxCharges + 14 + 48 + 18
    local full = core + labelW + 24 * jawMax + 26 * slots
    local compactW = core + 24 + countW + 26 + countW
    local want = settings.hudScale
    local compact = full * want > VIEW_W
    local S = math.min(want, VIEW_W / (compact and compactW or full))
    local W = VIEW_W / S

    love.graphics.push()
    love.graphics.scale(S, S)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, W, HUD_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, HUD_H - 2, W, 2)

    local midY = math.floor(HUD_H / 2)
    local ty = math.floor((HUD_H - capsH) / 2)
    local sy = ty + (fonts.pixel and 6 or 2)      -- small caps on the caps font's baseline
    local motion = not settings.reducedMotion

    -- The bar holds live state as icons and numbers: the score and growth on
    -- the left; chitin, the Jaw and dashes on the right. Context (the chain,
    -- the wave) and warnings sit in a quiet row just under it.
    local x = 22
    if not compact then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        love.graphics.print("SCORE", x, sy)
        x = x + labelW
    end
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.print(scoreText, x, ty)
    x = x + fonts.hud:getWidth(scoreText) + 26

    -- Growth: level, the meat bar (eaten meat flies into it), banked levels.
    drawHudIcon(hudIconName("meat", "scrap"), x + 12, midY, 1)
    x = x + 30
    love.graphics.setColor(tint(AMBER, 1))
    local lvText = "LV " .. (state.level or 1)
    local lp = motion and (1 + 0.5 * fx.lvPop) or 1
    love.graphics.print(lvText, x, ty + capsH / 2, 0, lp, lp, 0, capsH / 2)
    x = x + fonts.hud:getWidth("LV 00") + 10
    local need = Game.levelNeed(state.level or 1, state.wave)
    local fill = math.max(0, math.min(1, (state.xp or 0) / need))
    if fill < fx.barShown - 0.02 then fx.barShown = fill end     -- a level up empties it at once
    fx.barShown = fx.barShown + (fill - fx.barShown) * 0.25
    local barW = 72
    ui.bar(fx.barShown, x, midY, barW, "fill_meat", fx.barPop)
    fx.hudBarX, fx.hudBarY = (x + math.floor(barW * fx.barShown)) * S, midY * S   -- in view pixels
    local feastX = x
    x = x + barW + 10
    if (state.levelsBanked or 0) > 0 then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(MINT, 0.75 + 0.25 * ui.wave(6)))
        love.graphics.print("+" .. state.levelsBanked, x, sy)
    end
    -- The purse: meat to spend in the shop (shop.lua).
    x = x + fonts.small:getWidth("+00") + 6
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.print("MEAT", x, sy)
    x = x + fonts.small:getWidth("MEAT ") + 2
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.print(tostring(state.purse or 0), x, ty)
    x = x + fonts.hud:getWidth(tostring(state.purse or 0)) - fonts.small:getWidth("+00")

    -- Under the bar, left: the kill chain.
    local subCy = HUD_H + 18
    local mult = state.comboMultiplier and state:comboMultiplier() or 1
    if (state.chain or 0) >= 2 then
        local pop = motion and (1 + 0.35 * comboPop) or 1
        drawHudIcon("combo", 22 + 12, subCy, mult > 1 and 1 or 0.6)
        local text = (mult > 1) and string.format("X%g", mult) or ("CHAIN " .. state.chain)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85)
        love.graphics.print(text, 22 + 33, subCy + 3, 0, pop, pop, 0, capsH / 2)
        love.graphics.setColor(tint(mult > 1 and AMBER or IVORY, mult > 1 and 1 or 0.75))
        love.graphics.print(text, 22 + 30, subCy, 0, pop, pop, 0, capsH / 2)
    end

    local leftEnd = x + fonts.small:getWidth("+00")

    -- Right cluster, laid out right to left: dashes, the Jaw, chitin.
    x = W - 22
    for i = maxCharges, 1, -1 do
        x = x - 24
        drawHudIcon("dash_ready", x + 12, midY, (i <= charges) and 1 or 0.28)
    end

    -- The Jaw: a bar growing the next charge, then its charges (only a
    -- creature with a Jaw: the Moray, and the Eel's gorge).
    love.graphics.setFont(fonts.small)
    if Creatures.get(state.creatureId).jaw then
        local jawBarW = 48
        x = x - 14 - jawBarW
        -- Tired after a rescue (game.lua JAW_TIRED): the bar greyed, its
        -- rest running out, nothing growing.
        if Game.jawTired(state) then
            sprites.tint = { 0.5, 0.5, 0.56 }
            ui.bar(1 - (state.jawTiredT or 0) / Game.JAW_TIRED, x, midY, jawBarW, "fill_jaw")
            sprites.tint = nil
        else
            ui.bar(state.bombCharge or 0, x, midY, jawBarW, "fill_jaw")
        end
        love.graphics.setFont(fonts.small)
        if compact then
            x = x - countW
            love.graphics.setColor(tint(IVORY, jawCharges > 0 and 1 or 0.6))
            love.graphics.print("X" .. jawCharges, x + 3, sy)
            x = x - 24
            drawHudIcon(hudIconName("jaw", "combo"), x + 12, midY, jawCharges > 0 and 1 or 0.4)
        else
            for i = jawMax, 1, -1 do
                x = x - 24
                local alpha = (i <= jawCharges) and (0.8 + 0.2 * ui.wave(6, i)) or 0.22
                drawHudIcon(hudIconName("jaw", "combo"), x + 12, midY, alpha)
            end
        end
    end

    x = x - 18
    if compact then
        x = x - countW
        love.graphics.setColor(tint(shields > 0 and IVORY or CORAL, 1))
        love.graphics.print("X" .. shields, x + 3, sy)
        x = x - 26
        drawHudIcon(hudIconName("chitin", "deflector_charge"), x + 12, midY, shields > 0 and 1 or 0.4)
    else
        for i = slots, 1, -1 do
            x = x - 26
            drawHudIcon(hudIconName("chitin", "deflector_charge"), x + 12, midY, (i <= shields) and 1 or 0.22)
        end
    end
    -- A graft's bell (graftfx.lua): its charges, left of the chitin.
    local br = state.bell and require("graftfx").bellRules(state)
    if br then
        for i = br.max, 1, -1 do
            x = x - 14
            love.graphics.setColor(tint(AMBER, (i <= state.bell.charges) and 1 or 0.25))
            love.graphics.circle("fill", x + 6, midY, 4)
        end
        x = x - 6
    end

    -- The wave and any warning sit in the bar's middle gap when they fit, so
    -- nothing covers the mothership's lane just under the bar; whatever does
    -- not fit drops to the quiet row under the bar's right end.
    love.graphics.setFont(fonts.small)
    local waveText = state.boss and state.boss.def.name:upper() or ("WAVE " .. math.max(1, math.floor(state.wave or 1)))
    local runThreat = state.run and state.run.threat or 0
    if runThreat > 0 and state.mode ~= "title" then waveText = waveText .. "   " .. Threat.name(runThreat):upper() end
    local status, statusColor
    local live = state.mode == "playing" or state.mode == "rescue"
    if live and shields == 0 then
        status, statusColor = "NO CHITIN", CORAL
    elseif live and state.gorgeReady then
        status, statusColor = "GORGE PRIMED", AMBER
    end
    local gapL, gapR = leftEnd + 16, x - 16
    local subY = subCy - (fonts.pixel and 8 or 9)
    local below = W - 22
    ui.hudSubRight = false                     -- (whether the row under the bar's right end is in use: ui.tipPlace)
    if status then
        if fonts.small:getWidth(status) <= gapR - gapL then
            love.graphics.setColor(tint(statusColor, 1))
            love.graphics.printf(status, gapL, sy, gapR - gapL, "center")
        else
            ui.shadowPrintf(status, 0, subY, below, "right", statusColor, 1)
            below = below - fonts.small:getWidth(status) - 24
            ui.hudSubRight = true
        end
    end
    if not status and fonts.small:getWidth(waveText) <= gapR - gapL then
        love.graphics.setColor(tint(IVORY, 0.75))
        love.graphics.printf(waveText, gapL, sy, gapR - gapL, "center")
    else
        ui.shadowPrintf(waveText, 0, subY, below, "right", IVORY, 0.75)
        ui.hudSubRight = true
    end
    -- The feast stream, under the growth bar (below the boss bar in a fight).
    fx.drawFeastStream(feastX - 4, HUD_H + 8 + (state.boss and 34 or 0))
    love.graphics.pop()
end

ui.FOOT_SHORT = { ["ARROWS / MOUSE"] = "ARROWS", ["ENTER / DRAG"] = "ENTER" }
local function drawFooter(state)
    local S = settings.hudScale
    local W = VIEW_W / S
    love.graphics.push()
    love.graphics.translate(0, VIEW_H - FOOT_H * S)
    love.graphics.scale(S, S)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, W, FOOT_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, 0, W, 2)

    local p = prompts()
    local draft = state.mode == "draft"
    local jawKind = Creatures.get(state.creatureId).jaw
    local jawWord = jawKind and ((jawKind == "gorge") and "GORGE" or "JAW") or "NONE"
    local cards = (draft and state.draft) and #state.draft.offers or 3
    local summary = state.mode == "gameover" or state.mode == "victory"
    local menu = (state.mode == "title" and "t" .. ui.menu) or (state.mode == "paused" and "pz") or nil
    local tide = state.mode == "tide" or state.mode == "descent"
    local descent = state.mode == "descent"
    local shop = state.mode == "shop"
    if shop and state.shop then cards = #state.shop.offers end
    local holding = shop and ui.shopHolding and ui.shopHolding()
    local fromShop = draft and state.draft and state.draft.fromShop
    local key = tostring(p) .. (draft and "d" or descent and "e" or tide and "w" or shop and "h" or summary and "s" or menu or "p") .. jawWord .. tostring(Sound.muted) .. S .. cards
        .. (fromShop and "D" or "")
        .. (holding and "H" or "")
        .. (Game.opened(state, "banish") and "" or "n")
    if key ~= ui.footerKey then
        local list
        if draft then
            -- Number keys reach every card: 1-4 with the Third Eye.
            local choose = p.choose:gsub("1%-3", "1-" .. cards)
            list = { { choose, "CHOOSE" }, { p.take, "TAKE" }, { p.reroll, "REROLL" }, { p.inspect, "INSPECT" } }
            if p.banish and Game.opened(state, "banish") then list[#list + 1] = { p.banish, "BANISH" } end   -- a pad reaches it on the button row
            if fromShop then list[#list + 1] = { p.putBack, "BACK" } end      -- (to the Den)
        elseif tide then
            list = { { (p.choose:gsub("1%-3", descent and "1-3" or "1-2")), "CHOOSE" }, { p.take, "TAKE" } }
        elseif shop then
            -- The body and the shop (ui.shopKey): pick a card up, put it down.
            local kb = p == Controls.PROMPTS.keyboard
            if holding then
                list = { { kb and "ARROWS" or "D-PAD", "WHERE" }, { p.take, "PUT DOWN" }, { p.putBack, "PUT BACK" } }
            else
                list = { { kb and "ARROWS / MOUSE" or "D-PAD", "CHOOSE" }, { kb and "ENTER / DRAG" or p.take, "PICK UP" },
                         { p.upgrade, "UPGRADE" } }
                if kb then
                    list[#list + 1] = { p.sell, "SELL" }
                    list[#list + 1] = { p.reroll, "REROLL" }
                end
            end
        elseif menu then
            local kb = lastDevice == "keyboard"
            if state.mode == "paused" then
                list = { { kb and "UP/DOWN" or "D-PAD", "CHOOSE" }, { p.take, "SELECT" }, { kb and "ESC" or p.pause, "RESUME" } }
            elseif ui.menu == "main" then
                list = { { kb and "ARROWS" or "D-PAD", "CHOOSE" }, { kb and "ENTER" or p.take, "SELECT" }, { p.workshop, "WORKSHOP" } }
            else
                list = { { kb and "LEFT/RIGHT" or "D-PAD", "CREATURE" }, { p.start, "HUNT" }, { p.workshop, "MODIFY CREATURE" },
                         { kb and "ESC" or p.back, "MENU" } }
                if ui.aspectOpen(state.creatureId) then table.insert(list, 3, { kb and "F" or p.reroll, "ASPECT" }) end
            end
            if p.mute then list[#list + 1] = { p.mute, Sound.muted and "MUTED" or "MUTE" } end
        elseif summary then
            -- The run summary's own keys (ui.summaryKey); Esc is MAIN MENU here.
            list = { { p.restart, "HUNT AGAIN" }, { (p == Controls.PROMPTS.keyboard) and "ESC" or p.settings, "MAIN MENU" },
                     { p.workshop, "WORKSHOP" } }
            if p.mute then list[#list + 1] = { p.mute, Sound.muted and "MUTED" or "MUTE" } end
        else
            list = { { p.move, "MOVE" }, { p.dash, "DASH" } }
            if jawKind then list[#list + 1] = { p.bomb, jawWord } end
            -- What the run's items do (ui.openHeld): a key on the keyboard,
            -- the pause menu on a gamepad.
            list[#list + 1] = { (lastDevice == "gamepad") and (p.body or p.inspect) or p.inspect, "YOUR BODY" }   -- inspect (inspect.lua; a pad's: its map's)
            list[#list + 1] = { p.pause, "PAUSE" }
            if p.mute then list[#list + 1] = { p.mute, Sound.muted and "MUTED" or "MUTE" } end
        end
        if Sound.muted and not p.mute then list[#list + 1] = { "", "MUTED" } end
        -- At larger scales the least needed prompts drop off the end (QUIT,
        -- then MUTE unless muted, then MOVE) until the rest fits.
        local function width()
            local n = 0
            for i, kv in ipairs(list) do
                n = n + fonts.small:getWidth(((i > 1) and "   " or "") .. kv[1] .. ((kv[1] ~= "") and "  " or "") .. kv[2])
            end
            return n
        end
        local order = { "QUIT", "MUTE", "MOVE", "DASH" }
        for _, drop in ipairs(order) do
            if width() <= W - 24 then break end
            for i = #list, 1, -1 do
                if list[i][2] == drop then table.remove(list, i) end
            end
        end
        -- Still too long (the shop's at the largest HUD): the shorter key
        -- names, and a line past even that is narrowed, never wrapped off
        -- the screen's foot.
        if width() > W - 24 then
            for _, kv in ipairs(list) do kv[1] = ui.FOOT_SHORT[kv[1]] or kv[1] end
        end
        ui.footerSqueeze = math.min(1, (W - 24) / width())
        local text = {}
        for i, kv in ipairs(list) do
            text[#text + 1] = { IVORY[1], IVORY[2], IVORY[3], 0.9 }
            text[#text + 1] = ((i > 1) and "   " or "") .. kv[1] .. ((kv[1] ~= "") and "  " or "")
            text[#text + 1] = (kv[2] == "MUTED") and { AMBER[1], AMBER[2], AMBER[3], 1 } or { IVORY[1], IVORY[2], IVORY[3], 0.6 }
            text[#text + 1] = kv[2]
        end
        ui.footerKey, ui.footerText = key, text
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(1, 1, 1, 1)
    local squeeze = ui.footerSqueeze or 1
    if squeeze < 1 then
        love.graphics.print(ui.footerText, 12, fonts.pixel and 9 or 11, 0, squeeze, 1)
    else
        love.graphics.printf(ui.footerText, 0, fonts.pixel and 9 or 11, W, "center")
    end
    -- The build, at the left of the title's footer: a player can name it in
    -- a report (version.lua; 2026-12-05, overnight).
    if state.mode == "title" then
        ui.buildText = ui.buildText or ("BUILD " .. tostring(require("version")):upper())
        local plain = {}
        for _, part in ipairs(ui.footerText) do if type(part) == "string" then plain[#plain + 1] = part end end
        local font = love.graphics.getFont()
        local left = (W - font:getWidth(table.concat(plain))) / 2
        if left > font:getWidth(ui.buildText) + 36 then          -- (only clear of the prompts: a big HUD has no room)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.35)
            love.graphics.print(ui.buildText, 12, fonts.pixel and 9 or 11)
        end
    end
    love.graphics.pop()
end

local function drawPanel(x, y, w, h)
    if ui.has("ui_panel", "panel") then
        sprites:drawNineSlice("ui_panel", "panel", x, y, w, h, 1)
        return
    end
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    love.graphics.setColor(tint(MINT, 0.7))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 10, 10)
    love.graphics.setLineWidth(1)
end

local function drawDim(alpha)
    love.graphics.setColor(0, 0, 0, alpha)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
end

-- The creature screen's panel and its right column. Wide enough that the
-- longest creature text still ends above the foot of the screen (at 800 the
-- Tiger's and the Moray's pushed PRESS TO HUNT and the warning off it).
ui.TITLE_W, ui.TITLE_RIGHT_W = 1040, 302

-- out (0..1): the title sliding away as a run starts (the reef fades, the
-- logo rises and the panel drops); the creature is in play by then.
local function drawTitle(state, out)
    out = out or 0
    -- The blood reef (bg_title) once its art exists; until then the water, dimmed.
    if not ui.drawTitleReef(1 - out) then drawDim(0.68 * (1 - out)) end

    local top = 34 - math.floor(260 * out)
    if ui.has("logo", "drip") then
        -- Smaller here than on the main menu (ui.LOGO_SMALL), so the creature
        -- panel keeps its room; a layer scales about its centre, so the
        -- layer box is set back by the scaled-away half.
        local e = sprites.entities.logo
        local lw, lh = e.w * Sprites.SCALE, e.h * Sprites.SCALE
        local ls = ui.LOGO_SMALL
        local motion = not settings.reducedMotion
        local t = now()
        local lx, ly = math.floor((VIEW_W - lw) / 2), top - math.floor(lh * (1 - ls) / 2)
        ui.layer("logo", lx, ly, lw, lh, ui.drawLogo, lx, ly, nil,
            motion and 0.03 * math.sin(t * 0.9) or 0, ls * (motion and (1 + 0.02 * math.sin(t * 1.3)) or 1),
            motion and 3 * math.sin(t * 1.7) or 0, 0.5)
        top = top + math.floor(lh * ls)
    else
        love.graphics.setFont(fonts.big)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.printf("REEF REAPER", 0, top, VIEW_W, "center")
        top = top + fonts.big:getHeight()
    end
    local prof = ui.profile
    if prof and prof.runs > 0 then
        ui.shadowPrintf(string.format("PEARLS %d   BEST WAVE %d   RUNS %d   WINS %d", prof.cores, prof.best.wave,
            prof.runs, prof.wins), 0, 10, VIEW_W - 16, "right", AMBER, 0.8)
    end

    -- The creature screen (reworked again, the user's playtest notes,
    -- 2026-11-29: "the threat level text in the creature selection screen"
    -- overlapped). The roster across the top; on the left the chosen one's
    -- name, description, what sets it apart and its record; on the right the
    -- Threat picker (ui.drawThreatPick); the call to hunt and the warning at
    -- the foot. The controls table is gone: a run's footer shows every key it
    -- uses, and this screen's footer its own. Everything is measured first
    -- and the panel fits it, each line kept clear of the next (the pixel font
    -- draws a little taller than it reports).
    local c = Creatures.get(state.creatureId)
    local locked = state.unlocked and not state.unlocked[state.creatureId]
    local p = prompts()
    local gorge = (c.jaw == "gorge")
    local glob = (c.weapon == "glob")
    local smallH, midH = fonts.small:getHeight(), fonts.mid:getHeight()
    local G = ui.THREAT_GAP
    local lineH = smallH + 2
    local w = ui.TITLE_W
    local rw = ui.TITLE_RIGHT_W                      -- the right column
    local lw = w - 48 - 40 - rw                      -- the left column
    local labelW = 96

    -- Measure: the left column (name, description, traits, record)...
    local nameFont = (fonts.big:getWidth(c.name:upper()) <= lw) and fonts.big or fonts.mid
    local _, blurbLines = fonts.small:getWrap(c.blurb, lw)
    local traits = {
        { glob and "SPIT" or "NO SPIT",
          glob and ("automatic" .. (c.spitNote and (", " .. c.spitNote) or "")) or (c.weaponNote or ""):lower() },
        { "DASH", (c.weapon == "none" and c.dashBurst) and "bites through fish" or "darts through danger" },
    }
    if c.jaw then traits[#traits + 1] = { gorge and "GORGE" or "JAW", c.jawNote or "" } end
    if not locked then
        local fam = ui.aspectOpen(state.creatureId) and ui.profile.aspect and ui.profile.aspect[state.creatureId]
        traits[#traits + 1] = { "ASPECT", (not ui.aspectOpen(state.creatureId)) and "opens with its first prestige"
            or (fam and (Families.NAME[fam]:lower() .. " always in the water") or "none: choose a family always in the water") }
    end
    local rec = ui.profile and ui.profile.creature and ui.profile.creature[state.creatureId]
    local record = (rec and (rec.runs or 0) > 0)
        and string.format("RUNS %d   WINS %d   BEST WAVE %d", rec.runs or 0, rec.wins or 0, rec.bestWave or 0) or nil
    local badge = ui.creatureBadge(state.creatureId)
    local leftH = nameFont:getHeight() + G + #blurbLines * smallH + 12
    for _, r in ipairs(traits) do
        local _, lines = fonts.small:getWrap(r[2], lw - labelW)
        leftH = leftH + #lines * lineH
    end
    if record then leftH = leftH + 12 + smallH end
    -- ...the right column (the Threat picker)...
    -- (MODIFY CREATURE at the right column's foot: under the panel it fell
    -- off the screen for the creatures with the longest text.)
    local rightH = ui.threatPickLayout(rw).h + ui.MODIFY_H
    local bodyH = math.max(leftH, rightH)
    -- ...and the foot: the call to hunt (or the lock), then the warning.
    local inner = w - 48
    -- The rescue only for a creature with a Jaw (the Moray's; the Eel's gorge).
    local warn = "One hit with no chitin left ends the run." ..
        ((not c.jaw) and "" or (gorge and " A Gorge charge used as you're hit can save you."
            or " A Jaw charge used as you're hit can save you."))
    local _, warnLines = fonts.small:getWrap(warn, inner)
    local warnH = #warnLines * smallH
    local ctaH = midH + G + (locked and (smallH + 4) or 0)
    local y0 = top + 12
    local h = 12 + ui.ROSTER_H + 18 + bodyH + 22 + ctaH + 24     -- the foot clears the frame
    local showWarn = y0 + h + 8 + warnH <= VIEW_H - 14
    if showWarn then h = h + 8 + warnH end

    local x, y = (VIEW_W - w) / 2, y0
    if out > 0 then
        -- The logo rose by 260 above; the panel keeps its size and drops away.
        y = y + 260 * out + math.floor(VIEW_H * out * out)
    end
    drawPanel(x, y, w, h)

    local bodyY = ui.drawRoster(state, x, y + 12, w, out) + 18
    local lx, rx = x + 24, x + 24 + lw + 40

    -- The left column.
    local ly = bodyY
    love.graphics.setFont(nameFont)
    love.graphics.setColor(tint(IVORY, locked and 0.55 or 1))
    love.graphics.print(c.name:upper(), lx, ly)
    if badge then ui.drawBadge(badge, lx + nameFont:getWidth(c.name:upper()) + 22, ly + nameFont:getHeight() / 2, 12) end
    ly = ly + nameFont:getHeight() + G
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.85))
    love.graphics.printf(c.blurb, lx, ly, lw, "left")
    ly = ly + #blurbLines * smallH + 12
    for _, r in ipairs(traits) do
        love.graphics.setColor(tint(AMBER, 0.9))
        love.graphics.print(r[1], lx, ly)
        love.graphics.setColor(tint(IVORY, 1))
        love.graphics.printf(r[2], lx + labelW, ly, lw - labelW, "left")
        local _, lines = fonts.small:getWrap(r[2], lw - labelW)
        ly = ly + #lines * lineH
    end
    if record then
        ly = ly + 12
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.print(record, lx, ly)
    end

    -- The right column, behind a bone seam.
    love.graphics.setColor(tint(RULE, 1))
    love.graphics.rectangle("fill", rx - 21, bodyY + 4, 2, bodyH - 8)
    ui.drawThreatPick(rx, bodyY, rw)
    -- MODIFY CREATURE (ui.MODIFY), at the right column's foot, its pad / key
    -- under it (this screen's footer lies under the panel's art, unseen).
    do
        local b = ui.MODIFY
        local bw = ui.bigButtonW(b)
        local by = bodyY + bodyH - 36
        ui.placeButton("modify1", b, rx + bw * 0.85 / 2, by, bw, 38, ui.modifyFocus == 1, 0.85, false, 7)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        love.graphics.printf(p.workshop, rx, math.floor(by + 22), bw * 0.85, "center")
    end

    -- The foot.
    local ctaY = bodyY + bodyH + 22
    love.graphics.setFont(fonts.mid)
    if locked then
        local denied = fx.lockedAt and now() - fx.lockedAt < 0.4
        ui.heading("LOCKED", x, ctaY, w, denied and CORAL or IVORY, CORAL, denied and 6 or 2)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(AMBER, 1))
        love.graphics.printf("TO UNLOCK: " .. c.unlock.text, x, ctaY + midH + G, w, "center")
    else
        ui.heading("PRESS " .. p.start .. " TO HUNT", x, ctaY, w, AMBER, CORAL, 3)
    end
    if showWarn then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(CORAL, 0.95))
        love.graphics.printf(warn, x + 24, ctaY + ctaH + 8, inner, "center")
    end
    -- On its way from the start screen to its well (ui.drawRoster): over the panel.
    if ui.swimFly and (out or 0) == 0 and sprites then drawPlayer(state) end
end

-- The roster on the creature screen: one well per creature, in
-- Creatures.ORDER. The chosen one is lit and alive (the real player swims in
-- its well at full size, clipped to it); the rest hold their idle pose at
-- two thirds (2x, so every pixel stays whole), a locked one as a slate
-- silhouette. Arrows at the ends; a click on a well chooses it (ui.rosterAt).
-- Returns the y under the row.
ui.ROSTER_H = 116
function ui.drawRoster(state, x, y, w, out)
    local n = #Creatures.ORDER
    local arrowW, gap, pad = 28, 8, 24
    local slotW = math.floor((w - 2 * pad - 2 * arrowW - (n - 1) * gap) / n)
    local rowW = n * slotW + (n - 1) * gap
    local x0 = math.floor(x + (w - rowW) / 2)
    local h = ui.ROSTER_H
    ui.rosterRects = {}
    for i, id in ipairs(Creatures.ORDER) do
        local sx = x0 + (i - 1) * (slotW + gap)
        local chosen = (id == state.creatureId)
        local isLocked = state.unlocked and not state.unlocked[id]
        local cx, cy = sx + slotW / 2, y + h / 2
        if chosen then
            ui.button("focus", sx, y, slotW, h)
        elseif ui.has("ui_panel", "inset") then
            sprites:drawNineSlice("ui_panel", "inset", sx, y, slotW, h, 1)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
            love.graphics.rectangle("fill", sx, y, slotW, h)
        end
        local art = playerArt({ creatureId = id })
        if sprites and chosen and out == 0 then
            -- The real player swims a small window in the well. A newly
            -- chosen well takes it at once (no swim over from the last one).
            local prev = ui.titleRegion
            ui.titleRegion = { x = cx, y = cy, hw = 8, hh = 5, roster = id }
            if not (prev and prev.roster == id) then
                -- From the start screen it swims over to its well (the owner,
                -- 2026-12-03: the creature in view between every screen;
                -- ui.updateTitleSwim); a creature newly chosen here is
                -- simply in its own well.
                if prev and not prev.roster and ui.swim and not isLocked and not settings.reducedMotion then
                    ui.swimFly = { x0 = ui.swim.x, y0 = ui.swim.y, t0 = now() }
                else
                    ui.swimFly = nil
                    if ui.swim then ui.swim.x, ui.swim.y, ui.swim.vx, ui.swim.vy, ui.swim.retarget = cx, cy, 0, 0, 0 end
                    state:placePlayer(cx, cy)
                    fx.rig = nil                             -- its spine regrows here, not trailing in
                end
            end
            local px, py, pw, ph = love.graphics.getScissor()
            local x1, y1 = love.graphics.transformPoint(sx + 4, y + 4)
            local x2, y2 = love.graphics.transformPoint(sx + slotW - 4, y + h - 4)
            love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
                math.max(0, math.floor(x2 - x1)), math.max(0, math.floor(y2 - y1)))
            if ui.swimFly then
                -- (on its way here: drawTitle draws it, over the panel)
            elseif isLocked then
                sprites.tint = ui.LOCKED_TINT                -- a silhouette until it is earned
                sprites:draw(art, "idle", sprites:frameAt(art, "idle", now()), cx, cy, false, 0.85)
                sprites.tint = nil
            else
                drawPlayer(state)
            end
            love.graphics.setScissor(px, py, pw, ph)
        elseif sprites and not chosen then
            love.graphics.push()
            love.graphics.translate(math.floor(cx), math.floor(cy))
            love.graphics.scale(2 / 3, 2 / 3)
            if isLocked then sprites.tint = ui.LOCKED_TINT end
            sprites:draw(art, "idle", 1, 0, 0, false, isLocked and 0.85 or 0.7)
            sprites.tint = nil
            love.graphics.pop()
        end
        local badge = ui.creatureBadge(id)
        if badge then ui.drawBadge(badge, sx + slotW - 20, y + 18, 10) end
        ui.rosterRects[i] = { cx = cx, cy = cy, hw = slotW / 2, hh = h / 2 }
        -- Hovered (the mouse): an UPGRADES button into this creature's
        -- Workshop (the user's playtest notes, 2026-11-29).
        ui.rosterUpRects = ui.rosterUpRects or {}
        ui.rosterUpRects[i] = nil
        if ui.rosterHover == i then
            local bw, bh = slotW - 6, 24
            local bx, by = sx + 3, y + h - bh - 4
            ui.button(ui.rosterUpHot == i and "focus" or "normal", bx, by, bw, bh)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(AMBER, 1))
            local label = "UPGRADES"
            love.graphics.print(label, math.floor(bx + (bw - fonts.small:getWidth(label)) / 2),
                by + math.floor((bh - fonts.small:getHeight()) / 2) + (fonts.pixel and 1 or 0))
            ui.rosterUpRects[i] = { bx, by, bw, bh }
        end
    end
    -- The arrows: left/right (or the D-pad) step through the roster.
    love.graphics.setFont(fonts.mid)
    local motion = not settings.reducedMotion
    local nudge = motion and math.floor(4 * math.max(0, math.sin(now() * 4)) + 0.5) or 0
    local ay = y + (h - fonts.mid:getHeight()) / 2
    love.graphics.setColor(tint(AMBER, 0.6 + 0.4 * ui.wave(4)))
    love.graphics.print("<", x0 - arrowW + 4 - nudge, ay)
    love.graphics.print(">", x0 + rowW + arrowW - 4 - fonts.mid:getWidth(">") + nudge, ay)
    return y + h
end

-- Difficulty badges (the user's playtest notes, 2026-11-29): a creature's
-- and an item's deepest zone won. The zones are ordered, so the colours
-- climb one ramp, cool to hot (ivory at the Sunlight Zone to gold at the
-- Hadal), and the zone's initial is always printed on it: colour is never
-- the only channel.
fx.THREAT_COLORS = { [0] = IVORY, hex("#5AB4F5"), VIOLET, CORAL, AMBER }
-- The hand-drawn badges (zone_badges_small 20 px, zone_badges_large 30 px,
-- shown 1:1 like the card art), a frame a zone; the zone's initial is
-- printed on the badge's dark plate, in the zone's colour. A plain pill
-- r tall-half until the art loads.
ui.ZONE_FRAME = { [0] = "sunlight", "twilight", "midnight", "abyssal", "hadal" }
function ui.drawBadge(level, cx, cy, r)
    level = Threat.clamp(level)
    local zone = Threat.ZONES[level].zone               -- (the zone's badge and colour; its I or II printed: "MII")
    local c = fx.THREAT_COLORS[zone]
    local label = Threat.badge(level)
    local sheet = (r >= 14) and "zone_badges_large" or "zone_badges_small"
    if sprites and sprites.entities[sheet] then
        local x, y = math.floor(cx + 0.5), math.floor(cy + 0.5)
        sprites:drawScaled(sheet, "zones", sprites:named(sheet, "zones", ui.ZONE_FRAME[zone]), x, y, 0, 1 / Sprites.SCALE, 1)
        -- (The pixel font at the badge's own scale, 1x or 2x, to fit its plate.)
        local k = (r >= 14) and 2 or 1
        ui.badgeFonts = ui.badgeFonts or {}
        if ui.badgeFonts[k] == nil then ui.badgeFonts[k] = sprites:font("font_pixel_small", k) or false end
        local font = ui.badgeFonts[k] or fonts.small
        love.graphics.setFont(font)
        love.graphics.setColor(c[1], c[2], c[3], 1)
        love.graphics.print(label, math.floor(x - font:getWidth(label) / 2 + 0.5), math.floor(y - font:getHeight() / 2 + 0.5))
        return
    end
    local font = (r >= 14) and fonts.hud or fonts.small
    local hw = math.max(r, font:getWidth(label) / 2 + 5)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
    love.graphics.rectangle("fill", cx - hw - 2, cy - r - 2, 2 * hw + 4, 2 * r + 4, r + 2, r + 2)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.rectangle("fill", cx - hw, cy - r, 2 * hw, 2 * r, r, r)
    love.graphics.setFont(font)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
    love.graphics.print(label, math.floor(cx - font:getWidth(label) / 2 + 0.5),
        math.floor(cy - font:getHeight() / 2 + (fonts.pixel and 1 or 0) + 0.5))
end

-- A creature's badge: the highest Threat it has won at, or nil.
function ui.creatureBadge(id)
    local e = ui.profile and ui.profile.creature and ui.profile.creature[id]
    if e and (e.wins or 0) > 0 then return e.threat or 0 end
    return nil
end

-- The roster well under a window point (index into Creatures.ORDER), if any.
function ui.rosterAt(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i, r in pairs(ui.rosterRects or {}) do
        if math.abs(vx - r.cx) <= r.hw and math.abs(vy - r.cy) <= r.hh then return i end
    end
    return nil
end

-- Icons: a card's, in icons_items.

local function drawFallbackIcon(cx, cy, alpha, color)
    local c = color or MINT
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    love.graphics.rectangle("fill", cx - 16, cy - 16, 32, 32, 4, 4)
end

-- An item's icon: a former mutation's (or its evolution's, once evolved) or
-- a former trophy's.
local drawItemIconPlain
local function drawItemIcon(state, id, cx, cy, alpha)
    -- A held item wears its variant's look (fx.useVariant).
    local v = state and state.variants and state.variants[id]
    if v and fx.useVariant(v) then
        drawItemIconPlain(state, id, cx, cy, alpha)
        love.graphics.setShader()
        return
    end
    return drawItemIconPlain(state, id, cx, cy, alpha)
end
drawItemIconPlain = function(state, id, cx, cy, alpha)
    local d = Pool.def(id)
    if d and d.art then id = d.art end        -- a new card borrowing an old card's pictures (cards.lua)
    if sprites and sprites:has("icons_items", "icons") then
        local f = sprites:named("icons_items", "icons", id)
        if f then return sprites:draw("icons_items", "icons", f, cx, cy, false, alpha) end
    end
    drawFallbackIcon(cx, cy, alpha, AMBER)
end

-- The items the run holds, in display order.
function ui.heldItems(state)
    local ids = {}
    for _, id in ipairs(Pool.ORDER) do
        if Pool.held(state, id) then ids[#ids + 1] = id end
    end
    return ids
end

-- Held items as a centred row, each with its tier (I, II, III; amber once
-- evolved). focusId marks the one the draft's upgrade row has in focus;
-- while it does, items already at III are dimmed (they cannot be upgraded).
-- The run's damage by source (game.lua credit) as shares: { [item id] =
-- percent } for the grown items, and one line for the rest (the creature's
-- own attacks, poison, set bonuses), most first. nil when nothing was dealt.
local SOURCE_NAMES = { spit = "SPIT", shell = "SHELLS", harpoon = "HARPOON", bite = "BITE", burst = "BURST",
    jaw = "JAW", lures = "LURES", aura = "AURA", poison = "POISON", frenzy = "FRENZIED FISH", other = "OTHER" }
function ui.damageShares(state)
    local d = state.run and state.run.damage
    if not d then return nil end
    local total = 0
    for _, v in pairs(d) do total = total + v end
    if total <= 0 then return nil end
    local share, rest = {}, {}
    for src, v in pairs(d) do
        local pct = math.floor(v / total * 100 + 0.5)
        if Pool.held(state, src) then
            share[src] = (pct < 1 and v > 0) and "<1" or pct
        elseif pct >= 1 then
            local fam = src:match("^rank:(%u+)$")
            local rule = fam and Families.RANKS[fam] and Families.RANKS[fam][2]
            local name = (rule and rule.name:upper()) or SOURCE_NAMES[src]
                or (Pool.def(src) and Pool.def(src).name:upper()) or src:upper()
            rest[#rest + 1] = { name, pct }
        end
    end
    -- (Ties by name: the list came in a table's order, which changes from one
    -- launch to the next.)
    table.sort(rest, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local parts = {}
    for i = 1, math.min(5, #rest) do parts[#parts + 1] = rest[i][1] .. " " .. rest[i][2] .. "%" end
    return share, (#parts > 0) and table.concat(parts, "  /  ") or nil
end

-- share ({ [id] = percent }): the summary's damage screen, under each tier.
local function drawIconRow(state, cy, maxW, ids, focusId, share)
    love.graphics.setFont(fonts.small)
    if #ids == 0 then
        love.graphics.setColor(tint(IVORY, 0.6))
        love.graphics.printf("NO ITEMS YET", 0, cy - 8, VIEW_W, "center")
        return
    end
    local step = math.min(76, maxW / #ids)
    local x0 = VIEW_W / 2 - step * (#ids - 1) / 2
    for i, id in ipairs(ids) do
        local cx = x0 + (i - 1) * step
        local tier = Pool.tier(state, id)
        local maxed = focusId and tier >= Pool.MAX_TIER
        drawItemIcon(state, id, cx, cy, maxed and 0.35 or 1)
        love.graphics.setColor(tint(IVORY, maxed and 0.35 or 0.75))
        love.graphics.printf(ROMAN[tier] or "", cx - 30, cy + 28, 60, "center")
        if share then
            local pct = share[id]
            love.graphics.setColor(tint(pct and AMBER or IVORY, pct and 1 or 0.35))
            love.graphics.printf(pct and (pct .. "%") or "-", cx - 34, cy + 44, 68, "center")
        end
        if id == focusId then ui.lumenRim(cx, cy + 6, math.max(40, step - 8), 64, 0.9) end
    end
end

local function formatTime(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- Menus (the user's request, 2026-11-29: a proper start screen and pause
-- screen with settings to select from, the start screen with big stylized
-- PLAY, OPTIONS, QUIT and COLLECTION buttons). Big buttons that bob and lean (ui.layer) and swell when
-- focused, in the button theme below. Keys, pad and mouse all work; Esc
-- steps back.
--
-- The button theme, "bone and lumen" (the user: "the buttons need to be in
-- the colors and visual language of the rest of the game", and "the
-- highlights around the selected button should be more like the
-- bioluminescent lights of the jellyfish"):
--   body       the UI kit's own button (ui_button, art/STYLE.md "UI
--              standard"): a bone rim over gristle and flesh; focus lights
--              the bone and bloods the lining.
--   photophore a pixel light organ beside the label, in one of the palette's
--              bioluminescence ramps, naming the action (ui.LUMEN): glow for
--              going on, amber for options, mint for the player's own
--              collection, violet for Cores and leaving, ember (the only red
--              light, danger) for quitting. Its halo breathes with the music.
--   label      ivory caps over a VOID shadow, as all UI text.
--   focus      a jellyfish's lights round the button (ui.lumenRim).
ui.LUMEN = {                       -- dark rim, body, core (art/palette.lua)
    glow   = { hex("#0F5A99"), hex("#4FD8FF"), hex("#A8E6FF") },
    amber  = { hex("#94453B"), hex("#F1C66A"), hex("#FDF0A6") },
    mint   = { hex("#1E6A71"), hex("#80E0A2"), hex("#CFF5A6") },
    violet = { hex("#5A3FB0"), hex("#9D7FF2"), hex("#E9CCFA") },
    ember  = { hex("#7A0F22"), hex("#FF2E3F"), hex("#FFC4CC") },
}
ui.MAIN_MENU = {
    { id = "play",       label = "PLAY",       lamp = "glow" },
    { id = "options",    label = "OPTIONS",    lamp = "amber" },
    { id = "quit",       label = "QUIT",       lamp = "ember" },
    { id = "collection", label = "COLLECTION", lamp = "mint" },
}
ui.PAUSE_MENU = {
    { id = "resume",  label = "RESUME",    lamp = "glow" },
    { id = "items",   label = "YOUR BODY", lamp = "mint" },
    { id = "options", label = "OPTIONS",   lamp = "amber" },
    { id = "menu",    label = "MAIN MENU", lamp = "violet", confirm = "ABANDON RUN?" },
    { id = "quit",    label = "QUIT GAME", lamp = "ember", confirm = "QUIT? THE RUN ENDS" },
}

-- The photophore: a 5x5 art-px orb (dark rim, lit body, bright core) drawn
-- at 3x with its top-left at x, y.
ui.ORB = { ".ddd.", "dmmmd", "dmcmd", "dmmmd", ".ddd." }
function ui.drawOrb(ramp, x, y)
    for r = 1, 5 do
        local row = ui.ORB[r]
        for c = 1, 5 do
            local ch = row:sub(c, c)
            if ch ~= "." then
                local col = (ch == "d") and ramp[1] or ((ch == "m") and ramp[2] or ramp[3])
                love.graphics.setColor(col[1], col[2], col[3], 1)
                love.graphics.rectangle("fill", x + (c - 1) * 3, y + (r - 1) * 3, 3, 3)
            end
        end
    end
end

-- The focus: a jellyfish's lights round a button (centre cx, cy; size w, h).
-- A ring of photophores 3 art px outside its rim, in the enemies' glow blue,
-- with two lights chasing round it like an Atolla's pinwheel, each shifting
-- through the prism like a comb jelly's row; a soft halo under them; the
-- whole ring flares on the music's beat. Additive on screen, plain alpha in a
-- layer canvas (ui.splitBlend). power 0..1 dims it (a disabled button).
function ui.lumenRim(cx, cy, w, h, power)
    power = power or 1
    local L = fx.light
    local calm = settings.reducedMotion
    local t = calm and 0 or now()
    local tex = fx.glowTex()
    local g = ui.LUMEN.glow
    love.graphics.setBlendMode(ui.splitBlend())
    love.graphics.setColor(g[2][1], g[2][2], g[2][3], (0.16 + 0.12 * L.beat) * power)
    love.graphics.draw(tex, cx, cy, 0, (w + 70) / 32 * 1.1, (h + 70) / 32 * 1.25, 16, 16)
    -- The ring: dots every 9 px round a rounded rectangle 9 px outside.
    local hw, hh, r = w / 2 + 9, h / 2 + 9, 12
    local sx, sy = 2 * (hw - r), 2 * (hh - r)
    local per = 2 * sx + 2 * sy + 2 * math.pi * r
    local n = math.max(8, math.floor(per / 9))
    local head = (t * 0.42) % 1
    -- The perimeter clockwise from the top-left: each edge is { length,
    -- start x, start y, dx, dy }; each corner arc { length, centre x,
    -- centre y, start angle }.
    local q = math.pi * r / 2
    local segs = {
        { sx, cx - hw + r, cy - hh, 1, 0 }, { q, cx + hw - r, cy - hh + r, -math.pi / 2 },
        { sy, cx + hw, cy - hh + r, 0, 1 }, { q, cx + hw - r, cy + hh - r, 0 },
        { sx, cx + hw - r, cy + hh, -1, 0 }, { q, cx - hw + r, cy + hh - r, math.pi / 2 },
        { sy, cx - hw, cy + hh - r, 0, -1 }, { q, cx - hw + r, cy - hh + r, math.pi },
    }
    for i = 0, n - 1 do
        local s = i / n * per
        local px, py
        for _, sg in ipairs(segs) do
            if s <= sg[1] then
                if sg[5] then
                    px, py = sg[2] + sg[4] * s, sg[3] + sg[5] * s
                else
                    local a = sg[4] + s / r
                    px, py = sg[2] + math.cos(a) * r, sg[3] + math.sin(a) * r
                end
                break
            end
            s = s - sg[1]
        end
        px, py = px or cx, py or cy - hh
        local u = i / n
        local d = math.min((head - u) % 1, (head + 0.5 - u) % 1)     -- behind the nearer chase light
        local chase = calm and 0.3 or math.exp(-d * 16)
        local a = (0.38 + 0.62 * chase + (calm and 0 or 0.35 * L.beat)) * power
        local cr, cg, cb = g[2][1], g[2][2], g[2][3]
        if chase > 0.35 then                                 -- the chase lights run the prism
            local pr, pg, pb = fx.rainbow(u * 2 + t * 0.15)
            local k = (chase - 0.35) / 0.65
            cr, cg, cb = cr + (pr - cr) * k, cg + (pg - cg) * k, cb + (pb - cb) * k
        end
        -- Each photophore: a bloom, then a lit pixel (two art px where the
        -- chase light is, like a jelly's brightest rim lights).
        local bloom = 18 + 16 * chase
        love.graphics.setColor(cr, cg, cb, a * 0.55)
        love.graphics.draw(tex, px, py, 0, bloom / 32, bloom / 32, 16, 16)
        local core = g[3]
        love.graphics.setColor(core[1] + (cr - core[1]) * 0.4, core[2] + (cg - core[2]) * 0.4,
            core[3] + (cb - core[3]) * 0.4, a)
        local dot = (chase > 0.5) and 6 or 3
        love.graphics.rectangle("fill", math.floor(px - dot / 2), math.floor(py - dot / 2), dot, dot)
    end
    love.graphics.setBlendMode("alpha")
end
-- On the title: "main" (the four buttons) or "play" (choose a creature).
ui.menu, ui.menuFocus, ui.pauseFocus = "main", 1, 1
ui.menuLift = {}          -- [key] = 0..1, eased toward focused
ui.menuRects = {}         -- [key] = { cx, cy, hw, hh } on screen, for the mouse

-- A button's width for its label (and its confirm question): the lamp,
-- the label and margins.
function ui.bigButtonW(b, min)
    local w = fonts.mid:getWidth(b.label)
    if b.confirm then w = math.max(w, fonts.mid:getWidth(b.confirm)) end
    return math.max(min or 0, w + 62)
end

-- One button in its layer (unscaled, at x, y, w, h), in the theme above.
-- armed: a confirm is waiting (the question, shaking, its lamp turned ember).
function ui.drawBigButton(b, x, y, w, h, focused, armed)
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ui.LUMEN[armed and "ember" or b.lamp], x + 15, math.floor(y + h / 2 - 7.5))
    local label = armed and b.confirm or b.label
    love.graphics.setFont(fonts.mid)
    local lx, lw = x + 34, w - 46
    local ty = math.floor(y + (h - fonts.mid:getHeight()) / 2) + (fonts.pixel and 3 or 0)
    local shake = (armed and not settings.reducedMotion) and math.floor(2 * math.sin(now() * 40) + 0.5) or 0
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
    love.graphics.printf(label, lx + shake + 3, ty + 3, lw, "center")
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf(label, lx + shake, ty, lw, "center")
end

-- A button drawn at its centre: its lamp's halo (breathing with the music,
-- brighter when focused), its layer (leaning and bobbing unless focused),
-- and, focused, the jellyfish lights round it. key names its focus easing
-- and its rect for the mouse.
function ui.placeButton(key, b, cx, cy, w, h, focused, base, armed, seed)
    local L = fx.light
    local f = ui.menuLift[key] or 0
    local motion = not settings.reducedMotion
    local t = now()
    local sc = base * (1 + 0.12 * f)
    local rot = motion and (0.022 * math.sin(t * 1.1 + seed * 1.7) * (1 - f)) or 0
    local dy = (motion and 3 * math.sin(t * 1.6 + seed * 0.9) or 0) - 5 * f
    local ramp = ui.LUMEN[armed and "ember" or b.lamp]
    local lampX = cx + (15 + 7.5 - w / 2) * sc               -- the orb's centre, scaled about the button's
    love.graphics.setBlendMode(ui.splitBlend())
    local tex = fx.glowTex()
    love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3],
        0.22 + 0.3 * f + (motion and 0.3 or 0.08) * L.beat)
    love.graphics.draw(tex, lampX, cy + dy, 0, 62 * sc / 32, 62 * sc / 32, 16, 16)
    love.graphics.setBlendMode("alpha")
    local x, y = cx - w / 2, cy - h / 2
    ui.layer(key, x, y, w, h, function() ui.drawBigButton(b, x, y, w, h, focused, armed) end, nil, nil, nil,
        rot, sc, dy, 0.35 + 0.35 * f)
    if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
    ui.menuRects[key] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
end

-- Per frame: each button eases toward focused (1) or not (0).
function ui.updateMenus(dt)
    local function ease(key, on)
        local v = ui.menuLift[key] or 0
        ui.menuLift[key] = v + ((on and 1 or 0) - v) * math.min(1, dt * 12)
    end
    for i = 1, #ui.MAIN_MENU do ease("main" .. i, ui.menuFocus == i) end
    for i = 1, #ui.PAUSE_MENU do ease("pause" .. i, ui.pauseFocus == i) end
    for i = 1, 2 do ease("corner" .. i, ui.cornerFocus == i) end
    ease("modify1", ui.modifyFocus == 1)
    for i = 1, 2 do ease("tide" .. i, ui.tideFocus == i) end
end

-- The button (key prefix and index) under a window point, if any.
function ui.buttonAt(mx, my, prefix, n)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i = 1, n do
        local r = ui.menuRects[prefix .. i]
        if r and math.abs(vx - r.cx) <= r.hw and math.abs(vy - r.cy) <= r.hh then return i end
    end
    return nil
end

-- The keys the main and pause menus take (the rest keep their usual jobs).
ui.MENU_KEYS = { left = true, right = true, up = true, down = true, a = true, d = true, w = true, s = true,
    ["return"] = true, kpenter = true, space = true, escape = true, backspace = true, p = true }

-- The main menu ---------------------------------------------------------------
function ui.drawMainMenu(state)
    if not ui.drawTitleReef(1) then drawDim(0.68) end
    local top = 40
    if ui.has("logo", "drip") then
        local e = sprites.entities.logo
        local lw, lh = e.w * Sprites.SCALE, e.h * Sprites.SCALE
        local motion = not settings.reducedMotion
        local t = now()
        -- Larger for the 16:9 view (ui.LOGO_MENU; was 1.12x): a layer scales
        -- about its centre, so its box is set down by half the growth and
        -- its top edge stays where it was.
        local S = ui.LOGO_MENU
        local lx = math.floor((VIEW_W - lw) / 2)
        local ly = top + math.floor(lh * (S - 1.12) / 2)
        ui.layer("logo", lx, ly, lw, lh, ui.drawLogo, lx, ly, nil,
            motion and 0.03 * math.sin(t * 0.9) or 0, motion and (S + 0.02 * math.sin(t * 1.3)) or S,
            motion and 3 * math.sin(t * 1.7) or 0, 0.5)
        top = top + math.floor(lh * S)
    else
        love.graphics.setFont(fonts.big)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.printf("REEF REAPER", 0, top, VIEW_W, "center")
        top = top + fonts.big:getHeight()
    end
    love.graphics.setFont(fonts.small)
    ui.shadowPrintf("A small predator in a sea of them. Eat everything.", 0, top + 6, VIEW_W, "center", IVORY, 0.8)
    local prof = ui.profile
    if prof and prof.runs > 0 then
        ui.shadowPrintf(string.format("PEARLS %d   BEST WAVE %d   RUNS %d   WINS %d", prof.cores, prof.best.wave,
            prof.runs, prof.wins), 0, 10, VIEW_W - 16, "right", AMBER, 0.8)
    end

    -- The chosen creature swims the open water between the logo and buttons.
    local rowY = 606
    local waterTop, waterBottom = top + 40, rowY - 70
    ui.titleRegion = { x = VIEW_W / 2, y = (waterTop + waterBottom) / 2, hw = 300,
        hh = math.max(10, (waterBottom - waterTop) / 2 - 30) }
    local locked = state.unlocked and not state.unlocked[state.creatureId]
    if sprites then
        if locked then
            local art = playerArt(state)
            sprites.tint = ui.LOCKED_TINT
            sprites:draw(art, "idle", sprites:frameAt(art, "idle", now()), ui.titleRegion.x, ui.titleRegion.y, false, 0.85)
            sprites.tint = nil
        else
            drawPlayer(state)
        end
    end

    -- The buttons in a row, sized to their labels; the first (PLAY, or
    -- CONTINUE over a saved run) the biggest.
    local base, gap = 1.2, 14
    local sizes, total = {}, 0
    for i, b in ipairs(ui.MAIN_MENU) do
        local w = ui.bigButtonW(b, i == 1 and 170 or 110)
        local h = (i == 1) and 50 or 42
        sizes[i] = { w, h }
        total = total + w * base + ((i > 1) and gap or 0)
    end
    -- (Five buttons over a saved run: the row shrinks to fit the screen.)
    local gaps = gap * (#ui.MAIN_MENU - 1)
    if total > VIEW_W - 80 then
        local k = (VIEW_W - 80 - gaps) / (total - gaps)
        base, total = base * k, VIEW_W - 80
    end
    local x = (VIEW_W - total) / 2
    local order = {}
    for i = 1, #ui.MAIN_MENU do
        if i ~= ui.menuFocus then order[#order + 1] = i end
    end
    order[#order + 1] = ui.menuFocus                     -- the focused one on top
    local centres = {}
    for i, s in ipairs(sizes) do
        centres[i] = x + s[1] * base / 2
        x = x + s[1] * base + gap
    end
    for _, i in ipairs(order) do
        ui.placeButton("main" .. i, ui.MAIN_MENU[i], centres[i], rowY, sizes[i][1], sizes[i][2],
            ui.menuFocus == i, base, ui.menuArmed == ui.MAIN_MENU[i].id, i)
    end
    ui.drawSaveNotice(rowY - 160)
end

-- The run saved mid-way (runsave.lua; the owner's decision for 1.0: mid-run
-- saves). Every wave's and boss fight's start writes run.sav
-- (Game.onCheckpoint), so a run left by MAIN MENU, QUIT GAME, closing the
-- window or a crash comes back from there: CONTINUE on the title. A run
-- that ends (bankRun), a new run, or an erase deletes it; PLAY over a saved
-- run asks first (START OVER?). ui.savedRun: a run is kept now. One this
-- build can't read is moved aside instead (ui.checkSavedRun).
ui.MAIN_BASE = ui.MAIN_MENU
function ui.refreshMenus()
    local list = {}
    if ui.savedRun then list[#list + 1] = { id = "continue", label = "CONTINUE", lamp = "glow" } end
    for _, b in ipairs(ui.MAIN_BASE) do
        if b.id == "play" then b.confirm = ui.savedRun and "START OVER?" or nil end
        list[#list + 1] = b
    end
    ui.MAIN_MENU = list
    ui.menuFocus = math.max(1, math.min(ui.menuFocus or 1, #list))
    for _, b in ipairs(ui.PAUSE_MENU) do
        if b.id == "menu" then b.confirm = (not ui.savedRun) and "ABANDON RUN?" or nil end
        if b.id == "quit" then b.confirm = ui.savedRun and "QUIT? THE RUN IS KEPT" or "QUIT? THE RUN ENDS" end
    end
end
function ui.discardSavedRun()
    if not ui.saveLocked and (ui.savedRun or love.filesystem.getInfo(RunSave.FILE)) then
        pcall(love.filesystem.remove, RunSave.FILE)
    end
    ui.savedRun = false
    ui.refreshMenus()
end
Game.onCheckpoint = function(state, kind)
    if state ~= game or ui.saveLocked then return end   -- (the title's swarm, a tool's game: not the player's run)
    local text, why = RunSave.snapshot(state, kind, require("version"))
    if text and pcall(love.filesystem.write, RunSave.FILE, text) then
        if not ui.savedRun then ui.savedRun = true; ui.refreshMenus() end
    else
        print("The run was not saved: " .. tostring(why))
    end
end
function ui.continueRun()
    local ok, text = pcall(love.filesystem.read, RunSave.FILE)
    local st, kind = RunSave.load(ok and text or nil, Game)
    if not st then
        ui.checkSavedRun()                              -- (kept aside, and the title says so)
        Sound.play("hit", 0.6)
        return
    end
    ui.menuArmed, ui.menu = nil, "main"
    ui.resuming = true                                 -- (the run-start reset keeps its save)
    game = st
    game:setAimAssist(settings.aimAssist ~= false)
    Game.resumeCheckpoint(game, kind)
    Sound.play("pickup")
end

-- Whether a run is saved (CONTINUE on the title). One this build can't read is
-- moved aside, never deleted (runsave.lua RunSave.check), and the title says
-- so (ui.saveNotice) until a button there is pressed. ui.saveLocked: it could
-- not be moved, so nothing is written over it.
function ui.checkSavedRun()
    local status, name = RunSave.check(love.filesystem, Game, os.date("%Y%m%d-%H%M%S"))
    ui.savedRun, ui.saveLocked = status == "ok", status == "stuck"
    if status == "aside" then
        ui.saveNotice = "YOUR SAVED RUN CAN'T BE READ BY THIS VERSION OF THE GAME, SO IT CAN'T BE CONTINUED. "
            .. "IT WAS NOT DELETED: IT IS KEPT IN THE SAVE FOLDER AS " .. name .. "."
    elseif status == "stuck" then
        ui.saveNotice = "YOUR SAVED RUN CAN'T BE READ OR MOVED ASIDE. IT IS LEFT AS IT IS, "
            .. "AND NEW RUNS ARE NOT SAVED UNTIL THE GAME CAN MOVE IT."
    end
    ui.refreshMenus()
end

-- That notice, on the title under the tagline, clear of the creature (above y).
function ui.drawSaveNotice(y)
    if not ui.saveNotice then return end
    local font = fonts.small
    local w = 820
    local _, lines = font:getWrap(ui.saveNotice, w - 32)
    local h = #lines * font:getHeight() + 24
    local x = (VIEW_W - w) / 2
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.95)
    love.graphics.rectangle("fill", x, y - h, w, h, 6, 6)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
    love.graphics.rectangle("line", x + 0.5, y - h + 0.5, w - 1, h - 1, 6, 6)
    love.graphics.setFont(font)
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
    love.graphics.printf(ui.saveNotice, x + 16, y - h + 12, w - 32, "center")
end

function ui.menuActivate(id)
    ui.saveNotice = nil                                  -- (told once: a button pressed, it goes)
    if id == "continue" then ui.continueRun(); return end
    if id == "play" and ui.savedRun then                 -- (a saved run: asked first)
        if ui.menuArmed ~= "play" then ui.menuArmed = "play"; Sound.play("hit", 0.9); return end
        ui.menuArmed = nil
        ui.discardSavedRun()
    end
    if id == "play" then
        ui.menu, ui.cornerFocus = "play", nil
        Sound.play("pickup")
    elseif id == "options" then
        ui.openSettings()
    elseif id == "quit" then
        love.event.quit()
    elseif id == "collection" then
        ui.openCollection()
    end
end

function ui.menuKey(key)
    local n = #ui.MAIN_MENU
    if key == "left" or key == "a" or key == "up" or key == "w" then
        ui.menuFocus, ui.menuArmed = (ui.menuFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "right" or key == "d" or key == "down" or key == "s" then
        ui.menuFocus, ui.menuArmed = ui.menuFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.menuActivate(ui.MAIN_MENU[ui.menuFocus].id)
    elseif key == "escape" or key == "backspace" then
        local q = 1
        for i, b in ipairs(ui.MAIN_MENU) do if b.id == "quit" then q = i end end
        if ui.menuArmed then ui.menuArmed = nil; Sound.play("hit", 1.6); return end   -- (Esc first takes back a confirm)
        if ui.menuFocus ~= q then Sound.play("hit", 1.6) end
        ui.menuFocus = q                                  -- Esc finds QUIT, it does not press it
    end
end

-- The creature screen's corner button: back to the menu. (The Workshop is
-- MODIFY CREATURE now, under the creature's panel: ui.MODIFY.)
ui.CORNER = {
    { id = "back",     label = "< MENU",   lamp = "glow" },
}
-- MODIFY CREATURE: the chosen creature's Workshop, in its panel under the
-- depth picker (the owner, 2026-12-03: "relocate the customization button.
-- It should be under the creature select area and say 'modify creature'";
-- in the corner it was the mouse's alone; under the panel it fell off the
-- screen for four of the six, whose panels fill it). The pad's Triangle / Y (and Tab) opens it too, shown
-- under it (Controls.button: "tab").
ui.MODIFY = { id = "modify", label = "MODIFY CREATURE", lamp = "violet" }
ui.MODIFY_H = 66                                  -- its room at the right column's foot (its key under it)
function ui.drawCorners()
    -- Stacked in the left margin, clear of the logo.
    local w = 0
    for _, b in ipairs(ui.CORNER) do w = math.max(w, ui.bigButtonW(b)) end
    for i, b in ipairs(ui.CORNER) do
        ui.placeButton("corner" .. i, b, 16 + w * 0.8 / 2, 30 + (i - 1) * 40, w, 34, ui.cornerFocus == i, 0.8, false, i + 4)
    end
end

function ui.cornerActivate(i)
    if i == 1 then
        ui.menu = "main"
        Sound.play("pickup")
    end
end

-- The pause menu ----------------------------------------------------------------
function ui.drawPauseMenu(state)
    ui.backdrop("pause", 0.86)
    love.graphics.setFont(fonts.big)
    ui.heading("PAUSED", 0, 112, VIEW_W, IVORY, MINT, 3)
    love.graphics.setFont(fonts.small)
    local info = string.format("WAVE %d   LEVEL %d   %s", state.wave or 1, state.level or 1,
        Creatures.get(state.creatureId).name:upper())
    if state.run and (state.run.threat or 0) > 0 then info = info .. "   " .. Threat.name(state.run.threat):upper() end
    ui.shadowPrintf(info, 0, 176, VIEW_W, "center", AMBER, 0.85)
    local w, h, base = 0, 42, 1.3
    for _, b in ipairs(ui.PAUSE_MENU) do w = math.max(w, ui.bigButtonW(b)) end
    local order = {}
    for i = 1, #ui.PAUSE_MENU do
        if i ~= ui.pauseFocus then order[#order + 1] = i end
    end
    order[#order + 1] = ui.pauseFocus
    for _, i in ipairs(order) do
        ui.placeButton("pause" .. i, ui.PAUSE_MENU[i], VIEW_W / 2, 262 + (i - 1) * 76, w, h,
            ui.pauseFocus == i, base, ui.pauseArmed == i, i)
    end
end

function ui.openPause()
    ui.pauseFocus, ui.pauseArmed = 1, nil
end

-- A choice: resume, options, or (pressed twice: it asks first) leave the run.
function ui.pauseActivate(i)
    local b = ui.PAUSE_MENU[i]
    if b.confirm and ui.pauseArmed ~= i then
        ui.pauseArmed = i
        Sound.play("hit", 0.9)
        return
    end
    ui.pauseArmed = nil
    if b.id == "resume" then
        Game.keypressed(game, "p")
        Sound.play("pickup")
    elseif b.id == "items" then
        ui.openBody()
    elseif b.id == "options" then
        ui.openSettings()
    elseif b.id == "menu" then
        ui.toMenu()
    elseif b.id == "quit" then
        love.event.quit()
    end
end

function ui.pauseKey(key)
    local n = #ui.PAUSE_MENU
    if key == "up" or key == "w" then
        ui.pauseFocus, ui.pauseArmed = (ui.pauseFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "down" or key == "s" or key == "tab" then
        ui.pauseFocus, ui.pauseArmed = ui.pauseFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.pauseActivate(ui.pauseFocus)
    elseif key == "escape" or key == "p" or key == "backspace" then
        if ui.pauseArmed then
            ui.pauseArmed = nil                           -- Esc first takes back a confirm
        else
            ui.pauseActivate(1)
        end
    end
end

-- The collection ------------------------------------------------------------------
-- Every creature, item and evolution, browsable: a grid of icons and the
-- focused one's card. Locked creatures show as silhouettes with how to earn
-- them.
ui.COLLECTION_TABS = { "CREATURES", "ITEMS", "FAMILIES", "MILESTONES", "FISH", "RECORDS" }
ui.collection = { open = false, tab = 1, index = 1, scroll = 0, variant = 1 }
-- The items tab shows each item's card (the user, 2026-11-29: "The cards
-- should also be part of the collection"), in the variant chosen here.
ui.COLL_VARIANTS = { "base", "shiny", "foil", "holo", "negative" }

function ui.openCollection()
    ui.collection.open, ui.collection.t0, ui.collection.held = true, now(), false
    ui.collection.scroll = 0
    Sound.play("pickup")
end

-- What the run's items do, mid-run (the user's playtest notes, 2026-11-29:
-- "We should be able to toggle a view to see what upgrades do"): the
-- Collection with one tab, YOUR ITEMS. I (or the pause menu) opens it; the
-- run pauses while it is open and goes on when it closes.
function ui.openHeld()
    local C = ui.collection
    if not game then return end
    C.resumeAfter = false
    if game.mode == "playing" or game.mode == "waveclear" then
        Game.keypressed(game, "p")                   -- pause the run under it
        C.resumeAfter = game.mode == "paused"
    end
    C.open, C.t0, C.held, C.index, C.scroll = true, now(), true, 1, 0
    Sound.play("pickup")
end

-- The Collection's tabs and entries: held mode has its own.
function ui.collTabs()
    return ui.collection.held and { "YOUR ITEMS" } or ui.COLLECTION_TABS
end
function ui.collList()
    local C = ui.collection
    if C.held then return ui.heldEntries() end
    return ui.collectionItems(C.tab)
end
function ui.collLayoutTab()
    local C = ui.collection
    return C.held and 2 or C.tab                    -- held items lay out as the items tab
end

-- The run's items: each at its tier, in the creature's own words, with what
-- III does.
function ui.heldEntries()
    local out = {}
    local state = game
    if not state then return out end
    local creature = state.creatureId
    for _, id in ipairs(Pool.ORDER) do
        if Pool.held(state, id) then
            local def = Pool.def(id)
            local tier = Pool.tier(state, id)
            local text = Pool.text(id, creature, tier)
            if tier < Pool.MAX_TIER then text = text .. "\nAt III: " .. Pool.text(id, creature, Pool.MAX_TIER) end
            local note
            local v = state.variants and state.variants[id]
            if v then note = fx.variantText(v):upper() end
            out[#out + 1] = { name = (v and (Cards.VARIANTS[v].name .. " ") or "") .. def.name:upper() .. " " .. (ROMAN[tier] or ""),
                text = text, note = note, id = id, tier = tier, variant = v,
                atIII = (tier < Pool.MAX_TIER) and Pool.text(id, creature, Pool.MAX_TIER) or nil,
                tags = ui.cardFamilies(id), icon = function(cx, cy) drawItemIcon(state, id, cx, cy, 1) end }
        end
    end
    if #out == 0 then
        out[1] = { name = "NO ITEMS YET", text = "Level up to take your first.", icon = function() end }
    end
    return out
end

-- The entries of a tab: { name, text, note, tags, icon = function(cx, cy) }.
-- A fish's picture for the fish book: its own art, or its stand-in tinted,
-- in its idle (or its whole pose), sized to the grid's cell.
function ui.fishIcon(kind, cx, cy, a, unseen, champ)
    local name = kind
    local stand = Game.ART_STANDIN[kind]
    if champ and sprites.entities[champ] then name = champ
    elseif stand and not sprites.entities[kind] then name = stand end
    local e = sprites.entities[name]
    if not e then return end
    local anim = e.anims.idle and "idle" or (e.anims.idle_intact and "idle_intact") or next(e.anims)
    local k = math.min(champ and 1.6 or 1.2, 52 / (math.max(e.w, e.h) * Sprites.SCALE))
    sprites.tint = unseen and ui.LOCKED_TINT or ((stand and name == stand) and fx.STANDIN_TINT[kind]) or nil
    sprites:drawScaled(name, anim, sprites:frameAt(name, anim, now()), cx, cy, 0, k, unseen and 0.85 or (a or 1))
    sprites.tint = nil
end

function ui.collectionItems(tab)
    local out = {}
    if tab == 5 then
        -- The fish book (fishbook.lua): each fish met, what it does and the
        -- answer; the rest "?" (met: save.lua seen.fish_<type>).
        local Fishbook = require("fishbook")
        local function met(key)
            return Save.hasSeen(ui.profile, key) or (game and game.run and game.run.seen and game.run.seen[key]) or false
        end
        local n, total = 0, #Fishbook.ORDER + #Fishbook.CHAMPIONS
        for _, kind in ipairs(Fishbook.ORDER) do if met(Fishbook.key(kind)) then n = n + 1 end end
        for _, id in ipairs(Fishbook.CHAMPIONS) do if met(Fishbook.champKey(id)) then n = n + 1 end end
        local note = "MET " .. n .. " OF " .. total .. "."
        for _, kind in ipairs(Fishbook.ORDER) do
            local seen = met(Fishbook.key(kind))
            local def = Game.ENEMY_TYPES[kind]
            out[#out + 1] = { name = seen and (def and def.name or kind):upper() or "???",
                text = seen and Fishbook.TEXT[kind] or "Not met yet. Once a run meets this fish, it joins the book.",
                note = note, locked = not seen,
                icon = function(cx, cy, a) ui.fishIcon(kind, cx, cy, a, not seen) end }
        end
        for _, id in ipairs(Fishbook.CHAMPIONS) do
            local D = Champions.DEFS[id]
            local seen = met(Fishbook.champKey(id))
            out[#out + 1] = { name = seen and D.name or "??? (A CHAMPION)",
                text = seen and (D.blurb .. " Spit barely scratches a champion; your dash bites go through.")
                    or "Not met yet. Each depth's champion waits at the end of its third wave.",
                note = note, locked = not seen,
                icon = function(cx, cy, a) ui.fishIcon(D.type, cx, cy, a, not seen, "champ_" .. id) end }
        end
        return out
    end
    if tab == 1 then
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.get(id)
            local locked = game and game.unlocked and not game.unlocked[id]
            -- Its badge (the highest Threat won) shows on the card, with its line.
            out[#out + 1] = { name = c.name:upper(), text = c.blurb,
                note = locked and ("LOCKED. TO UNLOCK: " .. c.unlock.text) or nil, locked = locked,
                badge = (not locked) and ui.creatureBadge(id) or nil,
                icon = function(cx, cy)
                    local art = c.art
                    if not sprites:has(art, "idle") then art = c.fallbackArt or "interceptor" end
                    if locked then sprites.tint = ui.LOCKED_TINT end
                    sprites:draw(art, "idle", sprites:frameAt(art, "idle", now()), cx, cy, false, locked and 0.85 or 1)
                    sprites.tint = nil
                end }
        end
    elseif tab == 2 then
        -- Every card: its tier I and what III does. A card no run has
        -- offered yet is a "?" (discovery: the systems review 4.9, the
        -- owner's picks, 2026-12-02); the run under way counts.
        local function seenCard(id)
            return Save.hasSeen(ui.profile, id) or (game and game.run and game.run.seen and game.run.seen[id]) or false
        end
        local seenN = 0
        for _, id in ipairs(Pool.ORDER) do if seenCard(id) then seenN = seenN + 1 end end
        local noVariants = (ui.closedSystems() or {}).variants
        local unseenNote = "SEEN " .. seenN .. " OF " .. #Pool.ORDER .. " CARDS."
        for _, id in ipairs(Pool.ORDER) do
          if not seenCard(id) then
            out[#out + 1] = { name = "???", text = "Not seen yet. Once a run offers you this card, it joins the Collection.",
                note = unseenNote, unseen = true,
                icon = function(cx, cy, a)
                    a = a or 1
                    love.graphics.setColor(1, 1, 1, 0.06 * a)
                    love.graphics.circle("fill", cx, cy, 24, 24)
                    love.graphics.setColor(tint(RULE, a))
                    love.graphics.setLineWidth(2)
                    love.graphics.circle("line", cx, cy, 24, 24)
                    love.graphics.setLineWidth(1)
                    love.graphics.setFont(fonts.mid)
                    love.graphics.setColor(tint(IVORY, 0.55 * a))
                    love.graphics.printf("?", cx - 24, cy - math.floor(fonts.mid:getHeight() / 2), 48, "center")
                end }
          else
            local def = Pool.def(id)
            local note
            local extra                                  -- what the card's footnote has no room for
            if def.keystone then
                local m = Milestones.forKeystone(id)
                local open = m and ui.profile and Milestones.done(ui.profile, m)
                local fam = def.family and (Families.NAME[def.family] or def.family):upper()
                note = "KEYSTONE: in a boss's spoils, one a run" .. (fam and
                    (", once you have grown " .. fam .. " (RANK 4 FROM THE SECOND BOSS).") or ".")
                    .. ((m and not open) and ("  OPENS WITH THE MILESTONE " .. m.name:upper() .. ".") or "")
                extra = "KEYSTONE: from a boss, one a run" .. (fam and (", with " .. fam) or "") .. "."
                    .. ((m and not open) and (" OPENS WITH " .. m.name:upper() .. ".") or "")
            end
            local found = {}
            for _, v in ipairs(Cards.VARIANT_ORDER) do found[v] = Save.hasVariant(ui.profile, id, v) end
            out[#out + 1] = { name = def.name:upper(), text = def.text[1] .. "\nAt III: " .. def.text[3],
                badge = ui.profile and ui.profile.badge and ui.profile.badge[id], variants = (not noVariants) and found or nil,
                id = id, tier = 1, atIII = def.text[3], extra = extra,
                note = note, tags = ui.cardFamilies(id), icon = function(cx, cy, a) drawItemIcon(nil, id, cx, cy, a or 1) end }
          end
        end
    elseif tab == 4 then
        -- Milestones (Phase 6): goals across runs, their progress and reward.
        for _, m in ipairs(Milestones.LIST) do
            local p = ui.profile
            local done = p and Milestones.done(p, m)
            local have, goal = 0, m.goal
            if p then have, goal = Milestones.progress(p, m) end
            local opens = Milestones.opensText(m)
            local reward = ((m.cores > 0) and ("+" .. m.cores .. " PEARLS") or "")
                .. (opens and (((m.cores > 0) and "; " or "") .. "OPENS " .. opens
                    .. (((ui.closedSystems() or {})[m.opens[1]]) and "" or " (OPEN)")) or "")
                .. (m.keystone and ("; OPENS THE KEYSTONE " .. Pool.def(m.keystone).name:upper()) or "")
                .. (m.family and ("; OPENS " .. Families.NAME[m.family]:upper() .. "'S " .. Milestones.familySize(m.family)
                    .. " EXPANSION CARDS" .. ((ui.profile and Milestones.familyOpen(ui.profile, m.family)) and " (OPEN)" or "")) or "")
                .. (m.perk and ("; OPENS THE " .. Milestones.PERKS[m.perk].name:upper() .. ": " .. Milestones.PERKS[m.perk].text) or "")
            local note = done and ("DONE.  " .. reward) or (have .. " / " .. goal .. ".  " .. reward)
            out[#out + 1] = { name = m.name:upper(), text = m.text, note = note, locked = not done,
                icon = function(cx, cy)
                    local k = goal > 0 and math.min(1, have / goal) or 0
                    love.graphics.setColor(tint(RULE, 1))
                    love.graphics.setLineWidth(4)
                    love.graphics.circle("line", cx, cy, 18, 28)
                    if k > 0 then
                        love.graphics.setColor(tint(done and AMBER or MINT, 1))
                        love.graphics.arc("line", "open", cx, cy, 18, -math.pi / 2, -math.pi / 2 + 2 * math.pi * k, 28)
                    end
                    love.graphics.setLineWidth(1)
                    if done then
                        love.graphics.setColor(tint(AMBER, 1))
                        love.graphics.circle("fill", cx, cy, 7, 16)
                    end
                end }
        end
    elseif tab == 3 then
        -- The families' ranks (the item overhaul): what each rank adds, and
        -- the run's count.
        local held = game and Traits.familyCounts(game) or {}
        for _, tag in ipairs(Families.ORDER) do
            local n = held[tag] or 0
            local lines = {}
            for _, step in ipairs(Families.RANK_STEPS) do
                local r = Families.RANKS[tag][step]
                if r then lines[#lines + 1] = step .. ". " .. r.name .. ": " .. r.text end
            end
            local note = "GROW " .. tag .. " ITEMS TO RANK UP."
            local E = Families.EACH[tag]                  -- (its bonus for each card grown: Venom's commons)
            if E then note = note .. " " .. E.short end
            if game and game.mode ~= "title" and n > 0 then note = note .. "  THIS RUN: " .. n end
            local size = Milestones.familySize(tag)
            local open = ui.profile and Milestones.familyOpen(ui.profile, tag)
            if open then
                note = note .. "\n\nITS " .. size .. " EXPANSION CARDS: OPEN."
            elseif ui.profile then
                note = note .. "\n\nITS " .. size .. " EXPANSION CARDS OPEN AT RANK " .. Milestones.EXPANSION_RANK
                    .. " IN A RUN (YOUR BEST: " .. ((ui.profile.famBest or {})[tag] or 0) .. "), OR FOR "
                    .. Milestones.EXPANSION_PRICE .. " PEARLS IN THE WORKSHOP."
            end
            -- (Its note goes under the grid, beside the rules, which fill the
            -- panel: side, drawCollection.)
            out[#out + 1] = { name = Families.NAME[tag]:upper(), text = table.concat(lines, "\n"), side = note,
                sideColor = open and MINT or AMBER, tags = { tag },
                icon = function(cx, cy)
                    local c = ui.TAG_COLOR[tag] or IVORY
                    love.graphics.setColor(c[1], c[2], c[3], 0.35)
                    love.graphics.circle("fill", cx, cy, 20, 20)
                    love.graphics.setColor(c[1], c[2], c[3], 1)
                    love.graphics.circle("line", cx, cy, 20, 20)
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf(tag:sub(1, 1), cx - 20, cy - fonts.small:getHeight() / 2, 40, "center")
                end }
        end
        -- The fusions after them (fuse.lua; the owner, 2026-12-04: "a fusion
        -- chart"): the ring of seven duos, each two families' and its rule.
        local Fuse = require("fuse")
        local noFusions = (ui.closedSystems() or {}).fusions
        if noFusions then                                  -- (not open yet: the milestone to reach for them)
            local m = Milestones.opener("fusions")
            out[#out + 1] = { name = "FUSIONS", text = "Two cards of the right families in one part can fuse into one.",
                side = "FUSIONS OPEN WITH THE MILESTONE " .. m.name:upper() .. ": " .. m.text:upper(),
                sideColor = AMBER, locked = true, note = "OPENS WITH " .. m.name:upper() .. ": " .. m.text:upper(),
                icon = function(cx, cy)
                    love.graphics.setColor(tint(RULE, 1))
                    love.graphics.setLineWidth(4)
                    love.graphics.circle("line", cx, cy, 18, 28)
                    love.graphics.setLineWidth(1)
                    love.graphics.setColor(tint(AMBER, 1))
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf("+", cx - 10, cy - fonts.small:getHeight() / 2, 20, "center")
                end }
        end
        for _, id in ipairs(noFusions and {} or Fuse.ORDER) do
            local D = Fuse.DUOS[id]
            local f1, f2 = D.fams[1], D.fams[2]
            out[#out + 1] = { name = D.name:upper(), text = D.text,
                side = "A FUSION: A " .. Families.NAME[f1]:upper() .. " CARD AND A " .. Families.NAME[f2]:upper()
                    .. " CARD IN ONE PART FUSE ONCE BOTH ARE AT III. THEY TAKE ONE PLACE, AND THE PART GROWS ONE FREE.",
                sideColor = AMBER, tags = { f1, f2 },
                icon = function(cx, cy)
                    for k, f in ipairs({ f1, f2 }) do
                        local c = ui.TAG_COLOR[f] or IVORY
                        local x = cx + ((k == 1) and -8 or 8)
                        love.graphics.setColor(c[1], c[2], c[3], 0.35)
                        love.graphics.circle("fill", x, cy, 15, 18)
                        love.graphics.setColor(c[1], c[2], c[3], 1)
                        love.graphics.circle("line", x, cy, 15, 18)
                    end
                    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf("+", cx - 10, cy - fonts.small:getHeight() / 2, 20, "center")
                end }
        end
    end
    return out
end

ui.COLL_COLS, ui.COLL_CELL = 6, 72
-- A tab's grid: columns, cell size and icon scale. The items tab packs 7
-- smaller cells a row, icons at 2x (crisp pixels), leaving room for the
-- card and its column. Grids taller than their room scroll (the wheel, the
-- arrows).
function ui.collGrid(tab)
    if tab == 2 then return 7, 44, 2 / 3 end
    return ui.COLL_COLS, ui.COLL_CELL, 1
end
function ui.collectionRect()
    local w, h = 880, 560
    return (VIEW_W - w) / 2, math.floor((HUD_H + VIEW_H - FOOT_H - h) / 2) - 8, w, h
end

-- RECORDS (2026-12-05, the owner's list for 1.0: a run history and stats
-- screen): the Collection's sixth tab. On the left the profile's lifetime
-- totals (save.lua) and each creature's record; on the right the last runs,
-- newest first, from the pace log's runs file (pacelog.lua: every run that
-- ended, or was left, on this machine).
function ui.recentRuns(n)
    local ok, text = pcall(love.filesystem.read, require("pacelog").RUNS_FILE)
    if not ok or not text then return {} end
    local rows = require("pacelog").parse(text)
    local out = {}
    for i = #rows, math.max(1, #rows - n + 1), -1 do out[#out + 1] = rows[i] end
    return out
end
local function mmss(s)
    s = math.floor((tonumber(s) or 0) + 0.5)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
function ui.drawRecords(x, y, w, h)
    local p = ui.profile or {}
    local best = p.best or {}
    local lx, top = x + 40, y + 124
    local colW = math.floor((w - 100) / 2)
    local rx = lx + colW + 30
    local bottom = y + h - 52
    local lineH = fonts.small:getHeight() + 3
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.rectangle("fill", lx - 10, top - 8, colW + 10, bottom - top, 8, 8)
    love.graphics.rectangle("fill", rx - 10, top - 8, colW + 20, bottom - top, 8, 8)
    local function heading(text, hx, hy)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.print(text, hx, hy)
        return hy + fonts.hud:getHeight() + 6
    end
    -- Lifetime: two columns of totals.
    local cy = heading("LIFETIME", lx, top)
    local stats = {
        { "RUNS", p.runs or 0 }, { "WINS", p.wins or 0 },
        { "BOSSES", p.bosses or 0 }, { "FISH", p.fish or 0 },
        { "PEARLS", p.coresEarned or 0 }, { "BEST WAVE", best.wave or 0 },
        { "BEST CHAIN", best.chain or 0 }, { "BEST TIME", ((best.winTime or 0) > 0) and mmss(best.winTime) or "-" },
        { "ENDLESS", ((best.endless or 0) > 0) and ("WAVE " .. best.endless) or "-" }, { "DEPTH", Threat.name(p.threat or 0):upper() },
    }
    love.graphics.setFont(fonts.small)
    local half = math.floor((colW - 14) / 2)
    for i, st in ipairs(stats) do
        local sx = lx + ((i % 2 == 0) and (half + 14) or 0)
        local sy = cy + math.floor((i - 1) / 2) * lineH
        love.graphics.setColor(tint(IVORY, 0.7))
        love.graphics.print(st[1], sx, sy)
        love.graphics.setColor(tint(AMBER, 1))
        love.graphics.printf(tostring(st[2]), sx, sy, half, "right")
    end
    cy = cy + math.ceil(#stats / 2) * lineH + 12
    -- Each creature played: runs, wins, best wave.
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(MINT, 1))
    love.graphics.print("CREATURES", lx, cy)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    love.graphics.printf("RUNS  WINS  BEST", lx, cy + fonts.hud:getHeight() - fonts.small:getHeight(), colW - 10, "right")
    cy = cy + fonts.hud:getHeight() + 6
    local any = false
    for _, id in ipairs(Creatures.ORDER) do
        local c = (p.creature or {})[id]
        if c and (c.runs or 0) > 0 and cy + lineH <= bottom then
            any = true
            love.graphics.setColor(tint(IVORY, 0.85))
            love.graphics.print(Creatures.get(id).name:upper(), lx, cy)
            love.graphics.setColor(tint(AMBER, 1))
            love.graphics.printf(string.format("%d  %4d  %4d", c.runs or 0, c.wins or 0, c.bestWave or 0), lx, cy, colW - 10, "right")
            cy = cy + lineH
        end
    end
    if not any then
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.print("None yet.", lx, cy)
    end
    -- The last runs, newest first: the creature and how it ended, then the
    -- day, the depth and the time.
    local ry = heading("RECENT RUNS", rx, top)
    love.graphics.setFont(fonts.small)
    local per = 2 * lineH + 6
    local runs = ui.recentRuns(math.max(1, math.floor((bottom - ry) / per)))
    if #runs == 0 then
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.printf("None yet: every run you finish or leave is kept here.", rx, ry, colW, "left")
    end
    for _, r in ipairs(runs) do
        local wave = tonumber(r.wave) and tostring(r.wave) or "?"           -- (a row from another column order)
        local def = Creatures.DEFS[tostring(r.creature)]
        local name = def and def.name:upper() or tostring(r.creature):upper()
        local ended = (r.result == "won") and "WON"
            or ((r.endless == "yes") and ("ENDLESS, WAVE " .. wave))
            or ((r.result == "dead") and ("DIED AT WAVE " .. wave))
            or ("LEFT AT WAVE " .. wave)
        love.graphics.setColor(tint(IVORY, 0.95))
        love.graphics.print(name, rx, ry)
        love.graphics.setColor(tint((r.result == "won") and MINT or ((r.result == "dead") and CORAL or IVORY), 1))
        love.graphics.printf(ended, rx, ry, colW, "right")
        local date = tostring(r.date or ""):match("^%d+%-(%d+%-%d+ %d+:%d+)") or tostring(r.date or "")
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.print(date .. "   " .. Threat.name(tonumber(r.threat) or 0):upper(), rx, ry + lineH)
        love.graphics.printf(mmss(r.time), rx, ry + lineH, colW, "right")
        ry = ry + per
    end
    -- The footer.
    local pr = prompts()
    local kb = lastDevice ~= "gamepad"
    local back = kb and "ESC" or pr.back
    local group = kb and "TAB  NEXT GROUP" or ((pr == Controls.PROMPTS.playstation) and "L1/R1  GROUP" or "LB/RB  GROUP")
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf(group .. "   " .. back .. "  BACK", x + 20, y + h - 40, w - 40, "center")
end

function ui.drawCollection()
    ui.backdrop("draft", 0.93)
    local x, y, w, h = ui.collectionRect()
    local C = ui.collection
    ui.layer("collection", x, y, w, h, function()
        drawPanel(x, y, w, h)
        love.graphics.setFont(fonts.mid)
        ui.heading(C.held and "THIS RUN" or "COLLECTION", x, y + 26, w, AMBER, CORAL, 3)
        -- Tabs.
        local tx = x + 40
        local nTabs = #ui.collTabs()
        local tw = (w - 80 - (nTabs - 1) * 10) / nTabs
        -- One font for every tab: the small caps once any label is too wide
        -- (five tabs since the milestones), as the cards' long names do.
        local tabFont = fonts.hud
        for _, name in ipairs(ui.collTabs()) do
            if fonts.hud:getWidth(name) > tw - 10 then tabFont = fonts.small end
        end
        C.tabRects = {}
        for i, name in ipairs(ui.collTabs()) do
            local bx = tx + (i - 1) * (tw + 10)
            local on = C.tab == i
            ui.button(on and "focus" or "normal", bx, y + 66, tw, 36)
            local font = tabFont
            love.graphics.setFont(font)
            love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.7))
            -- (A label still too wide for its tab is squeezed to fit, as a
            -- family badge's is.)
            local lw = font:getWidth(name)
            local kx = math.min(1, (tw - 8) / math.max(1, lw))
            love.graphics.print(name, math.floor(bx + (tw - lw * kx) / 2), y + 66 + math.floor((36 - font:getHeight()) / 2), 0, kx, 1)
            C.tabRects[i] = { bx, y + 66, tw, 36 }
        end
        -- RECORDS: its own page (ui.drawRecords), no grid.
        if not C.held and ui.COLLECTION_TABS[C.tab] == "RECORDS" then
            C.cellRects, C.variantRects = {}, {}
            ui.drawRecords(x, y, w, h)
            return
        end
        -- The grid: the rows that fit, scrolled to keep the focused one in
        -- view (the user, 2026-11-29: "the item collection doesn't appear
        -- to scroll"); the wheel scrolls it too.
        local items = ui.collList()
        C.index = math.max(1, math.min(#items, C.index))
        local cols, cell, iconScale = ui.collGrid(ui.collLayoutTab())
        local gx, gy = x + 40, y + 124
        if C.lastTab ~= C.tab or C.lastHeld ~= C.held then C.scroll, C.lastTab, C.lastHeld = 0, C.tab, C.held end
        -- The items tab views one variant at a time (chips under the grid):
        -- its cells found in it wear it, the rest fade.
        -- (Variants not open yet: no chips, the milestone to reach in their
        -- place.)
        local noVariants = ui.collLayoutTab() == 2 and not C.held and (ui.closedSystems() or {}).variants
        if noVariants then C.variant = 1 end
        local chipsOn = ui.collLayoutTab() == 2 and not C.held and not noVariants
        local variantNote
        if noVariants then
            local m = Milestones.opener("variants")
            variantNote = "CARD VARIANTS OPEN WITH THE MILESTONE " .. m.name:upper() .. ": " .. m.text:upper()
        end
        local chipsH = chipsOn and ui.variantChips(nil, gx, 0, cols * cell, true)
            or (variantNote and (#select(2, fonts.small:getWrap(variantNote, cols * cell)) * fonts.small:getHeight() + 8)) or 0
        local view = chipsOn and ui.COLL_VARIANTS[C.variant or 1] or "base"
        local rows = math.max(1, math.floor((y + h - 60 - gy - chipsH) / cell))
        local totalRows = math.ceil(#items / cols)
        local frow = math.floor((C.index - 1) / cols)
        if C.follow then
            if frow < C.scroll then C.scroll = frow elseif frow >= C.scroll + rows then C.scroll = frow - rows + 1 end
            C.follow = false
        end
        C.scroll = math.max(0, math.min(math.max(0, totalRows - rows), math.floor(C.scroll or 0)))
        C.cellRects = {}
        for i, it in ipairs(items) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols) - C.scroll
            local cx, cy = gx + col * cell + cell / 2, gy + row * cell + cell / 2
            if row >= 0 and row < rows then
                local on = C.index == i
                love.graphics.setColor(1, 1, 1, on and 0.12 or 0.04)
                love.graphics.rectangle("fill", cx - cell / 2 + 3, cy - cell / 2 + 3, cell - 6, cell - 6, 6, 6)
                local has = view == "base" or (it.variants and it.variants[view])
                local shaded = (view ~= "base" and has) and fx.useVariant(view)
                if iconScale ~= 1 then
                    love.graphics.push()
                    love.graphics.translate(cx, cy)
                    love.graphics.scale(iconScale, iconScale)
                    it.icon(0, 0, has and 1 or 0.28)
                    love.graphics.pop()
                else
                    it.icon(cx, cy, has and 1 or 0.28)
                end
                if shaded then love.graphics.setShader() end
                if on then ui.lumenRim(cx, cy, cell - 12, cell - 12, 0.9) end
                if it.badge then ui.drawBadge(it.badge, cx + cell / 2 - 15, cy - cell / 2 + 14, 10) end
                if it.variants then ui.drawVariantDots(it.variants, cx, cy + cell / 2 - 9) end
                C.cellRects[i] = { cx - cell / 2, cy - cell / 2, cell, cell }
            end
        end
        -- A family's note (its count this run, its expansion) under the grid.
        local focused = items[C.index]
        if focused and focused.side then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(focused.sideColor or IVORY, 0.9))
            love.graphics.printf(focused.side, gx + 4, gy + math.min(totalRows, rows) * cell + 16, cols * cell - 8, "left")
        end
        -- The scrollbar, when the grid scrolls.
        if totalRows > rows then
            local tx0, th = gx + cols * cell + 6, rows * cell - 6
            local bh = math.max(16, th * rows / totalRows)
            local by = gy + 3 + (th - bh) * C.scroll / (totalRows - rows)
            love.graphics.setColor(1, 1, 1, 0.08)
            love.graphics.rectangle("fill", tx0, gy + 3, 6, th, 3, 3)
            love.graphics.setColor(tint(MINT, 0.8))
            love.graphics.rectangle("fill", tx0, by, 6, bh, 3, 3)
        end
        C.variantRects = {}
        if chipsOn then ui.variantChips(items[C.index], gx, y + h - 60 - chipsH + 8, cols * cell) end
        if variantNote then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(AMBER, 0.9))
            love.graphics.printf(variantNote, gx, y + h - 60 - chipsH + 8, cols * cell, "left")
        end
        -- The focused entry: an item's card, or its own panel.
        local it = items[C.index]
        local px, pw = gx + cols * cell + 24, x + w - 40 - (gx + cols * cell + 24)
        love.graphics.setColor(0, 0, 0, 0.25)
        love.graphics.rectangle("fill", px, y + 124, pw, h - 124 - 60, 8, 8)
        if it and it.id then
            ui.drawCollCard(it, px, y + 124, pw, h - 124 - 60)
        elseif it then
            love.graphics.push()
            love.graphics.translate(px + pw / 2, y + 190)
            love.graphics.scale(2, 2)
            it.icon(0, 0)
            love.graphics.pop()
            if it.badge then ui.drawBadge(it.badge, px + pw - 30, y + 150, 15) end
            love.graphics.setFont(fonts.mid)
            love.graphics.setColor(tint(it.locked and IVORY or AMBER, 1))
            love.graphics.printf(it.name, px + 10, y + 262, pw - 20, "center")
            local ty = y + 262 + fonts.mid:getHeight() + 6
            if it.tags then
                ui.drawCardLabel(px, ty, pw, "", IVORY, it.tags)
                ty = ty + fonts.small:getHeight() + 8
            end
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, 0.88))
            love.graphics.printf(it.text or "", px + 16, ty, pw - 32, "center")
            local _, lines = fonts.small:getWrap(it.text or "", pw - 32)
            ty = ty + #lines * fonts.small:getHeight() + 12
            if it.note then
                love.graphics.setColor(tint(it.locked and CORAL or MINT, 0.95))
                love.graphics.printf(it.note, px + 16, ty, pw - 32, "center")
                local _, noteLines = fonts.small:getWrap(it.note, pw - 32)
                ty = ty + #noteLines * fonts.small:getHeight() + 8
            end
            if it.variants then
                -- The variants found (apart from its badge): each by name, lit when found.
                local font = fonts.small
                love.graphics.setFont(font)
                local names = {}
                local total = 0
                for _, v in ipairs(Cards.VARIANT_ORDER) do
                    names[#names + 1] = v
                    total = total + font:getWidth(Cards.VARIANTS[v].name) + 12
                end
                local vx = math.floor(px + (pw - total + 12) / 2)
                local n = 0
                for _, v in ipairs(names) do
                    local on = it.variants[v]
                    if on then n = n + 1 end
                    local c = fx.VARIANT_COLOR[v]
                    if v == "negative" then c = IVORY end
                    love.graphics.setColor(c[1], c[2], c[3], on and 1 or 0.22)
                    love.graphics.print(Cards.VARIANTS[v].name, vx, ty)
                    vx = vx + font:getWidth(Cards.VARIANTS[v].name) + 12
                end
                ty = ty + font:getHeight() + 6
            end
            if it.badge then
                local bc = fx.THREAT_COLORS[Threat.ZONES[Threat.clamp(it.badge)].zone]
                love.graphics.setColor(bc[1], bc[2], bc[3], 1)
                love.graphics.printf("BEST WIN: " .. Threat.name(it.badge):upper(), px + 16, ty, pw - 32, "center")
            end
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        local p = prompts()
        local back = (lastDevice == "keyboard") and (C.held and "I OR ESC" or "ESC") or p.back
        local variantKey = (not C.held and ui.collLayoutTab() == 2 and not noVariants)
            and (((lastDevice == "keyboard") and "V" or p.inspect) .. "  VARIANT   ") or ""   -- (p.inspect: the Y button's name)
        -- (A pad browses on the D-pad and changes group on the shoulders.)
        local kb = lastDevice ~= "gamepad"
        local browse = kb and "ARROWS" or "D-PAD"
        local group = kb and "TAB  NEXT GROUP" or ((p == Controls.PROMPTS.playstation) and "L1/R1  GROUP" or "LB/RB  GROUP")
        love.graphics.printf(string.format(C.held and "%d / %d      %s  BROWSE   %s  RESUME"
            or "%d / %d      %s  BROWSE   %s%s   %s  BACK", C.index, #items, browse,
            C.held and back or variantKey, C.held and "" or group, C.held and "" or back),
            x + 20, y + h - 40, w - 40, "center")
    end, nil, nil, nil, 0, ui.pop(C.t0), 0, 0.6)
end

function ui.collectionKey(key)
    local C = ui.collection
    local n = math.max(1, #ui.collList())             -- (RECORDS has no grid: nothing to move through)
    local cols = ui.collGrid(ui.collLayoutTab())
    local moved = true
    if key == "left" or key == "a" then
        C.index = (C.index - 2) % n + 1
    elseif key == "right" or key == "d" then
        C.index = C.index % n + 1
    elseif key == "up" or key == "w" then
        if C.index - cols >= 1 then C.index = C.index - cols end
    elseif key == "down" or key == "s" then
        if C.index + cols <= n then C.index = C.index + cols end
    elseif key == "v" and not C.held and ui.collLayoutTab() == 2 and not (ui.closedSystems() or {}).variants then
        C.variant = (C.variant or 1) % #ui.COLL_VARIANTS + 1
    elseif (key == "tab" or key == "e" or key == "pagedown") and not C.held then
        C.tab, C.index = C.tab % #ui.COLLECTION_TABS + 1, 1
    elseif (key == "q" or key == "pageup") and not C.held then
        C.tab, C.index = (C.tab - 2) % #ui.COLLECTION_TABS + 1, 1
    elseif key == "escape" or key == "backspace" or key == "return" or (key == "i" and C.held) then
        C.open = false
        if C.held then
            C.held = false
            if C.resumeAfter and game and game.mode == "paused" then Game.keypressed(game, "p") end
            C.resumeAfter = false
        end
        Sound.play("pickup")
        return
    else
        moved = false
    end
    if moved then
        C.follow = true
        Sound.play("hit", 1.6)
    end
end

-- The collection under the mouse: a tab or a cell.
function ui.collectionHit(mx, my)
    local C = ui.collection
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i, r in pairs(C.tabRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "tab", i end
    end
    for i, r in pairs(C.cellRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "cell", i end
    end
    for i, r in pairs(C.variantRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "variant", i end
    end
    return nil
end

-- Game over and victory share one summary of the run: a wide, short panel
-- centred between the HUD and the footer, its stats in two columns.
ui.SUMMARY_W, ui.SUMMARY_H = 820, 562              -- (its least height: a row of items)
ui.SUMMARY_MAX_H = VIEW_H - HUD_H - FOOT_H - 12       -- (its most: between the HUD and the footer)
ui.SUMMARY_ROW = 13                                   -- items a row at most
ui.SUMMARY_TITLE_Y, ui.SUMMARY_SUB_Y = 26, 80         -- (the heading clear of the frame's top)
-- The buttons: tall enough for the name and the small line under it, and up
-- off the frame's foot (the two lines ran together, over the frame).
ui.SUMMARY_BTN = { h = 52, lift = 72, labelY = 4, keyY = 31 }

-- The line under the heading: how the run ended.
function ui.summarySub(state)
    local won = state.mode == "victory"
    local run = state.run
    -- A death names its killing hit, finishing the heading: "DEVOURED / by a
    -- Comb Jelly's ram, at wave 5." (game.lua Game.causeText).
    local cause = not won and Game.causeText(run.cause)
    local sub = won and ("You ate your way down through all " .. Game.LAST_WAVE .. " waves.")
        or (cause and ("By " .. cause .. ", at wave " .. state.wave .. "."))
        or ("Something bigger was hungrier than this " .. Creatures.get(state.creatureId).name .. ".")
    if state.endless then
        local pay = (ui.bankedEndless == run and ui.payout) or { earned = 0, beat = {} }
        sub = "The endless deep took it at wave " .. state.wave .. (cause and (", by " .. cause) or "") .. "." ..
            (pay.beat.endless and "  YOUR DEEPEST DIVE." or "")
    end
    if (run.threat or 0) > 0 then sub = sub .. "  At " .. Threat.name(run.threat) .. "." end
    return sub
end

-- Where the summary's parts go, top down, from the panel's top (the owner,
-- 2026-12-04: "Victory screen often gets crowded with items": a second row
-- of items ran into the damage line and the milestone, the panel fixed).
-- As many rows of items as they need, then the rest of the damage, then
-- the note; the panel grows to hold them, and past the room between the
-- HUD and the footer the rows close up.
function ui.summaryLayout(state)
    local L = {}
    L.sub = ui.summarySub(state)
    local _, subLines = fonts.small:getWrap(L.sub, ui.SUMMARY_W - 48)
    L.top = ui.SUMMARY_SUB_Y + #subLines * fonts.small:getHeight() + 12
    L.items = L.top + 5 * 26 + 16
    L.held = ui.heldItems(state)
    L.share, L.rest = ui.damageShares(state)
    local n = #L.held
    local rows = math.max(1, math.ceil(n / ui.SUMMARY_ROW))
    L.per = math.max(1, math.ceil(n / rows))
    local below = L.share and 66 or 46                -- (an icon's tier and share under its centre)
    -- The systems this run opened take a line of their own above the note.
    L.nowOpen = (ui.bankedRun == state.run and ui.payout and ui.payout.systems) or nil
    local extra = L.nowOpen and (fonts.small:getHeight() + 6) or 0
    local function place(pitch)
        L.rowY = {}
        local cy = L.items + ((rows == 1) and 64 or 54)
        for r = 1, rows do L.rowY[r] = cy; cy = cy + pitch end
        local bottom = L.rowY[rows] + below
        L.restY = bottom + 6
        L.noteY = (L.rest and (L.restY + 28) or (bottom + 12)) + extra
        return L.noteY + fonts.small:getHeight() + 14 + ui.SUMMARY_BTN.lift  -- (the buttons below)
    end
    local need = place(below + 24)
    if need > ui.SUMMARY_MAX_H and rows > 1 then
        need = place(below + 24 - math.ceil((need - ui.SUMMARY_MAX_H) / (rows - 1)))
    end
    L.h = math.max(ui.SUMMARY_H, math.min(ui.SUMMARY_MAX_H, need))
    L.noteY = math.max(L.noteY, L.h - ui.SUMMARY_BTN.lift - 34)   -- (with room, just above the buttons)
    L.openY = L.noteY - extra
    return L
end

function ui.summaryRect()
    local w = ui.SUMMARY_W
    local h = (game and game.run) and ui.summaryLayout(game).h or ui.SUMMARY_H
    -- (Up from a larger HUD's taller foot.)
    return (VIEW_W - w) / 2, math.floor((HUD_H + VIEW_H - FOOT_H * settings.hudScale - h) / 2), w, h
end

-- The summary's buttons: HUNT AGAIN and MAIN MENU, and between them (a won
-- run not yet diving) DIVE DEEPER, into endless waves (Game:diveDeeper).
function ui.summaryChoices()
    local p = prompts()
    local list = { { id = "again", label = "HUNT AGAIN", key = p.restart } }
    if game and game.mode == "victory" and not game.endless then
        list[#list + 1] = { id = "deeper", label = "DIVE DEEPER", key = "ENDLESS WAVES" }
    end
    list[#list + 1] = { id = "menu", label = "MAIN MENU", key = (lastDevice == "keyboard") and "ESC" or p.settings }
    return list
end
function ui.summaryButton(i, n)
    n = n or #ui.summaryChoices()
    local x, y, w, h = ui.summaryRect()
    local gap = 24
    local bw = (n >= 3) and 220 or 230
    local B = ui.SUMMARY_BTN
    return x + (w - n * bw - (n - 1) * gap) / 2 + (i - 1) * (bw + gap), y + h - B.lift, bw, B.h
end

local function drawSummaryBody(state, x, y, w, h)
    local won = state.mode == "victory"
    local run = state.run
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    ui.heading(won and "VICTORY" or "DEVOURED", x, y + ui.SUMMARY_TITLE_Y, w, won and MINT or CORAL, won and IVORY or AMBER, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.78))
    local L = ui.summaryLayout(state)
    love.graphics.printf(L.sub, x + 24, y + ui.SUMMARY_SUB_Y, w - 48, "center")
    local top = y + L.top

    -- The numbers count up as the summary opens.
    local k = settings.reducedMotion and 1 or math.max(0, math.min(1, (now() - ui.summaryT0() - 0.35) / 0.9))
    k = 1 - (1 - k) ^ 3
    local function up(n) return math.floor((n or 0) * k + 0.5) end
    local depth = Waves.SECTORS[Waves.sector(state.wave)] or "shallows"
    local pay = (ui.bankedRun == run and ui.payout) or { earned = 0, beat = {} }
    local beat = pay.beat
    -- The hunt on the left, the feeding on the right. A new record is tagged
    -- NEW right after its label, its value in amber.
    local cols = {
        {
            { "WAVES CLEARED", state.endless and tostring(run.wavesCleared)
                or string.format("%d / %d", run.wavesCleared, Game.LAST_WAVE), beat.wave },
            { "DEPTH REACHED", state.endless and "ENDLESS" or depth:upper() },
            { "TIME", formatTime(run.time), beat.winTime },
            { "LEVEL REACHED", tostring(state.level or 1) },
            { "SCORE", string.format("%06d", up(math.max(0, math.floor(state.score or 0)))), beat.score },
        },
        {
            { "FISH EATEN", tostring(up(run.kills)), beat.kills },
            { "FISH BITTEN", tostring(up(run.bites)) },
            { "BEST CHAIN", tostring(up(run.bestChain)), beat.chain },
            { "MEAT EATEN", tostring(up(state.meat)) },
            { "PEARLS", string.format("+%d  (%d HELD)", up(pay.earned), ui.profile and ui.profile.cores or 0),
              nil, AMBER, string.format("+%d (%d)", up(pay.earned), ui.profile and ui.profile.cores or 0) },
        },
    }
    local labelDrop = fonts.pixel and 6 or 2          -- small caps on the caps font's baseline
    local margin = 60                                 -- at both edges and between the columns
    local colW = (w - 3 * margin) / 2
    for c, rows in ipairs(cols) do
        local cx = x + margin + (c - 1) * (colW + margin)
        for i, r in ipairs(rows) do
            local ry = top + (i - 1) * 26
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, 0.66))
            love.graphics.print(r[1], cx, ry + labelDrop)
            if r[3] then
                love.graphics.setColor(tint(AMBER, settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
                love.graphics.print("NEW", cx + fonts.small:getWidth(r[1]) + 10, ry + labelDrop)
            end
            -- A value too long for its row falls back to its short form.
            local value = r[2]
            if r[5] and fonts.small:getWidth(r[1]) + 12 + fonts.hud:getWidth(value) > colW then value = r[5] end
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(tint(r[4] or (r[3] and AMBER) or IVORY, 1))
            love.graphics.printf(value, cx, ry, colW, "right")
        end
    end

    local my = y + L.items
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    -- The damage screen (the design review, 2026-11-30): each item's share
    -- of the run's damage under it, and what wasn't an item on one line.
    local share, rest, held = L.share, L.rest, L.held
    love.graphics.printf(share and "ITEMS AND THEIR SHARE OF THE DAMAGE" or "ITEMS", x, my, w, "center")
    for r, cy in ipairs(L.rowY) do
        local i0 = (r - 1) * L.per + 1
        drawIconRow(state, y + cy, w - 80, { unpack(held, i0, math.min(#held, i0 + L.per - 1)) }, nil, share)
    end
    if rest then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.8))
        love.graphics.printf(rest, x + 30, y + L.restY, w - 60, "center")
    end

    love.graphics.setFont(fonts.small)
    local opened = (ui.bankedRun == run and ui.payout and ui.payout.unlocked) or {}
    local reached = (ui.bankedRun == run and ui.payout and ui.payout.milestones) or {}
    if #opened > 0 then
        love.graphics.setColor(tint(AMBER, settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
        love.graphics.printf("NEW CREATURE: " .. table.concat(opened, ", "):upper(), x, y + L.noteY, w, "center")
    elseif #reached > 0 then
        local m = reached[1]
        local line = "MILESTONE: " .. m.name:upper() .. ((m.cores > 0) and ("  +" .. m.cores .. " PEARLS") or "")
        if m.keystone then line = line .. "  OPENS " .. Pool.def(m.keystone).name:upper() end
        if m.perk then line = line .. "  OPENS " .. Milestones.PERKS[m.perk].name:upper() end
        if #reached > 1 then line = line .. "  (+" .. (#reached - 1) .. " MORE)" end
        love.graphics.setColor(tint(AMBER, settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
        love.graphics.printf(line, x, y + L.noteY, w, "center")
    elseif ui.bankedRun == run and ui.payout and ui.payout.beat.threat then
        love.graphics.setColor(tint(CORAL, settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
        love.graphics.printf(Threat.name(ui.profile.threat):upper() .. " OPENED: DIVE DEEPER",
            x, y + L.noteY, w, "center")
    end

    if L.nowOpen then                                  -- (a new profile's next step: milestones.lua)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.printf("NOW OPEN FROM YOUR NEXT RUN: " .. L.nowOpen, x, y + L.openY, w, "center")
    end

    -- The buttons: hunt again, dive deeper (a won run), or back to the title
    -- (ui.summaryKey). The Workshop's key is in the footer.
    local ready = (now() - ui.summaryT0()) >= ui.SUMMARY_LOCK
    local choices = ui.summaryChoices()
    for i, c in ipairs(choices) do
        local b = { c.label, c.key }
        local bx, by, bw, bh = ui.summaryButton(i, #choices)
        local focused = ui.summaryFocus == i
        ui.button(focused and "focus" or "normal", bx, by, bw, bh)
        love.graphics.setFont(fonts.hud)
        if focused and ready then
            ui.heading(b[1], bx, by + ui.SUMMARY_BTN.labelY, bw, IVORY, AMBER, 2)
        else
            love.graphics.setColor(tint(IVORY, ready and 0.85 or 0.6))
            love.graphics.printf(b[1], bx, by + ui.SUMMARY_BTN.labelY, bw, "center")
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(AMBER, ready and 0.9 or 0.6))
        love.graphics.printf(b[2], bx, by + ui.SUMMARY_BTN.keyY, bw, "center")
        if focused then ui.lumenRim(bx + bw / 2, by + bh / 2, bw, bh, 1) end
    end
end

-- The run summary's choices. Activation waits SUMMARY_LOCK s after it opens,
-- so a Dash or Enter mashed as the run ends never skips it. Enter (or Start)
-- takes the focused button; R hunts again; Esc or Backspace goes to the menu.
ui.SUMMARY_LOCK = 0.6
ui.summaryFocus = 1

function ui.summaryKey(key)
    local ready = (now() - ui.summaryT0()) >= ui.SUMMARY_LOCK
    local choices = ui.summaryChoices()
    local n = #choices
    if key == "left" or key == "a" or key == "up" then
        ui.summaryFocus = (math.max(1, math.min(n, ui.summaryFocus)) - 2) % n + 1
        Sound.play("hit", 1.6)
        return true
    elseif key == "right" or key == "d" or key == "down" then
        ui.summaryFocus = math.max(1, math.min(n, ui.summaryFocus)) % n + 1
        Sound.play("hit", 1.6)
        return true
    elseif key == "return" or key == "kpenter" then
        if ready then
            local c = choices[math.max(1, math.min(n, ui.summaryFocus))]
            if c.id == "again" then ui.huntAgain()
            elseif c.id == "deeper" then ui.diveDeeper()
            else ui.toMenu() end
        end
        return true
    elseif key == "r" then
        if ready then ui.huntAgain() end
        return true
    elseif key == "escape" or key == "backspace" then
        if ready then ui.toMenu() end
        return true
    end
    return false
end

function ui.huntAgain()
    Game.keypressed(game, "return")
end

function ui.diveDeeper()
    if game:diveDeeper() then Sound.play("dive") end
end

-- Back to the title: a fresh game on the same creature (the run is banked).
-- A run left unfinished is not banked; what it discovered (the cards it
-- offered, the fish it met) still joins the Collection (save.lua Save.see).
function ui.keepDiscoveries()
    if game and game.run and ui.bankedRun ~= game.run and game.mode ~= "title" and ui.profile then
        Save.see(ui.profile, game.run)
        Milestones.claim(ui.profile)                    -- (a boss beaten or wave 9 reached counts, left or not)
        pcall(Save.write, love.filesystem, ui.profile)
        -- (and its pace: a run left part way still tells where the time went;
        -- not a run kept to continue, which writes its own at its end)
        if not ui.savedRun then
            if (game.run.result or "") == "" then game.run.result = "quit" end
            pcall(ui.writeRunLog, game)
        end
    end
end

function ui.toMenu()
    local id = game.creatureId
    ui.keepDiscoveries()                               -- (left from the pause menu)
    game = Game.new({ creature = id })
    game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
    ui.syncUnlocks()
    Effects.clear()
    toast, ui.swim, ui.handoff, ui.titleOutT0 = nil, nil, nil, nil
    fx.levelTexts, fx.chunks = {}, {}
    ui.menu, ui.menuFocus = "main", 1
    Sound.play("pickup")
end

-- The view's letterbox in the window: its scale and top-left offset.
-- The view's fit to the window: x scale, x and y offsets, y scale (fx.letterbox).
function ui.letterbox() return fx.letterbox() end

-- Which summary button (1 or 2) is under a window point, if any.
function ui.summaryHit(mx, my)
    if not (game and (game.mode == "gameover" or game.mode == "victory"))
        or ui.settingsOpen or ui.workshopOpen then
        return nil
    end
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local n = #ui.summaryChoices()
    for i = 1, n do
        local bx, by, bw, bh = ui.summaryButton(i, n)
        if vx >= bx and vx <= bx + bw and vy >= by and vy <= by + bh then return i end
    end
    return nil
end

-- The summary's buttons take the mouse: hovering focuses, a left click
-- presses (after the same SUMMARY_LOCK as the keys).
-- Hovering focuses, a left click presses: the summary, the main and pause
-- menus, the creature screen's corner buttons and the collection.
-- The tide before each wave (tides.lua; Phase 6): Calm Waters beside one
-- riskier tide, both in full view with every row in the same place (name,
-- DANGER, REWARD) so they compare straight across (design library,
-- forms.md: a small exclusive set stays visible). Focus is a lift, a larger
-- card and the jellyfish lights, as on the menus, never colour alone. The
-- cards deal up from below; input waits TIDE_LOCK so a press left over from
-- the draft cannot choose a tide.
ui.TIDES = require("tides")
ui.tideFocus = 1
ui.TIDE_W, ui.TIDE_H, ui.TIDE_GAP, ui.TIDE_Y, ui.TIDE_LOCK = 330, 330, 56, 390, 0.45

function ui.tideAge() return now() - (ui.modeT0 or 0) end

-- Tide id's reward line and short one, as this run reads them (tides.lua).
function ui.tideReward(id) return ui.TIDES.reward(id, game and game.run and game.run.closed) end

function ui.drawTideCard(id, x, y, w, h, focused)
    local def = ui.TIDES.DEFS[id]
    local ramp = ui.LUMEN[def.lamp]
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ramp, math.floor(x + w / 2 - 7.5), y + 20)
    love.graphics.setFont(fonts.mid)
    ui.shadowPrintf(def.name, x + 10, y + 50 + (fonts.pixel and 3 or 0), w - 20, "center", ramp[3], 1)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", x + 24, y + 94, w - 48, 3)
    for _, r in ipairs({ { "DANGER", def.danger, CORAL, 112 }, { "REWARD", (ui.tideReward(id)), MINT, 222 } }) do
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(r[3], 0.95))
        love.graphics.printf(r[1], x + 18, y + r[4], w - 36, "center")
        love.graphics.setFont(fonts.body)
        love.graphics.setColor(tint(IVORY, 0.88))
        love.graphics.printf(r[2], x + 18, y + r[4] + 26, w - 36, "center")
    end
end

function ui.drawTide(state)
    ui.backdrop("draft", 0.9)
    love.graphics.setFont(fonts.mid)
    ui.heading("THE TIDE TURNS", 0, 58, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    love.graphics.printf((state.tideRoutes and "CHOOSE THE ROUTE TO WAVE " or "CHOOSE THE WATER FOR WAVE ") .. (state.wave + 1),
        0, 92, VIEW_W, "center")
    local w, h, gap = ui.TIDE_W, ui.TIDE_H, ui.TIDE_GAP
    local motion = not settings.reducedMotion
    local age, t = ui.tideAge(), now()
    for i, id in ipairs(state.tideOffer or {}) do
        local focused = ui.tideFocus == i
        local f = ui.menuLift["tide" .. i] or 0
        local back = motion and ui.back((age - (i - 1) * 0.08) / 0.32) or 1
        local cx = VIEW_W / 2 + (i - 1.5) * (w + gap)
        local cy = ui.TIDE_Y + (1 - back) * 340
        local sc = motion and (1 + 0.06 * f) or (focused and 1.06 or 1)
        local rot = motion and (0.018 * math.sin(t * 1.1 + i * 2.1) * (1 - f) + (1 - back) * 0.3 * (i - 1.5)) or 0
        local dy = motion and -6 * f or 0
        local ramp = ui.LUMEN[ui.TIDES.DEFS[id].lamp]
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3], (0.1 + 0.16 * f + 0.12 * fx.light.beat) * back)
        love.graphics.draw(fx.glowTex(), cx, cy + dy, 0, (w + 120) / 32, (h + 120) / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        local x, y = cx - w / 2, cy - h / 2
        ui.layer("tide" .. i, x, y, w, h, function() ui.drawTideCard(id, x, y, w, h, focused) end, nil, nil, nil,
            rot, sc, dy, 0.35 + 0.35 * f)
        -- Its route's theme, above it (before a themed wave).
        local route = state.tideRoutes and state.tideRoutes[i] and Waves.THEMES[state.tideRoutes[i]]
        if route then
            local top = cy + dy - h * sc / 2 - 16                   -- (clear of the card and its lights as it lifts and swells)
            love.graphics.setFont(fonts.small)
            local _, bl = fonts.small:getWrap(route.blurb, w + 40)
            local by = top - #bl * fonts.small:getHeight()
            ui.shadowPrintf(route.blurb, x - 20, by, w + 40, "center", IVORY, 0.8 * back)
            love.graphics.setFont(fonts.mid)
            ui.shadowPrintf(route.name, x - 20, by - fonts.mid:getHeight() - 4, w + 40, "center", AMBER, back)
        end
        if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
        ui.menuRects["tide" .. i] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
    end
end

-- The descent (descent.lua): between depths, three things the creature
-- sinks past, each a card in the water screen's style (its name, GAIN in
-- mint, COST in coral, the rows level across), focus a lift and the lights;
-- input waits DESCENT_LOCK.
ui.descentFocus = 1
ui.DESCENT_W, ui.DESCENT_H, ui.DESCENT_GAP, ui.DESCENT_Y, ui.DESCENT_LOCK = 300, 320, 36, 380, 0.45
-- Each stop's picture (art/src/descent_events.lua, art job 31: 84x28 art px,
-- 252x84 on the card) under the title's rule; the card grows PIC for it.
ui.DESCENT_PIC = 92
function ui.descentArt() return sprites and sprites:has("descent_events", "scene") end
function ui.descentH() return ui.DESCENT_H + (ui.descentArt() and ui.DESCENT_PIC or 0) end

function ui.drawDescentCard(id, x, y, w, h, focused, d)
    local def = Descent.DEFS[id]
    local ramp = ui.LUMEN[def.lamp]
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ramp, math.floor(x + w / 2 - 7.5), y + 20)
    love.graphics.setFont(fonts.mid)
    ui.shadowPrintf(def.name, x + 10, y + 50 + (fonts.pixel and 3 or 0), w - 20, "center", ramp[3], 1)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", x + 24, y + 94, w - 48, 3)
    local pic = 0
    local frame = ui.descentArt() and sprites:named("descent_events", "scene", id)
    if frame then
        love.graphics.setColor(1, 1, 1, 1)
        sprites:draw("descent_events", "scene", frame, x + w / 2, y + 104 + 42, false, 1, 0)
        pic = ui.DESCENT_PIC
    end
    for _, r in ipairs({ { "GAIN", Descent.gainText(id, d), MINT, 112 + pic }, { "COST", def.cost, CORAL, 222 + pic } }) do
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(r[3], 0.95))
        love.graphics.printf(r[1], x + 18, y + r[4], w - 36, "center")
        love.graphics.setFont(fonts.body)
        love.graphics.setColor(tint(IVORY, 0.88))
        love.graphics.printf(r[2], x + 18, y + r[4] + 26, w - 36, "center")
    end
end

function ui.drawDescent(state)
    ui.backdrop("draft", 0.9)
    love.graphics.setFont(fonts.mid)
    ui.heading("THE DESCENT", 0, 58, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    love.graphics.printf("SINKING TO THE NEXT DEPTH, YOU PASS THESE: STOP AT ONE", 0, 92, VIEW_W, "center")
    local offer = state.descentOffer or {}
    local n = #offer
    local w, h, gap = ui.DESCENT_W, ui.descentH(), ui.DESCENT_GAP
    local motion = not settings.reducedMotion
    local age, t = now() - (ui.modeT0 or 0), now()
    local d = math.max(1, state.run and state.run.bosses or 1)
    for i, id in ipairs(offer) do
        local focused = ui.descentFocus == i
        local f = ui.menuLift["descent" .. i] or 0
        local back = motion and ui.back((age - (i - 1) * 0.08) / 0.32) or 1
        local cx = VIEW_W / 2 + (i - (n + 1) / 2) * (w + gap)
        local cy = ui.DESCENT_Y + (1 - back) * 340
        local sc = motion and (1 + 0.06 * f) or (focused and 1.06 or 1)
        local rot = motion and (0.018 * math.sin(t * 1.1 + i * 2.1) * (1 - f) + (1 - back) * 0.3 * (i - (n + 1) / 2)) or 0
        local dy = motion and -6 * f or 0
        local ramp = ui.LUMEN[Descent.DEFS[id].lamp]
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3], (0.1 + 0.16 * f + 0.12 * fx.light.beat) * back)
        love.graphics.draw(fx.glowTex(), cx, cy + dy, 0, (w + 120) / 32, (h + 120) / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        local x, y = cx - w / 2, cy - h / 2
        ui.layer("descent" .. i, x, y, w, h, function() ui.drawDescentCard(id, x, y, w, h, focused, d) end, nil, nil, nil,
            rot, sc, dy, 0.35 + 0.35 * f)
        if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
        ui.menuRects["descent" .. i] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
    end
end

function ui.descentActivate(i)
    if not game or game.mode ~= "descent" or now() - (ui.modeT0 or 0) < ui.DESCENT_LOCK then return end
    ui.descentFocus = i
    if game:chooseDescent(i) then ui.spin = 1.0 end
end

function ui.descentKey(key)
    local n = #(game.descentOffer or {})
    if key == "left" or key == "a" or key == "right" or key == "d" then
        local f = math.max(1, math.min(n, ui.descentFocus + ((key == "left" or key == "a") and -1 or 1)))
        if f ~= ui.descentFocus then
            ui.descentFocus = f
            Sound.play("hit", 1.6)
        end
    elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= n then
        ui.descentActivate(tonumber(key))
    elseif key == "return" then
        ui.descentActivate(ui.descentFocus)
    end
end

function ui.tideActivate(i)
    if not game or game.mode ~= "tide" or ui.tideAge() < ui.TIDE_LOCK then return end
    ui.tideFocus = i
    if game:chooseTide(i) then ui.spin = 1.0 end
end

function ui.tideKey(key)
    local n = #(game.tideOffer or {})
    if key == "left" or key == "a" or key == "right" or key == "d" then
        local f = math.max(1, math.min(n, ui.tideFocus + ((key == "left" or key == "a") and -1 or 1)))
        if f ~= ui.tideFocus then
            ui.tideFocus = f
            Sound.play("hit", 1.6)
        end
    elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= n then
        ui.tideActivate(tonumber(key))
    elseif key == "return" then
        ui.tideActivate(ui.tideFocus)
    end
end

function ui.mouseTarget(mx, my)
    if not game or ui.settingsOpen or ui.workshopOpen or ui.body.open then return nil end
    if ui.collection.open then
        local what, i = ui.collectionHit(mx, my)
        return what and ("coll" .. what), i
    end
    if game.mode == "title" and ui.menu == "main" then
        local i = ui.buttonAt(mx, my, "main", #ui.MAIN_MENU)
        return i and "main", i
    elseif game.mode == "title" then
        local i = ui.buttonAt(mx, my, "corner", #ui.CORNER)
        if i then return "corner", i end
        if ui.buttonAt(mx, my, "modify", 1) then return "modify", 1 end
        local scale, offX, offY, scaleY = ui.letterbox()
        local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
        for k, r in pairs(ui.rosterUpRects or {}) do
            if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "rosterup", k end
        end
        i = ui.rosterAt(mx, my)
        return i and "roster", i
    elseif game.mode == "paused" then
        local i = ui.buttonAt(mx, my, "pause", #ui.PAUSE_MENU)
        return i and "pause", i
    elseif game.mode == "tide" then
        local i = ui.buttonAt(mx, my, "tide", #(game.tideOffer or {}))
        return i and "tide", i
    elseif game.mode == "descent" then
        local i = ui.buttonAt(mx, my, "descent", #(game.descentOffer or {}))
        return i and "descent", i
    elseif game.mode == "draft" then
        local i, id = ui.draftHit(mx, my)
        return i and "draft", i, id
    elseif game.mode == "shop" then
        return nil                                    -- (the shop's own: ui.shopMouse*)
    end
    local i = ui.summaryHit(mx, my)
    return i and "summary", i
end

-- The wheel scrolls the Collection's grid.
function love.wheelmoved(dx, dy)
    if game and ui.collection.open and dy ~= 0 then
        ui.collection.scroll = (ui.collection.scroll or 0) - dy
    end
end

function love.mousemoved(mx, my)
    do
        local scale, offX, offY, scaleY = ui.letterbox()
        ui.mouseView, ui.mouseAt = { (mx - offX) / scale, (my - offY) / scaleY }, now()
    end
    if ui.creditsOpen then return end
    if ui.settingsOpen then ui.settingsMouseMoved(mx, my); return end
    if ui.workshopOpen then ui.workshopMouseMoved(mx, my); return end
    if ui.body.open then return end                   -- (YOUR BODY reads the pointer as it draws)
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftHover(i, id)
        return
    end
    if game and game.mode == "shop" then
        ui.shopMouseMoved(mx, my)
        return
    end
    if not what then
        if ui.cornerFocus and game and game.mode == "title" then ui.cornerFocus = nil end
        ui.modifyFocus = nil
        ui.rosterHover, ui.rosterUpHot = nil, nil
        return
    end
    local changed = false
    if what == "summary" and i ~= ui.summaryFocus then ui.summaryFocus, changed = i, true end
    if what == "main" and i ~= ui.menuFocus then ui.menuFocus, ui.menuArmed, changed = i, nil, true end
    if what == "pause" and i ~= ui.pauseFocus then ui.pauseFocus, ui.pauseArmed, changed = i, nil, true end
    if what == "corner" and i ~= ui.cornerFocus then ui.cornerFocus, changed = i, true end
    if what == "modify" and ui.modifyFocus ~= 1 then ui.modifyFocus, changed = 1, true end
    if what ~= "modify" then ui.modifyFocus = nil end
    -- The roster: the hovered card shows its UPGRADES button.
    local hover = (what == "roster" or what == "rosterup") and i or nil
    if hover ~= ui.rosterHover then ui.rosterHover = hover end
    local hot = (what == "rosterup") and i or nil
    if hot ~= ui.rosterUpHot then ui.rosterUpHot, changed = hot, changed or hot ~= nil end
    if what == "tide" and i ~= ui.tideFocus then ui.tideFocus, changed = i, true end
    if what == "collcell" and i ~= ui.collection.index then ui.collection.index, changed = i, true end
    if changed then Sound.play("hit", 1.6) end
end

function love.mousepressed(mx, my, button)
    if ui.splash then ui.skipSplash(); return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the click)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then ui.settingsMousePressed(mx, my, button); return end
    if ui.workshopOpen then ui.workshopMousePressed(mx, my, button); return end
    -- YOUR BODY covers the screen: nothing under it takes a click (a click
    -- over the pause menu's hidden RESUME had set the run going behind it);
    -- a right-click closes it.
    if ui.body.open then
        if button == 2 then ui.closeBody() end
        return
    end
    if game and game.mode == "shop" then              -- pick up, put down; a right-click sells
        ui.shopMousePressed(mx, my, button)
        return
    end
    if button == 2 and game and ui.collection.open then ui.collectionKey("escape"); return end   -- (as YOUR BODY)
    if button ~= 1 then return end
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftClick(i, id)
    elseif what == "summary" then
        ui.summaryFocus = i
        ui.summaryKey("return")
    elseif what == "main" then
        ui.menuFocus = i
        ui.menuActivate(ui.MAIN_MENU[i].id)
    elseif what == "pause" then
        ui.pauseFocus = i
        ui.pauseActivate(i)
    elseif what == "corner" then
        ui.cornerActivate(i)
    elseif what == "modify" then
        ui.openWorkshop()
    elseif what == "rosterup" then
        ui.openWorkshop(Creatures.ORDER[i])
    elseif what == "roster" then
        -- A click chooses a creature; a click on the chosen one hunts (as Enter).
        local id = Creatures.ORDER[i]
        if id == game.creatureId then
            Game.keypressed(game, "return")
        elseif game:setCreature(id) then
            Sound.play("pickup")
        end
    elseif what == "tide" then
        ui.tideActivate(i)
    elseif what == "descent" then
        ui.descentActivate(i)
    elseif what == "colltab" then
        ui.collection.tab, ui.collection.index = i, 1
        Sound.play("hit", 1.6)
    elseif what == "collcell" then
        ui.collection.index = i
    elseif what == "collvariant" then
        ui.collection.variant = i
        Sound.play("hit", 1.6)
    end
end

-- Letting go of a card dragged in the shop puts it down.
function love.mousereleased(mx, my, button)
    if game and game.mode == "shop" then ui.shopMouseReleased(mx, my, button) end
end

-- When the summary shows: at once after a win; after a death, once the swarm
-- has fed (Game.DEATH_TIME), so the body's end plays uncovered.
function ui.summaryT0()
    local died = game and game.mode == "gameover"
    return (ui.modeT0 or 0) + (died and Game.DEATH_TIME or 0)
end

local function drawSummary(state)
    if now() < ui.summaryT0() then return end
    local won = state.mode == "victory"
    ui.backdrop(won and "victory" or "death", 0.9)
    local x, y, w, h = ui.summaryRect()
    ui.layer("summary", x, y, w, h, function() drawSummaryBody(state, x, y, w, h) end, nil, nil, nil,
        0, ui.pop(ui.summaryT0()), 0, 0.6)
end

local function drawWaveClear(state)
    local w, h = 520, 112
    local x, y = (VIEW_W - w) / 2, 292
    local S = settings.hudScale
    love.graphics.push()
    love.graphics.translate(VIEW_W / 2, y + h / 2)
    love.graphics.scale(S, S)
    love.graphics.translate(-VIEW_W / 2, -(y + h / 2))
    drawPanel(x, y, w, h)

    local last = state.wave >= Game.LAST_WAVE
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf(last and "FINAL WAVE CLEARED" or "WAVE CLEARED", x, y + 30, w, "center")

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    love.graphics.printf("CATCH THE MEAT", x, y + 62, w, "center")
    love.graphics.pop()
end

-- Draft screen -------------------------------------------------------------
-- After a wave: one item pick per banked level, then (after a boss) one
-- from its rare and epic spoils (research/items-design.md). Two cards (three
-- with the Third Eye), three buttons (reroll from a per-run supply, a level
-- for a chitin layer, skip), and under them the row of held items: pick one
-- there to upgrade it a tier instead (the user's idea, 2026-11-29). Focus
-- 1-4 is a card, 5-7 a button, 8 the row. Choices are refused for a moment
-- after a draft opens, so a Dash or Bomb press meant for the last fish never
-- takes a card by accident.
local DRAFT_LOCK = 0.45
local CARD_W, CARD_H, CARD_GAP, CARD_Y = 252, 330, 30, 130   -- CARD_W also sizes the buttons
-- The buttons' focus slots come after the cards (up to four, with the Third
-- Eye from the Workshop), left to right: reroll, banish, skip.
-- The buttons: reroll, banish (the card last in focus; it was REGROW
-- CHITIN until skip took that over, 2026-11-30), skip.
local DRAFT_REROLL, DRAFT_BANISH, DRAFT_SKIP, DRAFT_ROW = 5, 6, 7, 8
local ROW_Y = 616                   -- the held-items row (the upgrade row)
local BTN_H, BTN_Y = 58, 476
ui.DRAFT_TIP_X, ui.DRAFT_TIP_Y = 500, BTN_Y + BTN_H + 10       -- (a first-time tip: under the buttons, clear of the stats)
ui.DRAFT_NARROW_W = 180                                          -- a card of the four-card stat pick
ui.GRAFT_CARD = { w = 240, gap = 16, h = 384, y = 148, btnY = 552 }
-- An item pick's cards (gap4: four of them, with the Third Eye): wide and tall
-- enough that every item's text clears its footnote and variant label
-- (tests/test_layout.lua).
ui.ITEM_CARD = { w = 296, gap = 30, gap4 = 12, h = 352, y = 124, btnY = 488 }
local RARITY_TEXT = { common = "COMMON", rare = "RARE", epic = "EPIC", keystone = "KEYSTONE", graft = "GRAFT" }
local RARITY_COLOR = { common = IVORY, rare = MINT, epic = VIOLET, keystone = AMBER, graft = AMBER }

local draftUI = { draft = nil, age = 0, focus = 1, denied = nil, deniedAt = 0, recede = {},
    navX = 0, navY = 0, navTimer = 0,
    lift = { 0, 0, 0, 0, 0, 0, 0, 0 }, pulse = { 0, 0, 0, 0, 0, 0, 0, 0 },
    pressAt = { -9, -9, -9, -9, -9, -9, -9, -9 },
    cards = 2, cardW = CARD_W, gap = CARD_GAP, rowId = nil, cx = VIEW_W / 2, btnW = CARD_W,
    cardH = CARD_H, cardY = CARD_Y, btnY = BTN_Y }

-- Two or three cards at full width, or four narrower ones.
local function cardX(i)
    local n, w, gap = draftUI.cards, draftUI.cardW, draftUI.gap
    local total = n * w + (n - 1) * gap
    return math.floor(draftUI.cx - total / 2) + (i - 1) * (w + gap)
end

-- The button row, left to right: reroll, banish, skip (a level pick's Skip
-- carries its stat buff).
local function draftButtons()
    if game and not Game.opened(game, "banish") then return { DRAFT_REROLL, DRAFT_SKIP } end
    return { DRAFT_REROLL, DRAFT_BANISH, DRAFT_SKIP }
end
local function buttonW() return draftUI.btnW end
local function buttonX(which)
    local list = draftButtons()
    local w, gap = buttonW(), (#list == 4) and 14 or 24
    local at = 1
    for i, b in ipairs(list) do if b == which then at = i end end
    return math.floor(draftUI.cx - (#list * w + (#list - 1) * gap) / 2) + (at - 1) * (w + gap)
end

-- Reset the focus when a new draft opens (each draft is a new table).
local function syncDraftUI()
    if game.draft ~= draftUI.draft then
        draftUI.draft = game.draft
        draftUI.age = 0                       -- seconds open, counted in love.update
        local n = game.draft and #game.draft.offers or 0
        draftUI.focus = (n > 0) and 1 or DRAFT_SKIP
        draftUI.lastCard = 1                  -- the card BANISH takes: the last one in focus
        draftUI.denied = nil
        draftUI.cards = math.max(2, n)
        draftUI.rowId = nil
        local I = ui.ITEM_CARD
        draftUI.cardW, draftUI.gap = I.w, (n >= 4) and I.gap4 or I.gap
        draftUI.cx, draftUI.btnW = VIEW_W / 2, CARD_W
        draftUI.cardH, draftUI.cardY, draftUI.btnY = I.h, I.y, I.btnY
        -- A stat pick is laid out like the shop: the body's side on the left
        -- (the owner, 2026-12-01), the cards and buttons right of it.
        -- (A graft pick too, its graft previewed on the creature: the owner,
        -- 2026-12-03.)
        if game.draft and (game.draft.kind == "stat" or game.draft.kind == "graft") then
            draftUI.cardW = (n >= 4) and ui.DRAFT_NARROW_W or 224
            draftUI.gap = (n >= 4) and 10 or 20
            draftUI.cx = math.floor((ui.BODY_W + VIEW_W) / 2)
            draftUI.btnW = 224
            draftUI.cardH, draftUI.cardY, draftUI.btnY = CARD_H, CARD_Y, BTN_Y
            -- A graft's text runs long: a wider, taller card, lower (its
            -- crown clear of the heading), the buttons under it.
            if game.draft.kind == "graft" then
                local G = ui.GRAFT_CARD
                draftUI.cardW, draftUI.gap = G.w, G.gap
                draftUI.cardH, draftUI.cardY, draftUI.btnY = G.h, G.y, G.btnY
            end
        end
        ui.DRAFT_TIP_Y = draftUI.btnY + BTN_H + 10
    end
end

local draftMoveInner
local function draftMove(dx, dy)
    local before = draftUI.focus
    draftMoveInner(dx, dy)
    if draftUI.focus ~= before then
        draftUI.pulse[draftUI.focus] = 1
        Sound.play("hit", 1.6)
    end
end

-- The upgrade row: the held items below III, and the one dx steps from id.
local function rowStep(id, dx)
    local list = Pool.upgradeable(game)
    if #list == 0 then return nil end
    local at = 1
    for i, other in ipairs(list) do if other == id then at = i end end
    if not id then return list[1] end
    return list[math.max(1, math.min(#list, at + dx))]
end

draftMoveInner = function(dx, dy)
    syncDraftUI()
    local n = #game.draft.offers
    local f = draftUI.focus
    if f == DRAFT_ROW then
        if dy < 0 then
            draftUI.focus = draftButtons()[2]           -- (BANISH; SKIP while there is none)
        elseif dx ~= 0 then
            draftUI.rowId = rowStep(draftUI.rowId, dx)
            draftUI.pulse[DRAFT_ROW] = 1
            Sound.play("hit", 1.6)
        end
        return
    end
    if f >= DRAFT_REROLL and dy > 0 and game:canDraftUpgrade() then
        draftUI.focus = DRAFT_ROW
        draftUI.rowId = rowStep(draftUI.rowId, 0)
        return
    end
    local list = draftButtons()
    if f < DRAFT_REROLL then
        if dy > 0 then
            -- Down to the button under the card, by where the card sits.
            draftUI.focus = list[1 + math.min(#list - 1, math.floor((f - 1) / math.max(1, n) * #list))]
        elseif dx ~= 0 and n > 0 then
            draftUI.focus = math.max(1, math.min(n, f + dx))
        end
    else
        local at = 1
        for i, b in ipairs(list) do if b == f then at = i end end
        if dy < 0 and n > 0 then
            draftUI.focus = (at == 1) and 1 or ((at == #list) and n or math.ceil(n / 2))
        elseif dx ~= 0 then
            draftUI.focus = list[math.max(1, math.min(#list, at + dx))]
        end
    end
end

local function deny(which)
    draftUI.denied, draftUI.deniedAt = which, now()
    Sound.play("hit")
end

-- Text in a rainbow, each letter its own hue, dancing up and down.
function ui.rainbowText(text, cx, y, font, alpha, speed)
    love.graphics.setFont(font)
    local motion = not settings.reducedMotion
    local t = motion and now() or 0
    local w = font:getWidth(text)
    local x = math.floor(cx - w / 2)
    for k = 1, #text do
        local ch = text:sub(k, k)
        local r, g, b = fx.rainbow(k / #text * 0.8 + t * (speed or 0.6))
        local dy = motion and math.floor(math.sin(t * 9 + k * 0.7) * 3 + 0.5) or 0
        love.graphics.setColor(0, 0, 0, 0.7 * (alpha or 1))
        love.graphics.print(ch, x + 2, y + dy + 2)
        love.graphics.setColor(r, g, b, alpha or 1)
        love.graphics.print(ch, x, y + dy)
        x = x + font:getWidth(ch)
    end
end

-- Act on a card or button (the focused one when which is nil).
local function draftActivate(which)
    syncDraftUI()
    if draftUI.age < DRAFT_LOCK then return end
    which = which or draftUI.focus
    if which < DRAFT_REROLL and game.draft.kind == "stat" then
        -- A level's stat upgrade (statbuffs.lua).
        local ok, kind = game:draftPick(which)
        if not ok then return end
        local S = require("statbuffs").def(kind, game)
        toast = { text = S.name:upper() .. ": " .. S.short, color = MINT, t0 = now() }
        Sound.play("shieldup")
        Effects.gore(cardX(which) + draftUI.cardW / 2, draftUI.cardY + draftUI.cardH / 2, 2.5, Effects.ui)
        ui.spin = 1.4
        return
    end
    if which < DRAFT_REROLL or which == DRAFT_ROW then
        local ok, id, tier
        local ccx, ccy
        if which == DRAFT_ROW then
            if not draftUI.rowId then return end
            ok, id, tier = game:draftUpgrade(draftUI.rowId)
            if not ok then deny(DRAFT_ROW); return end
            ccx, ccy = VIEW_W / 2, ROW_Y
        else
            ok, id = game:draftPick(which)
            if not ok then return end
            tier = 1
            ccx, ccy = cardX(which) + draftUI.cardW / 2, draftUI.cardY + draftUI.cardH / 2
        end
        Effects.gore(ccx, ccy, 2.5, Effects.ui)
        ui.spin = 1.4                                  -- the backdrop whirls
        local p = game.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local def = Pool.def(id)
        if def and not def.graft then                  -- (a graft announces itself: the "graft" event)
            -- A new item, or one upgraded: its name and tier.
            local up = tier > 1
            local v = game.variants and game.variants[id]
            if which ~= DRAFT_ROW then tier = math.max(1, Pool.tier(game, id)) end   -- it may have come levelled up
            toast = { text = (v and (Cards.VARIANTS[v].name .. " ") or "") .. def.name:upper() .. " " .. (ROMAN[tier] or ""),
                color = up and AMBER or MINT, t0 = now() }
            Sound.play(up and "bombready" or "shieldup")
            Effects.spawn(px, py, up and 28 or 18, up and AMBER or MINT, 180, 3)
        end
    elseif which == DRAFT_REROLL then
        if game:draftReroll() then
            Sound.play("pickup")
            draftUI.pressAt[DRAFT_REROLL] = now()
            ui.spin = 1.0
        else
            deny(DRAFT_REROLL)
        end
    elseif which == DRAFT_BANISH then
        local i = draftUI.lastCard or 1
        local id = game.draft.offers[i]
        if id and game:draftBanish(i) then
            draftUI.pressAt[DRAFT_BANISH] = now()
            draftUI.pulse[i] = 1
            ui.spin = 1.0
            Sound.play("pickup", 0.7)
            toast = { text = Pool.def(id).name:upper() .. " BANISHED FOR THIS RUN", color = CORAL, t0 = now() }
        else
            deny(DRAFT_BANISH)
        end
    elseif which == DRAFT_SKIP then
        -- A missing layer mended (game.lua draftSkip).
        draftUI.pressAt[DRAFT_SKIP] = now()
        local reward = game:skipReward()
        game:draftSkip()
        Sound.play("pickup")
        if reward == "chitin" then toast = { text = "A LAYER OF CHITIN MENDED", color = MINT, t0 = now() } end
    end
end

local function draftKey(key)
    if (key == "escape" or key == "backspace") and game.draft and game.draft.fromShop then   -- (back to the Den)
        if game:growthBack() then Sound.play("hit", 1.2) end
        return
    end
    if key == "left" or key == "a" then draftMove(-1, 0)
    elseif key == "right" or key == "d" then draftMove(1, 0)
    elseif key == "up" or key == "w" then draftMove(0, -1)
    elseif key == "down" or key == "s" then draftMove(0, 1)
    elseif key == "return" then draftActivate()
    elseif key == "1" or key == "2" or key == "3" or key == "4" then
        if tonumber(key) <= #game.draft.offers then draftActivate(tonumber(key)) end
    elseif key == "u" and game:canDraftUpgrade() then
        draftUI.focus, draftUI.rowId = DRAFT_ROW, rowStep(draftUI.rowId, 0)
    elseif key == "r" then draftActivate(DRAFT_REROLL)
    elseif key == "i" then                               -- inspect: a tooltip on the focused thing
        ui.insp.padOn = not ui.insp.padOn
        Sound.play("hit", ui.insp.padOn and 1.4 or 1.1)
    elseif key == "b" and Game.opened(game, "banish") then
        if type(draftUI.focus) == "number" and draftUI.focus < DRAFT_REROLL then draftUI.lastCard = draftUI.focus end
        draftActivate(DRAFT_BANISH)
    end
end

-- Stick or D-pad: one step per push, then repeats while held.
local function updateDraftNav(dt, x, y)
    local dx, dy = 0, 0
    if math.abs(x) >= math.abs(y) then
        dx = (x > 0.5) and 1 or ((x < -0.5) and -1 or 0)
    else
        dy = (y > 0.5) and 1 or ((y < -0.5) and -1 or 0)
    end
    if dx ~= draftUI.navX or dy ~= draftUI.navY then
        draftUI.navX, draftUI.navY = dx, dy
        if dx ~= 0 or dy ~= 0 then
            draftMove(dx, dy)
            draftUI.navTimer = 0.38
        end
    elseif dx ~= 0 or dy ~= 0 then
        draftUI.navTimer = draftUI.navTimer - dt
        if draftUI.navTimer <= 0 then
            draftMove(dx, dy)
            draftUI.navTimer = 0.14
        end
    end
end

-- A card's frame (the owner, 2026-12-02: "change the borders to the color of
-- the card family"; their pick, the ornament ladder): its family's colours,
-- its rarity in the ornament (keystones wear a crown on the top edge). The
-- rarity's own frame until the family's art exists. frame: a rarity, or a
-- rarity and family ("epic_acid", from ui.frameFor).
local function drawFrame(rarity, x, y, w, h, alpha)
    if sprites and sprites:has("card_frames", rarity) then
        sprites:drawNineSlice("card_frames", rarity, x, y, w, h, alpha)
        local fam = rarity:match("^keystone_(%a+)$")
        if fam and sprites:has("card_frames", "crown_" .. fam) then
            love.graphics.setColor(1, 1, 1, alpha or 1)
            sprites:draw("card_frames", "crown_" .. fam, 1, x + w / 2, y)   -- (on the frame's pixel grid)
        end
    elseif rarity:find("_", 1, true) then
        drawFrame(rarity:match("^(%a+)_"), x, y, w, h, alpha)   -- (the family's art not drawn yet)
    else
        love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], alpha)
        love.graphics.rectangle("fill", x, y, w, h)
        local c = RARITY_COLOR[rarity] or IVORY
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2)
    end
end

-- The frame for card id: its rarity, in its family's colours.
function ui.frameFor(id)
    local def = Pool.def(id)
    local rarity = (def and def.rarity) or "common"
    if rarity == "graft" then rarity = "keystone" end   -- (a boss's part: crowned)
    local fam = def and def.family
    return fam and (rarity .. "_" .. fam:lower()) or rarity
end

-- A card pushed back while another holds the focus: darkened over its
-- frame's own shape (the art's rounded corners stay clear).
local function drawFocus(x, y, w, h)
    -- The focused row or button wears the jellyfish lights (ui.lumenRim, the
    -- button theme); the draft's cards keep the rainbow rim. Shape and light
    -- mark it, not colour alone: the row's face also turns to its focus style.
    ui.lumenRim(x + w / 2, y + h / 2, w, h, 0.9)
end

-- A small horizontal shake for a refused button.
local function shake(which)
    if draftUI.denied ~= which then return 0 end
    local k = now() - draftUI.deniedAt
    if k > 0.3 then return 0 end
    return math.floor(math.sin(k * 60) * 6 * (1 - k / 0.3) + 0.5)
end

-- A card's tier on its frame, in its family's colours (sprites.lua
-- Sprites:drawTier, which leaves the short cards bare).
function ui.drawTierMark(id, tier, x, y, w, h)
    local def = Pool.def(id)
    if sprites then sprites:drawTier(def and def.family, tier, x, y, w, h, 1) end
end

-- The card's shared parts: frame, focus, label, icon, name, text, footnote.
-- Each family's colour (the old tags' colours, kept: VENOM violet, the
-- owner's call, 2026-11-30).
ui.TAG_COLOR = {
    VENOM = VIOLET, ACID = MINT, LIGHT = AMBER, SPORE = { 0.62, 0.9, 0.42 }, INK = { 0.38, 0.78, 1 },
    BLOOD = CORAL, SHELL = IVORY, GUT = { 0.85, 0.62, 0.5 },
}

-- The families' colours as the settings have them (FAMILY COLOURS: the
-- standard, or the colour-blind palette, families.lua Families.COLOURBLIND).
-- Every draw reads ui.TAG_COLOR, so swapping its entries recolours the
-- badges, outlines, glows and texts at once (the art's own gems stay).
ui.TAG_STANDARD = {}
for fam, c in pairs(ui.TAG_COLOR) do ui.TAG_STANDARD[fam] = c end
function ui.applyFamilyColours()
    local cb = settings.colourblind
    for fam, c in pairs(ui.TAG_STANDARD) do
        ui.TAG_COLOR[fam] = (cb and Families.COLOURBLIND[fam]) or c
    end
    fx.GLOW_COLOR.ACID = (not cb) and fx.GLOW_ACID or nil              -- (Acid's own glow, standard only)
end

-- ---------------------------------------------------------------------------
-- Inspecting (the UI overhaul, phase A; inspect.lua says what a thing does).
-- Screens register what can be inspected as they draw (ui.inspectable);
-- after the frame, the one under the mouse, or a pad's inspect focus, gets
-- its tooltip. The pad: on the pick screen Y / Triangle toggles a tooltip
-- on the focused thing; in play it opens YOUR BODY, where the focused entry
-- always shows one.
-- ---------------------------------------------------------------------------
ui.insp = { items = {}, padOn = false, padKey = nil }
local inspColorsSet = false
function ui.inspectable(key, x, y, w, h, info)
    local L = ui.insp.items
    L[#L + 1] = { key = key, x = x, y = y, w = w, h = h, info = info }
end

-- An info table drawn as a tooltip beside rect r (view space).
function ui.drawTooltip(info, r)
    if not info then return end
    local W, pad = 330, 12
    local tw = W - pad * 2
    love.graphics.setFont(fonts.small)
    local function hgt(text, font) local _, l = font:getWrap(text, tw); return #l * font:getHeight() end
    local h = pad + fonts.hud:getHeight() + 4 + hgt(info.sub or "", fonts.small) + 8
    for _, l in ipairs(info.lines or {}) do h = h + hgt(l.text, fonts.body) + 6 end
    h = h + pad - 6
    local x = r.x + r.w + 12
    if x + W > VIEW_W - 8 then x = r.x - W - 12 end
    if x < 8 then x = math.max(8, math.min(VIEW_W - W - 8, r.x + r.w / 2 - W / 2)) end
    local y = math.max(8, math.min((r.bottom or (VIEW_H - 8)) - h, r.y))
    local c = info.color or IVORY
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.97)
    love.graphics.rectangle("fill", x, y, W, h, 6, 6)
    love.graphics.setColor(c[1], c[2], c[3], 0.9)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, W - 2, h - 2, 6, 6)
    love.graphics.setLineWidth(1)
    local ty = y + pad
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.printf(info.title or "", x + pad, ty, tw, "left")
    ty = ty + fonts.hud:getHeight() + 4
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.55))
    love.graphics.printf(info.sub or "", x + pad, ty, tw, "left")
    ty = ty + hgt(info.sub or "", fonts.small) + 8
    love.graphics.setFont(fonts.body)
    for _, l in ipairs(info.lines or {}) do
        local lc = l.color or IVORY
        love.graphics.setColor(lc[1], lc[2], lc[3], 1)
        love.graphics.printf(l.text, x + pad, ty, tw, "left")
        ty = ty + hgt(l.text, fonts.body) + 6
    end
end

-- After the frame: the tooltip for what the mouse is over (keyboard and
-- mouse), or the pad's inspect focus.
function ui.drawInspect()
    if not inspColorsSet then
        Inspect.colors({ ivory = IVORY, dim = { 0.6, 0.64, 0.7 }, mint = MINT, amber = AMBER, coral = CORAL,
            family = ui.TAG_COLOR, variant = fx.VARIANT_COLOR })
        inspColorsSet = true
    end
    local items, target = ui.insp.items, nil
    -- The mouse inspects when it is in use: not a pad player, or moved lately.
    if lastDevice ~= "gamepad" or now() - (ui.mouseAt or -9) < 3 then
        local mx, my = love.mouse.getPosition()
        local scale, offX, offY, scaleY = ui.letterbox()
        local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
        for i = #items, 1, -1 do
            local it = items[i]
            if vx >= it.x and vx <= it.x + it.w and vy >= it.y and vy <= it.y + it.h then target = it; break end
        end
    end
    if not target and ui.insp.padKey then
        for _, it in ipairs(items) do if it.key == ui.insp.padKey then target = it end end
    end
    if not target then return end
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.7)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", target.x - 2, target.y - 2, target.w + 4, target.h + 4, 4, 4)
    love.graphics.setLineWidth(1)
    local info = target.info
    if type(info) == "function" then info = info() end
    ui.drawTooltip(info, ui.insp.anchor or target)          -- (anchor: a screen's own place for it, YOUR BODY's)
end

-- YOUR BODY: the run's body parts and their cards, its stat buffs and its
-- family ranks, every one inspectable (I, or a pad's Y / Triangle, in play;
-- YOUR BODY in the pause menu). It pauses the run under it.
ui.body = { open = false, focus = 1, entries = {}, resume = false }
function ui.openBody()
    if not game then return end
    ui.body.resume = false
    if game.mode == "playing" or game.mode == "waveclear" then
        Game.keypressed(game, "p")
        ui.body.resume = game.mode == "paused"
    end
    ui.body.open, ui.body.focus = true, 1                    -- (the window opens: ui.win)
    Sound.play("pickup")
end
function ui.closeBody()
    ui.body.open = false
    if ui.body.resume and game and game.mode == "paused" then Game.keypressed(game, "p") end
    Sound.play("hit", 1.6)
end
function ui.bodyKey(key)
    local E, f = ui.body.entries, ui.body.focus
    if key == "escape" or key == "i" or key == "backspace" or key == "b" then ui.closeBody(); return end
    if #E == 0 then return end
    local cur = E[f] or E[1]
    -- (Across the creature window as the shop moves: the nearest the way pressed.)
    local dx = (key == "left" or key == "a") and -1 or ((key == "right" or key == "d") and 1 or 0)
    local dy = (key == "up" or key == "w") and -1 or ((key == "down" or key == "s") and 1 or 0)
    if dx ~= 0 or dy ~= 0 then
        local cx, cy = cur.x + cur.w / 2, cur.y + cur.h / 2
        local best, bestScore
        for i, e in ipairs(E) do
            if i ~= f then
                local ex, ey = e.x + e.w / 2, e.y + e.h / 2
                local along = (ex - cx) * dx + (ey - cy) * dy
                if along > 4 then
                    local score = along + 2 * (math.abs((ex - cx) * dy) + math.abs((ey - cy) * dx))
                    if not bestScore or score < bestScore then best, bestScore = i, score end
                end
            end
        end
        ui.body.focus = best or f
    end
    if ui.body.focus ~= f then Sound.play("hit", 1.6) end
end


-- An item's families for its card label: its family (a bridge's two), or
-- GUT for the neutral growth cards.
-- (Its own copy, kept per card and variant: Families.list's is shared.)
ui.cardFamCache = { holo = {}, plain = {} }
function ui.cardFamilies(id, variant)
    local which = (variant == "holo") and "holo" or "plain"
    local kept = ui.cardFamCache[which][id]
    if kept then return kept end
    local list = {}
    for k, f in ipairs(Families.list(id)) do list[k] = f end
    if #list > 0 then                                  -- (Twin Maws: no family; "Gut" is not shown)
        list.gems = {}
        for k in ipairs(list) do list.gems[k] = (which == "holo") and 2 or 1 end   -- (Iridescent counts twice)
    end
    ui.cardFamCache[which][id] = list
    return list
end

-- Whether card id counts toward family fam's rank.
function ui.countsFor(id, fam)
    for _, f in ipairs(Families.list(id)) do if f == fam then return true end end
    return false
end

-- Family gems (the systems synthesis, 2026-12-02, the owner's pick: "the
-- language"): what a card counts toward each family's rank, shown as small
-- gems in the family's colour beside its family word. A plain card one, a
-- bridge one to each of its two, an Iridescent card two. (A hand-drawn
-- ui_gems sprite, a frame a family, replaces the drawn diamond when it
-- exists.) Returns the width drawn.
ui.GEM = 11                                        -- (about the small font's capitals)
function ui.drawGems(fam, n, x, cy, alpha)
    local s, gap = ui.GEM, 2
    local c = ui.TAG_COLOR[fam] or IVORY
    for k = 1, n or 1 do
        local gx = x + (k - 1) * (s + gap) + s / 2
        if ui.has("ui_gems", fam:lower()) then
            -- (at its own size, ui.GEM: the sprite drawer's scale is the world's)
            local e = sprites.entities.ui_gems
            local q = e.anims[fam:lower()].quads[1]
            local sc = s / (e.w or 11)
            love.graphics.setColor(1, 1, 1, alpha or 1)
            love.graphics.draw(e.image, q, math.floor(gx - s / 2 + 0.5), math.floor(cy - s / 2 + 0.5), 0, sc, sc)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9 * (alpha or 1))
            love.graphics.polygon("fill", gx, cy - s / 2 - 1, gx + s / 2 + 1, cy, gx, cy + s / 2 + 1, gx - s / 2 - 1, cy)
            love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
            love.graphics.polygon("fill", gx, cy - s / 2, gx + s / 2, cy, gx, cy + s / 2, gx - s / 2, cy)
            love.graphics.setColor(1, 1, 1, 0.55 * (alpha or 1))
            love.graphics.rectangle("fill", gx - 1, cy - s / 2 + 1, 1, 1)
        end
    end
    return (n or 1) * (s + gap) - gap
end
function ui.gemsWidth(n) return (n or 1) * (ui.GEM + 2) - 2 end

-- The card's label line: its rarity, then its families. A family the run
-- has grown shows its count toward the next rank (VENOM 3/4) and is bright;
-- one it has not is dim; one this card would rank up is amber.
function ui.drawCardLabel(x, y, w, label, labelColor, tags)
    love.graphics.setFont(fonts.small)
    local font = fonts.small
    local parts = { { label, labelColor, 1 } }
    for k, tag in ipairs(tags or {}) do
        local n = draftUI.held and draftUI.held[tag] or 0
        local step = (tag ~= Families.GUT) and Families.nextStep(n) or nil
        local ranks = step and n + 1 >= step and Families.RANKS[tag] and Families.RANKS[tag][step]
        local text = (n > 0 and step) and (tag .. " " .. n .. "/" .. step) or tag
        parts[#parts + 1] = { text, ranks and AMBER or (ui.TAG_COLOR[tag] or IVORY), (n > 0 or ranks) and 1 or 0.5,
            gems = tags.gems and tags.gems[k], fam = tag }
    end
    -- Too wide for the card (two long tags, or the narrow four-card draft):
    -- tighten the gaps, then drop the rarity word (the frame shows it too).
    local function width(gap)
        local total = 0
        for k, p in ipairs(parts) do
            total = total + font:getWidth(p[1]) + ((k > 1) and gap or 0) + (p.gems and (4 + ui.gemsWidth(p.gems)) or 0)
        end
        return total
    end
    local gap = font:getWidth("  ")
    if width(gap) > w - 48 then gap = font:getWidth(" ") end           -- clear of the frame's border
    if width(gap) > w - 48 and #parts > 1 then table.remove(parts, 1) end
    local total = width(gap)
    local px = math.floor(x + (w - total) / 2)
    for k, p in ipairs(parts) do
        if k > 1 then px = px + gap end
        love.graphics.setColor(tint(p[2], p[3]))
        love.graphics.print(p[1], px, y)
        px = px + font:getWidth(p[1])
        if p.gems then
            px = px + 4
            px = px + ui.drawGems(p.fam, p.gems, px, y + font:getHeight() / 2 + 1, 1)
        end
    end
end

-- An item's card art (the user's playtest notes, 2026-11-29: "items should
-- all have their own card art"; the art agent draws them in batches). Its
-- full-detail frame when drawn (the user, 2026-11-30: "Full detail": 216x84,
-- shown 1:1, in sheets card_hd_01.. of up to ten, by item id), else its first
-- frame in card_art (72x28 at 3x), else nil. Returns { entity, frame, scale }.
ui.ART_W, ui.ART_H = 216, 84                    -- the window: card_hd 1:1, card_art's 72x28 at 3x
ui.HD_SHEETS = 99                               -- card_hd_01 .. as many as are drawn (a missing one is passed over; each card's look cached)
ui.cardArtCache = {}
function ui.cardArt(id)
    if not (id and sprites) then return nil end
    local d = Pool.def(id)
    if d and d.art then id = d.art end        -- a new card borrowing an old card's pictures (cards.lua)
    local hit = ui.cardArtCache[id]
    if hit ~= nil then return hit or nil end
    local found = false
    for k = 1, ui.HD_SHEETS do
        local name = string.format("card_hd_%02d", k)
        local e = sprites.entities[name]
        local a = e and e.anims.art
        local f = a and a.index and a.index[id]
        if f then
            found = { name, f, 1 }
            break
        end
    end
    if not found and sprites:has("card_art", "art") then
        local f = sprites:named("card_art", "art", id)
        if f then found = { "card_art", f, Sprites.SCALE } end
    end
    ui.cardArtCache[id] = found
    return found or nil
end

local function drawCardShell(x, y, w, frame, label, labelColor, drawIcon, name, text, tags, note, art, h, id, tier,
    variant)
    h = h or CARD_H
    drawFrame(frame, x, y, w, h, 1)
    if id then ui.drawTierMark(id, tier, x, y, w, h) end   -- (a stat upgrade has no tier)
    local nameY = y + 108
    if art then
        -- The art in a window under the frame's top border, the rarity and
        -- tags over its dark top edge, and the icon a mark in its top-right
        -- corner. On a narrow card (the four-card pick) the window crops the
        -- art's dark sides (in whole art pixels) rather than scaling it, so
        -- its pixels stay even.
        local px = art[3]
        local aw = math.min(ui.ART_W, math.floor((w - 24) / px) * px)
        local ah = ui.ART_H
        local ax, ay = math.floor(x + (w - aw) / 2), y + 16
        local sx, sy, sw, sh = love.graphics.getScissor()
        local x1, y1 = love.graphics.transformPoint(ax, ay)
        local x2, y2 = love.graphics.transformPoint(ax + aw, ay + ah)
        love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
            math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
        local e = sprites.entities[art[1]]
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(e.image, e.anims.art.quads[art[2]], ax - (ui.ART_W - aw) / 2, ay, 0, art[3], art[3])
        love.graphics.setScissor(sx, sy, sw, sh)
        love.graphics.push()
        love.graphics.translate(ax + aw - 20, ay + ah - 20)
        love.graphics.scale(0.6, 0.6)
        drawIcon(0, 0)
        love.graphics.pop()
        -- A dark band under the rarity and tags, over the art's top edge.
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
        love.graphics.rectangle("fill", ax, ay, aw, fonts.small:getHeight() + 6)
        ui.drawCardLabel(x, y + 20, w, label, labelColor, tags)
        nameY = ay + ah + 10            -- clear of the art (the pixel font draws taller than it reports)
    else
        ui.drawCardLabel(x, y + 24, w, label, labelColor, tags)
        drawIcon(x + w / 2, y + 74)
    end
    -- Names wider than the card (CHITINOUS LAYER) drop to the small caps.
    local title = name:upper()
    local fits = fonts.mid:getWidth(title) <= w - 24
    local font = fits and fonts.mid or fonts.small
    love.graphics.setFont(font)
    love.graphics.setColor(tint(IVORY, 1))
    local tw = font:getWidth(title)
    if tw <= w - 24 then
        love.graphics.printf(title, x + 10, nameY + ((fits or not fonts.pixel) and 0 or 3), w - 20, "center")
    else
        -- Too long even small (a long name with its tier, e.g. HEART OF THE
        -- EATEN III): narrowed to one line rather than wrapping onto the text.
        local sx = (w - 24) / tw
        love.graphics.print(title, math.floor(x + w / 2 - tw * sx / 2), nameY + (fonts.pixel and 3 or 0), 0, sx, 1)
    end
    -- The text stops clear of the footnote (the user's playtest notes,
    -- 2026-11-29: "the item text always overlaps"). A text too long for the
    -- room under the tier pips starts higher, in the pips' place (a new item
    -- is always tier I); returns whether it did.
    local noteLines = 1
    if note then
        local _, nl = fonts.small:getWrap(note, w - 36)
        noteLines = #nl
    end
    local foot = Sprites.cardFoot(h, fonts.small:getHeight(), variant)
    local function room(top) return foot - noteLines * fonts.small:getHeight() - 8 - top end
    local _, lines = fonts.body:getWrap(text, w - 36)
    local high = #lines * fonts.body:getHeight() > room(170)
    -- With art, the text follows the name (no pips: a levelled card's name
    -- says its tier); returned as high, so the caller draws no pips.
    local textTop = art and Sprites.cardTextTop(nameY - y + font:getHeight(), #lines * fonts.body:getHeight(),
        foot - (note and noteLines * fonts.small:getHeight() or 0)) or (high and 146 or 170)
    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.88))
    love.graphics.printf(text, x + 18, y + textTop, w - 36, "center")
    return x, y, high or art ~= nil
end

local function footnote(x, y, w, text, color, alpha, h, variant)
    -- Anchored to the card's foot, above its variant's label; long ones take
    -- two lines.
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(color, alpha or 1))
    local _, lines = fonts.small:getWrap(text, w - 36)
    local foot = Sprites.cardFoot(h or CARD_H, fonts.small:getHeight(), variant)
    love.graphics.printf(text, x + 18, y + foot - #lines * fonts.small:getHeight(), w - 36, "center")
end

-- Tier pips under the name: the tier this card gives pulsing, the rest empty.
local function drawTierPips(x, y, w, tier)
    local pip, gap = 21, 6
    local px0 = x + w / 2 - (Pool.MAX_TIER * pip + (Pool.MAX_TIER - 1) * gap) / 2 + pip / 2
    for k = 1, Pool.MAX_TIER do
        ui.pip((k < tier) and "filled" or ((k == tier) and "next" or "empty"), px0 + (k - 1) * (pip + gap), y + 150)
    end
end

-- An item's card face at (x, y), w wide: its rarity and tags, art (or
-- icon), name, tier pips and text at its tier, and its footnote. Returns its
-- frame. The pick and the Collection draw it (its variant comes from the
-- layer: fx.CARD_SHADER).
function ui.drawItemFace(state, id, x, y, w, tier, note, noteColor, noteAlpha, variant, h)
    local def = Pool.def(id)
    local rarity = def.rarity or "common"
    local frame = ui.frameFor(id)
    local title = def.name .. ((tier > 1) and (" " .. ROMAN[tier]) or "")
    local _, _, high = drawCardShell(x, y, w, frame, RARITY_TEXT[rarity] or "", RARITY_COLOR[rarity] or IVORY,
        function(cx, cy) drawItemIconPlain(state, id, cx, cy, 1) end,
        title, Pool.text(id, state and state.creatureId, tier), ui.cardFamilies(id, variant), note, ui.cardArt(id), h,
        id, tier, variant)
    if not high then drawTierPips(x, y, w, tier) end
    if note then footnote(x, y, w, note, noteColor, noteAlpha, h, variant) end
    return frame
end

-- Where a card face's variant label sits: its centre, on a card h tall at y.
function ui.variantMarkY(y, h)
    return y + select(2, Sprites.cardFoot(h, fonts.small:getHeight(), true))
end

-- The rects of a card's variant pill and FUSION mark (left unshaded).
function ui.variantMarkRect(v, cx, y)
    local V = Cards.VARIANTS[v]
    local font = fonts.small
    local w, h = font:getWidth(V and V.name or "") + 24, font:getHeight() + 8
    return { cx - w / 2, y - h / 2, cx + w / 2, y + h / 2 }
end

-- The Collection's card for an item entry (its items tab, and YOUR ITEMS):
-- the item's card at its tier (I, or the run's), in the variant viewed (or
-- the run's), tilting and shaded as in a pick. A variant not yet found
-- shows faded, NOT FOUND YET. Beside it: its best win, what the variant
-- does and how many items are found in it, what III does, and what the
-- card's foot has no room for.
function ui.drawCollCard(it, px, py, pw, ph)
    local C = ui.collection
    local cx0, cy0 = px + 8, py + math.floor((ph - CARD_H) / 2)
    local v, found = it.variant, true
    if not C.held then
        local pick = ui.COLL_VARIANTS[C.variant or 1]
        v = (pick ~= "base") and pick or nil
        found = (v == nil) or (it.variants and it.variants[v]) or false
    end
    local state = C.held and game or nil
    local saved = draftUI.held
    draftUI.held = state and Traits.familyCounts(state) or {}
    local holes = {}
    if v then holes[1] = ui.variantMarkRect(v, cx0 + CARD_W / 2, ui.variantMarkY(cy0, CARD_H)) end
    local tx, ty = ui.cardTilt("collcard", cx0 + CARD_W / 2, cy0 + CARD_H / 2, CARD_W, CARD_H, true, 0.7)
    ui.layer("collcard", cx0, cy0, CARD_W, CARD_H, function()
        ui.drawItemFace(state, it.id, cx0, cy0, CARD_W, it.tier or 1, it.cardNote, AMBER, 0.6, v)
        if v then ui.drawVariantMark(v, cx0 + CARD_W / 2, ui.variantMarkY(cy0, CARD_H)) end
    end, nil, nil, nil, 0, 1, 0, 0.3, found and 1 or 0.4, { variant = v, tx = tx, ty = ty, holes = holes })
    draftUI.held = saved
    local font = fonts.small
    local lh = font:getHeight()
    if not found then
        local label = "NOT FOUND YET"
        local w, h = font:getWidth(label) + 24, lh + 10
        local mx, my = cx0 + CARD_W / 2, cy0 + CARD_H / 2
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.92)
        love.graphics.rectangle("fill", mx - w / 2, my - h / 2, w, h, h / 2, h / 2)
        love.graphics.setFont(font)
        love.graphics.setColor(tint(CORAL, 1))
        love.graphics.printf(label, mx - w / 2, my - lh / 2 + (fonts.pixel and 1 or 0), w, "center")
    end
    -- The column beside the card, clipped to the panel.
    local sx = cx0 + CARD_W + 14
    local sw = px + pw - 8 - sx
    local y = py + 6
    local ssx, ssy, ssw, ssh = love.graphics.getScissor()
    local x1, y1 = love.graphics.transformPoint(sx - 4, py)
    local x2, y2 = love.graphics.transformPoint(sx + sw + 4, py + ph)
    love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
        math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
    love.graphics.setFont(font)
    local paras, tall = {}, 0
    local function para(text, color, alpha)
        local _, lines = font:getWrap(text, sw)
        paras[#paras + 1] = { text, color, alpha, #lines * lh }
        tall = tall + #lines * lh + 6
    end
    if v then
        para(fx.variantShort(v), (v == "negative") and IVORY or fx.VARIANT_COLOR[v], found and 0.95 or 0.5)
        if not C.held then
            local n, all = 0, 0
            for _, e in ipairs(ui.collList()) do
                all = all + 1
                if e.variants and e.variants[v] then n = n + 1 end
            end
            para(n .. " / " .. all .. " FOUND", IVORY, 0.6)
        end
    end
    if it.atIII then para("AT III: " .. it.atIII, IVORY, 0.8) end
    if it.extra then para(it.extra, MINT, 0.9) end
    local won, wonLines, head = nil, 1, 0
    if it.badge then
        won = "BEST WIN: " .. Threat.name(it.badge):upper()
        wonLines = #select(2, font:getWrap(won, sw - 28))
        head = math.max(28, wonLines * lh + 6)
    end
    -- (A column too tall for its panel: the best win narrowed onto one
    -- line, and the paragraphs closer.)
    local gap = 6
    if head + tall > ph then
        gap, y, wonLines, head = 2, py + 2, 1, won and 26 or 0
    end
    if won then
        ui.drawBadge(it.badge, sx + 11, y + 11, 11)
        local bc = fx.THREAT_COLORS[Threat.ZONES[Threat.clamp(it.badge)].zone]
        love.graphics.setColor(bc[1], bc[2], bc[3], 1)
        love.graphics.setFont(font)                    -- (the badge leaves its own small one set)
        if wonLines > 1 then
            love.graphics.printf(won, sx + 28, y + 11 - lh / 2, sw - 28, "left")
        else
            love.graphics.print(won, sx + 28, y + 11 - lh / 2, 0, math.min(1, (sw - 28) / font:getWidth(won)), 1)
        end
        y = y + head
    end
    love.graphics.setFont(font)
    for _, p in ipairs(paras) do
        love.graphics.setColor(tint(p[2], p[3] or 1))
        love.graphics.printf(p[1], sx, y, sw, "left")
        y = y + p[4] + gap
    end
    love.graphics.setScissor(ssx, ssy, ssw, ssh)
end

-- The Collection's variant chips (under the items grid): BASE and each
-- variant, flowing in rows w wide from (x, y); each by name and a mark for
-- the focused item (lit when found, a ring when not); the chosen one wears
-- the lights. Returns their height; measure only draws nothing.
function ui.variantChips(it, x, y, w, measure)
    local C = ui.collection
    local font = fonts.small
    local lh = font:getHeight()
    local chipH, gap = lh + 8, 5
    local cx, cy = x, y
    for k, key in ipairs(ui.COLL_VARIANTS) do
        local name = (key == "base") and "BASE" or Cards.VARIANTS[key].name:upper()
        local cw = font:getWidth(name) + 28
        if cx > x and cx + cw > x + w then cx, cy = x, cy + chipH + gap end
        if not measure then
            local on = (C.variant or 1) == k
            local have = key == "base" or (it and it.variants and it.variants[key])
            -- The chosen chip: a brighter face and a crisp outline (a glow
            -- would spill over its neighbours).
            love.graphics.setColor(1, 1, 1, on and 0.16 or 0.05)
            love.graphics.rectangle("fill", cx, cy, cw, chipH, 4, 4)
            if on then
                love.graphics.setColor(tint(AMBER, 0.95))
                love.graphics.setLineWidth(2)
                love.graphics.rectangle("line", cx + 1, cy + 1, cw - 2, chipH - 2, 4, 4)
                love.graphics.setLineWidth(1)
            end
            local c = (key == "base" or key == "negative") and IVORY or fx.VARIANT_COLOR[key]
            local ty = cy + 4 + (fonts.pixel and 1 or 0)
            if key == "holo" then
                ui.rainbowText(name, cx + 8 + font:getWidth(name) / 2, ty, font, have and 1 or 0.45, 0.4)
            else
                love.graphics.setFont(font)
                love.graphics.setColor(c[1], c[2], c[3], (on or have) and 1 or 0.45)
                love.graphics.print(name, cx + 8, ty)
            end
            love.graphics.setColor(c[1], c[2], c[3], have and 1 or 0.45)
            love.graphics.circle(have and "fill" or "line", cx + cw - 10, cy + chipH / 2, 3.5, 10)
            C.variantRects[k] = { cx, cy, cw, chipH }
        end
        cx = cx + cw + gap
    end
    return cy + chipH - y + 8
end

-- An offered item: its card face.
local function drawItemCard(state, i, id)
    local def = Pool.def(id)
    local note, noteColor, noteAlpha = "NEW", IVORY, 0.6
    -- A slot card names its slot, or what it replaces (body.lua).
    local Body = require("body")
    local slot = Body.slot(id)
    if slot and note == "NEW" then note, noteColor, noteAlpha = Body.NAME[slot]:upper(), IVORY, 0.7 end
    local v0 = state.draft and state.draft.variants and state.draft.variants[i]
    local old = Body.replaces(state, id, v0)
    if old then
        note, noteColor, noteAlpha = "REPLACES " .. Pool.def(old).name:upper() .. " " .. ROMAN[Pool.tier(state, old)], CORAL, 0.9
    end
    -- A card that ranks a family up says so (the item overhaul's preview):
    -- "VENOM 2: VIRULENCE".
    do
        local v = state.draft and state.draft.variants and state.draft.variants[i]
        local w = (v == "holo") and 2 or 1
        for _, f in ipairs(Families.list(id)) do
            local n = draftUI.held and draftUI.held[f] or 0
            for _, step in ipairs(Families.RANK_STEPS) do
                local r = Families.RANKS[f][step]
                if r and n < step and n + w >= step then
                    note, noteColor, noteAlpha = f .. " " .. step .. ": " .. r.name:upper(), AMBER, 0.75 + 0.25 * ui.wave(5)
                end
            end
        end
    end
    -- Twin Maws shapes a shot type (shots.lua: the Maws' globs): the card
    -- says so when the run has the other half.
    if note == "NEW" then
        if id == "twin_cannons" then
            for sid in pairs(require("shots").NOT_GLOB) do
                if Pool.held(state, sid) then note, noteColor, noteAlpha = "SHAPES YOUR " .. Pool.def(sid).name:upper(), MINT, 0.8 end
            end
        elseif require("shots").NOT_GLOB[id] then
            local by = Pool.held(state, "twin_cannons") and "twin_cannons"
            if by then note, noteColor, noteAlpha = "SHAPED BY " .. Pool.def(by).name:upper(), MINT, 0.8 end
        end
    end
    -- Its variant and tier (game.lua dressOffers): a levelled-up card says so.
    local d = state.draft
    local variant = d and d.variants and d.variants[i]
    local tier = (d and d.tiers and d.tiers[i]) or 1
    local x, y = cardX(i), draftUI.cardY
    ui.drawItemFace(state, id, x, y, draftUI.cardW, tier, note, noteColor, noteAlpha, variant, draftUI.cardH)
    -- ...and its variant on the foot, above the tier ornament.
    if variant then ui.drawVariantMark(variant, x + draftUI.cardW / 2, ui.variantMarkY(y, draftUI.cardH)) end
end

-- A level's stat upgrade (statbuffs.lua): a plain card, its icon borrowed
-- from the card it folded, and how many you have.
function ui.drawStatCard(state, i, kind)
    local SB = require("statbuffs")
    local S = SB.def(kind, state)
    local have = SB.count(state, kind)
    local x, y, w = cardX(i), draftUI.cardY, draftUI.cardW
    -- At its foot, the stat it changes: now, and after (the owner,
    -- 2026-12-01: "we should see how much they're buffing the creatures
    -- stats by"); every stat it changes shows by the creature, for the card
    -- in focus. Too wide for one line, the stat's name goes above.
    local changes = ui.statPreview(state, kind).changes
    local ch = changes[1]
    for _, c in ipairs(changes) do if c[1] == S.row then ch = c end end   -- (the row it is named for)
    local room = w - 36
    local one = ch and fonts.small:getWidth(ch[1] .. "  " .. ch[2] .. " > " .. ch[3]) <= room
    -- (Two lines, the stat's name above, only where the text leaves room for
    -- them; else its values alone, on one: the owner, 2026-12-04, text
    -- collided here. drawCardShell starts a tall text at 146.)
    local lh = fonts.small:getHeight()
    local _, tl = fonts.body:getWrap(S.text .. ".", room)
    local bare = ch and not one and 146 + #tl * fonts.body:getHeight() > CARD_H - 20 - 2 * lh - 8
    local note = ch and ((one and ch[1]) or (bare and ch[2]) or (ch[1] .. "\n" .. ch[1]))
        or ((have > 0) and ("YOU HAVE " .. have .. ": ONE MORE") or "NEW")
    drawCardShell(x, y, w, "common", "STAT UPGRADE", MINT,
        function(cx, cy) drawItemIconPlain(state, S.art, cx, cy, 1) end, S.name, S.text .. ".", nil, note, nil)
    if not ch then
        footnote(x, y, w, note, (have > 0) and MINT or IVORY, 0.8)
        return
    end
    love.graphics.setFont(fonts.small)
    local vals = ch[2] .. " > " .. ch[3]
    local seg = { { tint(AMBER, 0.75) }, ch[2], { tint(IVORY, 0.6) }, " > ", { tint(MINT, 1) }, ch[3] }
    local ly = y + CARD_H - 20 - ((one or bare) and 1 or 2) * lh
    local vx = x + 18
    if bare then
        local k = math.min(1, room / fonts.small:getWidth(vals))     -- (narrowed to fit)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.print(seg, x + w / 2 - fonts.small:getWidth(vals) * k / 2, ly, 0, k, 1)
        return
    elseif one then
        love.graphics.setColor(tint(IVORY, 0.7))
        local lw = fonts.small:getWidth(ch[1] .. "  ")
        vx = x + w / 2 - (lw + fonts.small:getWidth(vals)) / 2
        love.graphics.print(ch[1] .. "  ", vx, ly)
        vx = vx + lw
    else
        love.graphics.setColor(tint(IVORY, 0.7))
        love.graphics.printf(ch[1], x + 18, ly, room, "center")
        ly = ly + lh
        local k = math.min(1, room / fonts.small:getWidth(vals))     -- (narrowed to fit, rarely: two lines)
        vx = x + w / 2 - fonts.small:getWidth(vals) * k / 2
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.print(seg, vx, ly, 0, k, 1)
        return
    end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(seg, vx, ly)
end

local function drawButtonFace(which, label, detail, enabled, detailColor, x)
    local focused = draftUI.focus == which
    -- Disabled differs in shape and colour (steel, no blood), not just dimming.
    local bw = buttonW()
    local by = draftUI.btnY
    ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), x, by, bw, BTN_H)
    love.graphics.setFont(fonts.hud)
    if focused and enabled then
        ui.heading(label, x, by + 7, bw, IVORY, AMBER, 2)
    else
        love.graphics.setColor(tint(IVORY, enabled and 1 or 0.6))
        love.graphics.printf(label, x, by + 7, bw, "center")
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(detailColor or AMBER, enabled and 1 or 0.85))
    love.graphics.printf(detail, x, by + 31, bw, "center")
end

local function drawButton(which, label, detail, enabled, detailColor)
    local x = buttonX(which) + shake(which)
    local focused = draftUI.focus == which
    local motion = not settings.reducedMotion
    -- Pressable buttons: the face rides above its shadow and presses flat
    -- onto it when used; disabled ones have no shadow.
    local pressed = (now() - draftUI.pressAt[which]) < 0.12
    local rot = motion and 0.012 * math.sin(now() * 1.6 + which * 2) or 0
    local sc = (motion and focused) and (1.03 + 0.02 * math.sin(now() * 5)) or 1
    local dy = pressed and 3 or 0
    local lift = (not enabled) and 0 or (pressed and 0.05 or (focused and 0.6 or 0.3))
    local bw = buttonW()
    ui.layer("button" .. which, x, draftUI.btnY, bw, BTN_H,
        function() drawButtonFace(which, label, detail, enabled, detailColor, x) end, nil, nil, nil,
        rot, sc, dy, lift)
    if focused then
        ui.lumenRim(x + bw / 2, draftUI.btnY + BTN_H / 2 + dy, bw * sc, BTN_H * sc, enabled and 1 or 0.45)
    end
end

local function drawDraft(state)
    syncDraftUI()
    if draftUI.focus == DRAFT_ROW and not draftUI.rowId then draftUI.rowId = rowStep(nil, 0) end   -- the spoils' row
    -- BANISH takes the card last in focus (by keys, stick or mouse).
    local nOffers = state.draft and #state.draft.offers or 0
    if type(draftUI.focus) == "number" and draftUI.focus < DRAFT_REROLL then draftUI.lastCard = draftUI.focus end
    draftUI.lastCard = math.max(1, math.min(nOffers, draftUI.lastCard or 1))
    draftUI.held = Traits.familyCounts(state)
    ui.backdrop("draft", 0.9)
    local d = state.draft
    local boss = d.kind == "boss"
    local molt = d.kind == "molt"
    local hx, hw = 0, VIEW_W                -- the header's span
    if d.kind == "stat" then
        hx, hw = ui.BODY_W, VIEW_W - ui.BODY_W
        local f = draftUI.focus
        local kind = (type(f) == "number" and f < DRAFT_REROLL) and d.offers[f] or nil
        ui.drawBodySide(state, kind and ui.statPreview(state, kind) or nil)
    elseif d.kind == "graft" then
        hx, hw = ui.BODY_W, VIEW_W - ui.BODY_W
        local f = draftUI.focus
        local id = (type(f) == "number" and f < DRAFT_REROLL) and d.offers[f] or nil
        ui.drawBodySide(state, nil, nil, nil, id)
    end

    if molt then
        -- The molt's banner: it swells in over its first half second.
        local k = settings.reducedMotion and 1 or math.min(1, (now() - (fx.moltAt or 0)) / 0.5)
        local s = 1 + 0.35 * (1 - k) ^ 2
        love.graphics.push()
        love.graphics.translate(VIEW_W / 2, 74)
        love.graphics.scale(s, s)
        love.graphics.setFont(fonts.big)
        ui.heading("THE MOLT", -VIEW_W / 2, -34, VIEW_W, MINT, AMBER, 4)
        love.graphics.pop()
    else
        love.graphics.setFont(fonts.mid)
        ui.heading("WAVE " .. state.wave .. " DEVOURED", hx, 52, hw, AMBER, CORAL, 4)
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    local sub = "THE BOSS'S SPOILS: A RARE OR EPIC ITEM"
    if molt then
        local next = Waves.SECTORS[Waves.sector(state.wave + 1)] or "deep"
        sub = "YOU GROW INTO THE " .. next:upper()   -- short: a focused card of four swells up beside it
    elseif (state.tierUp or 0) > 0 then
        sub = "THE DEEP DARK'S GIFT: EVERY CARD A TIER HIGHER"
    elseif d.kind == "graft" then
        sub = (state.graft and state.graft.path) and "ITS BODY BREAKS: GROW YOUR GRAFT ONE WAY"
            or "ITS BODY BREAKS: GRAFT ONE OF ITS PARTS"
    elseif d.kind == "stat" then
        local left = state.levelsBanked or 1
        sub = (left > 1) and string.format("YOU GREW: CHOOSE A STAT UPGRADE  (%d LEVELS TO SPEND)", left)
            or "YOU GREW: CHOOSE A STAT UPGRADE"
    elseif not boss then
        local left = state.levelsBanked or 1
        sub = (left > 1) and string.format("GROW: CHOOSE AN ITEM  (%d LEVELS TO SPEND)", left)
            or "GROW: CHOOSE AN ITEM"
    end
    -- (Clear of the focused card's rim, which rises over the cards' top: the owner,
    -- 2026-12-04, text collided here.)
    love.graphics.printf(sub, hx, 82, hw, "center")

    local t = now()
    -- The focused card is brought forward: bigger, higher, a deeper shadow
    -- and a rainbow rim; the others shrink back and darken. Size, position,
    -- shadow and light all mark it, so focus never rests on colour alone.
    -- It draws last, over its neighbours.
    local f = draftUI.focus
    local cardFocus = f <= #d.offers
    local order = {}
    for i = 1, #d.offers do
        if i ~= f then order[#order + 1] = i end
    end
    if cardFocus then order[#order + 1] = f end
    for _, i in ipairs(order) do
        local id = d.offers[i]
        -- Each card is dealt up from below a beat after the one before,
        -- leaning as it flies; then it sways. Taking focus gives it a
        -- pop: a squash and a wobble at two frequencies that die away.
        local back = ui.back((draftUI.age - (i - 1) * 0.07) / 0.32)
        local lift = draftUI.lift[i]
        local recede = (cardFocus and i ~= f) and (1 - lift) or 0
        draftUI.recede[i] = recede
        local offY = (1 - back) * 300 - 4 * lift + 8 * recede
        local pulse = draftUI.pulse[i]
        local e = (1 - pulse) / 3.5                    -- seconds since focus landed
        local sc = 1 + 0.08 * lift - 0.05 * recede + 0.07 * math.sin(50.8 * e) * pulse ^ 3
        local rot = 0.022 * math.sin(t * 1.1 + i * 2.1)
            + (1 - back) * 0.35 * (i - 2 + 0.5)
            + 0.06 * math.sin(40.8 * e) * pulse ^ 2 * ((i % 2 == 0) and 1 or -1)
        if settings.reducedMotion then
            offY, rot = 0, 0
            sc = (cardFocus and i == f) and 1.08 or ((recede > 0) and 0.95 or 1)
        end
        -- Its look: its variant's shader over the whole card, a tilt (toward
        -- the mouse in focus), its marks unshaded, darker as it recedes.
        local variant = d.variants and d.variants[i]
        local cx = cardX(i) + draftUI.cardW / 2
        local holes = {}
        local cardY, cardH = draftUI.cardY, draftUI.cardH
        if variant then holes[#holes + 1] = ui.variantMarkRect(variant, cx, ui.variantMarkY(cardY, cardH)) end
        local tx, ty = ui.cardTilt("card" .. i, cx, cardY + cardH / 2 + offY, draftUI.cardW, cardH,
            cardFocus and i == f, i * 2.1)
        ui.layer("card" .. i, cardX(i), cardY, draftUI.cardW, cardH,
            (d.kind == "stat") and ui.drawStatCard or drawItemCard, state, i, id,
            rot, sc, offY, 0.25 + lift, nil,
            { variant = variant, tx = tx, ty = ty, holes = holes, dim = 0.3 * recede })
        if cardFocus and i == f then
            ui.rainbowRim(cardX(i) + draftUI.cardW / 2, cardY + cardH / 2 + offY, draftUI.cardW, cardH, rot, sc,
                settings.reducedMotion and 1 or lift)
        end
    end

    local rr = state.rerolls or 0
    if d.kind == "graft" then
        drawButton(DRAFT_REROLL, "REROLL", "NOT FOR GRAFTS", false, IVORY)
    else
        drawButton(DRAFT_REROLL, "REROLL", "PICK REROLLS: " .. rr, rr > 0, rr > 0 and AMBER or CORAL)
    end
    local bn = state.banishes or 0
    if not Game.opened(state, "banish") then            -- (not open yet: no button)
    elseif d.kind == "stat" or d.kind == "graft" then
        drawButton(DRAFT_BANISH, "BANISH", (d.kind == "graft") and "NOT FOR GRAFTS" or "NOT FOR STATS", false, IVORY)
    else
        drawButton(DRAFT_BANISH, "BANISH", bn .. " LEFT THIS RUN", bn > 0, bn > 0 and CORAL or IVORY)
    end
    -- Skip: a missing layer mended.
    local reward = game:skipReward()
    local skipDetail = (reward == "chitin") and "+1 CHITIN LAYER" or "NOTHING"
    drawButton(DRAFT_SKIP, "SKIP", skipDetail, true, (reward == "chitin") and MINT or IVORY)

    -- The held items: the upgrade row. In focus, the item's next tier shows
    -- above it; out of focus, how to get there. (Not on a stat pick: its
    -- body's side shows them.)
    local rowFocus = draftUI.focus == DRAFT_ROW and draftUI.rowId
    love.graphics.setFont(fonts.small)
    if d.kind == "stat" or d.kind == "graft" then
        -- (nothing here: the body's side shows what is grown)
    elseif rowFocus then
        local id = draftUI.rowId
        local next = Pool.tier(state, id) + 1
        love.graphics.setColor(tint(AMBER, 1))
        love.graphics.printf("UPGRADE " .. Pool.def(id).name:upper() .. " TO " .. ROMAN[next] .. " INSTEAD",
            0, 544, VIEW_W, "center")
        love.graphics.setFont(fonts.body)
        love.graphics.setColor(tint(IVORY, 0.9))
        love.graphics.printf(Pool.text(id, state.creatureId, next), 60, 566, VIEW_W - 120, "center")
    else
        local d = state.draft
        local fv = d and d.variants and type(draftUI.focus) == "number" and d.variants[draftUI.focus]
        local lineY = draftUI.btnY + BTN_H + 6             -- (under the buttons)
        if fv then
            local c = fx.VARIANT_COLOR[fv]
            if fv == "negative" then c = IVORY end
            love.graphics.setColor(c[1], c[2], c[3], 1)
            love.graphics.printf(fx.variantText(fv):upper(), 40, lineY, VIEW_W - 80, "center")
        elseif draftUI.focus == DRAFT_BANISH and d and d.kind ~= "stat" and d.offers[draftUI.lastCard or 1] then
            love.graphics.setColor(tint(CORAL, 1))
            love.graphics.printf("BANISH " .. Pool.def(d.offers[draftUI.lastCard or 1]).name:upper()
                .. ": GONE FOR THE REST OF THE RUN, A NEW CARD IN ITS PLACE", 40, lineY, VIEW_W - 80, "center")
        else
            love.graphics.setColor(tint(IVORY, 0.6))
            local hint = game:canDraftUpgrade() and "YOUR ITEMS  (DOWN OR U: UPGRADE ONE INSTEAD)" or "YOUR ITEMS"
            love.graphics.printf(hint, 0, lineY, VIEW_W, "center")
        end
    end
    if d.kind ~= "stat" and d.kind ~= "graft" then drawIconRow(state, ROW_Y, VIEW_W - 120, ui.heldItems(state), rowFocus or nil) end

    -- What can be inspected here (inspect.lua): the cards, the buttons, the
    -- items grown. A pad's inspect (Y / Triangle) shows the focused one's.
    for i, id in ipairs(d.offers or {}) do
        local tier, v = (d.tiers and d.tiers[i]) or 1, d.variants and d.variants[i]
        ui.inspectable("card" .. i, cardX(i), draftUI.cardY, draftUI.cardW, draftUI.cardH, function()
            if d.kind == "stat" then return Inspect.stat(id, require("statbuffs").count(state, id), true, state) end
            return Inspect.card(state, id, tier, v)
        end)
    end
    ui.inspectable("skip", buttonX(DRAFT_SKIP), draftUI.btnY, buttonW(), BTN_H, function()
        return { title = "SKIP", color = IVORY, sub = "PASS ON THIS PICK",
            lines = { { text = (game:skipReward() == "chitin") and "Mends a missing chitin layer." or "Nothing else.", color = IVORY } } }
    end)
    local held = (d.kind ~= "stat" and d.kind ~= "graft") and ui.heldItems(state) or {}
    if #held > 0 then
        local step = math.min(76, (VIEW_W - 120) / #held)
        local hx0 = VIEW_W / 2 - step * (#held - 1) / 2
        for i, id in ipairs(held) do
            local tier, v = Pool.tier(state, id), state.variants and state.variants[id]
            ui.inspectable("row:" .. id, hx0 + (i - 1) * step - step / 2 + 4, ROW_Y - 30, step - 8, 74,
                function() return Inspect.card(state, id, tier, v) end)
        end
    end
    if ui.insp.padOn then
        local f = draftUI.focus
        ui.insp.padKey = (type(f) == "number" and f < DRAFT_REROLL and ("card" .. f))
            or (f == DRAFT_SKIP and "skip") or (f == DRAFT_ROW and draftUI.rowId and ("row:" .. draftUI.rowId)) or nil
    end
end

-- The mouse on the draft (2026-11-29; the menus already took it): hovering
-- a card, a button or a held item focuses it, as the arrows do; a click takes
-- it, held back for DRAFT_LOCK like the keys. ui.draftHit mirrors the layout
-- of drawDraft and drawIconRow, unscaled (a focused card's swell is small).
function ui.draftHit(mx, my)
    local d = game and game.draft
    if not d then return nil end
    syncDraftUI()
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i = 1, #d.offers do
        local x = cardX(i)
        if vx >= x and vx <= x + draftUI.cardW and vy >= draftUI.cardY and vy <= draftUI.cardY + draftUI.cardH then return i end
    end
    for _, which in ipairs(draftButtons()) do
        local x = buttonX(which)
        if vx >= x and vx <= x + buttonW() and vy >= draftUI.btnY and vy <= draftUI.btnY + BTN_H then return which end
    end
    local ids = ui.heldItems(game)
    if #ids > 0 and vy >= ROW_Y - 30 and vy <= ROW_Y + 44 then
        local step = math.min(76, (VIEW_W - 120) / #ids)
        local x0 = VIEW_W / 2 - step * (#ids - 1) / 2
        for i, id in ipairs(ids) do
            if math.abs(vx - (x0 + (i - 1) * step)) <= step / 2 then
                -- Only an item below III can be upgraded.
                if game:canDraftUpgrade() and Pool.tier(game, id) < Pool.MAX_TIER then return DRAFT_ROW, id end
                return nil
            end
        end
    end
    return nil
end

function ui.draftHover(which, id)
    local changed = draftUI.focus ~= which or (which == DRAFT_ROW and draftUI.rowId ~= id)
    draftUI.focus = which
    if which == DRAFT_ROW then draftUI.rowId = id end
    if changed then
        draftUI.pulse[which] = 1
        Sound.play("hit", 1.6)
    end
end

function ui.draftClick(which, id)
    ui.draftHover(which, id)
    draftActivate(which)
end

-- ---------------------------------------------------------------------------
-- The body and the shop (the UI overhaul, phases B and C; the owner's vision,
-- 2026-11-30: "on the left side is a big picture of the player's creature
-- along with the card slots around where the body part attaches to ... On
-- the right side is the shop with the selections. I want to be able to pick
-- up and move around the cards for the body parts. The fish body UI should
-- also have current stats displayed somewhere.")
--   Left: the creature, big, swimming up in place (bubbles stream past it);
--   each part's slot beside it, with a line to where the part attaches (the
--   art's sockets: maw, gills, fins ...); its stats under it, the family
--   ranks along the foot.
--   Right: the purse; the offers, each with its price; a panel saying what
--   the card in focus (or under the mouse) does, with buttons for it; the
--   tray, SELL, REROLL and BANISH; and the next wave's two tides: choosing
--   one leaves (the owner put the tide choice here, 2026-11-30).
--   Cards are picked up and moved: drag them with the mouse, or take the
--   card in focus with Enter (A), carry it with the arrows (D-pad) to a place
--   it can go and put it down with Enter (A); Esc (B) puts it back. An offer
--   goes onto its part (bought; a full part's card goes to the tray or is
--   sold) or into the tray (bought, kept for later); a grown card to the tray
--   or SELL; a tray card back onto its part or to SELL. U (pad X) upgrades
--   the grown card in focus; X or a right-click sells it.
--   When the shop opens the creature swims up out of the water into the
--   view, growing; leaving, it swims back down to its place at its own size,
--   and the wave begins (the owner, 2026-11-30).
-- (Its parts live in one table, SH: main.lua is at Lua's 200-local limit.)
-- ---------------------------------------------------------------------------
local SH = {}
SH.Body = require("body")
-- Text on the shop's cards and panel goes through text.lua: LOVE's own calls
-- unless a shaped language is on (localisation L1).
SH.Text = require("text")
-- The shop is laid out on a 960-wide stage, centred in the 16:9 view (the
-- 1280 x 720 rebuild): SH.OX its left edge, SH.VR its right.
-- (The full 16:9 view, the owner 2026-12-01: "The shop is still sized for
-- the smaller 4:3 ratio". The body's side keeps its 478 px at the left; the
-- shop's side takes the rest: the offers in two rows of three, beside them
-- the pane, the tray and the buttons, the tides along the bottom.)
SH.OX = 20
SH.VR = VIEW_W - 14
SH.PANEL_X = 478 + SH.OX                                  -- the shop's side starts here
ui.BODY_W = SH.PANEL_X                                    -- (the stat pick lays out beside it too)
SH.LEFT = { "MAW", "GILLS", "SPINE", "BELLY", "HIDE" }    -- the slots down the creature's left
SH.RIGHT = { "CREST", "EYES", "FINS", "HEART" }            -- and down its right
-- Where each part attaches: a socket of the creature's art (assets/sprites/
-- manifest.lua), or the point between two.
SH.SOCKET = { MAW = { "maw" }, GILLS = { "gill_l" }, SPINE = { "spine_l" }, BELLY = { "core" }, HIDE = { "tail" },
    CREST = { "crest" }, EYES = { "maw", "gill_r" }, FINS = { "fin_r" }, HEART = { "core", "crest" } }
SH.SLOT_W, SH.SLOT_H, SH.SLOT_Y, SH.SLOT_PITCH = 104, 92, 80, 100
SH.NAME_STRIP = 16                                        -- a part's name, over its cards
SH.CX, SH.CY = 239 + SH.OX, 262                           -- the creature's place on the left
-- (The owner, 2026-12-02: "re-evaluate how the shop is sized for cards and
-- the layout of information"; their pick, "tidy and enlarge": the offers
-- grew from 106 x 132, the pane narrowed to give them room; the stats moved
-- off the creature into two columns under it; the families became seven
-- badges along the bottom, each showing its rules in the pane on focus.)
SH.OFFER_Y, SH.OFFER_W, SH.OFFER_H, SH.TAG_H = 72, 124, 156, 24
SH.GRID_X, SH.GRID_GAP, SH.ROW_PITCH = SH.PANEL_X + 18, 14, 194   -- the offers' grid: three to a row
SH.STATS_X, SH.STATS_Y = 130 + SH.OX, 480                 -- the stats: under the HEART slot, 7 rows at most
SH.FAM_Y, SH.FAM_H = 650, 30                              -- the family badges: one row along the bottom
SH.PANE_X = SH.GRID_X + 3 * SH.OFFER_W + 2 * SH.GRID_GAP + 26
SH.PANE_Y, SH.PANE_W, SH.PANE_H = 72, SH.VR - SH.PANE_X, 250
SH.ROW_Y, SH.ROW_H = 328, 94                              -- the tray and SELL, under the pane
SH.TRAY_W = 99                                            -- a tray card: wide and tall enough for any name
SH.BTN_Y, SH.BTN_H = 428, 38                              -- REROLL and BANISH, under them
SH.TIDE_Y, SH.TIDE_H = 560, 104
SH.TIDE_HEAD = 28                                         -- (the waters' heading, above a focused card's rim)
-- A first-time tip's place (ui.drawTip): x, y, width, scale, and whether it
-- stacks its title over its text. In play, under the HUD at the top right;
-- in the shop, the band between the offers (and REROLL and BANISH) and the
-- waters; on a draft, under its buttons.
function ui.tipPlace(g)
    if g.mode == "playing" then
        local S, w = settings.hudScale, ui.TIP_W
        local x, y = VIEW_W - 16 - w * S, math.floor(HUD_H * S) + 14
        -- A boss's or a champion's bar under the HUD (fx.drawBossBar,
        -- fx.drawChampionBar; the wider, 420): a big HUD's tip reaches it, so
        -- it sits below the bar and its OPEN line instead (2026-12-05).
        local e = g.championAt
        local bar = g.boss or (e and not e.dead and e.state ~= "queued")
        if bar and x < (VIEW_W + 420) / 2 + 12 then y = math.floor(HUD_H * S) + 70 end
        -- The wave (or a status) dropped to the row under the HUD's right
        -- end, where the tip sits: below that row (drawHUD).
        if ui.hudSubRight then y = math.max(y, math.floor((HUD_H + 30) * S) + 8) end
        return x, y, w, S, true
    elseif g.mode == "shop" then
        -- (A panel grown into this band, or a column beside it: the tip keeps
        -- to the other side.)
        local y = SH.BTN_Y + SH.BTN_H + 8
        if (SH.ui.sideBottom or 0) > y then return SH.PANE_X, y, SH.PANE_W, 1, false end
        local right = ((SH.ui.paneBottom or 0) > y) and (SH.PANE_X - 8) or SH.VR
        return SH.GRID_X, y, right - SH.GRID_X, 1, false
    elseif g.mode == "descent" then                          -- (under the three cards)
        return 120, ui.DESCENT_Y + ui.descentH() / 2 + 36, VIEW_W - 240, 1, false
    end
    return ui.DRAFT_TIP_X, ui.DRAFT_TIP_Y, VIEW_W - 16 - ui.DRAFT_TIP_X, 1, false
end
SH.TIDE_W = math.floor((SH.VR - SH.GRID_X - 16) / 2)
SH.IN_TIME, SH.OUT_TIME = 0.6, 0.65
SH.ui = { shop = nil, inT0 = nil, out = nil, focus = nil, held = nil, press = nil, drag = nil, fly = nil,
    denied = nil, deniedAt = 0, navX = 0, navY = 0, navTimer = 0, lastOffer = 1, buttons = {} }

-- The cards on each part: what grows there (a negative card beside the
-- part's own; Twin Maws, which has no part, with the Maw).
function SH.partCards(state)
    local by = {}
    for _, slot in ipairs(SH.Body.ORDER) do by[slot] = {} end
    for _, id in ipairs(ui.heldItems(state)) do
        local slot = SH.Body.slot(id) or "MAW"
        by[slot] = by[slot] or {}
        table.insert(by[slot], id)
    end
    return by
end

function SH.slotRect(slot)
    for k, s in ipairs(SH.LEFT) do
        if s == slot then return 14 + SH.OX, SH.SLOT_Y + (k - 1) * SH.SLOT_PITCH, SH.SLOT_W, SH.SLOT_H, -1 end
    end
    for k, s in ipairs(SH.RIGHT) do
        if s == slot then return SH.PANEL_X - 14 - SH.SLOT_W, SH.SLOT_Y + (k - 1) * SH.SLOT_PITCH, SH.SLOT_W, SH.SLOT_H, 1 end
    end
end

-- The offers' grid: two rows of three, full-size cards (the owner,
-- 2026-12-01: "I want the cards to be presented in two rows of three"); a
-- seventh (the Third Eye) makes rows of four, a little narrower, and nearer
-- the body and the pane so their names keep their full size.
function SH.offerCols(n) return (n > 6) and 4 or 3 end
SH.SEVEN_X, SH.SEVEN_GAP = SH.GRID_X - 8, 8
function SH.offerW(n)
    if n <= 6 then return SH.OFFER_W end
    return math.floor((SH.PANE_X - 12 - SH.SEVEN_X - 3 * SH.SEVEN_GAP) / 4)
end
function SH.offerX(i, n)
    local x, gap = SH.GRID_X, SH.GRID_GAP
    if n > 6 then x, gap = SH.SEVEN_X, SH.SEVEN_GAP end
    return x + ((i - 1) % SH.offerCols(n)) * (SH.offerW(n) + gap)
end
-- A boss's spoils stand lower, their rows further apart: a keystone's crown
-- rises above its card, into the line under the heading and the price above.
SH.SPOILS_DROP, SH.SPOILS_PITCH = 38, 24
function SH.offerY(i, n, spoils)
    local row = math.floor((i - 1) / SH.offerCols(n))
    return SH.OFFER_Y + row * SH.ROW_PITCH + (spoils and (SH.SPOILS_DROP + row * SH.SPOILS_PITCH) or 0)
end

-- Every place in the screen: { key, kind, x, y, w, h, ... }. Kinds: offer,
-- body (a grown card), slot (a part with no card), tray, sell, btn, tide.
-- The body's side: each part's slot, the cards grown on it and its free
-- places, added to E.
-- A part with more than it can show (the owner, 2026-12-03: "the card slots
-- when there are more than four of them ... gets compressed too much"; their
-- picks): an Abyssal card (it takes no place) is a badge in the part's name
-- strip; a fused pair (one place) is one card, its second stacked behind it
-- (its edge a band in its family's colour below it, in the gap before the
-- next part; its face in the pane when in focus); and past two (cards and a free
-- place), they fan like a hand at a two-place card's width: the one in focus
-- (focus: the shop's; else the last card) whole, those before it showing
-- their left edge (the gems), those after it their right (the tier). x, w:
-- where it takes a press (never overlapping); dx, dw: where it is drawn; z:
-- the drawing order.
SH.BADGE = 14                                             -- an Abyssal badge, px
SH.SHUFFLE = 0.30                                         -- s: a fanned part's shuffle (SH.drawBody)
SH.SHUFFLE_SWAP = 0.45                                    -- of it: when the stack takes its new order
SH.SHUFFLE_RISE = 0.55                                    -- of a card's height: how far the new front is pulled up
function SH.partItems(state, slot, list)
    local fused = state.fusions and state.fusions[slot]
    local here = {}
    for _, id in ipairs(list) do here[id] = true end
    local pair = fused and here[fused.a] and here[fused.b]
    local items, badges = {}, {}
    for _, id in ipairs(list) do
        if state.variants and state.variants[id] == "negative" then badges[#badges + 1] = id
        elseif pair and id == fused.a then items[#items + 1] = { id = id, fused = fused }   -- (one combined card)
        elseif not (pair and id == fused.b) then items[#items + 1] = { id = id } end
    end
    return items, badges, pair and 1 or 0
end

function SH.bodyLayout(state, E, focus)
    local parts = SH.partCards(state)
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, h = SH.slotRect(slot)
        if x then
            local items, badges, paired = SH.partItems(state, slot, parts[slot] or {})
            local top = SH.NAME_STRIP
            for k, id in ipairs(badges) do                  -- (in the name strip, from its right)
                E[#E + 1] = { key = "card:" .. id, kind = "body", id = id, slot = slot, badge = true,
                    x = x + w - 2 - k * (SH.BADGE + 2), y = y + 1, w = SH.BADGE, h = SH.BADGE }
            end
            if #items == 0 then
                E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = x, y = y, w = w, h = h }
            else
                -- Its places (two a part; Twin Maws more; a fused pair one).
                local places = #items
                if SH.Body.isOpen(state, slot) then
                    places = math.max(places, SH.Body.capacity(state, slot) - paired)
                end
                local free = places - #items
                local n = #items + ((free > 0) and 1 or 0)
                local cy, ch = y + top, h - top
                local function add(it, ex, ew, dx, dw, z, side)
                    if it.back then                         -- (first: its band, below the front card, takes a press there)
                        E[#E + 1] = { key = "card:" .. it.back, kind = "body", id = it.back, slot = slot, back = true,
                            x = ex, y = cy + ch - 2, w = ew, h = 8, z = z - 0.5 }
                    end
                    E[#E + 1] = { key = "card:" .. it.id, kind = "body", id = it.id, slot = slot, side = side,
                        x = ex, y = cy, w = ew, h = ch, dx = dx, dw = dw, z = z,
                        stacked = (it.back or it.fused) and true or nil, fused = it.fused }
                end
                if n <= 2 then                              -- (room for all: as ever)
                    local cw = w / places
                    for k, it in ipairs(items) do add(it, x + (k - 1) * cw, cw, x + (k - 1) * cw, cw, k) end
                    if free > 0 then
                        E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = x + #items * cw, y = cy,
                            w = free * cw, h = ch, free = true }
                    end
                else
                    local cw = w / 2
                    local s = (w - cw) / (n - 1)
                    local front = #items
                    for k, it in ipairs(items) do
                        if focus and (focus == "card:" .. it.id or (it.back and focus == "card:" .. it.back)) then front = k end
                    end
                    if free > 0 and focus == "slot:" .. slot then front = n end
                    local xk = x
                    for k = 1, n do
                        local side = (k < front) and "left" or ((k > front) and "right" or "front")
                        local wk = (side == "front") and cw or s
                        local dx = (side == "right") and (xk + s - cw) or xk
                        local z = (side == "left") and k or ((side == "right") and (100 + n - k) or 1000)
                        if k <= #items then
                            add(items[k], xk, wk, dx, cw, z, side)
                        else
                            E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = xk, y = cy, w = wk, h = ch,
                                free = true, side = side }
                        end
                        xk = xk + wk
                    end
                end
            end
        end
    end
    return E
end

function SH.famLabel(fam) return ((Families.NAME[fam] or fam):upper()):sub(1, 3) end
-- Where a badge's name and count go, in a badge w wide: the name's x, the
-- count's x (against the right edge), and the name's narrowing when the
-- count is too wide to leave SH.FAM_GAP between them.
SH.FAM_PAD, SH.FAM_GAP = 3, 3                              -- (a glyph already trails 3 px)
function SH.famBadgeText(w, nameW, countW)
    local nx, cx = SH.FAM_PAD, w - SH.FAM_PAD - countW
    return nx, cx, math.min(1, (cx - SH.FAM_GAP - nx) / math.max(1, nameW))
end

-- Every family as a badge, grown or not (all seven, so the row never
-- overflows and an empty family's rules can still be read), in one row of
-- short names (the owner's selected layout: "VEN2 ACI3 ..."; the pane names
-- it in full). One row leaves the stats room for seven rows.
function SH.famBadges(state)
    local counts = Traits.familyCounts(state)
    local out, gap = {}, 4
    local per = #Families.ORDER
    local x0, x1 = 14 + SH.OX, SH.PANEL_X - 14
    local w = math.floor((x1 - x0 - (per - 1) * gap) / per)
    -- (Up by what a larger HUD adds to the foot, its pips clear of it.)
    local y = SH.FAM_Y - math.ceil(FOOT_H * (settings.hudScale - 1))
    for k, fam in ipairs(Families.ORDER) do
        out[#out + 1] = { key = "fam:" .. fam, kind = "rank", fam = fam, n = counts[fam] or 0,
            x = x0 + (k - 1) * (w + gap), y = y, w = w, h = SH.FAM_H }
    end
    return out
end

function SH.layout(state)
    local s, E = state.shop, {}
    local n = #s.offers
    for i = 1, n do
        E[#E + 1] = { key = "offer" .. i, kind = "offer", i = i, x = SH.offerX(i, n), y = SH.offerY(i, n, s.spoils),
            w = SH.offerW(n), h = SH.OFFER_H }
    end
    SH.bodyLayout(state, E, SH.ui.focus)
    E[#E + 1] = SH.statsPlace(state)                         -- (the stats: focus shows them all)
    for _, b in ipairs(SH.famBadges(state)) do E[#E + 1] = b end   -- (the family badges: focus shows their rules)
    local pitch = SH.TRAY_W + 8
    for t = 1, Game.Shop.traySize(state) do                    -- (none before the tray is open)
        E[#E + 1] = { key = "tray" .. t, kind = "tray", n = t, x = SH.PANE_X + (t - 1) * pitch, y = SH.ROW_Y,
            w = SH.TRAY_W, h = SH.ROW_H }
    end
    local sx = SH.PANE_X + Game.Shop.TRAY * pitch
    E[#E + 1] = { key = "sell", kind = "sell", x = sx, y = SH.ROW_Y, w = SH.VR - sx, h = SH.ROW_H }
    if (state.levelsBanked or 0) > 0 and not s.spoils then      -- (the Den: the levels' picks, when you like)
        E[#E + 1] = { key = "grow", kind = "grow", x = SH.CX - 70, y = 80, w = 140, h = 28 }
    end
    local bw = math.floor((SH.PANE_W - 10) / 2)
    E[#E + 1] = { key = "reroll", kind = "btn", x = SH.PANE_X, y = SH.BTN_Y, w = bw, h = SH.BTN_H }
    if Game.opened(state, "banish") then
        E[#E + 1] = { key = "banish", kind = "btn", x = SH.PANE_X + bw + 10, y = SH.BTN_Y, w = bw, h = SH.BTN_H }
    end
    for i = 1, #(s.tides or {}) do
        E[#E + 1] = { key = "tide" .. i, kind = "tide", i = i, x = SH.GRID_X + (i - 1) * (SH.TIDE_W + 16), y = SH.TIDE_Y,
            w = SH.TIDE_W, h = SH.TIDE_H }
    end
    if s.spoils then                                      -- (a boss's spoils: on, in the tides' place)
        E[#E + 1] = { key = "onward", kind = "onward", x = SH.GRID_X + math.floor((SH.TIDE_W + 16) / 2), y = SH.TIDE_Y,
            w = SH.TIDE_W, h = SH.TIDE_H }
    end
    return E
end

-- The creature's stat rows now: all of them, those the shop's window shows
-- (inspect.lua statRows: what matters to it, and what has changed) and the
-- rest. Its start, which changes are measured from, is kept for the run.
function SH.shownStats(state)
    local c = SH.ui.bare
    if not c or c.run ~= state.run or c.creature ~= state.creatureId then
        c = { run = state.run, creature = state.creatureId, rows = SH.stats(Game.bareState(state)) }
        SH.ui.bare = c
    end
    local all = SH.stats(state)
    local shown, rest = Inspect.statRows(all, c.rows)
    return all, shown, rest
end

-- Where the shop's stats stand, in two columns: the rows shown and, with
-- some left out, a last cell saying how many.
function SH.statsPlace(state)
    local _, shown, rest = SH.shownStats(state)
    local half = math.ceil((#shown + ((#rest > 0) and 1 or 0)) / 2)
    return { key = "stats", kind = "stats", x = SH.STATS_X - 8, y = SH.STATS_Y - 6,
        w = SH.PANEL_X - 14 - SH.STATS_X + 16, h = half * (fonts.small:getHeight() + 2) + 10 }
end

function SH.find(E, key)
    for _, e in ipairs(E) do if e.key == key then return e end end
end

-- Where a card put down on e lands: its part, a tray space, or SELL.
function SH.dropKey(e)
    if not e then return nil end
    if e.kind == "body" or e.kind == "slot" then return "slot:" .. e.slot end
    if e.kind == "tray" then return "tray" .. e.n end
    if e.kind == "sell" then return "sell" end
    return nil
end

-- A card picked up from e: { from, i / id / n, key }; nil when e holds none.
function SH.pickup(state, e)
    if not e then return nil end
    if e.kind == "offer" and state.shop.offers[e.i] then return { from = "offer", i = e.i, key = e.key } end
    if e.kind == "body" then return { from = "body", id = e.id, key = e.key } end
    if e.kind == "tray" and state.tray and state.tray[e.n] then return { from = "tray", n = e.n, key = e.key } end
    return nil
end

-- Whether held thing h is still where it was picked up from.
function SH.stillThere(state, h)
    if h.from == "offer" then return state.shop ~= nil and state.shop.offers[h.i] ~= nil end
    if h.from == "body" then return Pool.tier(state, h.id) > 0 end
    return state.tray ~= nil and state.tray[h.n] ~= nil
end

-- The card a held thing is: id, tier, variant.
function SH.heldCard(state, h)
    if h.from == "offer" then
        local s = state.shop
        return s.offers[h.i], s.tiers[h.i] or 1, s.variants[h.i]
    elseif h.from == "body" then
        return h.id, Pool.tier(state, h.id), state.variants and state.variants[h.id]
    end
    local rec = state.tray[h.n]
    return rec.id, rec.tier or 1, rec.variant
end

-- Where a held card can go: { [dropKey] = true }.
function SH.targets(state, h)
    local T = {}
    local function freeTray()
        for t = #(state.tray or {}) + 1, Game.Shop.traySize(state) do T["tray" .. t] = true end
    end
    local id = SH.heldCard(state, h)
    local part = SH.Body.slot(id)
    local open = SH.Body.isOpen(state, part)
    if h.from == "offer" then
        if open then T["slot:" .. (part or "MAW")] = true end
        freeTray()
    elseif h.from == "body" then
        if not require("fuse").ofCard(state, h.id) then freeTray() end   -- (a fused card stays whole)
        T.sell = true
    else
        if open then T["slot:" .. (part or "MAW")] = true end
        T.sell = true
    end
    return T
end

-- Put held card h down at drop key dk. Returns true when something happened.
function SH.place(h, dk)
    local state = game
    local id, tier = SH.heldCard(state, h)
    local name = Pool.def(id).name:upper()
    local ok, a, b, c
    if h.from == "offer" and dk:sub(1, 5) == "slot:" then
        ok, a, b, c = state:shopBuy(h.i)
        if ok then
            local text = name .. " " .. ROMAN[Pool.tier(state, id)]
            if b == "tray" then text = text .. "; " .. Pool.def(c).name:upper() .. " TO THE TRAY"
            elseif b == "sold" then text = text .. "; " .. Pool.def(c).name:upper() .. " SOLD" end
            toast = { text = text, color = MINT, t0 = now() }
            Sound.play("shieldup")
        end
    elseif h.from == "offer" and dk:sub(1, 4) == "tray" then
        ok = state:shopBuyToTray(h.i)
        if ok then toast = { text = name .. " INTO THE TRAY", color = MINT, t0 = now() }; Sound.play("pickup") end
    elseif h.from == "body" and dk:sub(1, 4) == "tray" then
        if require("fuse").ofCard(state, h.id) then
            toast = { text = "A FUSED CARD STAYS WHOLE: SELL IT, OR KEEP IT", color = CORAL, t0 = now() }
            return false
        end
        ok = state:shopToTray(h.id)
        if ok then toast = { text = name .. " TO THE TRAY", color = IVORY, t0 = now() }; Sound.play("pickup", 0.8) end
    elseif h.from == "tray" and dk:sub(1, 5) == "slot:" then
        ok, a = state:shopFromTray(h.n)
        if ok then
            toast = { text = name .. " GROWN BACK" .. (a and ("; " .. Pool.def(a).name:upper() .. " TO THE TRAY") or ""),
                color = MINT, t0 = now() }
            Sound.play("shieldup")
        end
    elseif dk == "sell" then
        local f = h.from == "body" and require("fuse").ofCard(state, h.id)   -- (a fused card sells whole)
        if f then name = require("fuse").DUOS[f.duo].name:upper() .. " (" .. Pool.def(f.a).name:upper() .. " + "
            .. Pool.def(f.b).name:upper() .. ")" end
        if h.from == "body" then ok, a = state:shopSell(h.id) else ok, a = state:shopSell(nil, h.n) end
        if ok then
            toast = { text = "SOLD " .. name .. "  +" .. a .. " MEAT", color = AMBER, t0 = now() }
            Sound.play("pickup", 0.8)
        end
    end
    if not ok then return false end
    -- The purchase beat (the polish plan A3): a card grown into a slot
    -- springs the slot, the creature shivers, and its socket flashes.
    if dk:sub(1, 5) == "slot:" then
        SH.poke(dk, 1.4)
        SH.ui.beat = { slot = dk:sub(6), t0 = now() }
    end
    ui.spin = 1.0
    return true
end

function SH.deny(key)
    SH.ui.denied, SH.ui.deniedAt = key, now()
    Sound.play("hit")
end
function SH.shake(key)
    if SH.ui.denied ~= key then return 0 end
    local k = now() - SH.ui.deniedAt
    if k > 0.3 then return 0 end
    return math.floor(math.sin(k * 60) * 6 * (1 - k / 0.3) + 0.5)
end

-- One spring for every shop thing (the visual polish plan A1; the owner's
-- pick, "the shop comes alive"): a poke squashes it and lets it ring out
-- over about 0.45 s. Hovering, a click, a buy, a sale, a reroll's deal, a
-- purse step and a changed stat poke what they touch; SH.squash is the
-- scale to draw it at now. Held still with reduced motion.
SH.pokes = {}
function SH.poke(key, strength, delay)
    SH.pokes[key] = { t0 = now() + (delay or 0), k = strength or 1 }
end
function SH.squash(key)
    local p = SH.pokes[key]
    if not p or settings.reducedMotion then return 1 end
    local t = now() - p.t0
    if t < 0 then return 1 - 0.05 * p.k end                 -- (a dealt card waiting its turn, tucked in)
    if t > 0.45 then SH.pokes[key] = nil; return 1 end
    return 1 - 0.07 * p.k * (settings.motion or 1) * math.exp(-t * 8) * math.cos(t * 26)
end
-- fn drawn at key's spring, about (cx, cy).
function SH.sprung(key, cx, cy, fn)
    local s = SH.squash(key)
    if s == 1 then return fn() end
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.scale(s, s)
    love.graphics.translate(-cx, -cy)
    fn()
    love.graphics.pop()
end

-- How far the view is open: 0 in the water, 1 in the shop (the swim in and
-- out; none with reduced motion).
function SH.openness()
    local u = SH.ui
    if u.out then
        if settings.reducedMotion then return 0 end
        return 1 - math.min(1, (now() - u.out.t0) / SH.OUT_TIME)
    end
    if settings.reducedMotion or not u.inT0 then return 1 end
    return math.min(1, (now() - u.inT0) / SH.IN_TIME)
end
function SH.busy() return SH.ui.out ~= nil or SH.openness() < 0.85 end

-- A new shop: the creature swims up into view, and the focus goes to the
-- first offer.
function SH.sync()
    local s = game and game.shop
    if s ~= SH.ui.shop then
        SH.ui.shop = s
        if s then
            SH.ui.inT0, SH.ui.out, SH.ui.held, SH.ui.drag, SH.ui.press, SH.ui.fly = now(), nil, nil, nil, nil, nil
            SH.ui.focus = (#s.offers > 0) and "offer1" or (s.spoils and "onward" or "tide1")
            SH.ui.lastOffer = 1
        end
    end
    if not s then return end
    -- Levels taken on the way out (the Den): now the leave they waited for.
    if game.shopLeaveNext and game.mode == "shop" and not SH.ui.out then
        local i = game.shopLeaveNext
        game.shopLeaveNext = nil
        if i ~= true then SH.leave(i) end
    end
    local E = SH.layout(game)
    if not SH.find(E, SH.ui.focus) then
        -- What was in focus went (bought, sold): its neighbour, or the first offer.
        local f = SH.ui.focus or ""
        local i = tonumber(f:match("^offer(%d+)$") or "")
        if i and #s.offers > 0 then SH.ui.focus = "offer" .. math.min(i, #s.offers)
        else
            local slot = f:match("^card:") and SH.Body.slot(f:sub(6)) or f:match("^slot:(.+)$")
            if slot and SH.find(E, "slot:" .. slot) then SH.ui.focus = "slot:" .. slot
            elseif #s.offers > 0 then SH.ui.focus = "offer1"
            else SH.ui.focus = s.spoils and "onward" or "tide1" end
        end
    end
    if SH.ui.held and not (SH.find(E, SH.ui.held.key) and SH.stillThere(game, SH.ui.held)) then SH.ui.held = nil end
    -- (a card dragged by the mouse can go too: a key sells it mid-drag; the
    -- UI walk, 2026-12-02, crashed the shop's drawing on it)
    if SH.ui.drag and SH.ui.drag.held and not SH.stillThere(game, SH.ui.drag.held) then SH.ui.drag = nil end
    local fi = tonumber((SH.ui.focus or ""):match("^offer(%d+)$") or "")
    if fi then SH.ui.lastOffer = fi end
end

function SH.setFocus(key)
    if key and key ~= SH.ui.focus then
        SH.ui.focus = key
        SH.poke(key, 0.5)
        Sound.play("hit", 1.6)
    end
end

-- The arrows (D-pad): to the nearest place that way. Holding a card, only
-- places it can go (and back to where it came from).
function SH.move(dx, dy)
    if not (game and game.shop) or SH.busy() then return end
    SH.sync()
    local E = SH.layout(game)
    local cur = SH.find(E, SH.ui.focus) or E[1]
    local h = SH.ui.held
    local T = h and SH.targets(game, h)
    local cx, cy = cur.x + cur.w / 2, cur.y + cur.h / 2
    local best, bestScore
    for _, e in ipairs(E) do
        if e ~= cur and (not T or T[SH.dropKey(e) or ""] or e.key == h.key) then
            local ex, ey = e.x + e.w / 2, e.y + e.h / 2
            local along = (ex - cx) * dx + (ey - cy) * dy
            if along > 4 then
                local across = math.abs((ex - cx) * dy) + math.abs((ey - cy) * dx)
                local score = along + 2 * across
                if not bestScore or score < bestScore then best, bestScore = e, score end
            end
        end
    end
    if best then SH.setFocus(best.key) end
end

-- The first place a held card would likely go: its part, else the tray,
-- else SELL.
function SH.firstTarget(state, h)
    local E = SH.layout(state)
    local T = SH.targets(state, h)
    local order = { "slot:", "tray", "sell" }
    if h.from == "body" then order = { "tray", "sell" } end
    for _, pre in ipairs(order) do
        for _, e in ipairs(E) do
            local dk = SH.dropKey(e)
            if dk and T[dk] and dk:sub(1, #pre) == pre then return e.key end
        end
    end
    return h.key
end

function SH.upgrade(key)
    local e = SH.find(SH.layout(game), key or SH.ui.focus)
    if not (e and e.kind == "body") then SH.deny(key or SH.ui.focus); return end
    local ok, tier = game:shopUpgrade(e.id)
    if not ok then SH.deny(e.key); return end
    toast = { text = Pool.def(e.id).name:upper() .. " " .. ROMAN[tier], color = AMBER, t0 = now() }
    Sound.play("bombready")
    Effects.spawn(e.x + e.w / 2, e.y + e.h / 2, 24, AMBER, 180, 3, nil, nil, Effects.ui)
end

function SH.sell(key)
    local e = SH.find(SH.layout(game), key or SH.ui.focus)
    local h = SH.pickup(game, e)
    if not (h and (h.from == "body" or h.from == "tray")) or not SH.place(h, "sell") then SH.deny(key or SH.ui.focus) end
end

function SH.leave(i)
    local spoils = game.shop.spoils
    if not spoils and not (game.shop.tides and game.shop.tides[i]) then return end
    if not spoils and (game.levelsBanked or 0) > 0 then     -- (the Den: the levels' picks first, then this leave)
        game:shopGrow(i)
        Sound.play("pickup", 1.2)
        return
    end
    SH.ui.held, SH.ui.drag, SH.ui.press = nil, nil, nil
    toast = nil
    Sound.play("pickup")
    if spoils then
        game:shopLeave()                                  -- (a boss's spoils: on to the next screen)
    elseif settings.reducedMotion then
        game:shopLeave(i)
    else
        SH.ui.out = { t0 = now(), tide = i }
    end
end

-- Enter (A) on what is in focus.
function SH.activate(key)
    local state = game
    if not (state and state.shop) or SH.busy() then return end
    key = key or SH.ui.focus
    local E = SH.layout(state)
    local e = SH.find(E, key)
    if not e then return end
    SH.poke(e.key, 1)
    local h = SH.ui.held
    if h then
        if e.key == h.key then SH.ui.held = nil; Sound.play("hit", 1.2); return end   -- put back
        local dk = SH.dropKey(e)
        if dk and SH.targets(state, h)[dk] and SH.place(h, dk) then
            SH.ui.held = nil
        else
            SH.deny(e.key)
        end
        return
    end
    if e.kind == "tide" then SH.leave(e.i)
    elseif e.kind == "onward" then SH.leave()
    elseif e.kind == "grow" then
        if state:shopGrow() then Sound.play("pickup", 1.2) else SH.deny(e.key) end
    elseif e.key == "reroll" then
        if state:shopReroll() then
            Sound.play("pickup"); ui.spin = 1.0
            for i = 1, #state.shop.offers do SH.poke("offer" .. i, 1.8, (i - 1) * 0.07) end
        else
            SH.deny(e.key)
        end
    elseif e.key == "banish" then
        local j = SH.ui.lastOffer or 1
        local id = state.shop.offers[j]
        if id and state:shopBanish(j) then
            Sound.play("pickup", 0.7)
            toast = { text = Pool.def(id).name:upper() .. " BANISHED FOR THIS RUN", color = CORAL, t0 = now() }
        else
            SH.deny(e.key)
        end
    else
        local p = SH.pickup(state, e)
        if not p then SH.deny(e.key); return end
        SH.ui.held = p
        Sound.play("hit", 1.3)
        SH.setFocus(SH.firstTarget(state, p))
    end
end

function ui.shopKey(key)
    if not (game and game.shop) then return end
    SH.sync()
    if key == "left" or key == "a" then SH.move(-1, 0)
    elseif key == "right" or key == "d" then SH.move(1, 0)
    elseif key == "up" or key == "w" then SH.move(0, -1)
    elseif key == "down" or key == "s" then SH.move(0, 1)
    elseif key == "return" then SH.activate()
    elseif key == "escape" or key == "backspace" then
        if SH.ui.held then
            SH.setFocus(SH.ui.held.key)
            SH.ui.held = nil
        end
    elseif SH.busy() then return
    elseif key == "u" then SH.upgrade()
    elseif key == "i" then                               -- inspect: a tooltip on the focused thing
        ui.insp.padOn = not ui.insp.padOn
        Sound.play("hit", ui.insp.padOn and 1.4 or 1.1)
    elseif key == "x" or key == "delete" then SH.sell()
    elseif key == "r" then SH.activate("reroll")
    elseif key == "b" then
        local fi = tonumber((SH.ui.focus or ""):match("^offer(%d+)$") or "")
        if fi then SH.ui.lastOffer = fi end
        SH.activate("banish")
    elseif tonumber(key) and game.shop.offers[tonumber(key)] and not SH.ui.held then
        SH.ui.focus = "offer" .. tonumber(key)
        SH.activate()
    end
end

-- Stick or D-pad: one step per push, then repeats while held.
function SH.updateNav(dt, x, y)
    local u = SH.ui
    local dx, dy = 0, 0
    if math.abs(x) >= math.abs(y) then
        dx = (x > 0.5) and 1 or ((x < -0.5) and -1 or 0)
    else
        dy = (y > 0.5) and 1 or ((y < -0.5) and -1 or 0)
    end
    if dx ~= u.navX or dy ~= u.navY then
        u.navX, u.navY = dx, dy
        if dx ~= 0 or dy ~= 0 then
            SH.move(dx, dy)
            u.navTimer = 0.38
        end
    elseif dx ~= 0 or dy ~= 0 then
        u.navTimer = u.navTimer - dt
        if u.navTimer <= 0 then
            SH.move(dx, dy)
            u.navTimer = 0.14
        end
    end
end

-- The mouse (view pixels). Pressing on a card and moving picks it up; letting
-- go puts it down where it is, or it flies back.
function SH.at(vx, vy)
    if not (game and game.shop) then return nil end
    for _, b in ipairs(SH.ui.buttons) do
        if vx >= b.x and vx <= b.x + b.w and vy >= b.y and vy <= b.y + b.h then return b end
    end
    local E = SH.layout(game)
    for _, e in ipairs(E) do
        if vx >= e.x and vx <= e.x + e.w and vy >= e.y and vy <= e.y + e.h then return e end
    end
    return nil
end

function SH.viewPoint(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    return (mx - offX) / scale, (my - offY) / scaleY
end

function ui.shopMousePressed(mx, my, button)
    if not (game and game.shop) or SH.busy() then return end
    SH.sync()
    local vx, vy = SH.viewPoint(mx, my)
    local e = SH.at(vx, vy)
    if not e then return end
    if button == 2 then
        if e.kind == "body" or e.kind == "tray" then SH.sell(e.key) end
        return
    end
    if e.action then e.action(); return end                  -- a button in the panel
    SH.ui.focus = e.key
    if e.kind == "offer" or e.kind == "body" or e.kind == "tray" then
        if SH.ui.held then SH.activate(e.key); return end
        local p = SH.pickup(game, e)
        if p then SH.ui.press = { held = p, x0 = vx, y0 = vy, gx = vx - e.x, gy = vy - e.y } end
    else
        SH.activate(e.key)
    end
end

function ui.shopMouseMoved(mx, my)
    if not (game and game.shop) then return end
    local vx, vy = SH.viewPoint(mx, my)
    local u = SH.ui
    if u.press and not u.drag and (math.abs(vx - u.press.x0) + math.abs(vy - u.press.y0)) > 6 then
        u.drag = { held = u.press.held, gx = u.press.gx, gy = u.press.gy, x = vx - u.press.gx, y = vy - u.press.gy, rot = 0 }
        u.press, u.held = nil, nil
        Sound.play("hit", 1.3)
    end
    if u.drag then
        local nx, ny = vx - u.drag.gx, vy - u.drag.gy
        u.drag.rot = math.max(-0.3, math.min(0.3, (u.drag.rot or 0) * 0.6 + (nx - u.drag.x) * 0.012))
        u.drag.x, u.drag.y = nx, ny
        return
    end
    if not u.held and not SH.busy() then
        local e = SH.at(vx, vy)
        if e and e.key and e.key ~= u.focus then
            u.focus = e.key
            Sound.play("hit", 1.6)
        end
    end
end

function ui.shopMouseReleased(mx, my, button)
    if not (game and game.shop) then return end
    local u = SH.ui
    u.press = nil
    if not u.drag then return end
    local d = u.drag
    u.drag = nil
    local vx, vy = SH.viewPoint(mx, my)
    -- Where it lands: a part's slot (anywhere on it), a tray space, SELL.
    local dk
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, h = SH.slotRect(slot)
        if x and vx >= x and vx <= x + w and vy >= y and vy <= y + h then dk = "slot:" .. slot end
    end
    if not dk then
        local e = SH.at(vx, vy)
        dk = e and SH.dropKey(e)
    end
    if dk and SH.targets(game, d.held)[dk] and SH.place(d.held, dk) then return end
    if dk then SH.deny(dk) end
    u.fly = { key = d.held.key, x = d.x, y = d.y, t0 = now() }    -- back where it came from
end

-- The creature on the left: its world centre, where it is drawn and how big
-- (the swim in and out ease between its place in the water and the view).
function SH.scale(state)
    local e = sprites and sprites.entities[playerArt(state)]
    if not e then return 2 end
    local wpx, hpx = (e.w or 20) * Sprites.SCALE, (e.h or 20) * Sprites.SCALE
    local s = math.min(3, 210 / wpx, 300 / hpx)
    return (s >= 3) and 3 or ((s >= 2) and 2 or s)
end
function SH.creatureAt(state, open)
    local p = state.player
    local wx, wy = p.x + p.w / 2, p.y + p.h / 2
    local sx, sy = fx.toScreen(state, wx, wy)
    local s0 = Clarity.growK(fx.viewScale) / (fx.viewScale or 1)     -- (its grown size in the water)
    local bob = settings.reducedMotion and 0 or 5 * math.sin(now() * 1.3)
    local k = open or ui.win.k
    local e = k * k * (3 - 2 * k)
    local S = SH.scale(state)
    return sx + (SH.CX - sx) * e, sy + (SH.CY + bob - sy) * e, s0 + (S - s0) * e, wx, wy, e
end

-- The creature window's openness (the owner, 2026-12-03: "I want the
-- creature to be visible and dynamically moving between each screen"): one
-- for every screen that shows it (the shop, a stat or graft pick, YOUR
-- BODY), so going from one to the next keeps the creature where it is (it
-- had dropped back into the water and swum up again); it swims up as the
-- first opens and back down as the last closes, into play too (drawn over
-- the water, its world self hidden, until it is home: ui.drawWinCreature).
ui.win = { k = 0 }
function ui.winWanted(state)
    if not state then return false end
    if ui.body.open then return true end
    local m = state.mode
    if m == "shop" then return state.shop ~= nil and not SH.ui.out end
    if m == "draft" then
        local kind = state.draft and state.draft.kind
        return kind == "stat" or kind == "graft"
    end
    return false
end
function ui.updateWin(dt)
    local want = ui.winWanted(game) and 1 or 0
    local w = ui.win
    if settings.reducedMotion then w.k = want
    elseif want > w.k then w.k = math.min(want, w.k + dt / SH.IN_TIME)
    else w.k = math.max(want, w.k - dt / SH.OUT_TIME) end
    -- Swimming home in play: its world self waits (drawWorld) for it.
    local m = game and game.mode
    w.home = w.k > 0.001 and want == 0 and (m == "playing" or m == "waveclear" or m == "rescue")
end
-- The creature on its way home, over the water (love.draw, after the playfield).
function ui.drawWinCreature(state)
    if not (ui.win.home and state and state.player and state.player.w) then return end
    local px, py, sc, wx, wy = SH.creatureAt(state)
    love.graphics.push()
    love.graphics.translate(px, py)
    love.graphics.scale(sc, sc)
    love.graphics.translate(-wx, -wy)
    drawPlayer(state)
    love.graphics.pop()
end

-- Where a part attaches on the drawn creature.
function SH.anchor(state, slot, px, py, sc, wx, wy)
    local art = playerArt(state)
    if not (sprites and sprites.entities[art]) then return px, py end
    local rig = (fx.rig and fx.rig.art == art) and fx.rig or nil
    local frame = sprites:frameAt(art, "idle", now())
    local ax, ay, n = 0, 0, 0
    for _, key in ipairs(SH.SOCKET[slot] or {}) do
        local col, row = sprites:socket(art, "idle", frame, key)
        if col then
            local x, y
            if rig then
                x, y = fx.rigPoint(rig, col, row, false)
            else
                local left, top = sprites:topLeft(art, wx, wy, false)
                x, y = left + (col + 0.5) * Sprites.SCALE, top + (row + 0.5) * Sprites.SCALE
            end
            ax, ay, n = ax + x, ay + y, n + 1
        end
    end
    if n == 0 then return px, py end
    return px + (ax / n - wx) * sc, py + (ay / n - wy) * sc
end

-- The stats now (state.stats), for the panel under the creature.
-- view (optional): other stats to show (a stat card's preview): { stats,
-- buffs, shields }.
-- A stat's short label, for a column too narrow for its whole one.
SH.STAT_SHORT = { ["VENOM TIME"] = "VENOM", ["DASH LENGTH"] = "LUNGE", ["JAW SPEED"] = "SPEED",
    ["JAW BITE"] = "BITE", ["JAW CHARGES"] = "CHARGES", ["JAW EVERY"] = "JAW", ["SHELL SIZE"] = "SIZE",
    ["GLOW BURN"] = "BURN", ["SWALLOW"] = "GULP" }
function SH.stats(state, view)
    local s = (view and view.stats) or state.stats
    local buffs = (view and view.buffs) or state.statBuffs or {}
    local shields = (view and view.shields) or state.shields or 0
    local c = Creatures.get(state.creatureId)
    local prov = Traits.provides(state, c.provides, c.dashBurst) or {}
    local L = {}
    local function add(label, value) L[#L + 1] = { label, value } end
    add("DAMAGE", string.format("%+d%%", math.floor((s.damageBonus or 0) * 100 + 0.5)))
    if c.jawWeapon then                                   -- (the Moray: the Jaw is its weapon)
        add("JAW EVERY", string.format("%.1fS", s.jawRegen or 0))
        add("JAW SPEED", tostring(math.floor((s.jawSpeed or Game.JAW_SPEED) + 0.5)))
        add("JAW BITE", math.floor(s.jawRadius + 0.5) .. " PX")
    end
    if c.jawWeapon then add("JAW CHARGES", tostring(s.bombMax or 3)) end
    if prov.glob then
        add("SPIT", string.format("%.1f/S", 1 / math.max(0.01, s.fireCooldown)))
        add("GLOBS", string.format("X%.2f", s.spitDamage or 1))
        add("PIERCE", tostring(math.floor((s.globPierce or 0) + 0.5)))
    end
    -- (each creature's own stat upgrades: their rows; research/creature-builds-study.md)
    if c.dashBurst then                                   -- (the Eel's snap: its length)
        local reach = Game.snapSize(state, false, nil, nil, s)   -- (capped: game.lua SNAP.maxReach)
        add("BITE", math.floor(reach + 0.5) .. " PX")   -- (its snap's length; "bite" to the player)
        add("DASH LENGTH", math.floor(s.dashDistance + 0.5) .. " PX")
    end
    if c.sting then
        add("VENOM TIME", string.format("%.1fS", (c.sting.venom or 4) + (s.venomTime or 0)))
        add("NUMB", math.floor(100 * ((c.sting.para or 0) + (s.stingPara or 0)) + 0.5) .. "%")
    end
    if c.absorbs then
        add("SHELLS", string.format("X%.2f", s.shellDamage or 1))
        add("SHELL SIZE", string.format("X%.2f", s.shellSize or 1))
        add("SWALLOW", math.floor(s.biteReach + 0.5) .. " PX")
    end
    if c.aura then
        local view = setmetatable({ stats = s }, { __index = state })
        add("AURA", math.floor(Game.auraReach(view)) .. " PX")
        add("GLOW BURN", string.format("%.2f", Game.auraBurn(view)))
        add("PULSE", string.format("%.1f/S", 1 / Game.auraEvery(view)))
    end
    add("SWIM", tostring(math.floor(s.moveSpeed + 0.5)))
    add("DASH", (s.dashCharges or 1) .. " / " .. string.format("%.1fS", s.dashCooldown))
    add("CHITIN", shields .. " / " .. (s.shieldMax or 1))
    add("MEAT", string.format("X%.2f", s.meatMult or 1))
    add("REACH", math.floor(s.pickupRadius + 0.5) .. " PX")
    local SB = require("statbuffs")
    -- (Venomous, and each common Venom card grown: families.lua EACH; the
    -- Medusa's poison damage, the others' chance to poison)
    if SB.stinger(state) then
        local pmul = s.poisonMul or 1
        if (buffs.venomous or 0) > 0 or pmul > 1 then add("POISON", string.format("X%.1f", (s.venomMul or 1) * pmul)) end
    else
        local chance = SB.poisonChance(state, s, buffs)                       -- (a hit's chance)
        if chance > 0 then add("POISON", math.floor(100 * chance + 0.5) .. "%") end
    end
    if (buffs.acidic or 0) > 0 then add("CORRODE", math.floor(100 * SB.ACID_CHANCE * buffs.acidic + 0.5) .. "%") end   -- (a hit's chance)
    return L
end

-- What one more of a stat buff makes of the creature's stats: every row
-- after it, and the rows it changes ({ name, now, after }). Kept for the
-- open draft.
function ui.statPreview(state, kind)
    local c = SH.ui.preview
    if not c or c.draft ~= state.draft or c.run ~= state.run then
        c = { draft = state.draft, run = state.run, by = {} }
        SH.ui.preview = c
    end
    if c.by[kind] then return c.by[kind] end
    local buffs = {}
    for k, n in pairs(state.statBuffs or {}) do buffs[k] = n end
    buffs[kind] = (buffs[kind] or 0) + 1
    local st = Game.statsWithBuff(state, kind)
    local shields = (state.shields or 0) + math.max(0, st.shieldMax - state.stats.shieldMax)   -- (a new layer comes filled)
    local rows = SH.stats(state, { stats = st, buffs = buffs, shields = shields })
    local was = {}
    for _, row in ipairs(SH.stats(state, { stats = Game.deriveStats(Game.upgradeMods(state), state) })) do was[row[1]] = row[2] end
    local changes = {}
    for _, row in ipairs(rows) do
        if was[row[1]] ~= row[2] then changes[#changes + 1] = { row[1], was[row[1]] or "-", row[2] } end
    end
    c.by[kind] = { rows = rows, changes = changes }
    return c.by[kind]
end

-- A card's name in lines that fit room at full size (inspect.lua nameLines).
function SH.nameLines(font, name, room)
    return Inspect.nameLines(function(s) return SH.Text.getWidth(font, s) end, name, room)
end
-- The room a name has on a small card w wide: clear of the frame's sides, a
-- narrow card's nearer them.
function SH.nameRoom(w) return w - ((w >= SH.NARROW_W) and 10 or 6) end

-- The molt's moment (the systems synthesis, phase 3: the molt is evolution):
-- as a molt's shop opens, over the creature, THE MOLT swells in with what
-- it did: the graft taken, the fusions made, the parts grown, the depth
-- ahead. It fades after MOLT_TIME s (any key or click moves on as usual).
SH.MOLT_TIME = 4.0
function SH.drawMolt(state)
    local s = state.shop
    local m = state.lastMolt
    if not (s and s.molt and m) then return end
    local t = now() - (SH.ui.inT0 or 0)
    if t > SH.MOLT_TIME or t < 0 then return end
    local a = math.min(1, t / 0.3) * math.min(1, (SH.MOLT_TIME - t) / 0.6)
    local lines = {}
    local gd = m.graft and Pool.def(m.graft)
    if gd then lines[#lines + 1] = { "GRAFTED: " .. gd.name:upper(), AMBER } end
    for _, f in ipairs(m.fusions or {}) do
        local D = require("fuse").DUOS[f.duo]
        if D then lines[#lines + 1] = { "FUSED: " .. D.name:upper(), AMBER } end
    end
    local names = {}
    for _, slot in ipairs(m.parts or {}) do names[#names + 1] = SH.Body.NAME[slot]:upper() end
    if #names > 0 then lines[#lines + 1] = { table.concat(names, " AND ") .. (#names > 1 and " GROW" or " GROWS"), MINT } end
    local next = Waves.SECTORS[Waves.sector((m.wave or state.wave) + 1)]
    if next then lines[#lines + 1] = { "INTO THE " .. next:upper(), IVORY } end
    local cx = SH.OX + (SH.PANEL_X - SH.OX) / 2
    local lh = fonts.small:getHeight() + 6
    local h = 64 + #lines * lh
    local y0 = 118
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.82 * a)
    love.graphics.rectangle("fill", cx - 200, y0, 400, h, 8, 8)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.7 * a)
    love.graphics.rectangle("line", cx - 200 + 0.5, y0 + 0.5, 399, h - 1, 8, 8)
    local k = settings.reducedMotion and 1 or math.min(1, t / 0.5)
    local sc = 1 + 0.35 * (1 - k) ^ 2
    love.graphics.push()
    love.graphics.translate(cx, y0 + 30)
    love.graphics.scale(sc, sc)
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
    love.graphics.printf("THE MOLT", -200, -fonts.mid:getHeight() / 2, 400, "center")
    love.graphics.pop()
    love.graphics.setFont(fonts.small)
    for i, L in ipairs(lines) do
        love.graphics.setColor(L[2][1], L[2][2], L[2][3], a)
        love.graphics.printf(L[1], cx - 190, y0 + 54 + (i - 1) * lh, 380, "center")
    end
end

-- How a small card wide enough for words lays out its top: the label and the
-- tier side by side ("row"); on a narrow offer (a shop of seven) the label
-- over the tier ("stack"), where side by side they ran together; on a short
-- narrow card (the tray's) the icon and the tier, the card having no height
-- for the icon under them ("icon").
SH.NARROW_W, SH.TALL_H = 100, 120
function SH.miniTop(w, h)
    if w >= SH.NARROW_W then return "row" end
    return (h >= SH.TALL_H) and "stack" or "icon"
end

-- A small card: its frame, its part (or label), its icon, name and tier.
function SH.miniFace(state, id, tier, x, y, w, h, label, labelColor, variant)
    local def = Pool.def(id)
    drawFrame(ui.frameFor(id), x, y, w, h, 1)
    ui.drawTierMark(id, tier, x, y, w, h)
    local font = fonts.small
    local fh = font:getHeight()
    love.graphics.setFont(font)
    local wide = w >= 70
    local lay = wide and SH.miniTop(w, h) or "row"
    local stripH = (lay == "stack") and (fh + 18) or ((lay == "icon") and (fh + 2) or (fh + 4))
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.75)
    love.graphics.rectangle("fill", x + 6, y + 8, w - 12, stripH)
    local gx, ty = x + 9, y + 10                     -- (the gems' place and the tier's line)
    if lay == "stack" then
        if label then
            love.graphics.setColor(tint(labelColor or IVORY, 0.9))
            SH.Text.printf(label, x, y + 10, w, "center")
        end
        ty = y + 10 + 18                             -- (the small caps' own line)
    elseif lay == "icon" then
        love.graphics.push()
        love.graphics.translate(x + 19, y + 8 + stripH / 2)
        love.graphics.scale(0.4, 0.4)
        drawItemIconPlain(state, id, 0, 0, 1)
        love.graphics.pop()
        love.graphics.setFont(font)
        gx = x + 31
    elseif wide and label then
        love.graphics.setColor(tint(labelColor or IVORY, 0.9))
        SH.Text.print(label, x + 9, y + 10)
        gx = x + 9 + SH.Text.getWidth(font, label) + 5
    end
    -- Its family gems, after the part's name (or alone on a narrow card),
    -- while they clear the tier.
    local fams = ui.cardFamilies(id, variant)
    local room = x + w - 13 - font:getWidth(ROMAN[tier] or "") - 4
    for k, fam in ipairs(fams) do
        local gw = ui.gemsWidth(fams.gems[k])
        if gx + gw > room then break end
        gx = gx + ui.drawGems(fam, fams.gems[k], gx, ty + fh / 2 + 1, 1) + 4
    end
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf(ROMAN[tier] or "", x + 4, ty, w - 13, "right")
    local nameTop = y + h
    if wide then
        local nameW = SH.nameRoom(w)
        local lines = SH.nameLines(font, def.name:upper(), nameW)
        local nh = SH.Text.getHeight(font)
        local pitch = (#lines > 2) and (nh - 3) or nh        -- (three lines close up)
        -- (A tall card's name stands clear of the frame's foot.)
        nameTop = y + h - ((h >= SH.TALL_H) and 18 or 8) - #lines * pitch
        love.graphics.setColor(tint(IVORY, 0.95))
        for k, line in ipairs(lines) do
            local lw = SH.Text.getWidth(font, line)
            local sx = math.min(1, nameW / math.max(1, lw))
            SH.Text.print(line, math.floor(x + w / 2 - lw * sx / 2), nameTop + (k - 1) * pitch, 0, sx, 1)
        end
    end
    if lay == "icon" then return end
    local top = y + stripH + 10
    local room = nameTop - top - 2
    local isc = math.max(0.4, math.min(1, room / 52, (w - 8) / 52))
    love.graphics.push()
    love.graphics.translate(x + w / 2, top + room / 2)
    love.graphics.scale(isc, isc)
    drawItemIconPlain(state, id, 0, 0, 1)
    love.graphics.pop()
end

-- A fused pair's one combined card (the owner, 2026-12-04: "When a fusion
-- happens, turn them into one combined card with an alternating color
-- scheme of both families"): the two cards' own frames in diagonal bands,
-- one then the other, crawling (still with reduced motion); both families'
-- gems and its tier; both icons side by side; the duo's name.
fx.BAND_SHADER = [[
extern number w;
extern number off;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    if (mod(floor((sc.x + sc.y + off) / w), 2.0) < 1.0) discard;
    return Texel(tex, tc) * color;
}
]]
function fx.bandShader()
    if fx.bandSh == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.BAND_SHADER)
        fx.bandSh = ok and sh or false
    end
    return fx.bandSh or nil
end
function SH.fusedFace(state, f, x, y, w, h, label)
    local D = require("fuse").DUOS[f.duo]
    drawFrame(ui.frameFor(f.a), x, y, w, h, 1)
    local sh = fx.bandShader()
    if sh then
        local prev = love.graphics.getShader()
        sh:send("w", 12)
        sh:send("off", settings.reducedMotion and 0 or (now() * 16) % 24)
        love.graphics.setShader(sh)
        drawFrame(ui.frameFor(f.b), x, y, w, h, 1)
        love.graphics.setShader(prev)
    end
    ui.drawTierMark(f.a, 3, x, y, w, h)                   -- (III, in its first card's family)
    local font = fonts.small
    local fh = font:getHeight()
    love.graphics.setFont(font)
    local wide = w >= 70
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.75)
    love.graphics.rectangle("fill", x + 6, y + 8, w - 12, fh + 4)
    local gx = x + 9
    if wide and label then
        love.graphics.setColor(tint(ui.TAG_COLOR[D.fams[1]] or IVORY, 0.9))
        SH.Text.print(label, x + 9, y + 10)
        gx = x + 9 + SH.Text.getWidth(font, label) + 5
    end
    local room = x + w - 13 - font:getWidth("III") - 4
    for _, fam in ipairs(D.fams) do
        local gw = ui.gemsWidth(1)
        if gx + gw > room then break end
        gx = gx + ui.drawGems(fam, 1, gx, y + 10 + fh / 2 + 1, 1) + 4
    end
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("III", x + 4, y + 10, w - 13, "right")
    local nameTop = y + h
    if wide then
        local lines = SH.nameLines(font, D.name:upper(), SH.nameRoom(w))
        local nh = SH.Text.getHeight(font)
        nameTop = y + h - ((h >= SH.TALL_H) and 18 or 8) - #lines * nh   -- (clear of the tier ornament)
        for k, line in ipairs(lines) do
            local lw = SH.Text.getWidth(font, line)
            local sx = math.min(1, SH.nameRoom(w) / math.max(1, lw))
            love.graphics.setColor(tint((k % 2 == 1) and AMBER or IVORY, 0.95))
            SH.Text.print(line, math.floor(x + w / 2 - lw * sx / 2), nameTop + (k - 1) * nh, 0, sx, 1)
        end
    end
    local top = y + fh + 14
    local room2 = nameTop - top - 2
    local isc = math.max(0.3, math.min(0.75, room2 / 52, (w / 2 - 4) / 52))
    for k, id in ipairs({ f.a, f.b }) do
        love.graphics.push()
        love.graphics.translate(x + w * ((k == 1) and 0.3 or 0.7), top + room2 / 2 + ((k == 1) and -3 or 3))
        love.graphics.scale(isc, isc)
        drawItemIconPlain(state, id, 0, 0, 1)
        love.graphics.pop()
    end
end

-- A card drawn through its layer (its variant's shader, a tilt, a shadow).
function SH.drawCard(state, key, id, tier, variant, x, y, w, h, label, labelColor, opts)
    opts = opts or {}
    local motion = not settings.reducedMotion
    local rot = opts.rot or (motion and 0.015 * (settings.motion or 1) * math.sin(now() * 1.1 + #key) or 0)
    local f = not opts.single and require("fuse").ofCard(state, id)      -- (a fused pair: one combined card)
    local asleep = SH.asleep(state, f, id, tier, variant)                -- (dormant under a shot type: shots.lua)
    ui.layer("sh:" .. key, x, y, w, h, function()
        if f then SH.fusedFace(state, f, x, y, w, h, label)
        else SH.miniFace(state, id, tier, x, y, w, h, label, labelColor, variant) end
        if asleep then SH.dormantBand(asleep, x, y, w, h) end
    end, nil, nil, nil, rot, (opts.sc or 1) * SH.squash(key), opts.dy or 0, opts.lift or 0.25, opts.alpha or 1,
        { variant = variant, dim = math.max(opts.dim or 0, (asleep == "DORMANT") and 0.35 or 0) })
end

-- What a small card says when it does nothing under the grown shot type
-- (shots.lua Shots.dormant): "DORMANT", "HALF DORMANT" for a fused pair with
-- one card so, or nil.
function SH.asleep(state, f, id, tier, variant)
    local Shots = require("shots")
    if not f then return Shots.dormant(state, id, tier, variant) and "DORMANT" or nil end
    local a, b = Shots.dormant(state, f.a), Shots.dormant(state, f.b)
    return (a and b) and "DORMANT" or ((a or b) and "HALF DORMANT") or nil
end

-- That word on a band across the card's middle; a card too narrow for it
-- (a fanned part's edge) is struck through instead.
function SH.dormantBand(word, x, y, w, h)
    local font = fonts.small
    local lines = (font:getWidth(word) <= w - 4) and { word } or { word:match("^(%S+) (%S+)$") }
    if #lines == 0 then lines = { word } end
    local widest = 0
    for _, l in ipairs(lines) do widest = math.max(widest, font:getWidth(l)) end
    if widest > w - 2 then
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
        love.graphics.setLineWidth(3)
        love.graphics.line(x + 6, y + h - 10, x + w - 6, y + 10)
        love.graphics.setLineWidth(1)
        return
    end
    local fh = font:getHeight()
    local bh = #lines * fh + 6
    -- (A short card, the tray's: over its top line, clear of its name.)
    local by = (h < SH.TALL_H) and (y + 6) or math.floor(y + h * 0.44 - bh / 2)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.94)
    local bx = math.max(0, math.min(4, math.floor((w - widest) / 2) - 1))     -- (to the edges on a tight card)
    love.graphics.rectangle("fill", x + bx, by, w - 2 * bx, bh)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
    love.graphics.rectangle("line", x + bx + 0.5, by + 0.5, w - 2 * bx - 1, bh - 1)
    love.graphics.setFont(font)
    for i, l in ipairs(lines) do
        love.graphics.printf(l, x, by + 3 + (i - 1) * fh + (fonts.pixel and 1 or 0), w, "center")
    end
end

-- An Abyssal card as a badge (it takes no place in its part): its icon on
-- a chip ringed in its family's colour, through its layer (the variant's look).
function SH.drawBadge(state, key, id, x, y, size, alpha)
    ui.layer("sh:" .. key, x, y, size, size, function()
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.92)
        love.graphics.rectangle("fill", x, y, size, size, 3, 3)
        local c = ui.TAG_COLOR[Families.of(id)] or IVORY
        love.graphics.setColor(c[1], c[2], c[3], 1)
        love.graphics.rectangle("line", x + 0.5, y + 0.5, size - 1, size - 1, 3, 3)
        love.graphics.push()
        love.graphics.translate(x + size / 2, y + size / 2)
        love.graphics.scale((size - 3) / 52, (size - 3) / 52)
        drawItemIconPlain(state, id, 0, 0, 1)
        love.graphics.pop()
    end, nil, nil, nil, 0, SH.squash(key), 0, 0.1, alpha, { variant = "negative" })
end

-- The panel's card text: its own, then only the next tier's (what an
-- upgrade would do: the owner, 2026-12-04, "a player needs to be able to
-- see what an upgrade is going to do for a card before committing to the
-- upgrade"), in the card's colour; the tiers past it give way to the rest.
function SH.nextTierOnly(info, tier)
    if not (info and info.lines) then return info end
    local want = (tier < Pool.MAX_TIER) and ("AT " .. ROMAN[tier + 1] .. ": ") or nil
    local kept = { info.lines[1] }
    for k = 2, #info.lines do
        local l = info.lines[k]
        if l.inspectOnly then                       -- (the inspect's alone: every duo its families make)
        elseif l.text:find("^AT I+: ") then
            if want and l.text:sub(1, #want) == want then
                kept[#kept + 1] = { text = l.text, color = info.color or l.color }
            end
        else
            kept[#kept + 1] = l
        end
    end
    info.lines = kept
    return info
end

-- The panel's buttons, TO TRAY (tray = true) only once the tray is open.
function SH.withTray(state, buttons)
    local out = {}
    for _, b in ipairs(buttons) do
        if not b.tray or Game.Shop.traySize(state) > 0 then out[#out + 1] = b end
    end
    return out
end

-- What the panel says and offers for what is in focus (or under the mouse).
function SH.paneFor(state, e)
    local s, Shop = state.shop, Game.Shop
    if not e then return nil end
    local purse = state.purse or 0
    if e.kind == "offer" then
        local id, tier, v = s.offers[e.i], s.tiers[e.i] or 1, s.variants[e.i]
        local info = SH.nextTierOnly(Inspect.card(state, id, tier, v), tier)
        local price = Shop.offerPrice(state, e.i)
        local part = SH.Body.slot(id)
        local open = SH.Body.isOpen(state, part)
        local say = { Inspect.outcome(state, info, id, v, price) }
        local i = e.i
        return info, say, SH.withTray(state, {
            { label = s.spoils and "TAKE FREE" or ("BUY " .. price), ok = purse >= price and open,
              act = function() SH.place({ from = "offer", i = i, key = e.key }, "slot:" .. (part or "MAW")) end },
            { label = "TO TRAY", tray = true, ok = purse >= price and Shop.trayFree(state),
              act = function() SH.place({ from = "offer", i = i, key = e.key }, "tray1") end },
        })
    elseif e.kind == "body" then
        local id = e.id
        -- A fused pair, one combined card: its fusion, and a sale of both.
        local f = require("fuse").ofCard(state, id)
        if f then
            local value = Shop.sellValue(state, f.a) + Shop.sellValue(state, f.b)
            return Inspect.fusion(state, f), { "FUSED: ONE CARD.  SELL BOTH FOR +" .. value, AMBER }, {
                { label = "SELL +" .. value, ok = true, act = function() SH.sell(e.key) end },
            }
        end
        local tier = Pool.tier(state, id)
        local info = SH.nextTierOnly(Inspect.card(state, id, tier, state.variants and state.variants[id]), tier)
        local cost = Shop.upgradeCost(state, id)
        local free = cost and Shop.freeUpgrade(state)      -- (a Blood Tide's, kept)
        local value = Shop.sellValue(state, id)
        local say = cost and { "UPGRADE TO " .. ROMAN[tier + 1] .. (free and " FREE" or (" FOR " .. cost))
                .. ";  SELL FOR +" .. value, (free or purse >= cost) and AMBER or CORAL }
            or { "AT III.  SELL FOR +" .. value, IVORY }
        -- What the upgrade would do, before it is bought (the owner,
        -- 2026-12-04): under its own text, the upgrade and its price, then
        -- the next tier's text whole, in place of the price line (the
        -- buttons say the prices); the variant's job gives way first.
        if cost and info then
            local rest = {}
            for k = 2, #info.lines do
                if not info.lines[k].text:find("^AT I+: ") then rest[#rest + 1] = info.lines[k] end
            end
            info.lines = { info.lines[1],
                { text = "UPGRADED TO " .. ROMAN[tier + 1] .. (free and " (FREE):" or (" (" .. cost .. " MEAT):")), color = say[2], keep = true },
                { text = Pool.text(id, state.creatureId, tier + 1), color = info.color } }
            for _, l in ipairs(rest) do info.lines[#info.lines + 1] = l end
            say = nil
        end
        return info, say, SH.withTray(state, {
            -- (Its price is on the line above: three buttons have no room for it.)
            { label = cost and "UPGRADE" or "AT III", ok = cost ~= nil and (free or purse >= cost),
              act = function() SH.upgrade(e.key) end },
            { label = "TO TRAY", tray = true, ok = Shop.trayFree(state),
              act = function() SH.place({ from = "body", id = id, key = e.key }, "tray1") end },
            { label = "SELL +" .. value, ok = true, act = function() SH.sell(e.key) end },
        })
    elseif e.kind == "tray" then
        local rec = state.tray and state.tray[e.n]
        if not rec then
            return { title = "THE TRAY", color = IVORY, sub = "SPARE CARDS, NOT GROWN",
                lines = { { text = "A card swapped off your body waits here, to grow back later or to sell. Put one here, or buy one straight into it.", color = IVORY } } }
        end
        local info = SH.nextTierOnly(Inspect.card(state, rec.id, rec.tier or 1, rec.variant), rec.tier or 1)
        local open = SH.Body.isOpen(state, SH.Body.slot(rec.id))
        local n = e.n
        return info, { "IN THE TRAY: NOT GROWN", IVORY }, {
            { label = "GROW BACK", ok = open, act = function() SH.place({ from = "tray", n = n, key = e.key }, "slot:" .. (SH.Body.slot(rec.id) or "MAW")) end },
            { label = "SELL +" .. Shop.sellValue(state, rec.id, rec.paid), ok = true, act = function() SH.sell(e.key) end },
        }
    elseif e.kind == "slot" then
        return Inspect.part(state, e.slot)
    elseif e.kind == "stats" then
        return Inspect.allStats((SH.shownStats(state)), Creatures.get(state.creatureId).name or "")
    elseif e.kind == "sell" then
        return { title = "SELL", color = AMBER, sub = "HALF OF ALL YOU PAID",
            lines = { { text = "Put a card here, from your body" .. ((Shop.traySize(state) > 0) and " or the tray" or "")
                .. ", to sell it for half of all you paid for it (a free card: half its price).", color = IVORY } } }
    elseif e.kind == "grow" then
        local nb = state.levelsBanked or 0
        return { title = "GROW", color = MINT, sub = nb .. ((nb == 1) and " LEVEL" or " LEVELS") .. " TO SPEND",
            lines = { { text = "Each level is a stat upgrade: one of three. Take them when you like; leaving the shop takes them first.", color = IVORY } } }
    elseif e.key == "reroll" then
        return { title = "REROLL", color = AMBER, sub = Shop.rerollCost(state) .. " MEAT",
            lines = { { text = "New cards in the shop. Each reroll in a shop costs more; the next shop starts again.", color = IVORY } } }
    elseif e.key == "banish" then
        local id = s.offers[SH.ui.lastOffer or 1]
        return { title = "BANISH", color = CORAL, sub = (state.banishes or 0) .. " LEFT THIS RUN",
            lines = { { text = id and ("Banish " .. Pool.def(id).name .. ", the card last in focus: gone for the rest of the run, a new card in its place.")
                or "No card to banish.", color = IVORY } } }
    elseif e.kind == "tide" then
        local def = ui.TIDES.DEFS[s.tides[e.i]]
        return { title = def.name, color = ui.LUMEN[def.lamp][3], sub = "THE NEXT WAVE'S WATER: CHOOSING IT LEAVES THE SHOP",
            lines = { { text = "Danger: " .. def.danger, color = CORAL },
                { text = "Reward: " .. ui.tideReward(s.tides[e.i]), color = MINT } } }
    elseif e.kind == "onward" then
        return { title = s.taken and "GO ON" or "TAKE NOTHING", color = s.taken and MINT or IVORY, sub = "LEAVES THE SPOILS",
            lines = { { text = s.taken and "The spoils are yours. On to the next shop." or
                "Leave the spoils without a card or an upgrade.", color = IVORY } } }
    elseif e.kind == "rank" then
        return Inspect.rank(e.fam, e.n, state.water and Families.inWater(state.water, e.fam))
    end
    return nil
end

-- The panel's heights when it grows: over the tray and the buttons, down to
-- the waters' heading, over the waters, or (the longest) to the footer.
-- SH.BELOW_Y: the top of the column under the offers (two rows of them and
-- their prices end above it), where a card longer than the tallest panel
-- goes on: over the waters, never over an offer.
SH.PANE_STOPS = { SH.BTN_Y + SH.BTN_H - SH.PANE_Y, SH.TIDE_Y - SH.TIDE_HEAD - 3 - SH.PANE_Y,
    SH.TIDE_Y + SH.TIDE_H - SH.PANE_Y }
SH.SIDE_W = SH.PANE_X - 12 - SH.GRID_X                    -- (the column beside it: over the offers)
-- The column under the offers takes the grid's width; for the few cards that
-- would not fit it, over the body's stats and family badges too.
SH.WIDE_W = SH.PANE_X - 12 - SH.OX
SH.SIDE_HEAD = "MORE ON THIS CARD"
SH.BELOW_Y = SH.OFFER_Y + SH.ROW_PITCH + SH.OFFER_H + 36
-- That column's top: lower when this shop's last row of offers ends lower.
function SH.belowY(state)
    local s = state.shop
    local n = s and #(s.offers or {}) or 0
    return math.max(SH.BELOW_Y, SH.offerY(n, n, s and s.spoils) + SH.OFFER_H + SH.TAG_H + 12)
end

-- How the panel shows what is in focus (inspect.lua Inspect.layout): its
-- usual height while everything fits, else grown down, and past its tallest
-- on in the column under the offers. What lies under the panel (the tray,
-- SELL, REROLL, BANISH, the waters) keeps its place and takes a column
-- beside it, so it is never covered while in focus. held: a card is
-- carried, and the panel stays out of the tray's way.
function SH.paneLayout(state, e, held)
    local info, say, buttons = SH.paneFor(state, e)
    -- For a moment, what was just done, in place of what the card would do.
    if toast and now() - toast.t0 < 2.0 then say = { toast.text, toast.color or MINT } end
    if not info then return { h = SH.PANE_H, say = say } end
    local tw = SH.PANE_W - 24
    local _, tl = SH.Text.getWrap(fonts.hud, info.title or "", tw)
    local _, sl = SH.Text.getWrap(fonts.small, info.sub or "", tw)
    local titleH = math.max(1, #tl) * SH.Text.getHeight(fonts.hud) + 2
    local lines = {}
    for _, l in ipairs(info.lines or {}) do
        if not l.inspectOnly then lines[#lines + 1] = l end
    end
    local under = e and (e.kind == "tray" or e.kind == "sell" or e.kind == "btn" or e.kind == "tide" or e.kind == "onward")
    -- (To the footer at its tallest: drawFooter draws over what is lower.)
    local max = math.floor(VIEW_H - FOOT_H * settings.hudScale) - 4 - SH.PANE_Y
    local belowY = SH.belowY(state)
    local below = SH.PANE_Y + max - belowY
    local lay = Inspect.layout({ lines = lines, say = say and { text = say[1], color = say[2] },
        head = 10 + titleH + #sl * SH.Text.getHeight(fonts.small) + 6, buttons = buttons ~= nil,
        short = SH.PANE_H, max = max, side = under and max or nil, sideHead = SH.Text.getHeight(fonts.small) + 6,
        below = below, fixed = held,
        measure = function(text, level, side)
            local f = fonts[level.font]
            local w = (side == "wide") and SH.WIDE_W or side and SH.SIDE_W or SH.PANE_W
            local _, wl = SH.Text.getWrap(f, text, w - 24)
            return #wl * SH.Text.getHeight(f)
        end })
    -- (A column still too tall for the room there stands on the footer.)
    lay.belowY = lay.below and math.min(belowY, SH.PANE_Y + max - lay.side) or belowY
    lay.sideW = lay.wide and SH.WIDE_W or SH.SIDE_W
    lay.sideX = SH.PANE_X - 12 - lay.sideW
    -- Grown, it stops on a clean edge; a family's ladder always covers the
    -- tray and the buttons, which are not in use while a family is in focus.
    if lay.h > SH.PANE_H or (e and e.kind == "rank") then
        for _, stop in ipairs(SH.PANE_STOPS) do
            if lay.h <= stop and stop <= max then lay.h = stop; break end
        end
    end
    lay.info, lay.say, lay.buttons, lay.lines, lay.titleH = info, say, buttons, lines, titleH
    return lay
end

-- Where the panel's other column starts: beside it, or under the offers.
function SH.sideY(lay) return lay.below and lay.belowY or SH.PANE_Y end

-- Whether the panel (or its other column) lies over el.
function SH.paneOver(lay, el)
    local function over(x, y, w, h)
        return el.x + el.w > x and el.x < x + w and el.y + el.h > y and el.y < y + h
    end
    return (lay.h > SH.PANE_H and over(SH.PANE_X, SH.PANE_Y, SH.PANE_W, lay.h))
        or (lay.side and over(lay.sideX, SH.sideY(lay), lay.sideW, lay.side)) or false
end

-- The buttons' widths across w, 8 apart: equal, unless a label would wrap
-- in its share; then each its label's, the room left shared.
function SH.buttonWidths(buttons, w)
    local n, out, words, sum, wraps = #buttons, {}, {}, 0, false
    local room = w - (n - 1) * 8
    for k, b in ipairs(buttons) do
        words[k] = SH.Text.getWidth(fonts.small, b.label)
        sum = sum + words[k]
        wraps = wraps or words[k] > math.floor(room / n)
    end
    for k = 1, n do
        out[k] = wraps and math.floor(words[k] + (room - sum) / n) or math.floor(room / n)
    end
    return out
end

function SH.drawPane(state, lay)
    local x, y, w, h = SH.PANE_X, SH.PANE_Y, SH.PANE_W, lay.h
    local info, say, buttons = lay.info, lay.say, lay.buttons
    local c = (info and info.color) or RULE
    local function box(bx, by, bw, bh, solid)              -- (solid: nothing under it showing through)
        love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], solid and 1 or 0.92)
        love.graphics.rectangle("fill", bx, by, bw, bh, 6, 6)
        love.graphics.setColor(c[1], c[2], c[3], 0.8)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", bx + 1, by + 1, bw - 2, bh - 2, 6, 6)
        love.graphics.setLineWidth(1)
    end
    box(x, y, w, h, h > SH.PANE_H)
    SH.ui.buttons = {}
    local pad = 12
    if not info then
        if say then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(say[2], 1))
            SH.Text.printf(say[1], x + pad, y + 10, w - 2 * pad, "left")
        end
        return
    end
    local sideY = SH.sideY(lay)
    if lay.side then
        box(lay.sideX, sideY, lay.sideW, lay.side, true)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.55))
        SH.Text.printf(SH.SIDE_HEAD, lay.sideX + pad, sideY + 10, lay.sideW - 2 * pad, "left")
    end
    local tw = w - 2 * pad
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    SH.Text.printf(info.title or "", x + pad, y + 10, tw, "left")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.55))
    SH.Text.printf(info.sub or "", x + pad, y + 10 + lay.titleH, tw, "left")
    local level = lay.level
    for _, it in ipairs(lay.items) do
        if it.kind == "buttons" then
            -- Its buttons (for the mouse; the keys do the same).
            local widths, bx = SH.buttonWidths(buttons, w - 2 * pad), x + pad
            for k, b in ipairs(buttons) do
                local bw, by = widths[k], y + it.y + 4
                local hot = ui.mouseView and ui.mouseView[1] >= bx and ui.mouseView[1] <= bx + bw
                    and ui.mouseView[2] >= by and ui.mouseView[2] <= by + 28 and now() - (ui.mouseAt or -9) < 3
                ui.button((not b.ok) and "disabled" or (hot and "focus" or "normal"), bx, by, bw, 28)
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(b.ok and IVORY or IVORY, b.ok and 1 or 0.5))
                SH.Text.printf(b.label, bx, by + (28 - SH.Text.getHeight(fonts.small)) / 2 + (fonts.pixel and 1 or 0), bw, "center")
                if b.ok then
                    SH.ui.buttons[#SH.ui.buttons + 1] = { x = bx, y = by, w = bw, h = 28, action = b.act }
                end
                bx = bx + bw + 8
            end
        else
            local text, color
            if it.kind == "say" then text, color = say[1], say[2]
            else text, color = lay.lines[it.n].text, lay.lines[it.n].color end
            color = color or IVORY
            local lx, ly, lw = x, y, w
            if it.side then lx, ly, lw = lay.sideX, sideY, lay.sideW end
            love.graphics.setFont(fonts[level.font])
            love.graphics.setColor(color[1], color[2], color[3], 1)
            SH.Text.printf(text, lx + pad, ly + it.y, lw - 2 * pad, "left")
        end
    end
end

-- Bubbles streaming down past the creature: it swims up, in place.
function SH.drawStream(alpha)
    if settings.reducedMotion then return end
    local t = now()
    for k = 1, 16 do
        local speed = 60 + (k * 37) % 70
        local x = 122 + SH.OX + (k * 53) % 236 + 6 * math.sin(t * 0.8 + k)
        local y = 70 + ((k * 97) + t * speed) % 540
        local r = 1.5 + (k % 3)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], (0.10 + 0.08 * (k % 2)) * alpha)
        love.graphics.circle("line", math.floor(x), math.floor(y), r, 8)
    end
end

function SH.drawSlot(state, slot, alpha, highlight, el)
    local x, y, w, h, side = SH.slotRect(slot)
    if el then x, y, w, h = el.x, el.y, el.w, el.h end     -- a free place beside the part's cards
    local open = SH.Body.isOpen(state, slot)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.55 * alpha)
    love.graphics.rectangle("fill", x, y, w, h, 6, 6)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], (open and 0.9 or 0.35) * alpha)
    love.graphics.setLineWidth(open and 2 or 1)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 6, 6)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(fonts.small)
    if w >= 70 then
        love.graphics.setColor(tint(IVORY, (open and 0.7 or 0.4) * alpha))
        love.graphics.printf(SH.Body.NAME[slot]:upper(), x, y + 10, w, "center")
    end
    if not open then                                       -- (when it opens: its inspect)
        ui.drawLock(x + w / 2, y + h / 2 + 12, CORAL, 0.55 * alpha)
        return
    end
    love.graphics.setColor(tint(IVORY, 0.4 * alpha))
    love.graphics.printf((w >= 70) and "EMPTY" or "+", x + 4, y + h / 2 + 4 - ((w >= 70) and 0 or 10), w - 8, "center")
end

-- A locked part's mark: a padlock in the art's three-pixel squares, its
-- middle at (cx, cy).
function ui.drawLock(cx, cy, color, alpha)
    cx, cy = math.floor(cx), math.floor(cy)
    love.graphics.setColor(color[1], color[2], color[3], alpha)
    love.graphics.rectangle("fill", cx - 6, cy - 15, 12, 3)      -- the shackle
    love.graphics.rectangle("fill", cx - 9, cy - 12, 3, 9)
    love.graphics.rectangle("fill", cx + 6, cy - 12, 3, 9)
    love.graphics.rectangle("fill", cx - 12, cy - 3, 24, 18)     -- the body
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], alpha)
    love.graphics.rectangle("fill", cx - 3, cy + 3, 6, 6)        -- the keyhole
end

-- The body's side (the shop's left; the stat pick's too, the owner
-- 2026-12-01: "redo the stat selection screen to be more similar to the
-- shop"): the creature, its parts and their cards, its stats and families.
-- T and h: a card in hand and where it may go (the shop). preview: a stat
-- card's (ui.statPreview), its changes shown beside the stats.
function SH.drawBody(state, E, px, py, sc, wx, wy, e, fade, T, h, preview)
    local u = SH.ui
    -- The left: the body.
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.35 * e)
    love.graphics.rectangle("fill", 0, 0, SH.PANEL_X - 4, VIEW_H)
    SH.drawStream(e)
    -- Lines from each part's slot to where it attaches (under the creature).
    local parts = SH.partCards(state)
    local anchors = {}
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, hh, side = SH.slotRect(slot)
        if x then
            local ax, ay = SH.anchor(state, slot, px, py, sc, wx, wy)
            anchors[slot] = { ax, ay }
            local list = parts[slot] or {}
            local fam = list[1] and Families.of(list[1])
            local c = (fam and ui.TAG_COLOR[fam]) or RULE
            local hot = T and T["slot:" .. slot]
            local open = SH.Body.isOpen(state, slot)
            local sx = (side < 0) and (x + w) or x
            love.graphics.setColor(c[1], c[2], c[3], (hot and 0.9 or (open and (#list > 0 and 0.55 or 0.3) or 0.12)) * fade)
            love.graphics.setLineWidth(hot and 3 or 2)
            local mx = sx + (ax - sx) * 0.35
            love.graphics.line(sx, y + hh / 2, mx, y + hh / 2, ax, ay)
            love.graphics.setLineWidth(1)
        end
    end
    -- The creature, big, swimming in place (its world self is hidden).
    local p = state.player
    if p and p.w then
        local inv = p.invulnerable
        p.invulnerable = 0
        -- (The purchase beat: a squash and stretch ringing out, 0.4 s.)
        local q = 0
        local beat = SH.ui.beat
        if beat and not settings.reducedMotion then
            local k = now() - beat.t0
            if k < 0.4 then q = 0.07 * (settings.motion or 1) * math.exp(-k * 9) * math.sin(k * 40) end
        end
        love.graphics.push()
        love.graphics.translate(px, py)
        love.graphics.scale(sc * (1 + q), sc * (1 - q))
        love.graphics.translate(-wx, -wy)
        drawPlayer(state)
        love.graphics.pop()
        p.invulnerable = inv
    end
    -- The attachment points, over it.
    for slot, a in pairs(anchors) do
        local list = parts[slot] or {}
        local fam = list[1] and Families.of(list[1])
        local c = (fam and ui.TAG_COLOR[fam]) or RULE
        if SH.Body.isOpen(state, slot) then
            love.graphics.setColor(c[1], c[2], c[3], (#list > 0 and 0.95 or 0.5) * fade)
            love.graphics.circle("fill", a[1], a[2], #list > 0 and 3.5 or 2.5, 10)
            -- The socket just grown into flashes: a ring of its family's colour.
            local beat = SH.ui.beat
            local k = beat and beat.slot == slot and (now() - beat.t0) / 0.5
            if k and k < 1 then
                love.graphics.setLineWidth(2)
                love.graphics.setColor(c[1], c[2], c[3], (1 - k) * fade)
                love.graphics.circle("line", a[1], a[2], 4 + 26 * k, 20)
                love.graphics.setColor(1, 1, 1, 0.8 * (1 - k) * fade)
                love.graphics.circle("fill", a[1], a[2], 5 * (1 - k) + 2, 10)
                love.graphics.setLineWidth(1)
            end
        end
    end
    -- The header: who, and how grown.
    love.graphics.setFont(fonts.mid)
    local cdef = Creatures.get(state.creatureId)
    love.graphics.setColor(tint(MINT, fade))
    love.graphics.printf((cdef.name or ""):upper(), SH.OX, 22, SH.PANEL_X - SH.OX, "center")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.65 * fade))
    love.graphics.printf("LEVEL " .. (state.level or 1), SH.OX, 54, SH.PANEL_X - SH.OX, "center")
    -- The slots and their cards (a free place beside a part's cards too);
    -- over a part's cards, its name.
    -- (A free place at the front of a fanned part goes over its cards: below.)
    for _, el in ipairs(E) do
        if el.kind == "slot" and el.side ~= "front" then SH.drawSlot(state, el.slot, fade, nil, el.free and el or nil) end
    end
    love.graphics.setFont(fonts.small)
    local named, badged = {}, {}
    for _, el in ipairs(E) do
        if el.kind == "body" and el.badge then badged[el.slot] = (badged[el.slot] or 0) + 1
        elseif el.kind == "body" then named[el.slot] = true end
    end
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w = SH.slotRect(slot)
        if x and named[slot] then
            love.graphics.setColor(tint(IVORY, 0.6 * fade))
            local nb = badged[slot] or 0                  -- (beside its Abyssal badges: from the left)
            local room = w - nb * (SH.BADGE + 2) - 4
            love.graphics.printf(SH.Body.NAME[slot]:upper(), x + ((nb > 0) and 4 or 0),
                y + SH.NAME_STRIP / 2 - fonts.small:getHeight() / 2, (nb > 0) and room or w, (nb > 0) and "left" or "center")
        end
    end
    u.fanX = u.fanX or {}
    local ease = settings.reducedMotion and 1 or math.min(1, love.timer.getDelta() * 12)
    -- A fanned part's front changing is a shuffle (the owner, 2026-12-03:
    -- "switching between them to look like physically shuffling the cards
    -- back and forth"; 2026-12-04: "the cards taking up the same slot to be
    -- able to shuffle past one another to the front"). A fanned card keeps
    -- its place; only the stacking changes. So the card coming to the front
    -- is pulled up out of the stack still behind the others, the stack
    -- takes its new order at the top of its arc, and it drops in over them;
    -- the one it replaces dips and tilts the other way (SH.SHUFFLE s; none
    -- with reduced motion).
    u.fanFront, u.shuffle, u.fanZ = u.fanFront or {}, u.shuffle or {}, u.fanZ or {}
    for _, el in ipairs(E) do
        if el.side == "front" then
            local was = u.fanFront[el.slot]
            if was and was ~= el.key and not settings.reducedMotion then
                local oldZ = {}                          -- (the stacking as last drawn)
                for _, e2 in ipairs(E) do
                    if e2.slot == el.slot and u.fanZ[e2.key] then oldZ[e2.key] = u.fanZ[e2.key] end
                end
                local at, to = u.fanX[was], el.dx or el.x
                u.shuffle[el.slot] = { from = was, to = el.key, t0 = now(), dir = (at and at > to) and -1 or 1, oldZ = oldZ }
            end
            u.fanFront[el.slot] = el.key
        end
    end
    -- The cards, in their drawing order (a fanned part's: its left edges up
    -- to the front card, its right edges from the far end, the front card
    -- last; in a shuffle's first half, its order before).
    local function zOf(el)
        local sw = el.slot and u.shuffle[el.slot]
        if sw and (now() - sw.t0) < SH.SHUFFLE * SH.SHUFFLE_SWAP and sw.oldZ[el.key] then return sw.oldZ[el.key] end
        return el.z or 0
    end
    local order = {}
    for i, el in ipairs(E) do
        if el.kind == "body" and not el.badge then
            order[#order + 1] = { el = el, i = i, z = zOf(el) }
            u.fanZ[el.key] = order[#order].z
        end
    end
    table.sort(order, function(a, b)
        if a.z ~= b.z then return a.z < b.z end
        return a.i < b.i
    end)
    for _, o in ipairs(order) do
        local el = o.el
        local fam = Families.of(el.id)
        local carried = h and h.key == el.key
        local tx, dw, dy, dh = el.dx or el.x, el.dw or el.w, el.dy or el.y, el.dh or el.h
        local cur = u.fanX[el.key] or tx
        cur = cur + (tx - cur) * ease
        u.fanX[el.key] = cur
        local sdy, srot, slift = 0, nil, nil                -- (the shuffle's arc, if it is in one)
        local sw = el.slot and u.shuffle[el.slot]
        if sw then
            local k = (now() - sw.t0) / SH.SHUFFLE
            if k >= 1 then
                u.shuffle[el.slot] = nil
            else
                -- (Up to its height's SH.SHUFFLE_RISE at the swap, quick out
                -- of the stack and settling in: the arc peaks at the swap.)
                local q = SH.SHUFFLE_SWAP
                local arc = (k < q) and math.sin(0.5 * math.pi * k / q) or math.cos(0.5 * math.pi * (k - q) / (1 - q))
                if el.key == sw.to then
                    sdy, srot, slift = -SH.SHUFFLE_RISE * dh * arc, 0.08 * arc * sw.dir, 0.25 + 0.6 * arc
                elseif el.key == sw.from then sdy, srot = 6 * arc, -0.06 * arc * sw.dir end
            end
        end
        if el.back then                              -- (a fused pair's second card: the edge of the stack)
            if fade > 0 and not carried then
                local c = ui.TAG_COLOR[fam] or IVORY
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9 * fade)
                love.graphics.rectangle("fill", el.x + 1, el.y, el.w - 2, el.h - 1, 3, 3)
                love.graphics.setColor(c[1], c[2], c[3], 0.95 * fade)
                love.graphics.rectangle("fill", el.x + 3, el.y + 2, el.w - 6, el.h - 5, 2, 2)
            end
        elseif carried then
            love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.6 * fade)
            love.graphics.rectangle("line", el.x + 2, el.y + 2, el.w - 4, el.h - 4, 6, 6)
        elseif fade > 0 then
            local fx0, fy0 = cur + SH.shake(el.key), dy
            local fl = u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15
            if fl then
                local k = (now() - u.fly.t0) / 0.15
                fx0, fy0 = u.fly.x + (tx - u.fly.x) * k, u.fly.y + (dy - u.fly.y) * k
            end
            local lit = u.famShown and ui.countsFor(el.id, u.famShown)
            SH.drawCard(state, el.key, el.id, Pool.tier(state, el.id), state.variants and state.variants[el.id],
                fx0, fy0, dw, dh, (dw >= 70) and SH.Body.NAME[el.slot]:upper() or nil, ui.TAG_COLOR[fam],
                { alpha = fade, dim = (u.famShown and not lit) and 0.6 or 0, dy = sdy, rot = srot, lift = slift })
            if lit then                              -- (a family badge in focus: the cards that make its count)
                local c = ui.TAG_COLOR[u.famShown] or IVORY
                love.graphics.setLineWidth(2)
                love.graphics.setColor(c[1], c[2], c[3], (0.6 + 0.4 * ui.wave(4)) * fade)
                love.graphics.rectangle("line", el.x - 2, el.y - 2, el.w + 4, el.h + 4, 6, 6)
                love.graphics.setLineWidth(1)
            end
        end
    end
    -- A fanned card's edge: its tier along the foot of its strip (the left
    -- edges hide it, and a narrow right edge clips it).
    for _, o in ipairs(order) do
        local el = o.el
        if (el.side == "left" or el.side == "right") and fade > 0 and not (h and h.key == el.key) then
            local fh = fonts.small:getHeight()
            local label = ROMAN[Pool.tier(state, el.id)] or ""
            local lw = fonts.small:getWidth(label)
            local kx = math.min(1, (el.w - 4) / math.max(1, lw))
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85 * fade)
            love.graphics.rectangle("fill", el.x + 2, el.y + el.h - fh - 6, el.w - 4, fh + 2, 2, 2)
            love.graphics.setColor(tint(AMBER, fade))
            love.graphics.print(label, math.floor(el.x + el.w / 2 - lw * kx / 2), el.y + el.h - fh - 5, 0, kx, 1)
        end
    end
    for _, el in ipairs(E) do
        if el.kind == "slot" and el.side == "front" then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.95 * fade)   -- (over the cards it fans in front of)
            love.graphics.rectangle("fill", el.x, el.y, el.w, el.h, 6, 6)
            SH.drawSlot(state, el.slot, fade, nil, el)
        end
    end
    -- Fusions (fuse.lua): a fused pair joined by a bar with its duo's name;
    -- a pair to fuse, by a dimmer bar, its duo and both tiers ("CAUSTIC ROT:
    -- II + III"), brighter as it nears III + III, when it fuses (the owner,
    -- 2026-12-04; it fused at the molt).
    do
        local Fuse = require("fuse")
        local links = {}
        for slot, f in pairs(state.fusions or {}) do links[#links + 1] = { slot = slot, a = f.a, b = f.b, duo = f.duo, done = true } end
        for _, f in ipairs(Fuse.ready(state)) do links[#links + 1] = f end
        for _, L in ipairs(links) do
            local ea, eb = SH.find(E, "card:" .. L.a), SH.find(E, "card:" .. L.b)
            local stacked = ea and ea.stacked                      -- (a fused pair drawn as one card: no bar)
            if stacked then eb = ea end
            if L.done and ea and not eb then eb = ea end
            if ea and eb and fade > 0 then
                local ax, ay = ea.x + ea.w / 2, ea.y + ea.h / 2
                local bx, by = eb.x + eb.w / 2, eb.y + eb.h / 2
                local ta, tb = Fuse.tiers(state, L)
                local near = (math.min(3, ta) + math.min(3, tb) - 2) / 4       -- (0 at I + I, 1 at III + III)
                local k = L.done and 1 or (0.4 + 0.35 * near + 0.2 * ui.wave(3))
                if not stacked then
                    love.graphics.setLineWidth(L.done and 3 or 2)
                    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], k * fade)
                    love.graphics.line(ax, ay, bx, by)
                    love.graphics.setLineWidth(1)
                end
                -- Its label in the part's name strip, over the part's name
                -- (narrowed to fit; clear of the left edge and the shop).
                love.graphics.setFont(fonts.small)
                -- (Over the whole strip, clear of its Abyssal badges: a fanned
                -- pair is too narrow to centre it on.)
                -- (Not an order: it fuses by itself, at III + III. The owner, 2026-12-03,
                -- asked which button fused it; it said TO FUSE.)
                -- (A pair's name and its tiers in turn, 1.6 s each: both
                -- together were squeezed past reading in a narrow part.)
                local label = Fuse.DUOS[L.duo].name:upper()
                if not L.done and math.floor(now() / 1.6) % 2 == 1 then
                    label = ROMAN[math.min(3, ta)] .. " + " .. ROMAN[math.min(3, tb)]
                end
                local lw = fonts.small:getWidth(label)
                local bx0, by0, bw = SH.slotRect(L.slot)
                local span = bw - (badged[L.slot] or 0) * (SH.BADGE + 2) - 4
                local x0 = bx0 + 2
                local kx = math.min(1, (span - 8) / math.max(1, lw))
                local w = lw * kx
                local lx = math.floor(x0 + span / 2 - w / 2)
                local ly = by0
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.92 * fade)
                love.graphics.rectangle("fill", x0, ly, span, SH.NAME_STRIP - 2, 3, 3)
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], k * fade)
                love.graphics.print(label, lx, ly + SH.NAME_STRIP / 2 - fonts.small:getHeight() / 2, 0, kx, 1)
            end
        end
    end
    -- The Abyssal cards: badges in their parts' name strips, over the
    -- fusions' labels.
    for _, el in ipairs(E) do
        if el.kind == "body" and el.badge and fade > 0 and not (h and h.key == el.key) then
            SH.drawBadge(state, el.key, el.id, el.x + SH.shake(el.key), el.y, el.w, fade)
        end
    end
    -- The stats, under the creature, and the family ranks along the foot.
    local L = SH.stats(state)
    -- (A stat card in focus: the rows it changes, and what they become; a
    -- row it adds shows "-" for now.)
    local after = {}
    if preview then
        local have = {}
        for _, row in ipairs(L) do have[row[1]] = true end
        for _, row in ipairs(preview.rows) do
            after[row[1]] = row[2]
            if not have[row[1]] then L[#L + 1] = { row[1], "-" } end
        end
    end
    -- (A line that changed since it was last drawn, this run, flashes: mint
    -- when its number rose, coral when it fell; the polish plan B8.)
    local u0 = SH.ui
    if u0.statRun ~= state.run then u0.statWas, u0.statFlash, u0.statRun = {}, {}, state.run end
    for _, row in ipairs(L) do
        local was = u0.statWas[row[1]]
        if was and was ~= row[2] then
            local a, b = tonumber(was:match("%-?[%d%.]+")), tonumber(row[2]:match("%-?[%d%.]+"))
            u0.statFlash[row[1]] = { t0 = now(), up = not (a and b) or b >= a }
            SH.poke("stat:" .. row[1], 0.8)
        end
        u0.statWas[row[1]] = row[2]
    end
    -- The shop's window shows what matters to the creature and what has
    -- changed (every line above is still watched, so one that appears
    -- flashes); the rest are on its inspect, counted in the last cell.
    local statsEl = SH.find(E, "stats")
    local more = 0
    if statsEl then
        local _, shown, rest = SH.shownStats(state)
        L, more = shown, #rest
    end
    love.graphics.setFont(fonts.small)
    local fh = fonts.small:getHeight() + 2
    local half = math.ceil((#L + ((more > 0) and 1 or 0)) / 2)
    local bx0, bx1 = SH.STATS_X, SH.PANEL_X - 14
    local colW = math.floor((bx1 - bx0 - 16) / 2)
    local sy0 = SH.STATS_Y
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.45 * fade)
    love.graphics.rectangle("fill", bx0 - 8, sy0 - 6, bx1 - bx0 + 16, half * fh + 10, 6, 6)
    for k, row in ipairs(L) do
        local col = (k > half) and 1 or 0
        local sx0, sw = bx0 + col * (colW + 16), colW
        local ry = sy0 + (k - 1 - col * half) * fh
        local to = after[row[1]]
        -- (A label too long beside its value takes its short form: the
        -- columns are tight; the owner, 2026-12-04: text collided here.)
        local label = row[1]
        local shown = (to and to ~= row[2]) and to or row[2]
        if fonts.small:getWidth(label) + fonts.small:getWidth(shown) + 10 > sw and SH.STAT_SHORT[label] then
            label = SH.STAT_SHORT[label]
        end
        if to and to ~= row[2] then
            -- Lit: what it becomes, in mint (the card in focus says from what).
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.16 * fade)
            love.graphics.rectangle("fill", sx0 - 6, ry - 1, sw + 12, fh, 3, 3)
            love.graphics.setColor(tint(IVORY, 0.95 * fade))
            love.graphics.print(label, sx0, ry)
            local tw = fonts.small:getWidth(to)
            local k = math.min(1, (sw - fonts.small:getWidth(label) - 10) / tw)
            love.graphics.setColor(tint(MINT, fade))
            love.graphics.print(to, sx0 + sw - tw * k, ry, 0, k, 1)
        else
            love.graphics.setColor(tint(IVORY, 0.55 * fade))
            love.graphics.print(label, sx0, ry)
            local fl = u0.statFlash[row[1]]
            local lit = fl and (now() - fl.t0) < 0.9
            love.graphics.setColor(tint(lit and (fl.up and MINT or CORAL) or AMBER, fade))
            -- (narrowed to fit beside a long label: the two columns are tight)
            local vw = fonts.small:getWidth(row[2])
            local kx = math.min(1, (sw - fonts.small:getWidth(label) - 8) / math.max(1, vw))
            SH.sprung("stat:" .. row[1], sx0 + sw - vw * kx / 2, ry + fh / 2, function()
                love.graphics.print(row[2], sx0 + sw - vw * kx, ry, 0, kx, 1)
            end)
        end
    end
    if statsEl then
        local focused = u.focus == "stats"
        if more > 0 then
            local k = #L + 1
            local col = (k > half) and 1 or 0
            love.graphics.setColor(tint(MINT, (focused and 1 or 0.65) * fade))
            love.graphics.print("+" .. more .. " MORE", bx0 + col * (colW + 16), sy0 + (k - 1 - col * half) * fh)
        end
        if focused then
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], fade)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", statsEl.x, statsEl.y, statsEl.w, statsEl.h, 6, 6)
            love.graphics.setLineWidth(1)
        end
    end
    -- The families: all seven as badges, each its count and three pips for
    -- its rules at 2, 4 and 6 (lit when reached), one with none grown just
    -- its gem (the owner, 2026-12-05); hover or focus one and the pane shows
    -- its rules (Inspect.rank).
    love.graphics.setFont(fonts.small)
    u.chips = SH.famBadges(state)
    for _, b in ipairs(u.chips) do
        local c = ui.TAG_COLOR[b.fam] or IVORY
        local held = b.n > 0
        local focused = u.focus == b.key
        if held then
            love.graphics.setColor(c[1], c[2], c[3], 0.2 * fade)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
        end
        if focused then
            love.graphics.setColor(c[1], c[2], c[3], fade)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 4, 4)
            love.graphics.setLineWidth(1)
        end
        if state.water and Families.inWater(state.water, b.fam) then   -- (in the water: a wave along its foot)
            love.graphics.setColor(c[1], c[2], c[3], 0.85 * fade)
            local pts = {}
            for k = 0, 12 do
                local wx = b.x + 4 + (b.w - 8) * k / 12
                pts[#pts + 1] = wx
                pts[#pts + 1] = b.y + b.h + 3 + math.sin(k * 1.3 + now() * 3) * 1.5
            end
            love.graphics.line(pts)
        end
        -- Its short name at the left, its count at the right in ivory: run
        -- together they read as one word ("LIGO", "SHE0").
        if not held then
            ui.drawGems(b.fam, 1, math.floor(b.x + (b.w - ui.GEM) / 2), math.floor(b.y + b.h / 2), 0.7 * fade)
        else
            local name, count = SH.famLabel(b.fam), tostring(b.n)
            local nx, cx, kx = SH.famBadgeText(b.w, fonts.small:getWidth(name), fonts.small:getWidth(count))
            love.graphics.setColor(c[1], c[2], c[3], fade)
            love.graphics.print(name, b.x + nx, b.y + 2, 0, kx, 1)
            love.graphics.setColor(tint(IVORY, fade))
            love.graphics.print(count, b.x + cx, b.y + 2)
            for k, step in ipairs(Families.RANK_STEPS) do
                local px = b.x + 6 + (k - 1) * 8                   -- (three pips under the name: 2, 4, 6)
                local py = b.y + b.h - 7
                if b.n >= step then
                    love.graphics.setColor(c[1], c[2], c[3], fade)
                    love.graphics.rectangle("fill", px, py, 4, 4)
                else
                    love.graphics.setColor(c[1], c[2], c[3], 0.4 * fade)
                    love.graphics.rectangle("line", px + 0.5, py + 0.5, 3, 3)
                end
            end
        end
    end

end

-- The stat pick's body's side: it arrives as the shop's does.
-- (Its openness: the creature window's, ui.win. focus: the key a fanned
-- part brings to the front; fams: its family badges inspectable too, YOUR
-- BODY's; graft: an offered graft drawn on as if taken, the graft pick's
-- preview, its family's gems counted too.) Returns its places.
function ui.drawBodySide(state, preview, focus, fams, graft)
    local saved = state.graft
    local D = graft and require("grafts").DEFS[graft]
    if D then                                       -- (as Grafts.take would, for this draw only)
        local g2 = {}
        for key, v in pairs(saved or {}) do g2[key] = v end
        g2.path, g2.id = D.path, graft
        if D.variant then g2.variant = D.variant end
        state.graft = g2
    end
    local px, py, sc, wx, wy, e = SH.creatureAt(state)
    local fade = math.max(0, math.min(1, (e - 0.55) / 0.45))
    local E = SH.bodyLayout(state, {}, focus)
    if fams then for _, b in ipairs(SH.famBadges(state)) do E[#E + 1] = b end end
    SH.drawBody(state, E, px, py, sc, wx, wy, e, fade, nil, nil, preview)
    state.graft = saved
    if fade < 0.99 then return E end
    for _, el in ipairs(E) do
        if el.kind == "body" then
            local id = el.id
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function()
                return Inspect.card(state, id, Pool.tier(state, id), state.variants and state.variants[id])
            end)
        elseif el.kind == "slot" then
            local slot = el.slot
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function() return Inspect.part(state, slot) end)
        elseif el.kind == "rank" then
            local fam, n = el.fam, el.n
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function() return Inspect.rank(fam, n) end)
        end
    end
    return E
end

-- The creature window the shop and the stat pick show, on the left (the
-- owner, 2026-12-03: "it should have the same creature window that the shop
-- has"): the creature, its parts and their cards, its stats and its family
-- badges, every one inspectable; on the right, the stat buffs taken.
-- YOUR BODY's stat buffs: columns wide enough for the longest name with its
-- count (at two columns of 220 the neighbours ran together).
ui.BUFFS = { cols = 3, pitch = 240 }

function ui.drawBody(state)
    local SB = require("statbuffs")
    local B = ui.body
    love.graphics.setColor(BG[1], BG[2], BG[3], 1)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    local cur = B.entries[B.focus]
    local E = ui.drawBodySide(state, nil, cur and cur.key, true)
    -- The right: the heading, then the stat buffs.
    local rx0 = SH.PANEL_X + 20
    local rw = VIEW_W - rx0 - 20
    love.graphics.setFont(fonts.big)
    ui.heading("YOUR BODY", rx0, 26, rw, IVORY, AMBER, 2)
    local rx, ry = rx0 + 20, 112
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(MINT, 0.9))
    love.graphics.print("STAT BUFFS", rx, ry)
    ry = ry + 34
    local any, col = false, 0
    for _, kind in ipairs(SB.ORDER) do
        local n = SB.count(state, kind)
        if n > 0 then
            any = true
            local bx, by = rx + col * ui.BUFFS.pitch, ry
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(MINT, 1))
            local label = SB.def(kind, state).name:upper() .. ((n > 1) and (" x" .. n) or "")
            love.graphics.print(label, bx, by)
            local info = function() return Inspect.stat(kind, n, false, state) end
            E[#E + 1] = { key = "stat:" .. kind, x = bx - 4, y = by - 4, w = fonts.small:getWidth(label) + 8,
                h = fonts.small:getHeight() + 8, info = info }
            ui.inspectable("stat:" .. kind, bx - 4, by - 4, fonts.small:getWidth(label) + 8, fonts.small:getHeight() + 8, info)
            col = col + 1
            if col == ui.BUFFS.cols then col, ry = 0, ry + 30 end
        end
    end
    if not any then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.4))
        love.graphics.print("NONE YET: SKIP A PICK TO TAKE ONE", rx, ry)
    end
    if col ~= 0 or not any then ry = ry + 30 end
    -- What is in focus is read out here, below them, not over the window.
    ui.insp.anchor = { x = rx - 12, y = ry + 24, w = 0, h = 0, bottom = VIEW_H - 46 }
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    love.graphics.printf((lastDevice ~= "gamepad") and "HOVER OR USE THE ARROWS TO READ EACH ONE.  I, ESC OR A RIGHT-CLICK TO CLOSE."
        or ("USE THE D-PAD TO READ EACH ONE.  " .. prompts().back .. " TO CLOSE."),
        rx0, VIEW_H - 40, rw, "center")
    -- The focus follows a mouse that moves (a still one leaves the pad's).
    local mx, my = love.mouse.getPosition()
    if B.mx and (mx ~= B.mx or my ~= B.my) then
        local vx, vy = SH.viewPoint(mx, my)
        for i, e in ipairs(E) do
            if vx >= e.x and vx <= e.x + e.w and vy >= e.y and vy <= e.y + e.h then B.focus = i; break end
        end
    end
    B.mx, B.my = mx, my
    B.entries = E
    if B.focus > #E then B.focus = math.max(1, #E) end
    ui.insp.padKey = E[B.focus] and E[B.focus].key or nil
end

-- Whether a route's theme in shop s cannot stand beside its water's name.
function SH.routeBelow(s)
    for i, tide in ipairs(s.tides or {}) do
        local route = s.routes and s.routes[i] and Waves.THEMES[s.routes[i]]
        if route and 32 + fonts.hud:getWidth(ui.TIDES.DEFS[tide].name) + 10 + fonts.small:getWidth(route.name) > SH.TIDE_W - 10 then
            return true
        end
    end
    return false
end

function ui.drawShop(state)
    SH.sync()
    local s, Shop = state.shop, Game.Shop
    if not s then return end
    if not SH.colors then
        Inspect.colors({ ivory = IVORY, dim = { 0.6, 0.64, 0.7 }, mint = MINT, amber = AMBER, coral = CORAL,
            family = ui.TAG_COLOR, variant = fx.VARIANT_COLOR })
        SH.colors = true
    end
    local u = SH.ui
    local px, py, sc, wx, wy, e = SH.creatureAt(state)             -- (the creature window's: ui.win)
    local fade = math.max(0, math.min(1, (e - 0.55) / 0.45))      -- the slots and words arrive last
    local ks = SH.openness()
    local es = ks * ks * (3 - 2 * ks)                             -- (the shop's own side: it slides in and out)
    local slide = (1 - es) * 520                                  -- the shop's side slides in from the right
    ui.backdrop("draft", 0.9 * math.max(e, es))
    local ew = e                                                  -- (the body's side: the window's)
    e = math.min(e, es)                                           -- (open: both)
    local E = SH.layout(state)
    local h = u.drag and u.drag.held or u.held
    local T = h and SH.targets(state, h)
    -- What can be inspected (the mouse's tooltip; I, or a pad's Y / Triangle,
    -- for the focused one), once the shop is in and nothing is in hand.
    if e >= 0.99 and not h then
        for _, el in ipairs(E) do
            local info
            if el.kind == "offer" then
                local id, tier, v = s.offers[el.i], s.tiers[el.i] or 1, s.variants[el.i]
                info = function() return Inspect.card(state, id, tier, v) end
            elseif el.kind == "body" then
                local id = el.id
                info = function()
                    local f = require("fuse").ofCard(state, id)
                    if f then return Inspect.fusion(state, f) end
                    return Inspect.card(state, id, Pool.tier(state, id), state.variants and state.variants[id])
                end
            elseif el.kind == "tray" then
                local rec = state.tray and state.tray[el.n]
                if rec then info = function() return Inspect.card(state, rec.id, rec.tier or 1, rec.variant) end end
            elseif el.kind == "slot" then
                local slot = el.slot
                info = function() return Inspect.part(state, slot) end
            end
            if info then ui.inspectable(el.key, el.x, el.y, el.w, el.h, info) end
        end
        if ui.insp.padOn then ui.insp.padKey = u.focus end
    end
    local motion = not settings.reducedMotion
    local t = now()

    SH.drawBody(state, E, px, py, sc, wx, wy, ew, fade, T, h)

    -- The right: the shop (it slides in and out).
    love.graphics.push()
    love.graphics.translate(slide, 0)
    local purse = state.purse or 0
    love.graphics.setFont(fonts.mid)
    if s.spoils then
        ui.heading(((s.from or "THE BOSS") .. " DEVOURED"):upper(), SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, AMBER, CORAL, 3)
    elseif s.molt then
        ui.heading("THE MOLT", SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, MINT, AMBER, 3)
    else
        ui.heading("WAVE " .. state.wave .. " DEVOURED", SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, AMBER, CORAL, 3)
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.7))
    local sub = "SPEND MEAT ON PARTS"
    if s.spoils then
        sub = s.taken and "THE SPOILS ARE YOURS" or "TAKE ONE FREE, OR A FREE UPGRADE"
    elseif s.molt then
        local names = {}
        for _, slot in ipairs(s.molt) do names[#names + 1] = SH.Body.NAME[slot]:upper() end
        sub = "YOU GREW " .. table.concat(names, " AND ")
    elseif (state.tierUp or 0) > 0 then
        sub = "THE DEEP DARK'S GIFT: THE NEXT CARD, A TIER UP"
    end
    local frees = state.freeUpgrades or 0
    if frees > 0 and not s.spoils then
        -- the Blood Tide's free upgrade, kept: pick a grown card to spend it
        love.graphics.setColor(tint(MINT, 0.8 + 0.2 * ui.wave(3)))
        sub = (frees > 1) and (frees .. " FREE UPGRADES: PICK A GROWN CARD") or "1 FREE UPGRADE: PICK A GROWN CARD"
    end
    love.graphics.printf(sub, SH.PANEL_X, 48, SH.VR - SH.PANEL_X - 150, "center")
    drawHudIcon(hudIconName("meat", "scrap"), SH.VR - 120, 34, 1)
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    local shown = tostring(math.floor(SH.ui.purseShown or purse))
    SH.sprung("purse", SH.VR - 104 + fonts.mid:getWidth(shown) / 2, 34, function()
        love.graphics.print(shown, SH.VR - 104, 34 - fonts.mid:getHeight() / 2)
    end)
    -- The offers.
    local n = #s.offers
    if n == 0 and not s.spoils then
        love.graphics.setFont(fonts.mid)
        love.graphics.setColor(tint(IVORY, 0.45))
        love.graphics.printf("SOLD OUT", SH.PANEL_X, SH.OFFER_Y + 50, SH.VR - SH.PANEL_X, "center")
    end
    for _, el in ipairs(E) do
        if el.kind == "offer" then
            local i = el.i
            local id, tier, v = s.offers[i], s.tiers[i] or 1, s.variants[i]
            local price = Shop.offerPrice(state, i)
            local afford = purse >= price
            local carried = h and h.key == el.key
            local focused = u.focus == el.key
            local back = motion and ui.back(((now() - (u.inT0 or 0)) - 0.25 - (i - 1) * 0.07) / 0.32) or 1
            local dy = (1 - back) * 260 - (focused and 6 or 0)
            if carried then
                love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.6)
                love.graphics.rectangle("line", el.x + 2, el.y + 2, el.w - 4, el.h - 4, 6, 6)
            else
                local ox, oy = el.x + SH.shake(el.key), el.y
                if u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15 then
                    local k = (now() - u.fly.t0) / 0.15
                    ox, oy = u.fly.x - slide + (el.x - u.fly.x + slide) * k, u.fly.y + (el.y - u.fly.y) * k
                end
                local part = SH.Body.slot(id)
                SH.drawCard(state, el.key, id, tier, v, ox, oy, el.w, el.h,
                    part and SH.Body.NAME[part]:upper() or "MAW", ui.TAG_COLOR[Families.of(id)],
                    { dy = dy, dim = afford and 0 or 0.4, lift = focused and 0.6 or 0.25, sc = focused and 1.05 or 1 })
            end
            -- A card that would pair with one grown in its part (the owner,
            -- 2026-12-04: "some kind of indication of which parts create
            -- fusions together"): amber dashes crawl round it; in focus, a
            -- line runs from it to the card it pairs with (after the panel's
            -- shift: below), and its pane names both and the duo.
            local partners = (not carried) and require("fuse").partnersFor(state, id) or {}
            if #partners > 0 then
                ui.tip("fusion")
                local x0, y0, x1, y1 = el.x - 5, el.y + dy - 5, el.x + el.w + 5, el.y + dy + el.h + 5
                local crawl = fx.tellCrawl(now(), 1)
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], motion and (0.75 + 0.25 * ui.wave(3)) or 1)
                fx.tellLine(x0, y0, x1, y0, 3, 2, crawl)
                fx.tellLine(x1, y0, x1, y1, 3, 2, crawl)
                fx.tellLine(x1, y1, x0, y1, 3, 2, crawl)
                fx.tellLine(x0, y1, x0, y0, 3, 2, crawl)
                if focused then u.fuseLink = { x = el.x + el.w / 2 + slide, y = el.y + dy + el.h / 2, partner = partners[1].partner } end
            end
            -- Its price.
            local ty = el.y + el.h + 6 + math.max(0, dy)
            ui.button(afford and "normal" or "disabled", el.x + 12, ty, el.w - 24, SH.TAG_H)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.55))
            local gift = (s.gifts and (s.gifts[i] or 0) > 0) and " +I" or ""
            love.graphics.printf((s.spoils and "FREE" or price) .. gift, el.x + 12, ty + (SH.TAG_H - fonts.small:getHeight()) / 2 + (fonts.pixel and 1 or 0),
                el.w - 24, "center")
        end
    end
    love.graphics.pop()
    -- The focused offer's line to the grown card it would fuse with.
    local link = u.fuseLink
    u.fuseLink = nil
    if link then
        local pe = SH.find(E, "card:" .. link.partner)
        if pe then
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85)
            fx.tellLine(link.x, link.y, pe.x + pe.w / 2, pe.y + pe.h / 2, 2, 2, fx.tellCrawl(now(), -1))
        end
    end

    -- The panel: what is in focus (or under the mouse) does.
    local shown = SH.find(E, u.focus)
    u.famShown = nil                                       -- (set below for a family badge: drawBody lights its cards)
    if lastDevice ~= "gamepad" and now() - (ui.mouseAt or -9) < 3 and ui.mouseView and not u.held then
        local mv = ui.mouseView
        for _, c in ipairs(u.chips or {}) do
            if mv[1] >= c.x and mv[1] <= c.x + c.w and mv[2] >= c.y and mv[2] <= c.y + c.h then shown = c end
        end
    end
    if u.drag then
        shown = SH.find(E, u.drag.held.key) or shown
    elseif u.held then
        shown = SH.find(E, u.held.key) or shown
    end
    love.graphics.push()
    love.graphics.translate(slide, 0)
    if shown and shown.kind == "rank" then u.famShown = shown.fam end
    local lay = SH.paneLayout(state, shown, (u.held or u.drag) and true or false)
    -- (Grown, or with a column beside it: drawn after what it lies over.)
    local over = lay.h > SH.PANE_H or lay.side ~= nil
    u.paneBottom, u.sideBottom = SH.PANE_Y + lay.h, lay.side and (SH.sideY(lay) + lay.side) or 0
    ui.tipHidden = lay.below                               -- (that column takes the tip's band: it waits)
    if not over then SH.drawPane(state, lay) end
    -- The tray, SELL, REROLL, BANISH.
    love.graphics.setFont(fonts.small)
    for _, el in ipairs(E) do
        local sq = (el.kind == "sell" or el.kind == "btn" or el.kind == "tide" or el.kind == "onward" or el.kind == "grow")
            and SH.squash(el.key) or 1
        if sq ~= 1 then
            love.graphics.push()
            love.graphics.translate(el.x + el.w / 2, el.y + el.h / 2)
            love.graphics.scale(sq, sq)
            love.graphics.translate(-(el.x + el.w / 2), -(el.y + el.h / 2))
        end
        if el.kind == "tray" then
            -- (The tray and SELL keep their places but stay quiet until there
            -- is something there, a card is carried that may go there, or
            -- they are in focus: the owner, 2026-12-05.)
            local rec = state.tray and state.tray[el.n]
            local hot = T and T["tray" .. el.n]
            local awake = rec or hot or u.focus == el.key
            if awake then
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.6)
                love.graphics.rectangle("fill", el.x, el.y, el.w, el.h, 6, 6)
            end
            love.graphics.setColor(RULE[1], RULE[2], RULE[3], awake and 0.8 or 0.3)
            love.graphics.rectangle("line", el.x + 1, el.y + 1, el.w - 2, el.h - 2, 6, 6)
            if rec and not (h and h.key == el.key) then
                local ox, oy = el.x + SH.shake(el.key), el.y
                if u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15 then
                    local k = (now() - u.fly.t0) / 0.15
                    ox, oy = u.fly.x - slide + (el.x - u.fly.x + slide) * k, u.fly.y + (el.y - u.fly.y) * k
                end
                SH.drawCard(state, el.key, rec.id, rec.tier or 1, rec.variant, ox, oy, el.w, el.h,
                    "TRAY", IVORY, {})
            else
                love.graphics.setColor(tint(IVORY, awake and 0.55 or 0.3))
                love.graphics.printf("TRAY", el.x, el.y + el.h / 2 - 8, el.w, "center")
            end
            if hot then ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.5 + 0.3 * ui.wave(4)) end
        elseif el.kind == "sell" then
            local hot = T and T.sell
            local awake = hot or u.focus == el.key
            if awake then
                love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], hot and 0.22 or 0.1)
                love.graphics.rectangle("fill", el.x + SH.shake(el.key), el.y, el.w, el.h, 6, 6)
                love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
                love.graphics.setLineWidth(2)
            else
                love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.3)
            end
            love.graphics.rectangle("line", el.x + 1 + SH.shake(el.key), el.y + 1, el.w - 2, el.h - 2, 6, 6)
            love.graphics.setLineWidth(1)
            love.graphics.setFont(fonts.hud)
            if awake then love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
            else love.graphics.setColor(tint(IVORY, 0.3)) end
            love.graphics.printf("SELL", el.x, el.y + el.h / 2 - fonts.hud:getHeight() / 2, el.w, "center")
            if hot then ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.5 + 0.3 * ui.wave(4)) end
        elseif el.kind == "grow" then                         -- the Den's GROW: banked levels glowing
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x + SH.shake(el.key), el.y, el.w, el.h)
            ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.45 + 0.35 * ui.wave(3))
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(MINT, 1))
            local nb = state.levelsBanked or 0
            love.graphics.printf("GROW: " .. nb, el.x + SH.shake(el.key),
                el.y + (el.h - fonts.small:getHeight()) / 2 + (fonts.pixel and 1 or 0), el.w, "center")
        elseif el.kind == "btn" then
            local rc = Shop.rerollCost(state)
            local okb = (el.key == "reroll") and (purse >= rc and n > 0) or ((state.banishes or 0) > 0 and n > 0)
            local focused = u.focus == el.key
            ui.button((not okb) and "disabled" or (focused and "focus" or "normal"), el.x + SH.shake(el.key), el.y, el.w, el.h)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, okb and 1 or 0.6))
            local label = (el.key == "reroll") and ("REROLL " .. rc) or ("BANISH " .. (state.banishes or 0) .. " LEFT")
            love.graphics.printf(label, el.x + SH.shake(el.key), el.y + (el.h - fonts.small:getHeight()) / 2 + (fonts.pixel and 1 or 0), el.w, "center")
        elseif el.kind == "tide" then
            local def = ui.TIDES.DEFS[s.tides[el.i]]
            local ramp = ui.LUMEN[def.lamp]
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x, el.y, el.w, el.h)
            ui.drawOrb(ramp, el.x + 10, el.y + 8)
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(ramp[3][1], ramp[3][2], ramp[3][3], 1)
            love.graphics.print(def.name, el.x + 32, el.y + 6)
            love.graphics.setFont(fonts.small)
            local fhh = fonts.small:getHeight()
            -- Before a themed wave each water is a route: its theme on the
            -- title's row (the owner's pick, 2026-12-04).
            -- A theme too long for the title's row at full size takes the
            -- row under it, on both cards alike (SH.routeBelow).
            local route = s.routes and s.routes[el.i] and Waves.THEMES[s.routes[el.i]]
            local below = SH.routeBelow(s)
            if route then
                love.graphics.setColor(tint(AMBER, 1))
                if below then love.graphics.print(route.name, el.x + 32, el.y + 29)
                else love.graphics.print(route.name, el.x + el.w - 10 - fonts.small:getWidth(route.name), el.y + 10) end
            end
            local danger = "DANGER: " .. (def.dangerShort or def.danger:upper())
            local _, dl = fonts.small:getWrap(danger, el.w - 16)
            local dy = below and 52 or 34
            love.graphics.setColor(tint(CORAL, 0.95))
            love.graphics.printf(danger, el.x + 8, el.y + dy, el.w - 16, "left")
            love.graphics.setColor(tint(MINT, 0.95))
            love.graphics.printf(select(2, ui.tideReward(s.tides[el.i])), el.x + 8, el.y + dy + (below and 1 or 6) + #dl * fhh,
                el.w - 16, "left")
        elseif el.kind == "onward" then
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x, el.y, el.w, el.h)
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(tint(s.taken and MINT or IVORY, s.taken and 1 or 0.8))
            love.graphics.printf(s.taken and "GO ON" or "TAKE NOTHING", el.x, el.y + el.h / 2 - fonts.hud:getHeight() / 2,
                el.w, "center")
        end
        if sq ~= 1 then love.graphics.pop() end
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    if not s.spoils then
        love.graphics.printf(s.routes and "NEXT WAVE: CHOOSE THE ROUTE" or "NEXT WAVE: CHOOSE THE WATER",
            SH.PANEL_X, SH.TIDE_Y - SH.TIDE_HEAD, SH.VR - SH.PANEL_X, "center")
    end
    if over then SH.drawPane(state, lay) end
    SH.drawMolt(state)                                     -- (a molt's shop: its moment, over the creature)
    love.graphics.pop()

    -- Where a held card can go: lit. The focus: the jellyfish lights.
    if T then
        for _, slot in ipairs(SH.Body.ORDER) do
            if T["slot:" .. slot] then
                local x, y, w, hh = SH.slotRect(slot)
                ui.lumenRim(x + w / 2, y + hh / 2, w, hh, 0.5 + 0.3 * ui.wave(4))
            end
        end
    end
    local f = SH.find(E, u.focus)
    if f and not u.drag and e >= 0.85 and not SH.paneOver(lay, f) then   -- (no rim over the panel's text)
        local fx0 = (f.kind == "offer" or f.kind == "tray" or f.kind == "sell" or f.kind == "btn" or f.kind == "tide"
            or f.kind == "onward") and slide or 0
        ui.lumenRim(f.x + f.w / 2 + fx0, f.y + f.h / 2, f.w, f.h, 0.9)
    end
    -- The card in hand: over where it would go (keys and pad), or under the
    -- mouse, tilting as it moves.
    local carry = u.drag and u.drag.held or u.held
    if carry then
        local id, tier, v = SH.heldCard(state, carry)
        local cw, ch = SH.OFFER_W, SH.OFFER_H
        local x, y, rot
        if u.drag then
            x, y, rot = u.drag.x, u.drag.y, u.drag.rot or 0
            u.drag.rot = (u.drag.rot or 0) * 0.85
        else
            local at = f or SH.find(E, carry.key)
            x, y = at.x + at.w / 2 - cw / 2, at.y - ch * 0.35
            rot = motion and 0.06 * math.sin(t * 3) or 0
        end
        local part = SH.Body.slot(id)
        SH.drawCard(state, "held", id, tier, v, x, y, cw, ch, part and SH.Body.NAME[part]:upper() or "MAW",
            ui.TAG_COLOR[Families.of(id)], { rot = rot, sc = 1.08, lift = 1 })
    end
end

-- For love.update: the swim in place, the stick and D-pad, and the swim out
-- (when it ends, the wave begins).
function ui.shopUpdate(dt, padX, padY)
    if not (game and game.shop) then return end
    SH.sync()
    fx.inPlace = 260                                   -- the rig swims as if at speed (fx.stepRig)
    local u = SH.ui
    if u.out and now() - u.out.t0 >= SH.OUT_TIME then
        local i = u.out.tide
        u.out = nil
        game:shopLeave(i)
        return
    end
    if not SH.busy() then SH.updateNav(dt, padX, padY) end
    -- The purse counts to its value (a run's first shop starts where it is;
    -- later ones count the wave's meat in), a click a step, climbing in pitch
    -- as it gains and falling as it spends (the polish plan B6, E17).
    local purse = game.purse or 0
    if u.purseFor ~= game.run then u.purseShown, u.purseFor = purse, game.run end
    if u.purseShown ~= purse then
        local diff = purse - u.purseShown
        local step = math.max(1, math.floor(math.abs(diff) * math.min(1, dt * 10) + 0.5))
        u.purseShown = u.purseShown + ((diff > 0) and math.min(step, diff) or math.max(-step, diff))
        u.purseTick = (u.purseTick or 0) - dt
        if u.purseTick <= 0 then
            u.purseTick, u.purseSteps = 0.045, (u.purseSteps or 0) + 1
            local pitch = (diff > 0) and math.min(2.2, 1.1 + 0.06 * u.purseSteps) or math.max(0.6, 1.1 - 0.04 * u.purseSteps)
            Sound.play("hit", pitch)
            SH.poke("purse", 0.6)
        end
    else
        u.purseSteps = 0
    end
end
function ui.shopHolding() return SH.ui.held ~= nil end

-- A short line after a pick ("RAPID FIRE II", or an evolution).
-- A themed wave's banner (the owner, 2026-12-04: themed waves "that feel
-- distinct and unique"): its name and what it does, swelling in across the
-- upper water and fading after FX.THEME_TIME s.
fx.THEME_TIME = 3.0
function fx.drawThemeBanner()
    local b = fx.themeBanner
    if not b then return end
    local t = now() - b.t0
    if t > fx.THEME_TIME then fx.themeBanner = nil; return end
    local a = math.min(1, t / 0.25) * math.min(1, (fx.THEME_TIME - t) / 0.6)
    local s = settings.reducedMotion and 1 or (1 + 0.25 * math.max(0, 1 - t / 0.3) ^ 2)
    love.graphics.push()
    -- (Lower by what a larger HUD adds, clear of a champion's bar under it.)
    love.graphics.translate(VIEW_W / 2, 150 + math.floor(HUD_H * (settings.hudScale - 1)))
    love.graphics.scale(s, s)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.55 * a)
    love.graphics.rectangle("fill", -VIEW_W / 2, -46, VIEW_W, 104)
    love.graphics.setFont(fonts.big)
    ui.heading(b.name, -VIEW_W / 2, -40, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    ui.shadowPrintf(b.blurb or "", -VIEW_W / 2, 26, VIEW_W, "center", IVORY, 0.85 * a)
    love.graphics.pop()
end

local function drawToast()
    if not toast then return end
    local k = (now() - toast.t0) / (toast.life or 2.4)
    if k >= 1 then toast = nil; return end
    local a = (k < 0.8) and 1 or (1 - (k - 0.8) / 0.2)
    -- (a tide's: its danger and reward on a line under its name)
    local two = toast.danger and toast.reward
    local gap = "     "
    local subW = two and fonts.small:getWidth(toast.danger .. gap .. toast.reward) or 0
    love.graphics.setFont(fonts.mid)
    local w, h = math.max(fonts.mid:getWidth(toast.text), subW) + 60, two and 76 or 48
    -- (Grown from its top edge, which moves down with the theme banner above
    -- it: a larger HUD never lays it over the banner's line.)
    local x, y = math.floor((VIEW_W - w) / 2), 210 + math.floor(HUD_H * (settings.hudScale - 1))
    local S = math.min(settings.hudScale, (VIEW_W - 20) / w)
    love.graphics.push()
    love.graphics.translate(VIEW_W / 2, y)
    love.graphics.scale(S, S)
    love.graphics.translate(-VIEW_W / 2, -y)
    ui.button("normal", x, y, w, h, a)
    love.graphics.setColor(toast.color[1], toast.color[2], toast.color[3], a)
    local ty = two and (y + 8) or (y + math.floor((h - fonts.mid:getHeight()) / 2))
    love.graphics.printf(toast.text, 0, ty, VIEW_W, "center")
    if two then
        love.graphics.setFont(fonts.small)
        local sx = math.floor((VIEW_W - subW) / 2)
        local sy = y + h - fonts.small:getHeight() - 10
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], a)
        love.graphics.print(toast.danger, sx, sy)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
        love.graphics.print(toast.reward, sx + fonts.small:getWidth(toast.danger .. gap), sy)
    end
    love.graphics.pop()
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

    if settings.reducedMotion or math.floor(now() * 14) % 2 == 0 then
        local S = settings.hudScale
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
    local c = game and TIDE_LIVE[game.mode] and game.current
    local target = c and ((c.phase == "flow") and 1 or ((c.phase == "warn") and 0.35 or 0)) or 0
    if c then fx.currentDir = c.dir end
    fx.current = fx.current + (target - fx.current) * math.min(1, dt * 3)
    local dark = game and game.tideRules and game.tideRules.dark
        and (TIDE_LIVE[game.mode] or game.mode == "paused")
    fx.dark = fx.dark + ((dark and 1 or 0) - fx.dark) * math.min(1, dt * 1.5)
    if #fx.streaks == 0 then
        local rnd = lcg(5113)
        for i = 1, 40 do
            fx.streaks[i] = { x = rnd() * VIEW_W, y = HUD_H + rnd() * (VIEW_H - HUD_H - FOOT_H),
                len = 24 + rnd() * 56, speed = 0.6 + rnd() * 0.8, a = 0.4 + rnd() * 0.6 }
        end
    end
    if fx.current > 0.01 and not settings.reducedMotion then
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
    local c = game and TIDE_LIVE[game.mode] and game.current
    if not c or c.phase == "calm" then return end
    local warn = c.phase == "warn"
    local on = warn and (settings.reducedMotion and 0.8 or ((math.floor(now() * 6) % 2 == 0) and 1 or 0.25)) or 0.45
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
    for _, a in ipairs(state.aliens or {}) do
        if a.state ~= "queued" then fx.drawEnemyGlow(a, t, "halo") end
    end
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
    local r, g, bb = fx.rainbow(L.hue + t * 0.05)
    local d = size * (1.2 + 0.2 * L.beat * k) / 32
    love.graphics.setBlendMode("add")
    love.graphics.setColor(r, g, bb, math.min(1, 0.16 + 0.2 * L.beat * k))
    love.graphics.draw(fx.glowTex(), cx, cy, 0, d, d, 16, 16)
    love.graphics.setBlendMode("alpha")
    if not sprites then return end
    if rig == "eel" then
        if b.gulper then fx.drawGulperArt(b, t, true) elseif fx.eelArt() then fx.drawEelArt(b, t, true) end
        fx.drawBossCrackle(b, t)
    elseif rig == "squid" then
        if b.dread then fx.drawDreadGlow(b, t) elseif fx.squidArt() then fx.drawSquidArt(b, t, true) end
        fx.drawBossCrackle(b, t)
    elseif b.tents then
        fx.drawJellyTentacles(b, t, true)
        if sprites.entities.boss_jelly_bell then fx.drawJellyBellArt(b, t, true) end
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
            local e = sprites and sprites.entities.boss_dread_mantle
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
    local loop = sprites:duration(art, "edge")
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

-- Painter's order for the lobes: the ring top to bottom, then the core.
fx.cloudRing = 0
function fx.cloudBefore(i, j)
    local list, ring = fx.cloudLobeList, fx.cloudRing
    local ci, cj = i > ring, j > ring
    if ci ~= cj then return cj end
    if list[i].y ~= list[j].y then return list[i].y < list[j].y end
    return i < j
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
    local calm = settings.reducedMotion
    local t = calm and 0 or now()
    local S, L = Sprites.SCALE, fx.light
    for _, c in ipairs(clouds) do
        if tint then c.kind = c.kind or "ink" end
        local art = fx.CLOUD_ART[c.kind]
        if not (sprites and art and sprites:has(art)) then
            fx.drawCloudShape(c, t)
        else
            local e = sprites.entities[art]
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
            for i = 1, n do order[i] = i end
            for i = n + 1, #order do order[i] = nil end
            fx.cloudRing = ring
            table.sort(order, fx.cloudBefore)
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
                love.graphics.draw(e.image, quads[sprites:frameAt(art, o.anim, t + o.phase)],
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
                            love.graphics.draw(img, quads[sprites:frameAt(art, anim, t + o.phase)],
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
-- drawn in code, STAND-INS for the art an art agent would draw (PLAN.md, the
-- readability entry).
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
    if fx.ownOn or not (settings.fadeOwnFx and p and p.w) or state.mode == "title" then return false end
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
function fx.drawCreatureMarker(state, part)
    local p = state.player
    if not (settings.creatureMarker and p and p.w) then return end
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local v, S = worldPerPx(state), Sprites.SCALE
    if part == "core" then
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

-- CHITIN AT YOUR CREATURE: a pip a layer in a row over the creature's head,
-- just above where the dash bar shows (the creature mostly swims on the
-- seabed's edge, so a row under it would fall off the screen), each two
-- wave-1 art pixels across on screen at every depth. Faint at rest
-- (Clarity.REST_A) and drawn under enemy shots, so it hides none; lit after
-- a hit or a mend, the lost layer flashing (steady with reduced flashes or
-- motion); lit at low chitin, the last layer pulsing, and with none left
-- every empty pip in coral.
function fx.drawChitinPips(state)
    local p = state.player
    local max = state.stats and state.stats.shieldMax or 0
    if not (settings.chitinPips and p and p.w) or max <= 0 then return end
    local P, shields = fx.pips, state.shields or 0
    local v, S = worldPerPx(state), Sprites.SCALE
    local low = Clarity.low(shields, max)
    local a = Clarity.pipAlpha(P, shields, max)
    local t = now()
    local beat = settings.reducedMotion and 1 or (0.55 + 0.45 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 1.5)) * fx.strobeK())
    local size = math.max(2, math.floor(2 * S * v + 0.5))
    local gap = math.max(1, math.floor(S * v + 0.5))
    local rim = math.max(1, math.floor(v + 0.5))
    local above = ((fx.rig and fx.rig.headDist) or p.h / 2) * fx.growK
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local wRow = max * size + (max - 1) * gap
    local x0 = math.floor(cx - wRow / 2 + 0.5)
    -- (fx.drawDashBar's row is at - above - 4 * S, the Deepshell's shells'
    -- at - above - 8 * S: fx.drawShellPips.)
    local y = math.floor(cy - above - (state.absorbs and 8 or 4) * S - 2 * gap - size + 0.5)
    local flicker = fx.flickerK()
    for i = 1, max do
        local x = x0 + (i - 1) * (size + gap)
        local kind = Clarity.pipKind(P, i, shields, t, flicker)
        local pa = a
        if low == 1 and kind == "full" then pa = beat end
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7 * pa)
        love.graphics.rectangle("fill", x - rim, y - rim, size + 2 * rim, size + 2 * rim)
        if kind == "full" then
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], pa)
            love.graphics.rectangle("fill", x, y, size, size)
        elseif kind == "crack" then
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.rectangle("fill", x, y, size, size)
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
            love.graphics.rectangle("line", x + 0.5, y + 0.5, size - 1, size - 1)
        else
            local c, ea = IVORY, 0.35 * pa
            if low == 2 then c, ea = CORAL, beat end
            love.graphics.setColor(c[1], c[2], c[3], ea)
            love.graphics.setLineWidth(rim)
            love.graphics.rectangle("line", x + rim / 2, y + rim / 2, size - rim, size - rim)
            love.graphics.setLineWidth(1)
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
    end
    own = fx.ownBegin(state)
    Effects.drawSprites()
    Effects.draw()
    fx.ownEnd(own)
    fx.drawDepthLight(state)                          -- the depths darken; the lights cut them
    if fx.dark > 0.01 then fx.drawDark(state) end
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
fx.toView = function(x, y) return toScreen(game, x, y) end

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
    if sprites and sprites.entities.leviathan_shadow then
        local anim = S.gape and "gape" or "swim"
        if not sprites:has("leviathan_shadow", anim) then anim = "swim" end
        local tt = S.gape and S.gape.t or now()
        sprites.tint = { 0.25, 0.3, 0.38 }
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.scale(k / Sprites.SCALE, k / Sprites.SCALE)
        sprites:draw("leviathan_shadow", anim, sprites:frameAt("leviathan_shadow", anim, tt), 0, 0, S.dir < 0, 0.7)
        love.graphics.pop()
        sprites.tint = nil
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
        local pulse = settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 10))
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
        if not settings.reducedMotion then
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.55 * f)
            love.graphics.rectangle("fill", 0, 0, x0, VIEW_H)
            love.graphics.rectangle("fill", x1, 0, VIEW_W - x1, VIEW_H)
        end
    end
end

local function drawPlayfield(state)
    if background then
        background:draw(fx.parX, fx.parY)      -- the far water drifts a little with the creature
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

    if flash > 0 and not settings.reducedMotion then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], settings.reduceFlash and math.min(flash, 0.05) or flash)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    local cold = 1 - (now() - fx.coldFlash) / 0.5
    if cold > 0 then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.31, 0.85, 1, (settings.reducedMotion and 0.08 or 0.22) * cold)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
        love.graphics.setBlendMode("alpha")
    end
    if state.mode == "rescue" then drawRescue(state) end
end

-- The title reef (bg_title, art/STYLE.md "Menu backdrops"): the flesh walls,
-- then their living lights (drift_glow: plumes, anemone tips, polyps, jelly
-- rims, the lure, glowing snow) with the baked halo, breathing with the
-- music's beat as the enemies' lights do (fx.light). False without the art.
-- The reef's water (the user, 2026-11-29: "use some of the shading and
-- filter tricks for the reef part of the main menu"): in one pass over the
-- reef art, caustic light ripples across it (brightest near the surface)
-- and the water sways it sideways a whole art pixel at a time, both worked
-- out per art pixel (pix screen px each, from origin) so it stays pixel
-- art. Reduced motion holds both still.
ui.REEF_SHADER = [[
extern number time;
extern vec2 pix;
extern vec2 origin;
extern number caustic;
extern number warp;
extern vec2 texel;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 a = floor((sc - origin) / pix);
    float off = floor(warp * sin(a.y * 0.21 + time * 1.1) * step(0.0, a.y) + 0.5);
    vec4 px = Texel(tex, tc + vec2(off * texel.x, 0.0));
    vec2 p = a * 0.085;
    float w = sin(p.x * 1.1 + time * 0.55) + sin(p.y * 1.4 - time * 0.4) + sin((p.x - p.y) * 0.8 + time * 0.7);
    float c = pow(max(0.0, 1.0 - abs(w) * 0.85), 3.0);
    c = floor(c * 4.0) / 4.0;
    float depth = clamp(1.0 - a.y / 240.0, 0.15, 1.0);
    px.rgb += px.rgb * c * caustic * depth;
    return px * color;
}
]]

-- Living light (the user: "bioluminescent color changes on parts of the
-- menu to make it feel extra alive"): the cool lights (cyan through violet to
-- magenta) drift through that range in a slow wave that travels across the
-- screen, as a comb jelly's colour runs along its rows, and swell on the
-- music's beat. Warm lights (the angler's amber lure, the flesh's reds) keep
-- their colour, and so do the buttons' lamps, whose colour names their
-- action (design library, color.md: colour that carries meaning stays put).
ui.LIVING_SHADER = [[
extern number time;
extern number beat;
extern number amount;
extern number res;
vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 px = Texel(tex, tc);
    vec3 hsv = rgb2hsv(px.rgb);
    float cool = smoothstep(0.40, 0.46, hsv.x) * (1.0 - smoothstep(0.93, 0.98, hsv.x)) * step(0.15, hsv.y);
    vec2 u = sc / res;
    float wave = 0.5 + 0.5 * sin(u.x * 5.0 - u.y * 3.0 + time * 0.8);
    float shift = amount * cool * (0.16 * wave + 0.10 * sin(time * 0.31 + u.y * 2.0));
    hsv.x = fract(hsv.x + shift);
    hsv.z = min(1.0, hsv.z * (1.0 + 0.3 * beat * cool));
    return vec4(hsv2rgb(hsv), px.a) * color;
}
]]

function ui.shader(key, src)
    ui.shaders = ui.shaders or {}
    if ui.shaders[key] == nil then
        local ok, sh = pcall(love.graphics.newShader, src)
        ui.shaders[key] = ok and sh or false
    end
    return ui.shaders[key] or nil
end

-- Set the living-light shader for the draws that follow (nil when shaders
-- are unavailable). res is the height the wave is measured against.
function ui.livingLight(res)
    local sh = ui.shader("living", ui.LIVING_SHADER)
    if not sh then return nil end
    local calm = settings.reducedMotion
    sh:send("time", calm and 0 or now())
    sh:send("beat", calm and 0 or fx.light.beat)
    sh:send("amount", 1)
    sh:send("res", res or love.graphics.getHeight())
    love.graphics.setShader(sh)
    return sh
end

-- Light rays slanting down through the water from the surface, swaying
-- slowly (as in the Shallows: background.lua), and drawn additive.
-- (Spread across the 16:9 view, between the widened walls; five where the
-- 960-wide title had four.)
ui.REEF_RAYS = { { 250, 42, 0.07 }, { 480, 30, 0.05 }, { 700, 52, 0.06 }, { 900, 34, 0.05 }, { 1080, 26, 0.04 } }
function ui.drawReefRays(alpha)
    local t = settings.reducedMotion and 0 or now()
    local c = hex("#CFF5A6")
    love.graphics.setBlendMode("add")
    for i, r in ipairs(ui.REEF_RAYS) do
        local x0 = r[1] + 40 * math.sin(t * 0.13 + i * 2.1)
        local w = r[2]
        local a = r[3] * (0.75 + 0.25 * math.sin(t * 0.4 + i)) * alpha
        love.graphics.setColor(c[1], c[2], c[3], a)
        love.graphics.polygon("fill", x0, 0, x0 + w, 0, x0 + w - 190, 560, x0 - 190 - w * 0.6, 560)
        love.graphics.setColor(c[1], c[2], c[3], a * 0.5)
        love.graphics.polygon("fill", x0 + w * 0.25, 0, x0 + w * 0.75, 0, x0 + w * 0.6 - 120, 360, x0 - 120, 360)
    end
    love.graphics.setBlendMode("alpha")
end

-- The reef: the art in its water (REEF_SHADER), rays through it, then its
-- living lights (drift_glow, halo and all) through LIVING_SHADER on the
-- music's beat, then a vignette and the near motes for depth.
function ui.drawTitleReef(alpha)
    local bg = ui.firstAnim("bg_title")
    if not bg then return false end
    local f = sprites:frameAt("bg_title", bg, ui.t())
    local e = sprites.entities.bg_title
    local calm = settings.reducedMotion
    -- Centred by its own width (16:9: a 4:3 sheet sits in dark water until
    -- the wider one is drawn; the 427-wide one fills the view).
    local bx = math.floor((VIEW_W - e.w * Sprites.SCALE) / 2)
    if bx > 0 then
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], alpha)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    local sh = ui.shader("reef", ui.REEF_SHADER)
    if sh then
        local scale, offX, offY, scaleY = ui.letterbox()
        local img = e.image
        sh:send("time", calm and 0 or now())
        sh:send("pix", { Sprites.SCALE * scale, Sprites.SCALE * scaleY })
        sh:send("origin", { offX + bx * scale, offY })
        sh:send("caustic", 0.45)
        sh:send("warp", calm and 0 or 1)
        sh:send("texel", { 1 / img:getWidth(), 1 / img:getHeight() })
        love.graphics.setShader(sh)
    end
    sprites:drawTopLeft("bg_title", bg, f, bx, 0, false, alpha)
    love.graphics.setShader()
    ui.drawReefRays(alpha)
    local glow = e.anims[bg].glow
    if glow then
        local L = fx.light
        local s = Sprites.SCALE
        love.graphics.setBlendMode(ui.splitBlend())
        ui.livingLight()
        sprites:drawHalo("bg_title", glow, f, bx + e.ax * s, e.ay * s, false, (0.35 + 0.3 * L.beat + 0.1 * L.body) * alpha)
        sprites:drawTopLeft("bg_title", glow, f, bx, 0, false, (0.75 + 0.25 * math.max(L.beat, L.spark)) * alpha)
        love.graphics.setShader()
        love.graphics.setBlendMode("alpha")
    end
    -- Depth: the edges fall away into the dark.
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.4 * alpha)
    love.graphics.draw(fx.darkTex(), -VIEW_W * 0.25, -VIEW_H * 0.3, 0, VIEW_W * 1.5 / 128, VIEW_H * 1.6 / 128)
    fx.drawMotes()
    return true
end

-- The title card (art/STYLE.md "Title logo", 2026-11-29, drawn by hand in
-- Pixelorama: an anglerfish dangles its lure over the word, and the lure's
-- moving pool of light, baked into drip_glow, lights the letters like prey):
-- the art, then its emissive layer with the baked halo, breathing with the
-- music's beat (fx.light). The halo is kept low (0.25-0.35) so the letters
-- away from the lure stay dark and the pool reads; no RGB-split fringe. In
-- its layer canvas, so the glow is plain alpha there (ui.splitBlend).
ui.LOGO_SMALL = 0.62             -- its scale on the creature screen
ui.LOGO_MENU = 1.45              -- and on the main menu (16:9; was 1.12)
function ui.drawLogo(x, y)
    local f = sprites:frameAt("logo", "drip", ui.t())
    sprites:drawTopLeft("logo", "drip", f, x, y)
    local e = sprites.entities.logo
    local glow = e.anims.drip.glow
    if glow then
        local L = fx.light
        local s = Sprites.SCALE
        love.graphics.setBlendMode(ui.splitBlend())
        ui.livingLight()
        sprites:drawHalo("logo", glow, f, x + e.ax * s, y + e.ay * s, false, 0.25 + 0.10 * L.beat)
        sprites:drawTopLeft("logo", glow, f, x, y, false, 0.88 + 0.12 * math.max(L.beat, L.spark))
        love.graphics.setShader()
        love.graphics.setBlendMode("alpha")
    end
end

-- Settings: a panel over the title or pause screen, its rows in tabs by
-- purpose (2026-12-05, the owner's list for 1.0; the design library: group
-- by purpose, familiar labels, the current tab always in sight, every input
-- able to reach every part): GAME, VIDEO, AUDIO, CONTROLS, ACCESSIBILITY.
-- Tab and Q/E (PageUp/PageDown; a pad's LB/RB; a click) change the tab, the
-- Collection's own keys for its groups. Each row is ui.SETTING[id]: its
-- label, its help line, value() (the text at its right; nil for a button
-- row, drawn centred), and change(dir) (dir 1: right or Enter; -1: left; it
-- returns "nosave" when it saves nothing or plays its own sound).
local function onOff(v) return v and "ON" or "OFF" end
local function pct(v) return string.format("%d%%", math.floor((v or 1) * 100 + 0.5)) end
ui.SETTING = {
    aimAssist = { label = "DASH AIM ASSIST", help = "Your dash bends a little toward the fish most in line with it.",
        value = function() return onOff(settings.aimAssist ~= false) end,
        change = function()
            settings.aimAssist = (settings.aimAssist == false)
            if game then game:setAimAssist(settings.aimAssist) end
        end },
    tips = { label = "TIPS", help = "A short note the first time each part of the game appears.",
        value = function() return onOff(settings.tips ~= false) end,
        change = function()
            settings.tips = (settings.tips == false)
            if not settings.tips then ui.tipNow, ui.tipQueue = nil, {} end
        end },
    credits = { label = "CREDITS", help = "Who made the game, and with what.",
        change = function(dir) if dir == 1 then ui.openCredits() end; return "nosave" end },
    erase = { label = "ERASE PROGRESS",
        help = function()
            if not ui.settingEnabled("erase") then return "Only from the title screen, between runs." end
            if ui.eraseArmed and now() - ui.eraseArmed < 3 then
                return "All Pearls, unlocks, records and cards found go. Press again."
            end
            return "Start afresh: every Pearl, unlock, record and card found. Asks twice."
        end,
        label2 = function() return (ui.eraseArmed and now() - ui.eraseArmed < 3) and "PRESS AGAIN TO ERASE" or nil end,
        enabled = function() return game ~= nil and game.mode == "title" end,
        change = function(dir)
            if dir ~= 1 then return "nosave" end
            if ui.eraseArmed and now() - ui.eraseArmed < 3 then
                ui.eraseArmed = nil
                ui.eraseProgress()
            else
                ui.eraseArmed = now()                        -- (the first press only asks)
                Sound.play("snipercharge")
            end
            return "nosave"
        end },
    fullscreen = { label = "FULLSCREEN", help = "Fill the screen: menus and text grow with it. (F11, Alt+Enter)",
        value = function() return onOff(settings.fullscreen) end,
        change = function() settings.fullscreen = not settings.fullscreen; ui.applyFullscreen() end },
    hudScale = { label = "HUD SCALE", help = "Size of the HUD, footer and in-play messages.",
        value = function() return pct(settings.hudScale) end,
        change = function(dir) settings.hudScale = Settings.stepScale(settings.hudScale, dir) end },
    motion = { label = "MOTION", help = "How much the screen shakes and the cards spring and sway.",
        value = function() return pct(settings.motion) end,
        change = function(dir) settings.motion = Settings.stepMotion(settings.motion, dir) end },
    music = { label = "MUSIC",
        help = function()
            return Settings.musicStyle(settings.music) .. (ui.musicPreview and "  (playing now)" or "  (left/right to hear each)")
        end,
        value = function() return Settings.musicName(settings.music) end,
        change = function(dir)
            -- The next combat song, previewed (unmuffled) while the panel is open.
            settings.music = Settings.stepMusic(settings.music, dir)
            Sound.setCombatSong(settings.music)
            Sound.restartMusic()
            ui.musicPreview = true
        end },
    musicVol = { label = "MUSIC VOLUME", help = "How loud the music plays.",
        value = function() return pct(settings.musicVol) end,
        change = function(dir)
            settings.musicVol = Settings.stepVolume(settings.musicVol, dir)
            Sound.setVolumes(settings.musicVol, settings.sfxVol)
        end },
    sfxVol = { label = "EFFECTS VOLUME", help = "How loud every sound effect plays.",
        value = function() return pct(settings.sfxVol) end,
        change = function(dir)
            settings.sfxVol = Settings.stepVolume(settings.sfxVol, dir)
            Sound.setVolumes(settings.musicVol, settings.sfxVol)
        end },
    rumble = { label = "RUMBLE", help = "Controller: the pad shakes when you are hit, at the Jaw and at big moments.",
        value = function() return onOff(settings.rumble ~= false) end,
        change = function()
            settings.rumble = (settings.rumble == false)
            if settings.rumble then rumble(0.5, 0.5, 0.18)         -- (a taste of it, on a pad)
            elseif lastPad and lastPad:isConnected() then pcall(lastPad.setVibration, lastPad) end
        end },
    reducedMotion = { label = "REDUCED MOTION", help = "No shake, flashes or camera glide; still menus.",
        value = function() return onOff(settings.reducedMotion) end,
        change = function() settings.reducedMotion = not settings.reducedMotion end },
    reduceFlash = { label = "FLASHES", help = "Reduced: softer screen flashes and slower colour changes.",
        value = function() return settings.reduceFlash and "REDUCED" or "FULL" end,
        change = function() settings.reduceFlash = not settings.reduceFlash end },
    shotContrast = { label = "ENEMY SHOTS", help = "How hard enemy shots stand out: darker rings round them, quieter shots of yours.",
        value = function() return Settings.SHOT_CONTRAST[settings.shotContrast or 1] or "STANDARD" end,
        change = function(dir) settings.shotContrast = Settings.stepContrast(settings.shotContrast, dir) end },
    colourblind = { label = "FAMILY COLOURS",
        help = "COLOURBLIND: the seven families in colours chosen to stay apart with every common colour blindness.",
        value = function() return settings.colourblind and "COLOURBLIND" or "STANDARD" end,
        change = function()
            settings.colourblind = not settings.colourblind
            ui.applyFamilyColours()
        end },
    -- The creature's readability (clarity.lua; 2026-12-05, the owner's
    -- pick), each its own switch, on by default; drawn in code (stand-ins).
    creatureMarker = { label = "CREATURE MARKER", help = "A mint outline on your creature over every effect, and a core over shots too. (A trial look.)",
        value = function() return onOff(settings.creatureMarker) end,
        change = function() settings.creatureMarker = not settings.creatureMarker end },
    fadeOwnFx = { label = "YOUR EFFECTS NEAR YOU", help = "Your own pools, bursts, rings and spores thin out close to your creature. Enemy shots never fade. (A trial look.)",
        value = function() return settings.fadeOwnFx and "FADED" or "FULL" end,
        change = function() settings.fadeOwnFx = not settings.fadeOwnFx end },
    chitinPips = { label = "CHITIN AT YOUR CREATURE", help = "Your chitin layers as pips over your creature: faint, lit by a hit or low chitin. (A trial look.)",
        value = function() return onOff(settings.chitinPips) end,
        change = function() settings.chitinPips = not settings.chitinPips end },
    gameSpeed = { label = "GAME SPEED", help = "The whole game slowed, the swarm and you alike: more time to see and react.",
        value = function() return pct(settings.gameSpeed) end,
        change = function(dir) settings.gameSpeed = Settings.stepSpeed(settings.gameSpeed, dir) end },
    back = { label = "BACK", help = "",
        change = function()
            ui.settingsOpen, ui.musicPreview, ui.eraseArmed = false, false, nil
            Sound.play("pickup")
            return "nosave"
        end },
}
-- Full remapping's rows (2026-12-05, the owner's pick for 1.0): KEYBOARD,
-- every play action's key (Enter, then the new key; Esc keeps it; a key
-- another action holds swaps the two: controls.lua Controls.bind), and
-- CONTROLLER, what each play button does (left/right: the dash, the Jaw,
-- YOUR BODY, nothing; the menus keep their own buttons).
function ui.keysToSettings()
    for _, a in ipairs(Controls.KEY_ACTIONS) do settings[Settings.KEY_FIELD[a]] = Controls.keys[a] end
end
for _, a in ipairs(Controls.KEY_ACTIONS) do
    ui.SETTING["key_" .. a] = { label = Controls.KEY_LABELS[a],
        help = (a == "up" or a == "down" or a == "left" or a == "right")
            and "Enter, then the new key (Esc keeps it). The arrows always move too."
            or "Enter, then the new key (Esc keeps it). A key another action has: the two swap.",
        value = function(id)
            if ui.settingsCapture == id then return "PRESS A KEY" end
            return Controls.keyName(Controls.keys[a])
        end,
        change = function(dir, id)
            if dir == 1 then ui.settingsCapture = id end          -- (Enter: the next key pressed is the new one)
            Sound.play("hit", 1.6)
            return "nosave"
        end,
        capture = function(key, scancode)
            if not Controls.bind(a, key, scancode) then return false end
            Controls.applyKeys(Controls.keys)                     -- (the prompts)
            ui.keysToSettings()
            return true
        end }
end
ui.SETTING.keysReset = { label = "RESET KEYS", help = "Every key back to its first: WASD, Shift, Space, P, I, M.",
    change = function(dir)
        if dir ~= 1 then return "nosave" end
        Controls.applyKeys({})
        ui.keysToSettings()
        ui.footerKey = nil
        ui.saveSettings()
        Sound.play("pickup")
        return "nosave"
    end }
for _, b in ipairs(Controls.PAD_BUTTONS) do
    ui.SETTING["pad_" .. b] = {
        label = Controls.PAD_NAMES.xbox[b] .. " / " .. Controls.PAD_NAMES.playstation[b],
        help = "What this button does in play (the menus keep their own).",
        value = function() return Controls.PAD_ACTION_NAMES[Controls.padMap[b]] end,
        change = function(dir)
            Controls.stepPadAction(b, dir)
            settings.padMap = Controls.padMapText(Controls.padMap)
            ui.footerKey = nil                                     -- (the prompts read the new map)
        end }
end
ui.SETTING.padReset = { label = "RESET BUTTONS", help = "Every button back to its first: A and RB dash, B and LB the Jaw, Y YOUR BODY.",
    change = function(dir)
        if dir ~= 1 then return "nosave" end
        Controls.setPadMap({})
        settings.padMap = Controls.padMapText(Controls.padMap)
        ui.footerKey = nil
        ui.saveSettings()
        Sound.play("pickup")
        return "nosave"
    end }

ui.SETTINGS_TABS = {
    { label = "GAME", rows = { "aimAssist", "tips", "credits", "erase", "back" } },
    { label = "VIDEO", rows = { "fullscreen", "hudScale", "motion", "back" } },
    { label = "AUDIO", rows = { "music", "musicVol", "sfxVol", "back" } },
    { label = "KEYBOARD", rows = { "key_up", "key_down", "key_left", "key_right", "key_dash", "key_jaw", "key_pause",
        "key_body", "key_mute", "keysReset", "back" } },
    { label = "CONTROLLER", rows = { "pad_a", "pad_b", "pad_x", "pad_y", "pad_leftshoulder", "pad_rightshoulder",
        "pad_lefttrigger", "pad_righttrigger", "rumble", "padReset", "back" } },
    { label = "ACCESSIBILITY", rows = { "reducedMotion", "reduceFlash", "shotContrast", "colourblind", "gameSpeed",
        "creatureMarker", "fadeOwnFx", "chitinPips", "back" } },
}
ui.SETTINGS_W, ui.SETTINGS_H = 960, 688
ui.SETTINGS_PITCH = 34                    -- a row and the gap under it
ui.SETTINGS_TABS_Y, ui.SETTINGS_ROWS_Y = 70, 122          -- (from the panel's top)
ui.settingsTab = 1
ui.PAD_SETTINGS = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
    a = "return", b = "escape", back = "escape", start = "escape", leftshoulder = "pageup", rightshoulder = "pagedown" }

-- The current tab's rows (ids), and the focused row's id.
function ui.settingsRows() return ui.SETTINGS_TABS[ui.settingsTab].rows end
function ui.settingsFocusId() return ui.settingsRows()[ui.settingsFocus] end
function ui.settingEnabled(id)
    local S = ui.SETTING[id]
    return not (S and S.enabled) or S.enabled()
end

-- The help line under the rows.
function ui.settingHelp(id)
    local S = ui.SETTING[id]
    if not S then return "" end
    if type(S.help) == "function" then return S.help() end
    return S.help or ""
end

function ui.openSettings()
    ui.settingsOpen, ui.settingsFocus, ui.musicPreview, ui.eraseArmed = true, 1, false, nil
    ui.settingsT0 = now()
    Sound.play("pickup")
end

-- Another tab (dir 1: the next), the focus at its top.
function ui.settingsTabStep(dir)
    ui.settingsTab = (ui.settingsTab - 1 + dir) % #ui.SETTINGS_TABS + 1
    ui.settingsFocus, ui.settingsCapture, ui.eraseArmed = 1, nil, nil
    Sound.play("hit", 1.6)
end

function ui.settingValue(id)
    local S = ui.SETTING[id]
    return S and S.value and S.value(id) or nil
end

function ui.changeSetting(id, dir)
    local S = ui.SETTING[id]
    if not S or not ui.settingEnabled(id) then Sound.play("hit", 0.6); return end
    if not S.value and dir ~= 1 then return end             -- (a button row: Enter or a click only)
    if S.change(dir, id) == "nosave" then return end
    ui.saveSettings()
    Sound.play("hit", 1.6)
end

-- Rebinding a key row: the next key pressed becomes it, if it may be bound
-- and is not another action's; Esc keeps the old one.
function ui.captureKey(key, scancode)
    local id = ui.settingsCapture
    ui.settingsCapture = nil
    if key == "escape" then Sound.play("hit", 1.6); return end
    local S = ui.SETTING[id]
    if not (S and S.capture and S.capture(key, scancode)) then
        Sound.play("hit", 0.6)                               -- (refused: a low tick)
        return
    end
    ui.footerKey = nil                                         -- (the prompts read the new keys)
    ui.saveSettings()
    Sound.play("pickup")
end

function ui.settingsKey(key)
    local rows = ui.settingsRows()
    local n = #rows
    if key == "up" or key == "w" then
        ui.settingsFocus, ui.eraseArmed = (ui.settingsFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "down" or key == "s" then
        ui.settingsFocus, ui.eraseArmed = ui.settingsFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "tab" or key == "e" or key == "pagedown" then
        ui.settingsTabStep(1)
    elseif key == "q" or key == "pageup" then
        ui.settingsTabStep(-1)
    elseif key == "left" or key == "a" then
        ui.changeSetting(rows[ui.settingsFocus], -1)
    elseif key == "right" or key == "d" then
        ui.changeSetting(rows[ui.settingsFocus], 1)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.changeSetting(rows[ui.settingsFocus], 1)
    elseif key == "escape" or key == "o" or key == "backspace" then
        ui.settingsOpen, ui.musicPreview, ui.eraseArmed = false, false, nil
        Sound.play("pickup")
    end
end

function ui.drawSettings()
    ui.backdrop("pause", 0.93)
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("settings", x, y, w, h, ui.drawSettingsBody, x, y, nil, 0, ui.pop(ui.settingsT0), 0, 0.6)
end

-- The tabs' boxes (panel-relative to x, y): { x, y, w, h } each, centred
-- in a row.
function ui.settingsTabRects(x, y)
    local pad, gap = 9, 6
    local total = 0
    for _, tb in ipairs(ui.SETTINGS_TABS) do total = total + fonts.hud:getWidth(tb.label) + 2 * pad end
    total = total + gap * (#ui.SETTINGS_TABS - 1)
    local cx, out = x + (ui.SETTINGS_W - total) / 2, {}
    local th = fonts.hud:getHeight() + 12
    for i, tb in ipairs(ui.SETTINGS_TABS) do
        local tw = fonts.hud:getWidth(tb.label) + 2 * pad
        out[i] = { cx, y + ui.SETTINGS_TABS_Y, tw, th }
        cx = cx + tw + gap
    end
    return out
end

function ui.drawSettingsBody(x, y)
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading("SETTINGS", x, y + 34, w, AMBER, CORAL, 3)

    -- The tabs: the current one lit, the rest dim.
    love.graphics.setFont(fonts.hud)
    for i, r in ipairs(ui.settingsTabRects(x, y)) do
        local on = i == ui.settingsTab
        ui.button(on and "focus" or "normal", r[1], r[2], r[3], r[4])
        love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.6))
        love.graphics.printf(ui.SETTINGS_TABS[i].label, r[1], r[2] + math.floor((r[4] - fonts.hud:getHeight()) / 2), r[3], "center")
    end

    local rowW, rowH = w - 120, ui.SETTINGS_PITCH - 4
    local rx = x + 60
    for i, id in ipairs(ui.settingsRows()) do
        local S = ui.SETTING[id]
        local ry = y + ui.SETTINGS_ROWS_Y + (i - 1) * ui.SETTINGS_PITCH
        local focused = ui.settingsFocus == i
        local enabled = ui.settingEnabled(id)
        ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - fonts.hud:getHeight()) / 2)
        love.graphics.setFont(fonts.hud)
        local value = ui.settingValue(id)
        if not value then
            local label = (S.label2 and S.label2()) or S.label
            love.graphics.setColor(tint((S.label2 and S.label2()) and CORAL or IVORY, enabled and 1 or 0.5))
            love.graphics.printf(label, rx, ty, rowW, "center")
        else
            love.graphics.setColor(tint(IVORY, 1))
            love.graphics.print(S.label, rx + 18, ty)
            love.graphics.printf(value, rx, ty, rowW - 46, "right")
            love.graphics.setColor(tint(AMBER, focused and 1 or 0.6))
            love.graphics.print("<", rx + rowW - 46 - fonts.hud:getWidth(value) - 28, ty)
            love.graphics.print(">", rx + rowW - 36, ty)
        end
    end

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.75))
    love.graphics.printf(ui.settingHelp(ui.settingsFocusId()), x + 20, y + h - 112, w - 40, "center")   -- (room for two lines)
    local p = prompts()
    local kb = lastDevice ~= "gamepad"
    local back = kb and "ESC" or p.back
    local tabs = kb and "Q/E" or ((p == Controls.PROMPTS.playstation) and "L1/R1" or "LB/RB")
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf("UP/DOWN  CHOOSE   LEFT/RIGHT  CHANGE   " .. tabs .. "  TAB   " .. back .. "  BACK",
        x + 20, y + h - 56, w - 40, "center")
end

-- The mouse in the settings (2026-12-05: the panel was keys and pad only,
-- though a click opens it): a click on a tab opens it; the row under the
-- pointer takes the focus; a click changes it as Enter does, a click on its
-- "<" (or a right-click) steps it back. A click while a key is being bound
-- keeps the old key, as Esc does. Returns "tab", i or "row", i, dir.
function ui.settingsHit(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    for i, r in ipairs(ui.settingsTabRects(x, y)) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "tab", i end
    end
    local rowW, rowH, rx = w - 120, ui.SETTINGS_PITCH - 4, x + 60
    if vx < rx or vx > rx + rowW then return nil end
    local rows = ui.settingsRows()
    local i = math.floor((vy - (y + ui.SETTINGS_ROWS_Y)) / ui.SETTINGS_PITCH) + 1
    if i < 1 or i > #rows then return nil end
    if vy > y + ui.SETTINGS_ROWS_Y + (i - 1) * ui.SETTINGS_PITCH + rowH then return nil end      -- (the gap under a row)
    local dir = 1
    local value = ui.settingValue(rows[i])
    if value then
        local lx = rx + rowW - 46 - fonts.hud:getWidth(value) - 28    -- (the "<", as drawn)
        if vx >= lx - 10 and vx <= lx + fonts.hud:getWidth("<") + 10 then dir = -1 end
    end
    return "row", i, dir
end

function ui.settingsMouseMoved(mx, my)
    local what, i = ui.settingsHit(mx, my)
    if what == "row" and i ~= ui.settingsFocus and not ui.settingsCapture then
        ui.settingsFocus, ui.eraseArmed = i, nil
        Sound.play("hit", 1.6)
    end
end

function ui.settingsMousePressed(mx, my, button)
    if ui.settingsCapture then
        ui.settingsCapture = nil
        Sound.play("hit", 1.6)
        return
    end
    local what, i, dir = ui.settingsHit(mx, my)
    if not what or (button ~= 1 and button ~= 2) then return end
    if what == "tab" then
        if i ~= ui.settingsTab then ui.settingsTabStep(i - ui.settingsTab) end
        return
    end
    if i ~= ui.settingsFocus then ui.eraseArmed = nil end
    ui.settingsFocus = i
    ui.changeSetting(ui.settingsRows()[i], (button == 2) and -1 or dir)
end

-- Erase progress (the GAME tab's ERASE PROGRESS, asked twice, from the title
-- only; save.lua Save.erase keeps the old profile aside): a fresh profile,
-- and the title set back to its first creature and depth.
function ui.eraseProgress()
    local ok, p = pcall(Save.erase, love.filesystem, os.date("%Y%m%d-%H%M%S"))
    if not ok or not p then Sound.play("hit", 0.6); return end
    ui.discardSavedRun()
    ui.profile = p
    ui.bankedRun, ui.payout = nil, nil
    ui.tipNow, ui.tipQueue = nil, {}
    if game then
        game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
        ui.syncUnlocks()
        if not Creatures.unlocked(ui.profile)[game.creatureId] then game:setCreature(Creatures.ORDER[1]) end
    end
    flash = math.max(flash, 0.3)
    Sound.play("shieldbreak")
    ui.devNote = { text = "PROGRESS ERASED", t0 = now() }
end

-- Credits (the GAME tab's CREDITS; the owner, 2026-12-05: credited as
-- Ulysses Bloom, the studio Ulysses Bloom Studios): a panel over the
-- settings; any key, button or click closes it.
ui.CREDITS = {
    { "REEF REAPER", "big" },
    { "A GAME BY ULYSSES BLOOM", "head" },
    { "ULYSSES BLOOM STUDIOS", "studio" },
    { "" },
    { "MADE WITH", "label" }, { "LOVE, the free 2D game framework (love2d.org), under the zlib licence" },
    { "SOUND EFFECTS", "label" }, { "Kenney's CC0 packs (kenney.nl), processed, and synthesised for the game" },
    { "MUSIC", "label" }, { "Written for the game in Strudel (strudel.cc); the bosses' layers in LMMS (lmms.io)" },
    { "REFERENCE", "label" }, { "Deep-sea photographs in the public domain and under Creative Commons" },
    { "" },
    { "THANK YOU FOR PLAYING", "head" },
}
function ui.openCredits()
    ui.creditsOpen, ui.creditsT0 = true, now()
    Sound.play("pickup")
end
function ui.closeCredits()
    ui.creditsOpen = false
    Sound.play("hit", 1.6)
end

function ui.drawCredits()
    ui.backdrop("pause", 0.96)
    local w, h = 760, 690
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("credits", x, y, w, h, function()
        drawPanel(x, y, w, h)
        local cy = y + 28
        local logo = sprites and sprites:has("studio_logo") and "studio_logo"
        -- (A line's height: its font's, times the lines it wraps to.)
        local function tall(font, text, width)
            local _, lines = font:getWrap(text, width)
            return font:getHeight() * math.max(1, #lines)
        end
        for _, line in ipairs(ui.CREDITS) do
            local text, kind = line[1], line[2]
            if kind == "big" then
                love.graphics.setFont(fonts.big)
                local bh = fonts.big:getHeight()
                ui.heading(text, x, cy + math.floor(bh / 2), w, AMBER, CORAL, 3)
                cy = cy + bh + 34
            elseif kind == "studio" then
                if logo then                                   -- (art job 32: 64 art px, shown 1.5x here)
                    sprites:drawScaled(logo, "idle", 1, x + w / 2, cy + 48, 0, 0.5, 1)
                    cy = cy + 104
                end
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(MINT, 1))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + fonts.hud:getHeight() + 8
            elseif kind == "head" then
                love.graphics.setFont(fonts.mid)
                love.graphics.setColor(tint(IVORY, 1))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.mid, text, w) + 6
            elseif kind == "label" then
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(AMBER, 0.9))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.hud, text, w) + 5      -- (clear of the line under it)
            elseif text == "" then
                cy = cy + 12
            else
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(IVORY, 0.8))
                love.graphics.printf(text, x + 40, cy, w - 80, "center")
                cy = cy + tall(fonts.small, text, w - 80) + 12
            end
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        local p = prompts()
        love.graphics.printf(((lastDevice ~= "gamepad") and "ANY KEY" or p.back) .. "  BACK", x, y + h - 40, w, "center")
    end, nil, nil, nil, 0, ui.pop(ui.creditsT0), 0, 0.6)
end

-- Developer cheats (dev.lua): F1 toggles them; F2-F8 act while they are on,
-- and a legend in the lower left lists them.
function ui.devKey(key)
    local label
    if key == "f2" then
        label = Dev.toggleGod(game)
    elseif key == "f3" then
        label = Dev.clearWave(game)
    elseif key == "f4" then
        label = Dev.nextBoss(game, Game.BOSS_EVERY, Game.LAST_WAVE)
    elseif key == "f5" then
        label = Dev.levelUp(game)
    elseif key == "f6" then
        label = Dev.refill(game)
    elseif key == "f7" then
        label = Dev.hurtBoss(game)
    elseif key == "f8" then
        ui.devSpeed = Dev.nextSpeed(ui.devSpeed or 1)
        label = "SPEED X" .. ui.devSpeed
    elseif key == "f10" then
        ui.devAllCreatures = not ui.devAllCreatures
        ui.syncUnlocks()
        label = ui.devAllCreatures and "ALL CREATURES, ZONES AND SYSTEMS OPEN" or "CREATURE, ZONE AND SYSTEM LOCKS BACK"
    elseif key == "f11" then
        label = Dev.jelly(game)
    elseif key == "f12" then
        -- Both boss reworks, the gulper (the second boss) and the Dread
        -- Squid (the final), from the next of their fights (boss.lua).
        local Boss = require("boss")
        local on = not (Boss.GULPER and Boss.DREAD)
        Boss.GULPER, Boss.DREAD, ui.devReworks = on, on, on
        label = on and "BOSS REWORKS ON: THE GULPER AND THE DREAD SQUID (THEIR NEXT FIGHTS)" or "BOSS REWORKS OFF"
    elseif key == "f9" then
        ui.profile.cores = ui.profile.cores + 500
        pcall(Save.write, love.filesystem, ui.profile)
        label = "+500 PEARLS (" .. ui.profile.cores .. ")"
    else
        return false
    end
    ui.devNote = { text = label or "NOT NOW", t0 = now() }
    Sound.play("pickup", label and 1.4 or 0.7)
    return true
end

function ui.drawDev()
    if not ui.dev then return end
    -- One quiet line just above the footer, clear of the draft's buttons.
    local parts = { "DEV" }
    for _, k in ipairs(Dev.KEYS) do
        local v = ""
        if k.key == "f2" and game.devGod then v = " ON" end
        if k.key == "f8" then v = " X" .. (ui.devSpeed or 1) end
        parts[#parts + 1] = k.key:upper() .. " " .. k.short .. v
    end
    local line = table.concat(parts, "   ")
    love.graphics.setFont(fonts.small)
    local w, lh = fonts.small:getWidth(line), fonts.small:getHeight()
    local x, y = math.floor((VIEW_W - w) / 2), VIEW_H - 52
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
    love.graphics.rectangle("fill", x - 8, y - 4, w + 16, lh + 8)
    love.graphics.setColor(tint(VIOLET, 1))
    love.graphics.print(line, x, y)
    local n = ui.devNote
    if n and now() - n.t0 < 1.6 then
        ui.shadowPrintf(n.text, 0, y - lh - 12, VIEW_W, "center", VIOLET, 1)
    end
    -- The wave's pace as it plays (pacelog.lua), for playtests: its time, the
    -- tail after its last fish set out, the waiting on spawns, kills a
    -- second, the longest stretch without a kill, layers lost.
    local w = game and game.run and game.run.paceCur
    if w then
        local function ms(s) s = math.floor(s + 0.5); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
        local pace = string.format("PACE  WAVE %d %s  TIME %s  TAIL %s  WAIT %s  KILLS/S %.2f  NO-KILL %.0fs  LAYERS %d  LEFT %d",
            w.wave, (w.theme ~= "" and w.theme:upper() or "PLAIN"), ms(w.time), ms(w.tail), ms(w.wait),
            (w.time > 0) and (w.kills / w.time) or 0, w.gap, w.layers, game.budgetLeft or 0)
        local pw = fonts.small:getWidth(pace)
        local px = math.floor((VIEW_W - pw) / 2)
        local py = y - lh - 12 - ((n and now() - n.t0 < 1.6) and (lh + 8) or 0)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
        love.graphics.rectangle("fill", px - 8, py - 4, pw + 16, lh + 8)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.print(pace, px, py)
    end
end

-- Workshop: spend Cores on permanent power (workshop.lua) between runs, from
-- the title or a run's summary. One row per item, then PRESTIGE (open once
-- every item is maxed; it asks for a second press, since it empties the
-- Workshop), then BACK. A purchase saves at once and applies from the next
-- run.
ui.WORKSHOP_W, ui.WORKSHOP_H = 680, 668

-- The creature whose tree the panel shows (each has its own; the user's
-- playtest notes, 2026-11-29), and that tree's rows.
function ui.workshopOrder()
    if ui.workshopCreature == "families" then return Families.ORDER end
    return Workshop.orderFor(ui.workshopCreature or "spitfin")
end

-- The Workshop's pages: each creature's tree, then FAMILIES (the card
-- expansion, bought by family: milestones.lua; the owner's pick, 2026-12-02).
function ui.workshopCycle(cur, step)
    local pages = {}
    for _, id in ipairs(Creatures.ORDER) do pages[#pages + 1] = id end
    pages[#pages + 1] = "families"
    local at = 1
    for i, id in ipairs(pages) do if id == cur then at = i end end
    return pages[(at - 1 + step) % #pages + 1]
end

-- Rows on the page: its items, PRESTIGE (a creature's), BACK.
function ui.workshopRows()
    return #ui.workshopOrder() + ((ui.workshopCreature == "families") and 1 or 2)
end

function ui.buyFamily(i)
    local ok, why = Milestones.buyFamily(ui.profile, Families.ORDER[i])
    if ok then
        pcall(Save.write, love.filesystem, ui.profile)
        ui.syncUnlocks()
        ui.workshopBought, ui.workshopDenied = { row = i, t0 = now() }, nil
        Sound.play("bombready")
    else
        ui.workshopDenied = { row = i, t0 = now(), why = (why == "open") and "open" or "pearls" }
        Sound.play("hit", 0.6)
    end
end

function ui.openWorkshop(creature)
    ui.workshopCreature = creature or (game and game.creatureId) or "spitfin"
    ui.workshopOpen, ui.workshopFocus = true, 1
    ui.workshopT0, ui.workshopBought, ui.workshopDenied, ui.workshopArmed = now(), nil, nil, nil
    Sound.play("pickup")
end

-- The profile changed: save it and hand the next run its Workshop.
function ui.workshopChanged()
    pcall(Save.write, love.filesystem, ui.profile)
    if game then game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile)) end
end

function ui.buyWorkshop(i)
    local ok, why = Workshop.buy(ui.profile, ui.workshopCreature, ui.workshopOrder()[i])
    if ok then
        ui.workshopChanged()
        ui.workshopBought, ui.workshopDenied = { row = i, t0 = now() }, nil
        Sound.play("bombready")
    else
        ui.workshopDenied = { row = i, t0 = now(), why = why }
        Sound.play("hit", 0.6)
    end
end

function ui.prestigeWorkshop(row)
    local c = ui.workshopCreature
    if not Workshop.complete(Workshop.levels(ui.profile, c), c) then
        ui.workshopDenied = { row = row, t0 = now(), why = "incomplete" }
        Sound.play("hit", 0.6)
        return
    end
    local armed = ui.workshopArmed
    if not (armed and now() - armed < 3) then
        ui.workshopArmed = now()                 -- the first press only asks
        Sound.play("snipercharge")
        return
    end
    ui.workshopArmed = nil
    Workshop.prestige(ui.profile, c)
    ui.workshopChanged()
    ui.workshopBought = { row = row, t0 = now() }
    flash = math.max(flash, 0.25)
    Sound.play("wave")
end

function ui.workshopKey(key)
    local n = #ui.workshopOrder()
    local rows = ui.workshopRows()               -- the items, PRESTIGE, BACK
    local families = ui.workshopCreature == "families"
    if key == "left" or key == "a" or key == "right" or key == "d" then
        -- Another page; the focus keeps its place from the bottom (trees
        -- differ in length), so BACK stays put.
        local fromEnd = rows - ui.workshopFocus
        ui.workshopCreature = ui.workshopCycle(ui.workshopCreature, (key == "left" or key == "a") and -1 or 1)
        local m = ui.workshopRows()
        ui.workshopFocus = math.max(1, math.min(m, m - fromEnd))
        ui.workshopArmed, ui.workshopBought, ui.workshopDenied = nil, nil, nil
        Sound.play("hit", 1.6)
    elseif key == "up" or key == "w" or key == "down" or key == "s" then
        local d = (key == "up" or key == "w") and -1 or 1
        ui.workshopFocus = (ui.workshopFocus - 1 + d) % rows + 1
        ui.workshopArmed = nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        local f = ui.workshopFocus
        if f <= n and families then
            ui.buyFamily(f)
        elseif f <= n then
            ui.buyWorkshop(f)
        elseif f == n + 1 and not families then
            ui.prestigeWorkshop(f)
        else
            ui.workshopOpen = false
            Sound.play("pickup")
        end
    elseif key == "escape" or key == "tab" or key == "backspace" then
        ui.workshopOpen = false
        Sound.play("pickup")
    end
end

-- The mouse in the Workshop (2026-12-05, overnight: a click on a creature's
-- UPGRADES opened it, then the mouse did nothing): the row under the pointer
-- takes the focus and a click buys it as Enter does (PRESTIGE asks twice);
-- the "<" and ">" beside the page's name turn the page. Returns "row", i or
-- "page", -1/1 (the layout of ui.drawWorkshopBody and ui.drawFamiliesPage).
function ui.workshopHit(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    local families = ui.workshopCreature == "families"
    if vy >= y + 56 and vy <= y + 68 + fonts.hud:getHeight() then
        local name = families and "THE FAMILIES" or Creatures.get(ui.workshopCreature or "spitfin").name:upper()
        local nameW, arrowW = fonts.hud:getWidth(name), fonts.hud:getWidth("<")
        local lx, gx = x + w / 2 - nameW / 2 - 34, x + w / 2 + nameW / 2 + 20
        if vx >= lx - 14 and vx <= lx + arrowW + 14 then return "page", -1 end
        if vx >= gx - 14 and vx <= gx + arrowW + 14 then return "page", 1 end
        return nil
    end
    local n, top, gap = #ui.workshopOrder(), y + 120, 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW, rx = w - 100, x + 50
    if vx < rx or vx > rx + rowW or vy < top then return nil end
    local i = math.floor((vy - top) / (rowH + gap)) + 1
    if i > ui.workshopRows() or vy > top + (i - 1) * (rowH + gap) + rowH then return nil end
    return "row", i
end

function ui.workshopMouseMoved(mx, my)
    local what, i = ui.workshopHit(mx, my)
    if what == "row" and i ~= ui.workshopFocus then
        ui.workshopFocus, ui.workshopArmed = i, nil
        Sound.play("hit", 1.6)
    end
end

function ui.workshopMousePressed(mx, my, button)
    if button ~= 1 then return end
    local what, i = ui.workshopHit(mx, my)
    if what == "page" then
        ui.workshopKey((i < 0) and "left" or "right")
    elseif what == "row" then
        if i ~= ui.workshopFocus then ui.workshopFocus, ui.workshopArmed = i, nil end
        ui.workshopKey("return")
    end
end

function ui.drawWorkshop()
    ui.backdrop("pause", 0.93)
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("workshop", x, y, w, h, ui.drawWorkshopBody, x, y, nil, 0, ui.pop(ui.workshopT0), 0, 0.6)
end

-- The Workshop's FAMILIES page: each family's expansion cards, open or for
-- Pearls (milestones.lua), in the creature pages' layout.
function ui.drawFamiliesPage(x, y)
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading("WORKSHOP", x, y + 34, w, AMBER, CORAL, 3)
    local prof = ui.profile
    love.graphics.setFont(fonts.hud)
    local title = "THE FAMILIES"
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf(title, x, y + 62, w, "center")
    local nameW = fonts.hud:getWidth(title)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.print("<", x + w / 2 - nameW / 2 - 34, y + 62)
    love.graphics.print(">", x + w / 2 + nameW / 2 + 20, y + 62)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf(string.format("%d PEARLS", prof.cores), x, y + 94, w, "center")
    local order = Families.ORDER
    local n = #order
    local top, gap = y + 120, 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW, rx = w - 100, x + 50
    for i = 1, n + 1 do
        local ry = top + (i - 1) * (rowH + gap)
        local focused = ui.workshopFocus == i
        ui.button(focused and "focus" or "normal", rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - fonts.hud:getHeight()) / 2)
        love.graphics.setFont(fonts.hud)
        if i == n + 1 then
            love.graphics.setColor(tint(IVORY, 1))
            love.graphics.printf("BACK", rx, ty, rowW, "center")
        else
            local fam = order[i]
            local c = ui.TAG_COLOR[fam] or IVORY
            love.graphics.setColor(c[1], c[2], c[3], 1)
            love.graphics.print(Families.NAME[fam]:upper(), rx + 18, ty)
            love.graphics.setFont(fonts.small)
            local drop = fonts.pixel and 6 or 2
            if Milestones.familyOpen(prof, fam) then
                love.graphics.setColor(tint(MINT, 0.85))
                love.graphics.printf("OPEN", rx, ty + drop, rowW - 18, "right")
            else
                local afford = prof.cores >= Milestones.EXPANSION_PRICE
                love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.6))
                love.graphics.printf(Milestones.EXPANSION_PRICE .. " PEARLS", rx, ty + drop, rowW - 18, "right")
            end
            love.graphics.setColor(tint(IVORY, 0.6))
            love.graphics.printf(Milestones.familySize(fam) .. " CARDS", rx, ty + drop, rowW / 2 + 40, "right")
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        end
    end
    local f = ui.workshopFocus
    local help, hc = "", IVORY
    local denied = ui.workshopDenied
    if denied and denied.row == f and now() - denied.t0 < 1.2 then
        help, hc = (denied.why == "open") and "ALREADY OPEN." or "NOT ENOUGH PEARLS.", CORAL
    elseif f <= n then
        local fam = order[f]
        local name = Families.NAME[fam]
        if Milestones.familyOpen(prof, fam) then
            help = name .. "'s " .. Milestones.familySize(fam) .. " expansion cards are in the shop."
        else
            help = "Adds " .. name .. "'s " .. Milestones.familySize(fam) .. " expansion cards to the shop. Or grow "
                .. name .. " to rank " .. Milestones.EXPANSION_RANK .. " in a run (your best: "
                .. ((prof.famBest or {})[fam] or 0) .. ")."
        end
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(hc, 0.8))
    love.graphics.printf(help, x + 20, top + (n + 2) * (rowH + gap) + 8, w - 40, "center")
    local p = prompts()
    local back = (lastDevice == "keyboard") and "ESC" or p.back
    local switch = (lastDevice == "keyboard") and "LEFT/RIGHT" or "D-PAD"
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf(switch .. "  PAGE   " .. p.take .. "  BUY   " .. back .. "  BACK",
        x + 20, y + h - 40, w - 40, "center")
end

-- A short colour wash over a row that fades over 0.5 s (a purchase, a refusal).
function ui.rowWash(mark, i, c, rx, ry, rw, rh)
    if not (mark and mark.row == i) then return end
    local k = (now() - mark.t0) / 0.5
    if k >= 1 then return end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(c[1], c[2], c[3], 0.4 * (1 - k))
    love.graphics.rectangle("fill", rx, ry, rw, rh)
    love.graphics.setBlendMode("alpha")
end

function ui.drawWorkshopBody(x, y)
    if ui.workshopCreature == "families" then return ui.drawFamiliesPage(x, y) end
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading("WORKSHOP", x, y + 34, w, AMBER, CORAL, 3)
    local prof = ui.profile
    local c = ui.workshopCreature or "spitfin"
    local order = ui.workshopOrder()
    local levels = Workshop.levels(prof, c)
    local prestige = Workshop.prestigeOf(prof, c)
    -- Whose tree: < NAME >, then the Pearls and its prestige.
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf(Creatures.get(c).name:upper(), x, y + 62, w, "center")
    local nameW = fonts.hud:getWidth(Creatures.get(c).name:upper())
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.print("<", x + w / 2 - nameW / 2 - 34, y + 62)
    love.graphics.print(">", x + w / 2 + nameW / 2 + 20, y + 62)
    love.graphics.setFont(fonts.small)
    local head = string.format("%d PEARLS", prof.cores)
    if prestige > 0 then
        head = head .. string.format("      PRESTIGE %d  (+%d%% POWER)", prestige,
            math.floor(((1 + Workshop.PRESTIGE_POWER) ^ prestige - 1) * 100 + 0.5))
    end
    love.graphics.printf(head, x, y + 94, w, "center")

    -- Rows fit the tree: its signature items, the shared eight, PRESTIGE, BACK.
    local n = #order
    local top = y + 120
    local gap = 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW = w - 100
    local rx = x + 50
    local complete = Workshop.complete(levels, c)
    local armed = ui.workshopArmed and now() - ui.workshopArmed < 3
    local labelDrop = fonts.pixel and 6 or 2
    for i = 1, n + 2 do
        local ry = top + (i - 1) * (rowH + gap)
        local focused = ui.workshopFocus == i
        local enabled = (i ~= n + 1) or complete
        ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - fonts.hud:getHeight()) / 2)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(tint(IVORY, enabled and 1 or 0.6))
        if i == n + 2 then
            love.graphics.printf("BACK", rx, ty, rowW, "center")
        elseif i == n + 1 then
            local label = armed and "PRESS AGAIN TO RESET" or "PRESTIGE"
            love.graphics.setColor(tint(armed and CORAL or (complete and AMBER or IVORY), enabled and 1 or 0.6))
            love.graphics.printf(label, rx, ty, rowW, "center")
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        else
            local id = order[i]
            local lv, max = Workshop.level(levels, id), Workshop.max(id)
            local cost = Workshop.nextCost(levels, id)
            local afford = cost and prof.cores >= cost
            -- This creature's own items in amber, the shared eight in ivory.
            if Workshop.DEFS[id].signature then love.graphics.setColor(tint(AMBER, 1)) end
            love.graphics.print(Workshop.DEFS[id].name:upper(), rx + 18, ty)
            -- Levels as pips, right to left from the price; the next one
            -- pulses when it is affordable.
            -- The pips end clear of the widest price ("000 PEARLS": the
            -- currency's name grew from CORES).
            local pipEnd = rx + rowW - 18 - fonts.small:getWidth("000 PEARLS") - 22
            for k = 1, max do
                local kind = (k <= lv) and "filled" or ((k == lv + 1 and afford) and "next" or "empty")
                ui.pip(kind, pipEnd - (max - k) * 24, ry + rowH / 2)
            end
            love.graphics.setFont(fonts.small)
            if not cost then
                love.graphics.setColor(tint(MINT, 0.85))
                love.graphics.printf("MAXED", rx, ty + labelDrop, rowW - 18, "right")
            else
                love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.6))
                love.graphics.printf(cost .. " PEARLS", rx, ty + labelDrop, rowW - 18, "right")
            end
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        end
    end

    -- The focused row's effect, or why it was refused.
    local f = ui.workshopFocus
    local help, hc = "", IVORY
    local denied = ui.workshopDenied
    if denied and denied.row == f and now() - denied.t0 < 1.2 then
        help, hc = (denied.why == "maxed") and "FULLY GROWN."
            or ((denied.why == "incomplete") and "MAX EVERY ITEM FIRST." or "NOT ENOUGH PEARLS."), CORAL
    elseif f <= n then
        help = Workshop.DEFS[order[f]].text
    elseif f == n + 1 then
        local pct = math.floor(Workshop.PRESTIGE_POWER * 100 + 0.5)
        local who = Creatures.get(c).name
        help = complete and ("Empty the " .. who .. "'s tree for a permanent +" .. pct .. "% damage and meat. It stacks.")
            or ("Max every item, then empty the " .. who .. "'s tree for a permanent +" .. pct .. "% damage and meat.")
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(hc, 0.8))
    love.graphics.printf(help, x + 20, top + (n + 2) * (rowH + gap) + 8, w - 40, "center")
    local p = prompts()
    local back = (lastDevice == "keyboard") and "ESC" or p.back
    local switch = (lastDevice == "keyboard") and "LEFT/RIGHT" or "D-PAD"
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf(switch .. "  CREATURE   " .. p.take .. "  BUY   " .. back .. "  BACK",
        x + 20, y + h - 40, w - 40, "center")
end

local function drawOverlay(state)
    local mode = state.mode
    if mode == "title" then
        if ui.menu == "main" then
            ui.drawMainMenu(state)
        else
            drawTitle(state)
            ui.drawCorners()
        end
    elseif mode == "playing" and ui.titleOutT0 then
        -- The first moments of a run from the title: the title slides away.
        local k = (now() - ui.titleOutT0) / ui.TITLE_OUT
        if k >= 1 then
            ui.titleOutT0 = nil
        else
            drawTitle(state, 1 - (1 - k) ^ 3)
            drawPlayer(state)                    -- the creature stays in front as the title goes
        end
    elseif mode == "paused" then
        ui.drawPauseMenu(state)
    elseif mode == "gameover" or mode == "victory" then
        drawSummary(state)
    elseif mode == "waveclear" then
        -- After a boss falls the panel waits, so its break-up plays uncovered.
        if now() - (fx.bossFellAt or -9) >= fx.BOSS_PANEL_DELAY then drawWaveClear(state) end
    elseif mode == "draft" then
        drawDraft(state)
    elseif mode == "tide" then
        ui.drawTide(state)
    elseif mode == "descent" then
        ui.drawDescent(state)
    elseif mode == "shop" then
        ui.drawShop(state)
    end
    ui.drawFusion(state)                             -- a fusion's fanfare, over the screen
    if ui.collection.open then ui.drawCollection() end
    if ui.settingsOpen then ui.drawSettings() end
    if ui.creditsOpen then ui.drawCredits() end
    if ui.workshopOpen then ui.drawWorkshop() end
end

-- A fusion's fanfare (the owner, 2026-12-04: "there should be an animation
-- with a lot of fanfare when this happens"; their pick: a full-screen
-- moment). The screen dims; the two cards fly in from the sides, circle each
-- other faster and tighter as the charge builds, and crash in a white flash
-- and a burst of their families' colours; the fused card pops up, its
-- partner stacked behind it, under FUSION and the duo's name, with the two
-- cards' names and the duo's rule. A press before the crash goes to the
-- crash; after it, ends it. One at a time (ui.fuseShow, a queue).
ui.FUSE = { fly = 0.55, orbit = 0.75, hold = 2.2, w = 168, h = 224, cy = 336 }
ui.fuseShow, ui.fuseBits = {}, {}
function ui.queueFusion(e)
    ui.fuseShow[#ui.fuseShow + 1] = { duo = e.duo, a = e.a, b = e.b, slot = e.slot }
end
function ui.fusionActive() return ui.fuseShow[1] ~= nil end
function ui.fusionSkip()
    local f = ui.fuseShow[1]
    if not (f and f.t0) then return f ~= nil end
    local F = ui.FUSE
    local t, crash = now() - f.t0, F.fly + F.orbit
    if t < 0.25 then return true end                 -- (a press as it opens: kept from skipping it)
    if t < crash then f.t0 = now() - crash
    else table.remove(ui.fuseShow, 1); ui.fuseBits = {} end
    return true
end
-- Its pixels: art-pixel squares flung out and fading.
function ui.fuseBitsAt(x, y, n, colors, speed)
    for _ = 1, n do
        local a = math.random() * 2 * math.pi
        local v = speed * (0.35 + 0.65 * math.random())
        ui.fuseBits[#ui.fuseBits + 1] = { x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v,
            c = colors[math.random(#colors)], life = 0.5 + 0.6 * math.random(), t = 0 }
    end
end
function ui.drawFusion(state)
    local f = ui.fuseShow[1]
    if not (f and state) then return end
    local Fuse = require("fuse")
    local D = Fuse.DUOS[f.duo]
    if not D then table.remove(ui.fuseShow, 1); return end
    local F = ui.FUSE
    if not f.t0 then
        f.t0 = now()
        Sound.play("jelly_charge", 0.8)
    end
    local t, crash = now() - f.t0, F.fly + F.orbit
    if t >= crash + F.hold then
        table.remove(ui.fuseShow, 1)
        ui.fuseBits = {}
        return
    end
    local motion = not settings.reducedMotion
    local ca, cb = ui.TAG_COLOR[D.fams[1]] or AMBER, ui.TAG_COLOR[D.fams[2]] or MINT
    local cx, cy, cw, ch = VIEW_W / 2, F.cy, F.w, F.h
    local dim = math.min(1, t / 0.3) * math.min(1, (crash + F.hold - t) / 0.35)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.88 * dim)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    local sx, sy = 0, 0
    if motion and t >= crash and t < crash + 0.45 then
        local k = 1 - (t - crash) / 0.45
        sx, sy = (math.random() * 2 - 1) * 12 * k, (math.random() * 2 - 1) * 12 * k
    end
    love.graphics.push()
    love.graphics.translate(sx, sy)
    local function card(id, key, x, y, rot, sc, alpha, whole)
        local part = SH.Body.slot(id)
        SH.drawCard(state, key, id, Pool.tier(state, id), state.variants and state.variants[id], x - cw / 2, y - ch / 2,
            cw, ch, part and SH.Body.NAME[part]:upper() or "MAW", ui.TAG_COLOR[Families.of(id)],
            { rot = rot, sc = sc or 1, lift = 0.6, alpha = alpha or 1, single = not whole })
    end
    local dt = love.timer.getDelta()
    if t < crash then
        local ax, ay, bx, by, rot
        if t < F.fly then
            local k = 1 - (1 - t / F.fly) ^ 3
            ax, bx = -cw + (cx - 190 + cw) * k, VIEW_W + cw - (VIEW_W + cw - cx - 190) * k
            ay, by, rot = cy, cy, (1 - k) * 0.5
        else
            local k = (t - F.fly) / F.orbit
            local ang = math.pi * 3.5 * k * k
            local r = 190 * (1 - k) ^ 1.4
            ax, ay = cx - math.cos(ang) * r, cy - math.sin(ang) * r * 0.45
            bx, by = cx + math.cos(ang) * r, cy + math.sin(ang) * r * 0.45
            rot = 0.35 * math.sin(ang)
            if motion then
                ui.fuseBitsAt(ax, ay, 2, { ca }, 60)
                ui.fuseBitsAt(bx, by, 2, { cb }, 60)
            end
            -- The charge: a light growing between them.
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, 0.5 * k)
            love.graphics.draw(fx.glowTex(), cx, cy, 0, (40 + 160 * k) / 32, (40 + 160 * k) / 32, 16, 16)
            love.graphics.setBlendMode("alpha")
        end
        card(f.a, "fuse:a", ax, ay, rot)
        card(f.b, "fuse:b", bx, by, -rot)
    else
        if not f.crashed then
            f.crashed = true
            Sound.play("bossdeath", 0.7)
            Sound.play("levelup", 1)
            ui.fuseBitsAt(cx, cy, motion and 110 or 30, { ca, cb, IVORY, AMBER }, 520)
            rumble(1.0, 1.0, 0.35)
        end
        local k = t - crash
        local pop = motion and (1 + 0.3 * math.exp(-k * 6) * math.cos(k * 16)) or 1
        love.graphics.setBlendMode("add")
        love.graphics.setColor(ca[1], ca[2], ca[3], 0.35)
        love.graphics.draw(fx.glowTex(), cx - 30, cy, 0, 300 / 32, 300 / 32, 16, 16)
        love.graphics.setColor(cb[1], cb[2], cb[3], 0.35)
        love.graphics.draw(fx.glowTex(), cx + 30, cy, 0, 300 / 32, 300 / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        card(f.a, "fuse:ab", cx, cy, 0, pop, 1, true)                    -- (the one combined card)
        ui.lumenRim(cx, cy, cw * pop + 18, ch * pop + 18, 1)
        local ta = math.min(1, k / 0.3)
        love.graphics.setFont(fonts.mid)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], ta)
        love.graphics.printf("FUSION", 0, 70, VIEW_W, "center")
        love.graphics.setFont(fonts.big)
        ui.heading(D.name:upper(), 0, 100, VIEW_W, ca, cb, 4)
        love.graphics.setFont(fonts.small)
        ui.shadowPrintf(Pool.def(f.a).name:upper() .. "  +  " .. Pool.def(f.b).name:upper(), 0, cy + ch / 2 + 26,
            VIEW_W, "center", IVORY, 0.85 * ta)
        love.graphics.setFont(fonts.body)
        ui.shadowPrintf(D.text, VIEW_W / 2 - 320, cy + ch / 2 + 54, 640, "center", MINT, ta)
        if k > 1.0 then
            love.graphics.setFont(fonts.small)
            ui.shadowPrintf("ANY KEY", 0, VIEW_H - FOOT_H - 34, VIEW_W, "center", IVORY, 0.5 + 0.3 * ui.wave(2))
        end
    end
    -- Its pixels.
    for i = #ui.fuseBits, 1, -1 do
        local b = ui.fuseBits[i]
        b.t = b.t + dt
        if b.t >= b.life then
            table.remove(ui.fuseBits, i)
        else
            b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
            b.vx, b.vy = b.vx * (1 - 2.5 * dt), b.vy * (1 - 2.5 * dt)
            love.graphics.setColor(b.c[1], b.c[2], b.c[3], 1 - b.t / b.life)
            love.graphics.rectangle("fill", math.floor(b.x / 3) * 3, math.floor(b.y / 3) * 3, 3, 3)
        end
    end
    love.graphics.pop()
    -- The crash's white flash (softer with reduced flashes).
    if t >= crash and t < crash + 0.4 then
        local a = (1 - (t - crash) / 0.4) * (settings.reduceFlash and 0.3 or 0.9)
        if not motion then a = a * 0.5 end
        love.graphics.setColor(1, 1, 1, a)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
end

-- LOVE callbacks -----------------------------------------------------------
-- The studio's splash at boot (2026-12-05, the owner: Ulysses Bloom
-- Studios, its logo art job 32): the logo blooming over the wordmark, about
-- 2.4 s, fading in and out over the title; any key, click or button skips
-- it (that press does nothing else). The tools that drive the game clear it
-- after loading (ui.splash = nil: the screen walk, the benchmark).
ui.SPLASH = { IN = 0.35, HOLD = 1.6, OUT = 0.45, FPS = 10 }
function ui.skipSplash()
    local S = ui.SPLASH
    local t = now() - ui.splash.t0
    if t < S.IN + S.HOLD then ui.splash.t0 = now() - (S.IN + S.HOLD) end      -- (straight to its fade)
end
function ui.updateSplash()
    local S = ui.SPLASH
    if ui.splash and now() - ui.splash.t0 >= S.IN + S.HOLD + S.OUT then ui.splash = nil end
end
function ui.drawSplash()
    local S = ui.SPLASH
    local t = now() - ui.splash.t0
    local fadeOut = math.max(0, math.min(1, (t - S.IN - S.HOLD) / S.OUT))
    local a = math.min(1, t / S.IN) * (1 - fadeOut)                  -- (its content)
    local W, H = love.graphics.getDimensions()
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setColor(BG[1], BG[2], BG[3], 1 - fadeOut)          -- (the title stays hidden until the fade)
    love.graphics.rectangle("fill", 0, 0, W, H)
    local scale, offX, offY, scaleY = ui.letterbox()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scaleY)
    local cy = VIEW_H / 2 + 10
    if sprites and sprites:has("studio_logo") then
        local anim = sprites:has("studio_logo", "bloom") and "bloom" or "idle"
        local n = #sprites.entities.studio_logo.anims[anim].quads
        local f = math.min(n, math.floor(math.max(0, t - S.IN * 0.5) * S.FPS) + 1)   -- (the flower opens once)
        sprites:drawScaled("studio_logo", anim, f, VIEW_W / 2, VIEW_H / 2 - 60, 0, 1, a)
        cy = VIEW_H / 2 + 80
    end
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(IVORY, a))
    love.graphics.printf("ULYSSES BLOOM STUDIOS", 0, cy, VIEW_W, "center")
    love.graphics.pop()
end

function love.load()
    love.graphics.setBackgroundColor(VOID[1], VOID[2], VOID[3], 1)
    love.graphics.setDefaultFilter("nearest", "nearest")
    -- The window's and taskbar's icon, once drawn (art job 30); till then LOVE's.
    if love.filesystem.getInfo("assets/sprites/app_icon.png") then
        local ok, icon = pcall(love.image.newImageData, "assets/sprites/app_icon.png")
        if ok then pcall(love.window.setIcon, icon) end
    end

    background = Background.new(ART_W, ART_H, ART_SCALE)
    fx.buildMotes()
    Effects.clear()
    releaseAllKeys()
    Sound.init()

    local err
    sprites, err = Sprites.load()
    Effects.sprites = sprites
    -- The jellyfish boss's geometry from its art (jelly.lua useArt).
    pcall(function() require("jelly").useArt(love.filesystem.load("assets/sprites/manifest.lua")()) end)
    if not sprites then
        print("Sprites unavailable, drawing shapes instead: " .. tostring(err))
    end
    buildFonts()
    ui.loadSettings()
    ui.loadProfile()

    -- A controller already plugged in sets the prompts from the start.
    if love.joystick then
        for _, js in ipairs(love.joystick.getJoysticks()) do
            if js:isGamepad() then useGamepad(js) end
        end
    end

    game = Game.new()
    game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
    ui.syncUnlocks()
    prevMode = game.mode
    acc = 0
    ui.splash = { t0 = now() }                         -- (the studio's splash: ui.drawSplash)
    ui.checkSavedRun()                                 -- (CONTINUE on the title)
end

local function updateBank(dt)
    local b = 0
    local v = game and game.player and game.player.bank or 0
    if v < -0.2 then b = -1 elseif v > 0.2 then b = 1 end
    if b ~= bankDir then
        bankDir, bankTime = b, 0
    else
        bankTime = bankTime + dt
    end
end

-- The real time each screen takes (pacelog.lua observe): the one place the
-- screens are watched, once a frame; wall-clock, not the game's time.
function ui.paceScreen()
    ui.paceWatch = ui.paceWatch or {}
    require("pacelog").observe(ui.paceWatch, game, ui.body.open, love.timer.getTime())
    -- (the F1 cheats, and what they leave on: the run's row says so)
    if ui.dev or ui.devAllCreatures or ui.devReworks or (game and game.devGod) then require("pacelog").cheat(game) end
end

function love.update(dt)
    -- A store's overlay opening pauses play, as losing focus does (platform.lua).
    if require("platform").update(dt) then love.focus(false) end
    ui.paceScreen()
    if dt > MAX_FRAME_DT then dt = MAX_FRAME_DT end
    if game and game.mode ~= ui.lastMode then
        if ui.lastMode == "title" and game.mode == "playing" then ui.titleToRun() end
        ui.lastMode, ui.modeT0 = game.mode, now()
        -- Every summary opens on HUNT AGAIN (a MAIN MENU picked last time
        -- must not stay focused).
        if game.mode == "gameover" or game.mode == "victory" then ui.summaryFocus = 1 end
        if game.mode == "paused" then ui.openPause() end
        if game.mode == "tide" then ui.tideFocus = 1 end           -- Calm Waters, the safe default
        if game.mode == "descent" then ui.descentFocus = 1 end
        ui.tipsForScreen(game)
    end
    ui.updateTips(dt)
    ui.spin = ui.spin + (0.4 - ui.spin) * math.min(1, dt * 1.5)
    if game then
        -- The HUD score rolls up to the real one.
        local target = math.max(0, math.floor(game.score or 0))
        if settings.reducedMotion or target < fx.scoreShown then
            fx.scoreShown = target
        else
            fx.scoreShown = fx.scoreShown + math.max(1, (target - fx.scoreShown) * math.min(1, dt * 10))
            if fx.scoreShown > target then fx.scoreShown = target end
        end
    end

    local fxDt = (game and game.mode == "rescue") and dt * RESCUE_FX_SPEED or dt
    Effects.update(fxDt)
    if sprites then Effects.updateSprites(fxDt) end
    fx.updateChunks(fxDt)
    flash = math.max(0, flash - dt * 2.0)
    if background then background:update(dt, fxDt) end
    updateGhosts(fxDt)
    ui.updateTitleSwim(dt)
    ui.updateWin(dt)                                   -- the creature window's openness (every screen's)
    ui.updateMenus(dt)
    fx.updateSwim(dt)
    fx.updateMotes(dt)
    fx.updateDashBar(dt)
    Effects.update(dt, Effects.ui)
    fx.trauma = math.max(0, fx.trauma - dt * 1.5)
    fx.hitstopCool = math.max(0, fx.hitstopCool - dt)
    fx.barPop = math.max(0, fx.barPop - dt * 3)
    fx.lvPop = math.max(0, fx.lvPop - dt * 2.5)
    fx.levelGlow = math.max(0, fx.levelGlow - dt / 1.1)
    for i = #fx.levelTexts, 1, -1 do
        if now() - fx.levelTexts[i].t0 > fx.LEVEL_TEXT_TIME then table.remove(fx.levelTexts, i) end
    end
    for a, f in pairs(fx.hitFlash) do
        f = f - dt
        fx.hitFlash[a] = (f > 0) and f or nil
    end
    for i = #fx.morsels, 1, -1 do
        local mo = fx.morsels[i]
        mo.t = mo.t + dt
        if mo.t >= fx.MORSEL_TIME then
            table.remove(fx.morsels, i)
            fx.barPop = math.min(1, fx.barPop + 0.35)
        end
    end
    for i = 1, DRAFT_ROW do
        local target = (draftUI.focus == i) and 1 or 0
        draftUI.lift[i] = draftUI.lift[i] + (target - draftUI.lift[i]) * math.min(1, dt * 14)
        draftUI.pulse[i] = math.max(0, draftUI.pulse[i] - dt * 3.5)
    end

    if not game then return end

    -- The camera glides toward the world's scale (a molt pulls it back).
    local targetScale = (game.mode == "title") and 1 or ((game.world and game.world.scale) or 1)
    fx.viewScale = fx.viewScale + (targetScale - fx.viewScale) * math.min(1, dt * 1.6)
    if settings.reducedMotion then fx.viewScale = targetScale end
    if math.abs(fx.viewScale - targetScale) < 0.0005 then fx.viewScale = targetScale end
    -- CHITIN AT YOUR CREATURE's flash and light count down in every mode
    -- (never frozen in the meat collection: tests/test_clear.lua).
    Clarity.stepPips(fx.pips, dt, game.shields or 0, (game.stats and game.stats.shieldMax) or 0)

    -- The water descends with the run (the title stays in the shallows).
    local depth = (game.mode == "title") and 1 or Waves.sector(game.wave)
    if background then background:glide(dt, depth) end

    -- A mode change (start, pause, wave clear, game over) invalidates any time
    -- carried over from the previous mode, so the new mode never inherits it.
    if game.mode ~= prevMode then
        acc = 0
        if game.mode == "playing" and (prevMode == "title" or prevMode == "gameover") then
            if not ui.resuming then ui.discardSavedRun() end          -- (a new run: no older run to continue)
            ui.resuming = nil
            Effects.clear()
            flash, dashFx, fx.ghosts, fx.chunks = 0, nil, {}, {}
            -- A new run starts at its own size, water and light, not gliding
            -- back from the last run's depth (the owner's report, 2026-12-03:
            -- HUNT AGAIN after a deep run drew the arena shrunk, the camera
            -- easing back over 2-3 s and the water's colour over about 6).
            fx.viewScale = (game.world and game.world.scale) or 1
            fx.pips = Clarity.newPips()                               -- (a new run's chitin: no crack carried over)
            if background then background:snap(Waves.sector(game.wave)) end
            fx.ambient = nil
            Sound.restartMusic()
        end
        prevMode = game.mode
    end
    -- The settings panel previews a combat song just chosen there.
    -- The run's depth darkens the music (0 on the title and its previews).
    local depth = (game and game.mode ~= "title" and game.wave and not (ui.settingsOpen and ui.musicPreview))
        and (Waves.sector(game.wave) - 1) or 0
    Sound.loop("crackle", fx.crackleLevel(game))
    Sound.loop("heartbeat", fx.heartLevel(game))
    Sound.update(dt, (ui.settingsOpen and ui.musicPreview) and "preview" or (game and game.mode), depth,
        game and game.boss and game.boss.kind)
    fx.updateLight()
    fx.updateTide(dt)
    comboPop = math.max(0, comboPop - dt * 3)
    ui.updateSplash()

    -- A trigger the pad's map gives YOUR BODY (pollGamepads).
    if pending.body then
        pending.body = false
        if (game.mode == "playing" or game.mode == "waveclear") and not ui.body.open then ui.openBody() end
    end
    if game.mode == "paused" then
        pending.dash, pending.bomb = false, false
        return
    end


    -- A freeze frame: the world holds still for a heartbeat after a big hit.
    if fx.hitstop > 0 then
        fx.hitstop = fx.hitstop - dt
        acc = 0
        updateBank(dt)
        return
    end

    acc = acc + dt * ((ui.dev and ui.devSpeed) or 1)     -- the dev speed cheat
        * (settings.gameSpeed or 1)                       -- (GAME SPEED, accessibility: settings.lua)
    -- Keyboard wins when both are in use; otherwise the gamepad steers.
    local padX, padY = pollGamepads()
    if game.mode == "draft" then
        -- The keyboard moves the draft focus by key presses; the stick and
        -- D-pad move it here.
        syncDraftUI()
        draftUI.age = draftUI.age + dt
        updateDraftNav(dt, padX, padY)
    end
    if game.mode == "shop" then
        ui.shopUpdate(dt, padX, padY)
        ui.inShop = true
    elseif ui.inShop then
        ui.inShop, toast = false, nil                  -- the shop's last line stays in the shop
        fx.inPlace = nil
    end
    local kx = axis(keys.leftArrow or keys.leftA, keys.rightArrow or keys.rightD)
    local ky = axis(keys.upArrow or keys.upW, keys.downArrow or keys.downS)
    if kx ~= 0 or ky ~= 0 then
        input.moveX, input.moveY = kx, ky
    else
        input.moveX, input.moveY = padX, padY
    end
    input.dash, input.bomb = pending.dash, pending.bomb
    local steps = 0
    while acc >= FIXED_DT and steps < MAX_STEPS do
        acc = acc - FIXED_DT
        steps = steps + 1

        ui.steerHandoff(input)
        -- Events raised between ticks (a choice on a screen: the tide, the
        -- shop's leaving) are handled now, before the tick clears the list;
        -- they were lost (the risky tide's toast never showed).
        local early = game.events
        if early then
            for i = 1, #early do handleEvent(early[i]) end
        end
        Game.update(game, FIXED_DT, input)
        -- Presses are consumed by the first tick that sees them.
        input.dash, input.bomb = false, false
        pending.dash, pending.bomb = false, false

        local events = game.events
        if events then
            for i = 1, #events do
                handleEvent(events[i])
            end
            for i = #events, 1, -1 do events[i] = nil end   -- (handled: never twice)
        end

        if game.mode ~= prevMode then
            acc = 0
            prevMode = game.mode
            break
        end
    end

    -- Nothing to press Dash or Bomb on outside of play.
    local m = game.mode
    if m ~= "playing" and m ~= "rescue" then
        pending.dash, pending.bomb = false, false
    end

    -- Small bubbles stream off the creature while it dashes.
    local pl = game.player
    if pl and (pl.dashTimer or 0) > 0 and m ~= "rescue" then
        fx.trailTimer = fx.trailTimer - dt
        if fx.trailTimer <= 0 then
            fx.trailTimer = 0.02
            Effects.spawn(pl.x + pl.w / 2, pl.y + pl.h / 2, 1, IVORY, 30, 2, -70)
        end
    else
        fx.trailTimer = 0
    end

    updateBank(dt)
end

function love.draw()
    fx.frameNo = (fx.frameNo or 0) + 1
    if background then background:render() end
    if game then renderWorld(game) end
    local scale, offX, offY, scaleY = ui.letterbox()
    ui.screenScale = math.max(scale, scaleY)
    SH.Text.scale = ui.screenScale

    love.graphics.setScissor(offX, offY, math.floor(VIEW_W * scale), math.floor(VIEW_H * scaleY))
    love.graphics.push()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scaleY)

    if game then
        local filtered = fx.screenBegin()
        drawPlayfield(game)
        ui.drawWinCreature(game)                          -- (swimming home from its window)
        if filtered then fx.screenEnd(game.mode ~= "title") end
        fx.drawLevelTexts(game)
        drawHUD(game)
        fx.drawBossBar(game)
        fx.drawChampionBar(game)
        fx.drawMorsels(game)
        -- The footer's prompts stay on top of menu backdrops (the title's
        -- panel covers that strip, so there it goes underneath).
        -- (On the main menu nothing covers the strip, so it goes on top.)
        -- (The credits close on any key and say so themselves: under them too.)
        local footerUnder = (game.mode == "title" and ui.menu ~= "main") or ui.creditsOpen
        -- (While the swarm feeds on a dead creature, the summary's keys are not live yet.)
        local feeding = game.mode == "gameover" and now() < ui.summaryT0()
        if footerUnder then drawFooter(game) end
        drawOverlay(game)
        if not footerUnder and not feeding then drawFooter(game) end
        ui.drawTip(game)
        Effects.draw(Effects.ui)
        ui.drawDev()
        if ui.body.open then ui.drawBody(game) end
        ui.drawInspect()
    end
    ui.insp.items, ui.insp.anchor = {}, nil           -- registered afresh each frame
    if not ui.body.open and not (game and (game.mode == "draft" or game.mode == "shop") and ui.insp.padOn) then ui.insp.padKey = nil end

    love.graphics.pop()
    love.graphics.setScissor()
    if ui.splash then ui.drawSplash() end
end

function love.keypressed(key, scancode, isrepeat)
    if isrepeat then return end
    lastDevice = "keyboard"
    if ui.splash then ui.skipSplash(); return end
    -- Rebinding a key takes the press as it is, before the bindings read it.
    if ui.settingsOpen and ui.settingsCapture then ui.captureKey(key, scancode); return end
    key = Controls.translate(key, scancode)            -- (the bindings: controls.lua; WASD by place)
    if not key then return end

    -- Fullscreen: F11 or Alt+Enter, from anywhere (settings panel included).
    if key == "f11" or ((key == "return" or key == "kpenter")
        and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
        settings.fullscreen = not settings.fullscreen
        ui.applyFullscreen()
        ui.saveSettings()
        return
    end
    -- Developer cheats: F1 toggles them, then F2-F8 (ui.devKey). Never in a
    -- store release (build.lua).
    if key == "f1" and not require("build").release then
        ui.dev = not ui.dev
        if not ui.dev then ui.devSpeed = 1 end
        ui.devNote = { text = ui.dev and "DEV CHEATS ON" or "DEV CHEATS OFF", t0 = now() }
        Sound.play("pickup")
        return
    end
    if ui.dev and game and ui.devKey(key) then return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsKey(key)
        return
    end
    if ui.workshopOpen then
        ui.workshopKey(key)
        return
    end
    if ui.collection.open then
        ui.collectionKey(key)
        return
    end
    if key == "o" and game and (game.mode == "title" or game.mode == "paused") then
        ui.openSettings()
        return
    end
    if key == "tab" and game and (game.mode == "title" or game.mode == "gameover" or game.mode == "victory") then
        ui.openWorkshop()
        return
    end
    if ui.body.open then
        ui.bodyKey(key)
        return
    end
    if key == "i" and game and (game.mode == "playing" or game.mode == "waveclear" or game.mode == "paused") then
        ui.openBody()
        return
    end

    if game and (game.mode == "gameover" or game.mode == "victory") then
        if key == "return" or key == "kpenter" or key == "r" or key == "escape" or key == "backspace"
            or key == "left" or key == "right" or key == "up" or key == "down" or key == "a" or key == "d" then
            ui.summaryKey(key)
            return
        end
    end
    -- The menus. Esc never quits outright: it pauses a run, steps back from
    -- the creature screen, and on the main menu finds QUIT.
    if game and game.mode == "title" and ui.menu == "main" and ui.MENU_KEYS[key] then
        ui.menuKey(key)
        return
    end
    if key == "f" and game and game.mode == "title" and ui.cycleAspect() then return end   -- (the aspect)
    if game and game.mode == "paused" and ui.MENU_KEYS[key] then
        ui.pauseKey(key)
        return
    end
    -- The creature screen: up and down choose the Threat level (once open).
    if game and game.mode == "title" and (key == "up" or key == "down" or key == "w" or key == "s")
        and ui.stepThreat((key == "up" or key == "w") and 1 or -1) then
        return
    end
    -- A pick and the shop pause on Esc or P (the owner, 2026-12-04), but Esc
    -- first does its own job there: back to the Den from a pick it opened,
    -- or a carried card put back.
    if game and (game.mode == "draft" or game.mode == "shop") and (key == "escape" or key == "backspace" or key == "p") then
        local own = (key ~= "p") and ((game.mode == "draft" and game.draft and game.draft.fromShop)
            or (game.mode == "shop" and SH.ui.held))
        if own then
            if game.mode == "draft" then draftKey(key) else ui.shopKey(key) end
        else
            Game.keypressed(game, "p")
        end
        return
    end
    if key == "escape" or key == "backspace" then
        if game and game.mode == "title" then
            ui.menu = "main"
            Sound.play("pickup")
        elseif game and (game.mode == "playing" or game.mode == "waveclear") then
            Game.keypressed(game, "p")
        end
        return
    end
    if key == "m" then
        Sound.toggleMute()
        return
    end

    local slot = KEY_SLOT[key]
    if slot then keys[slot] = true end
    -- The dash and the Jaw: their keys as bound (settings.lua, controls.lua).
    if Controls.matches(key, Controls.keys.jaw) then pending.bomb = true end
    if Controls.matches(key, Controls.keys.dash) then pending.dash = true end

    if key == "kpenter" then key = "return" end
    if game and game.mode == "title" and (key == "left" or key == "right" or key == "a" or key == "d") then
        local step = (key == "left" or key == "a") and -1 or 1
        game:setCreature(Creatures.cycle(game.creatureId, step))
        Sound.play("pickup")
        return
    end
    if game and game.mode == "draft" then
        draftKey(key)
    elseif game and game.mode == "tide" then
        ui.tideKey(key)
    elseif game and game.mode == "descent" then
        ui.descentKey(key)
    elseif game and game.mode == "shop" then
        ui.shopKey(key)
    elseif game and Game.keypressed then
        Game.keypressed(game, key)
    end
end

function love.keyreleased(key, scancode)
    local slot = KEY_SLOT[Controls.translate(key, scancode) or ""]
    if slot then keys[slot] = false end
end

function love.gamepadpressed(joystick, button)
    useGamepad(joystick)
    if ui.splash then ui.skipSplash(); return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if not game then return end
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsCapture = nil                        -- (rebinding is the keyboard's: a pad press cancels it)
        local k = ui.PAD_SETTINGS[button]
        if k then ui.settingsKey(k) end
        return
    end
    if ui.workshopOpen then
        local k = ui.PAD_SETTINGS[button]
        if k then ui.workshopKey(k) end
        return
    end
    if ui.body.open then
        local k = ({ dpup = "up", dpdown = "down", dpleft = "left", dpright = "right", b = "escape", y = "i",
            back = "escape", start = "escape" })[button]
        if k then ui.bodyKey(k) end
        return
    end
    if ui.collection.open then
        local k = ui.PAD_SETTINGS[button] or ((button == "rightshoulder") and "tab")
            or ((button == "leftshoulder") and "q") or ((button == "y") and "v")
        if k then ui.collectionKey(k) end
        return
    end
    -- The main and pause menus: D-pad to choose, A to take, B to step back.
    local menuPad = { dpleft = "left", dpright = "right", dpup = "up", dpdown = "down",
        a = "return", b = "escape" }
    if game.mode == "title" and ui.menu == "main" and (menuPad[button] or button == "start") then
        ui.menuKey(menuPad[button] or "return")
        return
    end
    if game.mode == "paused" and (menuPad[button] or button == "start") then
        ui.pauseKey(menuPad[button] or "escape")
        return
    end
    if game.mode == "tide" then
        if menuPad[button] then ui.tideKey(menuPad[button]) end
        return
    end
    if game.mode == "descent" then
        if menuPad[button] then ui.descentKey(menuPad[button]) end
        return
    end
    if game.mode == "title" and ui.menu ~= "main" and button == "x" and ui.cycleAspect() then return end   -- (the aspect)
    if game.mode == "title" and (button == "dpup" or button == "dpdown")
        and ui.stepThreat(button == "dpup" and 1 or -1) then
        return
    end
    if game.mode == "title" and button == "b" then
        ui.menu = "main"
        Sound.play("pickup")
        return
    end
    if game.mode == "gameover" or game.mode == "victory" then
        -- A (Cross) presses the focused button, B (Circle) is MAIN MENU.
        local k = (button == "dpleft" and "left") or (button == "dpright" and "right")
            or ((button == "start" or button == "a") and "return")
            or ((button == "back" or button == "b") and "escape")
        if k then
            ui.summaryKey(k)
            return
        end
    end
    if (game.mode == "draft" or game.mode == "shop") and button == "start" then
        Game.keypressed(game, "p")                    -- (a pick and the shop pause: the owner, 2026-12-04)
        return
    end
    if game.mode == "shop" then
        local k = ({ a = "return", b = "escape", x = "u", y = "i" })[button]
        if k then ui.shopKey(k) end
        return
    end
    local key, dash, bomb = Controls.button(button, game.mode)
    if key == "i" then                               -- inspect: a tooltip on the pick, YOUR BODY in play
        if game.mode == "draft" then draftKey("i") else ui.openBody() end
        return
    end
    if key == "o" then
        ui.openSettings()
        return
    end
    if key == "tab" then
        ui.openWorkshop()
        return
    end
    if dash then pending.dash = true end
    if bomb then pending.bomb = true end
    if key and game.mode == "title" and (key == "left" or key == "right") then
        game:setCreature(Creatures.cycle(game.creatureId, (key == "left") and -1 or 1))
        Sound.play("pickup")
    elseif key and game.mode == "draft" then
        draftKey(key)
    elseif key then
        Game.keypressed(game, key)
    end
end

-- Closing the window or QUIT GAME mid-run keeps what the run discovered,
-- as leaving to the main menu does (2026-12-05, overnight: they lost it).
function love.quit()
    pcall(ui.keepDiscoveries)
    require("platform").shutdown()
    return false
end

function love.joystickadded(joystick)
    if joystick:isGamepad() then useGamepad(joystick) end
end

function love.joystickremoved(joystick)
    triggerHeld[joystick:getID()] = nil
    -- The pad being played with came loose: pause, as on losing focus
    -- (2026-12-05, overnight: a 1.0 release basic; the creature swam on).
    if joystick == lastPad and lastDevice == "gamepad" then
        releaseAllKeys()
        if game and (game.mode == "playing" or game.mode == "waveclear" or game.mode == "rescue") then
            game:keypressed("p")
        end
    end
end

function love.focus(focused)
    if not focused then
        releaseAllKeys()
        acc = 0
        if game and (game.mode == "playing" or game.mode == "waveclear" or game.mode == "rescue") then
            game:keypressed("p")
        end
    end
end
