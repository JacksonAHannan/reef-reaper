-- The fish built around the dash (the content-depth plan's Phase 3,
-- 2026-12-04, overnight on the owner's standing approval). game.lua
-- ENEMY_TYPES; swarm.lua; waves.lua.
local Game = require("game")
local Waves = require("waves")
local Swarm = require("swarm")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n playing theme id, its fish formed up, the creature still.
local function themed(n, id, seconds)
    local g = H.started(1)
    g.wave = n
    g.run.themes = { [n] = id }
    Swarm.spawnWave(g)
    g.mode = "playing"
    for _ = 1, math.floor((seconds or 6) / DT) do
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, {})
    end
    return g
end

local function find(g, kind)
    for _, a in ipairs(g.aliens) do
        if a.type == kind and a.state == "formation" then return a end
    end
end

local function centre(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

local function step(g, s)
    for _ = 1, math.max(1, math.floor(s / DT)) do
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, {})
    end
end

-- A Chain pair drifting: wave 9 formed up, its chain timer run out. Its
-- jellies all of form f (1, the juvenile's pair, unless asked: the forms
-- have their own tests below).
local function chaining(f)
    local g = themed(9, nil, 0)
    g.chainJellyTimer = math.huge                     -- (none of its own while it forms up)
    step(g, 6)
    for _, a in ipairs(g.aliens) do if a.type == "chainjelly" then a.form = f or 1 end end
    g.chainJellyTimer = 0
    for _ = 1, math.floor(3 / DT) do
        step(g, DT)
        for _, a in ipairs(g.aliens) do
            if a.type == "chainjelly" and a.state == "chaindrift" then return g, a.drift end
        end
    end
    return g, nil
end

-- A Coiler ringing the creature: the Abyss's Predator Pack formed up, its
-- coil timer run out.
local function coiling()
    local g = themed(10, "pack", 5)
    g.player.x = g.world.w / 2 - g.player.w / 2
    g.coilTimer = 0
    for _ = 1, math.floor(4 / DT) do
        step(g, DT)
        for _, a in ipairs(g.aliens) do
            if a.type == "coiler" and a.state == "coiling" then return g, a end
        end
    end
    return g, nil
end

