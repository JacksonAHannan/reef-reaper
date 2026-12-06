-- Reef Reaper -- the creature as drawn: its fallback shape, the dash bar,
-- its rig, family glow and body light, the feast stream and level texts,
-- its grown cards on the body (mutations), the pickups, its forms, the
-- creature itself, its dash ghosts and the Jaw. Split from main.lua
-- (2026-12-05); its functions fill app.fx.

local Say = require("say")
local app = require("app")
local Sprites = require("sprites")
local Families = require("families")
local Swim = require("swim")
local Sound = require("sound")
local Game = require("game")
local Creatures = require("creatures")
local Waves = require("waves")
local Pool = require("pool")
local Clarity = require("clarity")
local Lang = require("lang")
local VOID, IVORY, MINT, CORAL, AMBER, now = app.VOID, app.IVORY, app.MINT, app.CORAL, app.AMBER, app.now
local fx, ui, fonts = app.fx, app.ui, app.fonts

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

-- The dash recharge bar (user request): a thin see-through bar over the
-- creature's head while a dash charge regrows. It fades in, fills as the
-- charge comes back, flashes when it does, and fades out once every charge
-- is full. It stays above the creature on screen whichever way it faces.
fx.dashBarA, fx.dashBarPop, fx.lastDashCharges = 0, 0, 0
function fx.updateDashBar(dt)
    if not (app.game and app.game.stats) then return end
    local have = app.game.dashCharges or 0
    local recharging = have < (app.game.stats.dashCharges or 1)
    fx.dashBarA = fx.dashBarA + ((recharging and 1 or 0) - fx.dashBarA) * math.min(1, dt * 10)
    if have > fx.lastDashCharges then fx.dashBarPop = 1 end
    fx.lastDashCharges = have
    fx.dashBarPop = math.max(0, fx.dashBarPop - dt * 4)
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
    local e = app.sprites.entities[art]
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
    local out, e = {}, app.sprites.entities[art]
    if not e then return out end
    local dt = math.min(0.1, love.timer.getDelta())
    for _, fam in ipairs(Families.ORDER) do
        local name = anim .. "_" .. fam:lower()
        local done = ((state.ranks or {})[fam] or 0) >= 6 and e.anims[name] ~= nil
        local f = done and math.min(1, (fx.glowFade[fam] or 0) + dt / fx.GLOW_FADE) or 0
        if app.settings.reducedMotion and done then f = 1 end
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
    if not (spec and app.sprites and app.sprites.entities[art]) then return nil end
    local rig = fx.rig
    if rig and rig.art == art then return rig end
    local e = app.sprites.entities[art]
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
    local lv = app.settings.reducedMotion and 0 or fx.levelGlow       -- a level-up ripples the body
    rig.gain = 0.55 + 0.45 * effort + ((rig.kick > 0) and 0.4 or 0) + 1.1 * lv
    Swim.advance(c, dt, 1.3 + 3.2 * math.min(1, feel / 520) + 5 * lv)
end

-- A point of the creature's art (pixel centre col, row, unflipped) on the
-- bent body: screen x, y and the body's rotation there.
function fx.rigPoint(rig, col, row, flip)
    local e = app.sprites.entities[rig.art]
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
        local e = app.sprites.entities[art]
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
    local motion = not app.settings.reducedMotion
    local t = now()
    local rowH = Say.height(fonts.hud) + 4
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
        Say.print(text, 2, 2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], a)
        Say.print(text, 0, 0)
        -- The tag, each letter its own colour, strobing round the wheel.
        love.graphics.setFont(fonts.small)
        local tx = Say.width(fonts.hud, text) + 10
        local ty = math.floor((Say.height(fonts.hud) - Say.height(fonts.small)) / 2) + (fonts.pixel and 3 or 0)
        local k = 0
        for ch in tag:gmatch(Lang.UTF8) do            -- (by letter: an accented one is two bytes or more)
            k = k + 1
            local r, g, b = fx.rainbow((motion and t * 2.5 or 0) + k * 0.09 + i * 0.3)
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.8 * a)
            Say.print(ch, tx + 2, ty + 2)
            love.graphics.setColor(r, g, b, a)
            Say.print(ch, tx, ty)
            tx = tx + Say.width(fonts.small, ch)
        end
        love.graphics.pop()
    end
