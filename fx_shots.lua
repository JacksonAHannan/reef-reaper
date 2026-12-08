-- Reef Reaper -- the creature's shots and their marks, and the fish's
-- fire: the shot types' beams, rings and sacs, arcs and bolts, the Tiger's
-- bite and snaps, the pools left on the floor and blood; the globs and their
-- trails, the shot glow, entry warnings and the Anglerfish's aura, the
-- enemies' shots and the bullets. Split from main.lua (2026-12-05); its
-- functions fill app.fx.

local app = require("app")
local Sprites = require("sprites")
local Effects = require("effects")
local Traits = require("traits")
local Creatures = require("creatures")
local Game = require("game")
local Boss = require("boss")
local Util = require("util")
local VOID, IVORY, MINT, CORAL, AMBER, VIOLET = app.VOID, app.IVORY, app.MINT, app.CORAL, app.AMBER, app.VIOLET
local now, fx, ui = app.now, app.fx, app.ui
local hex = Util.hex
local GORE = Effects.GORE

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
    local calm = app.settings.reducedMotion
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
    if not (app.sprites and app.sprites:has(name, anim)) then return false end
    local e = app.sprites.entities[name]
    local M = e.meta
    local frame = app.sprites:frameAt(name, anim, age)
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
            if app.sprites and app.sprites:has("bolt") then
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
    app.sprites:draw("pool_bits", anim, frame, p.x + S * math.floor(dx / S + 0.5),
        p.y + S * math.floor(dy / S + 0.5), false, alpha)
end

-- A pool's bits, placed by its position hash as before.
function fx.poolBits(p, kind, r, a, t, age, glow)
    local anims = app.sprites.entities.pool_bits.anims
    if kind == "blood" then
        for k = 0, 3 do                                   -- motes sinking through it
            local u = (poolHash(p, k + 20) + t * 0.35) % 1
            fx.drawPoolBit(p, "mote", app.sprites:frameAt("pool_bits", "mote", t + k * 0.13),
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
            fx.drawPoolBit(p, anim, app.sprites:frameAt("pool_bits", anim, t * (0.7 + 0.6 * poolHash(p, k + 60)) + k * 0.37),
                math.cos(ang) * d, math.sin(ang) * d + age * 6 * (0.5 + poolHash(p, k + 40)), 0.9 * a, glow)
        end
    end
end

function fx.drawBlood(state)
    local pools = state.trait and state.trait.pools
    if not pools or #pools == 0 then return end
    local calm = app.settings.reducedMotion
    local t = calm and 0 or now()
    if not (app.sprites and app.sprites:has("pool_bits")) then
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
    -- keeps its draws together). The added lights go sheet by sheet: the
    -- halos, the glows, the bits' glows (W79: taken pool by pool the three
    -- sheets took turns, a draw call each; added light shows no order, so
    -- every pixel is as it was).
    for pass = 1, 5 do
        if pass == 3 then love.graphics.setBlendMode("add") end
        for _, p in ipairs(pools) do
            local r = p.r or Traits.BLOOD_RADIUS
            local a = math.min(1, p.t / 0.6)
            local age = calm and 1 or ((p.life or p.t) - p.t)
            local kind = p.kind or (p.crush and "crush") or (p.acid and "acid") or "blood"
            local art = fx.POOL_ART[kind]
            if (pass == 1 or pass == 3 or pass == 4) and art and (pass ~= 3 or kind ~= "blood") then
                -- Blood is lit from overhead, so it may turn; acid and the
                -- wake keep their top-left light and only change phase.
                local rot = (kind == "blood") and math.floor(poolHash(p, 2) * 4) * math.pi / 2 or nil
                local f = app.sprites:frameAt(art, "pool", t + poolHash(p, 3) * app.sprites:duration(art, "pool"))
                if pass == 1 then
                    app.sprites:draw(art, "pool", f, p.x, p.y, false, fx.POOL_BODY[kind] * a, rot)
                elseif pass == 3 then
                    app.sprites:drawHalo(art, "pool_glow", f, p.x, p.y, false, 0.35 * fx.POOL_LIGHT[kind] * a, rot)
                else
                    app.sprites:draw(art, "pool_glow", f, p.x, p.y, false, fx.POOL_LIGHT[kind] * a, rot)
                end
            end
            if pass == 2 or pass == 5 then fx.poolBits(p, kind, r, a, t, age, pass == 5) end
        end
    end
    love.graphics.setBlendMode("alpha")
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
function fx.shotLevel() return fx.SHOT_LEVELS[app.settings.shotContrast or 1] or fx.SHOT_LEVELS[1] end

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
        if age > w.dur + 0.2 or (app.game and app.game.mode == "title") then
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
    local calm = app.settings.reducedMotion
    local k = calm and 0 or math.max(0, 1 - (now() - (fx.auraAt or -9)) / 0.3)
    local shape = state.auraShape
    local art = (shape == "beam" and "aura_beam") or (shape == "ring" and "bolt") or "aura_rim"
    if not (app.sprites and app.sprites:has(art)) then return fx.drawAuraShape(state, x, y, r, k) end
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
    local motion = not app.settings.reducedMotion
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
    return b.owner ~= "alien" and b.kind ~= "bolt" and not (b.shell and app.sprites:has("shot_heavy", "fly"))
