-- The giant jellyfish (jelly.lua; reworked 2026-12-01, the owner: flowing
-- tentacles, the drifting net, and "the tentacles are intangible except at
-- the tips where they're crackling with electricity, and then occasionally
-- after a telegraphed signal every tentacle lights up"): only what crackles
-- hurts; its tells and windows; its parry; a lash dashed through in the real
-- game; whole fights.
local Boss = require("boss")
local Jelly = require("jelly")
local Kit = require("bosskit")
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

-- Arrived and settled (no move for a while).
local function settled(px, py)
    local b, log = jelly(px, py)
    b.entering, b.cy = 0, b.targetY
    b.restT = 99
    run(b, log, 1.5)
    return b, log
end

-- Where kind stands in phase ph's strings: the string, the place in it.
local function slot(ph, kind)
    for si, str in ipairs(Jelly.T.strings[ph]) do
        for pos, k in ipairs(str) do if k == kind then return si, pos end end
    end
    error("no " .. kind .. " in phase " .. ph)
end

-- Aim the strings at kind: the next move taken (no chase wait).
local function aim(b, kind)
    local si, pos = slot(b.phase, kind)
    b.move, b.restT, b.stunned, b.recover = nil, 0, 0, 0
    b.strIdx, b.strPos, b.chaseT = si, pos - 1, 99
end

-- Start move kind now (in the phase its health gives).
local function force(b, log, kind)
    aim(b, kind)
    Boss.update(b, DT, log.ctx)
    assert(b.move and b.move.kind == kind, "started " .. kind)
    return b.move
end

-- Bring the bell to a health fraction; its phase follows.
local function phaseAt(b, log, frac)
    local bell = b.parts.bell
    bell.hp = bell.max * frac
    b.restT = 99
    Boss.update(b, DT, log.ctx)
end

local function tipOf(tt) return tt.x[tt.n], tt.y[tt.n] end

return {
    ["a bell, its core and only part; eight tentacles of forty links hang from its rim"] = function(t)
        local b = jelly()
        t.eq(#b.list, 1)
        t.ok(b.parts.core == b.parts.bell and b.parts.bell.core, "the bell is the core")
        t.near(b.parts.bell.max, Jelly.T.hp.bell * Jelly.HP_SCALE, 1e-6)
        t.eq(#b.tents, Jelly.T.tent.count)
        for j, tt in ipairs(b.tents) do
            t.eq(tt.n, 40, "forty links")
            local rx, ry = Jelly.root(b, j)
            t.near(tt.x[1], rx, 1e-6); t.near(tt.y[1], ry, 1e-6)
        end
    end,

    ["its tentacles always move: they trail behind as it swims, even as it enters"] = function(t)
        local b, log = jelly()
        local y0 = b.tents[1].y[40]
        run(b, log, 1.0)
        t.ok(b.entering > 0, "still entering")
        t.ok(math.abs(b.tents[1].y[40] - y0) > 5, "the tip moved while it entered")
        b, log = settled()
        -- A sweep to the right: the tips trail to the left of their roots.
        for _ = 1, 30 do
            b.cx = b.cx + 6
            b.homeX = b.cx
            Boss.update(b, DT, log.ctx)
        end
        local behind = 0
        for _, tt in ipairs(b.tents) do if tt.x[tt.n] < tt.x[1] - 10 then behind = behind + 1 end end
        t.ok(behind >= 6, "the tips trail behind (" .. behind .. " of 8)")
    end,

    ["only what crackles hurts: a tentacle's root and middle pass through, its tip hurts, the bell is safe"] = function(t)
        local b = settled()
        local tt = b.tents[2]
        t.eq(Jelly.hurts(b, box(tt.x[12], tt.y[12], 6)), false, "the middle: intangible")
        local hit, what = Jelly.hurts(b, box(tipOf(tt)))
        t.ok(hit, "the tip hurts")
        t.eq(what, "sting")
        local x, y, w, h = Boss.box(b, b.parts.bell)
        t.eq(Jelly.hurts(b, x + w / 2 - 5, y + h / 2 - 5, 10, 10), false, "the bell, not jetting: safe")
        t.eq(Jelly.hitTest(b, box(tipOf(tt))), nil, "a shot passes through the tip")
        t.eq(Jelly.hitTest(b, x + w / 2 - 5, y + h / 2 - 5, 10, 10), b.parts.bell, "and hits the bell")
    end,

    -- The bosses' armor (bosskit.lua; the owner's pick, 2026-12-01).
    -- (The owner, 2026-12-06: broken stays broken, until its next big move or
    -- phase; it regrew 35% a second after a second unhit before.)
    ["the bell's armor soaks hits first and, broken, stays off however long it goes unhit; in an opening hits pass it by"] = function(t)
        local b, log = settled()
        local bell = b.parts.bell
        local A = b.armorMax
        t.near(A, bell.max * Kit.T.armor.share, 1e-6, "a share of its health")
        local hp = bell.hp
        t.eq(Boss.damage(b, bell, A * 0.5), "armor", "the armor took it")
        t.near(bell.hp, hp, 1e-9, "health untouched")
        Boss.damage(b, bell, A)
        t.eq(b.armor, 0, "broken")
        t.near(hp - bell.hp, A * 0.5, 1e-6, "the rest through to its health")
        b.restT = 99                                      -- (no move: dodging, unhit)
        run(b, log, 1.6)
        t.eq(b.armor, 0, "still broken after a second unhit")
        run(b, log, 8)
        t.eq(b.armor, 0, "and after eight more")
        b.open = 1
        local armor = b.armor
        hp = bell.hp
        Boss.damage(b, bell, 10)
        t.near(hp - bell.hp, 10, 1e-6, "open: straight to its health")
        t.near(b.armor, armor, 1e-9, "the armor passed by")
    end,

    ["the bell's armor comes back whole at a new phase, not when the overcharge completes or is broken"] = function(t)
        local b, log = settled()
        local bell = b.parts.bell
        local function said()
            local n = 0
            for _, ev in ipairs(log.events) do if ev.kind == "armorregrow" then n = n + 1 end end
            return n
        end
        Boss.damage(b, bell, b.armorMax)
        t.eq(b.armor, 0, "broken")
        phaseAt(b, log, 0.6)
        t.eq(b.phase, 2)
        t.near(b.armor, b.armorMax, 1e-9, "phase 2: whole again")
        run(b, log, 0.1)
        t.eq(said(), 1, "said")
        -- The overcharge left alone.
        Boss.damage(b, bell, b.armorMax * 0.5)
        local m = force(b, log, "overcharge")
        run(b, log, m.tell + Jelly.T.over.live + 0.1)
        t.ok(b.enraged > 0, "it completed")
        t.near(b.armor, b.armorMax * 0.5, 1e-9, "chipped armor stays chipped (phases only)")
        -- The overcharge broken: its armor stripped, and it stays off.
        b.enraged = 0
        force(b, log, "overcharge")
        for _ = 1, Kit.T.channel.bites do Jelly.onBite(b, bell) end
        t.eq(b.armor, 0, "stripped")
        b.restT = 99
        run(b, log, Kit.T.channel.stun + 5)
        t.eq(b.armor, 0, "and still off once the stun is over")
    end,

    ["the overcharge: light runs down every tentacle, then they hurt root to tip; left alone it enrages"] = function(t)
        local b, log = settled()
        local m = force(b, log, "overcharge")
        t.ok(m.tell >= Jelly.T.over.tell, "a long tell")
        run(b, log, m.tell * 0.5)
        t.ok(b.charge > 0.3 and b.charge < 0.7, "the light half way down")
        local tt = b.tents[4]
        t.eq(Jelly.hurts(b, box(tt.x[12], tt.y[12], 6)), false, "not yet")
        run(b, log, m.tell * 0.5 + 0.2)
        t.ok(b.live, "live")
        local hit, what = Jelly.hurts(b, box(tt.x[12], tt.y[12], 6))
        t.ok(hit, "the middle hurts now")
        t.eq(what, "overcharge")
        run(b, log, Jelly.T.over.live)
        t.ok(not b.live, "the discharge")
        t.ok(b.enraged > 0, "not broken: enraged")
        t.ok(Jelly.isOpen(b), "its string over: recovering, open")
        t.ok(#log.shots >= Jelly.T.over.ring, "a ring of shots")
        t.eq(Jelly.hurts(b, box(tt.x[12], tt.y[12], 6)), false, "the middle safe again")
    end,

    -- The owner's pick, 2026-12-01: interruptible channels.
    ["three dash bites on the bell break the overcharge: stunned, open, its armor gone"] = function(t)
        local b, log = settled()
        local m = force(b, log, "overcharge")
        local bell = b.parts.bell
        t.ok(b.channel, "channelling")
        t.eq(Jelly.onBite(b, bell), 1)
        t.eq(Jelly.onBite(b, bell), 1)
        t.eq(b.move, m, "two: still channelling")
        Jelly.onBite(b, bell)
        t.eq(b.move, nil, "three: broken")
        t.ok(Kit.stunned(b), "stunned")
        t.ok(Jelly.isOpen(b), "open")
        t.eq(b.armor, 0, "its armor gone")
        t.eq(b.enraged, 0, "not enraged")
        local hit = false
        for _, ev in ipairs(log.events) do if ev.kind == "channelbreak" then hit = true end end
        t.ok(hit, "announced")
        run(b, log, Kit.T.channel.stun * 0.8)
        t.eq(b.move, nil, "no move while stunned")
    end,

    ["the strings: the moves of a string come back to back, then it recovers, open"] = function(t)
        local b, log = settled(640, 560)
        b.seen.lash, b.seen.jet = true, true
        local m = force(b, log, "lash")                  -- (phase 1's first string: lash, lash, jet)
        t.eq(b.strIdx, 1); t.eq(b.strPos, 1)
        run(b, log, 6, function() return b.move and b.move ~= m end)
        t.eq(b.move and b.move.kind, "lash", "the second lash, straight after")
        t.near(b.move.tell, Kit.T.tell.snap, 1e-6, "on a snap tell")
        local second = b.move
        run(b, log, 6, function() return b.move and b.move ~= second end)
        t.eq(b.move and b.move.kind, "jet", "then the jet")
        run(b, log, 8, function() return b.move == nil end)
        t.ok(Kit.recovering(b) and Jelly.isOpen(b), "the string over: recovering, open")
    end,

    -- The arena patterns (the owner's picks, 2026-12-01).
    ["the curtain: wall to wall but its gap, never level with the creature; back with another gap"] = function(t)
        local b, log = settled(640, 560)
        b.seen.curtain = true
        local m = force(b, log, "curtain")
        t.ok(math.abs(m.gapY - 560) >= Jelly.T.curtain.away - 1, "the gap away from the creature's level")
        run(b, log, m.tell + 0.05)
        local z = m.wall
        t.ok(z, "sweeping")
        local outY = (z.gapY > 360) and z.gapY - z.gap - 40 or z.gapY + z.gap + 40
        local hit = Jelly.hurts(b, z.x - 8, outY - 8, 16, 16)
        t.ok(hit, "the curtain hurts")
        t.eq(Jelly.hurts(b, z.x - 8, z.gapY - 8, 16, 16), false, "its gap is safe")
        local first = z.gapY
        run(b, log, 4, function() return m.turned end)
        t.ok(m.turned, "it reached the wall and turned")
        t.ok(math.abs(z.gapY - first) >= Jelly.T.curtain.away * 0.99, "another gap, well away from the first")
    end,

    ["the stabs land where the creature was, half a second before"] = function(t)
        local b, log = settled(640, 560)
        b.seen.stab = true
        log.ctx.px = 500
        run(b, log, 0.6)
        local m = force(b, log, "stab")
        log.ctx.px = 800                                     -- (it swims on)
        run(b, log, 0.1)
        local tt = m.tents[1]
        t.ok(tt.fixX and math.abs(tt.fixX - 500) < 60, "the first stab aims where it was")
        t.ok(m.shadows[1] and m.shadows[1].u, "a shadow grows there")
        local struck
        run(b, log, 1.0, function()
            local hit, what = Jelly.hurts(b, tt.fixX - 12, tt.fixY - 12, 24, 24)
            if hit and what == "stab" then struck = true end
        end)
        t.ok(struck, "it stabs there")
        local _, what = Jelly.hurts(b, 800 - 12, 560 - 12, 24, 24)
        t.ok(what ~= "stab", "no stab where the creature is now")
    end,

    ["the jet runs to the wall and bounces once"] = function(t)
        local b, log = settled(640, 560)
        b.seen.jet = true
        local m = force(b, log, "jet")
        run(b, log, 4, function() return m.stage == "go" end)
        t.ok(m.wall, "it runs to a wall")
        run(b, log, 3, function() return m.bounced end)
        t.ok(m.bounced, "and bounces off it")
        run(b, log, 3, function() return m.stage == "recoil" end)
        t.eq(m.stage, "recoil", "then recoils, open")
    end,

    ["the chase: between moves it closes on the creature, above it"] = function(t)
        local b, log = settled(640, 560)
        b.restT = 99
        log.ctx.px, log.ctx.py = 200, 560
        local x0 = b.cx
        run(b, log, 0.5)
        local speed = math.abs(b.cx - x0) / 0.5
        t.ok(speed <= Kit.T.chase.speed * 340 * 1.05 + 1, "no faster than the chase")
        run(b, log, 4)
        t.ok(math.abs(b.cx - 200) < 220, "it came over")
        t.ok(b.cy < 560, "above the creature")
    end,

    ["a lash: tracks then locks at the freeze, stabs where the creature was, cracks and hangs dark"] = function(t)
        local b, log = settled(640, 560)
        b.seen.lash = true
        local m = force(b, log, "lash")
        local tt = m.tents[1]
        run(b, log, m.tell - Jelly.T.tell.freeze - 0.05)
        t.ok(not tt.lit, "not lit before the freeze")
        log.ctx.px = 700                                     -- (it moves just before the lock)
        run(b, log, 0.1)
        t.ok(tt.lit, "lit in the freeze")
        local ax, ay = tt.aimX, tt.aimY
        log.ctx.px = 200                                     -- (after the lock the aim stays)
        local struck
        run(b, log, Jelly.T.tell.freeze + Jelly.T.lash.strike + Jelly.T.lash.hold, function()
            local hit, what = Jelly.hurts(b, box(ax, ay, 12))
            if hit and what == "lash" then struck = true end
        end)
        t.near(ax, 700, 1, "it locked where the creature was at the freeze")
        t.ok(struck, "the tip stabbed through the locked spot")
        run(b, log, 0.1)
        t.eq(tt.state, "limp")
        t.ok(#log.shots >= Jelly.T.lash.ring, "it cracked a ring of shots")
        t.eq(Jelly.liveFrom(b, tt), nil, "a spent tip is dark")
    end,

    ["a bite on a lashing tip parries: five times, the lash broken off, the bell open"] = function(t)
        local b, log = settled(640, 560)
        b.seen.lash = true
        local m = force(b, log, "lash")
        local tt = m.tents[1]
        run(b, log, m.tell, function() return tt.lit end)
        local bell = b.parts.bell
        local x, y, w, h = box(tipOf(tt))
        t.eq(Jelly.hitTest(b, x, y, w, h, "bite"), bell, "the bite takes the tip; the bell answers")
        t.eq(Jelly.onBite(b, bell), Jelly.T.parry.mul, "parried")
        t.eq(b.move, nil, "the lash broken off")
        t.eq(tt.state, "limp")
        t.ok(Jelly.isOpen(b), "the bell open")
        local hp, armor = bell.hp, b.armor
        Boss.damage(b, bell, 5)
        t.near(hp - bell.hp, 5, 1e-6, "a hit passes its armor by")
        t.near(b.armor, armor, 1e-9)
        -- A drifting tip: no parry.
        local other = b.tents[(tt.j % 8) + 1]
        x, y, w, h = box(tipOf(other))
        t.eq(Jelly.hitTest(b, x, y, w, h, "bite"), nil, "a drifting tip: nothing to bite")
        t.eq(Jelly.onBite(b, bell), 1, "a plain bite")
    end,

    ["the jet: a lane that tracks then locks, the bell crackles as it jets, the recoil opens it"] = function(t)
        local b, log = settled(640, 560)
        b.seen.jet = true
        local m = force(b, log, "jet")
        run(b, log, m.tell - Jelly.T.tell.freeze - 0.05)
        t.ok(b.lane and not b.lane.locked, "the lane tracks")
        run(b, log, 0.1)
        t.ok(b.lane.locked, "locked in the freeze")
        local x, y, w, h = Boss.box(b, b.parts.bell)
        t.eq(Jelly.hurts(b, x + w / 2 - 5, y + h / 2 - 5, 10, 10), false, "the bell safe before it jets")
        run(b, log, m.tell, function() return m.stage == "go" end)
        Boss.update(b, DT, log.ctx)
        x, y, w, h = Boss.box(b, b.parts.bell)
        local hit, what = Jelly.hurts(b, x + w / 2 - 5, y + h / 2 - 5, 10, 10)
        t.ok(hit, "jetting, the bell hurts")
        t.eq(what, "jet")
        run(b, log, 2, function() return m.stage == "recoil" end)
        t.ok(Jelly.isOpen(b), "the recoil: open")
        t.ok(#log.shots >= Jelly.T.jet.burst, "a burst where it stops")
    end,

    ["the spin flares the tentacles into a turning pinwheel; phase 3's is overcharged"] = function(t)
        local b, log = settled(640, 560)
        phaseAt(b, log, 0.5)
        t.eq(b.phase, 2)
        local m = force(b, log, "spin")
        t.ok(not m.live, "phase 2: not overcharged")
        run(b, log, m.tell + Jelly.T.spin.flare + 0.6)
        local a0 = b.spinA
        local cx, cy = b.cx, b.cy + 10 * b.S
        local far = 0
        for _, tt in ipairs(b.tents) do
            local x, y = tipOf(tt)
            if math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) > Jelly.T.tent.len * 0.75 then far = far + 1 end
        end
        t.ok(far >= 7, "the tips flared out (" .. far .. " of 8)")
        local up = 0
        for _, tt in ipairs(b.tents) do if select(2, tipOf(tt)) < cy then up = up + 1 end end
        t.ok(up >= 2, "a pinwheel: some spokes point up")
        run(b, log, 0.3)
        t.ok(math.abs(b.spinA - a0) > 0.2, "turning")
        b, log = settled(640, 560)
        phaseAt(b, log, 0.2)
        t.eq(b.phase, 3)
        m = force(b, log, "spin")
        t.ok(m.live, "phase 3: overcharged")
        run(b, log, m.tell + 0.1)
        t.ok(b.live, "every spoke crackles")
    end,

    ["the grab: tips reach either side of the creature, then close on where it was"] = function(t)
        local b, log = settled(640, 560)
        b.seen.grab = true
        local m = force(b, log, "grab")
        run(b, log, m.tell - 0.02)
        local a, c = m.tents[1], m.tents[2]
        local ax, cx = tipOf(a), tipOf(c)
        t.ok(math.min(ax, cx) < m.mx - 40 and math.max(ax, cx) > m.mx + 40, "a tip either side")
        t.ok(b.marker and b.marker.locked, "the marker locked")
        local closed
        run(b, log, Jelly.T.grab.close + 0.05, function()
            local hit, what = Jelly.hurts(b, box(m.mx, m.my, 12))
            if hit and what == "grab" then closed = true end
        end)
        t.ok(closed, "they closed on it")
    end,

    ["in the game: a lash dashed through at the freeze; standing still, it hits"] = function(t)
        local function fight(dashAt)
            local g = H.started(3)
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            g.fireCooldown = math.huge
            Game.startBoss(g, "jelly")
            local b = g.boss
            b.entering, b.cy = 0, b.targetY
            local p = g.player
            p.invulnerable, p.dashSafe = 0, 0
            g.shields = 3
            b.restT = 99
            for _ = 1, 120 do g:update(DT, {}) end
            -- Held under the bell, among its tentacles (they pass through),
            -- above their tips.
            local px, py = b.cx - p.w / 2, b.cy + 200 - p.h / 2
            b.phase = 1
            aim(b, "lash")
            b.seen.lash = true
            local shields = g.shields
            local m
            for _ = 1, 600 do
                if not (m and m.dashed) then p.x, p.y = px, py end   -- (held until it dashes)
                local input = {}
                if b.move then m = b.move end
                if m and dashAt and m.t >= m.tell - dashAt and not m.dashed then
                    m.dashed = true
                    input = { moveX = 1, moveY = 0, dash = true }
                end
                g:update(DT, input)
                g.bullets = {}                          -- (only the tentacle is on trial)
                if m and m.t > m.tell + Jelly.T.lash.strike + Jelly.T.lash.hold + 0.1 then break end
                if m and b.move ~= m then break end      -- (the lash over: dashed through, or parried)
            end
            return shields - g.shields
        end
        t.ok(fight(nil) >= 1, "standing still, the tip stabs it")
        t.eq(fight(0.12), 0, "a dash in the freeze carries it through (or bites the lit tip: a parry)")
    end,

    -- No error anywhere in a whole fight: random swimming and dashing, the
    -- bell worn down steadily so every phase comes round, on two seeds.
    ["fuzz: whole fights in the game play without error, through every phase and move"] = function(t)
        local RNG = require("rng")
        local seen = {}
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
                    if step % 180 == 0 then
                        b.open = math.max(b.open, 1e-3)          -- (past the armor: the wear paces the phases)
                        Boss.damage(b, b.parts.bell, b.parts.bell.max * 0.06)
                    end
                    if g.mode ~= "playing" and g.mode ~= "waveclear" then g.mode = "playing" end
                end
            end)
            t.ok(ok, "seed " .. seed .. ": " .. tostring(err))
            t.ok(phases[3], "seed " .. seed .. ": reached phase 3")
        end
        for _, kind in ipairs({ "lash", "double", "grab", "jet", "spin", "overcharge", "curtain", "stab" }) do
            t.ok(seen[kind], "saw " .. kind)
        end
    end,

    -- The art (art/QUEUE.md job 1): its pivot and body box are the numbers
    -- the fight uses, and its rim where the tentacles hang.
    ["the bell's geometry is its art's: pivot, body and rim"] = function(t)
        local src = love.filesystem.getSource():gsub("[/\\]+$", "")
        local root = src:match("^(.*)[/\\][^/\\]+$") or "."
        local m = assert(loadfile(root .. "/assets/sprites/manifest.lua"))()
        local T = Jelly.T
        t.ok(Jelly.useArt(m), "the manifest has the bell")
        local e = m.boss_jelly_bell
        t.eq(T.bell.pivot[1], e.pivot[1]); t.eq(T.bell.pivot[2], e.pivot[2])
        t.eq(T.bell.box[3], e.parts.bell.w)
        local a = e.anchors.idle[1]
        t.eq(T.rim.half, math.max(math.abs(a.whip1[1] - e.pivot[1]), math.abs(a.whip4[1] - e.pivot[1])) + 2)
    end,
}
