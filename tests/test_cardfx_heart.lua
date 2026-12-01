-- The Heart's new cards (cardfx.lua; the card set, phase D, D9): one big
-- pulse every few seconds (R2: an area pulse hits for at most 1.0 at I).
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Arsenal = require("arsenal")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.pickups, g.budgetLeft = {}, {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    Traits.onDash(g)                                -- (the arsenal's state)
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function run(fn, seconds) for _ = 1, math.ceil(seconds / DT) do fn() end end

local function spores(g) local n = 0; for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end; return n end

local function heart(fn) H.withPart("HEART", true, fn) end

return {
    ["Anemone Seed: every 12 s an anemone stings 8 s (12 from II): a hit and a poison stack; III's grow on deaths"] = function(t)
        heart(function()
            t.eq(Arsenal.T.anemone.life[2], 12)
            local g = with("anemone", 3)
            run(function() Arsenal.tick(g, DT) end, 12.05)
            local an = g.arsenal.anemones[1]
            t.ok(an, "planted")
            local a = fish(g, an.x + 30, an.y, 500)
            run(function() Arsenal.tick(g, DT) end, 0.1)
            t.ok(a.hp < 500 and (a.venomStacks or 0) >= 1, "a hit and a poison stack")
            local life = an.life
            local d = fish(g, an.x, an.y + 20, 1)
            d.dead = true
            CardFx.heartKill(g, d)
            t.near(an.life, life + 2, 1e-9, "III: a death near it adds 2 s")
        end)
    end,

    ["Vampire Squid: every 12 s (10 from II) a cloak: 2 s untouchable, poisoning within 120 px; III inks"] = function(t)
        heart(function()
            t.eq(Arsenal.T.vampire_squid.every[3], 10)
            local g = with("vampire_squid", 3)
            local px, py = center(g)
            local a = fish(g, px + 80, py, 500)
            run(function() Arsenal.tick(g, DT) end, 10.05)
            t.ok(g.player.invulnerable >= 1.9, "untouchable")
            t.ok((a.venomStacks or 0) >= 1 and (a.inkT or 0) > 0, "poisoned and inked")
        end)
    end,

    ["Hydrothermal Vent: every 8 s (6 from II); 1.0 an eruption (R2); III corrodes the column to 5 stacks"] = function(t)
        heart(function()
            t.eq(Arsenal.T.hydrothermal_vent.dps, 1, "1.0 over its 1 s eruption")
            local g = with("hydrothermal_vent", 3)
            local px, py = center(g)
            local a = fish(g, px, py - 200, 500)
            run(function() Arsenal.tick(g, DT) end, 6.05)
            run(function() Arsenal.tick(g, DT) end, 1.05)
            t.near(500 - a.hp, g.stats.damage, 0.15 * g.stats.damage, "about one hit's worth")
            t.eq(a.corrodeStacks, 5)
        end)
    end,

    ["Acid Rain: every 10 s (8 from II) on the thickest school: 3 corrode stacks and a hit; III leaves pools"] = function(t)
        heart(function()
            local g = with("acid_rain", 3)
            local school = {}
            for k = 1, 4 do school[k] = fish(g, 300 + k * 20, 150, 500) end
            local lone = fish(g, 800, 400, 500)
            local n0 = #g.trait.pools
            run(function() CardFx.heartTick(g, DT) end, 8.05)
            t.ok(school[2].corrodeStacks == 3 and school[2].hp < 500, "the school")
            t.eq(lone.hp, 500, "not the lone fish")
            t.eq(#g.trait.pools, n0 + 1, "III: a pool")
        end)
    end,

    ["Flare Gland: every 6 s (5 from II) a flash hits every fish; III paralyses them 0.5 s"] = function(t)
        heart(function()
            t.eq(Arsenal.T.flare_gland.every[3], 5)
            t.eq(Arsenal.T.flare_gland.dmg[3], 1, "R2")
            local g = with("flare_gland", 3)
            local a = fish(g, 100, 100, 500)
            run(function() Arsenal.tick(g, DT) end, 5.05)
            t.ok(a.hp < 500 and (a.para or 0) > 0)
        end)
    end,

    ["Leviathan's Call: every 10 s (8 from II) bites the column above; III eats wounded fish whole"] = function(t)
        heart(function()
            t.eq(Arsenal.T.leviathans_call.every[3], 8)
            local g = with("leviathans_call", 3)
            local px, py = center(g)
            local wounded = fish(g, px, py - 200, 1000)
            wounded.hp = 600
            local healthy = fish(g, px + 10, py - 300, 1000)
            run(function() Arsenal.tick(g, DT) end, 8.05)
            t.ok(wounded.dead or wounded.hp <= 0, "eaten whole")
            t.ok(not healthy.dead and healthy.hp < 1000, "bitten")
        end)
    end,

    ["Hatchery: every 15 s, 2 hatchlings (3 from II), not each wave; III's split into 2 spores when done"] = function(t)
        heart(function()
            local g = with("hatchlings", 3)
            Arsenal.onWaveStart(g)
            t.eq(#g.arsenal.hatch, 0, "none at the wave's start")
            run(function() CardFx.heartTick(g, DT) end, 15.05)
            t.eq(#g.arsenal.hatch, 3)
            local h = g.arsenal.hatch[1]
            g.arsenal.hatch = { h }                    -- (one: a fish takes one hatchling's bite a tick)
            h.bites = 1
            local a = fish(g, h.x, h.y, 500)
            Arsenal.tick(g, DT)
            t.ok(a.hp < 500)
            t.eq(spores(g), 2, "split into 2 spores")
        end)
    end,

    ["Spore Storm: every 4 s (3 from II) a ring of 8 spores; III's ring that kills 3 fires another"] = function(t)
        heart(function()
            local g = with("spore_storm", 3)
            run(function() CardFx.heartTick(g, DT) end, 3.05)
            t.eq(spores(g), 8)
            local ring = g.bullets[1].ring
            for _ = 1, 3 do
                g.hitGlob = { spore = true, ring = ring }
                CardFx.heartKill(g, fish(g, 300, 200, 1))
            end
            g.hitGlob = nil
            t.eq(spores(g), 16, "three kills: another ring")
        end)
    end,

    ["Maelstrom: every 10 s, grinds 1.0 over its life (3 s, 4 from II); III inks what it holds"] = function(t)
        heart(function()
            t.eq(Arsenal.T.maelstrom.life[3], 4)
            local g = with("maelstrom", 3)
            local a = fish(g, 300, 150, 500)
            fish(g, 320, 160, 500)
            run(function() Arsenal.tick(g, DT) end, 10.05)
            t.eq(#g.arsenal.maelstroms, 1)
            run(function() Arsenal.tick(g, DT) end, 4.1)
            t.near(500 - a.hp, g.stats.damage, 0.1 * g.stats.damage, "1.0 over its life")
            t.ok((a.inkT or 0) > 0, "III inks")
        end)
    end,

    ["Pounding Heart: every 6 s (5 from II) a beat; a dash bite in its second hits triple; III refunds the dash"] = function(t)
        heart(function()
            local g = with("pounding_heart", 3)
            t.eq(CardFx.beatMul(g), 1, "no beat yet")
            run(function() CardFx.heartTick(g, DT) end, 5.05)
            t.eq(CardFx.beatMul(g), 3, "the beat")
            g.dashCharges, g.dashRegen = g.stats.dashCharges - 1, { g.stats.dashCooldown }
            CardFx.beatBit(g, 0, 0)
            t.ok((g.dashRegen[1] or 0) <= 1e-9, "III: the dash back")
            g.dashRegen = { g.stats.dashCooldown }
            CardFx.beatBit(g, 0, 0)
            t.near(g.dashRegen[1], g.stats.dashCooldown, 1e-9, "once a beat")
            g.run.time = g.run.time + 1.1
            t.eq(CardFx.beatMul(g), 1, "a second only")
        end)
    end,

    ["Reef Heart: every 10 s (8 from II) a pulse hurts fish within 160 px and wipes shots; III swallows them for shells"] = function(t)
        heart(function()
            t.eq(Arsenal.T.reef_heart.every[3], 8)
            local g = with("reef_heart", 3)
            local px, py = center(g)
            g.shellCharges = 0
            g.bullets = { { x = px + 40, y = py, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 },
                { x = px - 60, y = py, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 } }
            run(function() Arsenal.tick(g, DT) end, 8.05)
            t.eq(#g.bullets, 0)
            t.eq(g.shellCharges, 2, "two shells")
        end)
    end,

    ["Coral Heart: every 20 s (16 from II) a coral layer above the rest, one at a time; III's crack throws spines"] = function(t)
        heart(function()
            local g = with("coral_heart", 3)
            g.shields = g.stats.shieldMax
            run(function() CardFx.heartTick(g, DT) end, 16.05)
            t.eq(g.shields, g.stats.shieldMax + 1, "a coral layer over the full set")
            run(function() CardFx.heartTick(g, DT) end, 16.05)
            t.eq(g.shields, g.stats.shieldMax + 1, "one at a time")
            g.shields = g.shields - 1
            Traits.onCrack(g)
            t.ok(g.arsenal.ring >= 8, "III: spines")
            t.eq(g.cardfx.coral, nil, "the coral is gone")
        end)
    end,

    ["not live, the old Heart numbers stand"] = function(t)
        H.withOld(function()
            t.eq(Arsenal.T.hydrothermal_vent.dps, 3)
            t.eq(Arsenal.T.maelstrom.life[3], 5)
            t.eq(Arsenal.T.hatchlings.n[3], 4)
        end)
    end,
}
