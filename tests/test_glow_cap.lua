-- The Anglerfish's glow-widening picks, capped (the owner, playtest,
-- 2026-12-06: "We need to cap the number of area upgrades that the angler
-- gets"; their pick: at most Game.GLOW_CAP a run). Counted together: each
-- Wider Glow taken, each Maw past the first (+20% each), the plated bell.
-- The level's growth and the Workshop stay outside it.
local Game = require("game")
local Pool = require("pool")
local Body = require("body")
local Cards = require("cards")
local Grafts = require("grafts")
local StatBuffs = require("statbuffs")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local Shop = Game.Shop

local ANGLER = Creatures.DEFS.anglerfish

-- An Anglerfish run with n Wider Glows taken and the Maw cards named grown.
local function angler(n, maws)
    local g = H.started(4, "anglerfish")
    for _ = 1, n or 0 do StatBuffs.take(g, "glow") end
    for _, id in ipairs(maws or {}) do Pool.take(g, id) end
    Game.applyUpgrades(g)
    return g
end

-- The Maw cards the Anglerfish can grow, in the cards' order.
local function mawCards()
    local out = {}
    for _, id in ipairs(Body.MEMBERS.MAW) do
        if Cards.forCreature(id, "anglerfish") and not Pool.def(id).keystone then out[#out + 1] = id end
    end
    return out
end

local function offers(g, rounds)
    local rng, seen = RNG.new(3), {}
    for _ = 1, rounds do
        for _, id in ipairs(Pool.offer(rng, g, 12, { provides = ANGLER.provides })) do seen[id] = true end
    end
    return seen
end

return {
    ["the cap is five, and Wider Glow is not offered past it"] = function(t)
        t.eq(Game.GLOW_CAP, 5, "the owner's five")
        local four = angler(4)
        t.eq(Game.glowPicks(four), 4)
        t.ok(StatBuffs.allowed(four, "glow", ANGLER.provides, true, 1), "four taken: a fifth offered")
        local five = angler(5)
        t.eq(Game.glowPicks(five), 5)
        t.ok(Game.deadPick(five, "glow"), "five taken: a dead pick")
        t.ok(not StatBuffs.allowed(five, "glow", ANGLER.provides, true, 1), "not offered")
        local rng = RNG.new(2)
        for _ = 1, 300 do t.ok(StatBuffs.roll(rng, five, ANGLER.provides, true, 1) ~= "glow", "never rolled") end
        -- Nor in a level's pick, nor its reroll (and the pick still shows its cards).
        local g = angler(5)
        H.calm(g)
        H.toDraft(g)
        t.eq(g.draft.kind, "stat")
        local n = #g.draft.offers
        t.ok(n >= 3, "a full pick")
        for _, k in ipairs(g.draft.offers) do t.ok(k ~= "glow", "no Wider Glow") end
        g:draftReroll()
        t.eq(#g.draft.offers, n, "a reroll: as many")
        for _, k in ipairs(g.draft.offers) do t.ok(k ~= "glow", "no Wider Glow after the reroll") end
        -- The reach: five stacks' +50%.
        t.near(g.stats.lureOrbit, require("stats").BASE.lureOrbit * 1.5, 1e-9, "+50% reach")
    end,

    ["a run's level picks take Wider Glow five times, never a sixth"] = function(t)
        local g = angler(0)
        H.calm(g)
        H.toDraft(g, nil, 9)                           -- nine levels banked: nine stat picks
        g.rerolls = 9999
        local taken, seenPast = 0, false
        for _ = 1, 9 do
            if not (g.mode == "draft" and g.draft.kind == "stat") then break end
            local k
            for _ = 1, 100 do                          -- (reroll until Wider Glow shows)
                for i, id in ipairs(g.draft.offers) do if id == "glow" then k = i end end
                if k then break end
                g:draftReroll()
            end
            if k then
                if taken >= Game.GLOW_CAP then seenPast = true end
                g:draftPick(k); taken = taken + 1
            else
                g:draftSkip()
            end
        end
        t.eq(taken, Game.GLOW_CAP, "five taken")
        t.ok(not seenPast, "never offered a sixth, in 100 rerolls a pick")
        t.eq(StatBuffs.count(g, "glow"), Game.GLOW_CAP)
    end,

    ["each Maw past the first counts, and at the cap a Maw card that grows one is not offered"] = function(t)
        local maw = mawCards()
        t.ok(#maw >= 4, "Maw cards for the Anglerfish")
        -- One Maw: no step. Two: one.
        t.eq(Game.glowPicks(angler(0, { maw[1] })), 0, "the first Maw widens nothing")
        local two = angler(0, { maw[1], maw[2] })
        t.eq(Game.glowPicks(two), 1, "the second Maw: a step")
        t.near(Game.auraReach(two) / Game.auraReach(angler(0, { maw[1] })), 1 + Game.MAW_GLOW, 1e-9, "+20% reach")
        -- Four Wider Glows and two Maws: at the cap. The Maw part is full, so a
        -- Maw card swaps (no wider): still offered; Wider Glow is not.
        local full = angler(4, { maw[1], maw[2] })
        t.eq(Game.glowPicks(full), 5, "at the cap")
        t.ok(not StatBuffs.allowed(full, "glow", ANGLER.provides, true, 1), "no Wider Glow")
        t.ok(not Game.deadPick(full, maw[3]), "a Maw card into a full Maw part swaps: offered")
        t.ok(Game.glowDead(full, maw[3], "negative"), "but not as a negative card (it would grow a Maw)")
        -- Five Wider Glows and one Maw: a Maw card would grow a second Maw.
        local five = angler(5, { maw[1] })
        t.ok(Game.deadPick(five, maw[2]), "a second Maw past the cap: dead")
        local seen = offers(five, 120)
        for _, id in ipairs(maw) do t.ok(not seen[id], "never offered: " .. id) end
        -- No Maw grown yet: the first Maw widens nothing, so it is offered.
        local none = angler(5)
        t.ok(not Game.deadPick(none, maw[1]), "a first Maw: offered at the cap")
        -- Another creature's Maws are not the glow's.
        local s = H.started(4, "spitfin")
        for _ = 1, 6 do StatBuffs.take(s, "glow") end
        Pool.take(s, maw[1]); Game.applyUpgrades(s)
        t.eq(Game.glowPicks(s), 0, "the Spitfin has no glow to cap")
        t.ok(not Game.deadPick(s, maw[2]), "its Maw cards are offered")
    end,

    ["a negative Maw card is not rolled past the cap"] = function(t)
        local maw = mawCards()
        local roll = Pool.rollVariant
        Pool.rollVariant = function() return "negative" end
        local five = angler(5, { maw[1] })
        local under = angler(4, { maw[1] })
        local v5, v4, vOther = Game.rollVariant(five, maw[2]), Game.rollVariant(under, maw[2]), Game.rollVariant(five, "barbed_fins")
        Pool.rollVariant = roll
        t.eq(v5, nil, "past the cap: a plain card")
        t.eq(v4, "negative", "under it: as rolled")
        t.eq(vOther, "negative", "another part's card: as rolled")
    end,

    ["the plated bell counts, and past the cap the bell's variant pick offers only the other"] = function(t)
        local g = angler(4)
        Grafts.take(g, "graft:anglerfish:bell")
        t.eq(Game.glowPicks(g), 4, "the plain bell widens nothing")
        Grafts.take(g, Game.GLOW_BELL)
        t.eq(Game.glowPicks(g), 5, "the plated bell counts one")
        -- At the second boss's graft pick, with the cap reached by Wider Glow.
        local live = Grafts.LIVE
        Grafts.LIVE = true
        local b = angler(5)
        Grafts.take(b, "graft:anglerfish:bell")
        b.wave, b.run.bosses = 9, 2
        b.graftPickDue, b.bossPickDue, b.keystoneSpoils, b.levelsBanked = true, false, false, 0
        b.mode = "waveclear"; b.waveTimer = 0; b.budgetLeft = 0; b.aliens = {}
        b:update(DT, {})
        Grafts.LIVE = live
        t.eq(b.mode, "draft"); t.eq(b.draft.kind, "graft")
        t.eq(#b.draft.offers, 1, "one variant")
        t.eq(b.draft.offers[1], "graft:anglerfish:bell:b", "the snapping bell, not the plated")
        -- Under the cap both are offered.
        local u = angler(4)
        Grafts.take(u, "graft:anglerfish:bell")
        t.ok(not Game.glowDead(u, Game.GLOW_BELL), "under the cap: offered")
    end,

    ["the shop drops a Maw card that a purchase has made a sixth widening"] = function(t)
        local maw = mawCards()
        local g = angler(4, { maw[1] })
        H.toDraft(g, nil, 0)
        t.eq(g.mode, "shop")
        Pool.take(g, "twin_cannons"); Game.applyUpgrades(g)   -- (Twin Maws: a third Maw place)
        t.eq(Body.capacity(g, "MAW"), 3)
        local s = g.shop
        s.offers, s.tiers, s.variants, s.gifts = { maw[2], maw[3], "barbed_fins" }, { 1, 1, 1 }, {}, { 0, 0, 0 }
        g.purse = 99999
        t.eq(Game.glowPicks(g), 4)
        t.ok(Shop.buy(g, 1), "bought a second Maw")
        t.eq(Game.glowPicks(g), 5, "at the cap")
        t.eq(#s.offers, 1, "the other Maw card (a third Maw) went from the row")
        t.eq(s.offers[1], "barbed_fins", "the rest stay")
    end,

    ["a Maw put back past the cap widens nothing"] = function(t)
        local maw = mawCards()
        local g = angler(5, { maw[1], maw[2] })            -- (a run from before the cap, or the tray's)
        t.eq(Game.mawGlowSteps(g), 0, "its step is past the cap")
        local plain = angler(5, { maw[1] })
        t.near(Game.auraReach(g), Game.auraReach(plain), 1e-9, "no wider than with one Maw")
        local three = angler(3, { maw[1], maw[2] })
        t.eq(Game.mawGlowSteps(three), 1, "within the cap: its step")
    end,
}
