-- The body (the item overhaul, phase 3; body.lua): organ slots. A slot holds
-- one card, and a new card for a full slot replaces the old one and takes
-- its tier; Hide opens after the first boss and Heart after the second, the
-- molt's shop opening with cards for the slot just opened; Twin Maws grows a
-- second Maw; a run's first two picks are slot cards; a card never replaces
-- its own evolution partner.
local Game = require("game")
local Body = require("body")
local Pool = require("pool")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

local SPITFIN = Creatures.DEFS.spitfin.provides

-- A run in the shop of its molt after boss n.
local function moltShop(n, seed, setup)
    local g = H.started(seed or 1)
    g.run.bosses = n
    if setup then setup(g) end
    g.mode, g.levelsBanked, g.bossPickDue, g.moltPickDue = "draft", 0, false, true
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    return g
end

-- How many of the offers are for part.
local function count(offers, part)
    local n = 0
    for _, id in ipairs(offers) do if Body.slot(id) == part then n = n + 1 end end
    return n
end

local function distinct(t, offers)
    local seen = {}
    for _, id in ipairs(offers) do
        t.ok(not seen[id], "offered twice: " .. id)
        seen[id] = true
    end
end

local SEEDS = 60

-- A run with ids taken through the pick (so slots and tiers apply).
local function grown(ids, tiers)
    local g = H.started(1)
    for k, id in ipairs(ids) do
        g.mode, g.levelsBanked, g.bossPickDue = "draft", 1, false
        g.draft = { kind = "item", offers = { id }, variants = {}, tiers = { (tiers and tiers[k]) or 1 } }
        g.wave = g.wave - 1
        g:draftPick(1)
        H.calmTide(g)
    end
    return g
end

