-- Spent fins (game.lua Game.DASH_LOCK; the owner's rule, 2026-12-02):
-- spamming dashes kept a creature untouchable all the time once it had three
-- charges. Every dash is untouchable, but three in a row lock the dash for
-- 2 s from the third; a row ends once the creature has been touchable 1 s.
-- At a boss only a parry or a close dodge gives half a dash back.
local Game = require("game")
local Boss = require("boss")
local Eel = require("eel")
local Gulper = require("gulper")
local Kit = require("bosskit")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local T = Game.DASH_LOCK

-- A calm run with n dash charges, all full, and nothing in the water.
local function fresh(n, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    g.stats.dashCharges = n
    g.dashCharges, g.dashRegen = n, {}
    g.shields = 3
    g.player.invulnerable = 0
    return g
end

local function dash(g, dir)
    g:update(DT, { moveX = dir or 1, dash = true })
end

-- Run until the creature is touchable again (its untouchable time out).
local function untilTouchable(g)
    for _ = 1, 240 do
        if g.player.dashSafe <= 0 then return end
        g:update(DT, {})
    end
    error("still untouchable after 2 s")
end

-- The eel boss at wave 8, arrived, its jaw swinging in a sweep (as in
-- tests/test_eel.lua).
local function eelSweeping()
    local g = H.startAtWave(8)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})
    g.waveTimer = 0
    g:update(DT, {})
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    g.fireCooldown = math.huge
    Kit.ready(b)
    b.move, b.restT, b.stunned, b.recover = nil, 0, 0, 0
    for si, str in ipairs(Eel.T.strings[b.phase]) do
        for pos, k in ipairs(str) do
            if k == "sweep" then b.strIdx, b.strPos = si, pos - 1; b.chaseT = 99 end
        end
    end
    g:update(DT, {})
    for _ = 1, math.floor((b.move.tell + 0.12) / DT) do g:update(DT, {}) end
    return g, b
end

