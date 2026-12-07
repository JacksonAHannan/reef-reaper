-- The dash's refill (game.lua Game.spendDash; the owner's pick, 2026-12-02:
-- "why don't we just start the cooldown after the last dash each time?
-- Instead of having them independently recharge"): every dash is
-- untouchable; the spent charges regrow on one timer that every dash
-- restarts, all coming back a cooldown after the last dash. (It replaced
-- the same day's spent fins, a lock after three dashes in a row.) At a
-- boss only a parry or a close dodge gives half a dash back.
local Game = require("game")
local Boss = require("boss")
local Eel = require("eel")
local Gulper = require("gulper")
local Kit = require("bosskit")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A calm run with n dash charges, all full, and nothing in the water.
local function fresh(n, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    g.stats.dashCharges = n
    g.dashCharges, g.dashRegen = n, {}
    H.whole(g)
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

-- The old eel boss at wave 8 (behind its switch's off: these tests are of
-- game.lua's close dodge and parry, which every boss shares), arrived, its
-- jaw swinging in a sweep (as in tests/test_eel.lua).
local function eelSweeping()
    local g = H.startAtWave(8)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})
    g.waveTimer = 0
    H.switched({ GULPER = false }, g.update, g, DT, {})
    assert(g.boss.rig == Eel, "the old eel")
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
    ["the spent charges come back together, one cooldown after the last dash"] = function(t)
        local g = fresh(3)
        local p = g.player
        local cd = g.stats.dashCooldown
        dash(g); t.ok(p.dashSafe > 0, "the first: untouchable")
        untilTouchable(g)
        dash(g); t.ok(p.dashSafe > 0, "the second: untouchable")
        untilTouchable(g)
        dash(g); t.ok(p.dashSafe > 0, "the third: untouchable too")
        t.eq(g.dashCharges, 0, "all spent")
        H.run(g, cd - 0.05, {})
        t.eq(g.dashCharges, 0, "none back before a cooldown from the last dash")
        H.run(g, 0.1, {})
        t.eq(g.dashCharges, 3, "then all three at once")
        t.eq(#g.dashRegen, 0)
    end,

    ["a dash restarts the wait for every spent charge"] = function(t)
        local g = fresh(3)
        local cd = g.stats.dashCooldown
        dash(g)
        H.run(g, cd - 0.1, {})
        t.eq(g.dashCharges, 2, "the first still regrowing")
        dash(g)                                          -- just before it would come back
        H.run(g, 0.2, {})
        t.eq(g.dashCharges, 1, "it started over with the second dash")
        H.run(g, cd - 0.15, {})
        t.eq(g.dashCharges, 3, "both back a cooldown after the second")
    end,

    -- The rule's ceiling, the owner's pick knowing it (2026-12-02): dashing
    -- again as soon as each dash's untouchable time runs out. (The Tiger's
    -- was about 74%, with 0.14 s more grace, until the owner, 2026-12-05:
    -- "Tiger is way too easy to become untouchable on"; 0.05 s more.)
    ["steady dashing: untouchable about 59% with three charges (the Tiger's about 66%)"] = function(t)
        for _, c in ipairs({ { "spitfin", 0.55, 0.63 }, { "harpoon_eel", 0.62, 0.70 } }) do
            local g = fresh(3, c[1])
            local p = g.player
            local safe, frames, dir = 0, 0, 1
            for i = 1, math.floor(62 / DT) do
                g.aliens, g.budgetLeft = {}, 99
                if p.x < 200 then dir = 1 elseif p.x > g.world.w - 200 then dir = -1 end
                g:update(DT, { moveX = dir, dash = p.dashSafe <= DT * 1.5 })
                if i > 2 / DT then
                    frames = frames + 1
                    if p.dashSafe > 0 then safe = safe + 1 end
                end
            end
            local share = safe / frames
            local how = string.format("%s: %.0f%% untouchable", c[1], share * 100)
            t.ok(share >= c[2] and share <= c[3], how)
        end
    end,

    ["inside the gulper, dashes bite out"] = function(t)
        local g = H.startAtWave(8, 3, "spitfin")
        H.switched({ GULPER = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        t.eq(b.rig, Gulper, "the gulper")
        b.entering, b.cy = 0, b.targetY
        H.whole(g)
        local p = g.player
        p.invulnerable, p.dashSafe, p.dashTimer = 0, 0, 0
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
        H.whole(g)
        g:update(DT, { moveY = -1, dash = true })
        for _ = 1, 6 do g:update(DT, {}) end
        t.eq(b.move and b.move.stage, "parried")
        local cd = g.stats.dashCooldown
        t.ok(g.dashRegen[1] and g.dashRegen[1] <= cd * (1 - Game.BOSS.DASH_REFUND) + 1e-9,
            "half a dash back: " .. tostring(g.dashRegen[1]))
    end,

    -- (2026-12-05, the owner's pick: the close dodge reads the grown hurt box.)
    ["a dash through a strike only the grown body would take is a close dodge"] = function(t)
        local g, b = eelSweeping()
        local p = g.player
        local hw = require("clarity").hurtSize(g)
        t.ok(hw > p.w, "grown at this depth: " .. hw)
        -- A strike down a line that keeps just past the base box's side,
        -- inside the grown box's, wherever the dash carries the creature.
        local past = (hw - p.w) / 4
        local rig = b.rig
        b.rig = setmetatable({
            hurts = function(_, x, _, w)
                local line = p.x + p.w + past
                if x < line and line < x + w then return true, "sweep" end
                return false
            end,
            hitTest = function() return nil end,
        }, { __index = rig })
        p.invulnerable = 0
        H.whole(g)
        g:update(DT, { moveY = -1, dash = true })
        local dodged = H.hasEvent(g, "closedodge")
        for _ = 1, 8 do
            g:update(DT, {})
            dodged = dodged or H.hasEvent(g, "closedodge")
        end
        b.rig = rig
        t.ok(dodged, "dodged")
        t.eq(H.life(g), g.stats.hpMax + g.stats.chitinMax, "unhurt")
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
        H.whole(g)
        g:update(DT, { moveY = -1, dash = true })
        local dodged = H.hasEvent(g, "closedodge")
        for _ = 1, 8 do
            g:update(DT, {})
            dodged = dodged or H.hasEvent(g, "closedodge")
        end
        b.rig = rig
        t.ok(dodged and (b.parried or 0) == 0, "a close dodge, not a parry")
        local cd = g.stats.dashCooldown
        t.ok(g.dashRegen[1] and g.dashRegen[1] <= cd * (1 - Game.BOSS.DASH_REFUND) + 1e-9,
            "half a dash back: " .. tostring(g.dashRegen[1]))
        t.eq(H.life(g), g.stats.hpMax + g.stats.chitinMax, "unhurt")
    end,
}
