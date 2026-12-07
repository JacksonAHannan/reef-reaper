-- What the rigged bosses share (bosskit.lua): the arena patterns (the
-- owner's picks, 2026-12-01): painted lanes, strings picked by where the
-- creature is, its path (strikes where it was), rays to the walls.
local Kit = require("bosskit")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(px, py)
    return { world = world(), pelletSpeed = 300, px = px or 640, py = py or 560, live = 0,
        fire = function() end, emit = function() end }
end
local function boss(cx, cy)
    local b = { cx = cx or 640, cy = cy or 200, k = 1, phase = 1, parts = { core = { max = 100, hp = 100 } },
        entering = 0, open = 0 }
    Kit.ready(b)
    return b
end

return {
    ["a string is picked by where the creature is: the first in turn whose `when` fits"] = function(t)
        local strings = { { { "a", when = "near" }, { "b", when = "far" }, { "c" } } }
        local b = boss(640, 200)
        t.eq(Kit.peek(b, strings, ctxFor(640, 350)), "a", "near: the near string")
        Kit.advance(b, strings, ctxFor(640, 350))
        Kit.moveDone(b, strings)
        t.eq(Kit.peek(b, strings, ctxFor(1200, 650)), "b", "far: the far one")
        Kit.advance(b, strings)
        Kit.moveDone(b, strings)
        t.eq(Kit.peek(b, strings, ctxFor(640, 350)), "c", "next in turn that fits (c has no when)")
        local w = Kit.where(b, ctxFor(640, 500))
        t.ok(w.below and not w.side, "straight below")
        t.ok(Kit.where(b, ctxFor(1250, 220)).wall, "hugging a wall")
    end,

    ["a painted lane brightens, then is live wall to wall a moment, then goes"] = function(t)
        local b = boss()
        local ctx = ctxFor(640, 560)
        local z = Kit.lane(b, ctx, 400, 360, math.pi / 2, { w = 60, warn = 1.0, live = 0.3 })
        t.eq(Kit.hurts(b, 400 - 10, 600, 20, 20), false, "not while it warns")
        for _ = 1, math.floor(1.05 / DT) do Kit.update(b, DT, ctx) end
        t.ok(z.on, "live")
        t.ok((Kit.hurts(b, 400 - 10, 600, 20, 20)), "anywhere along it")
        t.eq(Kit.hurts(b, 500, 600, 20, 20), false, "beside it: safe")
        for _ = 1, math.floor(0.4 / DT) do Kit.update(b, DT, ctx) end
        t.eq(#b.lanes, 0, "gone")
    end,

    ["a salvo of lanes lays one on the creature, the rest spaced either side"] = function(t)
        local b = boss()
        local ctx = ctxFor(640, 560)
        Kit.laneSalvo(b, ctx)
        local onIt = false
        for _, z in ipairs(b.lanes) do if math.abs(z.x - 640) < 1 then onIt = true end end
        t.ok(onIt, "one on the creature")
        t.ok(#b.lanes >= 3, "and others")
        for i = 2, #b.lanes do
            t.near(math.abs(b.lanes[i].x - b.lanes[i - 1].x), Kit.T.lanes.spacing, 1e-6, "evenly spaced")
        end
    end,

    ["the path: where the creature was a moment ago"] = function(t)
        local b = boss()
        local ctx = ctxFor(100, 500)
        for i = 1, math.floor(1.0 / DT) do
            ctx.px = 100 + i * DT * 300                    -- (swimming right at 300 px/s)
            Kit.update(b, DT, ctx)
        end
        local x = Kit.past(b, 0.5, ctx)
        t.near(x, ctx.px - 150, 40, "about half a second back")
    end,

    ["a ray to the wall: how far, and which wall"] = function(t)
        local ctx = ctxFor()
        local d, wall = Kit.toWall(ctx, 640, 300, 1, 0, 40)
        t.near(d, 1280 - 40 - 640, 1e-6)
        t.eq(wall, "x")
        d, wall = Kit.toWall(ctx, 640, 300, 0, 1, 40)
        t.eq(wall, "y")
        t.near(d, 680 - 40 - 300, 1e-6)
    end,

    -- The owner's pick, 2026-12-01 (the Moray's Jaw, its only weapon).
    ["a Jaw strike cracks a boss's armor off, and its bite goes to the core"] = function(t)
        local g = H.startAtWave(4, 1, "moray")
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        g:update(DT, {})
        b.open, b.move, b.restT = 0, nil, 99
        local core = b.parts.bell
        t.ok(b.armor and b.armor > 0, "armored")
        local hp = core.hp
        g.bombCharges = 1
        local p = g.player
        local cracked
        for i = 1, 60 do
            g.player.invulnerable = 1
            p.x, p.y = b.cx - p.w / 2, b.cy + 260
            g:update(DT, { bomb = (i == 1) })
            if H.hasEvent(g, "armorcrack") then cracked = true end
            if cracked then break end
        end
        t.ok(cracked, "cracked")
        t.eq(b.armor, 0, "its armor gone")
        t.ok(core.hp < hp, "the bite reached the core")
    end,

    -- The owner, 2026-12-06: "The boss armor feels way too strong, change how
    -- armor works to make it easier to break." Their picks: less armor,
    -- broken stays broken, dashes shred it.
    ["the armor is 15% of the core's health"] = function(t)
        t.eq(Kit.T.armor.share, 0.15)
        local b = boss()
        Kit.update(b, DT, ctxFor())
        t.near(b.armorMax, 15, 1e-9, "15 of a core of 100")
        t.near(b.armor, 15, 1e-9, "whole at the start")
    end,

    ["broken or chipped, the armor never regrows on its own, however long it goes unhit"] = function(t)
        local ctx = ctxFor()
        local b = boss()
        Kit.update(b, DT, ctx)
        t.near(Kit.absorb(b, 5), 0, 1e-9, "chipped: the armor took it")
        for _ = 1, math.floor(20 / DT) do Kit.update(b, DT, ctx) end
        t.near(b.armor, 10, 1e-9, "chipped: no regrowth in 20 s unhit")
        t.near(Kit.absorb(b, 12), 2, 1e-9, "broken: the rest through")
        t.eq(b.armor, 0)
        t.ok(b.armorBroke, "broken")
        for _ = 1, math.floor(20 / DT) do Kit.update(b, DT, ctx) end
        t.eq(b.armor, 0, "broken: still off 20 s later")
        b.armor = 15
        t.ok(Kit.crack(b), "a Jaw's crack")
        for _ = 1, math.floor(20 / DT) do Kit.update(b, DT, ctx) end
        t.eq(b.armor, 0, "cracked: still off 20 s later")
    end,

    ["the armor comes back whole at a new phase, said once, not at a completed channel; a broken channel strips it"] = function(t)
        local said = 0
        local ctx = ctxFor()
        ctx.emit = function(kind) if kind == "armorregrow" then said = said + 1 end end
        local b = boss()
        Kit.update(b, DT, ctx)
        Kit.absorb(b, 100)
        Kit.resetStrings(b)                                -- (a new phase)
        t.near(b.armor, b.armorMax, 1e-9, "a new phase: whole")
        t.ok(not b.armorBroke)
        Kit.update(b, DT, ctx)
        Kit.update(b, DT, ctx)
        t.eq(said, 1, "said once")
        t.ok(b.armorFlash > 0, "the bar flashes")
        Kit.absorb(b, 5)
        Kit.channelStart(b)
        local chipped = b.armor
        Kit.channelDone(b, ctx)                            -- (left alone: it completed)
        t.ok(chipped < b.armorMax)
        t.near(b.armor, chipped, 1e-9, "a completed channel: the armor stays chipped (phases only)")
        t.ok(b.enraged > 0, "and enraged")
        Kit.channelStart(b)
        for _ = 1, Kit.T.channel.bites do Kit.channelBite(b, ctx) end
        t.eq(b.armor, 0, "a broken channel: stripped")
        t.ok(b.armorBroke)
        b.enraged = 0
        for _ = 1, math.floor(10 / DT) do Kit.update(b, DT, ctx) end
        t.eq(b.armor, 0, "and it stays off")
        local n = said
        Kit.resetStrings(b)
        Kit.resetStrings(b)
        Kit.update(b, DT, ctx)
        t.eq(said, n + 1, "whole armor given back again: nothing to say")
    end,

    ["a dash bite counts three times over against the armor; what it leaves goes on at its own damage"] = function(t)
        t.eq(Kit.T.armor.dash, 3)
        local b = boss()
        Kit.update(b, DT, ctxFor())
        t.near(Kit.absorb(b, 4, 3), 0, 1e-9, "4 a bite: 12 off the armor")
        t.near(b.armor, 3, 1e-9)
        t.near(Kit.absorb(b, 4, 3), 3, 1e-9, "the last 3 of armor take 1 of the bite; 3 through")
        t.eq(b.armor, 0)
        t.near(Kit.absorb(b, 4, 3), 4, 1e-9, "broken: all through at its own damage")
        b.armor = 15
        t.near(Kit.absorb(b, 4), 0, 1e-9, "a plain hit: once")
        t.near(b.armor, 11, 1e-9)
    end,

    ["in the game a dash bite on the core shreds its armor three times over, a shot's only once"] = function(t)
        local function bitten(armor)
            local g = H.startAtWave(4, 1, "spitfin")
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {})
            g.waveTimer = 0
            g:update(DT, {})
            local b = g.boss
            b.entering, b.cy = 0, b.targetY
            g:update(DT, {})
            b.open, b.move, b.restT, b.marks, b.lanes = 0, nil, 99, {}, {}
            g.fireCooldown = math.huge
            g:setAimAssist(false)
            local core = b.parts.core
            b.armor = armor or b.armorMax
            local a0, hp0 = b.armor, core.hp
            local p = g.player
            p.invulnerable = 99
            p.x, p.y = b.cx - p.w / 2, b.cy - p.h / 2
            g:update(DT, { moveY = -1, dash = true })
            H.run(g, 0.1, {})
            return a0 - b.armor, hp0 - core.hp, b
        end
        local shred, through, b = bitten()
        t.ok(shred > 0, "the bite took armor")
        t.near(through, 0, 1e-9, "none through: the armor took it all")
        local bite = shred / Kit.T.armor.dash                 -- (the bite's own damage)
        local took, past = bitten(bite)                       -- (armor a third of what the bite shreds)
        t.near(took, bite, 1e-6, "the last of the armor")
        t.near(past, bite - bite / Kit.T.armor.dash, 1e-6, "the rest of the bite to the core, at its own damage")
        -- A shot on the core: once.
        local a0 = b.armor
        Boss.damage(b, b.parts.core, 1)
        t.near(a0 - b.armor, 1, 1e-9, "a shot's hit, once")
    end,

    ["from phase 2 the salvos alternate: lanes, then marks"] = function(t)
        local b = Boss.new("jelly", world())
        b.entering, b.cy = 0, b.targetY
        b.parts.bell.hp = b.parts.bell.max * 0.5
        local ctx = ctxFor(640, 560)
        local sawLanes, sawMarks = false, false
        for _ = 1, math.floor(20 / DT) do
            Boss.update(b, DT, ctx)
            if #b.lanes > 0 then sawLanes = true end
            if #b.marks > 0 then sawMarks = true end
        end
        t.ok(sawLanes and sawMarks, "both")
    end,
}
