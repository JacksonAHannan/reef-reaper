-- The Threat's fish factor (the owner, after playtest build 12, 2026-12-06:
-- "Starting difficulty is too high"; their decision: "Base game should have
-- 30% fewer enemies, with the current numbers for enemies kept at higher
-- difficulties", ramping back evenly by Threat 5): every wave's fish are x0.70
-- at Threat 0, +0.06 a level, x1.00 from Threat 5 up (threat.lua
-- Threat.fishFactor), applied to every kind of wave in one place (waves.lua
-- Waves.thin, from swarm.lua spawnWave); the shop's prices and the level cost
-- follow it (Waves.fishScale), so the run's meat buys about what it did.
local Game = require("game")
local Threat = require("threat")
local Waves = require("waves")
local Swarm = require("swarm")
local Shop = require("shop")
local Descent = require("descent")
local H = love.filesystem.load("helpers.lua")()

-- Wave n, plain or with theme id, spawned at a Threat level: the spec it is
-- built with and the spec the swarm plays (waves.lua Waves.build, then swarm.lua
-- spawnWave under the level's rules).
local function spawned(n, id, level)
    local g = H.started(1)
    g.player.invulnerable = 999
    g.wave = n
    g.run.themes = id and { [n] = id } or {}
    g.threat, g.threatRules = level, Threat.rules(level)
    g.events = {}
    Swarm.spawnWave(g)
    g.mode = "playing"
    return g.spec, Waves.build(n, id)
end

-- Every kind of wave: each wave's plain form, and each theme of its depth's
-- pool (endless's too), waves 1-16.
local function kinds()
    local out = {}
    for n = 1, 16 do
        out[#out + 1] = { n = n }
        for _, id in ipairs(Waves.poolFor(n)) do
            if Waves.THEMES[id].by[Waves.sector(n)] or Waves.THEMES[id].by[#Waves.THEMES[id].by] then
                out[#out + 1] = { n = n, id = id }
            end
        end
    end
    return out
end

local function name(k) return "wave " .. k.n .. (k.id and (" " .. k.id) or " plain") end

return {
    ["the factor: 0.70 at Threat 0, 0.06 more a level, 1.00 from Threat 5 up"] = function(t)
        local want = { [0] = 0.70, 0.76, 0.82, 0.88, 0.94, 1.00, 1.00, 1.00, 1.00, 1.00 }
        for level = 0, Threat.MAX do
            t.near(Threat.fishFactor(level), want[level], 1e-9, "Threat " .. level)
            t.near(Threat.rules(level).fish, want[level], 1e-9, "the rules, Threat " .. level)
        end
        t.eq(Threat.fishFactor(5), 1, "Threat 5: today's numbers exactly")
        t.eq(Threat.fishFactor(0), 0.7)
        t.eq(Threat.fishFactor(-3), 0.7, "clamped"); t.eq(Threat.fishFactor(40), 1, "clamped")
        t.eq(Threat.rules(6).budget, 1.2, "Bigger Shoals is its own rule, as it was")
        t.eq(Threat.rules(5).budget, 1, "and the factor is not in it")
    end,

    ["every kind of wave holds 0.70 of its fish at Threat 0 and today's at Threat 5 and up"] = function(t)
        local bound = {}
        for _, k in ipairs(kinds()) do
            local full, base = spawned(k.n, k.id, 5)
            local top = spawned(k.n, k.id, 9)
            local low = spawned(k.n, k.id, 0)
            t.eq(full.budget, math.max(#base.slots, base.budget), name(k) .. ": Threat 5, as the table has it")
            t.eq(low.budget, math.max(#base.slots, math.floor(base.budget * 0.70 + 0.5)), name(k) .. ": Threat 0")
            t.eq(#low.slots, #full.slots, name(k) .. ": the formation's places are as they are")
            t.ok(math.abs(low.budget - 0.70 * full.budget) <= 1 or low.budget == #low.slots,
                name(k) .. ": " .. low.budget .. " of " .. full.budget)
            -- (Bigger Shoals at Threat 9 as ever, the factor at 1)
            t.eq(top.budget, math.max(#base.slots, math.floor(base.budget * 1.2 + 0.5)), name(k) .. ": Threat 9")
            if low.budget == #low.slots and low.budget ~= math.floor(base.budget * 0.70 + 0.5) then bound[#bound + 1] = name(k) end
        end
        t.eq(#bound, 0, "no wave's places bind its budget: " .. table.concat(bound, "; "))
    end,

    ["the ramp: more fish every Threat level to 5, none more after it (no Bigger Shoals)"] = function(t)
        for _, n in ipairs({ 1, 4, 8, 12, 14 }) do
            local prev = 0
            for level = 0, 5 do
                local b = spawned(n, nil, level).budget
                t.ok(b > prev, "wave " .. n .. ", Threat " .. level .. ": " .. b .. " after " .. prev)
                prev = b
            end
        end
    end,

    ["the Convoy's escorts and the Sardine Run's ball are thinned as the budget is, never under one"] = function(t)
        local c0 = spawned(6, "convoy", 0).convoy
        local c5 = spawned(6, "convoy", 5).convoy
        t.eq(#c5.escort, 6); t.eq(#c0.escort, 4, "six escorts, 0.70 of them")
        local s0, s5 = spawned(2, "sardines", 0).sardines, spawned(2, "sardines", 5).sardines
        t.eq(s5.n, 32); t.eq(s0.n, 22, "32 fry, 0.70 of them")
        local spec = { slots = {}, budget = 1, convoy = { n = 1, escort = "D" }, sardines = { n = 1 } }
        Waves.thin(spec, 1, 0.7)
        t.eq(#spec.convoy.escort, 1, "an escort never under one"); t.eq(spec.sardines.n, 1)
    end,

    ["Waves.thin rounds to whole fish and keeps a wave's places"] = function(t)
        local spec = { slots = { 1, 2, 3 }, budget = 10 }
        Waves.thin(spec, 1, 0.7); t.eq(spec.budget, 7)
        spec = { slots = { 1, 2, 3 }, budget = 3 }
        Waves.thin(spec, 1, 0.7); t.eq(spec.budget, 3, "never below the places the formation holds")
        spec = { slots = {}, budget = 5 }
        Waves.thin(spec, 1.2, 1); t.eq(spec.budget, 6, "Bigger Shoals alone, as before")
        spec = { slots = {}, budget = 5 }
        Waves.thin(spec, 1.2, 0.7); t.eq(spec.budget, 4, "both, rounded once: 5 x 0.84")
    end,

    ["the price, the level cost and the descent's meat follow the factor: the meat buys what it did"] = function(t)
        local f = Threat.fishFactor
        for w = 1, 16 do
            t.near(Shop.priceFactor(w, 0) / Shop.priceFactor(w, 5), f(0), 1e-9, "the price factor, wave " .. w)
            t.near(Shop.priceFactor(w, 5), Shop.priceFactor(w), 1e-9, "Threat 5 is the table's own, wave " .. w)
            t.near(Waves.fishScale(w, 0) / Waves.fishScale(w, 5), f(0), 1e-9, "the fish scale, wave " .. w)
            for level = 0, 5 do
                t.near(Game.levelNeed(1, w, level) / Game.levelNeed(1, w, 9), f(level), 0.01,
                    "the level cost, wave " .. w .. ", Threat " .. level)
            end
        end
        for d = 1, 2 do
            t.near(Descent.meat("wreck", d, 0) / Descent.meat("wreck", d, 5), f(0), 0.01, "the wreck, depth " .. d)
        end
        -- (a wave's meat over a level's cost, a card's price: unchanged by the factor)
        for _, w in ipairs({ 1, 5, 9, 12 }) do
            local fish0 = spawned(w, nil, 0).budget
            local fish5 = spawned(w, nil, 5).budget
            t.near((fish0 / Game.levelNeed(1, w, 0)) / (fish5 / Game.levelNeed(1, w, 5)), 1, 0.03,
                "the levels a wave is worth, wave " .. w)
            t.near((fish0 / Shop.priceFactor(w, 0)) / (fish5 / Shop.priceFactor(w, 5)), 1, 0.03,
                "the cards a wave buys, wave " .. w)
        end
    end,

    ["a run at Threat 0 is priced at its own factor in the shop, and its level bar"] = function(t)
        local g = H.started(1)
        t.eq(g.threat or 0, 0)
        g.wave = 1
        local p0 = Shop.price(g, "barracuda_fang", 1)
        g.threat = 5
        local p5 = Shop.price(g, "barracuda_fang", 1)
        t.near(p0 / p5, 0.70, 0.01, "a card at Threat 0 is 0.70 of Threat 5's")
        g.threat = 0
        local r0 = Shop.rerollCost(g)
        g.threat = 5
        t.near(r0 / Shop.rerollCost(g), 0.70, 0.02, "and a reroll")
    end,
}
