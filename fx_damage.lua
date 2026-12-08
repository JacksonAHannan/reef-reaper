-- Reef Reaper -- damage you can feel, as drawn (W78; dmgfeed.lua holds the
-- numbers, the bars and the rules): the damage numbers and the fish bars in
-- the world's effects pass (fx_world.lua drawWorld, over the depths' dark,
-- under the creature's marker, its bars and every enemy shot: a number never
-- hides a shot), and a big hit's bigger flash and sparks and its hit-stop
-- (fx.feelBigHits, each frame); and the damage over time's ticks (W86): a
-- pulse of the family's colour on the fish, a soft sound at a low rate
-- (fx.feelTicks), and their smaller numbers. Its functions fill app.fx.
--
-- Cheap by design: one font (the caps pixel font), each number printed
-- twice (a shadow and its face) in a row LOVE batches into one draw; no
-- shader, no canvas, no table or string made a frame (the strings are
-- dmgfeed.lua's, kept by value).

local app = require("app")
local DmgFeed = require("dmgfeed")
local Clarity = require("clarity")
local Effects = require("effects")
local Util = require("util")
local Sound = require("sound")
local VOID, IVORY, AMBER, fx, fonts, ui = app.VOID, app.IVORY, app.AMBER, app.fx, app.fonts, app.ui
local hex = Util.hex

-- A number's face by step (plain, big, huge): ivory, amber, ember (an
-- orange one: the coral and red of the game mean danger to you). In the
-- colour-blind palette ember reads dark beside amber: a pale gold, lighter
-- than amber, and the size step says it as much.
fx.DMG_FACE = { IVORY, AMBER, hex("#FF8A3D") }
fx.DMG_FACE_CVD = { IVORY, AMBER, hex("#FFF0B0") }
-- Its size, times the caps font's (7 art px tall at 3x): small; the HUD's
-- smaller print at most (the owner: kept small and short-lived).
fx.DMG_SIZE = { 0.55, 0.7, 0.9 }
fx.DMG_POP = 0.3                  -- how much bigger it pops in (and again as hits merge into it)
fx.DMG_RISE = 18                  -- screen px a number drifts up over its life
fx.DMG_LIFT = 10                  -- screen px above the fish's top it starts
fx.DMG_STAGGER = 13               -- screen px every other number sits higher (neighbours in a row never print over each other)
-- The fish bars: screen px tall, above the fish's top.
fx.BAR_H, fx.BAR_UP = 4, 5
-- A tick's number (W86): smaller than a plain hit's, in its family's colour
-- (ui.TAG_COLOR: the colour-blind palette with that setting), never popping,
-- poison's DMG_TICK_SIDE screen px left of the fish's middle and bleed's
-- right (so the two never print over each other, and their place says which
-- as well as their colour), low over the fish, drifting up a little.
fx.DOT_FAMILY = { "VENOM", "BLOOD" }   -- by DmgFeed.KINDS: poison, bleed
fx.DMG_TICK_SIZE = 0.45
fx.DMG_TICK_SIDE = 11
fx.DMG_TICK_LIFT = 3
fx.DMG_TICK_RISE = 9

-- The camera's world px a screen px (as fx_world.lua's worldPerPx).
local function perPx(state)
    return (state.mode ~= "title" and fx.viewScale) or 1
end

local function drawBars(state, v)
    if app.settings and app.settings.fishBars == false then return end   -- (FISH HEALTH BARS off)
    local champ = (not state.boss and state.mode == "playing") and state.championAt or nil   -- (its HUD bar shows)
    local h, up = fx.BAR_H * v, fx.BAR_UP * v
    for a in pairs(DmgFeed.barAt) do
        local al = DmgFeed.barAlpha(a)
        if al > 0 and not a.dead and a ~= champ and a.cx then
            local w = math.max(18, a.w or 24)
            local x, y = a.cx - w / 2, a.cy - (a.h or 24) / 2 - up - h
            local s, lag = DmgFeed.share(a), DmgFeed.barLag[a] or DmgFeed.share(a)
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.8 * al)     -- (a dark rim, then the empty track lit dim)
            love.graphics.rectangle("fill", x - v, y - v, w + 2 * v, h + 2 * v)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.22 * al)
            love.graphics.rectangle("fill", x, y, w, h)
            if lag > s then                                -- (the chunk a big hit took, trailing)
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.9 * al)
                love.graphics.rectangle("fill", x + w * s, y, w * (lag - s), h)
            end
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.95 * al)
            love.graphics.rectangle("fill", x, y, w * s, h)
        end
    end
