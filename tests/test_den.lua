-- Between waves (the owner, 2026-12-04: "the stat upgrades happen both
-- before and after the shop. I'd prefer to get all of them done at once";
-- their pick: all before the shop): the levels a wave banked are picked in a
-- row as it ends, then the shop opens. The Den (2026-12-02) stays for a level
-- banked in the shop itself: its GROW opens the picks over it, which go back
-- to it when spent, and leaving takes them first.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function cleared(levels)
    local g = H.started(1)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g.levelsBanked = levels
    g:update(DT, {})                       -- the wave ends: waveclear
    g.waveTimer = 0
    g:update(DT, {})                       -- the clear ends
    return g
end
-- In the shop with levels banked there (the Den's case).
local function inShop(levels)
    local g = cleared(0)
    g.levelsBanked = levels
    return g
end

return {
    -- Discovery (save.lua): every card the shop offers is seen.
    ["the shop's offers are noted as seen"] = function(t)
        local g = cleared(0)
        t.eq(g.mode, "shop", "the shop")
        t.ok(#g.shop.offers > 0, "it offers cards")
        for _, id in ipairs(g.shop.offers) do t.ok(g.run.seen[id], id .. " seen") end
    end,

    ["a cleared wave's levels are all picked in a row, then the shop opens"] = function(t)
        local g = cleared(2)
        t.eq(g.mode, "draft", "the picks first"); t.eq(g.draft.kind, "stat")
        t.ok(not g.draft.fromShop, "not from a shop")
        g:draftPick(1)
        t.eq(g.mode, "draft", "a second level, a second pick")
        g:draftPick(1)
        t.eq(g.mode, "shop", "then the shop")
        t.eq(g.levelsBanked, 0, "every level spent")
        t.ok(not g:shopGrow(), "nothing waits in it")
    end,

    -- (The owner, 2026-12-04: "Allow the player to pause in the stat
    -- selection and shop.")
    ["a pick pauses, and resumes into the same pick"] = function(t)
        local g = cleared(1)
        local d = g.draft
        t.eq(g.mode, "draft")
        g:keypressed("p")
        t.eq(g.mode, "paused")
        g:update(DT, {})
        t.eq(g.mode, "paused", "it stays paused")
        g:keypressed("p")
        t.eq(g.mode, "draft"); t.ok(g.draft == d, "the same pick")
    end,

    ["the shop pauses, and resumes into the same shop"] = function(t)
        local g = inShop(0)
        local shop = g.shop
        t.eq(g.mode, "shop")
        g:keypressed("p")
        t.eq(g.mode, "paused")
        g:keypressed("p")
        t.eq(g.mode, "shop"); t.ok(g.shop == shop, "the same shop, its offers kept")
    end,

    ["GROW opens the levels' picks over the shop; spent, back to the same shop"] = function(t)
        local g = inShop(2)
        local shop = g.shop
        t.ok(g:shopGrow(), "GROW")
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "stat"); t.ok(g.draft.fromShop)
        g:draftPick(1)
        t.eq(g.mode, "draft", "a second level, a second pick")
        g:draftPick(1)
        t.eq(g.mode, "shop", "back in the shop")
        t.ok(g.shop == shop, "the same shop: its offers kept")
        t.eq(g.levelsBanked, 0)
        t.ok(not g:shopGrow(), "nothing left to grow")
    end,

    ["back out of a pick: the level stays banked"] = function(t)
        local g = inShop(1)
        g:shopGrow()
        t.ok(g:growthBack())
        t.eq(g.mode, "shop"); t.eq(g.levelsBanked, 1)
    end,

    ["a skip in the Den heals and goes back"] = function(t)
        local g = inShop(1)
        g.hp = 20
        g:shopGrow()
        t.eq(g:skipReward(), "chitin")
        g:draftSkip()
        t.eq(g.hp, 20 + require("health").of(g, require("health").HEAL), "healed")
        t.eq(g.mode, "shop")
    end,

    ["leaving with levels banked takes their picks first, then the leave goes on"] = function(t)
        local g = inShop(1)
        t.ok(g:shopLeave(1))
        t.eq(g.mode, "draft", "the level's pick first"); t.ok(g.draft.fromShop)
        g:draftPick(1)
        t.eq(g.mode, "shop")
        t.eq(g.shopLeaveNext, 1, "the leave it waited for (main.lua swims out)")
        g:shopLeave(g.shopLeaveNext)
        t.ok(g.mode == "playing" or g.mode == "tide", "on to the next wave")
        t.ok(not g.shopLeaveNext)
    end,

    ["the meat phase's last second pulls every piece left to you"] = function(t)
        local g = H.started(1)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        local p = g.player
        local far = { kind = "meat", cx = p.x + 600, cy = p.y - 300, vx = 0, vy = 0, t = 0, phase = 0 }
        g.pickups = { far }
        local meat = g.meat
        g.waveTimer = Game.CLEAR_PULL
        H.run(g, Game.CLEAR_PULL - 0.05)
        t.ok(g.meat > meat, "the far piece came in and was eaten")
    end,

    ["before a boss, the picks still come first"] = function(t)
        local g = H.startAtWave(4)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g.levelsBanked = 1
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        t.eq(g.mode, "draft", "the pick")
        t.ok(not g.draft.fromShop, "not from a shop")
        g:draftPick(1)
        t.ok(g.boss, "then the boss")
    end,
}
