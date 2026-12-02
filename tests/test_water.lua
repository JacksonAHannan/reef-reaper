-- The water (the systems synthesis, phase 4, "Currents"; the owner's pick,
-- 2026-12-02): four families in the water each run, the creature's two
-- natives and two drawn; the shop deals mostly from them and from families
-- grown; each tide brings a family in, for the drawn one grown least.
local Families = require("families")
local Pool = require("pool")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

return {
    ["a run starts with its creature's two natives and two drawn families in the water"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            local g = H.started(1, c)
            t.eq(#g.water, Families.WATER, c)
            for _, f in ipairs(Families.NATIVE[c]) do t.ok(Families.inWater(g.water, f), c .. ": native " .. f) end
            local seen = {}
            for _, f in ipairs(g.water) do t.ok(not seen[f], "distinct"); seen[f] = true end
        end
    end,

    ["the shop deals mostly from the water"] = function(t)
        local g = H.started(1)
        g.water = { "ACID", "INK", "VENOM", "LIGHT" }
        local r = RNG.new(9)
        local inW, out = 0, 0
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(r, g, 6, { water = g.water, natives = Families.NATIVE.spitfin, held = {} })) do
                local f = Families.of(id)
                if f ~= Families.GUT then
                    if Families.inWater(g.water, f) then inW = inW + 1 else out = out + 1 end
                end
            end
        end
        local share = out / (inW + out)
        t.ok(share > 0.03 and share < 0.25, "about one in six from outside: " .. string.format("%.2f", share))
    end,

    ["a family grown deals as if in the water"] = function(t)
        local g = H.started(1)
        g.water = { "ACID", "INK", "VENOM", "LIGHT" }
        local r = RNG.new(4)
        local blood = 0
        for _ = 1, 300 do
            for _, id in ipairs(Pool.offer(r, g, 6, { water = g.water, natives = {}, held = { BLOOD = 3 } })) do
                if Families.of(id) == "BLOOD" then blood = blood + 1 end
            end
        end
        t.ok(blood > 150, "Blood grown: dealt freely (" .. blood .. ")")
    end,

    ["a tide brings a family in, for the drawn one grown least; the natives stay"] = function(t)
        local water = { "ACID", "INK", "VENOM", "LIGHT" }           -- (the Spitfin's natives: Acid, Ink)
        local out = Families.bring(water, "SPORE", "spitfin", { VENOM = 3, LIGHT = 0 })
        t.eq(out, "LIGHT", "the drawn one grown least")
        t.ok(Families.inWater(water, "SPORE") and Families.inWater(water, "ACID") and Families.inWater(water, "INK"))
        t.eq(#water, 4)
        local brings = Families.tideBrings(RNG.new(2), water, 2)
        t.eq(#brings, 2)
        for _, f in ipairs(brings) do t.ok(not Families.inWater(water, f), f .. " is not in the water") end
    end,

    ["leaving the shop by a tide brings its family"] = function(t)
        local g = H.started(1)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(H.DT, {}); g.waveTimer = 0; g:update(H.DT, {})
        t.eq(g.mode, "shop")
        local fam = g.shop.brings[1]
        t.ok(fam and not Families.inWater(g.water, fam), "the first tide brings a family not in the water")
        g:shopLeave(1)
        t.ok(Families.inWater(g.water, fam), fam .. " came in")
        t.eq(#g.water, Families.WATER)
    end,
}
