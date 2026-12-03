-- Tired fins (game.lua Game.DASH_TIRED; the owner's pick, 2026-12-02):
-- spamming dashes kept a creature untouchable all the time once it had three
-- charges. At most two dashes in a row are untouchable; one more still swims
-- and bites, unprotected, until the creature has been touchable REST s. At a
-- boss only a parry or a close dodge gives half a dash back.
local Game = require("game")
local Eel = require("eel")
local Kit = require("bosskit")
local Pool = require("pool")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local T = Game.DASH_TIRED

-- A calm run with n dash charges, all full, and nothing in the water.
local function fresh(n, creature, cards)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    for _, id in ipairs(cards or {}) do Pool.take(g, id) end
    if cards then Game.applyUpgrades(g) end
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

-- An enemy shot big enough to cover the creature wherever it swims this frame.
local function blanket(g)
    local p = g.player
    g.bullets[#g.bullets + 1] = { x = p.x - 100, y = p.y - 100, w = p.w + 200, h = p.h + 200,
        owner = "alien", vx = 0, vy = 0 }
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
    ["two dashes in a row are untouchable; the third swims and bites, unprotected"] = function(t)
        local g = fresh(4)
        local p = g.player
        dash(g)
        t.ok(p.dashSafe > 0 and not p.dashTired, "the first: untouchable")
        untilTouchable(g)
        dash(g)
        t.ok(p.dashSafe > 0 and not p.dashTired, "the second: untouchable")
        untilTouchable(g)
        local x0 = p.x
        dash(g, -1)
        t.ok(p.dashTired, "the third: tired")
        t.eq(p.dashSafe, 0, "not untouchable")
        local e = H.hasEvent(g, "dash")
        t.ok(e and e.tired, "its dash says so (a duller sound, faint afterimages)")
        H.run(g, Game.DASH_TIME, {})
        t.ok(p.x < x0 - 150, "but it swims its full length")
    end,

    ["back to back, the second dash cuts in at once and is still untouchable"] = function(t)
        local g = fresh(3)
        local p = g.player
        dash(g)
        H.run(g, Game.DASH_CHAIN, {})
        dash(g)
        t.eq(p.safeChain, 2, "two in the chain")
        t.ok(not p.dashTired, "the double dash is whole")
        t.near(p.dashSafe, Game.DASH_TIME + g.stats.dashGrace, DT * 1.5, "a fresh untouchable time")
    end,

    ["the next dash is untouchable again once the creature has been touchable REST s"] = function(t)
        local g = fresh(6)
        local p = g.player
        dash(g); untilTouchable(g)
        dash(g); untilTouchable(g)
        H.run(g, T.REST - 0.1, {})
        dash(g)
        t.ok(p.dashTired, "rested too little: still tired")
        H.run(g, 0.1 + DT, {})                    -- (a tired dash is touchable time: it rests)
        dash(g)
        t.ok(not p.dashTired and p.dashSafe > 0, "rested: untouchable again")
        t.eq(p.safeChain, 1, "a new chain")
    end,

    ["a tired dash takes the shot an untouchable one lets by"] = function(t)
        local g = fresh(4)
        local p = g.player
        dash(g)
        blanket(g)
        g:update(DT, {})
        t.eq(g.shields, 3, "untouchable: the shot passes")
        g.bullets = {}
        untilTouchable(g)
        dash(g); untilTouchable(g)
        dash(g)
        t.ok(p.dashTired)
        blanket(g)
        g:update(DT, {})
        t.eq(g.shields, 2, "tired: the shot cracks a layer")
    end,

    ["Phantom Fins' grace follows an untouchable dash, not a tired one"] = function(t)
        local g = fresh(4, nil, { "phantom_fins" })
        local p = g.player
        dash(g); untilTouchable(g)
        dash(g)
        H.run(g, Game.DASH_TIME + 2 * DT, {})
        t.ok(p.dashSafe > 0, "after the second: its grace")
        untilTouchable(g)
        dash(g)
        t.ok(p.dashTired)
        H.run(g, Game.DASH_TIME + 2 * DT, {})
        t.eq(p.dashSafe, 0, "after a tired one: none")
    end,

    -- The rule's ceiling (a deterministic script, not a balance measure):
    -- dashing again just as the last untouchable time runs out, and only
    -- when the next dash will be untouchable, with charges to spare.
    ["steady dashing is untouchable at most about 55% of the time (the Eel's about 64%)"] = function(t)
        for _, c in ipairs({ { "spitfin", 0.57 }, { "harpoon_eel", 0.66 } }) do
            local g = fresh(6, c[1])
            local p = g.player
            local safe, frames, dir = 0, 0, 1
            for _ = 1, math.floor(20 / DT) do
                if p.x < 200 then dir = 1 elseif p.x > g.world.w - 200 then dir = -1 end
                local press = p.dashSafe <= DT * 1.5 and p.safeChain < T.CHAIN
                g:update(DT, { moveX = dir, dash = press })
                frames = frames + 1
                if p.dashSafe > 0 then safe = safe + 1 end
            end
            local share = safe / frames
            t.ok(share <= c[2], string.format("%s: %.0f%% untouchable", c[1], share * 100))
            t.ok(share >= 0.5, string.format("%s: its two-dash chains still hold (%.0f%%)", c[1], share * 100))
        end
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
