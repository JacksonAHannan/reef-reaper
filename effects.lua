-- Reef Reaper -- particles, gore, one-shot sprite effects and shock rings
-- (presentation only).
--
-- Blood and bone, not sparks: the game is underwater. Blood blooms into mist
-- that spreads and thins; droplets and bone chips sink. Particle tables are
-- recycled through a pool instead of becoming garbage.

local Util = require("util")
local hex = Util.hex

local Effects = {
    MAX = 600,                 -- particles per list
    particles = {},            -- the world's particles
    ui = {},                   -- screen-space particles for menus (card bursts)
    pool = {},                 -- dead particle tables, reused by spawn
    sprites = nil,             -- the sprite set (set by main.lua after loading)
    list = {},                 -- one-shot sprite animations (blood clouds, spurts)
    spritePool = {},           -- finished sprite entries, reused by addSprite (W78)
    rings = {},                -- expanding shock rings
    -- coral_dark, coral_mid, haze
    GORE = { dark = hex("#79264F"), blood = hex("#C63F5B"), bone = hex("#A3ABC6") },
}
local IVORY = hex("#EDF0DF")
local SCALE = 3                         -- art pixels (sprites.lua Sprites.SCALE)

-- count particles from (x, y). gravity (px/s^2, default 120) pulls drops
-- down; a negative value makes bubbles rise. kind "mist" puffs grow and fade
-- instead of moving fast. list defaults to the world's particles.
function Effects.spawn(x, y, count, color, speed, size, gravity, kind, list)
    local into = list or Effects.particles
    local pool = Effects.pool
    for _ = 1, count do
        if #into >= Effects.MAX then return end
        local ang = love.math.random() * 6.2831853
        local spd = speed * (0.35 + love.math.random() * 0.65)
        local life = 0.22 + love.math.random() * 0.32
        if kind == "mist" then life = 0.55 + love.math.random() * 0.45 end
        if kind == "bubble" then life = 0.6 + love.math.random() * 0.5 end
        local np = #pool
        local p = pool[np]
        if p then pool[np] = nil else p = {} end
        p.kind = kind
        p.x, p.y = x, y
        p.vx, p.vy = math.cos(ang) * spd, math.sin(ang) * spd
        p.g = gravity or 120
        p.life, p.max = life, life
        p.size, p.c = size, color
        p.rot = love.math.random(0, 3)            -- the sprite's quarter turn (drawing only)
        into[#into + 1] = p
    end
end

-- A kill: a bloom of blood mist, sinking droplets and flung bone chips.
-- power scales the whole cloud (1 = a small fish).
function Effects.gore(x, y, power, list)
    power = power or 1
    local G = Effects.GORE
    Effects.spawn(x, y, math.floor(5 * power + 0.5), G.dark, 60 * power, 5, -10, "mist", list)
    Effects.spawn(x, y, math.floor(3 * power + 0.5), G.blood, 45 * power, 4, -6, "mist", list)
    Effects.spawn(x, y, math.floor(6 * power + 0.5), G.blood, 150 * power, 2, 90, "drop", list)
    Effects.spawn(x, y, math.floor(4 * power + 0.5), IVORY, 190 * power, 2, 170, "chip", list)
    Effects.spawn(x, y, math.floor(2 * power + 0.5), G.bone, 140 * power, 3, 150, "chip", list)
end

function Effects.update(dt, list)
    list = list or Effects.particles
    local pool = Effects.pool
    local count = #list
    local i = 1
    while i <= count do
        local p = list[i]
        p.life = p.life - dt
        if p.life <= 0 then
            list[i] = list[count]
            list[count] = nil
            count = count - 1
            pool[#pool + 1] = p
        else
            local drag = (p.kind == "mist") and 4.5 or 2.5
            p.vy = p.vy + p.g * dt
            p.vx = p.vx * (1 - math.min(1, drag * dt))
            if p.kind == "mist" then p.vy = p.vy * (1 - math.min(1, drag * dt)) end
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            i = i + 1
        end
    end
end

-- Each particle as a hand-drawn flipbook (art/src/particles.lua): its frame
-- by how much of its life is left, its own quarter turn, the neutral ones
-- (motes, bubbles) tinted by its colour; then the light of the motes, the
-- bubbles' glints and the chips' glints added with their halos. Blood
-- (drops, mist) and bone (chips) keep their own colours; the darker mist
-- is the same puff drawn darker.
local SPRITE_ANIM = { mist = "mist", bubble = "bubble", drop = "drop", chip = "chip" }
local DARK_MIST = { 0.6, 0.55, 0.7 }
local GLOW_ANIM = { spark = "spark_glow", bubble = "bubble_glow", chip = "chip_glow" }

-- A particle's anim, frame, turn (quarter turns) and colour.
local function look(p, e)
    local left = 1 - p.life / p.max
    local anim = SPRITE_ANIM[p.kind] or "spark"
    local n = #e.anims[anim].quads
    if anim == "chip" then
        return anim, 1 + math.floor((p.max - p.life) * 14 + p.rot) % n, p.rot, nil
    elseif anim == "drop" then
        return anim, math.min(n, 1 + math.floor(left * n)), 0, nil
    elseif anim == "mist" then
        return anim, math.min(n, 1 + math.floor(left * n)), p.rot, (p.c == Effects.GORE.dark) and DARK_MIST or nil
    elseif anim == "bubble" then
        return anim, math.min(n, 1 + math.floor(left * n)), 0, p.c
    end
    local first = (p.size >= 3) and 1 or 2                   -- a small mote starts smaller
    return anim, math.min(n, first + math.floor(left * (n + 1 - first))), p.rot, p.c
end

function Effects.draw(list)
    list = list or Effects.particles
    local sprites = Effects.sprites
    local e = sprites and sprites.entities.particles
    if not e then return Effects.drawShapes(list) end
    local A, S = e.anims, SCALE
    for i = 1, #list do
        local p = list[i]
        if p.kind == "speck" and sprites:has("pool_bits", "speck") then
            local n = #sprites.entities.pool_bits.anims.speck.quads
            sprites:draw("pool_bits", "speck", math.min(n, 1 + math.floor((1 - p.life / p.max) * n)), p.x, p.y)
        else
            local anim, f, rot, c = look(p, e)
            p.lookAnim, p.lookF, p.lookRot, p.lookC = anim, f, rot, c   -- (the lights below: this frame's look; W79)
            local alpha = (anim == "mist") and 0.8 or ((anim == "bubble") and 0.85 or 1)
            if c then love.graphics.setColor(c[1], c[2], c[3], alpha) else love.graphics.setColor(1, 1, 1, alpha) end
            love.graphics.draw(e.image, A[anim].quads[f], math.floor(p.x - e.ax * S + 0.5) + e.ax * S,
                math.floor(p.y - e.ay * S + 0.5) + e.ay * S, rot * math.pi / 2, S, S, e.ax, e.ay)
        end
    end
    love.graphics.setBlendMode("add")
    for pass = 1, 2 do
        local img = (pass == 1) and e.halo or e.image
        if img then
            for i = 1, #list do
                local p = list[i]
                if p.kind ~= "speck" and p.kind ~= "mist" and p.kind ~= "drop" then
                    local anim, f, rot, c = p.lookAnim, p.lookF, p.lookRot, p.lookC
                    local glow = A[GLOW_ANIM[anim] or ""]
                    if glow then
                        local a = (anim == "spark") and 0.9 or 0.6
                        if pass == 1 then a = a * 0.5 end
                        a = a * math.min(1, 2 * p.life / p.max)
                        if c then love.graphics.setColor(c[1], c[2], c[3], a) else love.graphics.setColor(1, 1, 1, a) end
                        love.graphics.draw(img, glow.quads[f], math.floor(p.x - e.ax * S + 0.5) + e.ax * S,
                            math.floor(p.y - e.ay * S + 0.5) + e.ay * S, rot * math.pi / 2, S, S, e.ax, e.ay)
                    end
                end
            end
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- Without the art: the old drawn shapes.
function Effects.drawShapes(list)
    for i = 1, #list do
        local p = list[i]
        local a = p.life / p.max
        if p.kind == "mist" then
            -- Blood in water: the puff swells as it thins.
            local r = p.size * (1 + 2.2 * (1 - a))
            love.graphics.setColor(p.c[1], p.c[2], p.c[3], 0.55 * a)
            love.graphics.circle("fill", p.x, p.y, r)
        elseif p.kind == "bubble" then
            -- A bubble: a thin pale ring that grows a little as it rises.
            love.graphics.setColor(p.c[1], p.c[2], p.c[3], 0.6 * a)
            love.graphics.circle("line", p.x, p.y, p.size * (1 + 0.5 * (1 - a)), 10)
        elseif p.kind == "speck" and Effects.sprites and Effects.sprites:has("pool_bits", "speck") then
            -- A fleck of venom off a poisoned fish: the hand-drawn speck
            -- (art/src/pool_bits.lua), flashing as it fades.
            local n = #Effects.sprites.entities.pool_bits.anims.speck.quads
            Effects.sprites:draw("pool_bits", "speck", math.min(n, 1 + math.floor((1 - a) * n)), p.x, p.y)
        else
            love.graphics.setColor(p.c[1], p.c[2], p.c[3], a)
            love.graphics.rectangle("fill", p.x, p.y, p.size, p.size)
        end
    end
end

-- One-shot sprite animations ---------------------------------------------------
-- opts (optional): k its scale, alpha its body's, glow its light's alpha
-- (its anim .. "_glow", added).
function Effects.addSprite(name, anim, x, y, flip, rot, opts)
    local sprites = Effects.sprites
    if not (sprites and sprites:has(name, anim)) then return end
    local list, pool = Effects.list, Effects.spritePool
    local e = pool[#pool]
    if e then pool[#pool] = nil else e = {} end
    e.name, e.anim, e.x, e.y, e.t, e.flip, e.rot = name, anim, x, y, 0, flip, rot
    e.k, e.alpha, e.glow = opts and opts.k, opts and opts.alpha, opts and opts.glow
    list[#list + 1] = e
end

-- A shock ring growing to radius over dur seconds.
function Effects.addRing(x, y, radius, dur)
    local rings = Effects.rings
    rings[#rings + 1] = { x = x, y = y, radius = radius, t = 0, dur = dur, seed = love.math.random() * 100 }
end

function Effects.updateSprites(dt)
    local list, sprites = Effects.list, Effects.sprites
    for i = #list, 1, -1 do
        local e = list[i]
        e.t = e.t + dt
        local _, done = sprites:frameAt(e.name, e.anim, e.t)
        if done then
            table.remove(list, i)
            local pool = Effects.spritePool
            pool[#pool + 1] = e
        end
    end
    local rings = Effects.rings
    for i = #rings, 1, -1 do
        local r = rings[i]
        r.t = r.t + dt
        if r.t >= r.dur then table.remove(rings, i) end
    end
end

function Effects.drawSprites()
    local list, sprites = Effects.list, Effects.sprites
    if sprites then
        for i = 1, #list do
            local e = list[i]
            local f = sprites:frameAt(e.name, e.anim, e.t)
            if e.k then
                sprites:drawScaled(e.name, e.anim, f, e.x, e.y, e.rot, e.k, e.alpha, e.flip)
            else
                sprites:draw(e.name, e.anim, f, e.x, e.y, e.flip, e.alpha, e.rot)
            end
            if e.glow and sprites:has(e.name, e.anim .. "_glow") then
                love.graphics.setBlendMode("add")
                sprites:drawScaled(e.name, e.anim .. "_glow", f, e.x, e.y, e.rot, e.k or 1, e.glow, e.flip)
                love.graphics.setBlendMode("alpha")
            end
        end
    end
    -- The rings: a ring of blood blown outward, built of hand-drawn pieces
    -- (art/src/particles.lua ring_*) round its radius, thinning as it goes.
    if sprites and sprites:has("particles", "ring_n") then
        for i = 1, #Effects.rings do
            local r = Effects.rings[i]
            local k = r.t / r.dur
            local R = r.radius * (1 - (1 - k) * (1 - k) * (1 - k)) / SCALE   -- fast out, slow settle
            if R >= 3 then
                local frame = (k < 0.35) and 1 or ((k < 0.7) and 2 or 3)
                local n = Effects.ringPieces(0, "ring", R, 7, r.seed, r.seed, frame)
                Effects.drawPieces("particles", n, r.x, r.y, 0, 0.95 * (1 - 0.6 * k), 0, 0)
            end
        end
        return
    end
    local G = Effects.GORE
    love.graphics.setLineWidth(3)
    for i = 1, #Effects.rings do
        local r = Effects.rings[i]
        local k = r.t / r.dur
        local ease = 1 - (1 - k) * (1 - k) * (1 - k)     -- fast out, slow settle
        love.graphics.setColor(G.blood[1], G.blood[2], G.blood[3], 0.85 * (1 - k))
        love.graphics.circle("line", r.x, r.y, r.radius * ease)
        love.graphics.setColor(G.dark[1], G.dark[2], G.dark[3], 0.6 * (1 - k))
        love.graphics.circle("line", r.x, r.y, r.radius * ease * 0.82)
    end
    love.graphics.setLineWidth(1)
end

-- Pieces round a shape (effects batch 2) ---------------------------------------
-- An outline of any size (the Anglerfish's glow, its beam and rings, the shock
-- rings, an arc) is built from small hand-drawn pieces, drawn for three
-- directions of their outward normal: `<prefix>_n` (facing up), `_nne`
-- (22.5 degrees clockwise) and `_ne` (45). Quarter turns and a mirror give
-- the other 13 directions, and a piece with no direction is placed as it is.
-- They are drawn at 1x into a small canvas, so every piece shares one
-- art-pixel grid, which is laid over the water at 3x (the body, translucent);
-- each piece's `_glow` light and its baked halo are added on the same grid.
-- (art/STYLE.md "Effects and area attacks"; the clouds work the same way.)
Effects.pieces, Effects.canvases = {}, {}
local SUFFIX = { "n", "nne", "ne" }
local named = {}
local function nameOf(prefix, suffix)
    local t = named[prefix]
    if not t then t = {}; named[prefix] = t end
    local v = t[suffix]
    if not v then v = prefix .. "_" .. suffix; t[suffix] = v end
    return v
end
local glowOf = setmetatable({}, { __index = function(t, k) local v = k .. "_glow"; t[k] = v; return v end })

-- A repeatable 0..1 value for (seed, k): the pieces' phases and places, never
-- the simulation's rng.
function Effects.hash(seed, k)
    local v = math.sin(seed * 12.9898 + k * 78.233) * 43758.5453
    return v - math.floor(v)
end

-- The drawn piece for an outward normal theta (radians clockwise from up):
-- its suffix, its turn and its x scale (-1 mirrored).
function Effects.orient(theta)
    local s = math.floor(theta / (math.pi / 8) + 0.5) % 16
    local q, m = math.floor(s / 4), s % 4
    if m == 3 then return "nne", (q + 1) * math.pi / 2, -1 end
    return SUFFIX[m + 1], q * math.pi / 2, 1
end

-- Piece n: anim (or prefix with an outward normal theta) at (x, y) art
-- pixels from the shape's centre. phase offsets its clock; frame, when set,
-- holds it on that frame instead.
function Effects.piece(n, prefix, theta, x, y, phase, frame)
    local P = Effects.pieces
    local o = P[n]
    if not o then o = {}; P[n] = o end
    if theta then
        local suffix, rot, sx = Effects.orient(theta)
        o.anim, o.rot, o.sx = nameOf(prefix, suffix), rot, sx
    else
        o.anim, o.rot, o.sx = prefix, 0, 1
    end
    o.x, o.y, o.phase, o.frame = math.floor(x + 0.5), math.floor(y + 0.5), phase or 0, frame
    return n
end

-- Pieces n+1.. facing out round a circle of radius R (art px) about the
-- centre, about gap art px apart from angle turn; their phases come from the
-- hash of seed, so a lit glint jumps about instead of running round in
-- order. Returns the last index.
function Effects.ringPieces(n, prefix, R, gap, turn, seed, frame)
    local count = math.max(6, math.floor(2 * math.pi * R / gap + 0.5))
    for k = 0, count - 1 do
        local a = turn + k / count * 2 * math.pi
        n = Effects.piece(n + 1, prefix, a + math.pi / 2, math.cos(a) * R, math.sin(a) * R,
            Effects.hash(seed, k) * 2, frame)
    end
    return n
end

-- Pieces n+1.. chained end to end from (x1, y1) to (x2, y2) (art px from
-- the centre): segments drawn edge to edge, lying along the line (for a
-- segment the "normal" is the line's own direction). A diagonal segment is
-- longer than a flat one, so each direction has its own length. Returns the
-- last index.
local LENGTH = { n = 10, nne = 10.8, ne = 14.1 }
function Effects.chainPieces(n, prefix, x1, y1, x2, y2, seed, frame)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return n end
    local a = math.atan2(dy, dx)
    local count = math.max(1, math.floor(len / LENGTH[(Effects.orient(a))] + 0.5))
    for i = 0, count - 1 do
        local u = (i + 0.5) / count
        n = Effects.piece(n + 1, prefix, a, x1 + dx * u, y1 + dy * u, Effects.hash(seed, i), frame)
    end
    return n
end

-- Turns about half of pieces i..j (by the hash of seed) end for end: a
-- piece that runs along its line (a lightning segment) then shows its other
-- face, so a chain of them never repeats. alt, when set, also alternates
-- their frames between 1 and 2.
function Effects.varyPieces(i, j, seed, alt)
    local P = Effects.pieces
    for k = i, j do
        local o = P[k]
        if Effects.hash(seed, k) < 0.5 then o.rot = o.rot + math.pi end
        if alt and o.frame and o.frame < 3 then o.frame = 1 + (k + alt) % 2 end
    end
end

-- A canvas for pieces reaching half art px from the centre (sizes kept in
-- steps of 16, so a growing ring reuses a few).
function Effects.canvas(half)
    local cv = Effects.canvases[half]
    if not cv then
        cv = love.graphics.newCanvas(2 * half + 1, 2 * half + 1)
        cv:setFilter("nearest", "nearest")
        Effects.canvases[half] = cv
    end
    return cv
end

-- Draws pieces 1..n of entity art round (cx, cy) on screen at clock t: the
-- bodies at bodyA, then the light (the halo at haloA, the glow at glowA)
-- added on the same grid. color (optional) tints both.
function Effects.drawPieces(art, n, cx, cy, t, bodyA, glowA, haloA, color)
    local sprites = Effects.sprites
    local e = sprites and sprites.entities[art]
    if not e or n < 1 then return end
    local P = Effects.pieces
    local reach = 0
    for i = 1, n do
        local o = P[i]
        reach = math.max(reach, math.abs(o.x), math.abs(o.y))
    end
    local half = math.ceil((reach + math.max(e.w, e.h)) / 16) * 16
    local x0 = math.floor(cx - (half + 0.5) * SCALE + 0.5)
    local y0 = math.floor(cy - (half + 0.5) * SCALE + 0.5)
    local r, g, b = 1, 1, 1
    if color then r, g, b = color[1], color[2], color[3] end
    if bodyA > 0 then
        local cv = Effects.canvas(half)
        love.graphics.push("all")
        love.graphics.setCanvas(cv)
        love.graphics.origin()
        love.graphics.setShader()
        love.graphics.setScissor()
        love.graphics.clear(0, 0, 0, 0)
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(1, 1, 1, 1)
        for i = 1, n do
            local o = P[i]
            local a = e.anims[o.anim]
            if a then
                local f = o.frame or sprites:frameAt(art, o.anim, t + o.phase)
                love.graphics.draw(e.image, a.quads[f] or a.quads[#a.quads], half + o.x + 0.5, half + o.y + 0.5,
                    o.rot, o.sx, 1, e.ax, e.ay)
            end
        end
        love.graphics.pop()
        love.graphics.setColor(r, g, b, bodyA)
        love.graphics.draw(cv, x0, y0, 0, SCALE, SCALE)
    end
    if glowA > 0 or haloA > 0 then
        love.graphics.setBlendMode("add")
        for pass = 1, 2 do
            local img, alpha = e.image, glowA
            if pass == 1 then img, alpha = e.halo, haloA end
            if img and alpha > 0 then
                love.graphics.setColor(r, g, b, alpha)
                for i = 1, n do
                    local o = P[i]
                    local name = glowOf[o.anim]
                    local a = e.anims[name]
                    if a then
                        local f = o.frame or sprites:frameAt(art, name, t + o.phase)
                        love.graphics.draw(img, a.quads[f] or a.quads[#a.quads], x0 + (half + o.x + 0.5) * SCALE,
                            y0 + (half + o.y + 0.5) * SCALE, o.rot, o.sx * SCALE, SCALE, e.ax, e.ay)
                    end
                end
            end
        end
        love.graphics.setBlendMode("alpha")
    end
end

-- A fresh run: no leftover particles, effects or rings.
function Effects.clear()
    Effects.particles, Effects.list, Effects.rings = {}, {}, {}
end

return Effects