return {
    ["three dashes in a row are all untouchable; the third locks the dash for 2 s"] = function(t)
        local g = fresh(5)
        local p = g.player
        dash(g); t.ok(p.dashSafe > 0, "the first: untouchable")
        untilTouchable(g)
        dash(g); t.ok(p.dashSafe > 0, "the second: untouchable")
        untilTouchable(g)
        dash(g)
        t.ok(p.dashSafe > 0, "the third: untouchable too")
        t.ok(H.hasEvent(g, "dashlock"), "the fins are spent")
        t.near(p.dashLock, T.LOCK, 1e-9, "locked 2 s from the third's start")
        untilTouchable(g)
        dash(g)
        t.eq(p.dashTimer, 0, "no dash while locked, charges or not")
        local frames = 0
        while p.dashLock > 0 and frames < 600 do g:update(DT, {}); frames = frames + 1 end
        dash(g)
        t.ok(p.dashTimer > 0 and p.dashSafe > 0, "the lock over: a dash, untouchable")
        t.eq(p.dashRow, 1, "a new row")
    end,

    ["three back-to-back dashes cut in at once, all untouchable, then the lock"] = function(t)
        local g = fresh(3)
        local p = g.player
        dash(g)
        H.run(g, Game.DASH_CHAIN, {})
        dash(g)
        H.run(g, Game.DASH_CHAIN, {})
        dash(g)
        t.ok(p.dashLock > 0, "locked")
        t.near(p.dashSafe, Game.DASH_TIME + g.stats.dashGrace, 1e-9, "the third's untouchable time, whole")
    end,

    ["a row ends after 1 s touchable, so pairs with shorter rests still lock"] = function(t)
        local g = fresh(6)
        local p = g.player
        dash(g); untilTouchable(g)
        dash(g); untilTouchable(g)
        H.run(g, T.REST - 0.1, {})
        dash(g)
        t.ok(p.dashLock > 0, "rested too little: the third in the row locks")
        g = fresh(6)
        p = g.player
        dash(g); untilTouchable(g)
        dash(g); untilTouchable(g)
        H.run(g, T.REST + DT, {})
        dash(g)
        t.eq(p.dashLock, 0, "rested: a new row")
        t.eq(p.dashRow, 1)
    end,

    -- The rule's ceiling (a deterministic script, not a balance measure):
    -- dashing again just as the untouchable time runs out, either into the
    -- lock or in pairs that never lock, with charges to spare.
    ["steady dashing is untouchable at most about 38% of the time (the Eel's about 47%)"] = function(t)
        for _, c in ipairs({ { "spitfin", 0.39 }, { "harpoon_eel", 0.48 } }) do
            for _, pairsOnly in ipairs({ false, true }) do
                local g = fresh(6, c[1])
                local p = g.player
                local safe, frames, dir = 0, 0, 1
                -- (60 s, the first 2 left out: a short window starting
                -- untouchable reads a few points high. The water is kept
                -- empty and the wave open: a creature that bit the fish
                -- swimming in would clear it.)
                for i = 1, math.floor(62 / DT) do
                    g.aliens, g.budgetLeft = {}, 99
                    if p.x < 200 then dir = 1 elseif p.x > g.world.w - 200 then dir = -1 end
                    local press = p.dashSafe <= DT * 1.5 and (not pairsOnly or p.dashRow < T.CHAIN - 1)
                    g:update(DT, { moveX = dir, dash = press })
                    if i > 2 / DT then
                        frames = frames + 1
                        if p.dashSafe > 0 then safe = safe + 1 end
                    end
                end
                t.eq(g.mode, "playing", "the wave still running")
                local share = safe / frames
                local how = string.format("%s, %s: %.0f%% untouchable", c[1], pairsOnly and "pairs" or "rows", share * 100)
                t.ok(share <= c[2], how)
                t.ok(share >= 0.33, how)
            end
        end
    end,

    ["inside the gulper, dashes bite out whatever the lock"] = function(t)
        Boss.GULPER = true
        local g = H.startAtWave(8, 3, "spitfin")
        local ok, err = pcall(function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        Boss.GULPER = false
        if not ok then error(err, 0) end
        local b = g.boss
        t.eq(b.rig, Gulper, "the gulper")
        b.entering, b.cy = 0, b.targetY
        g.shields = 3
        local p = g.player
        p.invulnerable, p.dashSafe, p.dashTimer = 0, 0, 0
        p.dashLock = T.LOCK
        t.ok(g.bossCtx.swallow("engulf"), "swallowed")
        b.swallow = { t = 0, bites = 0 }
        g.dashCharges = 3
        for _ = 1, 3 do
            g:update(DT, { dash = true })
            g:update(DT, {})
        end
        t.ok(not g.swallowed and not b.swallow, "burst out")
    end,

    ["at a boss, a parry gives back half a dash"] = function(t)
        local g, b = eelSweeping()
        t.ok(b.jawArmed, "swinging")
        local hx, hy, a, L = Eel.jaw(b)
        local p = g.player
        local jx, jy = hx + math.cos(a) * L * 0.8, hy + math.sin(a) * L * 0.8
        p.x, p.y = jx - p.w / 2, jy + 30
        g.shields = 3
        g:update(DT, { moveY = -1, dash = true })
        for _ = 1, 6 do g:update(DT, {}) end
        t.eq(b.move and b.move.stage, "parried")
        local cd = g.stats.dashCooldown
        t.ok(g.dashRegen[1] and g.dashRegen[1] <= cd * (1 - Game.BOSS.DASH_REFUND),
            "half a dash back: " .. tostring(g.dashRegen[1]))
    end,

    ["at a boss, a close dodge gives back half a dash"] = function(t)
        local g, b = eelSweeping()
        -- A dash through the jaw bites it (a parry), so this boss's strike
        -- is everywhere and offers nothing to bite: a pure close dodge.
        local rig = b.rig
        b.rig = setmetatable({
            hurts = function() return true, "sweep" end,
            hitTest = function(bb, x, y, w, h, who)
                if who == "bite" then return nil end
                return rig.hitTest(bb, x, y, w, h, who)
            end,
        }, { __index = rig })
        local p = g.player
        p.invulnerable = 0
        g.shields = 3
        g:update(DT, { moveY = -1, dash = true })
        local dodged = H.hasEvent(g, "closedodge")
        for _ = 1, 8 do
            g:update(DT, {})
            dodged = dodged or H.hasEvent(g, "closedodge")
        end
        b.rig = rig
        t.ok(dodged and (b.parried or 0) == 0, "a close dodge, not a parry")
        local cd = g.stats.dashCooldown
        t.ok(g.dashRegen[1] and g.dashRegen[1] <= cd * (1 - Game.BOSS.DASH_REFUND),
            "half a dash back: " .. tostring(g.dashRegen[1]))
        t.eq(g.shields, 3, "unhurt")
    end,
}