-- A glob fired at a from (x, y).
local function globAt(g, a, x, y)
    local dx, dy = a.cx - x, a.cy - y
    local d = math.sqrt(dx * dx + dy * dy)
    local b = { x = a.cx - dx / d * 6 - 3, y = a.cy - dy / d * 6 - 3, w = 6, h = 6, owner = "player",
        vx = dx / d * 600, vy = dy / d * 600, damage = 1 }
    g.bullets[#g.bullets + 1] = b
    return b
end

return {
    ["a Shieldback turns its shell to the creature"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        t.ok(a, "a Shieldback formed up")
        local px, py = centre(g)
        t.ok(Game.shieldFacing(a, px, py), "facing the creature")
        -- Turned away (as by a creature darting past), it turns back, not at once.
        a.face = math.atan2(py - a.cy, px - a.cx) + math.pi
        g.player.invulnerable = 999
        g:update(DT, {})
        px, py = centre(g)
        t.ok(not Game.shieldFacing(a, px, py), "its flank open for a moment")
        for _ = 1, math.floor(3 / DT) do g.player.invulnerable = 999; g.fireCooldown = math.huge; g:update(DT, {}) end
        px, py = centre(g)
        t.ok(Game.shieldFacing(a, px, py), "then turned to it again")
    end,

    ["a glob glances off its shell; one from its flank hurts it"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        local hp = a.hp
        local px, py = centre(g)
        g.bullets = {}
        globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
        g.events = {}
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, {})
        t.near(a.hp, hp, 1e-9, "unhurt")
        t.ok(H.hasEvent(g, "shieldblock"), "it glanced off")
        -- From behind its shell.
        a.face = math.atan2(py - a.cy, px - a.cx)
        g.bullets = {}
        globAt(g, a, a.cx - math.cos(a.face) * 60, a.cy - math.sin(a.face) * 60)
        g:update(DT, {})
        t.ok(a.hp < hp or a.dead, "hurt from behind")
    end,

    ["spit that keeps on cracks the shell open a while; left alone, it mends"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        a.form = 1                                   -- (the juvenile's shell: the forms' own test below)
        local px, py = centre(g)
        local S = Game.SHIELD
        for _ = 1, S.CRACK do
            g.bullets = {}
            globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
        end
        t.ok((a.shellOpen or 0) > 0, "cracked open")
        t.ok(not Game.shieldFacing(a, px, py), "the spit aims at it now")
        local hp = a.hp
        g.bullets = {}
        globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
        g:update(DT, {})
        t.ok(a.hp < hp or a.dead, "a glob hurts it from the front")
        step(g, S.OPEN + 0.1)
        t.ok(a.dead or (a.shellOpen or 0) <= 0, "then shut again")
        -- Chips mend when it is left alone.
        if not a.dead then
            a.shellChips, a.chipAt = 4, g.waveTime
            step(g, S.MEND * 5 + 0.1)
            t.near(a.shellChips, 0, 1e-6, "mended")
        end
    end,

    ["a dash bite goes through the shell"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        local hp = a.hp
        local p = g.player
        p.x, p.y = a.cx - p.w / 2, a.cy + a.h / 2 + 30
        g.dashCharges = 2
        g.player.invulnerable = 0
        local bitten = false
        for f = 1, 20 do
            g:update(DT, { moveY = -1, dash = (f == 1) })
            if a.dead or a.hp < hp then bitten = true; break end
        end
        t.ok(bitten, "bitten through its shell")
    end,

    ["the spit aims past a shell turned to it"] = function(t)
        local g = themed(6, "shieldwall")
        local px, py = centre(g)
        local ax, ay = Game.autoAim(g)
        -- (The fish the aim points at exactly; one screened behind a shell
        -- lies on the same line.)
        local best, bestC
        for _, a in ipairs(g.aliens) do
            if a.state ~= "queued" and a.state ~= "warping" and not a.dead then
                local dx, dy = a.cx - px, a.cy - py
                local c = (dx * ax + dy * ay) / math.sqrt(dx * dx + dy * dy)
                if not bestC or c > bestC then best, bestC = a, c end
            end
        end
        t.ok(bestC > 0.99999, "exactly at one")
        t.ok(best, "aimed at a fish")
        t.ok(best.type ~= "shieldback", "not a shell turned to it: " .. best.type)
    end,

    ["a Cleaner Wrasse mends the most wounded fish near it, then swims home"] = function(t)
        local Attackers = require("attackers")
        local g = themed(10, "shieldwall")
        local w = find(g, "wrasse")
        t.ok(w, "a wrasse formed up")
        -- Two fish near it wounded, one worse.
        local near = {}
        for _, a in ipairs(g.aliens) do
            if a ~= w and a.type ~= "wrasse" and a.state == "formation"
               and (a.cx - w.cx) ^ 2 + (a.cy - w.cy) ^ 2 < 200 * 200 then near[#near + 1] = a end
        end
        t.ok(#near >= 2, "fish near it")
        near[1].hp = near[1].maxHp * 0.6
        near[2].hp = near[2].maxHp * 0.3
        local worse = near[2]
        local events = {}
        for _ = 1, math.floor(1 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
            for _, ev in ipairs(g.events or {}) do events[ev.kind] = true end
        end
        -- (The wave has two wrasses: either may take it.)
        t.ok(worse.mender and worse.mender.type == "wrasse" and worse.mender.state == "mending", "the worst taken first")
        w = worse.mender
        local hp = worse.hp
        for _ = 1, math.floor(1.5 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
            for _, ev in ipairs(g.events or {}) do events[ev.kind] = true end
        end
        t.ok(worse.hp > hp, "mended: " .. hp .. " to " .. worse.hp)
        t.ok(events.mend, "its mending shows")
        for _ = 1, math.floor(8 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
        end
        t.near(worse.hp, worse.maxHp, 1e-6, "whole")
        t.ok(near[1].hp >= near[1].maxHp - 1e-6 or near[1].dead, "then the next")
        t.ok(w.state == "formation" or w.state == "returning", "and home: " .. w.state)
    end,

    ["a wrasse eaten mends no more"] = function(t)
        local g = themed(10, "shieldwall")
        local w = find(g, "wrasse")
        local a
        for _, o in ipairs(g.aliens) do
            if o ~= w and o.type ~= "wrasse" and o.state == "formation" and (o.cx - w.cx) ^ 2 + (o.cy - w.cy) ^ 2 < 200 * 200 then a = o; break end
        end
        a.hp = a.maxHp * 0.3
        for _ = 1, math.floor(1 / DT) do g.player.invulnerable = 999; g.fireCooldown = math.huge; g:update(DT, {}) end
        w = a.mender
        t.ok(w and w.state == "mending", "a wrasse on it")
        H.shootDead(g, w)
        for _ = 1, 3 do g.player.invulnerable = 999; g.fireCooldown = math.huge; g:update(DT, {}) end
        t.ok(w.dead, "eaten")
        local hp = a.hp
        for _ = 1, math.floor(1 / DT) do g.player.invulnerable = 999; g.fireCooldown = math.huge; g:update(DT, {}) end
        t.ok(a.hp <= hp + 1e-9 or a.mender ~= w, "no more mending from it")
    end,

    ["Cleaner Wrasses mend from the Twilight's end"] = function(t)
        local function count(spec)
            local n = 0
            for _, s in ipairs(spec.slots) do if s.type == "wrasse" then n = n + 1 end end
            return n
        end
        t.eq(count(Waves.build(5)), 0)
        t.ok(count(Waves.build(8)) >= 2 and count(Waves.build(9)) >= 2 and count(Waves.build(12)) >= 2, "waves 8, 9 and 12")
    end,

    ["a Coiler rears, rings the creature and closes"] = function(t)
        local g, e = coiling()
        t.ok(e, "a Coiler ringing the creature")
        local px, py = centre(g)
        t.ok(math.abs(e.ringX - px) + math.abs(e.ringY - py) < 60, "round the creature")
        local r = e.ringR
        step(g, 0.3)
        t.ok(e.ringR < r, "closing")
    end,

    ["swimming never gets out of the ring"] = function(t)
        local g, e = coiling()
        for _ = 1, math.floor(0.8 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, { moveX = 1 })
            if e.state ~= "coiling" then break end
        end
        t.ok(e.state == "coiling" or e.dead, "still ringed: " .. tostring(e.state))
    end,

    ["a dash out of the ring as it tightens breaks it"] = function(t)
        local g, e = coiling()
        while e.state == "coiling" and e.ringR > 80 do step(g, DT) end
        t.eq(e.state, "coiling")
        local px, py = centre(g)
        local dx, dy = px - e.ringX, py - e.ringY
        if dx * dx + dy * dy < 1 then dx = 1 end
        local d = math.sqrt(dx * dx + dy * dy)
        g.dashCharges = 2
        local broke = false
        for f = 1, math.floor(0.4 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, { moveX = dx / d, moveY = dy / d, dash = (f == 1) })
            broke = broke or H.hasEvent(g, "coilbreak")
            if e.state ~= "coiling" then break end
        end
        t.eq(e.state, "coildazed", "broken")
        t.ok(broke, "the break")
    end,

    ["left alone, its head meets the creature"] = function(t)
        local g, e = coiling()
        local shields = g.shields
        for _ = 1, math.floor(3 / DT) do
            g.player.invulnerable, g.player.dashSafe = 0, 0
            g.fireCooldown = math.huge
            g:update(DT, {})
            if g.shields < shields or g.mode ~= "playing" then break end
        end
        t.ok(g.shields < shields or g.mode ~= "playing", "rammed")
    end,

    ["the Coilers coil in every wave that holds them"] = function(t)
        for _, n in ipairs({ 8, 9, 12, 14 }) do
            local spec = Waves.build(n)
            local has = false
            for _, s in ipairs(spec.slots) do has = has or s.type == "coiler" end
            t.ok(has, "wave " .. n .. " holds Coilers")
            t.ok(spec.coil, "wave " .. n .. " times their coils")
        end
        t.ok(Waves.build(10, "pack").coil, "the Abyss's Predator Pack too")
    end,

    ["a Chain pair drifts down together, its current dim, then live by turns"] = function(t)
        local Attackers = require("attackers")
        local g, D = chaining()
        t.ok(D, "a pair drifting")
        t.ok(D.a.state == "chaindrift" and D.b.state == "chaindrift" and D.a.drift == D.b.drift, "together")
        t.ok(not Attackers.chainLive(D), "dim at first: its warning")
        local y = D.y
        step(g, Attackers.CHAIN.WARN + 0.1)
        t.ok(D.y > y, "drifting down")
        t.ok(Attackers.chainLive(D), "then live")
        step(g, Attackers.CHAIN.ON)
        t.ok(not Attackers.chainLive(D), "then dim again")
        t.near(D.b.cx - D.a.cx, Attackers.CHAIN.GAP, 1, "spread apart")
    end,

    ["a live current hurts; a dim one, or one with an end eaten, does not"] = function(t)
        local Attackers = require("attackers")
        local C = Attackers.CHAIN
        local function onIt(g, D)
            -- (Only the pair in the water: no diving fish to ram it.)
            local keep = {}
            for _, a in ipairs(g.aliens) do if a == D.a or a == D.b then keep[#keep + 1] = a end end
            g.aliens, g.bullets = keep, {}
            local p = g.player
            p.x, p.y = (D.a.cx + D.b.cx) / 2 - p.w / 2, (D.a.cy + D.b.cy) / 2 - p.h / 2
            p.invulnerable, p.dashSafe = 0, 0
            g.fireCooldown = math.huge
        end
        -- Live.
        local g, D = chaining()
        step(g, C.WARN + 0.2)
        local shields = g.shields
        onIt(g, D)
        g:update(DT, {})
        t.ok(g.shields < shields or g.mode ~= "playing", "hurt by the live current")
        -- Dim.
        g, D = chaining()
        step(g, C.WARN + C.ON + 0.1)
        t.ok(not Attackers.chainLive(D))
        shields = g.shields
        onIt(g, D)
        g:update(DT, {})
        t.eq(g.shields, shields, "the dim one is safe")
        -- An end eaten.
        g, D = chaining()
        H.shootDead(g, D.a)
        step(g, C.WARN + 0.2)
        t.ok(D.a.dead and D.broken, "an end eaten: no current")
        shields = g.shields
        onIt(g, D)
        g:update(DT, {})
        t.eq(g.shields, shields, "safe")
    end,

    ["off the bottom, a Chain pair swims home"] = function(t)
        local g, D = chaining()
        local a = D.a
        for _ = 1, math.floor(14 / DT) do
            step(g, DT)
            if a.state ~= "chaindrift" then break end
        end
        t.ok(a.state == "returning" or a.state == "formation", "home: " .. a.state)
        t.eq(a.drift, nil)
    end,

    ["a Latcher touching the creature clings, slows it, and bites if left on"] = function(t)
        local Attackers = require("attackers")
        local g = themed(5, nil, 0)
        local p = g.player
        -- One Latcher alone in the water, swimming at the creature.
        local a = Swarm.newEnemy(g, "latcher", nil)
        a.form = 1                                   -- (the juvenile's: the forms' own test below)
        a.state, a.dazeT, a.vx, a.vy = "flung", 99, 0, 0   -- (held still beside the creature)
        g.aliens = { a }
        a.cx, a.cy = p.x + p.w / 2, p.y + p.h / 2 - 2
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        local shields = g.shields
        p.invulnerable, p.dashSafe = 0, 0
        g.fireCooldown = math.huge
        g.events = {}
        g:update(DT, {})
        t.eq(a.state, "latched", "clinging")
        t.eq(g.shields, shields, "not a ram")
        t.ok(H.hasEvent(g, "latch"))
        -- Slowed.
        g:update(DT, {})
        t.near(g.latchSlow, 1 - Attackers.LATCH.SLOW, 1e-9, "slowed")
        local x0 = p.x
        for _ = 1, 30 do g.fireCooldown = math.huge; p.invulnerable = 0; g:update(DT, { moveX = 1 }) end
        local slowRun = p.x - x0
        t.ok(slowRun < g.stats.moveSpeed * 30 * DT * 0.9 and slowRun > 0, "swims slower: " .. slowRun)
        -- Left on, it bites.
        for _ = 1, math.floor(Attackers.LATCH.BITE / DT) + 5 do
            g.fireCooldown = math.huge; p.dashSafe = 0
            g:update(DT, {})
            if g.shields < shields then break end
        end
        t.ok(g.shields < shields or g.mode ~= "playing", "a layer bitten")
        t.ok(a.gone or a.dead, "and it is gone")
    end,

    ["a dash shakes a Latcher off, bitten"] = function(t)
        local g = themed(5, nil, 0)
        local p = g.player
        local a = Swarm.newEnemy(g, "latcher", nil)
        a.hp, a.maxHp = 50, 50                       -- (tough enough to see it flung, not eaten)
        a.state, a.dazeT, a.vx, a.vy = "flung", 99, 0, 0   -- (held still beside the creature)
        g.aliens = { a }
        a.cx, a.cy = p.x + p.w / 2, p.y + p.h / 2 - 2
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        p.invulnerable, p.dashSafe = 0, 0
        g.fireCooldown = math.huge
        g:update(DT, {})
        t.eq(a.state, "latched")
        g.dashCharges = 2
        g.events = {}
        g:update(DT, { moveX = 1, dash = true })
        t.eq(a.state, "flung", "shaken off")
        t.ok(a.hp < 50, "bitten")
        t.ok(H.hasEvent(g, "unlatch"))
        g.player.invulnerable = 999
        step(g, 1)
        t.ok(a.state == "returning" or a.state == "formation" or a.state == "flung" or a.state == "crawling" or a.gone, "away: " .. a.state)
        t.eq(g.latchSlow, nil, "no longer slowed")
    end,

    ["an Electric Ray charges, then a line of current sweeps down the whole water"] = function(t)
        local Attackers = require("attackers")
        local R = Attackers.RAY
        local g = themed(9, nil, 0)
        g.rayTimer = math.huge
        step(g, 6)
        local e = find(g, "eray")
        t.ok(e, "a ray formed up")
        for _, a in ipairs(g.aliens) do if a.type == "eray" then a.form = 1 end end   -- (the juvenile's line)
        g.rayTimer = 0
        g.events = {}
        step(g, DT)
        t.ok(e.rayT or #(g.rayLines or {}) > 0, "charging")
        step(g, R.CHARGE + 0.05)
        t.eq(#g.rayLines, 1, "a line of current")
        local L = g.rayLines[1]
        local y = L.y
        step(g, 0.5)
        t.near(L.y - y, R.SPEED * 0.5, R.SPEED * 0.05, "sweeping down")
        -- It reaches the creature: a layer, wherever it is across the water.
        local p = g.player
        p.x = g.world.left + 20
        local shields = g.shields
        for _ = 1, math.floor(4 / DT) do
            p.invulnerable, p.dashSafe = 0, 0
            g.fireCooldown = math.huge
            g.bullets = {}
            g:update(DT, {})
            if g.shields < shields or g.mode ~= "playing" then break end
        end
        t.ok(g.shields < shields or g.mode ~= "playing", "it hits even at the water's edge")
    end,

    ["a dash through the current is untouched"] = function(t)
        local Attackers = require("attackers")
        local R = Attackers.RAY
        local g = themed(9, nil, 0)
        g.rayTimer = math.huge
        step(g, 6)
        g.aliens, g.bullets = {}, {}                         -- (only the line in the water)
        g.rayLines = { { y = g.player.y - 60, hit = false } }
        local shields = g.shields
        g.dashCharges = 2
        local L = g.rayLines[1]
        for f = 1, math.floor(1 / DT) do
            g.player.invulnerable = 0
            g.fireCooldown = math.huge
            local _, py = g.player.x, g.player.y + g.player.h / 2
            local near = math.abs(py - L.y) < 40
            g:update(DT, { dash = near and f % 2 == 0 })
            if L.y > g.player.y + g.player.h + 20 then break end
        end
        t.eq(g.shields, shields, "dashed through, untouched")
    end,

    ["in the clear a line of current runs on out, harmless"] = function(t)
        local g = themed(9, nil, 0)
        g.rayLines = { { y = 300, hit = false } }
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g.player.invulnerable = 0
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        local y = g.rayLines[1] and g.rayLines[1].y
        local shields = g.shields
        for _ = 1, 30 do g.player.invulnerable, g.player.dashSafe = 0, 0; g:update(DT, {}) end
        t.ok(not g.rayLines[1] or g.rayLines[1].y > y, "still moving")
        t.eq(g.shields, shields, "harmless")
    end,

    ["Shieldbacks hold the front in the Abyss"] = function(t)
        local function count(spec)
            local n = 0
            for _, s in ipairs(spec.slots) do if s.type == "shieldback" then n = n + 1 end end
            return n
        end
        t.eq(count(Waves.build(5)), 0, "none in the Twilight's own waves")
        t.ok(count(Waves.build(9)) >= 2 and count(Waves.build(12)) >= 4, "in waves 9 and 12")
        t.ok(count(Waves.build(6, "shieldwall")) >= 6, "the Shield Wall's line")
    end,
}
