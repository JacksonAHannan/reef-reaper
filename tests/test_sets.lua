-- Phase 4 (research/items-design.md): tag sets. Three items sharing a tag
-- grant the tag's set bonus.
local Game = require("game")
local Traits = require("traits")
local Items = require("items")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function run(items)
    local g = Game.new({ seed = 7 })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 0
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- Three real items that share each tag (and work for the Spitfin).
local SETS = {
    ACID = { "rapid_fire", "heavy_rounds", "velocity" },
    BITE = { "razor_fins", "second_stomach", "barracuda_fang" },
    CHITIN = { "hull_plating", "molt_husk", "plated_hide" },
    MEAT = { "gorge", "lure_light", "cleaner_shrimp" },
    FRENZY = { "blood_frenzy", "feeding_frenzy", "razor_fins" },
    SPORE = { "spore_pod", "rupture_cysts", "burst_bladder" },
    VENOM = { "venom_glands", "numbing_barbs", "lamprey_mouth" },
    INK = { "ink_gland", "ghostwater", "evasive" },
    LIGHT = { "lantern_bulb", "seeker_barbs", "cold_light" },
}

return {
    ["three items sharing a tag complete its set, announced once"] = function(t)
        local g = run({ "rapid_fire", "heavy_rounds" })
        t.ok(not Traits.hasSet(g, "ACID"), "two are not enough")
        H.give(g, "velocity")
        t.ok(Traits.hasSet(g, "ACID"), "three are")
        local ev = H.hasEvent(g, "set")
        t.ok(ev and ev.tag == "ACID" and ev.name == "Corrosive Maw", "announced")
        for tag, ids in pairs(SETS) do
            t.ok(Traits.hasSet(run(ids), tag), tag .. " completes")
            t.ok(Traits.SETS[tag] and #Traits.SETS[tag].name > 0, tag .. " is named")
        end
    end,

    ["Corrosive Maw: a hit leaves an acid pool that burns without slowing"] = function(t)
        local g = run(SETS.ACID)
        local x, y = center(g)
        local a = fish(g, x, y - 220, 50)
        g.fireCooldown = 0
        g:update(DT, {})
        g.fireCooldown = math.huge
        H.run(g, 0.4)
        local acid = nil
        for _, p in ipairs(g.trait.pools) do if p.acid then acid = p end end
        t.ok(acid, "a pool")
        -- Bigger and longer since the user's playtest notes (2026-11-29).
        t.eq(acid.r, Traits.ACID_POOL_RADIUS, "56 px wide, not the blood pool's 36")
        t.ok(Traits.ACID_POOL_RADIUS > Items.BLOOD_RADIUS and Traits.ACID_POOL_TIME >= 2.5)
        local hp = a.hp
        H.run(g, 0.3)
        t.ok(a.hp < hp, "it burns")
        t.ok(not a.slowT, "but does not slow")
        H.run(g, 1.5)
        local still = false
        for _, p in ipairs(g.trait.pools) do if p == acid then still = true end end
        t.ok(still, "and still burns 2 s on")
    end,

    ["Apex Jaws: dash bites and the Jaw hit bosses twice as hard"] = function(t)
        t.eq(Traits.bossBiteMul(run(SETS.BITE)), 2)
        t.eq(Traits.bossBiteMul(run({})), 1)
    end,

    ["Living Reef: +1 layer, and a crack stuns the fish around you"] = function(t)
        local g = run(SETS.CHITIN)
        t.eq(g.stats.shieldMax, Stats.BASE.shieldMax + 2 + 1 + 1,
            "Chitinous Layer I (+2), Molt Husk I (+1), and the set's own (+1)")
        local x, y = center(g)
        local near, far = fish(g, x + 100, y - 40, 10), fish(g, x + 400, y - 300, 10)
        g.player.invulnerable = 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.ok(near.para and near.para > 0.9, "stunned")
        t.ok(not far.para, "out of reach")
    end,

    ["Glutton: every 60 meat eaten regrows a layer"] = function(t)
        local g = run(SETS.MEAT)
        g.shields = g.stats.shieldMax - 1
        Traits.onEat(g, 59)
        t.eq(g.shields, g.stats.shieldMax - 1)
        Traits.onEat(g, 1)
        t.eq(g.shields, g.stats.shieldMax, "a layer back")
    end,

    ["Bloodrush: a lapsed chain falls to 3, not 0"] = function(t)
        local g = run(SETS.FRENZY)
        g.chain, g.chainTimer = 6, DT / 2
        g:update(DT, {})
        t.eq(g.chain, 3)
        local p = run({})
        p.chain, p.chainTimer = 6, DT / 2
        p:update(DT, {})
        t.eq(p.chain, 0, "without the set")
    end,

    ["Spore Mother: every 8th kill releases 3 hunting spores"] = function(t)
        local g = run(SETS.SPORE)
        g.trait.sporeKills = Traits.SPORE_EVERY - 1
        Traits.onKill(g, { cx = 300, cy = 200 })
        local spores = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" and b.mods and b.mods.seek then spores = spores + 1 end
        end
        t.eq(spores, Traits.SPORE_COUNT)
    end,

    ["Plague Carrier: poison spreads on its own"] = function(t)
        local g = run(SETS.VENOM)
        local a, b = fish(g, 300, 200, 50), fish(g, 340, 200, 50)
        Game.poison(g, a)
        H.run(g, Traits.PLAGUE_SET_EVERY + 0.1)
        t.ok(b.venom, "spread")
    end,

    ["Phantom: the first hit each wave passes through you"] = function(t)
        local g = run(SETS.INK)
        local shields = g.shields
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.shields, shields, "passed through")
        t.ok(H.hasEvent(g, "phantom"))
        g.player.invulnerable = 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.shields, shields - 1, "the second one lands")
    end,

    ["Abyssal Lantern: one more lure"] = function(t)
        local g = run(SETS.LIGHT)
        local without = run({ "lantern_bulb", "seeker_barbs" })
        t.eq(g.stats.lureCount, without.stats.lureCount + 1)
    end,
}
