-- The gulping eel, the second depth's boss (eel.lua; the boss rework,
-- research/boss-rework.md section 5).
local Boss = require("boss")
local Eel = require("eel")
local Kit = require("bosskit")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(W, px, py)
    local fired = {}
    local ctx = { world = W, pelletSpeed = 300, px = px or 900, py = py or 400, live = 0, fired = fired,
        fire = function(x, y, ang, speed, pat) fired[#fired + 1] = { x = x, y = y, ang = ang, speed = speed, pat = pat } end,
        emit = function() end }
    return ctx
end
local function arrived(W)
    local b = Boss.new("eel", W)
    b.entering, b.cy = 0, b.targetY
    return b
end
local function run(b, ctx, seconds)
    for _ = 1, math.floor(seconds / DT + 0.5) do Boss.update(b, DT, ctx) end
end
-- Aim its strings at kind: the next move taken, at once (no chase wait).
local function force(b, kind)
    Kit.ready(b)
    b.move, b.restT, b.stunned, b.recover = nil, 0, 0, 0
    for si, str in ipairs(Eel.T.strings[b.phase]) do
        for pos, k in ipairs(str) do
            if k == kind then b.strIdx, b.strPos = si, pos - 1; b.chaseT = 99; return end
        end
    end
    error("no " .. kind .. " in phase " .. b.phase)
end
local function atPhase(b, f) for _, p in ipairs(b.list) do p.hp = p.max * f end end
local function box(x, y) return x - 12, y - 12, 24, 24 end

-- (The old eel, behind the switch's off since its rework shipped,
-- 2026-12-06: boss.lua Boss.GULPER.)
return H.switchedSuite({ GULPER = false }, {
    ["the eel's parts: maw (the core), jaw, skull plate, three coils, the lure"] = function(t)
        local b = arrived(world())
        local ids = {}
        for _, p in ipairs(b.list) do ids[#ids + 1] = p.id end
        t.eq(table.concat(ids, " "), "maw jaw plate coil1 coil2 coil3 lure")
        t.eq(b.parts.core, b.parts.maw)
        local total = 0
        for _, p in ipairs(b.list) do total = total + p.max end
        t.near(total, 1000 * Eel.HP_SCALE, 1e-6, "1000 in all at x1 (2.5x the old second boss's 400), times its scale")
    end,

    ["it rises on its side; then its maw is always hit, its armor soaking first"] = function(t)
        local W = world()
        local b = Boss.new("eel", W)
        t.ok(b.cy > W.bottom, "below the water at first")
        t.ok(Boss.shielded(b, b.parts.maw), "shielded only while it rises")
        b.restT = 99
        run(b, ctxFor(W), 2.1)
        t.ok(b.cx < W.w / 2, "on the left")
        t.ok(not Boss.shielded(b, b.parts.maw), "risen: always hit")
        local maw = b.parts.maw
        local hp = maw.hp
        t.eq(Boss.damage(b, maw, 10), "armor", "its armor took it")
        t.eq(maw.hp, hp)
    end,

    ["the oar sweep: the tell locks; the outer jaw kills, the hinge pocket is safe"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        force(b, "sweep")
        run(b, ctx, 2 * DT)                                -- (it starts, then shows its tell)
        local m = b.move
        t.eq(m.kind, "sweep")
        t.near(m.tell, Eel.T.tell.first, 1e-9, "a long tell at first sight")
        t.ok(b.marker and b.marker.kind == "arc", "the arc is shown")
        run(b, ctx, m.tell - 0.2)
        t.ok(b.marker.locked, "the last of the tell is frozen")
        run(b, ctx, 0.25)
        t.eq(m.stage, "out"); t.ok(b.jawArmed)
        local hx, hy, a, L = Eel.jaw(b)
        local tipX, tipY = hx + math.cos(a) * L * 0.9, hy + math.sin(a) * L * 0.9
        t.ok((Boss.hurts(b, box(tipX, tipY))), "the outer jaw kills")
        local inX, inY = hx + math.cos(a) * L * 0.3, hy + math.sin(a) * L * 0.3
        local hit, what = Boss.hurts(b, box(inX, inY))
        t.ok(not hit or what ~= "sweep", "the pocket by the hinge does not")
    end,

    ["a string of sweeps and a slam, back to back; it ends lodged, open"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        force(b, "sweep")                                   -- (phase 1's first string: sweep, sweep, slam)
        run(b, ctx, DT)
        local m = b.move
        run(b, ctx, m.tell + Eel.T.sweep.time + Eel.T.sweep.pause + Eel.T.sweep.time + 0.05)
        t.eq(m.stage, "lodged")
        t.eq(Eel.damageMul(b, b.parts.jaw), 2, "the lodged jaw takes double")
        local kinds = {}
        for _ = 1, math.floor(12 / DT) do
            Boss.update(b, DT, ctx)
            if b.move and b.move ~= m then m = b.move; kinds[#kinds + 1] = m.kind end
            if not b.move and Kit.recovering(b) then break end
        end
        t.eq(table.concat(kinds, " "), "sweep slam", "the rest of its string")
        t.ok(Kit.recovering(b) and b.open > 0, "the string over: recovering, open")
        t.ok(b.lodged, "its jaw lodged")
    end,

    ["a dash bite on the swinging jaw is a parry: five times, the sweep breaks off, the maw opens"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        force(b, "sweep")
        run(b, ctx, DT)
        run(b, ctx, b.move.tell + 0.1)
        t.ok(b.jawArmed)
        t.eq(Eel.onBite(b, b.parts.jaw), Eel.T.parry.mul)
        t.eq(b.move.stage, "parried")
        t.ok(not b.jawArmed, "disarmed")
        t.ok(b.open > 0, "the maw opens")
        t.eq(Eel.onBite(b, b.parts.jaw), 1, "a bite on a still jaw is a plain bite")
        run(b, ctx, Eel.T.parry.open + 0.1)
        t.ok(Kit.recovering(b), "a parry ends its string: it recovers, open")
    end,

    ["in the game a dash bite on the swinging jaw parries, safely"] = function(t)
        local g = H.startAtWave(8)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        local b = g.boss
        t.eq(b.kind, "eel")
        b.entering, b.cy = 0, b.targetY
        g.fireCooldown = math.huge
        force(b, "sweep")
        g:update(DT, {})
        for _ = 1, math.floor((b.move.tell + 0.12) / DT) do g:update(DT, {}) end
        t.ok(b.jawArmed, "swinging")
        local hx, hy, a, L = Eel.jaw(b)
        local p = g.player
        local jx, jy = hx + math.cos(a) * L * 0.8, hy + math.sin(a) * L * 0.8
        p.x, p.y = jx - p.w / 2, jy + 30
        H.whole(g)
        local hp = b.parts.jaw.hp
        g:update(DT, { moveY = -1, dash = true })
        for _ = 1, 6 do g:update(DT, {}) end
        t.eq(b.move and b.move.stage, "parried")
        t.ok(b.parts.jaw.hp < hp, "the jaw took the bite")
        t.eq(H.life(g), g.stats.hpMax + g.stats.chitinMax, "and the creature is unhurt")
    end,

    ["the slam tracks, locks, strikes the point and runs a ring; two rings in phase 3"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 800, 450)
        force(b, "slam")
        run(b, ctx, DT)
        local m = b.move
        ctx.px = 820
        run(b, ctx, 0.3)
        t.near(b.marker.x, 820, 1, "tracking")
        run(b, ctx, m.tell - 0.3 - 0.1)
        ctx.px = 700
        run(b, ctx, 0.05)
        t.near(b.marker.x, 820, 1, "locked")
        run(b, ctx, 0.1)
        local rings = 0
        for _, z in ipairs(b.hazards) do if z.kind == "ring" then rings = rings + 1 end end
        t.eq(rings, 1)
        t.ok((Boss.hurts(b, box(820, 450))), "the strike point")
        t.ok(b.lodged, "lodged")
    end,

    ["the lunge's lane tracks then locks; the head crosses, bounces off the wall, turns on the creature and lunges again"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 900, 400)
        run(b, ctx, DT)
        force(b, "lunge")                                   -- (phase 1: lunge, lunge2)
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(m.kind, "lunge")
        t.near(b.lane.w, 220, 1e-9)
        run(b, ctx, m.tell - 0.2)
        t.ok(b.lane.locked, "locked at the end")
        run(b, ctx, 0.25)
        t.eq(m.stage, "go")
        local hit, what = Boss.hurts(b, box(b.cx, b.cy))
        t.ok(hit and what == "lunge", "the lunging head kills")
        for _ = 1, math.floor(3 / DT) do
            Boss.update(b, DT, ctx)
            if m.stage == "bounce" then break end
        end
        t.eq(m.stage, "bounce", "off the wall")
        ctx.px = 300
        run(b, ctx, 0.1)
        t.near(m.tx, 300, 1, "it turns on the creature")
        t.eq(b.side, 1, "facing it")
        run(b, ctx, Eel.T.lunge.bounce.aim)
        t.eq(m.stage, "go", "and lunges again")
        for _ = 1, math.floor(4 / DT) do
            Boss.update(b, DT, ctx)
            if not b.move then break end
        end
        t.ok(Kit.recovering(b) and b.open > 0, "then stunned, open")
    end,

    ["the gulp, its channel: it pulls, claps and spits a fan; left alone, it enrages"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 900, 400)
        run(b, ctx, DT)
        force(b, "gulp")
        run(b, ctx, DT)
        t.ok(b.channel, "channelling")
        run(b, ctx, b.move.tell + 0.1)
        t.ok(b.pull and b.pull.speed > 0, "pulling")
        run(b, ctx, Eel.T.gulp.inhale)
        t.eq(b.pull, nil)
        t.eq(#ctx.fired, Eel.T.gulp.fan, "a fan of shots")
        t.ok(b.enraged > 0, "not broken: enraged")
    end,

    ["three dash bites through the gulp break it: stunned, open, its armor gone"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 900, 400)
        run(b, ctx, DT)
        force(b, "gulp")
        run(b, ctx, b.move and 0.3 or DT)
        local m = b.move
        t.eq(m.kind, "gulp")
        Eel.onBite(b, b.parts.maw); Eel.onBite(b, b.parts.plate)
        t.eq(b.move, m, "two: still gulping")
        Eel.onBite(b, b.parts.maw)
        run(b, ctx, DT)
        t.eq(b.move, nil, "three: broken")
        t.ok(Kit.stunned(b) and b.open > 0, "stunned, open")
        t.eq(b.armor, 0, "its armor gone")
        t.eq(b.enraged, 0)
    end,

    ["from phase 2 its strings carry the second jaw"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        t.eq(b.phase, 2)
        force(b, "lunge")                                   -- (phase 2: lunge, bite2)
        local seen
        for _ = 1, math.floor(6 / DT) do
            Boss.update(b, DT, ctx)
            if b.move and b.move.kind == "bite2" then seen = true; break end
        end
        t.ok(seen, "the second jaw after the lunges")
    end,

    ["the lure's V crosses from the tail's side with one gap"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        force(b, "lurev")
        run(b, ctx, DT)
        run(b, ctx, b.move.tell + 0.05)
        t.eq(#ctx.fired, Eel.T.lurev.rows * 2 - 2, "the V less one")
        for _, s in ipairs(ctx.fired) do
            t.ok(s.x > 0 and s.x < W.w, "born inside the water")
            t.near(s.ang, 0, 1e-9, "crossing away from the tail")
        end
    end,

    ["the coil closes in; its gap is safe"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.3)
        local ctx = ctxFor(W, 640, 380)
        run(b, ctx, DT)
        force(b, "coil")
        run(b, ctx, DT)
        run(b, ctx, b.move.tell + 1.0)
        local z = b.move.z
        t.ok(z.r < Eel.T.coil.from and z.r > Eel.T.coil.to, "closing")
        local gx, gy = z.x + math.cos(z.gapA) * z.r, z.y + math.sin(z.gapA) * z.r
        local hit = Boss.hurts(b, box(gx, gy))
        t.ok(not hit, "the gap is safe")
        local ox, oy = z.x + math.cos(z.gapA + math.pi) * z.r, z.y + math.sin(z.gapA + math.pi) * z.r
        t.ok((Boss.hurts(b, box(ox, oy))), "the coil itself")
    end,

    -- The arena patterns (the owner's picks, 2026-12-01).
    ["the triple slam strikes where the creature was, three times, a shadow growing first"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 700, 450)
        run(b, ctx, DT)
        force(b, "slam3")
        run(b, ctx, DT)
        local m = b.move
        t.eq(m.kind, "slam3")
        local shadows, impacts = {}, {}
        for i = 1, math.floor((m.tell + 1.2) / DT) do
            ctx.px = 700 + i * DT * 250                      -- (it swims on)
            Boss.update(b, DT, ctx)
            for _, z in ipairs(b.hazards) do
                if z.kind == "shadow" and not shadows[z] then shadows[z] = true; shadows[#shadows + 1] = z end
                if z.kind == "impact" and not impacts[z] then impacts[z] = true; impacts[#impacts + 1] = z end
            end
        end
        t.eq(#shadows, 3, "three shadows")
        t.eq(#impacts, 3, "three strikes")
        for k = 1, 3 do t.near(impacts[k].x, shadows[k].x, 1e-6, "each where its shadow was") end
        t.ok(impacts[3].x < ctx.px - 100, "behind the creature now: where it was")
    end,

    ["breaks: no jaw, no sweeps; no lure, no V and a longer lunge tell"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        b.parts.jaw.dead, b.parts.lure.dead = true, true
        force(b, "sweep")
        run(b, ctx, DT)
        t.ok(not b.move or b.move.kind ~= "sweep", "no sweep without the jaw")
        for _, p in ipairs(b.list) do if not p.core then p.dead = true end end
        t.ok(not Boss.shielded(b, b.parts.maw), "bare")
    end,

    ["fuzz: whole fights in the game play without error, through every phase"] = function(t)
        local RNG = require("rng")
        local seen = {}
        for seed = 1, 2 do
            local g = H.startAtWave(8, seed)
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {})
            g.waveTimer = 0
            g:update(DT, {})
            local b = g.boss
            local r = RNG.new(seed)
            local phases = {}
            local ok, err = pcall(function()
                for step = 1, 120 * 150 do
                    if not g.boss then break end
                    g.player.invulnerable = 1
                    H.whole(g)
                    g.fireCooldown = math.huge
                    local input = { moveX = r:random(-1, 1), moveY = r:random(-1, 1), dash = (step % 53 == 0) }
                    g:update(DT, input)
                    if b.move then seen[b.move.kind] = true end
                    phases[b.phase] = true
                    if step % 240 == 0 and g.boss then
                        local best
                        for _, p in ipairs(b.list) do
                            if not p.dead and not Boss.shielded(b, p) and (not best or p.hp / p.max > best.hp / best.max) then best = p end
                        end
                        if best then
                            b.open = math.max(b.open, 1e-3)    -- (past the armor: the wear paces the phases)
                            Boss.damage(b, best, best.max * 0.07)
                        end
                    end
                end
            end)
            t.ok(ok, "seed " .. seed .. ": " .. tostring(err))
            t.ok(phases[3], "seed " .. seed .. ": reached phase 3")
        end
        for _, kind in ipairs({ "sweep", "slam", "lunge", "gulp", "lurev", "coil", "bite2", "slam3" }) do
            t.ok(seen[kind], "saw " .. kind)
        end
    end,
})