end

-- "+1 LVL" where the level came: it pops, glows, drifts up and fades (in
-- screen pixels, so it stays crisp under the depth camera).
function fx.drawLevelTexts(state)
    if #fx.levelTexts == 0 then return end
    local motion = not app.settings.reducedMotion
    love.graphics.setFont(fonts.hud)
    local fh = Say.height(fonts.hud)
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
        local w = Say.width(fonts.hud, text)
        love.graphics.push()
        love.graphics.translate(math.floor(x + 0.5), math.floor(y + 0.5))
        love.graphics.scale(pop, pop)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(glow[1], glow[2], glow[3], 0.28 * a)    -- the glow: copies around it
        for _, o in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }) do
            Say.print(text, -w / 2 + o[1], -fh / 2 + o[2])
        end
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7 * a)
        Say.print(text, -w / 2 + 2, -fh / 2 + 2)
        love.graphics.setColor(face[1], face[2], face[3], a)
        Say.print(text, -w / 2, -fh / 2)
        love.graphics.pop()
    end
end

-- Fill a strip mesh with one frame of the creature bent along its spine.
function fx.fillRigMesh(rig, mesh, anim, frame, flip)
    local e = app.sprites.entities[rig.art]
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
    local d = app.sprites.entities.deflector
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
        local m = app.sprites.entities[mu.name]
        if m and m.pivot then
            local mf = app.sprites:frameAt(mu.name, mu.anim, t)
            local quad = m.anims[mu.anim].quads[mf] or m.anims[mu.anim].quads[1]
            local g = m.anims[mu.anim .. "_glow"]
            local gquad = g and (g.quads[mf] or g.quads[1])
            for _, key in ipairs(m.sockets or {}) do
                local pair = key:match("^(.*)_l$")
                for side = 1, pair and 2 or 1 do
                    local target, mirror = key, false
                    if side == 2 then target, mirror = pair .. "_r", true end
                    local sx, sy = app.sprites:socket(rig.art, anim, frame, target)
                    if not sx and rig.base and app.sprites.entities[rig.base] then
                        sx, sy = app.sprites:socket(rig.base, anim, frame, target)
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
            if app.sprites and app.sprites:has("chitin_shard", "pulse") then
                app.sprites:draw("chitin_shard", "pulse", app.sprites:frameAt("chitin_shard", "pulse", t + k.phase), k.cx, k.cy)
            elseif app.sprites then
                app.sprites:draw("hud_icons", "icons", app.sprites:named("hud_icons", "icons", "deflector_charge"), k.cx, k.cy, false, 0.8 + 0.2 * pulse)
            end
        elseif app.sprites and k.src and app.sprites:has("meat_chunks", k.src) then
            -- A chunk of the fish it came from: each piece keeps one of its
            -- type's variants, and only drifts (no tumbling).
            local n = #app.sprites.entities.meat_chunks.anims[k.src].quads
            app.sprites:draw("meat_chunks", k.src, math.floor(k.phase * 100) % n + 1, k.cx, k.cy)
        elseif app.sprites and app.sprites:has("meat", "tumble") then
            app.sprites:draw("meat", "tumble", 1, k.cx, k.cy)
        elseif app.sprites then
            app.sprites:draw("scrap", "spin", app.sprites:frameAt("scrap", "spin", t + k.phase), k.cx, k.cy)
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
        return app.settings.reducedMotion or math.floor(now() * 9) % 2 == 0
    end
    return false
end

