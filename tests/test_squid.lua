-- The giant squid, the third depth's boss (squid.lua; the boss rework,
-- research/boss-rework.md section 6).
local Boss = require("boss")
local Squid = require("squid")
local Kit = require("bosskit")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(W, px, py)
    local fired = {}
    return { world = W, pelletSpeed = 300, px = px or 640, py = py or 560, live = 0, fired = fired,
        fire = function(x, y, ang, speed, pat) fired[#fired + 1] = { x = x, y = y, ang = ang, speed = speed, pat = pat } end,
        emit = function() end }
end
local function arrived(W)
    local b = Boss.new("squid", W)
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
    for si, str in ipairs(Squid.T.strings[b.phase]) do
        for pos, k in ipairs(str) do
            if k == kind then b.strIdx, b.strPos = si, pos - 1; b.chaseT = 99; return end
        end
    end
    error("no " .. kind .. " in phase " .. b.phase)
end
local function atPhase(b, f) for _, p in ipairs(b.list) do p.hp = p.max * f end end
local function box(x, y) return x - 12, y - 12, 24, 24 end

return {
    ["the squid's parts: the eye (the core), the mantle, two tentacles, four arms, funnel, fins"] = function(t)
        local b = arrived(world())
        local ids = {}
        for _, p in ipairs(b.list) do ids[#ids + 1] = p.id end
        t.eq(table.concat(ids, " "), "eye mantle tentacle1 tentacle2 arm1 arm2 arm3 arm4 funnel fin1 fin2")
        local total = 0
        for _, p in ipairs(b.list) do total = total + p.max end
        t.near(total, 1900, 1e-9, "1900 in all (about 3x the old last boss)")
        t.ok(not Boss.shielded(b, b.parts.eye), "the eye always hit, its armor soaking first")
    end,

    ["the spear: the flash clock quickens; the lane locks; the club strikes, clamps, retracts"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 800, 560)
        force(b, "spear")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(m.kind, "spear")
        local at, last = {}, 0
        local steps = math.floor(m.tell / DT) - 1           -- (through the last flash, on the tell's end)
        for s = 1, steps do
            Boss.update(b, DT, ctx)
            if b.flash >= 0.99 and last < 0.99 then at[#at + 1] = s * DT end
            last = b.flash
        end
        t.ok(#at >= 3, "it flashes through the tell (" .. #at .. ")")
        local first, final = at[2] - at[1], at[#at] - at[#at - 1]
        t.ok(final < first, string.format("the flashes come faster (%.2f s apart, then %.2f)", first, final))
        t.ok(b.lane and b.lane.locked, "the lane locked at the end")
        run(b, ctx, 0.1)
        t.ok(m.stage == "strike" or m.stage == "clamp")
        t.ok(m.p.armed, "the tentacle strikes")
        local c = m.p.chain
        run(b, ctx, 0.1)
        local hit, what = Boss.hurts(b, box(c.x[c.n], c.y[c.n]))
        t.ok(hit and what == "spear", "its club kills")
        t.eq(Squid.damageMul(b, m.p), 2, "the extended tentacle takes double")
    end,

    ["the edge sweep: bars cross in turn from alternating sides"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        force(b, "sweep")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(#m.bars, 4, "all four arms from phase 2")
        run(b, ctx, m.tell + 0.05)
        local bars = 0
        for _, z in ipairs(b.hazards) do if z.kind == "bar" then bars = bars + 1 end end
        t.eq(bars, 1, "the first bar")
        run(b, ctx, Squid.T.sweep.gap)
        bars = 0
        local dirs = {}
        for _, z in ipairs(b.hazards) do if z.kind == "bar" then bars = bars + 1; dirs[#dirs + 1] = z.vx > 0 end end
        t.eq(bars, 2, "the second, 0.55 s later")
        t.ok(dirs[1] ~= dirs[2], "from the other side")
    end,

    ["the jet: a lane tracks then locks; it jets and rings; its string goes on"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W, 300, 560)
        run(b, ctx, DT)
        force(b, "jet")                                     -- (phase 2: jet, spear, spear)
        run(b, ctx, 2 * DT)
        local m = b.move
        t.near(b.lane.w, 240, 1e-9)
        run(b, ctx, m.tell)
        t.eq(m.stage, "go")
        for _ = 1, math.floor(3 / DT) do
            Boss.update(b, DT, ctx)
            if b.move ~= m then break end
        end
        t.eq(#ctx.fired, Squid.T.jet.ring, "a ring of 12")
        for _ = 1, math.floor(3 / DT) do
            Boss.update(b, DT, ctx)
            if b.move then break end
        end
        t.eq(b.move and b.move.kind, "spear", "on with its string")
    end,

    ["the ball: the arms close and pull; the beak snaps; then the eye is bared"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        force(b, "ball")
        run(b, ctx, 2 * DT)
        run(b, ctx, b.move.tell + 0.1)
        t.ok(b.pull, "pulling the creature in")
        t.ok(b.parts.arm1.armed, "the closing arms kill")
        run(b, ctx, Squid.T.ball.close + 0.2)
        t.eq(b.pull, nil)
        t.ok(b.open > 0, "the eye bared")
    end,

    ["ink, its channel: it pumps out decoys that fire slow aimed shots; left alone it moves off, enraged"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        local x0 = b.cx
        force(b, "ink")
        run(b, ctx, 2 * DT)
        t.ok(b.channel, "channelling")
        run(b, ctx, b.move.tell + 0.05)
        local function blobs()
            local n = 0
            for _, z in ipairs(b.hazards) do if z.kind == "ink" then n = n + 1 end end
            return n
        end
        t.eq(blobs(), 1, "one decoy pumped out")
        run(b, ctx, Squid.T.ink.pump)
        t.eq(blobs(), 3, "then all three")
        t.ok(b.enraged > 0, "not broken: enraged")
        t.ok(math.abs(b.cx - x0) > 100, "it moved off")
        run(b, ctx, 2)
        t.ok(#ctx.fired > 0, "the decoys fire")
    end,

    ["three dash bites through the ink break it: stunned, open, its armor gone"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        force(b, "ink")
        run(b, ctx, 0.3)
        local m = b.move
        t.eq(m.kind, "ink")
        Squid.onBite(b, b.parts.mantle); Squid.onBite(b, b.parts.eye)
        t.eq(b.move, m, "two: still pumping")
        Squid.onBite(b, b.parts.funnel)
        run(b, ctx, DT)
        t.eq(b.move, nil, "three: broken")
        t.ok(Kit.stunned(b) and b.open > 0, "stunned, open")
        t.eq(b.armor, 0, "its armor gone")
        t.eq(b.enraged, 0)
    end,

    ["the frenzy: four sweeps, then the longest window"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.3)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        force(b, "frenzy")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(m.kind, "frenzy")
        run(b, ctx, 1.5 + 4 * (4 * Squid.T.sweep.gap + 0.4) + 0.2)
        t.eq(m.stage, "window")
        t.ok(b.open > 0, "the eye bared 2.5 s")
    end,

    ["breaks: no funnel, no jet or ink; one tentacle spears twice"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        b.parts.funnel.dead = true
        force(b, "jet")
        run(b, ctx, 2 * DT)
        t.ok(not b.move or b.move.kind ~= "jet", "no jet without the funnel")
        b.parts.tentacle2.dead = true
        force(b, "spear")
        run(b, ctx, 2 * DT)
        t.ok(b.move.twice, "the last tentacle spears twice")
        for _, p in ipairs(b.list) do if not p.core then p.dead = true end end
        t.ok(not Boss.shielded(b, b.parts.eye), "bare")
    end,

    ["fuzz: whole fights in the game play without error, through every phase"] = function(t)
        local RNG = require("rng")
        local seen = {}
        for seed = 1, 2 do
            local g = H.startAtWave(12, seed)
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {})
            g.waveTimer = 0
            g:update(DT, {})
            local b = g.boss
            t.eq(b and b.kind, "squid")
            local r = RNG.new(seed)
            local phases = {}
            local ok, err = pcall(function()
                for step = 1, 120 * 170 do
                    if not g.boss then break end
                    g.player.invulnerable = 1
                    g.shields = 3
                    g.fireCooldown = math.huge
                    g:update(DT, { moveX = r:random(-1, 1), moveY = r:random(-1, 1), dash = (step % 61 == 0) })
                    if b.move then seen[b.move.kind] = true end
                    phases[b.phase] = true
                    if step % 240 == 0 and g.boss then
                        local best
                        for _, p in ipairs(b.list) do
                            if not p.dead and not Boss.shielded(b, p) and (not best or p.hp / p.max > best.hp / best.max) then best = p end
                        end
                        if best then
                            b.open = math.max(b.open, 1e-3)    -- (past the armor: the wear paces the phases)
                            Boss.damage(b, best, math.max(best.max * 0.06, 25))
                        end
                    end
                end
            end)
            t.ok(ok, "seed " .. seed .. ": " .. tostring(err))
            t.ok(phases[3], "seed " .. seed .. ": reached phase 3")
        end
        for _, kind in ipairs({ "spear", "sweep", "jet", "ball", "ink", "rain", "frenzy" }) do
            t.ok(seen[kind], "saw " .. kind)
        end
    end,
}
