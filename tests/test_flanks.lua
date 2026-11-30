-- Formations on three sides (the user, 2026-11-30: "enemies coming on screen
-- to create formations and attack you from the top, right, and left";
-- research/encounter-redesign.md 3A): the top opens a wave; each flank
-- follows in its own pulse; every flight is warned by a ripple where it
-- enters; flank fish shoot and dive across at the creature's height; the
-- top's entry loops stay clear of the creature's waters.
local Swarm = require("swarm")
local Flight = require("flight")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function flankFish(g, zone)
    for _, a in ipairs(g.aliens) do
        if a.slot and a.slot.zone == zone then return a end
    end
end

-- Run until pred(g, events) or seconds pass; events seen in each frame.
local function runUntil(g, seconds, pred, input)
    for _ = 1, math.ceil(seconds / DT) do
        g:update(DT, input or {})
        if pred(g) then return true end
    end
    return false
end

return {
    ["a wave opens with the top; the flanks wait their pulse in the budget"] = function(t)
        local g = H.started(1)
        t.ok(g.zoneOpen.top and not g.zoneOpen.left and not g.zoneOpen.right, "only the top is open")
        t.eq(#g.pulses, 2, "a pulse for each flank")
        t.eq(flankFish(g, "left"), nil); t.eq(flankFish(g, "right"), nil)
        local held = g.pulses[1].size + g.pulses[2].size
        t.ok(g.budgetLeft >= held, "their fish are held in the budget")
    end,

    ["a flank opens after enough kills, the other after it, at the latest on a timer"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local first, second = g.pulses[1].zone, g.pulses[2].zone
        t.ok(first ~= second, "one each side")
        t.ok(runUntil(g, Swarm.PULSE.LATEST + 0.5, function(s) return s.zoneOpen[first] end), "the first flank opens")
        t.ok(not g.zoneOpen[second], "not both at once")
        t.ok(runUntil(g, Swarm.PULSE.LATEST + 2, function(s) return flankFish(s, first) and flankFish(s, first).state ~= "queued" end),
            "its fish swim in")
        local a = flankFish(g, first)
        local W = g.world
        t.ok((first == "left" and a.cx < W.w / 2) or (first == "right" and a.cx > W.w / 2), "from its own wall")
        t.ok(runUntil(g, Swarm.PULSE.LATEST + 0.5, function(s) return s.zoneOpen[second] end), "then the second")
    end,

    ["kills open the next pulse sooner"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local first = g.pulses[1].zone
        local need = math.ceil(Swarm.PULSE.KILLS * g.pulseSize)
        for i = 1, need do H.shootDead(g, formed[i]) end
        local opened = runUntil(g, Swarm.PULSE.MIN_GAP + 0.5, function(s) return s.zoneOpen[first] end)
        t.ok(opened, "open within its minimum gap")
        t.ok(g.waveTime - g.pulseAt < 1 and g.pulseAt < Swarm.PULSE.LATEST, "well before the timer")
    end,

    ["every flight is warned where it enters, ahead of its fish"] = function(t)
        local g = H.started(1)
        local warned, launched
        runUntil(g, 3, function(s)
            for _, e in ipairs(s.events) do
                if e.kind == "entrywarn" and not warned then warned = { t = s.waveTime, x = e.x, y = e.y } end
            end
            for _, a in ipairs(s.aliens) do
                if a.state ~= "queued" and not launched then launched = s.waveTime end
            end
            return warned and launched
        end)
        t.ok(warned, "a ripple")
        t.ok(launched and launched - warned.t >= Swarm.ENTRY_WARN - 2 * DT, "at least the warning time ahead")
        local W = g.world
        t.ok(warned.x <= W.left or warned.x >= W.right or warned.y <= W.top, "at an edge")
    end,

    ["a flank shoots straight across, at its own height"] = function(t)
        local g = H.startAtWave(2)
        H.calm(g)
        g.pulseAt = -99                         -- the first flank opens now
        runUntil(g, 6, function(s)
            local z = s.zoneOpen.left and "left" or (s.zoneOpen.right and "right")
            local a = z and flankFish(s, z)
            return a and a.state == "formation"
        end)
        local zone = g.zoneOpen.left and "left" or "right"
        local a = flankFish(g, zone)
        t.ok(a and a.state == "formation", "a flank fish in formation")
        -- It alone is in formation: the next formation shot is its.
        for _, b in ipairs(g.aliens) do if b ~= a and b.state == "formation" then b.state = "cruise"; b.vx = 0 end end
        g.bullets = {}
        g.fireTimer = 0
        g:update(DT, {})
        local shot
        for _, b in ipairs(g.bullets) do if b.owner ~= "player" then shot = b end end
        t.ok(shot, "it fired")
        local dir = (zone == "left") and 1 or -1
        t.ok(shot.vx * dir > 0 and math.abs(shot.vy) < 1e-6, "straight across, away from its wall")
    end,

    ["a flank dives across at the creature's height and out the far wall"] = function(t)
        local g = H.startAtWave(2)
        H.calm(g)
        g.pulseAt = -99
        runUntil(g, 6, function(s)
            local z = s.zoneOpen.left and "left" or (s.zoneOpen.right and "right")
            local a = z and flankFish(s, z)
            return a and a.state == "formation"
        end)
        local zone = g.zoneOpen.left and "left" or "right"
        local a = flankFish(g, zone)
        for _, b in ipairs(g.aliens) do if b ~= a and b.state == "formation" then b.state = "cruise"; b.vx = 0 end end
        g.diveTimer = 0
        t.ok(runUntil(g, 3, function() return a.state == "diving" end), "it dives")
        local dir = (zone == "left") and 1 or -1
        local last = a.wps[#a.wps]
        t.ok((dir == 1 and last[1] > g.world.w) or (dir == -1 and last[1] < 0), "out the far wall")
        local p = g.player
        local py = p.y + p.h / 2
        local track = a.wps[3]
        t.ok(track.track and track.tracky and math.abs(track[2] - py) < 60, "across at the creature's height")
    end,

    ["the top's entry loops stay clear of the creature's waters"] = function(t)
        for _, name in ipairs(Flight.ENTRY_NAMES) do
            for _, side in ipairs({ 1, -1 }) do
                local _, sy, wps = Flight.ENTRY[name](side)
                t.ok(sy <= 250, name .. " starts high")
                for _, wp in ipairs(wps) do t.ok(wp[2] <= 250, name .. " dips to " .. wp[2]) end
            end
        end
    end,

    ["a wave cannot end while a flank waits"] = function(t)
        local g = H.started(1)
        H.calm(g)
        for _, a in ipairs(g.aliens) do if a.slot then a.slot.occupant = nil end end
        g.aliens = {}
        g.budgetLeft = g.pulses[1].size + g.pulses[2].size        -- only the flanks' fish left
        H.run(g, 6)
        t.eq(g.mode, "playing", "still playing")
        t.ok(g.zoneOpen.left or g.zoneOpen.right, "a flank opened")
    end,
}