-- The body frame: dash smear, bank, or idle. The art banks left and is
-- mirrored for the right.
app.playerPose = function(t, art)
    art = art or "interceptor"
    local dashT = app.dashFx and (t - app.dashFx.start)
    local dashing = dashT and dashT < app.sprites:duration(art, "dash_left")
        and math.abs(app.dashFx.dirX) >= 0.3
    if dashing then
        return "dash_left", app.sprites:frameAt(art, "dash_left", dashT), app.dashFx.dirX > 0
    elseif app.bankDir ~= 0 then
        return "bank_left", app.sprites:frameAt(art, "bank_left", app.bankTime), app.bankDir > 0
    end
    return "idle", app.sprites:frameAt(art, "idle", t), false
end

-- The sprite entity of the run's creature (the Spitfin's if its art is
-- missing). In a run, once their art exists, its adult form (<art>_adult) in
-- the Twilight and its leviathan form (<art>_leviathan) in the Abyss, as the
-- enemies' forms do (fx.formArt). The title and the roster show the hatchling.
fx.playerForms = {}
app.playerArt = function(state)
    local c = Creatures.get(state and state.creatureId)
    if not app.sprites then return "interceptor" end
    local base = (app.sprites:has(c.art, "idle") and c.art)
        or (c.fallbackArt and app.sprites:has(c.fallbackArt, "idle") and c.fallbackArt)
    if not base then return "interceptor" end
    local form = (state and state.wave and state.mode and state.mode ~= "title") and Waves.sector(state.wave) or 1
    if form > 1 then
        local names = fx.playerForms[base]
        if not names then
            names = { base, base .. "_adult", base .. "_leviathan" }
            fx.playerForms[base] = names
        end
        for f = form, 2, -1 do
            if app.sprites:has(names[f], "idle") then return names[f] end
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
        if n > 0 and app.sprites:has(name) then
            local anim
            for s = math.min(n, fx.BODY_STAGE_CAP[id] or 3), 1, -1 do
                if app.sprites:has(name, "stage" .. s) then anim = "stage" .. s; break end
            end
            if anim then
                local list = (app.sprites.entities[name].layer == "under") and under or over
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
        if app.sprites:has(name) then
            local want = (v == "a") and "stage2" or ((v == "b") and "stage3" or "stage1")
            local anim = app.sprites:has(name, want) and want or (app.sprites:has(name, "stage1") and "stage1" or nil)
            if anim then
                local list = (app.sprites.entities[name].layer == "under") and under or over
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

    if not app.sprites then
        drawShipShape(cx, cy, alpha)
        return
    end

    local art = app.playerArt(state)
    local anim, frame, flip = app.playerPose(t, art)
    local rig = (fx.rig and fx.rig.art == art) and fx.rig or nil
    if rig then
        -- Swimming: the body, its wake and its mutations bent along the spine,
        -- in the swim frames (the bank and dash-smear frames were drawn for an
        -- upright creature; the spine does that work now).
        anim, frame, flip = "idle", app.sprites:frameAt(art, "idle", t), false
        local under, over = mutationLayers(state)
        fx.drawRigMutations(rig, anim, frame, flip, under, t, alpha)
        fx.fillRigMesh(rig, rig.mesh, anim, frame, flip)
        love.graphics.setColor(1, 1, 1, alpha)
        love.graphics.draw(rig.mesh)
        local e = app.sprites.entities[art]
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
        if (state.shields or 0) > 0 and app.sprites:has("deflector", "pulse") then
            if not rig.shieldMesh then
                rig.shieldMesh = love.graphics.newMesh((rig.chain.n + 2) * 2, "strip", "stream")
                rig.shieldMesh:setTexture(app.sprites.entities.deflector.image)
            end
            fx.fillShieldMesh(rig, rig.shieldMesh, app.sprites:frameAt("deflector", "pulse", t))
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
    if anim ~= "idle" and app.sprites:has(art, "flame") then
        app.sprites:draw(art, "flame", app.sprites:frameAt(art, "flame", t), cx, cy, flip, alpha)
    end

    -- Mutations grow at the body's sockets, under or over it.
    local under, over = mutationLayers(state)
    local function grow(list)
        for _, m in ipairs(list) do
            app.sprites:drawMutation(art, anim, frame, cx, cy, flip,
                m.name, m.anim, app.sprites:frameAt(m.name, m.anim, t), alpha)
        end
    end
    grow(under)
    app.sprites:draw(art, anim, frame, cx, cy, flip, alpha)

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
        app.sprites:draw("deflector", "pulse", app.sprites:frameAt("deflector", "pulse", t), cx, cy, false, 0.9)
    end
    love.graphics.pop()
