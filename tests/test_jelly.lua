-- The giant jellyfish (jelly.lua; the boss rework, 2026-11-30): its parts,
-- its whips' lethal tips and safe roots, its tells and windows, its breaks,
-- and a lash dashed through in the real game.
local Boss = require("boss")
local Jelly = require("jelly")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, zoneBottom = 680, scale = 1 }
end

-- A jellyfish with a recording ctx: shots and events kept.
local function jelly(px, py)
    local W = world()
    local log = { shots = {}, events = {} }
    log.ctx = { world = W, pelletSpeed = 300, px = px or 640, py = py or 560, live = 0,
        fire = function(x, y, a, v, pat) log.shots[#log.shots + 1] = { x = x, y = y, a = a, v = v } end,
        emit = function(kind, x, y, extra) log.events[#log.events + 1] = { kind = kind, x = x, y = y, extra = extra } end }
    local b = Boss.new("jelly", W)
    return b, log
end

local function run(b, log, seconds, each)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        Boss.update(b, DT, log.ctx)
        if each and each() then return true end
    end
end

local function box(x, y, r) r = r or 10; return x - r, y - r, 2 * r, 2 * r end

-- Bring the whole boss to a health fraction (its phase follows), then start
-- the move at index i of that phase's list.
-- Where kind stands in phase ph's list of moves.
local function slot(ph, kind)
    for i, k in ipairs(Jelly.T.moves[ph]) do if k == kind then return i end end
    error("no " .. kind .. " in phase " .. ph)
end

local function phaseAt(b, log, frac, i)
    for _, p in ipairs(b.list) do p.hp = p.max * frac end
    b.move = nil
    Boss.update(b, DT, log.ctx)                        -- (the phase changes)
    b.move, b.restT, b.moveIdx = nil, 0, i - 1
    Boss.update(b, DT, log.ctx)
    return b.move
end

return {
    ["a bell, four whips and two oral arms, the bell its core; the chains hang from the bell"] = function(t)
        local b = jelly()
        t.eq(#b.list, 7)
        t.ok(b.parts.core == b.parts.bell and b.parts.bell.core, "the bell is the core")
        local hp = 0
        for _, p in ipairs(b.list) do hp = hp + p.max end
        t.near(hp, (180 + 4 * 45 + 2 * 45) * Jelly.HP_SCALE, 1e-6, "the research's split")
        for i = 1, 4 do
            local c = b.parts["whip" .. i].chain
            local sx, sy = Jelly.socket(b, "whip" .. i)
            t.near(c.x[1], sx, 1e-6); t.near(c.y[1], sy, 1e-6)
            t.ok((c.n - 1) * c.len >= 500, "a whip reaches across the water")
        end
    end,

    ["it enters, its chains swinging all the while (no frozen effects)"] = function(t)
        local b, log = jelly()
        local tip0 = b.parts.whip1.chain.y[24]
        run(b, log, 1.0)
        t.ok(b.entering > 0, "still entering")
        t.ok(math.abs(b.parts.whip1.chain.y[24] - tip0) > 1, "the whip moved")
        run(b, log, 1.1)
        t.eq(b.entering, 0)
        t.ok(Boss.shielded(b, b.parts.bell), "the bell shielded outside a window")
        t.ok(not Boss.shielded(b, b.parts.whip1), "a whip can be hit")
    end,

    ["a lash: a long first tell, lit at the freeze, armed from the release, and only its tip hurts"] = function(t)
        local b, log = jelly(300, 560)               -- (the creature to the left: the left outer whip lashes)
        run(b, log, 2.1)                             -- entered
        local m
        run(b, log, 3, function() m = b.move; return m ~= nil end)
        t.ok(m and m.kind == "lash", "the first move is a lash")
        t.near(m.tell, Jelly.T.tell.first, 1e-9, "seen for the first time: the long tell")
        local w = m.whips[1]
        t.eq(w.id, "whip1", "the whip on the creature's side")
        -- Before the freeze: coiling, harmless.
        run(b, log, m.tell - Jelly.T.tell.freeze - 0.05)
        t.ok(not w.armed, "not armed while it coils")
        run(b, log, 0.1)
        t.ok(w.lit and not w.armed, "the freeze: lit, the dash's cue")
        run(b, log, Jelly.T.tell.freeze)
        t.ok(w.armed, "released: armed")
        -- During the sweep: the tip hurts, the root does not.
        local c = w.chain
        t.ok(Boss.hurts(b, box(c.x[c.n], c.y[c.n])), "the tip hurts")
        t.ok(not Boss.hurts(b, box(c.x[4], c.y[4])), "the root is a safe pocket")
        t.eq(Boss.hitTest(b, box(c.x[4], c.y[4])), w, "but a shot there hits the whip")
    end,

    ["after the lash the tip cracks a ring of shots and the whip goes limp, taking double"] = function(t)
        local b, log = jelly(300, 560)
        run(b, log, 2.1)
        local m
        run(b, log, 3, function() m = b.move; return m ~= nil end)
        local w = m.whips[1]
        local n0 = #log.shots
        run(b, log, m.tell + Jelly.T.lash.time + Jelly.T.lash.follow + 0.05)
        t.eq(#log.shots - n0, Jelly.T.lash.ring, "the crack's ring")
        t.eq(w.state, "limp")
        local hp = w.hp
        Boss.damage(b, w, 4)
        t.near(hp - w.hp, 8, 1e-9, "a limp whip takes double")
    end,

    ["the bell's lunge: a lane that tracks then locks, and the recoil opens the core"] = function(t)
        local b, log = jelly(900, 560)
        run(b, log, 2.1)
        local m = phaseAt(b, log, 0.6, slot(2, "lunge"))
        Boss.update(b, DT, log.ctx)                      -- (its lane is drawn on its first tick)
        t.ok(m and m.kind == "lunge", "a lunge")
        t.eq(b.lane.w, Jelly.T.lunge.lane, "a 220 px lane: walking cannot clear it, a dash can")
        log.ctx.px = 500
        run(b, log, m.tell - Jelly.T.tell.freeze - 0.1)
        t.near(b.lane.x1, 500, 1, "it tracks")
        run(b, log, 0.12)                                -- (just inside the freeze)
        local x1 = b.lane.x1
        log.ctx.px = 1000
        run(b, log, 0.1)
        t.ok(b.lane.locked and math.abs(b.lane.x1 - x1) < 1e-6, "in the freeze it holds")
        run(b, log, 2.0, function() return m.stage == "recoil" end)
        t.ok(not Boss.shielded(b, b.parts.bell), "recoiling: the core is open")
        run(b, log, Jelly.T.lunge.recoil + 0.1)
        t.ok(Boss.shielded(b, b.parts.bell), "and closes again")
    end,

    ["a broken whip rings the alarm, quickens the rest, and lengthens the windows"] = function(t)
        local b, log = jelly()
        run(b, log, 2.1)
        local n0 = #log.shots
        Boss.damage(b, b.parts.whip2, 1e6)
        run(b, log, 0.05)
        t.ok(#log.shots - n0 >= Jelly.T.alarm.n, "the stump's alarm")
        t.eq(b.broken, 1)
        b.seen.lash = true
        local m = { }
        -- A standard tell after one break: x0.85, not under the floor.
        local tell = Jelly.T.tell.standard * Jelly.T.breakMul
        local saw
        b.move, b.restT, b.moveIdx = nil, 0, 0
        run(b, log, 0.05, function() saw = b.move; return saw ~= nil end)
        t.near(saw.tell, math.max(Jelly.T.tell.floor, tell), 1e-9)
    end,

    ["with every whip gone the bell is open, but not while it lunges"] = function(t)
        local b, log = jelly()
        run(b, log, 2.1)
        for i = 1, 4 do Boss.damage(b, b.parts["whip" .. i], 1e6) end
        b.move = nil
        run(b, log, 0.05)
        t.ok(b.bare)
        if not (b.move and b.move.kind == "lunge") then
            t.ok(not Boss.shielded(b, b.parts.bell), "bare: open")
        end
        b.move, b.restT = nil, 0
        run(b, log, 0.05)
        t.eq(b.move.kind, "lunge", "it lunges")
        t.ok(Boss.shielded(b, b.parts.bell), "but not open mid-lunge")
    end,

    ["the drop-lash's marker tracks then locks; its ring spreads, a thin front, and a cloud stings"] = function(t)
        local b, log = jelly(640, 560)
        run(b, log, 2.1)
        b.seen.drop = true
        b.move, b.restT, b.moveIdx = nil, 0, slot(1, "drop") - 1
        run(b, log, 0.05)
        local m = b.move
        t.eq(m.kind, "drop")
        run(b, log, 0.3)
        t.ok(b.marker and not b.marker.locked, "the marker follows")
        run(b, log, m.tell - 0.3 - 0.1)
        t.ok(b.marker.locked, "locked in the freeze")
        local mx, my = b.marker.x, b.marker.y
        run(b, log, 0.25)
        local ring, cloud
        for _, z in ipairs(b.hazards) do
            if z.kind == "ring" then ring = z elseif z.kind == "cloud" then cloud = z end
        end
        t.ok(ring and cloud, "a ring and a cloud")
        t.ok(Boss.hurts(b, box(mx, my, 6)), "the cloud stings")
        run(b, log, 0.5)
        t.ok(Boss.hurts(b, box(mx + ring.r, my, 4)), "on the ring's front")
        t.ok(not Boss.hurts(b, box(mx + ring.r - 60, my, 4)), "inside it, clear")
        t.ok(ring.thick < 0.23 * ring.speed, "thin enough that one dash's 0.23 s carries you through")
    end,

    ["the curtain sweeps edge to edge with one gap; the gap is safe"] = function(t)
        local b, log = jelly(400, 500)
        run(b, log, 2.1)
        local m = phaseAt(b, log, 0.3, slot(3, "curtain"))
        t.eq(m.kind, "curtain")
        run(b, log, m.tell + 0.5)
        local wall = m.wall
        t.ok(wall, "the wall")
        t.ok(Boss.hurts(b, box(wall.x, wall.gapY + wall.gap / 2 + 40)), "outside the gap: hurt")
        t.ok(not Boss.hurts(b, box(wall.x, wall.gapY, 8)), "in the gap: safe")
        t.ok(not Boss.shielded(b, b.parts.bell), "every whip committed: the bell bared")
    end,

    ["the pincer's two lashes are a dash's regrowth apart"] = function(t)
        t.ok(Jelly.T.pincer.gap >= 1.0, "two forced dashes at least 1 s apart (research 2.1)")
        t.ok(Jelly.T.tell.floor >= 0.55, "no tell under a reaction's 0.55 s")
    end,

    ["in the game: a lash's front is dashed through at the freeze; standing still, it hits"] = function(t)
        local function fight(dashAt)
            local g = H.started(3)
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            g.fireCooldown = math.huge
            Game.startBoss(g, "jelly")
            local b = g.boss
            b.entering, b.cy = 0, b.targetY                 -- (settled at its height: the whips' roots stay put)
            local p = g.player
            p.invulnerable, p.dashSafe = 0, 0
            g.shields = 3
            -- The creature under the left whip (so that whip lashes); just
            -- before the freeze it is put down and to the left of the whip's
            -- root (140 degrees), 85% of its reach out: in the lethal band
            -- the sweep crosses, and inside the water (straight down, that
            -- band lies under the seabed: below the bell is the root's safe
            -- pocket, which the bell's lunge covers). It is held there: the
            -- dash's safety is in time, not place.
            for _ = 1, 30 do g:update(DT, {}) end
            local c = b.parts.whip1.chain
            local px, py = c.x[1] - p.w / 2, g.world.zoneBottom - 40
            b.move, b.restT, b.moveIdx, b.phase = nil, 0, 0, 1
            b.seen.lash = true
            local shields = g.shields
            local m, placed
            for step = 1, 600 do
                if m and not placed and m.t >= m.tell - 0.25 then
                    placed = true
                    local w = m.whips[1].chain
                    local reach = (w.n - 1) * w.len * 0.85
                    local a = math.rad(140)
                    px, py = w.x[1] + math.cos(a) * reach - p.w / 2, w.y[1] + math.sin(a) * reach - p.h / 2
                end
                p.x, p.y = px, py
                local input = {}
                if b.move then m = b.move end
                if m and dashAt and m.t >= m.tell - dashAt and not m.dashed then
                    m.dashed = true
                    input = { moveX = 0, moveY = -1, dash = true }
                end
                g:update(DT, input)
                g.bullets = {}                          -- (only the whip itself is on trial)
                if m and m.t > m.tell + Jelly.T.lash.time + Jelly.T.lash.follow + 0.1 then break end
                if m and b.move ~= m then break end      -- (the lash over: dashed through, or parried)
            end
            return shields - g.shields
        end
        t.ok(fight(nil) >= 1, "standing in the sweep, the tip hits")
        t.eq(fight(0.12), 0, "a dash in the freeze carries it through (or bites the lit whip: a parry)")
    end,

    -- No error anywhere in a whole fight: random swimming and dashing, the
    -- parts worn down steadily so every phase, every break and the bare
    -- bell come round, on two seeds.
    ["fuzz: whole fights in the game play without error, through every phase and break"] = function(t)
        local RNG = require("rng")
        local seen = {}                                   -- (over both: a broken whip rightly takes its moves away)
        for seed = 1, 2 do
            local g = H.started(seed * 7)
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            Game.startBoss(g, "jelly")
            local b = g.boss
            local r = RNG.new(seed * 13)
            local phases, ok, err = {}, true, nil
            ok, err = pcall(function()
                for step = 1, 120 * 200 do
                    g.player.invulnerable = 1
                    g.shields = 3
                    g.fireCooldown = math.huge                -- (no spit: the steady wear below paces the fight)
                    local input = { moveX = r:random(-1, 1), moveY = r:random(-1, 1), dash = (step % 47 == 0) }
                    g:update(DT, input)
                    if not g.boss then break end
                    if b.move then seen[b.move.kind] = true end
                    phases[b.phase] = true
                    -- Wear it down evenly: the healthiest part it can be hurt
                    -- in (so every move keeps its whips into phase 2).
                    if step % 180 == 0 then
                        local best
                        for _, p in ipairs(b.list) do
                            if not p.dead and not Boss.shielded(b, p) and (not best or p.hp / p.max > best.hp / best.max) then best = p end
                        end
                        if best then Boss.damage(b, best, best.max * 0.06) end
                    end
                    if g.mode ~= "playing" and g.mode ~= "waveclear" then g.mode = "playing" end
                end
            end)
            t.ok(ok, "seed " .. seed .. ": " .. tostring(err))
            t.ok(phases[3], "seed " .. seed .. ": reached phase 3")
        end
        for _, kind in ipairs({ "lash", "drop", "volley", "pincer", "lunge", "reaching", "curtain" }) do
            t.ok(seen[kind], "saw " .. kind)
        end
    end,
    -- The art (art/QUEUE.md job 1): its pivot, body box and idle anchors are
    -- the numbers the fight uses.
    ["the bell's geometry is its art's: pivot, body and sockets"] = function(t)
        local src = love.filesystem.getSource():gsub("[/\\]+$", "")
        local root = src:match("^(.*)[/\\][^/\\]+$") or "."
        local m = assert(loadfile(root .. "/assets/sprites/manifest.lua"))()
        local T = Jelly.T
        t.ok(Jelly.useArt(m), "the manifest has the bell")
        local e = m.boss_jelly_bell
        t.eq(T.bell.pivot[1], e.pivot[1]); t.eq(T.bell.pivot[2], e.pivot[2])
        t.eq(T.bell.box[3], e.parts.bell.w)
        local a = e.anchors.idle[1]
        t.eq(T.sockets.whip1[1], a.whip1[1] - e.pivot[1]); t.eq(T.sockets.whip1[2], a.whip1[2] - e.pivot[2])
        t.eq(T.sockets.arm_r[1], a.arm_r[1] - e.pivot[1])
    end,
}
