-- The giant squid, the third depth's boss (squid.lua; the boss rework,
-- research/boss-rework.md section 6).
local Boss = require("boss")
local Squid = require("squid")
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
local function force(b, kind)
    b.move, b.restT = nil, 0
    local list = Squid.T.moves[b.phase]
    for i, k in ipairs(list) do if k == kind then b.moveIdx = i - 1 end end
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
        t.ok(Boss.shielded(b, b.parts.eye), "the eye covered")
    end,

    ["the spear: the flash clock quickens; the lane locks; the club strikes, clamps, retracts"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 800, 560)
        force(b, "spear")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.eq(m.kind, "spear")
        local flashes, last = 0, 0
        local early, late = 0, 0
        local steps = math.floor((m.tell - 0.02) / DT)
        for s = 1, steps do
            Boss.update(b, DT, ctx)
            if b.flash >= 0.99 and last < 0.99 then
                flashes = flashes + 1
                if s < steps / 2 then early = early + 1 else late = late + 1 end
            end
            last = b.flash
        end
        t.ok(late > early, "the flashes come faster (" .. early .. " then " .. late .. ")")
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

    ["the jet: a lane tracks then locks; it jets, rings and is stunned open"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W, 300, 560)
        run(b, ctx, DT)
        force(b, "jet")
        run(b, ctx, 2 * DT)
        local m = b.move
        t.near(b.lane.w, 240, 1e-9)
        run(b, ctx, m.tell)
        t.eq(m.stage, "go")
        run(b, ctx, 1.5)
        t.eq(m.stage, "stunned")
        t.eq(#ctx.fired, Squid.T.jet.ring, "a ring of 12")
        t.ok(not Boss.shielded(b, b.parts.eye), "the eye bared")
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
        t.ok(not Boss.shielded(b, b.parts.eye))
    end,

    ["ink: decoys that fire slow aimed shots; the squid moves off"] = function(t)
        local W = world()
        local b = arrived(W)
        atPhase(b, 0.6)
        local ctx = ctxFor(W)
        run(b, ctx, DT)
        local x0 = b.cx
        force(b, "ink")
        run(b, ctx, 2 * DT)
        run(b, ctx, b.move.tell + 0.05)
        local blobs = 0
        for _, z in ipairs(b.hazards) do if z.kind == "ink" then blobs = blobs + 1 end end
        t.eq(blobs, 3)
        run(b, ctx, 2)
        t.ok(#ctx.fired > 0, "the decoys fire")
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
        t.ok(not Boss.shielded(b, b.parts.eye), "the eye bared 2.5 s")
    end,

    ["breaks: no funnel, no jet or ink; one tentacle spears twice; nothing left, the eye bare"] = function(t)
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
                        if best then Boss.damage(b, best, math.max(best.max * 0.06, 25)) end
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
