-- The item pool (pool.lua; research/items-design.md): one pool of the former
-- mutations and trophies, each taken at most once a run, 2 offers a pick.
local Pool = require("pool")
local Upgrades = require("upgrades")
local Items = require("items")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

-- A bare run state for offers.
local function run(held)
    local s = { upgrades = {}, items = {} }
    for _, id in ipairs(held or {}) do Pool.take(s, id) end
    return s
end

local SPITFIN = Creatures.DEFS.spitfin.provides

return {
    -- The owner, 2026-12-01: the shop's odds "slightly weighted towards
    -- getting cards for unoccupied body parts".
    ["in the shop, cards for an open, empty body part come up a little more"] = function(t)
        local Body = require("body")
        local g = H.started(4)
        for _, id in ipairs({ "venom_glands", "pierce", "barbed_fins" }) do H.give(g, id) end
        local function share(bias)
            local rng, hits, total = RNG.new(11), 0, 0
            for _ = 1, 300 do
                for _, id in ipairs(Pool.offer(rng, g, 6, { emptyBias = bias, passed = {} })) do
                    total = total + 1
                    local slot = Body.slot(id)
                    if slot ~= "CREST" and #Body.occupants(g, slot) == 0 then hits = hits + 1 end
                end
            end
            return hits / total
        end
        local plain, tilted = share(nil), share(Pool.EMPTY_BIAS)
        t.ok(tilted > plain + 0.03, string.format("empty parts: %.2f, tilted %.2f", plain, tilted))
        t.ok(tilted < plain + 0.3, "only a little")
    end,

    -- (Rewritten with the new cards at the phase D cleanup: the rules the
    -- old cards' versions of these tests guarded.)
    ["a creature is never offered a card it cannot use"] = function(t)
        local rng = RNG.new(5)
        local Game = require("game")
        for _ = 1, 400 do
            local g = Game.new({ seed = 1 })
            g:setCreature("deepshell")
            g:keypressed("return")
            for _, id in ipairs(Pool.offer(rng, g, 4, { provides = Creatures.DEFS.deepshell.provides })) do
                t.ok(id ~= "ink_gland", "Ink Gland is not the Deepshell's")
            end
        end
        local a = Game.new({ seed = 1 })
        a:setCreature("anglerfish")
        a:keypressed("return")
        for _ = 1, 400 do
            for _, id in ipairs(Pool.offer(rng, a, 4, { provides = Creatures.DEFS.anglerfish.provides })) do
                t.ok(id ~= "skewer", "Skewer is not the Anglerfish's")
            end
        end
    end,

    ["a card that needs a mark is not offered until the run can cause it"] = function(t)
        local rng, seen = RNG.new(9), false
        local Game = require("game")
        local g = Game.new({ seed = 1 })
        g:keypressed("return")
        g.run.bosses = 2                                  -- (every slot open)
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, g, 4, { provides = SPITFIN })) do
                t.ok(id ~= "stonefish_gaze" and id ~= "red_tide_vial", "nothing poisons yet: " .. id)
            end
        end
        Pool.take(g, "barbed_fins")                       -- a card that poisons
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, g, 4, { provides = SPITFIN })) do
                if id == "stonefish_gaze" or id == "red_tide_vial" then seen = true end
            end
        end
        t.ok(seen, "with poison, its payoffs come")
    end,

    ["one pool: every card, once"] = function(t)
        local Cards = require("cards")
        t.eq(#Pool.ORDER, #Cards.ORDER)
        local seen = {}
        for _, id in ipairs(Pool.ORDER) do
            t.ok(not seen[id], "listed twice: " .. id)
            seen[id] = true
            t.ok(Pool.def(id), id .. " is a card")
            t.ok(Pool.RARITY_WEIGHT[Pool.rarity(id)], id .. " rarity")
        end
    end,

    ["offers: two distinct items, never one held, the same by seed"] = function(t)
        local s = run({ "gorge", "rapid_fire" })
        local a, b = RNG.new(5), RNG.new(5)
        for _ = 1, 200 do
            local o = Pool.offer(a, s, 2, { provides = SPITFIN })
            t.eq(#o, 2)
            t.ok(o[1] ~= o[2], "a duplicate")
            for _, id in ipairs(o) do t.ok(not Pool.held(s, id), "offered a held item: " .. id) end
            t.eq(table.concat(o, ","), table.concat(Pool.offer(b, s, 2, { provides = SPITFIN }), ","))
        end
        local all = {}
        for _, id in ipairs(Pool.ORDER) do all[#all + 1] = id end
        t.eq(#Pool.offer(RNG.new(1), run(all), 2), 0, "everything held: nothing offered")
    end,

    ["a boss's pick offers rare and epic items only"] = function(t)
        local rng = RNG.new(8)
        local rares = 0
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(rng, run(), 2, { boss = true, provides = SPITFIN })) do
                t.ok(Pool.rarity(id) ~= "common", "a common in a boss pick: " .. id)
                rares = rares + 1
            end
        end
        t.eq(rares, 600)
    end,

    ["rarer items come up less often"] = function(t)
        local rng, seen = RNG.new(77), {}
        for _ = 1, 4000 do
            for _, id in ipairs(Pool.offer(rng, run(), 2, { provides = SPITFIN })) do
                local r = Pool.rarity(id)
                seen[r] = (seen[r] or 0) + 1
            end
        end
        local function per(r)
            local n = 0
            for _, id in ipairs(Pool.ORDER) do if Pool.rarity(id) == r then n = n + 1 end end
            return seen[r] / n
        end
        t.ok(per("common") > per("rare"), "a common item beats a rare one")
        t.ok(per("rare") > per("epic"), "a rare item beats an epic one")
    end,

    ["an item passed over comes up less often"] = function(t)
        local function count(passed)
            local rng, n = RNG.new(11), 0
            for _ = 1, 3000 do
                for _, id in ipairs(Pool.offer(rng, run(), 2, { provides = SPITFIN, passed = passed })) do
                    if id == "barbed_fins" then n = n + 1 end   -- (a common open from the start)
                end
            end
            return n
        end
        local fresh, once, twice = count({}), count({ barbed_fins = 1 }), count({ barbed_fins = 2 })
        t.ok(once < fresh and twice < once, string.format("%d > %d > %d", fresh, once, twice))
    end,


    -- The item overhaul's offers (research/item-overhaul.md 6): card 1 is
    -- the Build card, from a family the run has grown.
    ["the Build card comes from a family the run has grown"] = function(t)
        local Families = require("families")
        local rng, s = RNG.new(5), run({ "heavy_rounds", "velocity" })
        for _ = 1, 300 do
            local o = Pool.offer(rng, s, 3, { provides = SPITFIN, held = { ACID = 2 } })
            local ok = false
            for _, f in ipairs(Families.list(o[1])) do if f == "ACID" then ok = true end end
            t.ok(ok, "card 1 is Acid: " .. o[1])
        end
    end,

    ["the Native card leans to the creature's native families"] = function(t)
        local Families = require("families")
        local rng, s = RNG.new(6), run()
        local native, wild = 0, 0
        local nat = { VENOM = true, LIGHT = true }
        local function isNative(id)
            for _, f in ipairs(Families.list(id)) do if nat[f] then return true end end
            return false
        end
        for _ = 1, 3000 do
            local o = Pool.offer(rng, s, 3, { provides = SPITFIN, natives = { "VENOM", "LIGHT" } })
            if isNative(o[2]) then native = native + 1 end
            if isNative(o[3]) then wild = wild + 1 end
        end
        t.ok(native > wild * 1.2, "card 2 leans native: " .. native .. " against " .. wild)
    end,

    ["the pity rule: the Wild card is rare or better"] = function(t)
        local rng, s = RNG.new(7), run()
        for _ = 1, 200 do
            local o = Pool.offer(rng, s, 3, { provides = SPITFIN, pity = true })
            t.ok(Pool.rarity(o[3]) ~= "common", "card 3: " .. o[3])
        end
    end,

    ["a card folded into a rank is never offered"] = function(t)
        local rng, s = RNG.new(8), run()
        for _ = 1, 500 do
            for _, id in ipairs(Pool.offer(rng, s, 3, { provides = SPITFIN })) do
                t.ok(id ~= "blood_frenzy", "Blood Frenzy is Blood's rank 2 now")
            end
        end
    end,

    ["a reroll shows new items while others remain"] = function(t)
        local rng = RNG.new(3)
        for _ = 1, 100 do
            local first = Pool.offer(rng, run(), 2, { provides = SPITFIN })
            local second = Pool.offer(rng, run(), 2, { provides = SPITFIN, avoid = first })
            for _, id in ipairs(second) do
                for _, old in ipairs(first) do t.ok(id ~= old, "the reroll repeated " .. id) end
            end
        end
    end,
}
