-- The body (the item overhaul, phase 3; body.lua): organ slots. A slot holds
-- one card, and a new card for a full slot replaces the old one and takes
-- its tier; Hide opens after the first boss and Heart after the second, the
-- molt pick offering cards for the slot just opened; Twin Maws grows a
-- second Maw; a run's first two picks are slot cards; a card never replaces
-- its own evolution partner.
local Game = require("game")
local Body = require("body")
local Pool = require("pool")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

local SPITFIN = Creatures.DEFS.spitfin.provides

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

    -- (The molt's shop since phase B, shop.lua: rerolls too.)
    ["the molt's shop offers cards for the slots it just opened"] = function(t)
        local g = H.started(1)
        g.run.bosses = 1
        g.mode, g.levelsBanked, g.bossPickDue, g.moltPickDue = "draft", 0, false, true
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        t.eq(g.mode, "shop")
        g.purse = 1000
        for round = 1, 3 do
            t.ok(#g.shop.offers > 0)
            for _, id in ipairs(g.shop.offers) do
                local slot = Body.slot(id)
                t.ok(slot == "HIDE" or slot == "EYES", "a Hide or Eyes card: " .. id .. " (deal " .. round .. ")")
            end
            g:shopReroll()
        end
        g:shopLeave()
        t.eq(g.shopSlots, nil, "the next shop is ordinary")
    end,

    -- The second molt grows the Heart; today it has fewer cards than a shop
    -- deals, so every one comes first and the rest are filled.
    ["the second molt's shop deals the Heart's cards first"] = function(t)
        local g = H.started(1)
        g.run.bosses = 2
        g.mode, g.levelsBanked, g.bossPickDue, g.moltPickDue = "draft", 0, false, true
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        t.eq(g.mode, "shop")
        local hearts = 0
        for _, id in ipairs(g.shop.offers) do if Body.slot(id) == "HEART" then hearts = hearts + 1 end end
        t.ok(hearts >= 1, "Heart cards (" .. hearts .. ")")
        t.eq(Body.slot(g.shop.offers[1]), "HEART", "first")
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
