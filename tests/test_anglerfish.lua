-- The lure ring (Lantern Bulb gives any creature one), and the Anglerfish's
-- aura: no globs; the glow of its lure burns every fish near it, wider and
-- hotter each level (the user, 2026-11-30: "Instead of orbitals, the
-- anglerfish should have an AOE aura type attack"). The lure ring was its
-- kit until then.
local Game = require("game")
local Traits = require("traits")
local Upgrades = require("upgrades")
local Stats = require("stats")
local Items = require("items")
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

    -- Swallowing shots and drawing loose fish in were the base kit's; the
    -- user (playtest notes, 2026-11-29): an instant win so early, fine as an
    -- end state. Warding Lights and Gravity Well give them now.
    ["only Warding Lights' lures swallow the enemy shots they meet"] = function(t)
        local function swallowed(item)
            local g = started()
            if item then H.giveItem(g, item); H.calm(g); g.aliens = {} end
            g.stats.lureSpin = 0
            g:update(DT, {})
            local L = g.lures[1]
            g.bullets = { { x = L.x - 4, y = L.y - 4, w = 8, h = 8, owner = "alien", kind = "pellet", vx = 0, vy = 0 } }
            g:update(DT, {})
            return #g.bullets == 0
        end
        t.ok(not swallowed(nil), "the base lures let shots through")
        t.ok(swallowed("warding_lights"), "Warding Lights' swallow them")
    end,

    ["only Gravity Well's lures draw loose fish in"] = function(t)
        local function gap(item)
            local g = started()
            if item then H.giveItem(g, item); H.calm(g) end
            g.stats.lureSpin = 0
            g:update(DT, {})
            local lx, ly = center(g)
            lx = lx + g.stats.lureOrbit                     -- the lure's place at angle 0
            local loose = { type = "drone", hp = 10, w = 33, h = 30, state = "returning", vx = 0, vy = 0,
                cx = lx + 80, cy = ly, form = 1, slot = g.slots[1] }
            loose.x, loose.y = loose.cx - 16, loose.cy - 15
            g.aliens = { loose }
            local x0 = loose.cx
            g:update(DT, {})
            return x0 - loose.cx
        end
        t.ok(gap("gravity_well") > gap(nil) + 0.5, "drawn in only with Gravity Well")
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
    ["the aura starts 100 px wide, and grows to at most 175"] = function(t)
        local g = started("anglerfish")
        g.level = 1
        t.near(Game.auraReach(g), 100, 1e-6, "from the start")
        g.level = 200
        t.near(Game.auraReach(g), 175, 1e-6, "its old late reach, no further")
    end,

    ["other creatures have no lure"] = function(t)
        local g = started("spitfin")
        g:update(DT, {})
        t.eq(#g.lures, 0)
    end,

    ["shared cards feed the Anglerfish's aura"] = function(t)
        local d = Stats.derive(Stats.BASE, Upgrades.modifiers({ rapid_fire = 1, heavy_rounds = 1, velocity = 1 }, "anglerfish"))
        t.near(d.lureSpin, Stats.BASE.lureSpin * 1.35, 1e-12, "Frenzied Glands: it pulses faster")
        t.near(d.lureDamage, Stats.BASE.lureDamage + 0.2, 1e-12, "Bone Spit: it burns 20% harder")
        t.near(d.lureOrbit, Stats.BASE.lureOrbit * 1.3, 1e-12, "Jet Gills: it reaches wider")
        t.near(d.fireCooldown, Stats.BASE.fireCooldown, 1e-12, "and nothing goes to globs")
    end,

    -- The lures' own items (the user's playtest notes, 2026-11-29: "lots of
    -- ways to upgrade the orbitals, and special items for individual powerful
    -- orbs").
    ["Glow Swarm adds lures to the ring"] = function(t)
        local plain = started()
        local g = started()
        H.giveItem(g, "glow_swarm"); H.upgrade(g, "glow_swarm")
        H.calm(g); g.aliens, g.bullets = {}, {}
        g:update(DT, {})
        plain:update(DT, {})
        -- (A second Light card would add Abyssal Lantern's lure: Light rank 2.)
        local rank = (Traits.rank(g, "LIGHT", 2) and 1 or 0) - (Traits.rank(plain, "LIGHT", 2) and 1 or 0)
        t.eq(#g.lures, #plain.lures + 2 + rank, "two more at II")
    end,

    ["Venom Bulb: a lure's bite poisons, and opens the venom items"] = function(t)
        local g = started()
        H.giveItem(g, "venom_bulb")
        H.calm(g); g.aliens, g.bullets = {}, {}
        g.stats.lureSpin = 0
        local a = fishOnLure(g, 50)
        a.cx, a.cy = g.lures[1].x, g.lures[1].y
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g:update(DT, {})
        t.ok(a.venom and a.venom >= Items.VENOM_BULB_TIME[1] - 0.05, "poisoned")
        local c = require("creatures").get("spitfin")
        t.ok(require("traits").provides(g, c.provides, c.dashBurst).venom, "venom items can be offered")
    end,

    ["Kingly Esca: the first lure is a great orb, reaching farther and biting harder"] = function(t)
        local function bite(king)
            local g = started()
            if king then H.giveItem(g, "king_esca") end
            H.calm(g); g.aliens, g.bullets = {}, {}
            g.stats.lureSpin = 0
            g:update(DT, {})
            local L = g.lures[1]
            -- Just beyond an ordinary lure's reach, within the great orb's.
            local a = { type = "drone", hp = 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = L.x + Game.LURE_HIT + 16 + 10, cy = L.y, form = 1 }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens = { a }
            g:update(DT, {})
            return 50 - a.hp, g.stats.lureDamage
        end
        t.eq(bite(false), 0, "an ordinary lure misses it")
        local d, base = bite(true)
        t.near(d, base * Items.KING_BITE[1], 1e-6, "the great orb bites it, three times as hard")
    end,

    ["Storm Lure arcs to the three nearest fish in reach"] = function(t)
        local g = started()
        H.giveItem(g, "storm_lure")
        H.calm(g); g.aliens, g.bullets = {}, {}
        g.stats.lureSpin = 0
        g:update(DT, {})
        local L
        for _, l in ipairs(g.lures) do if l.storm then L = l end end
        t.ok(L, "one lure crackles")
        local fishes = {}
        for k = 1, 5 do
            -- Above the storm lure, out of every lure's bite, nearer first.
            local a = { type = "drone", hp = 50, w = 20, h = 20, state = "cruise", vx = 0, vy = 0,
                cx = L.x + (k - 3) * 25, cy = L.y - 60 - k * 16, form = 1 }
            if k == 5 then a.cy = L.y - Items.STORM_RANGE - 40 end   -- out of reach
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[#g.aliens + 1] = a
            fishes[k] = a
        end
        g.stormT = 0
        g:update(DT, {})
        local hit = 0
        for k = 1, 5 do if fishes[k].hp < 50 then hit = hit + 1 end end
        t.eq(hit, Items.STORM_JUMPS, "three fish struck")
        t.eq(fishes[5].hp, 50, "not one out of reach")
        t.near(50 - fishes[1].hp, g.stats.lureDamage * Items.STORM_DAMAGE, 1e-6, "for double a lure's bite")
    end,
}
