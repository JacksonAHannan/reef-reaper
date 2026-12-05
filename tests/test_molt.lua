-- The molt pick (the design review, 2026-11-30): after the first and second
-- bosses, as the creature molts into the next depth, one more pick of four
-- cards at better odds, one of them from the build, under a MOLT banner.
local Game = require("game")
local Boss = require("boss")
local Pool = require("pool")
local RNG = require("rng")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n with its boss arrived, then beaten. setup(g) makes the run
-- what it is when the boss falls.
local function beatBoss(n, setup)
    local g = H.startAtWave(n)
    if setup then setup(g) end
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})                          -- the wave ends
    g.waveTimer = 0
    g:update(DT, {})                          -- the boss arrives
    g.player.invulnerable = 999
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    for _, p in ipairs(b.list) do                 -- (every part but the core: guards, whips, arms)
        if not p.core then p.hp, p.dead = 0, true end
    end
    b.parts.core.hp = 0.5
    b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
    local x, y, w, h = Boss.box(b, b.parts.core)
    g.bullets[#g.bullets + 1] = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = 10 }
    g:update(DT, {})
    g.levelsBanked = 0
    H.run(g, Game.BOSS_CLEAR_DELAY + 0.05)
    -- (Bosses 1 and 2: their parts first, a graft taken: grafts.lua.)
    if g.mode == "draft" and g.draft and g.draft.kind == "graft" then g:draftPick(1) end
    return g
end

local function shareTag(id, held)
    for _, tag in ipairs(Pool.def(id).tags or {}) do
        if (held[tag] or 0) > 0 then return true end
    end
    return false
end

-- A run past its first boss, its graft's path taken there.
local function secondBoss(g)
    g.run.bosses = 1
    require("grafts").take(g, "graft:spitfin:bell")
    require("graftfx").setup(g)
    Game.applyUpgrades(g)
end

return {
    -- The molt opens the shop on the parts it grew (shop.lua, phase B).
    ["the first boss's spoils, then the molt's shop of four, then the tide"] = function(t)
        local Body = require("body")
        local g = beatBoss(4)
        t.eq(g.mode, "shop"); t.ok(g.shop.spoils, "the spoils (after the graft), in the shop's layout")
        for _, id in ipairs(g.shop.offers) do t.ok(Pool.def(id).keystone, "a keystone pick: " .. id) end
        g:shopLeave()
        t.eq(g.mode, "shop", "then the molt's shop")
        t.ok(g.shop.molt, "a molt's")
        t.ok(H.hasEvent(g, "moltpick"), "the molt's fanfare")
        t.eq(#g.shop.offers, Game.Shop.SIZE, "the shop's cards")
        for _, id in ipairs(g.shop.offers) do
            local slot = Body.slot(id)
            t.ok(slot == "HIDE" or slot == "EYES", "for the parts it grew: " .. id)
        end
        g.purse = 1000
        t.ok(g:shopBuy(1))
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 5)
    end,

    -- The second boss's spoils (the owner's pick, 2026-12-05): a run that grew
    -- its one keystone at the first boss is dealt rare and epic cards, free
    -- (its pick came up empty, and the screen was skipped, upgrade and all).
    ["a run with a keystone: the second boss's spoils are rare and epic cards, free, with the upgrade"] = function(t)
        local Descent = require("descent")
        local on = Descent.ON
        Descent.ON = true
        local g = beatBoss(8, function(g)
            secondBoss(g)
            H.give(g, "undertow")
        end)
        Descent.ON = on
        t.eq(g.mode, "shop", "the spoils, not skipped")
        t.ok(g.shop.spoils, "the spoils (after the graft)")
        t.ok(not g.shop.keystones, "an ordinary boss's, not a keystone pick")
        t.ok(H.hasEvent(g, "spoilsopen"), "their fanfare")
        t.eq(#g.shop.offers, Game.Shop.SPOILS)
        for i, id in ipairs(g.shop.offers) do
            local r = Pool.rarity(id)
            t.ok(r == "rare" or r == "epic", "rare or epic: " .. id .. " is " .. r)
            t.eq(Game.Shop.offerPrice(g, i), 0, "free")
        end
        g.purse = 1000
        t.ok(g:shopReroll(), "rerolled")
        t.eq(#g.shop.offers, Game.Shop.SPOILS)
        for _, id in ipairs(g.shop.offers) do
            t.ok(Pool.rarity(id) ~= "common" and not Pool.def(id).keystone, "one keystone a run: " .. id)
        end
        g.purse = 0
        t.ok(Game.Shop.freeUpgrade(g), "the free upgrade")
        t.ok(g:shopUpgrade("undertow"), "spent on a grown card")
        t.eq(Pool.tier(g, "undertow"), 2)
        t.eq(g.purse, 0)
        t.eq(#g.shop.offers, 0, "it was the take")
        g:shopLeave()
        t.eq(g.mode, "descent", "then the descent")
        g:chooseDescent(1)
        t.eq(g.mode, "shop"); t.ok(g.shop.molt, "then the molt's shop")
    end,

    -- A keystone pick's reroll stays a keystone pick (the owner's pick,
    -- 2026-12-05: it had dealt the boss's rare and epic cards instead).
    ["a keystone pick's reroll deals keystones"] = function(t)
        for n, setup in pairs({ [4] = function() end, [8] = secondBoss }) do
            local g = beatBoss(n, function(g)
                setup(g)
                H.give(g, "venom_glands")
            end)
            t.ok(g.shop.spoils and g.shop.keystones, "wave " .. n .. ": a keystone pick")
            g.purse = 1000
            t.ok(g:shopReroll(), "wave " .. n .. ": rerolled")
            t.ok(#g.shop.offers > 0, "wave " .. n .. ": dealt")
            for _, id in ipairs(g.shop.offers) do t.ok(Pool.def(id).keystone, "wave " .. n .. " reroll: " .. id) end
        end
    end,

    ["a run with no keystone gets the keystone pick at both bosses"] = function(t)
        for n, setup in pairs({ [4] = function() end, [8] = secondBoss }) do
            local g = beatBoss(n, function(g)
                setup(g)
                H.give(g, "venom_glands")
            end)
            t.eq(g.mode, "shop"); t.ok(g.shop.spoils and g.shop.keystones, "wave " .. n .. ": a keystone pick")
            t.ok(#g.shop.offers > 0, "wave " .. n)
            for _, id in ipairs(g.shop.offers) do t.ok(Pool.def(id).keystone, "wave " .. n .. ": " .. id) end
        end
    end,

    -- The pick's other empty case: no family at the second boss's rank 4 and
    -- Twin Maws, the one keystone of no family, banished. (At the first boss
    -- the graft just taken always opens its family.)
    ["no keystone open at the second boss's gate: its rare and epic spoils instead"] = function(t)
        local g = beatBoss(8, function(g)
            secondBoss(g)
            g.banished = { twin_cannons = true }
        end)
        for _, n in pairs(g.ranks) do t.ok(n < Pool.KEYSTONE_RANK, "nothing at rank 4") end
        t.eq(g.mode, "shop")
        t.ok(g.shop.spoils and not g.shop.keystones, "ordinary spoils")
        t.eq(#g.shop.offers, Game.Shop.SPOILS)
        for _, id in ipairs(g.shop.offers) do
            t.ok(Pool.rarity(id) ~= "common" and not Pool.def(id).keystone, id)
        end
        t.ok(Game.Shop.freeUpgrade(g))
    end,

    -- Nothing left to deal at all: the screen still opens, for the upgrade.
    ["with no card left for the spoils, they still open for the free upgrade"] = function(t)
        local g = beatBoss(8, function(g)
            secondBoss(g)
            H.give(g, "venom_glands")
            g.banished = {}
            for _, id in ipairs(Pool.ORDER) do
                if Pool.rarity(id) ~= "common" then g.banished[id] = true end
            end
        end)
        t.eq(g.mode, "shop"); t.ok(g.shop.spoils)
        t.eq(#g.shop.offers, 0)
        t.ok(g:shopUpgrade("venom_glands"), "upgraded, free")
    end,

    ["the second boss molts too; the last does not"] = function(t)
        local Body = require("body")
        local g = beatBoss(8)
        g:shopLeave()                                    -- (the spoils, taking nothing)
        t.eq(g.mode, "shop"); t.ok(g.shop.molt, "after the Shellwarden")
        local want = {}
        for _, slot in ipairs(g.shop.molt) do want[slot] = true end
        t.ok(want[Body.slot(g.shop.offers[1])], "the parts that molt grew")
        local last = beatBoss(12)
        t.ok(last.mode == "victory" or not (last.shop and last.shop.molt), "no molt after the last boss")
    end,

    ["with the Third Eye the shop deals one more, up to all its side fits"] = function(t)
        local g = beatBoss(4)
        g.extraCards = 1                                 -- the Workshop's Third Eye
        g:shopLeave()                                    -- (the spoils, taking nothing)
        t.eq(#g.shop.offers, Game.Shop.SIZE + 1)
        t.ok(#g.shop.offers <= Game.Shop.MAX)
    end,

    ["the molt's shop spends no level"] = function(t)
        local g = beatBoss(4)
        g:shopLeave()                                    -- (the spoils, taking nothing)
        g.levelsBanked = 0
        g:shopLeave()
        t.eq(g.levelsBanked, 0)
        t.eq(g.mode, "tide")
    end,

    -- At normal odds since the user's playtest, 2026-11-30 ("getting these
    -- items is too consistent"): the molt keeps its four cards and its card
    -- from the build, but its rarities are a plain pick's.
}
