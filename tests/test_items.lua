-- Phase 3b: trophies (unique items) and their offers.
local Items = require("items")
local Stats = require("stats")
local RNG = require("rng")

return {
    ["every trophy has a name and a card text"] = function(t)
        for _, id in ipairs(Items.ORDER) do
            local def = Items.DEFS[id]
            t.ok(def, "no definition for " .. id)
            t.ok(type(def.name) == "string" and type(def.text) == "string", id)
        end
    end,

    ["trophy stat effects"] = function(t)
        local B = Stats.BASE
        local s = Stats.derive(B, Items.modifiers({ molt_husk = true, second_stomach = true,
            blood_frenzy = true, gorge = true }))
        t.eq(s.shieldMax, B.shieldMax + 1, "Molt Husk")
        t.eq(s.dashCharges, B.dashCharges + 1, "Second Stomach")
        t.near(s.chainWindow, B.chainWindow + 0.8, 1e-12, "Blood Frenzy")
        t.near(s.meatMult, B.meatMult + 0.4, 1e-12, "Gorge: more growth")
        t.near(s.moveSpeed, B.moveSpeed * 0.92, 1e-9, "Gorge: slower")
    end,

    ["offers never repeat a held trophy and replay by seed"] = function(t)
        local held = { gorge = true, lure_light = true }
        local a, b = RNG.new(5), RNG.new(5)
        for _ = 1, 100 do
            local o = Items.offer(a, held, {}, 3)
            t.eq(#o, 3)
            t.ok(o[1] ~= o[2] and o[1] ~= o[3] and o[2] ~= o[3], "duplicate trophy")
            for _, id in ipairs(o) do t.ok(not held[id], "offered a held trophy: " .. id) end
            t.eq(table.concat(o, ","), table.concat(Items.offer(b, held, {}, 3), ","))
        end
    end,

    ["a partner trophy comes up more often once you have its mutation"] = function(t)
        local function count(stacks)
            local rng, n = RNG.new(11), 0
            for _ = 1, 2000 do
                for _, id in ipairs(Items.offer(rng, {}, stacks, 3)) do
                    if id == "barbed_tongue" then n = n + 1 end
                end
            end
            return n
        end
        t.ok(count({ pierce = 2 }) > count({}), "Barbed Tongue is favoured with Barbed Spines taken")
    end,

    ["when every trophy is held, none is offered"] = function(t)
        local all = {}
        for _, id in ipairs(Items.ORDER) do all[id] = true end
        t.eq(#Items.offer(RNG.new(1), all, {}, 3), 0)
    end,
}
