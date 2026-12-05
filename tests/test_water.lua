-- The water (the systems synthesis, phase 4, "Currents"; the owner's pick,
-- 2026-12-02): four families in the water each run, the creature's two
-- natives and two drawn; the shop deals mostly from them and from families
-- grown. The water is the run's start's: a tide brings no family in (the
-- owner, 2026-12-05).
local Families = require("families")
local Pool = require("pool")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

-- A wave cleared: the shop open.
local function toShop(t, g)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(H.DT, {}); g.waveTimer = 0; g:update(H.DT, {})
    g.levelsBanked = 0
    if g.mode == "draft" then g.draft, g.levelsBanked = nil, 0; require("shop").open(g) end
    t.eq(g.mode, "shop", "the shop")
end

local function water(g) return table.concat(g.water, " ") end

-- Waves cleared and shops left by tide i (or by none, the tide screen's
-- tide i): the water as it was at the start, and no tide brings anything.
local function tidesKeep(t, g, i, byScreen)
    local was = water(g)
    for n = 1, 3 do
        toShop(t, g)
        t.eq(g.shop.brings, nil, "a tide brings nothing")
        g.events = {}
        if byScreen then
            t.ok(g:shopLeave(), "left with no tide")
            t.eq(g.mode, "tide", "the tide screen")
            t.ok(g:chooseTide(i))
        else
            t.ok(g:shopLeave(i), "left by tide " .. i)
        end
        t.eq(g.mode, "playing")
        t.eq(water(g), was, "wave " .. g.wave .. ": the water as at the start")
        t.eq(H.hasEvent(g, "water"), nil, "no family comes in")
    end
end

return {
    -- The aspect (the owner's pick, 2026-12-02): a creature's first prestige
    -- opens a family kept in its water every run.
    ["an aspect's family starts in the water, in place of a drawn one, and stays"] = function(t)
        for seed = 1, 6 do
            local g = require("game").new({ seed = seed })
            g:setCreature("spitfin")
            g:setAspects({ spitfin = "VENOM" })
            g:keypressed("return")
            t.eq(#g.water, Families.WATER, "four in the water")
            t.ok(Families.inWater(g.water, "VENOM"), "seed " .. seed .. ": Venom, the aspect")
            for _, f in ipairs(Families.NATIVE.spitfin) do t.ok(Families.inWater(g.water, f), "and the natives") end
            tidesKeep(t, g, 1 + seed % 2)
            t.ok(Families.inWater(g.water, "VENOM"), "Venom stays through the tides")
        end
        local w = Families.rollWater(RNG.new(3), "spitfin", "ACID")    -- a native: no change
        t.eq(#w, Families.WATER, "a native aspect changes nothing")
        t.eq(#Families.aspectChoices("spitfin"), #Families.ORDER - 2, "the families not native")
    end,

    ["the aspect chosen survives a save"] = function(t)
        local Save = require("save")
        local p = Save.defaults()
        p.aspect.moray = "SPORE"
        local q = Save.parse(Save.serialize(p))
        t.eq(q.aspect.moray, "SPORE", "kept")
        t.eq(q.aspect.spitfin, nil, "and only it")
    end,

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

    -- (The owner, 2026-12-05: "BRINGS" removed. A tide is danger against
    -- reward, and a route; the water is the start's.)
    ["leaving the shop by a tide leaves the water as it was"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            for i = 1, 2 do tidesKeep(t, H.started(i, c), i) end
        end
        tidesKeep(t, H.started(5), 2, true)
    end,
}
