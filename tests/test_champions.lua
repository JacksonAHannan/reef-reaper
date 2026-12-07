-- Champions (champions.lua; the content-depth plan's Phase 4, 2026-12-04,
-- overnight on the owner's standing approval): one a depth, in its third
-- wave, arriving as the wave thins and holding it till eaten; armoured
-- against all but dash bites; each with its own attack.
local Game = require("game")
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
}
