-- The bosses as large predators hunting (the owner, 2026-12-01, and their
-- picks): sharp strikes to dash through or parry; a parry on every boss (a
-- dash bite on a limb mid-strike); a close dodge (a dash through a strike as
-- it lands opens the core); stalk, coil, lunge.
local Boss = require("boss")
local Jelly = require("jelly")
local Eel = require("eel")
local Squid = require("squid")
local Gulper = require("gulper")
local Dread = require("dreadsquid")
local Kit = require("bosskit")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(W, px, py)
    return { world = W, pelletSpeed = 300, px = px, py = py, live = 0,
        fire = function() end, emit = function() end }
end
local function arrived(kind, W)
    local b = Boss.new(kind, W)
    b.entering, b.cy = 0, b.targetY
    return b
end
local function run(b, ctx, seconds, stop)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        Boss.update(b, DT, ctx)
        if stop and stop() then return true end
    end
end
local function force(b, mod, kind)
    b.move, b.restT, b.queued = nil, 0, nil
    if mod.T.strings then                                 -- (a boss on strings: bosskit.lua)
        Kit.ready(b)                                      -- (else its first update starts the strings afresh)
        for si, str in ipairs(mod.T.strings[b.phase]) do
            for pos, k in ipairs(str) do if k == kind then b.strIdx, b.strPos = si, pos - 1 end end
        end
        b.chaseT, b.stunned, b.recover = 99, 0, 0
        return
    end
    for i, k in ipairs(mod.T.moves[b.phase]) do if k == kind then b.moveIdx = i - 1 end end
end

