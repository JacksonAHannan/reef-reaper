-- Phase 3c: starting creatures, their pools, and the Harpoon Eel.
local Game = require("game")
local Creatures = require("creatures")
local Upgrades = require("upgrades")
local Items = require("items")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function eel(seed)
    local g = Game.new({ seed = seed or 1 })
    g:setCreature("harpoon_eel")
    g:keypressed("return")
    return g
end

local function drone(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 1, w = 33, h = 30, state = "cruise", cx = cx, cy = cy, vx = 0, vy = 0 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function quiet(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 0
    return g
end

return {
    ["every creature is complete and its art exists"] = function(t)
        local chunk = assert(loadfile((love.filesystem.getSource():gsub("[/\\]+$", ""):match("^(.*)[/\\][^/\\]+$") or ".") .. "/assets/sprites/manifest.lua"))
        local manifest = chunk()
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.DEFS[id]
            t.ok(c and type(c.name) == "string" and type(c.blurb) == "string", id)
            -- Its own art, or a named stand-in until that art exists.
            local art = manifest[c.art] and c.art or c.fallbackArt
            t.ok(art and manifest[art] and manifest[art].anims.idle, id .. " art " .. tostring(c.art))
            t.ok(c.weapon == "glob" or c.weapon == "none", id .. " weapon")
            t.ok(c.jaw == "launch" or c.jaw == "gorge", id .. " jaw")
        end
        t.eq(Creatures.cycle("spitfin", 1), "harpoon_eel")
        t.eq(Creatures.cycle("harpoon_eel", 1), "moray")
        t.eq(Creatures.cycle("moray", 1), "glass_medusa")
        t.eq(Creatures.cycle("glass_medusa", 1), "deepshell")
        t.eq(Creatures.cycle("deepshell", 1), "anglerfish")
        t.eq(Creatures.cycle("anglerfish", 1), "spitfin", "wraps round")
        t.eq(Creatures.cycle("spitfin", -1), "anglerfish")
    end,

    ["the creature is chosen between runs only"] = function(t)
        local g = Game.new({ seed = 1 })
        t.eq(g.creatureId, "spitfin", "the Spitfin by default")
        t.ok(g:setCreature("harpoon_eel"))
        g:keypressed("return")
        t.eq(g.creatureId, "harpoon_eel")
        t.ok(not g:setCreature("spitfin"), "not mid-run")
        t.ok(not g:setCreature("nonsense"))
    end,

    ["the Harpoon Eel starts with two dash charges and no guns"] = function(t)
        local g = quiet(eel())
        t.eq(g.stats.dashCharges, 2); t.eq(g.dashCharges, 2)
        g.fireCooldown = 0
        H.run(g, 1.0)
        t.eq(H.count(g, "player"), 0, "it never fires")
    end,

    ["every eel dash ends in a burst"] = function(t)
        local g = quiet(eel())
        local p = g.player
        local endX = p.x + p.w / 2 - Stats.BASE.dashDistance
        local cy = p.y + p.h / 2
        local nearEnd = drone(g, endX, cy - 70, 2)                -- off the path, inside the burst
        local farAway = drone(g, endX - 300, cy - 70, 2)
        g:update(DT, { moveX = -1, dash = true })
        local burst
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do
            g:update(DT, {})
            burst = burst or H.hasEvent(g, "dashburst")
        end
        t.ok(burst, "a burst at the end of the dash")
        t.ok(not burst.gorge)
        t.ok(not H.contains(g.aliens, nearEnd), "a 2 HP fish inside the burst dies")
        t.ok(H.contains(g.aliens, farAway), "one outside it does not")
    end,

    ["the eel's Jaw primes a gorge: a much bigger burst"] = function(t)
        local g = quiet(eel())
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(g.gorgeReady, "primed"); t.eq(g.bombCharges, 0)
        t.ok(H.hasEvent(g, "gorge"))
        g:update(DT, { bomb = true })
        t.eq(g.bombCharges, 0, "a second press does nothing")
        local p = g.player
        local endX = p.x + p.w / 2 - Stats.BASE.dashDistance
        local wide = drone(g, endX, p.y + p.h / 2 - g.stats.burstRadius * 1.8, 5)
        g:update(DT, { moveX = -1, dash = true })
        local burst
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do
            g:update(DT, {})
            burst = burst or H.hasEvent(g, "dashburst")
        end
        t.ok(burst and burst.gorge, "a gorge burst")
        t.near(burst.radius, g.stats.burstRadius * Game.GORGE_RADIUS, 1e-9)
        t.ok(not H.contains(g.aliens, wide), "it reaches far and hits hard")
        t.ok(not g.gorgeReady, "spent")
    end,

    ["a gorge charge saves the eel in the rescue window"] = function(t)
        local g = quiet(eel())
        g.shields, g.bombCharges = 0, 1
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing")
        local burst = H.hasEvent(g, "dashburst")
        t.ok(burst and burst.gorge, "an immediate gorge burst")
        t.ok(g.player.invulnerable >= 0.9)
        t.eq(g.bombCharges, 0)
    end,

    ["the eel is never offered cards that need guns"] = function(t)
        local provides = Creatures.DEFS.harpoon_eel.provides
        local rng = RNG.new(3)
        for _ = 1, 300 do
            for _, id in ipairs(Upgrades.offer(rng, {}, 3, nil, provides)) do
                t.ok(Upgrades.DEFS[id].needs ~= "glob", "offered " .. id)
            end
            for _, id in ipairs(Items.offer(rng, {}, {}, 3, nil, provides)) do
                t.ok(Items.DEFS[id].needs ~= "glob", "offered trophy " .. id)
            end
        end
        local seen = {}
        for _ = 1, 300 do
            for _, id in ipairs(Upgrades.offer(rng, {}, 3, nil, Creatures.DEFS.spitfin.provides)) do seen[id] = true end
        end
        t.ok(seen.pierce and seen.spread and seen.twin_cannons, "the Spitfin still gets them")
    end,

    ["shared cards are remapped for the eel"] = function(t)
        local B = Stats.BASE
        local s = Stats.derive(B, Upgrades.modifiers({ rapid_fire = 2, velocity = 1 }, "harpoon_eel"))
        t.near(s.dashCooldown, B.dashCooldown * 0.88 ^ 2, 1e-12, "Frenzied Glands: faster dash regrowth")
        t.eq(s.fireCooldown, B.fireCooldown, "not fire rate")
        t.near(s.burstRadius, B.burstRadius * 1.15, 1e-9, "Jet Gills: wider bursts")
        t.eq(Upgrades.nextText({}, "rapid_fire", "harpoon_eel"), Upgrades.DEFS.rapid_fire.alt.harpoon_eel[1])
        t.eq(Upgrades.nextText({}, "rapid_fire", "spitfin"), Upgrades.DEFS.rapid_fire.text[1])
    end,

    ["no stack of upgrades regrows a dash faster than the floor"] = function(t)
        local g = eel()
        H.give(g, "rapid_fire", 5)
        H.give(g, "thrusters", 5)
        t.near(g.stats.dashCooldown, Game.DASH_COOLDOWN_FLOOR, 1e-12)
    end,

    -- The Moray: the Jaw is its main weapon.
    ["the moray spits at half rate, starts with a full Jaw, and its Jaw regrows fast and bites wide"] = function(t)
        local g = Game.new({ seed = 3 })
        g:setCreature("moray")
        g:keypressed("return")
        local B = Stats.BASE
        t.near(g.stats.fireCooldown, B.fireCooldown * 2, 1e-12, "a thin glob at half rate")
        t.near(g.stats.bombKills, B.bombKills * 0.5, 1e-12, "a Jaw charge from 15 kills, not 30")
        t.near(g.stats.jawRadius, B.jawRadius * 1.25, 1e-12, "a 25% wider bite")
        t.eq(g.bombCharges, 3, "it starts the run with all three Jaw charges")
        t.eq(Creatures.get("moray").jaw, "launch")
        t.ok(Creatures.get("moray").provides.glob, "its spit takes the glob cards")
    end,

    ["a moray grows a Jaw charge from 15 kills"] = function(t)
        local g = quiet(Game.new({ seed = 3 }))
        g:setCreature("moray")
        g:keypressed("return")
        quiet(g)
        g.bombCharges, g.bombCharge = 0, 0
        for _ = 1, 15 do
            drone(g, 480, 200, 0.01)
            g.bullets = { { x = 476, y = 190, w = 9, h = 18, owner = "player", vx = 0, vy = 0, damage = 1, pierce = 0 } }
            g:update(DT, {})
        end
        t.eq(g.bombCharges, 1, "15 kills grow one charge")
    end,

    ["shared cards feed the moray's Jaw instead"] = function(t)
        local spit = Upgrades.modifiers({ rapid_fire = 2, heavy_rounds = 1 }, "moray")
        local derived = Stats.derive(Stats.BASE, spit)
        t.near(derived.bombKills, Stats.BASE.bombKills * 0.88 ^ 2, 1e-12, "Frenzied Glands regrow the Jaw sooner")
        t.near(derived.fireCooldown, Stats.BASE.fireCooldown, 1e-12, "not the spit")
        t.near(derived.jawRadius, Stats.BASE.jawRadius * 1.1, 1e-12, "Bone Spit widens the bite")
        t.near(derived.damage, Stats.BASE.damage, 1e-12, "not the spit's damage")
        t.ok(Upgrades.nextText({}, "rapid_fire", "moray"):find("Jaw"), "and the cards say so")
    end,
}
