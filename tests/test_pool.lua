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
    ["one pool: every former mutation and trophy, once"] = function(t)
        -- (With a part live, its new cards stand in its old ones' place: cards.lua.)
        local Cards, Body = require("cards"), require("body")
        local want, counted = 0, {}
        for _, list in ipairs({ Upgrades.ORDER, Items.ORDER }) do
            for _, id in ipairs(list) do
                if not Body.retired(id) and not Cards.live(id) then want = want + 1 end
            end
        end
        for _, id in ipairs(Cards.ORDER) do if Cards.live(id) then want = want + 1 end end
        t.eq(#Pool.ORDER, want)
        local seen = {}
        for _, id in ipairs(Pool.ORDER) do
            t.ok(not seen[id], "listed twice: " .. id)
            seen[id] = true
            t.ok(Pool.source(id), id .. " has a source")
            t.ok(Pool.RARITY_WEIGHT[Pool.rarity(id)], id .. " rarity")
        end
    end,

    ["taking an item: a former mutation gets its power, a former trophy is held"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local s = run({ "venom_glands", "gorge" })
        t.eq(s.upgrades.venom_glands, 3, "its power at tier I")
        t.eq(s.items.gorge, 1, "its tier")
        t.eq(Pool.tier(s, "venom_glands"), 1)
        t.ok(Pool.held(s, "venom_glands") and Pool.held(s, "gorge"))
        t.ok(not Pool.held(s, "rapid_fire"))
        t.eq(Pool.count(s), 2)
        end)
    end,

    ["upgrading: tiers I to III, the effects follow"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local s = run({ "venom_glands", "gorge" })
        t.ok(Pool.upgrade(s, "venom_glands"))
        t.eq(Pool.tier(s, "venom_glands"), 2); t.eq(s.upgrades.venom_glands, 4)
        t.ok(Pool.upgrade(s, "venom_glands"))
        t.eq(s.upgrades.venom_glands, 5, "the old maximum at III")
        t.eq(Pool.upgrade(s, "venom_glands"), false, "nothing past III")
        t.ok(Pool.upgrade(s, "gorge")); t.eq(s.items.gorge, 2)
        t.eq(Pool.upgrade(s, "rapid_fire"), false, "only held items")
        t.eq(table.concat(Pool.upgradeable(s), ","), "gorge", "III is not upgradeable")
        for _, id in ipairs(Pool.ORDER) do
            for tier = 1, 3 do
                t.eq(type(Pool.text(id, "spitfin", tier)), "string", id .. " has a text at " .. Pool.ROMAN[tier])
            end
        end
        end)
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

    ["a creature is never offered an item it cannot use"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local rng = RNG.new(3)
        local eel = Creatures.DEFS.harpoon_eel.provides
        for _ = 1, 400 do
            for _, id in ipairs(Pool.offer(rng, run(), 2, { provides = eel })) do
                local def = Pool.def(id)
                t.ok(def.needs ~= "glob" or def.orNeeds == "harpoon", "the eel was offered " .. id)
            end
        end
        local seen = {}
        for _ = 1, 2000 do                     -- 58 items: the epic Twin Maws needs more draws to show
            for _, id in ipairs(Pool.offer(rng, run(), 2, { provides = SPITFIN })) do seen[id] = true end
        end
        t.ok(seen.pierce and seen.spread and seen.twin_cannons, "the Spitfin still gets the spit items")
        end)
    end,

    ["Dying Breath is offered only to a creature with a Jaw"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local rng = RNG.new(5)
        -- (A Hide card: offered once the Hide opens, after the first boss.)
        local function afterBoss() local s = run(); s.run = { bosses = 1 }; return s end
        for _, cid in ipairs({ "spitfin", "glass_medusa", "deepshell", "anglerfish" }) do
            for _ = 1, 600 do
                for _, id in ipairs(Pool.offer(rng, afterBoss(), 3, { provides = Creatures.DEFS[cid].provides })) do
                    t.ok(id ~= "dying_breath", "Dying Breath offered to the " .. cid)
                end
            end
        end
        local seen = false
        for _ = 1, 3000 do
            for _, id in ipairs(Pool.offer(rng, afterBoss(), 3, { provides = Creatures.DEFS.moray.provides })) do
                if id == "dying_breath" then seen = true end
            end
        end
        t.ok(seen, "the Moray is still offered it")
        end)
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

    ["holding one half of an evolution favours the other"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local function count(held)
            local rng, n = RNG.new(11), 0
            for _ = 1, 3000 do
                for _, id in ipairs(Pool.offer(rng, run(held), 2, { provides = SPITFIN })) do
                    if id == "barbed_tongue" then n = n + 1 end
                end
            end
            return n
        end
        t.ok(count({ "pierce" }) > count({}), "Barbed Tongue is favoured with Barbed Spines held")
        t.eq(Pool.partner("pierce"), "barbed_tongue")
        t.eq(Pool.partner("barbed_tongue"), "pierce")
        t.eq(Pool.partner("rapid_fire"), nil)
        end)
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
