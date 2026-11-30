-- Phase 3 (research/items-design.md): the shot types, which replace the spit.
local Game = require("game")
local Items = require("items")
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
    ["one shot type at a time; the non-glob ones end the spit items but the two that shape them"] = function(t)
        local g = run({ "acid_jet" })
        local c = Creatures.get("spitfin")
        local provides = Traits.provides(g, c.provides, c.dashBurst)
        t.ok(not provides.glob, "no glob any more")
        local rng = RNG.new(4)
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, g, 2, { provides = provides })) do
                t.ok(not Pool.def(id).shot, "a second shot type: " .. id)
                t.ok(Pool.def(id).needs ~= "glob" or Pool.def(id).orNeeds == "shottype", "a spit item: " .. id)
            end
        end
        local seen = {}
        for _ = 1, 3000 do
            for _, id in ipairs(Pool.offer(rng, g, 3, { provides = provides })) do seen[id] = true end
        end
        t.ok(seen.spread and seen.twin_cannons, "Spore Sacs and Twin Maws still offered: they shape it")
        local s = run({ "spine_burst" })
        t.ok(Traits.provides(s, c.provides, c.dashBurst).glob, "Spine Burst still fires globs")
    end,

    ["Twin Maws and Spore Sacs shape the shot types"] = function(t)
        local Shots = require("shots")
        local SH = Shots.SHAPE
        -- Acid Jet: a beam per maw, wider with Spore Sacs.
        local g = run({ "acid_jet", "twin_cannons", "spread" })
        fireOnce(g)
        t.eq(#g.shots.beam.offsets, 2, "two beams for two maws")
        t.near(g.shots.beam.width, Items.JET_WIDTH[1] * (1 + SH.JET_WIDEN), 1e-9, "wider")
        local x, y = center(g)
        local left = fish(g, x + g.shots.beam.offsets[1], y - 250, 50)
        local right = fish(g, x + g.shots.beam.offsets[2], y - 250, 50)
        H.run(g, Items.JET_TIME[1])
        t.ok(left.hp < 50 and right.hp < 50, "each beam burns its column")
        -- Shock Coil: a ring per maw, the second just after the first.
        local c = run({ "shock_coil", "twin_cannons" })
        fireOnce(c)
        t.eq(#c.shots.coils, 2)
        t.ok(c.shots.coils[2].wait > 0, "the second waits")
        -- Roe Mortar: a sac more per maw; Spore Sacs burst into spore globs.
        local m = run({ "roe_mortar", "twin_cannons", "spread" })
        -- No school: the sacs land in open water, where the spores fly free.
        fireOnce(m)
        t.eq(#m.shots.sacs, Items.MORTAR_SACS[1] + 1)
        H.run(m, Items.MORTAR_FLIGHT + DT * 2)
        t.ok(globs(m) >= SH.SAC_SPORES, "spore globs from the bursts")
        -- Tongue Lash: a lash back the other way per extra maw; longer.
        local l = run({ "tongue_lash", "twin_cannons", "spread" })
        fireOnce(l)
        local first = l.shots.tongue
        t.near(first.reach, Items.TONGUE_REACH[1] * (1 + SH.TONGUE_GROW), 1e-9)
        t.eq(first.again, 1)
        H.run(l, 2 * Items.TONGUE_OUT + first.sweep + DT * 2)
        t.ok(l.shots.tongue and l.shots.tongue.dir == -first.dir, "then a lash back the other way")
    end,

    ["Acid Jet: a beam instead of a volley, burning its column"] = function(t)
        local g = run({ "acid_jet" })
        local x, y = center(g)
        local inLine, aside = fish(g, x, y - 250, 50), fish(g, x + 120, y - 250, 50)
        fireOnce(g)
        t.eq(globs(g), 0, "no globs")
        t.ok(g.shots and g.shots.beam, "a beam")
        H.run(g, Items.JET_TIME[1])
        t.ok(inLine.hp < 50, "it burns the fish in its line")
        t.eq(aside.hp, 50, "not the one aside")
        t.ok(not g.shots.beam, "and stops")
    end,

    ["Spine Burst: a cone of real globs"] = function(t)
        local g = run({ "spine_burst" })
        fireOnce(g)
        t.eq(globs(g), Items.SPINE_COUNT[1])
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
        H.run(g, 0.7)                        -- the ring is spent by 0.53 s; the next comes at 0.75
        t.near(near.hp, 50 - Items.COIL_DAMAGE[1] * g.stats.damage, 1e-6, "hit once")
        t.eq(far.hp, 50, "out of reach")
        t.eq(#g.shots.coils, 0, "the ring fades")
    end,

    ["Roe Mortar: a sac lands on the thickest school and bursts"] = function(t)
        local g = run({ "roe_mortar" })
        local x, y = center(g)
        local lone = fish(g, x - 200, y - 250, 50)
        local a, b, c = fish(g, x + 150, y - 300, 50), fish(g, x + 180, y - 310, 50), fish(g, x + 160, y - 280, 50)
        fireOnce(g)
        t.eq(#g.shots.sacs, Items.MORTAR_SACS[1])
        local events = 0
        for _ = 1, math.floor((Items.MORTAR_FLIGHT + 0.1) / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "mortar") then events = events + 1 end
        end
        t.eq(events, 1, "it burst")
        local d = Items.MORTAR_DAMAGE * g.stats.damage
        t.ok(a.hp <= 50 - d + 1e-6 and b.hp <= 50 - d + 1e-6 and c.hp <= 50 - d + 1e-6, "the school took it")
        t.eq(lone.hp, 50, "not the lone fish")
    end,

    -- It sweeps an arc in front (the user's playtest notes, 2026-11-29: like a
    -- sword): every fish in its reach across the arc is hit once a lash; one
    -- beyond its reach, or behind, is not.
    ["Tongue Lash: sweeps an arc in front, hitting each fish it crosses once"] = function(t)
        local g = run({ "tongue_lash" })
        local x, y = center(g)
        local up = fish(g, x, y - 150, 50)
        local left = fish(g, x - 150, y - 20, 50)
        local right = fish(g, x + 150, y - 20, 50)
        local far = fish(g, x + 40, y - Items.TONGUE_REACH[1] - 80, 50)
        local below = fish(g, x, y + 160, 50)
        fireOnce(g)
        H.run(g, 2 * Items.TONGUE_OUT + Items.TONGUE_SWEEP[1] + 0.05)
        local d = Items.TONGUE_DAMAGE * g.stats.damage
        for name, a in pairs({ up = up, left = left, right = right }) do
            t.near(a.hp, 50 - d, 1e-6, name .. ": hit once")
        end
        t.eq(far.hp, 50, "out of reach")
        t.eq(below.hp, 50, "behind it")
    end,

-- A bug the balance bot found (2026-11-29): with no fish to aim at, a
    -- sac flew 300 px above you, so in a boss fight it mostly missed the
    -- boss and a run holding Roe Mortar could stall there. It aims at the
    -- boss's nearest open part instead.
    ["Roe Mortar: in a boss fight, the sac aims at the boss"] = function(t)
        local g = H.startAtWave(4)
        H.give(g, "roe_mortar")
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        t.ok(g.boss, "the boss arrived")
        g.player.invulnerable = 999
        g.boss.entering, g.boss.cy = 0, g.boss.targetY      -- arrived (as test_boss.lua does)
        H.calm(g)
        g.fireCooldown = math.huge
        local function hp()
            local n = 0
            for _, p in pairs(g.boss.parts) do n = n + p.hp end
            return n
        end
        local before = hp()
        g.fireCooldown = 0
        g:update(DT, {})
        g.fireCooldown = math.huge
        H.run(g, Items.MORTAR_FLIGHT + 0.1)
        t.ok(g.boss and hp() < before, "it hurt the boss")
    end,

-- The bot's stalls (2026-11-29): the sac only aimed at fish above you
    -- and within 520 px, so fry crawling up from below, or a school far
    -- across the screen, were never hit. A lob can land anywhere.
    -- Aimed (2026-11-30): it lobs at the thickest school ahead of the aim,
    -- below you too when you aim down.
    ["Roe Mortar: it lobs at the school ahead of your aim, even below you"] = function(t)
        local g = run({ "roe_mortar" })
        local x, y = center(g)
        local below = fish(g, x + 60, y + 30, 50)
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = 0.6, aimY = 0.8 })        -- aimed down, toward it
        local sac = g.shots.sacs[1]
        t.ok(sac and math.abs(sac.x1 - below.cx) < 1 and math.abs(sac.y1 - below.cy) < 1, "aimed at the fish below")
        local up = run({ "roe_mortar" })
        local ux, uy = center(up)
        fish(up, ux + 60, uy + 30, 50)
        up.fireCooldown = 0
        up:update(DT, { fire = true, aimX = 0, aimY = -1 })           -- aimed up: not the fish behind
        local s2 = up.shots.sacs[1]
        t.ok(s2 and s2.y1 < uy - 100, "aimed up, it lobs ahead, not behind")
    end,

    ["a shot type's cycle runs at the creature's spit rate"] = function(t)
        local g = run({ "tongue_lash" })
        fireOnce(g)
        t.near(g.fireCooldown, g.stats.fireCooldown * Items.TONGUE_CYCLE[1] / Stats.BASE.fireCooldown - DT, 0.02)
    end,
}
