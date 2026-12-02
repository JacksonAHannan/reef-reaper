-- The Den (the systems synthesis, 2026-12-02, the owner's pick): one screen
-- between waves. The levels a wave banked wait in the shop; its GROW opens
-- their picks over it, which go back to it when spent; leaving takes them
-- first. Before a boss there is no shop, so the picks come first there.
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

return {
    -- Discovery (save.lua): every card the shop offers is seen.
    ["the shop's offers are noted as seen"] = function(t)
        local g = cleared(0)
        t.eq(g.mode, "shop", "the shop")
        t.ok(#g.shop.offers > 0, "it offers cards")
        for _, id in ipairs(g.shop.offers) do t.ok(g.run.seen[id], id .. " seen") end
    end,

    ["a cleared wave opens the shop with its levels waiting"] = function(t)
        local g = cleared(2)
        t.eq(g.mode, "shop", "straight to the Den")
        t.eq(g.levelsBanked, 2, "the levels wait")
        t.ok(not g.draft, "no pick yet")
    end,

    ["GROW opens the levels' picks over the shop; spent, back to the same shop"] = function(t)
        local g = cleared(2)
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
        local g = cleared(1)
        g:shopGrow()
        t.ok(g:growthBack())
        t.eq(g.mode, "shop"); t.eq(g.levelsBanked, 1)
    end,

    ["a skip in the Den mends a layer and goes back"] = function(t)
        local g = cleared(1)
        g.shields = 0
        g:shopGrow()
        t.eq(g:skipReward(), "chitin")
        g:draftSkip()
        t.eq(g.shields, 1, "mended")
        t.eq(g.mode, "shop")
    end,

    ["leaving with levels banked takes their picks first, then the leave goes on"] = function(t)
        local g = cleared(1)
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
