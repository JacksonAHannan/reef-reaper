-- Wave pacing (the user, 2026-11-30: "we're back to the enemies collecting
-- and attacking too slowly, so the player waits while clearing a wave.
-- Increase the number of enemies and if they get cleared quickly load in
-- enemies faster"): when the water is thin, refills come at once and fill
-- the whole gap, the next flank opens early, and a fish still swimming in
-- may break off and dive.
local Swarm = require("swarm")
local Waves = require("waves")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A wave settled, then all but keep of its fish eaten (gone from the water).
local function thinned(wave, keep)
    local g = H.startAtWave(wave)
    H.settle(g)
    local kept = 0
    for i = #g.aliens, 1, -1 do
        local a = g.aliens[i]
        if a.slot and kept < keep then
            kept = kept + 1
        else
            if a.slot and a.slot.occupant == a then a.slot.occupant = nil end
            table.remove(g.aliens, i)
        end
    end
    g.player.invulnerable = 99
    return g
end

-- The wave's budget, its fish scale and a level's cost with the pace table
-- set to tbl (put back before any check runs).
local function withTable(tbl, w)
    local Game = require("game")
    local was = Waves.BUDGET_BY_WAVE
    Waves.BUDGET_BY_WAVE = tbl
    local ok, budget, scale, need = pcall(function()
        return Waves.build(w).budget, Waves.fishScale(w), Game.levelNeed(1, w)
    end)
    Waves.BUDGET_BY_WAVE = was
    assert(ok, budget)
    return budget, scale, need
end

local function flat(x)
    local out = {}
    for i = 1, 12 do out[i] = x end
    return out
end

return {
    -- The owner, 2026-12-05: waves of 60-75 s by a budget table by wave
    -- (lab/pace.lua fits it), fish health as it is.
    ["the pace table: one entry a wave, endless keeps the last"] = function(t)
        local T = Waves.BUDGET_BY_WAVE
        t.eq(#T, 12, "a wave each")
        for i, v in ipairs(T) do t.ok(type(v) == "number" and v > 0, "entry " .. i) end
        t.eq(Waves.budgetMul(1), T[1]); t.eq(Waves.budgetMul(12), T[12])
        t.eq(Waves.budgetMul(13), T[12]); t.eq(Waves.budgetMul(40), T[12], "endless: the last")
        t.eq(Waves.budgetMul(0), T[1])
    end,

    -- The owner, 2026-12-06: "shrink the early waves": waves 1-4 at half
    -- the 12-05 fit (6.82, 6.00, 4.91, 5.12), the later waves as fitted.
    ["the early waves are half the fit"] = function(t)
        local fit = { 6.82, 6.00, 4.91, 5.12, 4.25, 4.22, 2.66, 3.12, 1.66, 3.00, 1.82, 1.65 }
        local T = Waves.BUDGET_BY_WAVE
        for w, v in ipairs({ 3.41, 3.00, 2.46, 2.56 }) do
            t.eq(T[w], v, "wave " .. w)
            t.near(T[w], fit[w] / 2, 0.005, "wave " .. w .. ": half the fit")
            t.eq(Waves.budgetMul(w), v, "wave " .. w .. ": the build reads it")
        end
        for w = 5, 12 do t.eq(T[w], fit[w], "wave " .. w .. ": as fitted") end
    end,

    ["the pace table scales the top's budget, not the walls'"] = function(t)
        local spec = Waves.build(3)
        local flanks = 0
        for _, s in ipairs(spec.slots) do if s.zone ~= "top" then flanks = flanks + 1 end end
        local one, s1 = withTable(flat(1), 3)
        local two, s2 = withTable(flat(2), 3)
        t.eq(one, math.floor(52 * Waves.PRESSURE.BUDGET + 0.5) + flanks)
        t.eq(two, math.floor(52 * Waves.PRESSURE.BUDGET * 2 + 0.5) + flanks, "twice the top, the walls as they are")
        t.near(s1, 1, 1e-12, "at 1: today's fish")
        t.near(s2, two / one, 1e-12, "the fish it holds over today's")
    end,

    ["a level costs the wave's fish scale times as much"] = function(t)
        local Game = require("game")
        for w = 1, 13 do
            t.eq(Game.levelNeed(1, w), math.floor(44 * (1 + 0.4 * (w - 1)) * Waves.fishScale(w) + 0.5), "wave " .. w)
        end
        for _, w in ipairs({ 1, 5, 12 }) do
            local b1, _, n1 = withTable(flat(1), w)
            local b2, _, n2 = withTable(flat(2.5), w)
            -- (A wave with b2 / b1 the fish: its levels cost that much more,
            -- so the levels it is worth stay as they were.)
            t.near(n2 / n1, b2 / b1, 0.02, "wave " .. w .. ": the cost grows as the fish")
        end
    end,

    ["a wave's flanks come on top of its budget"] = function(t)
        local spec = Waves.build(3)
        local flanks = 0
        for _, s in ipairs(spec.slots) do if s.zone ~= "top" then flanks = flanks + 1 end end
        t.ok(flanks > 0)
        t.eq(spec.budget, math.floor(52 * Waves.PRESSURE.BUDGET * Waves.budgetMul(3) + 0.5) + flanks)
    end,

    ["thin water: the refill comes at once and fills the whole gap"] = function(t)
        local g = thinned(2, 2)
        t.ok(Swarm.thinWater(g), "thin")
        g.pulses = {}                                            -- (the top alone, for the count)
        local before = g.budgetLeft
        local empty = 0
        for _, slot in ipairs(g.slots) do
            if not slot.occupant and g.zoneOpen[slot.zone] then empty = empty + 1 end
        end
        g.reinforceTimer = Swarm.REINFORCE.every
        H.run(g, Swarm.REINFORCE.thinEvery + DT)
        t.eq(before - g.budgetLeft, math.min(empty, before), "the whole gap, in one beat")
    end,

    ["thin water opens the next flank early"] = function(t)
        local g = thinned(2, 2)
        local zone = g.pulses[1].zone
        g.pulseAt = g.waveTime - Swarm.PULSE.THIN_GAP - DT
        g:update(DT, {})
        t.ok(g.zoneOpen[zone], "opened at " .. string.format("%.1f", g.waveTime - g.pulseAt) .. " s, not the " ..
            Swarm.PULSE.LATEST .. " s timer")
    end,

    ["in thin water a fish still swimming in breaks off and dives"] = function(t)
        local g = thinned(1, 1)
        local a = g.aliens[1]
        a.state, a.wps, a.wp = "entering", { { a.cx + 300, a.cy } }, 1   -- still swimming in, in the water
        g.diveTimer = 0
        g:update(DT, {})
        t.eq(a.state, "diving", "it dives at once")
    end,
}