return {
    ["every boss lists its strikes for the close dodge, and has a parry"] = function(t)
        for _, mod in ipairs({ Jelly, Eel, Squid, Gulper, Dread }) do
            t.ok(mod.DODGEABLE and next(mod.DODGEABLE), "its dodgeable strikes")
            t.eq(type(mod.onBite), "function", "its parry")
        end
    end,

    ["the jellyfish: a dash bite on a lit or lashing tip parries; on a drifting one, nothing"] = function(t)
        local W = world()
        local b = arrived("jelly", W)
        local ctx = ctxFor(W, 300, 560)
        run(b, ctx, 0.5)
        local tt = b.tents[1]
        local tx, ty = tt.x[tt.n], tt.y[tt.n]
        t.eq(Jelly.hitTest(b, tx - 8, ty - 8, 16, 16, "bite"), nil, "a drifting tip: nothing to bite")
        t.eq(Jelly.onBite(b, b.parts.bell), 1, "a plain bite")
        force(b, Jelly, "lash")
        run(b, ctx, 4, function() return b.move and b.move.kind == "lash" and b.move.tents[1].lit end)
        local w = b.move.tents[1]
        tx, ty = w.x[w.n], w.y[w.n]
        t.eq(Jelly.hitTest(b, tx - 8, ty - 8, 16, 16, "bite"), b.parts.bell, "the bite takes the lit tip")
        t.eq(Jelly.onBite(b, b.parts.bell), Jelly.T.parry.mul, "parried")
        t.eq(b.move, nil, "the lash broken off")
        t.eq(w.state, "limp")
        t.ok(Jelly.isOpen(b), "the bell open")
        run(b, ctx, 0.5)
        t.eq(w.state, "limp", "it stays limp, dark, a while")
        local bell = b.parts.bell
        local hp = bell.hp
        Boss.damage(b, bell, 5)
        t.near(hp - bell.hp, 5, 1e-6, "the open bell: a hit passes its armor by")
    end,

    ["the squid: a dash bite on the striking club, or a closing arm, parries"] = function(t)
        local W = world()
        local b = H.switched({ DREAD = false }, arrived, "squid", W)     -- (the old squid; the Dread Squid's: test_dreadsquid.lua)
        local ctx = ctxFor(W, 640, 560)
        run(b, ctx, 0.5)
        force(b, Squid, "spear")
        run(b, ctx, 4, function() return b.move and b.move.kind == "spear" and b.move.stage == "clamp" end)
        local m = b.move
        t.eq(Squid.onBite(b, m.p), Squid.T.parry.mul, "the clamped club parried")
        t.eq(m.stage, "retract")
        t.ok(not Boss.shielded(b, b.parts.eye), "the eye bared")
        t.eq(Squid.onBite(b, m.p), 1, "a retracting club: a plain bite")
    end,

    ["a close dodge opens the core, once a move, for a strike only"] = function(t)
        local W = world()
        -- The gulper (shipped), and the old eel behind its switch's off.
        for _, c in ipairs({ { true, "lash", "scoop" }, { false, "sweep", "slam" } }) do
            local b = H.switched({ GULPER = c[1] }, arrived, "eel", W)
            b.move = { kind = c[2] }
            t.ok(not Boss.closeDodge(b, "touch"), "touching its body is no dodge")
            t.ok(Boss.closeDodge(b, c[2]), "through the " .. c[2])
            t.ok(b.open > 0, "the maw opens")
            t.ok(not Boss.closeDodge(b, c[2]), "once a move")
            b.move = { kind = c[3] }
            t.ok(Boss.closeDodge(b, c[3]), "the next move's strike counts again")
        end
    end,

    -- (The old eel, behind its switch's off; the gulper's: test_gulper.lua.)
    ["in the game a dash through the eel's swinging jaw is a close dodge, unhurt"] = function(t)
        local g = H.startAtWave(8)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        H.switched({ GULPER = false }, g.update, g, DT, {})
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        g.fireCooldown = math.huge
        force(b, Eel, "sweep")
        g:update(DT, {})
        for _ = 1, math.floor((b.move.tell + 0.1) / DT) do g:update(DT, {}) end
        t.ok(b.jawArmed, "swinging")
        local hx, hy, a, L = Eel.jaw(b)
        local p = g.player
        local jx, jy = hx + math.cos(a) * L * 0.85, hy + math.sin(a) * L * 0.85
        -- (just ahead of the swinging jaw, dashing back across its line)
        local ux, uy = math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)
        p.x, p.y = jx - p.w / 2 + ux * 30, jy - p.h / 2 + uy * 30
        H.whole(g)
        local dodged
        g:update(DT, { moveX = -ux, moveY = -uy, dash = true })
        for _ = 1, 8 do
            dodged = dodged or H.hasEvent(g, "closedodge")
            g:update(DT, {})
        end
        t.ok(dodged or (b.dodges or 0) > 0 or (b.parried or 0) > 0, "dodged through (or parried)")
        t.eq(H.life(g), g.stats.hpMax + g.stats.chitinMax, "unhurt")
    end,

    ["hunting: the jellyfish drifts after the creature, above it"] = function(t)
        local W = world()
        local b = arrived("jelly", W)
        b.restT = 99                                      -- (no moves: only the hunt)
        local ctx = ctxFor(W, 200, 600)
        run(b, ctx, 6)
        t.ok(b.cx < W.w / 2 - 100, "it drifted left after the creature")
        t.ok(b.cy < 600, "above it")
    end,

    ["hunting: the eel stalks at its jaw's reach, turning to face the creature"] = function(t)
        local W = world()
        local b = arrived("eel", W)
        b.restT = 99
        local ctx = ctxFor(W, 1000, 400)
        run(b, ctx, 6)
        t.eq(b.side, -1, "left of the creature, facing right")
        -- (its next move is picked by where the creature is: bosskit.lua Kit.pick)
        local r = Eel.T.range[Kit.peek(b, Eel.T.strings, ctx)] or Eel.T.range.default
        t.ok(ctx.px - b.cx >= r[1] - 40 and ctx.px - b.cx <= r[2] + 40, "within its next move's reach")
        ctx.px = 150
        run(b, ctx, 8)
        t.eq(b.side, 1, "turned: right of it now")
        t.ok(b.cx > ctx.px, "on its right")
    end,

    ["hunting: the squid hangs over the creature"] = function(t)
        local W = world()
        local b = arrived("squid", W)
        b.restT = 99
        local ctx = ctxFor(W, 1000, 620)
        run(b, ctx, 8)
        t.ok(math.abs(b.cx - 1000) < 200, "over it")
        t.ok(b.cy < 620 - 150, "well above it")
    end,

    ["the jet's coil: drawn back and still before the strike, which overshoots"] = function(t)
        local W = world()
        local b = arrived("jelly", W)
        local ctx = ctxFor(W, 640, 600)
        run(b, ctx, 0.5)
        force(b, Jelly, "jet")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(m.kind, "jet")
        run(b, ctx, m.tell - 0.15)
        t.ok(b.coiled, "coiled")
        local x0, y0 = b.cx, b.cy
        run(b, ctx, 0.1)
        t.ok(math.abs(b.cx - x0) + math.abs(b.cy - y0) < 4, "drawn back, then still")
        run(b, ctx, 0.1)
        t.eq(m.stage, "go")
        local tx, ty = m.x1, m.y1
        t.ok(ty > 600, "the strike is aimed past the creature")
    end,
}
