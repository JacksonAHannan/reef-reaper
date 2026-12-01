-- Phase 2 (research/items-design.md): the 16 new items, each doing its job.
local Game = require("game")
local Items = require("items")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A started run with items given, then a quiet scene.
local function run(items, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- One volley from the creature's maw, through the real addGlob.
local function volley(g)
    g.fireCooldown = 0
    g:update(DT, {})
    g.fireCooldown = math.huge
end

local function globs(g)
    local out = {}
    for _, b in ipairs(g.bullets) do if b.owner == "player" then out[#out + 1] = b end end
    return out
end

local function shotAt(g, x, y)
    local b = { x = x - 4, y = y - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
    g.bullets[#g.bullets + 1] = b
    return b
end

local function enemyShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end

-- Run, counting the events of a kind over every tick.
local function runCounting(g, seconds, kind, input)
    local n = 0
    for _ = 1, math.floor(seconds / DT + 0.5) do
        g:update(DT, input or {})
        for _, e in ipairs(g.events) do if e.kind == kind then n = n + 1 end end
    end
    return n
end

return {
    ["the 16 new items are defined, with a text for each tier"] = function(t)
        local ids = { "seeker_barbs", "brood_sacs", "rebound", "arc_nerve", "caustic_burst", "ghostwater", "eel_wave",
            "orbit_eggs", "remora", "pilot_fish", "bait_ball", "cleaner_shrimp", "death_roll", "blood_in_the_water",
            "thrashing_jaw", "cold_light" }
        for _, id in ipairs(ids) do
            local def = Items.DEFS[id]
            t.ok(def, id)
            t.eq(#def.text, 3, id)
            t.ok(def.tags and #def.tags >= 1, id .. " tags")
        end
    end,

    -- Glob modifiers -------------------------------------------------------------
    ["Seeker Barbs: a glob curves to a fish off its line"] = function(t)
        local g = run({ "seeker_barbs" })
        H.upgrade(g, "seeker_barbs"); H.upgrade(g, "seeker_barbs")   -- III: hunting hard (I only curves gently)
        H.calm(g); g.aliens, g.bullets = {}, {}
        local x, y = center(g)
        local a = fish(g, x + 160, y - 300, 10)
        volley(g)
        H.run(g, 0.25)
        local b = globs(g)[1]
        t.ok(b and b.vx > 0, "it turned toward the fish")
        H.run(g, 1)
        t.ok(a.hp < 10, "and hit it")
    end,

    ["Rebound: a glob bounces off the top, once at I"] = function(t)
        local g = run({ "rebound" })
        volley(g)
        local b = globs(g)[1]
        H.run(g, 1.3)
        t.ok(b.vy > 0, "it came back down")
        t.eq(b.mods.bounces, 0, "its one bounce spent")
    end,

    -- Familiars -------------------------------------------------------------------
    ["Remora: it spits at the nearest fish, for any creature"] = function(t)
        local g = run({ "remora" }, "harpoon_eel")
        local x, y = center(g)
        local a = fish(g, x + 120, y - 240, 10)
        local spits = runCounting(g, 1.7, "remora")
        t.ok(spits >= 2, "spits: " .. spits)
        t.ok(a.hp < 10, "and hits")
    end,

    ["Pilot Fish: it blocks a shot, then rests"] = function(t)
        local g = run({ "pilot_fish" })
        H.run(g, 1)
        local pf = g.familiars.pilot
        shotAt(g, pf.x, pf.y)
        g:update(DT, {})
        t.eq(enemyShots(g), 0, "blocked")
        t.near(pf.t, Items.PILOT_EVERY[1] - DT, 0.02, "resting")
        shotAt(g, pf.x, pf.y)
        g:update(DT, {})
        t.eq(enemyShots(g), 1, "not while resting")
    end,

    ["Bait Ball: three fish circle you and nip"] = function(t)
        local g = run({ "bait_ball" })
        g:update(DT, {})
        local bb = g.familiars.bait
        t.eq(#bb.fish, 3)
        local f1 = bb.fish[1]
        local a = fish(g, f1.x, f1.y, 10)
        g:update(DT, {})
        t.ok(a.hp < 10, "nipped")
        H.upgrade(g, "bait_ball")
        g:update(DT, {})
        t.eq(#g.familiars.bait.fish, 4, "four at II")
    end,

    ["Thrashing Jaw: the Jaw strikes twice, three times at III"] = function(t)
        local function strikes(tier)
            local g = run({ "thrashing_jaw" }, "moray")
            for _ = 2, tier do H.upgrade(g, "thrashing_jaw") end
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            g.bombCharges = 1
            return runCounting(g, 1.5, "jawbite", { bomb = true })
        end
        t.eq(strikes(1), 2)
        t.eq(strikes(3), 3)
    end,

    ["Cold Light: the Jaw freezes every fish"] = function(t)
        local g = run({ "cold_light" }, "moray")
        local a, b = fish(g, 200, 150, 10), fish(g, 700, 250, 10)
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(a.para and a.para > 0.9 and b.para and b.para > 0.9, "both frozen")
        t.ok(H.hasEvent(g, "coldlight"))
    end,
}
