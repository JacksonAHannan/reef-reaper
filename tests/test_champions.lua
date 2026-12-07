-- Champions (champions.lua; the content-depth plan's Phase 4, 2026-12-04,
-- overnight on the owner's standing approval): one a depth, in its third
-- wave, arriving as the wave thins and holding it till eaten; armoured
-- against all but dash bites; each with its own attack. W53 (2026-12-07):
-- a new move each, its fish called in, its shots and strikes harder.
local Game = require("game")
local Health = require("health")
local Waves = require("waves")
local Swarm = require("swarm")
local Champions = require("champions")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function step(g, s, input)
    for _ = 1, math.max(1, math.floor(s / DT)) do
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, input or {})
    end
end

-- Wave n, its budget spent and its fish thinned: its champion arrives.
-- Steps until pred(events) is true (at most s seconds); true if it was.
local function until_(g, s, pred)
    for _ = 1, math.floor(s / DT) do
        step(g, DT)
        if pred(g.events or {}) then return true end
    end
    return false
end
local function event(kind) return function(evs) for _, ev in ipairs(evs) do if ev.kind == kind then return ev end end end end

local function arrived(n)
    Champions.ON = true
    local g = H.started(1)
    g.wave = n
    g.run.themes = {}
    Swarm.spawnWave(g)
    g.mode = "playing"
    step(g, 3)
    g.budgetLeft = 0
    local keep = {}
    for _, a in ipairs(g.aliens) do
        if a.slot and #keep < 3 and a.state == "formation" then keep[#keep + 1] = a end
    end
    g.aliens = keep
    g.events = {}
    local seen = false
    for _ = 1, math.floor(3 / DT) do
        step(g, DT)
        seen = seen or H.hasEvent(g, "champion")
        if g.championAt and g.championAt.state == "formation" then break end
    end
    Champions.ON = false                              -- (the rest of the suite clears waves by emptying them)
    return g, g.championAt, seen
end

