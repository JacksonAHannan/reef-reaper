-- The former trophies as items (research/items-design.md): definitions and
-- stat effects. The offers are tests/test_pool.lua.
local Items = require("items")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()

local RARITIES = { common = true, rare = true, epic = true, keystone = true }   -- keystones: Phase 6

return {
    ["every item has a name, a text and a rarity"] = function(t)
        for _, id in ipairs(Items.ORDER) do
            local def = Items.DEFS[id]
            t.ok(def, "no definition for " .. id)
            t.ok(type(def.name) == "string", id)
            t.eq(#def.text, 3, id .. ": a text for each tier")
            for _, line in ipairs(def.text) do t.eq(type(line), "string", id) end
            t.ok(RARITIES[def.rarity or "common"], id .. " rarity " .. tostring(def.rarity))
        end
    end,

    ["stat effects"] = function(t)
        local B = Stats.BASE
        local s = Stats.derive(B, Items.modifiers({ molt_husk = true, second_stomach = true,
            blood_frenzy = true, gorge = true }))
        t.eq(s.shieldMax, B.shieldMax + 1, "Molt Husk")
        t.eq(s.dashCharges, B.dashCharges + 1, "Second Stomach")
        t.near(s.chainWindow, B.chainWindow + 0.8, 1e-12, "Blood Frenzy")
        t.near(s.meatMult, B.meatMult + 0.5, 1e-12, "Gorge: more growth (it took in Gluttony)")
        t.near(s.moveSpeed, B.moveSpeed, 1e-9, "Gorge: no slower swim")
    end,

    ["Molt Husk: a lost layer regrows at each new depth"] = function(t)
        local g = H.startAtWave(4)
        H.give(g, "molt_husk")
        g.shields = g.stats.shieldMax - 1
        g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
        g.draft = { kind = "boss", offers = {} }
        g:draftSkip()
        H.calmTide(g)                         -- on to wave 5: a new depth
        t.eq(g.wave, 5)
        t.ok(H.hasEvent(g, "molt"), "a molt")
        t.eq(g.shields, g.stats.shieldMax, "the layer regrew")
    end,
}