end

-- Dash afterimages: the creature (with its mutations) at the start, middle
-- and end of a dash, added on as a mint glow that fades out.
local function drawGhosts(state)
    if not app.sprites or #fx.ghosts == 0 then return end
    local under, over = mutationLayers(state)
    love.graphics.setBlendMode("add")
    app.sprites.tint = MINT
    for _, g in ipairs(fx.ghosts) do
        local a = fx.GHOST_ALPHA * (1 - g.age / fx.GHOST_LIFE)
        love.graphics.push()
        love.graphics.translate(g.x, g.y)
        love.graphics.rotate(g.rot or 0)
        if fx.growK ~= 1 then love.graphics.scale(fx.growK) end       -- (grown, as the creature is)
        love.graphics.translate(-g.x, -g.y)
        for _, m in ipairs(under) do
            app.sprites:drawMutation(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, m.name, m.anim, 1, a)
        end
        app.sprites:draw(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, a)
        for _, m in ipairs(over) do
            app.sprites:drawMutation(g.art or "interceptor", g.anim, g.frame, g.x, g.y, g.flip, m.name, m.anim, 1, a)
        end
        love.graphics.pop()
    end
    app.sprites.tint = nil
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
    local headArt = app.sprites and app.sprites:has("inner_jaw", anim)
    if headArt then hy = math.min(mawY, hy + 9 * Sprites.SCALE) end
    local dx, dy = hx - mawX, hy - mawY
    local len = math.sqrt(dx * dx + dy * dy)
    if app.sprites and app.sprites:has("jaw_tether") and len > 1 then
        local tAnim = next(app.sprites.entities.jaw_tether.anims)
        local step = app.sprites.entities.jaw_tether.h * Sprites.SCALE
        local rot = math.atan2(dx, -dy)
        for d = 0, len, step do
            app.sprites:draw("jaw_tether", tAnim, 1, mawX + dx / len * d, mawY + dy / len * d, false, 1, rot)
        end
    else
        love.graphics.setColor(JAW_FLESH[1], JAW_FLESH[2], JAW_FLESH[3], 1)
        love.graphics.setLineWidth(6)
        love.graphics.line(mawX, mawY, hx, hy)
        love.graphics.setLineWidth(1)
    end
    if headArt then
        app.sprites:draw("inner_jaw", anim, app.sprites:frameAt("inner_jaw", anim, j.t), hx, hy)
    else
        local open = (anim == "strike") and 10 or 3
        love.graphics.setColor(JAW_FLESH[1], JAW_FLESH[2], JAW_FLESH[3], 1)
        love.graphics.circle("fill", hx, hy + 6, 12)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
        love.graphics.polygon("fill", hx - 14, hy, hx - 4, hy - open, hx - 9, hy + 2)
        love.graphics.polygon("fill", hx + 14, hy, hx + 4, hy - open, hx + 9, hy + 2)
    end
end

return {
    drawPlayer = drawPlayer,
    drawPickups = drawPickups,
    drawGhosts = drawGhosts,
    drawJaw = drawJaw,
    updateGhosts = updateGhosts,
}
