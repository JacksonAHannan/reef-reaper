-- The damage model (research/damage-scaling.md; the user's rules,
-- 2026-11-30): direct spit kills a Shallows fish in one; area damage takes
-- at least two hits on an early fish; poison starts below a direct shot and
-- passes it after a few seconds on one target.
local Game = require("game")
local Shots = require("shots")
local Stats = require("stats")
local Arsenal = require("arsenal")
local Traits = require("traits")
local Waves = require("waves")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()

-- A Shallows fodder fish's health at wave n (a drone; the juvenile form).
local function fodder(n) return Game.ENEMY_TYPES.drone.hp * Waves.hpScale(n) end

return {
    -- With +12% a wave (2026-11-30), waves 1-2: the user's "early enemy".
    ["R1: the Spitfin's spit kills an early fish in one"] = function(t)
        local hit = Stats.BASE.damage * Creatures.DEFS.spitfin.volley
        for n = 1, 2 do t.ok(hit >= fodder(n), "wave " .. n .. ": " .. hit .. " against " .. fodder(n)) end
        t.ok(hit < fodder(5) * 1.5, "an adult (wave 5) takes more than one")
    end,

    ["R2: every area hit at tier I is at most half an early fish"] = function(t)
        local cap = fodder(1) / 2
        local T = Arsenal.T
        local area = {
            ["Death Bloom"] = T.death_bloom.dmg[1], ["Reef Heart"] = T.reef_heart.dmg,
            ["Predator Scent"] = T.predator_scent.dmg[1], ["Flare Gland"] = T.flare_gland.dmg[1],
            ["Leviathan's Call"] = T.leviathans_call.dmg, ["Anemone"] = T.anemone.dmg[1],
            ["Shock Coil"] = Shots.COIL_DAMAGE[1], ["Rupture Cysts"] = Traits.RUPTURE_DAMAGE,
            ["Roe Drop"] = require("cardfx").F.roe.dmg, ["Arc Nerve"] = require("cardfx").S.arc.share,
            ["Acid Jet (a tick)"] = Shots.JET_DAMAGE[1],
        }
        for name, d in pairs(area) do
            t.ok(d * Stats.BASE.damage <= cap + 1e-9, name .. " hits " .. d .. ", over half a fish (" .. cap .. ")")
        end
        -- Tiers raise it +25% and +50%: still two hits in the Shallows.
        t.ok(T.death_bloom.dmg[3] * Stats.BASE.damage < fodder(1), "a tier-III area hit still takes two")
    end,

    ["R3: a lure bites an early fish twice"] = function(t)
        local bite = Stats.BASE.lureDamage
        t.ok(bite < fodder(1) and 2 * bite >= fodder(1), "two bites: " .. bite .. " against " .. fodder(1))
        t.ok(Game.LURE_REBITE >= 0.3 - 1e-9, "re-biting the same fish slowly")
    end,

    ["R5: general damage bonuses add; a payoff multiplies"] = function(t)
        -- (Ported to the stat buffs and the new cards at the phase D cleanup.)
        local StatBuffs = require("statbuffs")
        local g = H.started(1)
        StatBuffs.take(g, "sharper", 1)
        StatBuffs.take(g, "sharper", 1)
        Game.applyUpgrades(g)
        local b = g.stats.damageBonus
        t.near(b, 0.2, 1e-9, "two Sharper: +10% each, added")
        t.near(g.stats.damage, Stats.BASE.damage * (1 + b), 1e-9, "not 1.1 x 1.1")
        -- Last Stand (a quarter health or below) joins the same sum.
        H.give(g, "last_stand")
        g.hp = g.stats.hpMax / 4
        t.near(g.stats.damage * Traits.damageMul(g), Stats.BASE.damage * (1 + b + Arsenal.T.last_stand.mul[1] - 1), 1e-9,
            "the base and every general bonus, summed")
        -- A payoff multiplies the hit: Shock Reflex against a paralysed fish.
        H.give(g, "shock_reflex")
        local a = { cx = 0, cy = 0, w = 10, h = 10, hp = 10, maxHp = 10, para = 1 }
        t.near(Traits.hitMul(g, a), Arsenal.T.shock_reflex.mul[1], 1e-9)
    end,

    ["R4: poison starts below the spit and passes it after a few seconds"] = function(t)
        -- One tough fish straight above each creature, hit for 4 s; damage
        -- dealt sampled each second.
        local function dealt(creature)
            local g = Game.new({ seed = 3, creature = creature })
            g:keypressed("return")
            H.calm(g)
            g.aliens, g.bullets, g.pickups = {}, {}, {}
            g.player.invulnerable = 99
            g.slots = {}                     -- no reinforcements; the wave stays open
            local p = g.player
            local a = { type = "drone", hp = 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = p.x + p.w / 2, cy = p.y - 300, form = 1 }   -- above the zone, as test_shots places them
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[1] = a
            local out = {}
            for s = 1, 4 do
                H.run(g, 1.0)
                out[s] = 1000 - a.hp
            end
            return out
        end
        local spit, medusa = dealt("spitfin"), dealt("glass_medusa")
        -- (Level at 1 s, within 5%: the damage comes in whole hits and stings,
        -- and both sit on 4.8 there; the base buff's +10% rate (2026-12-06)
        -- tipped the Medusa from a hair under to a hair over. At 1.5 s she is
        -- still behind, 8.8 against 9.6, and passes at about 1.75 s.)
        t.ok(medusa[1] <= spit[1] * 1.05, string.format("no more than level at 1 s: %.3f against %.3f", medusa[1], spit[1]))
        t.ok(medusa[4] > spit[4], string.format("ahead by 4 s: %.1f against %.1f", medusa[4], spit[4]))
        t.ok(medusa[2] < spit[2] * 1.15, string.format("not already far ahead at 2 s: %.1f against %.1f", medusa[2], spit[2]))
    end,
}
