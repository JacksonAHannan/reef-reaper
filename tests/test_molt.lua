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

-- A run at wave n with its boss arrived, then beaten.
local function beatBoss(n)
    local g = H.startAtWave(n)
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