end
local function globPose(b)
    local art = GLOB_ART[b.look or "basic"]
    if not (art and app.sprites:has(art, "fly")) then art = "shot_basic" end
    -- Turned to its flight (the art points up): homing and angled globs
    -- point where they go (the user's playtest notes, 2026-11-29: homing
    -- shots stayed pointing up).
    local vx, vy = b.vx or 0, b.vy or 0
    return art, (vx * vx > 1) and (math.atan2(vy, vx) + math.pi / 2) or 0
end
function fx.drawGlobsUnder(state, bullets)
    local venom = state.sting ~= nil
    local t = now()
    local motion = not app.settings.reducedMotion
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
            app.sprites.tint = { 0.78, 0.82, 1 }
            for k = 1, 3 do
                local i = n - 2 * k
                if i >= 1 then app.sprites:draw(g.art, "fly", 1, tr[2 * i - 1], tr[2 * i], false, 0.32 - 0.08 * k, g.rot) end
            end
            app.sprites.tint = nil
        end
    end
    local sh = fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        for _, g in ipairs(list) do
            app.sprites.tint = g.c
            local o, cx, cy = 2, g.cx, g.cy
            app.sprites:draw(g.art, "fly", 1, cx - o, cy, false, 1, g.rot)
            app.sprites:draw(g.art, "fly", 1, cx + o, cy, false, 1, g.rot)
            app.sprites:draw(g.art, "fly", 1, cx, cy - o, false, 1, g.rot)
            app.sprites:draw(g.art, "fly", 1, cx, cy + o, false, 1, g.rot)
        end
        app.sprites.tint = nil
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
            k = k * (1.15 + (app.settings.reducedMotion and 0 or 0.2 * math.sin(t * 18)))
        end
    end
    return "enemy_pellet", frame, 0, k
end
local function drawEnemySprite(name, frame, x, y, rot, k)
    if k ~= 1 then
        app.sprites:drawScaled(name, "fly", frame, x, y, rot, k, 1)
    else
        app.sprites:draw(name, "fly", frame, x, y, false, 1, rot)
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
    if not app.sprites then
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
    local frame = app.sprites:frameAt("enemy_pellet", "fly", t)
    local sh = fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        app.sprites.tint = VOID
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
                    app.sprites.tint = IVORY
                else
                    app.sprites.tint = (b.pat and fx.PAT_TINT[b.pat.tint]) or fx.SHOT_BODY
                end
                drawEnemySprite(name, f, b.x + b.w / 2, b.y + b.h / 2, rot, k)
            end
        end
        app.sprites.tint = nil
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
    if app.sprites then fx.drawGlobsUnder(state, bullets) end
    local globAlpha = fx.shotLevel().globAlpha
    for i = 1, #bullets do
        local b = bullets[i]
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        if b.owner == "alien" then
            -- (fx.drawEnemyShots)
        elseif app.sprites then
            if b.shell and app.sprites:has("shot_heavy", "fly") then
                -- The Deepshell's shell: the heavy glob, huge, in its own glow.
                love.graphics.setBlendMode("add")
                local k = b.shellScale or 1             -- (Thicker Nacre: a bigger shell)
                app.sprites:drawScaled("shot_heavy", "fly", 1, cx, cy, 0, 2.4 * k, 0.3)
                love.graphics.setBlendMode("alpha")
                app.sprites:drawScaled("shot_heavy", "fly", 1, cx, cy, 0, 1.6 * k, 1)
            else
                local art, rot = globPose(b)
                local alpha = ((b.mods and b.mods.ghost) and 0.6 or 1) * globAlpha
                if b.scale then                       -- Heavy Pearls (cardfx2.lua): a bigger glob
                    app.sprites:drawScaled(art, "fly", 1, cx, cy, rot, b.scale, alpha)
                else
                    app.sprites:draw(art, "fly", 1, cx, cy, false, alpha, rot)
                end
            end
        else
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end
end

-- In the Deep Dark the creature's hunting spores (CardFx.spores: b.spore) are
-- drawn again over the dark, with the allies' light (fx.drawAllyLight; art
-- job 35), so the brood is seen working in it.
function fx.drawSporesLit(state)
    local bullets = state.bullets
    if not (bullets and app.sprites) then return end
    local globAlpha = fx.shotLevel().globAlpha
    for i = 1, #bullets do
        local b = bullets[i]
        if b.spore and b.owner ~= "alien" then
            local art, rot = globPose(b)
            app.sprites:draw(art, "fly", 1, b.x + b.w / 2, b.y + b.h / 2, false, globAlpha, rot)
        end
    end
end

return {
    poolHash = poolHash,
    drawBullets = drawBullets,
}