end

-- The damage numbers and the fish bars, in world px (the world's canvas).
function fx.drawDamage(state)
    local n = DmgFeed.count()
    if n == 0 and next(DmgFeed.barAt) == nil then return end
    local v = perPx(state)
    drawBars(state, v)
    if n == 0 then return end
    local font = fonts.hud
    if not font then return end
    love.graphics.setFont(font)
    local S = app.settings
    local motion = not S.reducedMotion
    local faces = S.colourblind and fx.DMG_FACE_CVD or fx.DMG_FACE
    local fh = font:getHeight()
    -- FADE YOUR EFFECTS NEAR YOU thins a number near the creature as it
    -- thins your own effects (clarity.lua), so none sits on it.
    local p = state.player
    local fade = S.fadeOwnFx and p and p.w and state.mode ~= "title"
    local cx, cy, R = 0, 0, Clarity.FADE_RADIUS
    if fade then cx, cy, R = p.x + p.w / 2, p.y + p.h / 2, Clarity.FADE_RADIUS * math.max(1, (fx.growK or 1) / v) end
    local X, Y, age, peak, tick = DmgFeed.x, DmgFeed.y, DmgFeed.age, DmgFeed.peak, DmgFeed.tick
    for i = 1, n do
        if DmgFeed.visible(i) then
            local st, kind = peak[i], tick[i]
            local life = DmgFeed.life(i)
            local u = age[i] / life
            local a = (u < 0.6) and 1 or math.max(0, 1 - (u - 0.6) / 0.4)
            local k, x, y
            local rise = motion and (1 - (1 - u) * (1 - u)) or 0
            if kind then                                   -- (a tick: W86)
                k = fx.DMG_TICK_SIZE * v
                x = X[i] + ((kind == 1) and -fx.DMG_TICK_SIDE or fx.DMG_TICK_SIDE) * v
                y = Y[i] - (fx.DMG_TICK_LIFT + fx.DMG_TICK_RISE * rise) * v
            else
                k = fx.DMG_SIZE[st] * v
                if motion then k = k * (1 + fx.DMG_POP * math.max(0, 1 - (age[i] - DmgFeed.last[i]) / 0.09)) end
                x = X[i] + DmgFeed.side[i] * 3 * v
                local up = fx.DMG_LIFT + ((DmgFeed.side[i] < 0) and fx.DMG_STAGGER or 0)
                y = Y[i] - (up + fx.DMG_RISE * rise) * v
            end
            if fade then
                local dx, dy = (x - cx) / v, (y - cy) / v
                a = a * Clarity.fadeAt(math.sqrt(dx * dx + dy * dy), R)
            end
            if a > 0.01 then
                local text = DmgFeed.text(DmgFeed.shown(DmgFeed.val[i]))
                local w = font:getWidth(text) * k
                local lx, ly = x - w / 2, y - fh * k / 2
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.8 * a)
                love.graphics.print(text, lx + 2 * v, ly + 2 * v, 0, k, k)
                local c = kind and ui.TAG_COLOR[fx.DOT_FAMILY[kind]] or faces[st]
                love.graphics.setColor(c[1], c[2], c[3], a)
                love.graphics.print(text, lx, ly, 0, k, k)
            end
        end
    end
end

