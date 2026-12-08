-- Reef Reaper -- damage you can feel, as drawn (W78; dmgfeed.lua holds the
-- numbers, the bars and the rules): the damage numbers and the fish bars in
-- the world's effects pass (fx_world.lua drawWorld, over the depths' dark,
-- under the creature's marker, its bars and every enemy shot: a number never
-- hides a shot), and a big hit's bigger flash and sparks and its hit-stop
-- (fx.feelBigHits, each frame). Its functions fill app.fx.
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
local VOID, IVORY, AMBER, fx, fonts = app.VOID, app.IVORY, app.AMBER, app.fx, app.fonts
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
    local X, Y, age, peak = DmgFeed.x, DmgFeed.y, DmgFeed.age, DmgFeed.peak
    for i = 1, n do
        if DmgFeed.visible(i) then
            local st = peak[i]
            local life = DmgFeed.life(i)
            local u = age[i] / life
            local a = (u < 0.6) and 1 or math.max(0, 1 - (u - 0.6) / 0.4)
            local k = fx.DMG_SIZE[st] * v
            if motion then k = k * (1 + fx.DMG_POP * math.max(0, 1 - (age[i] - DmgFeed.last[i]) / 0.09)) end
            local x = X[i] + DmgFeed.side[i] * 3 * v
            local up = fx.DMG_LIFT + ((DmgFeed.side[i] < 0) and fx.DMG_STAGGER or 0)
            local y = Y[i] - (up + (motion and fx.DMG_RISE * (1 - (1 - u) * (1 - u)) or 0)) * v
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
                local c = faces[st]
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

return {}
