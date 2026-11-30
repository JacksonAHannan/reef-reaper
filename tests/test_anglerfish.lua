-- The Anglerfish: no globs; a ring of glowing lures orbits it (the user,
-- 2026-11-29: "an orbital circle around him to damage enemies"), biting
-- fish, drawing loose ones in and swallowing enemy shots.
local Game = require("game")
local Upgrades = require("upgrades")
local Stats = require("stats")
local Items = require("items")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function started(creature)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "anglerfish")
    g:keypressed("return")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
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
    ["a ring of six lures orbits the creature, evenly spaced"] = function(t)
        local g = started()
        g:update(DT, {})
        t.eq(#g.lures, 6)
        local cx, cy = center(g)
        for k, L in ipairs(g.lures) do
            local d = math.sqrt((L.x - cx) ^ 2 + (L.y - cy) ^ 2)
            t.near(d, g.stats.lureOrbit, 1e-6, "lure " .. k .. " at lureOrbit from the centre")
        end
        local a1 = math.atan2(g.lures[1].y - cy, g.lures[1].x - cx)
        local a2 = math.atan2(g.lures[2].y - cy, g.lures[2].x - cx)
        local gap = (a2 - a1) % (2 * math.pi)
        t.near(gap, 2 * math.pi / 6, 1e-6, "a sixth of the circle apart")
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
        local g = started()
        g.fireCooldown = 0
        H.run(g, 0.5)
        for _, b in ipairs(g.bullets) do t.ok(b.owner ~= "player", "no globs") end
    end,

    ["other creatures have no lure"] = function(t)
        local g = started("spitfin")
        g:update(DT, {})
        t.eq(#g.lures, 0)
    end,

    ["shared cards feed the lure for the anglerfish"] = function(t)
        local d = Stats.derive(Stats.BASE, Upgrades.modifiers({ rapid_fire = 1, heavy_rounds = 1, velocity = 1 }, "anglerfish"))
        t.near(d.lureSpin, Stats.BASE.lureSpin * 1.35, 1e-12,
            "Frenzied Glands spin it faster, and Bone Spit no longer slows it")
        t.near(d.lureDamage, Stats.BASE.lureDamage + 1.5, 1e-12,
            "Bone Spit makes it bite harder, and Frenzied Glands no longer soften it")
        t.near(d.lureOrbit, Stats.BASE.lureOrbit * 1.3, 1e-12, "Jet Gills widen its circle")
        t.near(d.fireCooldown, Stats.BASE.fireCooldown, 1e-12, "and nothing goes to globs")
    end,

    -- The balance pass (2026-11-29): with only its ring it had to hug a boss
    -- to hurt it. Now it casts a lure at prey beyond the ring.
    ["the Anglerfish casts a lure at a fish beyond its ring"] = function(t)
        local g = started()
        local x, y = center(g)
        local far = { type = "drone", hp = 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = x, cy = y - 200, form = 1 }                   -- beyond the 76 px ring, inside the cast's reach
        far.x, far.y = far.cx - far.w / 2, far.cy - far.h / 2
        g.aliens = { far }
        local cast, bite = false, nil
        for _ = 1, math.ceil(0.6 / DT) do
            g:update(DT, {})
            cast = cast or H.hasEvent(g, "lurecast") ~= nil
            if not bite and far.hp < 50 then bite = 50 - far.hp end
        end
        t.ok(cast, "a lure was cast")
        t.near(bite, g.stats.lureDamage * Game.LURE_CAST.MUL, 1e-9, "it bit for LURE_CAST.MUL lure bites")
        t.eq(g.lureCast, nil, "and swam back to the ring")
        local lx, ly = g.lures[1].x - x, g.lures[1].y - y
        t.near(math.sqrt(lx * lx + ly * ly), g.stats.lureOrbit, 1, "the ring is whole again")
    end,

    ["a fish out of reach is not cast at, and other creatures' lures never cast"] = function(t)
        local g = started()
        local x, y = center(g)
        local far = { type = "drone", hp = 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = x, cy = y - Game.LURE_CAST.RANGE - 80, form = 1 }
        far.x, far.y = far.cx - far.w / 2, far.cy - far.h / 2
        g.aliens = { far }
        H.run(g, 1.5)
        t.eq(far.hp, 50, "beyond the cast's range")
        local s = started("spitfin")
        H.giveItem(s, "lantern_bulb")
        s.fireCooldown = math.huge
        local sx, sy = center(s)
        local prey = { type = "drone", hp = 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = sx, cy = sy - 200, form = 1 }
        prey.x, prey.y = prey.cx - prey.w / 2, prey.cy - prey.h / 2
        s.aliens = { prey }
        local cast = false
        for _ = 1, math.ceil(1.5 / DT) do
            s:update(DT, {})
            cast = cast or H.hasEvent(s, "lurecast") ~= nil
        end
        t.ok(not cast, "Lantern Bulb lures circle but do not cast")
        t.eq(prey.hp, 50)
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
        t.eq(#g.lures, #plain.lures + 2, "two more at II")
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
        local c = require("creatures").get("anglerfish")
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
