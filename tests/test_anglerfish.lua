-- The lure ring (Lantern Bulb gives any creature one), and the Anglerfish's
-- aura: no globs; the glow of its lure burns every fish near it, wider and
-- hotter each level (the user, 2026-11-30: "Instead of orbitals, the
-- anglerfish should have an AOE aura type attack"). The lure ring was its
-- kit until then.
local Game = require("game")
local Traits = require("traits")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run with a lure ring (a Spitfin with Lantern Bulb, not spitting), or
-- the creature named.
local function started(creature)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "spitfin")
    g:keypressed("return")
    if not creature then H.giveItem(g, "lantern_bulb") end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    if not creature then g.fireCooldown = math.huge end
    return g
end

local function fishAt(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- An Anglerfish with Workshop levels, and a card if named.
local function withTree(levels, card)
    local g = Game.new({ seed = 4, creature = "anglerfish" })
    g:setTrees({ anglerfish = levels })
    g:keypressed("return")
    if card then H.giveItem(g, card) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
end

-- A fish parked where the first lure will be after this tick.
local function fishOnLure(g, hp, state)
    g:update(DT, {})                              -- place the lures
    local L = g.lures[1]
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = state or "cruise", vx = 0, vy = 0,
        cx = L.x, cy = L.y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["a lure ring orbits the creature, evenly spaced"] = function(t)
        local g = started()
        g:update(DT, {})
        local n = math.floor(g.stats.lureCount + 0.5)
        t.ok(n >= 2); t.eq(#g.lures, n)
        local cx, cy = center(g)
        for k, L in ipairs(g.lures) do
            local d = math.sqrt((L.x - cx) ^ 2 + (L.y - cy) ^ 2)
            t.near(d, g.stats.lureOrbit, 1e-6, "lure " .. k .. " at lureOrbit from the centre")
        end
        local a1 = math.atan2(g.lures[1].y - cy, g.lures[1].x - cx)
        local a2 = math.atan2(g.lures[2].y - cy, g.lures[2].x - cx)
        local gap = (a2 - a1) % (2 * math.pi)
        t.near(gap, 2 * math.pi / n, 1e-6, "evenly round the circle")
        local L = g.lures[1]
        local x0, y0 = L.x, L.y
        H.run(g, 0.2)
        t.ok(math.abs(g.lures[1].x - x0) + math.abs(g.lures[1].y - y0) > 5, "and it circles")
    end,

    ["the lure bites a fish it touches, at most every LURE_REBITE"] = function(t)
        local g = started()
        local a = fishOnLure(g, 10)
        a.cx, a.cy = g.lures[1].x, g.lures[1].y
        g.stats.lureSpin = 0                          -- hold the lure on the fish
        g:update(DT, {})
        t.near(a.hp, 10 - g.stats.lureDamage, 1e-9, "one bite")
        g:update(DT, {})
        t.near(a.hp, 10 - g.stats.lureDamage, 1e-9, "not again straight away")
        H.run(g, Game.LURE_REBITE + 0.02)
        t.ok(a.hp < 10 - g.stats.lureDamage, "but again after the rebite time")
    end,

    -- The user's playtest notes (2026-11-29): "Orbitals shouldn't one shot
    -- early enemies, it should take two ticks". (Since fish grew more
    -- durable, the same day, it takes as many as its health needs.)
    ["an early fish takes more than one lure bite: as many as its health needs"] = function(t)
        local g = started()
        local hp = Game.ENEMY_TYPES.drone.hp * Game.FORM_HP[1]
        local a = fishOnLure(g, hp)
        a.cx, a.cy = g.lures[1].x, g.lures[1].y
        g.stats.lureSpin = 0
        g:update(DT, {})
        t.ok(not a.dead and a.hp > 0, "one bite leaves it alive")
        local perBite = hp - a.hp
        local bites = 1
        while not (a.dead or a.hp <= 1e-9) and bites < 20 do
            H.run(g, Game.LURE_REBITE + 0.02)
            bites = bites + 1
        end
        t.eq(bites, math.ceil(hp / perBite - 1e-9), "killed on the bite its health needs")
    end,

    ["the anglerfish spits nothing"] = function(t)
        local g = started("anglerfish")
        g.fireCooldown = 0
        H.run(g, 0.5)
        for _, b in ipairs(g.bullets) do t.ok(b.owner ~= "player", "no globs") end
    end,

    ["the Anglerfish has no lure ring now; other creatures neither"] = function(t)
        local a = started("anglerfish")
        a:update(DT, {})
        t.eq(#a.lures, 0, "the Anglerfish: an aura, not lures")
    end,

    ["the Anglerfish's aura burns every fish in reach each pulse, and slows them"] = function(t)
        local g = started("anglerfish")
        local x, y = center(g)
        local near = fishAt(g, x + 40, y - 30, 50)
        local far = fishAt(g, x, y - 260, 50)
        g.auraT = 0
        g:update(DT, {})
        t.near(50 - near.hp, Game.auraBurn(g), 1e-6, "one pulse's burn")
        t.eq(far.hp, 50, "out of reach")
        t.ok((near.slowT or 0) > 0, "and slowed in the glow")
        g:update(DT, {})
        t.near(50 - near.hp, Game.auraBurn(g), 1e-6, "not again until the next pulse")
        H.run(g, Game.AURA.TICK + 0.02)
        t.ok(50 - near.hp > Game.auraBurn(g) * 1.5, "then again")
        t.ok((g.run.damage or {}).aura, "credited to the aura")
    end,

    -- W76: Biting Esca (the Workshop).
    ["Biting Esca: each pulse burns the nearest fish again, x1.5 then x2"] = function(t)
        for n, k in pairs({ [0] = 0, [1] = 1.5, [2] = 2 }) do
            local g = withTree({ angler_lure = n })
            local x, y = center(g)
            local near = fishAt(g, x + 40, y - 20, 500)
            local other = fishAt(g, x - 80, y - 40, 500)
            g.auraT = 0
            g:update(DT, {})
            local burn = Game.auraBurn(g)
            t.near(500 - near.hp, burn * (1 + k), 1e-6, n .. " levels: the nearest")
            t.near(500 - other.hp, burn, 1e-6, n .. " levels: the rest once")
            t.eq(H.hasEvent(g, "escabite") and true or false, n > 0)
        end
        -- The nearest falls to the pulse itself: the next nearest still living.
        local g = withTree({ angler_lure = 2 })
        local x, y = center(g)
        local weak = fishAt(g, x + 30, y - 10, 0.5)
        local next = fishAt(g, x - 70, y - 20, 500)
        g.auraT = 0
        g:update(DT, {})
        t.ok(weak.dead)
        t.near(500 - next.hp, Game.auraBurn(g) * 3, 1e-6)
    end,

    ["Biting Esca burns the nearest boss part again, as hot as the pulse burns a part"] = function(t)
        local Boss = require("boss")
        local dealt = {}
        for n = 0, 2 do
            local g = withTree({ angler_lure = n })
            Game.startBoss(g, "bloom")
            g.boss.entering = 0
            g.aliens, g.bullets = {}, {}
            local part
            for _, p in ipairs(g.boss.list) do
                if not p.dead and not Boss.shielded(g.boss, p) then part = p break end
            end
            local px, py, pw, ph = Boss.box(g.boss, part)
            g.player.x, g.player.y = px + pw / 2 - g.player.w / 2, py + ph + 10
            part.hp = 1e6
            g.auraT = 0
            local cx, cy = center(g)
            local target = Boss.nearestVulnerable(g.boss, cx, cy, Game.auraReach(g))
            target.hp = 1e6
            Game.updateAura(g, DT)
            dealt[n] = 1e6 - target.hp
        end
        t.ok(dealt[0] > 0, "the pulse reaches it")
        t.near(dealt[1], dealt[0] * 2.5, 1e-6, "I: again at 1.5")
        t.near(dealt[2], dealt[0] * 3, 1e-6, "II: again at 2")
    end,

    -- W76: Bright Bait.
    ["Bright Bait: a pulse's fish swim 10, 20, then 30% slower still"] = function(t)
        local function swum(n, shape)
            local g = withTree({ angler_bait = n }, shape)
            local x, y = center(g)
            local a = fishAt(g, x + 40, y - 30, 500)
            g.auraT = 0
            Game.updateAura(g, DT)
            if shape then                                    -- (Shock Coil: the ring reaches it)
                for _ = 1, 30 do require("cardfx").tick(g, DT) end
            end
            return g, a
        end
        for n = 0, 3 do
            local g, a = swum(n)
            if n == 0 then t.eq(a.baitT, nil) else
                t.near(a.baitSpeed, 1 - 0.1 * n, 1e-9, n .. " levels")
                t.near(a.baitT, Game.auraEvery(g) + 0.05, 1e-9, "held until the next pulse")
            end
            t.ok((a.slowT or 0) > 0, "on top of the glow's own slow")
        end
        -- What it does to a swimming fish: its own tick runs that much slower.
        local Swarm = require("swarm")
        local function travelled(n)
            local g, a = swum(n)
            a.vx = 100
            local x0 = a.cx
            Swarm.updateEnemy(g, a, 0.1)
            return a.cx - x0
        end
        local plain = travelled(0)
        t.near(plain, 100 * 0.1 * 0.5, 1e-9, "the glow's half")
        for n = 1, 3 do t.near(travelled(n), plain * (1 - 0.1 * n), 1e-9, n .. " levels") end
        -- Shock Coil's ring is the pulse: what it reaches is slowed by the Bait.
        local _, hit = swum(3, "shock_coil")
        t.near(hit.baitSpeed, 0.7, 1e-9)
    end,

    ["an early fish takes two pulses of the aura"] = function(t)
        local g = started("anglerfish")
        local x, y = center(g)
        local hp = Game.ENEMY_TYPES.drone.hp
        local a = fishAt(g, x + 30, y - 30, hp)
        g.auraT = 0
        g:update(DT, {})
        t.ok(not a.dead and a.hp > 0, "one pulse leaves it alive")
        H.run(g, Game.AURA.TICK + 0.05)
        t.ok(a.dead or a.hp <= 1e-9, "the second kills it")
    end,

    ["the aura grows wider and hotter with every level"] = function(t)
        local g = started("anglerfish")
        g.level = 1
        local r1, b1 = Game.auraReach(g), Game.auraBurn(g)
        g.level = 11
        t.near(Game.auraReach(g), r1 * (1 + 10 * Game.AURA.GROW), 1e-6, "wider")
        t.near(Game.auraBurn(g), b1 * (1 + 10 * Game.AURA.DMG_GROW), 1e-6, "hotter")
        g.level = 200
        t.near(Game.auraReach(g), r1 * Game.AURA.MAX_GROW, 1e-6, "up to a limit")
        t.eq(Game.auraReach(started("spitfin")) > 0, true)
    end,

    -- The owner (2026-11-30): "Anglerfish aura needs to start out bigger".
    -- (and 2026-12-02: "Initial light needs to be both wider ...")
    ["the aura starts 130 px wide, and grows to at most 227"] = function(t)
        local g = started("anglerfish")
        g.level = 1
        t.near(Game.auraReach(g), 130, 1e-6, "from the start")
        g.level = 200
        t.near(Game.auraReach(g), 227.5, 1e-6, "1.75 times, no further")
    end,

    -- The owner (2026-12-02): "... and kill lvl 1 enemies in two ticks"; their
    -- pick, two pulses through wave 2.
    ["at level 1 the glow kills a wave-2 Crown Jelly in two pulses, a wave-1 one not in one"] = function(t)
        local Waves = require("waves")
        local g = started("anglerfish")
        g.level = 1
        local x, y = center(g)
        local w2 = fishAt(g, x + 40, y - 30, 2 * Waves.hpScale(2))
        local w1 = fishAt(g, x - 40, y - 30, 2 * Waves.hpScale(1))
        g.auraT = 0
        g:update(DT, {})
        t.ok(not w2.dead and w2.hp > 0, "the wave-2 fish lives through one")
        t.ok(not w1.dead and w1.hp > 0, "and so does the wave-1 fish")
        H.run(g, Game.AURA.TICK + 0.02)
        t.ok(w2.dead or w2.hp <= 0, "the second pulse kills the wave-2 fish")
        t.ok(w1.dead or w1.hp <= 0, "and the wave-1 fish")
    end,

    ["Quicker Glow: the Anglerfish's attack speed quickens its pulse"] = function(t)
        local StatBuffs = require("statbuffs")
        local Creatures = require("creatures")
        local g = started("anglerfish")
        t.eq(StatBuffs.name(StatBuffs.def("quicker", g)), "Quicker Glow")
        t.ok(StatBuffs.allowed(g, "quicker", Creatures.get("anglerfish").provides, true), "offered, with no spit")
        local s = Game.statsWithBuff(g, "quicker")
        t.near(s.lureSpin, g.stats.lureSpin * 1.10, 1e-9, "10% faster")
        local before = Game.auraEvery(g)
        g.statBuffs = { quicker = 3 }
        Game.applyUpgrades(g)
        t.near(Game.auraEvery(g), before / (1 + 0.10 * 3), 1e-9, "three stacks: 30% faster pulses")
        -- (the Spitfin's is still its spit's)
        local f = started("spitfin")
        t.eq(StatBuffs.name(StatBuffs.def("quicker", f)), "Quicker Spit")
    end,

    ["other creatures have no lure"] = function(t)
        local g = started("spitfin")
        g:update(DT, {})
        t.eq(#g.lures, 0)
    end,

}
