-- The descent (descent.lua; the content-depth plan's Phase 4, 2026-12-04,
-- overnight on the owner's standing approval: a non-combat beat between
-- depths): after the first and second bosses' spoils, three things to stop
-- at, then the molt's shop.
local Game = require("game")
local Boss = require("boss")
local Swarm = require("swarm")
local Descent = require("descent")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n with its boss arrived, then beaten (as test_molt's).
local function beatBoss(n, closed)
    Descent.ON = true
    local g = H.startAtWave(n)
    g.run.closed = closed
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})
    g.waveTimer = 0
    g:update(DT, {})
    g.player.invulnerable = 999
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    for _, p in ipairs(b.list) do
        if not p.core then p.hp, p.dead = 0, true end
    end
    b.parts.core.hp = 0.5
    b.open = 1
    local x, y, w, h = Boss.box(b, b.parts.core)
    g.bullets[#g.bullets + 1] = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = 10 }
    g:update(DT, {})
    Descent.ON = false
    g.levelsBanked = 0
    H.run(g, Game.BOSS_CLEAR_DELAY + 0.05)
    if g.mode == "draft" and g.draft and g.draft.kind == "trophy" then g:draftPick(1) end
    return g
end

return {
    ["after the first boss's spoils, the descent: three things, then the molt's shop"] = function(t)
        local g = beatBoss(4)
        t.eq(g.mode, "shop"); t.ok(g.shop.spoils, "the spoils first")
        g:shopLeave()
        t.eq(g.mode, "descent", "then the descent")
        t.eq(#g.descentOffer, 3, "three things")
        t.ok(H.hasEvent(g, "descentoffer"))
        H.run(g, 2)
        t.eq(g.mode, "descent", "it waits for the choice (the world holds still)")
        local seen = {}
        for _, id in ipairs(g.descentOffer) do
            t.ok(Descent.DEFS[id], id)
            t.ok(not seen[id], "no two the same"); seen[id] = true
        end
        t.ok(g:chooseDescent(1))
        t.ok(H.hasEvent(g, "descent"))
        t.eq(g.mode, "shop", "then the molt's shop")
        t.ok(g.shop.molt, "a molt's")
        t.ok(not g:chooseDescent(1), "and no second stop")
    end,

    ["the descent screen pauses, and resumes into the same three things"] = function(t)
        local g = beatBoss(4)
        g:shopLeave()
        t.eq(g.mode, "descent")
        local offer = g.descentOffer
        g:keypressed("p")
        t.eq(g.mode, "paused")
        g:keypressed("p")
        t.eq(g.mode, "descent"); t.ok(g.descentOffer == offer, "the same offer")
        t.ok(g:chooseDescent(1), "and it can still be chosen")
    end,

    ["before the descent opens, the spoils lead straight to the molt's shop"] = function(t)
        local g = beatBoss(4, { descent = true })
        t.eq(g.mode, "shop"); t.ok(g.shop.spoils, "the spoils first")
        g:shopLeave()
        t.eq(g.mode, "shop", "no descent"); t.ok(g.shop.molt, "the molt's shop")
        t.ok(not g.descentDue)
    end,

    ["not after the last boss"] = function(t)
        local g = beatBoss(12)
        t.ok(g.mode ~= "descent")
        t.ok(not g.descentDue)
    end,

    ["each thing gives what it says"] = function(t)
        local function fresh()
            local g = H.started(1)
            g.run.bosses = 2
            return g
        end
        local g = fresh()
        g.hp, g.chitin, g.purse = 20, 0, 10
        Descent.apply(g, "whalefall")
        t.eq(g.hp, g.stats.hpMax, "healed whole"); t.eq(g.chitin, g.stats.chitinMax, "the chitin grown back")
        t.eq(g.purse, 10 + Descent.meat("whalefall", 2, g.threat), "a feast of meat, by the depth left")
        g = fresh()
        Descent.apply(g, "nursery")
        t.eq(g.freeUpgrades, 1, "a free upgrade kept")
        g = fresh()
        local purse = g.purse
        Descent.apply(g, "wreck")
        t.eq(g.purse, purse + Descent.meat("wreck", 2, g.threat), "a hoard")
        t.eq(g.descentElites, Descent.WRECK_ELITES, "two more elites for the next wave")
        g = fresh()
        g.hp = 40
        local rr, bb = g.rerolls, g.banishes or 0
        Descent.apply(g, "shrine")
        t.eq(g.hp, 40 - 10, "a fifth of the most paid")
        t.eq(Descent.shrineCost(g), 10)
        t.eq(g.rerolls, rr + 3); t.eq(g.banishes, bb + 1)
        g = fresh()
        local pearls = g.run.bonusPearls or 0
        Descent.apply(g, "pearlbed")
        t.eq(g.run.bonusPearls, pearls + Descent.PEARLS)
    end,

    ["the descent's meat grows with the fish scale the shop prices by, and its card says so"] = function(t)
        local Shop = require("shop")
        t.eq(Descent.BOSS_EVERY, Game.BOSS_EVERY, "a boss every so many waves, as the game's")
        for d = 1, 2 do
            local scale = Shop.fishScale(d * Descent.BOSS_EVERY)
            t.eq(Descent.meat("whalefall", d), math.floor(Descent.WHALE * d * scale + 0.5), "the whale fall, depth " .. d)
            t.eq(Descent.meat("wreck", d), math.floor(Descent.WRECK * d * scale + 0.5), "the wreck, depth " .. d)
            -- (as many common cards as before the waves brought more fish)
            local card = Shop.PRICE.common * Shop.priceFactor(d * Descent.BOSS_EVERY)
            local was = Shop.PRICE.common * (1 + Shop.DEPTH * (d * Descent.BOSS_EVERY - 1))
            t.near(Descent.meat("wreck", d) / card, Descent.WRECK * d / was, 0.01, "buys what it did, depth " .. d)
            for _, id in ipairs({ "whalefall", "wreck" }) do
                t.ok(Descent.gainText(id, d):find(Descent.meat(id, d) .. " meat", 1, true), id .. "'s card, depth " .. d)
            end
        end
        t.eq(Descent.meat("nursery", 2), 0)
        local on = Shop.FISH_PRICES
        Shop.FISH_PRICES = false
        local plain = Descent.meat("wreck", 2)
        Shop.FISH_PRICES = on
        t.eq(plain, Descent.WRECK * 2, "prices by depth alone: the old hoard")
    end,

    ["a Wreck's elites hunt the next wave, then no more"] = function(t)
        local Elites = require("elites")
        local function elites(g)
            local n = 0
            for _, a in ipairs(g.aliens) do if a.elite then n = n + 1 end end
            return n
        end
        local g = H.started(1)
        g.wave = 5
        Swarm.spawnWave(g)
        local plain = elites(g)
        g = H.started(1)
        g.wave = 5
        g.descentElites = Descent.WRECK_ELITES
        Swarm.spawnWave(g)
        t.eq(elites(g), plain + Descent.WRECK_ELITES, "two more")
        t.eq(g.descentElites, nil, "spent")
    end,

    ["the Bone Shrine is offered only with health to spare"] = function(t)
        for seed = 1, 30 do
            local g = H.started(1)
            g.hp = Descent.SHRINE_HP + Descent.SHRINE_LEFT
            for _, id in ipairs(Descent.offer(g, RNG.new(seed))) do t.ok(id ~= "shrine", "30 health: no shrine") end
        end
        local any = false
        for seed = 1, 30 do
            local g = H.started(1)
            g.hp = g.stats.hpMax
            for _, id in ipairs(Descent.offer(g, RNG.new(seed))) do any = any or id == "shrine" end
        end
        t.ok(any, "with layers to spare, sometimes")
    end,
}
