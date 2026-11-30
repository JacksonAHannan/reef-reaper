-- The former mutations as items (research/items-design.md): definitions,
-- each item's fixed effect and twist, the shot pattern, evolutions as pairs.
-- The offers are tests/test_pool.lua.
local Upgrades = require("upgrades")
local Stats = require("stats")
local Items = require("items")

local RARITIES = { common = true, rare = true, epic = true }

local function derive(held, creature)
    local stacks = {}
    for _, id in ipairs(held) do stacks[id] = Upgrades.power(id) end
    return Stats.derive(Stats.BASE, Upgrades.modifiers(stacks, creature))
end

return {
    ["every item has a name, a rarity and one text"] = function(t)
        t.eq(#Upgrades.ORDER, 17, "19 mutations, less Blood Scent and Gluttony")
        for _, id in ipairs(Upgrades.ORDER) do
            local def = Upgrades.DEFS[id]
            t.ok(def, "no definition for " .. id)
            t.ok(type(def.name) == "string", id .. " name")
            t.ok(RARITIES[def.rarity], id .. " rarity " .. tostring(def.rarity))
            t.eq(#def.text, 3, id .. ": a text for each tier")
            for c, alt in pairs(def.alt or {}) do t.eq(#alt, 3, id .. " alt for " .. c) end
        end
        t.eq(Upgrades.DEFS.magnet, nil, "Blood Scent folded into Lure Light")
        t.eq(Upgrades.DEFS.salvager, nil, "Gluttony folded into Gorge")
    end,

    ["an item's power by tier is the old stack count its effects read"] = function(t)
        t.eq(Upgrades.power("rapid_fire", 1), 1); t.eq(Upgrades.power("rapid_fire", 3), 3)
        t.eq(Upgrades.power("venom_glands", 1), 3); t.eq(Upgrades.power("venom_glands", 3), 5)
        t.eq(Upgrades.power("evasive", 2), 6)
    end,

    ["tiers strengthen the stat items, with no downside"] = function(t)
        local B = Stats.BASE
        local function at(id, tier)
            return Stats.derive(Stats.BASE, Upgrades.modifiers({ [id] = Upgrades.power(id, tier) }))
        end
        t.near(at("heavy_rounds", 3).spitDamage, B.spitDamage + 0.5, 1e-12, "Bone Spit III")
        t.near(at("heavy_rounds", 3).fireCooldown, B.fireCooldown, 1e-12, "no slower spit")
        t.eq(at("hull_plating", 3).shieldMax, B.shieldMax + 4, "Chitinous Layer III")
        t.near(at("evasive", 3).invulnTime, B.invulnTime + 2, 1e-12, "Ink Sac III")
        t.near(at("thrusters", 2).moveSpeed, B.moveSpeed * 1.3, 1e-9, "Tail Muscle II")
        local w = Upgrades.weapon({ twin_cannons = 3, spread = 3 })
        t.eq(#w.barrels, 4, "Twin Maws III: four maws")
        t.eq(#w.fan, 6, "Spore Sacs III: a 7-way fan")
        t.eq(#w.barrels + #w.fan, 10, "both at III spit 10: still added")
        t.near(Upgrades.weapon({ pierce = 2 }).globDamage, 1.15, 1e-12, "Barbed Spines II hit 15% harder")
        t.near(Upgrades.weapon({ pierce = 3 }).globDamage, 1.3, 1e-12, "Barbed Spines III hit 30% harder")
    end,

    ["the stat items: a strong effect, no downside"] = function(t)
        local B = Stats.BASE
        local s = derive({ "heavy_rounds" })
        t.near(s.spitDamage, B.spitDamage + 0.2, 1e-12, "Bone Spit: globs 20% harder")
        t.near(s.fireCooldown, B.fireCooldown, 1e-12, "and no slower spit")
        s = derive({ "velocity" })
        t.near(s.bulletSpeed, B.bulletSpeed * 2, 1e-9, "Jet Gills: twice as fast")
        t.near(s.spitDamage, B.spitDamage * 1.2, 1e-12, "and its globs 20% harder")
        t.near(s.moveSpeed, B.moveSpeed, 1e-9, "and you swim as fast")
        s = derive({ "spread" })
        t.near(s.fireCooldown, B.fireCooldown, 1e-12, "Spore Sacs: no slower spit")
        s = derive({ "hull_plating" })
        t.eq(s.shieldMax, B.shieldMax + 2, "Chitinous Layer: +2 layers")
        t.near(s.moveSpeed, B.moveSpeed, 1e-9, "and swim as fast")
        s = derive({ "evasive" })
        t.near(s.invulnTime, B.invulnTime + 1, 1e-12, "Ink Sac: 1 s more safety")
        s = derive({ "thrusters" })
        t.near(s.moveSpeed, B.moveSpeed * 1.2, 1e-9, "Tail Muscle: faster")
        t.near(s.dashCooldown, B.dashCooldown * 0.8, 1e-12, "dashes regrow sooner")
        t.near(s.dashDistance, B.dashDistance, 1e-9, "and go as far")
        s = derive({ "exposed_nerve" })
        -- A general bonus: it adds into damageBonus (the damage law); damage x(1 + it).
        t.near(s.damage * (1 + s.damageBonus), B.damage * 1.2, 1e-12, "Exposed Nerve: +20%")
        t.near(s.invulnTime, B.invulnTime, 1e-12, "and no less safety")
        t.near(derive({ "rapid_fire" }).fireCooldown, B.fireCooldown, 1e-12,
            "Frenzied Glands work while swimming (Traits.spitRate), not as a stat")
    end,

    ["the spit stat items feed the Eel, the Moray and the Anglerfish instead"] = function(t)
        local B = Stats.BASE
        local s = derive({ "rapid_fire", "velocity" }, "harpoon_eel")
        t.near(s.dashCooldown, B.dashCooldown * 0.7, 1e-12, "Eel: Glands regrow the dash")
        t.near(s.damage, B.damage, 1e-12, "and bursts hit as hard")
        t.near(s.burstRadius, B.burstRadius * 1.4, 1e-9, "Jet Gills widen the bursts")
        t.near(s.bulletSpeed, B.bulletSpeed, 1e-9, "not the globs")
        s = derive({ "rapid_fire", "heavy_rounds" }, "moray")
        t.near(s.bombKills, B.bombKills * 0.7, 1e-9, "Moray: Glands and Bone Spit work on the Jaw")
        t.near(s.fireCooldown, B.fireCooldown, 1e-12, "with no slower spit")
        t.near(s.jawRadius, B.jawRadius * 1.3, 1e-9)
        t.near(s.damage, B.damage, 1e-12, "not the spit's damage")
        s = derive({ "heavy_rounds" }, "anglerfish")
        t.near(s.lureDamage, B.lureDamage + 0.2, 1e-12, "Anglerfish: Bone Spit, its aura burns harder")
        t.near(s.lureSpin, B.lureSpin, 1e-12, "and circles as fast")
        for _, id in ipairs({ "rapid_fire", "heavy_rounds", "velocity" }) do
            t.ok(Upgrades.DEFS[id].alt.harpoon_eel and Upgrades.DEFS[id].alt.anglerfish, id .. " says so for both")
        end
    end,

    ["extra shots add: Twin Maws and Spore Sacs"] = function(t)
        local w = Upgrades.weapon({})
        t.eq(#w.barrels, 1); t.eq(#w.fan, 0); t.eq(w.globDamage, 1); t.eq(w.pierce, 0)
        w = Upgrades.weapon({ twin_cannons = 1 })
        t.eq(#w.barrels, 2, "Twin Maws: a second maw")
        t.eq(w.barrels[1] + w.barrels[2], 0, "the maws sit symmetrically")
        t.near(w.globDamage, 1, 1e-12, "each glob deals full damage")
        w = Upgrades.weapon({ spread = 1 })
        t.eq(#w.fan, 2, "Spore Sacs: a 3-way fan")
        w = Upgrades.weapon({ pierce = 1 })
        t.eq(w.pierce, math.huge, "Barbed Spines: through every fish")
        t.near(w.globDamage, 1, 1e-12, "at full damage")
        w = Upgrades.weapon({ twin_cannons = 1, spread = 1, pierce = 1 })
        t.eq(#w.barrels + #w.fan, 4, "two maws and a fan: 4 globs, not 6 (game.lua firePlayerVolley)")
        t.near(w.globDamage, 1, 1e-12, "together, still full damage")
    end,

    ["evolutions need both halves held"] = function(t)
        local stacks = { pierce = 1, spread = 1, hull_plating = 1 }
        local w = Upgrades.weapon(stacks, {})
        t.ok(not (w.skewer or w.sporeStorm or w.carapace), "one half alone does not evolve")
        local items = { barbed_tongue = true, spore_pod = true, molt_husk = true }
        w = Upgrades.weapon(stacks, items)
        t.ok(w.skewer and w.sporeStorm and w.carapace, "with their partners all three evolve")
        t.ok(not Upgrades.weapon({}, items).skewer, "the partner alone does not")
        t.ok(Upgrades.evolvesNext({}, items, "pierce"), "taking Barbed Spines with Barbed Tongue held evolves it")
        t.ok(Upgrades.evolvesNext({ pierce = 1 }, {}, "barbed_tongue"), "and the other way round")
        t.ok(not Upgrades.evolvesNext({}, {}, "pierce"), "not without the partner")
        t.ok(not Upgrades.evolvesNext({}, items, "rapid_fire"), "Frenzied Glands never evolves")
        t.eq(Upgrades.stage(1, "rapid_fire", {}, {}), 1, "the art stage is the tier")
        t.eq(Upgrades.stage(3, "rapid_fire", {}, {}), 3)
        t.eq(Upgrades.stage(0, "rapid_fire", {}, {}), 0)
        t.eq(Upgrades.stage(3, "pierce", stacks, {}), 2, "an unevolved item keeps its stage-2 look at III")
        t.eq(Upgrades.stage(1, "pierce", stacks, items), 3, "the evolved look")
        for id, def in pairs(Upgrades.DEFS) do
            if def.evolution then
                local partner = Items.DEFS[def.evolution.item]
                t.ok(partner, id .. " has no partner")
                t.eq(partner.partner, id, id .. " partner points back")
            end
        end
    end,
}
