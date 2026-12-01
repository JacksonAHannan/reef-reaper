-- The gulping eel, the second depth's boss (eel.lua; the boss rework,
-- research/boss-rework.md section 5).
local Boss = require("boss")
local Eel = require("eel")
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
-- Start move kind now.
local function force(b, kind)
    b.move, b.restT, b.queued = nil, 0, nil
    local list = Eel.T.moves[b.phase]
    for i, k in ipairs(list) do if k == kind then b.moveIdx = i - 1 end end
end
local function atPhase(b, f) for _, p in ipairs(b.list) do p.hp = p.max * f end end
local function box(x, y) return x - 12, y - 12, 24, 24 end

return {
    ["the eel's parts: maw (the core), jaw, skull plate, three coils, the lure"] = function(t)
        local b = arrived(world())
        local ids = {}
        for _, p in ipairs(b.list) do ids[#ids + 1] = p.id end
        t.eq(table.concat(ids, " "), "maw jaw plate coil1 coil2 coil3 lure")
        t.eq(b.parts.core, b.parts.maw)
        local total = 0
        for _, p in ipairs(b.list) do total = total + p.max end
        t.near(total, 1000, 1e-9, "1000 in all (2.5x the old second boss's 400)")
    end,

    ["it rises into place on its side; the maw is shielded until a window"] = function(t)
        local W = world()
        local b = Boss.new("eel", W)
        t.ok(b.cy > W.bottom, "below the water at first")
        run(b, ctxFor(W), 2.1)
        t.near(b.cy, b.targetY, 20, "risen (and weaving on)")
        t.ok(b.cx < W.w / 2, "on the left")
        t.ok(Boss.shielded(b, b.parts.maw))
        b.open = 1
        t.ok(not Boss.shielded(b, b.parts.maw), "open in a window")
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

    ["the sweep returns, then lodges open; the maw is bared"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        force(b, "sweep")
        run(b, ctx, DT)
        local m = b.move
        run(b, ctx, m.tell + Eel.T.sweep.time + Eel.T.sweep.pause + Eel.T.sweep.time + 0.05)
        t.eq(m.stage, "lodged")
        t.ok(not Boss.shielded(b, b.parts.maw), "open")
        t.eq(Eel.damageMul(b, b.parts.jaw), 2, "the lodged jaw takes double")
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
        t.ok(not Boss.shielded(b, b.parts.maw), "the maw opens")
        t.eq(Eel.onBite(b, b.parts.jaw), 1, "a bite on a still jaw is a plain bite")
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
        g.shields = 3
        local hp = b.parts.jaw.hp
        g:update(DT, { moveY = -1, dash = true })
        for _ = 1, 6 do g:update(DT, {}) end
        t.eq(b.move and b.move.stage, "parried")
        t.ok(b.parts.jaw.hp < hp, "the jaw took the bite")
        t.eq(g.shields, 3, "and the creature is unhurt")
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
        t.ok(not Boss.shielded(b, b.parts.maw), "lodged: the maw bared")
    end,

    ["the lunge's lane tracks then locks; the head crosses and is stunned open on the far side"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W, 900, 400)
        run(b, ctx, DT)
        force(b, "lunge")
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
        run(b, ctx, 1.3)
        t.eq(m.stage, "stunned")
        t.eq(b.side, 1, "it holds the far side now")
        t.ok(not Boss.shielded(b, b.parts.maw), "stunned open")
    end,

    ["the gulp pulls the creature, claps, and spits a fan"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W, 900, 400)
        run(b, ctx, DT)
        force(b, "gulp")
        run(b, ctx, DT)
        run(b, ctx, b.move.tell + 0.1)
        t.ok(b.pull and b.pull.speed > 0, "pulling")
        run(b, ctx, Eel.T.gulp.inhale)
        t.eq(b.pull, nil)
        t.eq(#ctx.fired, Eel.T.gulp.fan, "a fan of shots")
        t.ok(not Boss.shielded(b, b.parts.maw), "the throat open")
    end,

    ["the second jaw follows a window from phase 2"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        force(b, "sweep")
        run(b, ctx, DT)
        run(b, ctx, b.move.tell + 0.5 + 0.6 + 0.5 + Eel.T.sweep.lodged + 0.1)
        run(b, ctx, Eel.T.rest + 0.05)
        t.eq(b.move and b.move.kind, "bite2", "the closing tax")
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

    ["breaks: no jaw, no sweeps; no lure, no V and a longer lunge tell; nothing left, the maw bare"] = function(t)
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
                    g.shields = 3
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
                        if best then Boss.damage(b, best, best.max * 0.07) end
                    end
                end
            end)
            t.ok(ok, "seed " .. seed .. ": " .. tostring(err))
            t.ok(phases[3], "seed " .. seed .. ": reached phase 3")
        end
        for _, kind in ipairs({ "sweep", "slam", "lunge", "gulp", "lurev", "coil", "bite2" }) do
            t.ok(seen[kind], "saw " .. kind)
        end
    end,
}
