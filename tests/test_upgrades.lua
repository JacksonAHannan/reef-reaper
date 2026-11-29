-- Phase 3: upgrade definitions, stacking, evolutions and draft offers.
local Upgrades = require("upgrades")
local Stats = require("stats")
local RNG = require("rng")
local Items = require("items")

local function derive(stacks)
    return Stats.derive(Stats.BASE, Upgrades.modifiers(stacks))
end

return {
    ["every upgrade has a name, a rarity and a card text per stack"] = function(t)
        t.eq(#Upgrades.ORDER, 19, "11 original and 8 from the pool expansion's batch 1")
        for _, id in ipairs(Upgrades.ORDER) do
            local def = Upgrades.DEFS[id]
            t.ok(def, "no definition for " .. id)
            t.ok(type(def.name) == "string", id .. " name")
            t.ok(Upgrades.RARITY_WEIGHT[def.rarity], id .. " rarity " .. tostring(def.rarity))
            t.eq(#def.text, Upgrades.MAX_STACKS, id .. " card texts")
        end
    end,

    ["mutation stages follow the stacks"] = function(t)
        local expect = { [0] = 0, 1, 1, 2, 2, 3 }
        for n = 0, 5 do t.eq(Upgrades.stage(n), expect[n], n .. " stacks") end
    end,

    ["stat upgrades scale per stack"] = function(t)
        local s = derive({ rapid_fire = 2, heavy_rounds = 3, velocity = 1, magnet = 5,
            evasive = 2, thrusters = 1, salvager = 2, hull_plating = 3 })
        local B = Stats.BASE
        t.near(s.fireCooldown, B.fireCooldown * 0.87 ^ 2, 1e-12, "rapid fire")
        t.near(s.damage, B.damage + 1.2, 1e-12, "heavy rounds")
        t.near(s.bulletSpeed, B.bulletSpeed * 1.15, 1e-9, "velocity")
        t.eq(s.pickupRadius, B.pickupRadius + 80, "magnet")
        t.near(s.invulnTime, B.invulnTime + 0.5, 1e-12, "evasive")
        t.near(s.moveSpeed, B.moveSpeed * 1.08, 1e-9, "thrusters: speed")
        t.near(s.dashCooldown, B.dashCooldown * 0.9, 1e-12, "thrusters: dash")
        t.near(s.meatMult, 1.4, 1e-12, "gluttony")
        t.eq(s.shieldMax, B.shieldMax + 3, "hull plating")
    end,

    ["spread and twin cannons spit faster on their even stacks"] = function(t)
        local B = Stats.BASE
        t.near(derive({ spread = 1 }).fireCooldown, B.fireCooldown, 1e-12, "odd stack: no change")
        t.near(derive({ spread = 2 }).fireCooldown, B.fireCooldown / 1.1, 1e-12)
        t.near(derive({ spread = 4, twin_cannons = 2 }).fireCooldown, B.fireCooldown / 1.1 ^ 3, 1e-12)
    end,

    ["twin cannons grow spitters and spread widens the fan"] = function(t)
        local barrels = { [0] = 1, 2, 2, 3, 3, 4 }
        local fan = { [0] = 0, 2, 2, 4, 4, 6 }       -- angled globs beside the straight shot
        for n = 0, 5 do
            t.eq(#Upgrades.weapon({ twin_cannons = n }).barrels, barrels[n], "twin " .. n)
            t.eq(#Upgrades.weapon({ spread = n }).fan, fan[n], "spread " .. n)
        end
        local w = Upgrades.weapon({ twin_cannons = 1 })
        t.eq(w.barrels[1] + w.barrels[2], 0, "spitters sit symmetrically")
    end,

    ["evolutions need the maxed mutation and its partner trophy"] = function(t)
        local stacks = { pierce = 5, spread = 5, hull_plating = 5 }
        local w = Upgrades.weapon(stacks, {})
        t.ok(not (w.skewer or w.sporeStorm or w.carapace), "maxed alone does not evolve")
        t.eq(w.pierce, 5)
        t.eq(#w.fan, 6, "Spore Sacs V is a 7-way fan even unevolved")
        local items = { barbed_tongue = true, spore_pod = true, molt_husk = true }
        local w5 = Upgrades.weapon(stacks, items)
        t.ok(w5.skewer and w5.sporeStorm and w5.carapace, "with their partners all three evolve")
        t.eq(w5.pierce, math.huge, "Skewer pierces everything")
        t.ok(not Upgrades.weapon({ pierce = 4 }, items).skewer, "the trophy alone does not evolve a 4-stack")
        t.ok(Upgrades.evolvesNext({ pierce = 4 }, items, "pierce"), "the 5th card evolves with the trophy held")
        t.ok(not Upgrades.evolvesNext({ pierce = 4 }, {}, "pierce"), "but not without it")
        t.ok(not Upgrades.evolvesNext({ rapid_fire = 4 }, items, "rapid_fire"), "Frenzied Glands never evolves")
        t.eq(Upgrades.stage(5, "pierce", stacks, {}), 2, "an unevolved max keeps its stage-2 look")
        t.eq(Upgrades.stage(5, "pierce", stacks, items), 3, "the evolved look")
        t.eq(Upgrades.stage(5, "rapid_fire", { rapid_fire = 5 }, {}), 3)
        for id, def in pairs(Upgrades.DEFS) do
            if def.evolution then
                local partner = Items.DEFS[def.evolution.item]
                t.ok(partner, id .. " has no partner trophy")
                t.eq(partner.partner, id, id .. " partner points back")
            end
        end
    end,

    ["offers are distinct, skip maxed upgrades and replay by seed"] = function(t)
        local stacks = { rapid_fire = 5, pierce = 5 }
        local a, b = RNG.new(9), RNG.new(9)
        for _ = 1, 200 do
            local o = Upgrades.offer(a, stacks, 3)
            t.eq(#o, 3)
            t.ok(o[1] ~= o[2] and o[1] ~= o[3] and o[2] ~= o[3], "duplicate card")
            for _, id in ipairs(o) do
                t.ok(id ~= "rapid_fire" and id ~= "pierce", "offered a maxed upgrade: " .. id)
            end
            local o2 = Upgrades.offer(b, stacks, 3)
            t.eq(table.concat(o, ","), table.concat(o2, ","), "same seed, same cards")
        end
    end,

    ["a reroll shows new cards while others remain"] = function(t)
        local rng = RNG.new(3)
        for _ = 1, 100 do
            local first = Upgrades.offer(rng, {}, 3)
            local second = Upgrades.offer(rng, {}, 3, first)
            for _, id in ipairs(second) do
                for _, old in ipairs(first) do t.ok(id ~= old, "reroll repeated " .. id) end
            end
        end
        -- With only two upgrades left, both still come back.
        local stacks = {}
        for _, id in ipairs(Upgrades.ORDER) do stacks[id] = 5 end
        stacks.magnet, stacks.evasive = 2, 0
        local o = Upgrades.offer(rng, stacks, 3, { "magnet", "evasive" })
        t.eq(#o, 2, "only two cards can be offered")
    end,

    ["rarer upgrades come up less often"] = function(t)
        local rng = RNG.new(77)
        local seen = {}
        for _ = 1, 3000 do
            for _, id in ipairs(Upgrades.offer(rng, {}, 3)) do seen[id] = (seen[id] or 0) + 1 end
        end
        t.ok(seen.rapid_fire > seen.pierce, "common beats rare")
        t.ok(seen.pierce > seen.twin_cannons, "rare beats epic")
    end,
}
