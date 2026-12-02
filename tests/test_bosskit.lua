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
