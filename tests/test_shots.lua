-- Phase 3 (research/items-design.md): the shot types, which replace the spit.
local Game = require("game")
local Shots = require("shots")
local Pool = require("pool")
local Stats = require("stats")
local Creatures = require("creatures")
local Traits = require("traits")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function run(items, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fireOnce(g)
    g.fireCooldown = 0
    g:update(DT, {})
end

local function globs(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "player" then n = n + 1 end end
    return n
end

return {
    -- (Ported from the old cards' version at the phase D cleanup; Twin Maws
    -- is a keystone now, so it is no longer in the plain offers.)
    ["one shot type at a time; the non-glob ones end the spit items"] = function(t)
        local g = run({ "acid_jet" })
        local c = Creatures.get("spitfin")
        local provides = Traits.provides(g, c.provides, c.dashBurst)
        t.ok(not provides.glob, "no glob any more")
        t.ok(Shots.silenced(g, "venom_streamers", 1), "the beam leaves the spit items nothing to do")
        local rng = RNG.new(4)
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, g, 2, { provides = provides })) do
                t.ok(not Pool.def(id).shot, "a second shot type: " .. id)
                t.ok(not Shots.silenced(g, id, 1), "a card the shot type leaves nothing to do: " .. id)
            end
        end
        local s = run({ "spine_burst" })
        t.ok(Traits.provides(s, c.provides, c.dashBurst).glob, "Spine Burst still fires globs")
        -- (By id too: the cleanup of 2026-11-30 left the cards without their
        -- shot flag, so a run could grow all three and fire one, chosen in a
        -- table's order that changed from one launch to the next.)
        for id in pairs(Shots.SHOTS) do t.ok(Pool.def(id).shot, id .. " is a shot type") end
        local sp = Traits.provides(s, c.provides, c.dashBurst)
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, s, 2, { provides = sp })) do
                t.ok(not Shots.SHOTS[id], "with Spine Burst grown, another shot type offered: " .. id)
            end
        end
    end,

    ["a run holding two shot types fires the same one every launch"] = function(t)
        local g = run({ "shock_coil", "spine_burst" })
        t.eq(Shots.held(g), "spine_burst", "the first in Shots.ORDER")
    end,


    ["Acid Jet: a beam instead of a volley, burning its column"] = function(t)
        local g = run({ "acid_jet" })
        local x, y = center(g)
        local inLine, aside = fish(g, x, y - 250, 50), fish(g, x + 120, y - 250, 50)
        fireOnce(g)
        t.eq(globs(g), 0, "no globs")
        t.ok(g.shots and g.shots.beam, "a beam")
        H.run(g, Shots.JET_TIME[1])
        t.ok(inLine.hp < 50, "it burns the fish in its line")
        t.eq(aside.hp, 50, "not the one aside")
        t.ok(not g.shots.beam, "and stops")
    end,

    ["Spine Burst: a cone of real globs"] = function(t)
        local g = run({ "spine_burst" })
        fireOnce(g)
        t.eq(globs(g), Shots.SPINE_COUNT[1])
        local left, right = 0, 0
        for _, b in ipairs(g.bullets) do
            if b.vx < 0 then left = left + 1 elseif b.vx > 0 then right = right + 1 end
            t.ok((b.pierce or 0) >= 1, "each spine pierces a fish")
        end
        t.eq(left, right, "a symmetric cone")
    end,

    ["Shock Coil: a ring that hits each fish it crosses once"] = function(t)
        local g = run({ "shock_coil" })
        local x, y = center(g)
        local near, far = fish(g, x + 100, y - 60, 50), fish(g, x + 320, y - 200, 50)
        fireOnce(g)
        H.run(g, 0.6)                        -- the ring is spent by 0.53 s; the next comes at 0.68 (0.75 s at the spit's +10% rate)
        t.near(near.hp, 50 - Shots.COIL_DAMAGE[1] * g.stats.damage, 1e-6, "hit once")
        t.eq(far.hp, 50, "out of reach")
        t.eq(#g.shots.coils, 0, "the ring fades")
    end,

    ["a shot type's cycle runs at the creature's spit rate"] = function(t)
        local g = run({ "shock_coil" })   -- (was Tongue Lash, retired)
        fireOnce(g)
        t.near(g.fireCooldown, g.stats.fireCooldown * Shots.COIL_CYCLE[1] / Stats.BASE.fireCooldown - DT, 0.02)
    end,
}