return {
    ["every slot card is an item; the slots hold what the design says"] = function(t)
        -- (Every part: the new card set's twelve each, and the Crest's ten keystones, live.)
        local want = { MAW = 12, SPINE = 12, FINS = 12, GILLS = 12, EYES = 12, BELLY = 12, HIDE = 12, HEART = 12, CREST = 10 }
        local Cards = require("cards")
        for _, id in ipairs(Cards.ORDER) do                  -- (the expansion's, as it lands)
            local d = Cards.DEFS[id]
            if d.more or d.crestShop then want[d.part] = want[d.part] + 1 end   -- (and the shop's Crest)
        end
        for slot, n in pairs(want) do
            t.eq(#Body.MEMBERS[slot], n, slot)
            for _, id in ipairs(Body.MEMBERS[slot]) do t.ok(Pool.def(id), id .. " is an item") end
        end
        for _, id in ipairs(Pool.ORDER) do
            -- (The card set's shot types are Spine cards; this ran on none until
            -- their shot flag came back, 2026-12-02.)
            if Pool.def(id).shot then t.eq(Body.slot(id), "SPINE", id .. ": a shot type is a Spine card") end
            if Pool.def(id).keystone then t.eq(Body.slot(id), "CREST", id .. ": a keystone is a Crest") end
        end
        t.eq(Body.slot("heavy_rounds"), nil, "a stat card has no slot")
        for _, id in ipairs(Pool.ORDER) do t.ok(Body.slot(id), id .. ": every card is a part's") end
    end,

    ["a new card for a full slot replaces the old one and takes its tier"] = function(t)
        -- (Two places a part: the earliest of the lowest tier goes.)
        local g = grown({ "ink_gland", "glow_decoy", "razor_fins" }, { 3, 3, 1 })
        t.ok(not Pool.held(g, "ink_gland"), "Ink Gland let go")
        t.ok(Pool.held(g, "glow_decoy") and Pool.held(g, "razor_fins"), "Razor Fins in its place")
        t.eq(Pool.tier(g, "razor_fins"), 3, "at Ink Gland's III")
        t.eq(#g.run.swaps, 1)
        t.eq(g.run.swaps[1].from, "ink_gland")
    end,

    ["two places a part; Twin Maws grows a third Maw (a fourth at III)"] = function(t)
        local two = grown({ "venom_glands", "caustic_spit" })
        t.ok(Pool.held(two, "venom_glands") and Pool.held(two, "caustic_spit"), "two places")
        local full = grown({ "venom_glands", "caustic_spit", "rending_teeth" })
        t.ok(not Pool.held(full, "venom_glands"), "a third Maw card replaces")
        local three = grown({ "twin_cannons", "venom_glands", "caustic_spit", "rending_teeth" })
        t.ok(Pool.held(three, "venom_glands") and Pool.held(three, "rending_teeth"), "Twin Maws: three Maws")
        local more = grown({ "twin_cannons", "venom_glands", "caustic_spit", "rending_teeth", "mindrot" })
        t.eq(#Body.occupants(more, "MAW"), 3, "still three at I")
    end,

    ["a card never replaces its own evolution partner"] = function(t)
        local g = grown({ "razor_fins", "serrated_tooth" })
        t.ok(Pool.held(g, "razor_fins") and Pool.held(g, "serrated_tooth"), "both halves of Razor Wake grown")
    end,

    ["Hide and Eyes open after the first boss, Heart after the second"] = function(t)
        local s = { upgrades = {}, items = {}, run = { bosses = 0 } }
        for _, slot in ipairs({ "MAW", "SPINE", "FINS", "GILLS", "BELLY" }) do t.ok(Body.isOpen(s, slot), slot) end
        t.ok(not Body.isOpen(s, "HIDE") and not Body.isOpen(s, "EYES") and not Body.isOpen(s, "HEART"))
        local rng = RNG.new(4)
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(rng, s, 3, { provides = SPITFIN })) do
                local slot = Body.slot(id)
                t.ok(slot ~= "HIDE" and slot ~= "EYES" and slot ~= "HEART", "not offered while closed: " .. id)
            end
        end
        s.run.bosses = 1
        t.ok(Body.isOpen(s, "HIDE") and Body.isOpen(s, "EYES") and not Body.isOpen(s, "HEART"))
        s.run.bosses = 2
        t.ok(Body.isOpen(s, "HEART"))
    end,

    -- The molt's shop (the owner, 2026-12-08): two cards sure for each part it
    -- grew, the rest as any shop's.
    ["the first molt's shop is sure of two Hide and two Eyes cards; the rest are any part's"] = function(t)
        local fewest, others = { HIDE = 99, EYES = 99 }, {}
        for seed = 1, SEEDS do
            local g = moltShop(1, seed)
            local o = g.shop.offers
            t.eq(g.mode, "shop")
            t.eq(#o, Game.Shop.SIZE, "the shop's usual count")
            distinct(t, o)
            t.eq(Body.slot(o[1]), "HIDE"); t.eq(Body.slot(o[2]), "HIDE")
            t.eq(Body.slot(o[3]), "EYES"); t.eq(Body.slot(o[4]), "EYES")
            for part, n in pairs(fewest) do fewest[part] = math.min(n, count(o, part)) end
            for i = 5, #o do others[Body.slot(o[i])] = true end
        end
        t.eq(fewest.HIDE, 2, "two Hide cards sure, no more")
        t.eq(fewest.EYES, 2, "two Eyes cards sure, no more")
        for _, part in ipairs({ "MAW", "SPINE", "FINS", "GILLS", "BELLY", "CREST" }) do
            t.ok(others[part], "the rest deal " .. part .. " too")
        end
        t.ok(others.EYES or others.HIDE, "and can deal the new parts again")
    end,

    ["the second molt's shop is sure of two Heart cards; the rest are any part's"] = function(t)
        local fewest, others = 99, {}
        for seed = 1, SEEDS do
            local o = moltShop(2, seed).shop.offers
            t.eq(#o, Game.Shop.SIZE)
            distinct(t, o)
            t.eq(Body.slot(o[1]), "HEART"); t.eq(Body.slot(o[2]), "HEART")
            fewest = math.min(fewest, count(o, "HEART"))
            for i = 3, #o do others[Body.slot(o[i])] = true end
        end
        t.eq(fewest, 2, "two Heart cards sure, no more")
        for _, part in ipairs({ "MAW", "SPINE", "FINS", "GILLS", "EYES", "BELLY", "HIDE", "CREST" }) do
            t.ok(others[part], "the rest deal " .. part)
        end
    end,

    -- (The Crest is open from the start, so no molt's shop asks for it: the
    -- rule at the pool, which holds for any part.)
    ["the pool's sure cards work for the Crest as for any part"] = function(t)
        local rng, s = RNG.new(6), { upgrades = {}, items = {}, run = { bosses = 1 } }
        local fewest, others = 99, false
        for _ = 1, 200 do
            local o = Pool.offer(rng, s, 6, { provides = SPITFIN, slot = "CREST" })
            t.eq(#o, 6)
            distinct(t, o)
            t.eq(Body.slot(o[1]), "CREST"); t.eq(Body.slot(o[2]), "CREST")
            fewest = math.min(fewest, count(o, "CREST"))
            if count(o, "CREST") < #o then others = true end
        end
        t.eq(fewest, 2)
        t.ok(others)
    end,

    ["after the sure cards the Build card, the pity rule and the weights hold"] = function(t)
        local rng, s = RNG.new(12), { upgrades = {}, items = {}, run = { bosses = 1 } }
        local Families = require("families")
        for _ = 1, 200 do
            local o = Pool.offer(rng, s, 6, { provides = SPITFIN, slot = { "HIDE", "EYES" }, held = { ACID = 2 } })
            local acid = false
            for _, f in ipairs(Families.list(o[5])) do if f == "ACID" then acid = true end end
            t.ok(acid, "the first card after them is the Build card: " .. o[5])
        end
        for _ = 1, 200 do
            local o = Pool.offer(rng, s, 6, { provides = SPITFIN, slot = { "HIDE", "EYES" }, pity = true })
            t.ok(Pool.rarity(o[6]) ~= "common", "no room for a Wild card: the last is rare or better, " .. o[6])
        end
    end,

    ["too few of a new part's cards left: the usual rules fill the shop"] = function(t)
        local last = moltShop(1, 3).shop.offers[3]          -- (an Eyes card this run can be dealt)
        t.eq(Body.slot(last), "EYES")
        for _, left in ipairs({ 1, 0 }) do
            local g = moltShop(1, 3, function(g)
                g.banished = {}
                for _, id in ipairs(Body.MEMBERS.EYES) do
                    if not (left == 1 and id == last) then g.banished[id] = true end
                end
            end)
            local o = g.shop.offers
            t.eq(#o, Game.Shop.SIZE, left .. " Eyes left: the shop is full")
            distinct(t, o)
            t.eq(count(o, "EYES"), left, "the Eyes cards left")
            t.ok(count(o, "HIDE") >= 2, "the Hide's two")
        end
    end,

    ["a reroll or a banish in the molt's shop follows the usual rules"] = function(t)
        local rerolled, replaced = false, false
        for seed = 1, SEEDS do
            local g = moltShop(1, seed)
            t.eq(g.shop.newParts, nil, "the opening deal only")
            g.purse, g.banishes = 100000, 1
            t.ok(g:shopBanish(1))                       -- (a sure Hide card)
            local slot = Body.slot(g.shop.offers[1])
            if slot ~= "HIDE" and slot ~= "EYES" then replaced = true end
            t.ok(g:shopReroll())
            t.eq(#g.shop.offers, Game.Shop.SIZE)
            if count(g.shop.offers, "EYES") < 2 and count(g.shop.offers, "HIDE") < 2 then rerolled = true end
            t.ok(g.shop.molt, "still the molt's shop")
        end
        t.ok(replaced, "a banished card's place goes to any part")
        t.ok(rerolled, "a reroll owes the new parts nothing")
    end,

    ["the shop after the molt's is ordinary"] = function(t)
        local short = false
        for seed = 1, SEEDS do
            local g = moltShop(1, seed)
            g:shopLeave()
            t.eq(g.shopSlots, nil)
            H.calmTide(g)
            H.toDraft(g, nil, 0)
            t.eq(g.mode, "shop")
            t.eq(g.shop.molt, nil)
            t.eq(g.shop.newParts, nil)
            if count(g.shop.offers, "EYES") < 2 and count(g.shop.offers, "HIDE") < 2 then short = true end
        end
        t.ok(short, "nothing sure for the Hide or the Eyes")
    end,

    ["a run's first two picks are part cards for the parts open from the start"] = function(t)
        local rng = RNG.new(9)
        local s = { upgrades = {}, items = {} }
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(rng, s, 3, { provides = SPITFIN, slotOnly = true })) do
                local slot = Body.slot(id)
                t.ok(slot and Body.OPENING[slot], "a part card: " .. id)
            end
        end
        local g = H.started(1)
        H.toDraft(g, nil, 0)                     -- the first shop (shop.lua)
        t.eq(g.mode, "shop")
        for _, id in ipairs(g.shop.offers) do
            local slot = Body.slot(id)
            t.ok(slot and Body.OPENING[slot], "the run's first shop: " .. id)
        end
    end,
}
