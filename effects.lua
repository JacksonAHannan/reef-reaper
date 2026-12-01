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
    rings = {},                -- expanding shock rings
    -- coral_dark, coral_mid, haze
    GORE = { dark = hex("#79264F"), blood = hex("#C63F5B"), bone = hex("#A3ABC6") },
}
local IVORY = hex("#EDF0DF")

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
    Effects.spawn(x, y, math.floor(6 * power + 0.5), G.blood, 150 * power, 2, 90, nil, list)
    Effects.spawn(x, y, math.floor(4 * power + 0.5), IVORY, 190 * power, 2, 170, nil, list)
    Effects.spawn(x, y, math.floor(2 * power + 0.5), G.bone, 140 * power, 3, 150, nil, list)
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

function Effects.draw(list)
    list = list or Effects.particles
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
function Effects.addSprite(name, anim, x, y, flip, rot)
    local sprites = Effects.sprites
    if not (sprites and sprites:has(name, anim)) then return end
    local list = Effects.list
    list[#list + 1] = { name = name, anim = anim, x = x, y = y, t = 0, flip = flip, rot = rot }
end

-- A shock ring growing to radius over dur seconds.
function Effects.addRing(x, y, radius, dur)
    local rings = Effects.rings
    rings[#rings + 1] = { x = x, y = y, radius = radius, t = 0, dur = dur }
end

function Effects.updateSprites(dt)
    local list, sprites = Effects.list, Effects.sprites
    for i = #list, 1, -1 do
        local e = list[i]
        e.t = e.t + dt
        local _, done = sprites:frameAt(e.name, e.anim, e.t)
        if done then table.remove(list, i) end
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
            sprites:draw(e.name, e.anim, sprites:frameAt(e.name, e.anim, e.t), e.x, e.y, e.flip, nil, e.rot)
        end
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

-- A fresh run: no leftover particles, effects or rings.
function Effects.clear()
    Effects.particles, Effects.list, Effects.rings = {}, {}, {}
end

return Effects
