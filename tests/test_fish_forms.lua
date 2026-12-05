-- The new fish's adult and elder forms, their tempo at the difficulty's
-- pace, and their attacks' numbers and clocks growing with depth (2026-12-05,
-- the owner's playtest: "The new enemy attack patterns don't appear to be
-- buffed in the same way that previous levels were, and don't seem to get
-- any of the speed bonuses from higher difficulties"; "Make sure new attack
-- patterns also adopt the quantity and speed of replenishment that the
-- previous waves exhibited"). attackers.lua, game.lua Game.SHIELD, waves.lua.
local Game = require("game")
local Waves = require("waves")
local Swarm = require("swarm")
local Attackers = require("attackers")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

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

local function step(g, s)
    for _ = 1, math.max(1, math.floor(s / DT)) do
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, {})
    end
end

local function find(g, kind)
    for _, a in ipairs(g.aliens) do
        if a.type == kind and a.state == "formation" then return a end
    end
end

local function centre(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

local function globAt(g, a, x, y)
    local dx, dy = a.cx - x, a.cy - y
    local d = math.sqrt(dx * dx + dy * dy)
    g.bullets[#g.bullets + 1] = { x = a.cx - dx / d * 6 - 3, y = a.cy - dy / d * 6 - 3, w = 6, h = 6, owner = "player",
        vx = dx / d * 600, vy = dy / d * 600, damage = 1 }
end

-- A Latcher of form f clinging to the creature, alone in the water.
local function latched(f)
    local g = themed(5, nil, 0)
    local p = g.player
    local a = Swarm.newEnemy(g, "latcher", nil)
    a.form = f
    a.state, a.dazeT, a.vx, a.vy = "flung", 99, 0, 0
    g.aliens = { a }
    a.cx, a.cy = p.x + p.w / 2, p.y + p.h / 2 - 2
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    p.invulnerable, p.dashSafe = 0, 0
    g.fireCooldown = math.huge
    g:update(DT, {})
    return g, a
end

-- A Chain of form f drifting at wave 9 (its row holds four jellies).
local function chaining(f)
    local g = themed(9, nil, 0)
    g.chainJellyTimer = math.huge
    step(g, 6)
    for _, a in ipairs(g.aliens) do if a.type == "chainjelly" then a.form = f end end
    g.chainJellyTimer = 0
    for _ = 1, math.floor(3 / DT) do
        step(g, DT)
        for _, a in ipairs(g.aliens) do
            if a.type == "chainjelly" and a.state == "chaindrift" then return g, a.drift end
        end
    end
    return g, nil
end

-- A Coiler of form f ringing the creature (the Abyss's Predator Pack).
local function coiling(f)
    local g = themed(10, "pack", 5)
    for _, a in ipairs(g.aliens) do if a.type == "coiler" then a.form = f end end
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

-- A Ray of form f made to fire at wave 9; returns the game.
local function rayFiring(f)
    local g = themed(9, nil, 0)
    g.rayTimer = math.huge
    step(g, 6)
    for _, a in ipairs(g.aliens) do if a.type == "eray" then a.form = f end end
    g.rayTimer = 0
    step(g, DT)
    return g
end

return {
    ["a Latcher: an adult clings tighter, an elder bites sooner"] = function(t)
        local L = Attackers.LATCH
        local g = latched(1)
        g:update(DT, {})
        t.near(g.latchSlow, 1 - L.SLOW, 1e-9, "a juvenile slows by SLOW")
        g = latched(2)
        g:update(DT, {})
        t.near(g.latchSlow, 1 - L.ADULT_SLOW, 1e-9, "an adult by ADULT_SLOW")
        -- An elder bites at ELDER_BITE s, not before.
        local a
        g, a = latched(3)
        local shields = g.shields
        local function hold(s)
            for _ = 1, math.floor(s / DT) do
                g.fireCooldown = math.huge; g.player.dashSafe = 0
                g:update(DT, {})
                if g.shields < shields or g.mode ~= "playing" then return true end
            end
            return false
        end
        t.ok(not hold(L.ELDER_BITE - 0.15), "not yet")
        t.ok(hold(0.3), "bitten at the elder's time")
        t.ok(a.gone or a.dead)
        t.ok(L.ELDER_BITE < L.BITE)
    end,

    ["a Coiler closes at the swarm's pace, an adult's sooner"] = function(t)
        local C = Attackers.COIL
        local g, e = coiling(1)
        t.ok(e, "a juvenile ringing")
        t.near(e.closeT, C.CLOSE / g.spec.speed, 1e-9, "the juvenile's close, at the wave's pace")
        t.ok(g.spec.speed > 1, "a deep wave's pace is quicker")
        g, e = coiling(2)
        t.near(e.closeT, C.CLOSE * C.ADULT_CLOSE / g.spec.speed, 1e-9, "an adult's sooner")
        -- Swift Predators quickens it again.
        local fast = Waves.build(10, "pack").speed * require("threat").rules(9).speed
        t.ok(fast > Waves.build(10, "pack").speed, "the fastest difficulty speeds the swarm")
    end,

    ["an elder Coiler, its ring broken, rears where it is and rings once more"] = function(t)
        local g, e = coiling(3)
        t.ok(e, "an elder ringing")
        e.state, e.dazeT, e.vx, e.vy = "coildazed", 0.01, 0, 0
        local x, y = e.cx, e.cy
        g.events = {}
        step(g, DT * 2)
        t.eq(e.state, "coilrear", "rearing again")
        t.ok(e.rearHere, "where it is")
        t.ok(H.hasEvent(g, "coilrear"), "its tell")
        t.near(e.cx, x, 1, "not back in its place")
        t.near(e.cy, y, 1)
        step(g, Attackers.COIL.REAR + 0.05)
        t.ok(e.state == "coilswim" or e.state == "coiling", "coming again: " .. e.state)
        -- Broken a second time, it goes home.
        e.state, e.dazeT = "coildazed", 0.01
        step(g, DT * 2)
        t.ok(e.state == "returning" or e.state == "formation", "home after its second: " .. e.state)
        -- A juvenile goes home after its first.
        g, e = coiling(1)
        e.state, e.dazeT = "coildazed", 0.01
        step(g, DT * 2)
        t.ok(e.state == "returning" or e.state == "formation", "a juvenile goes home")
    end,

    ["an adult Chain's current stays live longer"] = function(t)
        local C = Attackers.CHAIN
        local g, D = chaining(2)
        t.ok(D, "drifting")
        step(g, C.WARN + C.ON + 0.1)
        t.ok(Attackers.chainLive(D), "still live past a juvenile's turn")
        step(g, C.ADULT_ON - C.ON)
        t.ok(not Attackers.chainLive(D), "then dim")
    end,

    ["an elder Chain is three jellies and two currents; an end eaten leaves one"] = function(t)
        local C = Attackers.CHAIN
        local g, D = chaining(3)
        t.ok(D and D.nodes and #D.nodes == 3, "three in the chain")
        step(g, 1.5)
        t.near(D.b.cx - D.a.cx, C.GAP * C.ELDER_GAP, 1, "spread wider")
        t.eq(#Attackers.chainSegments(D), 2, "two currents")
        local mid = D.nodes[2]
        t.near(mid.cx, (D.a.cx + D.b.cx) / 2, 1, "the middle one between")
        H.shootDead(g, D.a)
        step(g, DT * 2)
        t.eq(#Attackers.chainSegments(D), 1, "an end eaten: one current left")
        t.ok(not D.broken, "still a chain")
        t.ok(Attackers.chainLead(D) == mid, "the middle one draws it now")
        H.shootDead(g, mid)
        step(g, DT * 2)
        t.ok(D.broken, "the middle eaten: none")
    end,

    ["an adult Shieldback's shell takes longer to crack"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        a.form = 2
        t.eq(Game.shellCrack(a), Game.SHIELD.ADULT_CRACK)
        local px, py = centre(g)
        for _ = 1, Game.SHIELD.ADULT_CRACK - 1 do
            g.bullets = {}
            globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
        end
        t.ok((a.shellOpen or 0) <= 0, "not yet cracked after a juvenile's count")
        g.bullets = {}
        globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
        g:update(DT, {})
        t.ok((a.shellOpen or 0) > 0, "cracked at the adult's")
    end,

    ["an elder Shieldback turns a glancing glob back at the creature"] = function(t)
        local g = themed(6, "shieldwall")
        local a = find(g, "shieldback")
        a.form = 3
        local px, py = centre(g)
        local function shots()
            local n = 0
            for _, b in ipairs(g.bullets) do if b.owner == "alien" and b.move == "reflect" then n = n + 1 end end
            return n
        end
        g.bullets, g.events = {}, {}
        globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
        g.player.invulnerable = 999; g.fireCooldown = math.huge
        g:update(DT, {})
        t.eq(shots(), 1, "turned back")
        t.ok(H.hasEvent(g, "shellreflect"), "its sound's event")
        local b
        for _, x in ipairs(g.bullets) do if x.move == "reflect" then b = x end end
        t.eq(b.from, "shieldback")
        t.ok((b.vx * (px - a.cx) + b.vy * (py - a.cy)) > 0, "at the creature")
        -- Not every glob: at most one each REFLECT s.
        globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
        g:update(DT, {})
        t.eq(shots(), 1, "not again at once")
        -- A juvenile's and an adult's shells do not.
        for _, f in ipairs({ 1, 2 }) do
            g = themed(6, "shieldwall")
            a = find(g, "shieldback")
            a.form = f
            g.bullets = {}
            globAt(g, a, a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2)
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
            t.eq(shots(), 0, "form " .. f .. " does not")
        end
        t.ok(Game.causeText({ kind = "shot", who = "shieldback", move = "reflect" }):find("spit back"), "the summary names it")
    end,

    ["an adult Ray's line runs faster, and every line at the difficulty's shot speed"] = function(t)
        local R = Attackers.RAY
        local g = rayFiring(1)
        step(g, R.CHARGE + 0.05)
        t.near(g.rayLines[1].speed, R.SPEED, 1e-9, "a juvenile's")
        g = rayFiring(2)
        step(g, R.CHARGE + 0.05)
        t.near(g.rayLines[1].speed, R.SPEED * R.ADULT, 1e-9, "an adult's")
        g = rayFiring(1)
        g.threatRules.shotSpeed = 1.15
        step(g, R.CHARGE + 0.05)
        t.near(g.rayLines[1].speed, R.SPEED * 1.15, 1e-9, "Sharper Spit")
        local L = g.rayLines[1]
        local y = L.y
        step(g, 0.5)
        t.near(L.y - y, R.SPEED * 1.15 * 0.5, R.SPEED * 0.05, "it moves at it")
    end,

    ["an elder Ray sends a second line behind its first"] = function(t)
        local R = Attackers.RAY
        local g = rayFiring(3)
        step(g, R.CHARGE + 0.05)
        t.eq(#g.rayLines, 1, "the first")
        step(g, R.SECOND - 0.15)
        t.eq(#g.rayLines, 1, "not yet")
        step(g, 0.2)
        t.eq(#g.rayLines, 2, "then the second")
        t.ok(g.rayLines[2].second, "the same volley")
        t.ok(g.rayLines[1].y > g.rayLines[2].y, "behind the first")
        g = rayFiring(2)
        step(g, R.CHARGE + R.SECOND + 0.3)
        t.eq(#g.rayLines, 1, "an adult sends one")
    end,

    ["the new attacks run more at once as the dives grow, into endless"] = function(t)
        local function cap(n) return Attackers.liveCap({ spec = Waves.build(n) }) end
        t.eq(cap(8), 1, "wave 8: one")
        t.eq(cap(9), 2, "from wave 9: two")
        t.ok(cap(16) > cap(12), "more in endless")
        -- Two Chains at once at wave 9.
        local g, D = chaining(1)
        t.ok(D)
        g.chainJellyTimer = 0
        step(g, DT * 2)
        local chains = {}
        for _, a in ipairs(g.aliens) do if a.state == "chaindrift" then chains[a.drift] = true end end
        local n = 0
        for _ in pairs(chains) do n = n + 1 end
        t.eq(n, 2, "a second chain drifting")
    end,

    ["a Ray waits until every line has passed the creature"] = function(t)
        local g = themed(9, nil, 0)
        g.rayTimer = math.huge
        step(g, 6)
        local _, py = centre(g)
        g.rayLines = { { y = py - 120, hit = false, speed = 0 } }        -- (one still coming)
        g.rayTimer = 0
        step(g, DT)
        local charging = false
        for _, a in ipairs(g.aliens) do charging = charging or (a.rayT ~= nil) end
        t.ok(not charging, "not while a line is still to reach it")
        g.rayLines = { { y = py + 200, hit = true, speed = 0 } }         -- (one gone by)
        g.rayTimer = 0
        step(g, DT)
        charging = false
        for _, a in ipairs(g.aliens) do charging = charging or (a.rayT ~= nil) end
        t.ok(charging, "a second volley once it has passed")
    end,

    ["a themed wave's clocks quicken wave by wave, and in endless"] = function(t)
        t.eq(Waves.themePace(10), 1, "its depth's first themed wave: as set")
        t.ok(Waves.build(11, "pack").coil < Waves.build(10, "pack").coil, "the second sooner")
        t.ok(Waves.build(14, "pack").coil < Waves.build(11, "pack").coil, "sooner in endless")
        t.ok(Waves.build(7, "vents").vents.every < Waves.build(6, "vents").vents.every, "the vents too")
        t.ok(Waves.build(11, "convoy").convoy.pace < 1, "the carriers too")
        t.eq(Waves.build(6, "convoy").convoy.n, 2, "as many carriers")
        -- The theme's own table is never changed.
        local before = Waves.THEMES.vents.by[2].vents.every
        Waves.build(14, "vents")
        t.eq(Waves.THEMES.vents.by[2].vents.every, before, "its table kept")
    end,
}