return {
    ["one champion a depth, in its third wave (and in endless every fourth)"] = function(t)
        t.eq(Champions.forWave(3), "bellwether")
        t.eq(Champions.forWave(7), "tyrant")
        t.eq(Champions.forWave(11), "greatcoiler")
        for _, n in ipairs({ 1, 2, 4, 5, 8, 9, 12, 13, 14 }) do t.eq(Champions.forWave(n), nil, "wave " .. n) end
        t.eq(Champions.forWave(15), "greatcoiler")
    end,

    ["as its wave thins the champion arrives, and the wave holds till it is eaten"] = function(t)
        local g, e, seen = arrived(3)
        t.ok(e and e.champion == "bellwether", "the Bellwether")
        t.ok(seen, "its banner")
        t.eq(e.type, "bellshell", "one of the swarm's own, grown huge")
        t.ok(e.drawK > 2 and e.w > 60, "huge")
        -- The rest eaten: the wave still holds.
        for _, a in ipairs(g.aliens) do if a ~= e then a.dead = true end end
        local keep = {}
        for _, a in ipairs(g.aliens) do if a == e then keep[1] = a end end
        g.aliens = keep
        step(g, 0.5)
        t.eq(g.mode, "playing", "held")
        H.shootDead(g, e)
        g.player.invulnerable = 999; g.fireCooldown = math.huge
        g:update(DT, {})
        t.ok(H.hasEvent(g, "championdown"), "its fall, the moment it is eaten")
        step(g, 0.2)
        t.ok(e.dead, "eaten")
        t.eq(g.mode, "waveclear", "then the wave ends")
    end,

    ["a champion takes little from spit, and a full bite from the dash"] = function(t)
        local g, e = arrived(3)
        local hp = e.hp
        H.shootAt(g, e)
        g.events = {}
        step(g, DT)
        local spit = hp - e.hp
        t.near(spit, Champions.TAKEN, 0.05, "a glob's damage x TAKEN")
        -- A dash bite.
        hp = e.hp
        local p = g.player
        p.x, p.y = e.cx - p.w / 2, e.cy + e.h / 2 + 20
        g.dashCharges = 2
        for f = 1, 20 do
            g.fireCooldown = math.huge
            g:update(DT, { moveY = -1, dash = (f == 1) })
            if e.hp < hp then break end
        end
        local bite = hp - e.hp
        t.ok(bite > spit * 4, "a bite cuts deep: " .. bite .. " against " .. spit)
    end,

    ["touching a champion costs a strike's damage; it does not die of it"] = function(t)
        local g, e = arrived(3)
        local p = g.player
        local before = g.hp + g.chitin
        p.x, p.y = e.cx - p.w / 2, e.cy - p.h / 2
        p.invulnerable, p.dashSafe = 0, 0
        g.fireCooldown = math.huge
        g:update(DT, {})
        t.near(before - (g.hp + g.chitin), require("health").damageFor(g, { kind = "ram", champ = true }), 1e-6,
            "a champion's body strikes as a boss's (health.lua)")
        t.ok(not e.dead, "it lives")
    end,

    ["the Bellwether tolls rings of pellets, every other one with a gap toward you"] = function(t)
        local g, e = arrived(3)
        g.bullets = {}
        e.attackT = 0
        local rings = {}
        for _ = 1, math.floor(8 / DT) do
            step(g, DT)
            for _, ev in ipairs(g.events or {}) do if ev.kind == "championtoll" then rings[#rings + 1] = ev.gap end end
            if #rings >= 2 then break end
        end
        t.ok(#rings >= 2, "two tolls")
        t.ok(rings[1] ~= rings[2], "a gap, then whole (or the other way)")
        local n = 0
        for _, b in ipairs(g.bullets) do if b.owner == "alien" and b.shooter == e then n = n + 1 end end
        t.ok(n >= Champions.TOLL.N - Champions.TOLL.GAP, "a ring of pellets: " .. n)
    end,

    ["the Lantern Tyrant flares a fan of bolts and lunges along its lane"] = function(t)
        local g, e = arrived(7)
        t.eq(e.champion, "tyrant")
        g.bullets = {}
        e.attackT = 0
        local bolts, lunged = 0, false
        for _ = 1, math.floor(10 / DT) do
            step(g, DT)
            for _, ev in ipairs(g.events or {}) do
                if ev.kind == "championlunge" then lunged = true end
                if ev.kind == "championflare" then          -- (counted as it fires: they are quick)
                    for _, b in ipairs(g.bullets) do if b.owner == "alien" and b.kind == "bolt" and b.shooter == e then bolts = bolts + 1 end end
                end
            end
            if lunged then break end
        end
        t.ok(bolts >= Champions.FLARE.BOLTS, "a fan of bolts: " .. bolts)
        t.ok(lunged, "a lunge")
        t.eq(e.state, "lunging")
        local x, y = e.cx, e.cy
        step(g, 0.1)
        t.ok(math.abs(e.cx - x) + math.abs(e.cy - y) > 50, "rushing")
        step(g, 4)
        t.ok(e.state == "returning" or e.state == "formation", "then home: " .. e.state)
    end,

    ["the Great Coiler rings you wide; dashed out of, it reels open"] = function(t)
        local g, e = arrived(11)
        t.eq(e.champion, "greatcoiler")
        e.attackT = 0
        for _ = 1, math.floor(5 / DT) do
            step(g, DT)
            if e.state == "coiling" then break end
        end
        t.eq(e.state, "coiling")
        t.ok(e.ringR0 > require("attackers").COIL.R0, "wider than a Coiler's: " .. e.ringR0)
        while e.state == "coiling" and e.ringR > 80 do step(g, DT) end
        local px, py = g.player.x + g.player.w / 2, g.player.y + g.player.h / 2
        local dx, dy = px - e.ringX, py - e.ringY
        if dx * dx + dy * dy < 1 then dx = 1 end
        local d = math.sqrt(dx * dx + dy * dy)
        g.dashCharges = 2
        for f = 1, math.floor(0.4 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, { moveX = dx / d, moveY = dy / d, dash = (f == 1) })
            if e.state ~= "coiling" then break end
        end
        t.eq(e.state, "coildazed", "broken")
        step(g, DT)
        t.near(e.taken, Champions.DAZED, 1e-9, "open while it reels")
    end,

    -- W53 ------------------------------------------------------------------

    ["their health, armour and reward are as they were (W53 changed only their attacks)"] = function(t)
        t.eq(Champions.DEFS.bellwether.hp, 60)
        t.eq(Champions.DEFS.tyrant.hp, 75)
        t.eq(Champions.DEFS.greatcoiler.hp, 90)
        t.eq(Champions.TAKEN, 0.4)
        t.eq(Champions.BITE, 2.5)
        t.eq(Champions.DAZED, 1.25)
        t.eq(Champions.WORTH, 10)
        local g, e = arrived(3)
        t.eq(e.taken, Champions.TAKEN)
        t.eq(e.biteMul, Champions.BITE)
        t.eq(e.worthMul, Champions.WORTH)
    end,

    ["a champion's shots do 20, its lunge or ring 35, its body 30 (with the depth)"] = function(t)
        local g = H.started(1)
        g.wave = 3
        t.near(Health.damageFor(g, { kind = "shot", who = "bellshell", move = "pellet", champ = "bellwether" }), 20, 1e-9)
        t.near(Health.damageFor(g, { kind = "shot", who = "lanternfish", move = "bolt", champ = "tyrant" }), 20, 1e-9)
        t.near(Health.damageFor(g, { kind = "ram", who = "lanternfish", move = "lunge", champ = "tyrant" }), 35, 1e-9)
        t.near(Health.damageFor(g, { kind = "ram", who = "coiler", move = "coil", champ = "greatcoiler" }), 35, 1e-9)
        t.near(Health.damageFor(g, { kind = "ram", who = "bellshell", champ = "bellwether" }), 30, 1e-9)
        t.near(Health.damageFor(g, { kind = "shot", who = "bellshell", move = "pellet" }), 15, 1e-9, "a fish's own shot is as it was")
        g.wave = 7
        t.near(Health.damageFor(g, { kind = "shot", champ = "tyrant", move = "bolt" }), 20 * Health.DEPTH[2], 1e-9, "deeper, harder")
        t.eq(Game.causeText({ kind = "shot", who = "bellshell", move = "pellet", champ = "bellwether" }), "the Bellwether's toll")
        t.eq(Game.causeText({ kind = "ram", who = "lanternfish", move = "lunge", champ = "tyrant" }), "the Lantern Tyrant's bulk")
    end,

    ["a champion's pellet hits for a champion's shot; its lunge for its strike"] = function(t)
        local g, e = arrived(3)
        g.bullets = {}
        e.attackT = 0
        t.ok(until_(g, 3, event("championtoll")), "a toll")
        local mine
        for _, b in ipairs(g.bullets) do if b.shooter == e then mine = b end end
        t.ok(mine and mine.champ == "bellwether", "its pellets are marked its own")
        local p = g.player
        g.bullets = { mine }
        mine.x, mine.y, mine.vx, mine.vy = p.x, p.y, 0, 0
        H.whole(g)
        local before = H.life(g)
        p.invulnerable, p.dashSafe = 0, 0
        g.fireCooldown = math.huge
        g:update(DT, {})
        t.near(before - H.life(g), 20, 1e-6, "a champion's shot: 20 in the Shallows")
        -- The Tyrant's lunge.
        local g2, ty = arrived(7)
        ty.moves, ty.attackT = 1, 0                        -- (its next: a lunge)
        t.ok(until_(g2, 4, event("championlunge")), "a lunge")
        t.eq(ty.state, "lunging")
        local q = g2.player
        H.whole(g2)
        local b2 = H.life(g2)
        q.x, q.y = ty.cx - q.w / 2, ty.cy - q.h / 2
        q.invulnerable, q.dashSafe = 0, 0
        g2.bullets, g2.fireCooldown = {}, math.huge
        g2:update(DT, {})
        t.near(b2 - H.life(g2), 35 * Health.DEPTH[2], 1e-6, "its lunge: 35, with the Twilight's depth")
    end,

    ["the Bellwether's peal: two whole rings, the second in the first's gaps"] = function(t)
        local g, e = arrived(3)
        g.bullets = {}
        e.moves, e.attackT = 2, 0                            -- (its third move: the peal)
        t.ok(until_(g, 1, event("championtell")), "its tell")
        t.eq(e.lastMove, "peal")
        t.near(e.tollTell, Champions.PEAL.TELL, 1e-9, "a longer swell than a toll's")
        t.ok(Champions.PEAL.TELL > Champions.TOLL.TELL)
        local rings = {}
        for _ = 1, math.floor(3 / DT) do
            local n0 = #g.bullets
            step(g, DT)
            local ev = H.hasEvent(g, "championtoll")
            if ev then
                local dirs = {}
                for i = n0 + 1, #g.bullets do
                    local b = g.bullets[i]
                    if b.shooter == e then dirs[#dirs + 1] = math.atan2(b.vy, b.vx) end
                end
                rings[#rings + 1] = { gap = ev.gap, dirs = dirs, at = g.waveTime }
            end
            if #rings >= 2 then break end
        end
        t.eq(#rings, 2, "two rings")
        t.ok(not rings[1].gap and not rings[2].gap, "both whole")
        t.eq(#rings[1].dirs, Champions.TOLL.N)
        t.eq(#rings[2].dirs, Champions.TOLL.N)
        t.near(rings[2].at - rings[1].at, Champions.PEAL.DELAY, 2 * DT, "PEAL.DELAY s apart")
        -- Each of the second's pellets half a spacing from the first's nearest.
        local half = math.pi / Champions.TOLL.N
        for _, a in ipairs(rings[2].dirs) do
            local best = math.huge
            for _, b in ipairs(rings[1].dirs) do
                local d = math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
                best = math.min(best, d)
            end
            t.near(best, half, 0.05, "in the first ring's gap")
        end
    end,

    ["the Lantern Tyrant chains two lunges: it brakes, marks a second lane at a snap, and rushes again"] = function(t)
        local g, e = arrived(7)
        e.moves, e.attackT = 3, 0                            -- (its fourth move: the chained lunge)
        t.ok(until_(g, 2, event("championtell")), "its tell")
        t.eq(e.lastMove, "lunge2")
        t.eq(e.state, "lungetell")
        t.ok(until_(g, 3, event("championlunge")), "the first rush")
        local W = g.world
        t.ok(until_(g, 3, function() return e.state == "lungetell" end), "it brakes and marks a second lane")
        t.near(e.lungeTell, Champions.LUNGE.SNAP, 1e-9, "at a snap")
        t.ok(e.cx >= W.left and e.cx <= W.right and e.cy >= W.top and e.cy <= W.bottom, "inside the water")
        t.ok(until_(g, 2, event("championlunge")), "the second rush")
        t.ok(until_(g, 5, function() return e.state == "returning" or e.state == "formation" end), "then home")
        -- And a plain lunge does not chain.
        local g2, e2 = arrived(7)
        e2.moves, e2.attackT = 1, 0
        t.ok(until_(g2, 3, event("championlunge")), "a plain lunge")
        t.ok(until_(g2, 4, function() return e2.state ~= "lunging" end))
        t.eq(e2.state, "returning", "no second lane")
    end,

    ["the Great Coiler spits at you as its ring closes"] = function(t)
        local g, e = arrived(11)
        g.bullets = {}
        e.attackT = 0
        t.ok(until_(g, 5, function() return e.state == "coiling" end), "a ring")
        local spits = 0
        while e.state == "coiling" do
            local n0 = #g.bullets
            step(g, DT)
            for i = n0 + 1, #g.bullets do
                local b = g.bullets[i]
                if b and b.shooter == e and b.champ == "greatcoiler" then spits = spits + 1 end
            end
        end
        t.ok(spits >= 3, "spits as it closes: " .. spits)
        -- Not between rings.
        g.bullets = {}
        e.attackT = 99
        step(g, 1)
        local n = 0
        for _, b in ipairs(g.bullets) do if b.shooter == e then n = n + 1 end end
        t.eq(n, 0, "no spit out of the ring")
    end,

    ["each champion calls in its depth's fish, never more than its cap alive"] = function(t)
        for _, w in ipairs({ 3, 7, 11 }) do
            local g, e = arrived(w)
            local S = Champions.SUMMON[e.champion]
            t.ok(S, e.champion .. " calls")
            local most, called = 0, false
            for _ = 1, math.floor((S.first + S.every * (S.cap + 2)) / DT) do
                step(g, DT)
                called = called or H.hasEvent(g, "bosssummon") ~= nil
                local n = 0
                for _, a in ipairs(g.aliens) do
                    if a.summoned and not a.dead then
                        n = n + 1
                        t.eq(a.type, S.fish, "its depth's fish")
                    end
                end
                most = math.max(most, n)
                if e.dead or g.mode ~= "playing" then break end
            end
            t.ok(called, e.champion .. ": the summons' ring")
            t.eq(most, S.cap, e.champion .. ": up to its cap, no more")
            -- One eaten: another comes in its place.
            local victim
            for _, a in ipairs(g.aliens) do if a.summoned and not a.dead then victim = a end end
            H.shootDead(g, victim)
            step(g, S.every + 0.5)
            local n = 0
            for _, a in ipairs(g.aliens) do if a.summoned and not a.dead then n = n + 1 end end
            t.eq(n, S.cap, e.champion .. ": refilled to its cap")
            -- Its fish hold no place: the wave ends with it (the wave's own
            -- fish gone first).
            local keep = {}
            for _, a in ipairs(g.aliens) do if a == e or a.summoned then keep[#keep + 1] = a end end
            g.aliens = keep
            H.shootDead(g, e)
            step(g, 0.3)
            t.eq(g.mode, "waveclear", e.champion .. ": eaten, its fish still about, the wave ends")
        end
    end,

    ["a champion rests less between moves as it is hurt (RAMP)"] = function(t)
        local g, e = arrived(3)
        local every = Champions.DEFS.bellwether.every
        t.near(Champions.rest(e), every, 1e-9, "whole: its rest")
        e.hp = e.maxHp / 2
        t.near(Champions.rest(e), every * (1 - Champions.RAMP / 2), 1e-9, "half: a little quicker")
        e.hp = 0
        t.near(Champions.rest(e), every * (1 - Champions.RAMP), 1e-9, "at the last: RAMP quicker")
    end,
}