-- Each frame: the big hits since the last (dmgfeed.lua DmgFeed.big) flash
-- longer, throw bigger sparks, and a huge one stops the world a heartbeat
-- (rate-limited; none with REDUCED MOTION). Ordinary hits stay as they were
-- (fx_events.lua "hit").
fx.BIG_FLASH = { 0.07, 0.12, 0.16 }
fx.BIG_SPARK = { 1, 1.5, 2 }
local SPARK_OPTS = { { k = fx.BIG_SPARK[1] }, { k = fx.BIG_SPARK[2] }, { k = fx.BIG_SPARK[3] } }   -- (made once: Effects.addSprite copies k)
-- At most this many big hits a frame throw their sparks (a heavy wave's
-- chain lightning lands dozens at once; the rest still flash longer).
fx.BIG_BURSTS = 3
function fx.feelBigHits()
    fx.feelTicks()
    local bursts = 0
    while true do
        local t, x, y, st = DmgFeed.nextBig()
        if t == nil then return end
        local sx, sy = x, y
        if type(t) == "table" and t.cx then sx, sy = t.cx, t.cy end
        if type(t) == "table" and not t.bossPart then
            fx.hitFlash[t] = math.max(fx.hitFlash[t] or 0, fx.BIG_FLASH[st])
        end
        if bursts < fx.BIG_BURSTS then
            bursts = bursts + 1
            Effects.addSprite("hit_spark", "spark", sx, sy, false, nil, SPARK_OPTS[st])
            Effects.spawn(sx, sy, (st >= 3) and 12 or 7, (st >= 3) and fx.DMG_FACE[3] or AMBER, (st >= 3) and 210 or 160, 3, 60)
        end
        local stop = DmgFeed.stopFor(st, DmgFeed.clock, app.settings)
        if stop > 0 and (fx.hitstopCool or 0) <= 0 then
            fx.hitstop = math.max(fx.hitstop, stop)
            fx.hitstopCool = math.max(fx.hitstopCool or 0, stop + 0.1)
        end
    end
end

-- Each frame (from fx.feelBigHits): the ticks of damage over time since the
-- last (dmgfeed.lua DmgFeed.tickOut). Each lights its fish (or boss part)
-- with a pulse of its family's colour, DOT_PULSE s fading (fx.dotPulse: the
-- fish's draw adds it; a colour that fades, no motion, so REDUCED MOTION
-- keeps it), and the first tick each DOT_SOUND_GAP s plays its soft sound
-- (poison a low fizz, bleed a wet tap: proportional to a tick, under a hit).
fx.DOT_PULSE, fx.DOT_PULSE_A = 0.3, 0.45
fx.DOT_SOUND_GAP = 0.3
fx.DOT_SOUND = { { "acid_sizzle", 0.75, 0.3 }, { "hit", 1.8, 0.25 } }   -- by kind: name, pitch, volume
fx.dotPulseAt = setmetatable({}, { __mode = "k" })     -- [fish] = DmgFeed.clock at its last tick
fx.dotPulseKind = setmetatable({}, { __mode = "k" })   -- [fish] = that tick's kind
fx.dotSoundAt = -math.huge
function fx.feelTicks()
    local clock = DmgFeed.clock
    while true do
        local t, kind, x = DmgFeed.nextTick()
        if t == nil then return end
        if type(t) == "table" then fx.dotPulseAt[t], fx.dotPulseKind[t] = clock, kind end
        if clock - fx.dotSoundAt >= fx.DOT_SOUND_GAP then
            fx.dotSoundAt = clock
            local snd = fx.DOT_SOUND[kind]
            Sound.play(snd[1], snd[2], fx.panX and fx.panX(x) or 0, snd[3])
        end
    end
end

-- Fish (or boss part) a's tick pulse now: its colour and its alpha (added),
-- or nil. Thinned near the creature with FADE YOUR EFFECTS NEAR YOU, as the
-- numbers are (your poison and bleed are your effects).
function fx.dotPulse(a)
    local at = fx.dotPulseAt[a]
    if not at then return nil end
    local u = (DmgFeed.clock - at) / fx.DOT_PULSE
    if u < 0 or u >= 1 then return nil end
    local al = fx.DOT_PULSE_A * (1 - u) * (1 - u)
    local S, state = app.settings, app.game
    local p = state and state.player
    if S.fadeOwnFx and p and p.w and a.cx and state.mode ~= "title" then
        local v = perPx(state)
        local dx, dy = (a.cx - p.x - p.w / 2) / v, (a.cy - p.y - p.h / 2) / v
        al = al * Clarity.fadeAt(math.sqrt(dx * dx + dy * dy), Clarity.FADE_RADIUS * math.max(1, (fx.growK or 1) / v))
    end
    if al <= 0.01 then return nil end
    return ui.TAG_COLOR[fx.DOT_FAMILY[fx.dotPulseKind[a]] or "VENOM"], al
end

return {}
