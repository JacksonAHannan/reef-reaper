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

return {
    ["a wave's flanks come on top of its budget"] = function(t)
        local spec = Waves.build(3)
        local flanks = 0
        for _, s in ipairs(spec.slots) do if s.zone ~= "top" then flanks = flanks + 1 end end
        t.ok(flanks > 0)
        t.eq(spec.budget, math.floor(52 * Waves.PRESSURE.BUDGET + 0.5) + flanks)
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
