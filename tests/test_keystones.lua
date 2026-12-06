-- Phase 6 keystones (keystones.lua): rare items that each change one rule of
-- the game. Only in a boss's spoils, at most one a run, each opened by a
-- milestone; and each one doing its job.
local Game = require("game")
local Pool = require("pool")
local function tiers(id)                -- (a card's texts in lang/en.lua: "card.<id>.text.<tier>")
    local n = 0
    while require("lang").has("card." .. id .. ".text." .. (n + 1)) do n = n + 1 end
    return n
end
local Keystones = require("keystones")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local KEYSTONES = { "undertow", "living_jaw", "thrall", "meat_shield" }

local function run(items, tier, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do
        H.give(g, id)
        for _ = 2, tier or 1 do H.upgrade(g, id) end
    end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(DT, {})
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fish(g, dx, dy, hp)
    local x, y = center(g)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x + dx, cy = y + dy, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function count(list, id)
    for _, x in ipairs(list) do if x == id then return true end end
    return false
end

return {
    ["the four keystones are defined, with three tiers, as keystone rarity"] = function(t)
        for _, id in ipairs(KEYSTONES) do
            local def = Pool.def(id)
            t.ok(def and def.keystone, id)
            t.eq(def.rarity, "keystone", id)
            t.eq(tiers(id), 3, id .. ": three tiers")
            t.ok(count(Pool.ORDER, id), id .. " is in the pool")
        end
    end,

    ["keystones come only in a boss's spoils, one a run, and not while locked"] = function(t)
        local g = run({})
        local spitfin = Creatures.DEFS.spitfin.provides
        local seenLevel, seenBoss = false, false
        local r = RNG.new(3)
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(r, g, 3, { provides = spitfin })) do
                if Pool.def(id).keystone then seenLevel = true end
            end
            for _, id in ipairs(Pool.offer(r, g, 3, { provides = spitfin, boss = true })) do
                if Pool.def(id).keystone then seenBoss = true end
            end
        end
        t.ok(not seenLevel, "never in a level-up pick")
        t.ok(seenBoss, "offered in a boss's spoils")
        local locked = { undertow = true, living_jaw = true, thrall = true, meat_shield = true }
        local any = false
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(r, g, 3, { provides = spitfin, boss = true, locked = locked })) do
                if locked[id] then any = true end
            end
        end
        t.ok(not any, "a locked keystone is never offered")
        local h = run({ "thrall" })
        local other = false
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(r, h, 3, { provides = spitfin, boss = true })) do
                if Pool.def(id).keystone then other = true end
            end
        end
        t.ok(not other, "a run that holds one is offered no other")
    end,

    -- The systems synthesis (2026-12-02, the owner's pick): keystones are the
    -- families' legendaries. At the first boss, one of a family grown; from
    -- the second, of a family at rank 4; Twin Maws (no family) always.
    ["a boss's keystones: a family grown at the first boss, rank 4 from the second"] = function(t)
        local g = run({})
        local K = Pool.def("pestilence")                 -- (Venom)
        g.run.bosses, g.ranks = 1, {}
        t.ok(not Pool.keystoneOpen(g, K), "no Venom grown: not at the first boss")
        g.ranks = { VENOM = 1 }
        t.ok(Pool.keystoneOpen(g, K), "one Venom card: yes")
        g.run.bosses = 2
        t.ok(not Pool.keystoneOpen(g, K), "the second boss: Venom 1 is not enough")
        g.ranks.VENOM = 4
        t.ok(Pool.keystoneOpen(g, K), "Venom at rank 4: yes")
        g.ranks = {}
        t.ok(Pool.keystoneOpen(g, Pool.def("twin_cannons")), "Twin Maws, of no family, always")
    end,

    ["Undertow: a shot that comes close turns back as your own"] = function(t)
        local g = run({ "undertow" })
        local x, y = center(g)
        local b = { x = x - 4, y = y - 60 - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 300 }
        g.bullets = { b }
        g:update(DT, {})
        t.ok(H.hasEvent(g, "undertow"), "it turned")
        local mine, theirs = 0, 0
        for _, s in ipairs(g.bullets) do
            if s.owner == "player" then mine = mine + 1; t.ok(s.vy < 0, "flying back up") else theirs = theirs + 1 end
        end
        t.eq(mine, 1); t.eq(theirs, 0)
        -- A second shot right away waits for the undertow to gather again.
        g.bullets[#g.bullets + 1] = { x = x - 4, y = y - 50 - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        g:update(DT, {})
        t.ok(not H.hasEvent(g, "undertow"), "one a beat (0.6 s at I)")
        H.run(g, Keystones.T.undertow.every[1])
        local turned = false
        for _, s in ipairs(g.bullets) do if s.owner == "alien" then turned = true end end
        t.ok(not turned, "and then it turns the next")
    end,

    ["Living Jaw: the Jaw strikes the thickest school on its own, free"] = function(t)
        local g = run({ "living_jaw" })
        g.pulses = {}                                   -- no flank opens on its 12 s (swarm.lua pulses)
        local lone = fish(g, -300, -250, 5)
        local school = {}
        for k = 1, 4 do school[k] = fish(g, 150 + (k - 2) * 20, -250, 5) end
        local charges = g.bombCharges
        local struck = false
        for _ = 1, math.ceil((Keystones.T.living_jaw.every[1] + 0.1) / DT) do
            g:update(DT, {})
            struck = struck or H.hasEvent(g, "livingjaw") ~= nil
        end
        t.ok(struck, "it struck within 12 s at I")
        local left = 0
        for _, a in ipairs(school) do if H.contains(g.aliens, a) then left = left + 1 end end
        t.eq(left, 0, "the whole school was devoured")
        t.ok(H.contains(g.aliens, lone), "the lone fish was not the target")
        t.eq(g.bombCharges, charges, "no Jaw charge spent")
    end,

    ["Thrall: a kill rises as an ally that hunts and bites"] = function(t)
        local saved = Keystones.T.thrall.chance[1]
        Keystones.T.thrall.chance[1] = 1                      -- every kill rises, for the test
        local g = run({ "thrall" })
        local victim = fish(g, 0, -120, 0.01)
        local prey = fish(g, 200, -260, 20)
        for i = #g.aliens, 1, -1 do
            if g.aliens[i] == victim then Game.killAlienForTest(g, i) end
        end
        local rose = false
        for _ = 1, math.ceil(2.5 / DT) do
            g:update(DT, {})
            rose = rose or H.hasEvent(g, "thrallrise") ~= nil
        end
        Keystones.T.thrall.chance[1] = saved
        t.ok(rose, "the kill rose")
        t.ok(prey.hp < 20, "and the thrall bit the next fish")
        H.run(g, Keystones.T.thrall.life + 0.5)
        t.eq(#g.keystone.thralls, 0, "it is gone when its time runs out")
    end,

    ["every creature runs with each keystone at III without error"] = function(t)
        for _, c in ipairs(Creatures.ORDER) do
            for _, id in ipairs(KEYSTONES) do
                local g = Game.new({ seed = 11, creature = c })
                g:keypressed("return")
                H.give(g, id); H.upgrade(g, id); H.upgrade(g, id)
                g.player.invulnerable = 999
                H.run(g, 8)
                t.ok(g.mode ~= nil, c .. " with " .. id)
            end
        end
    end,
}
