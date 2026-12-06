local Waves = require("waves")

local function countTypes(spec)
    local n = {}
    for _, s in ipairs(spec.slots) do n[s.type] = (n[s.type] or 0) + 1 end
    return n
end

return {
    ["wave 1 is a gentle all-drone formation"] = function(t)
        local spec = Waves.build(1)
        local n = countTypes(spec)
        local top = 0
        for _, s in ipairs(spec.slots) do if s.zone == "top" then top = top + 1 end end
        t.eq(top, 24, "24 in the top formation")
        t.eq(n.drone, #spec.slots, "all drones, flanks too")
        t.eq(spec.budget, math.floor(30 * Waves.PRESSURE.BUDGET * Waves.budgetMul(1) + 0.5) + (#spec.slots - top),
            "30 fish, times the swarm's pressure and the pace table's entry, and the flanks' on top")
        t.ok(not spec.mothership and not spec.snipe, "no mothership or snipers yet")
    end,

    ["enemy types arrive in order"] = function(t)
        t.ok(countTypes(Waves.build(2)).diver, "divers by wave 2")
        t.ok(countTypes(Waves.build(3)).plated, "plated by wave 3")
        t.ok(countTypes(Waves.build(4)).sniper and Waves.build(4).snipe, "snipers by wave 4")
        t.ok(Waves.build(3).mothership, "motherships from wave 3")
    end,

    ["waves swell with depth, past 240 fish by wave 12"] = function(t)
        -- The base budgets grow wave on wave; the pace table (fitted to the
        -- waves' length, 2026-12-05) is largest early, where the fish are
        -- weakest, so with it a wave may hold fewer than the one before.
        local was, base = Waves.BUDGET_BY_WAVE, {}
        Waves.BUDGET_BY_WAVE = { 1 }
        for n = 1, 12 do base[n] = Waves.build(n).budget end
        Waves.BUDGET_BY_WAVE = was
        for n = 2, 12 do t.ok(base[n] >= base[n - 1], "the base budget shrank at wave " .. n) end
        for n = 1, 12 do
            local spec = Waves.build(n)
            t.ok(spec.budget >= #spec.slots, "budget below slot count at wave " .. n)
            t.ok(spec.budget >= base[n] or Waves.budgetMul(n) < 1, "the table at wave " .. n)
        end
        local flanks = 0
        for _, s in ipairs(Waves.build(12).slots) do if s.zone ~= "top" then flanks = flanks + 1 end end
        t.eq(Waves.build(12).budget, math.floor(120 * 1.44 * 1.44 * Waves.PRESSURE.BUDGET * Waves.budgetMul(12) + 0.5) + flanks,
            "120 times the Abyss scale squared, times the swarm's pressure and the pace table's entry, and the flanks' on top")
        t.ok(#Waves.build(9).slots > 1.3 * #Waves.build(4).slots, "deeper formations hold far more fish")
        t.ok(Waves.build(15).budget > 120, "keeps growing past wave 12")
        t.ok(Waves.build(15).dive < Waves.build(12).dive, "and keeps speeding up")
    end,

    ["each depth is a larger world"] = function(t)
        t.eq(Waves.scale(1), 1); t.eq(Waves.scale(4), 1)
        t.eq(Waves.scale(5), Waves.WORLD_SCALE[2]); t.eq(Waves.scale(12), Waves.WORLD_SCALE[3])
        t.ok(Waves.WORLD_SCALE[2] > 1 and Waves.WORLD_SCALE[3] > Waves.WORLD_SCALE[2])
    end,

    ["the run descends a sector every four waves"] = function(t)
        local expect = { 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3 }
        for n, s in ipairs(expect) do t.eq(Waves.sector(n), s, "wave " .. n) end
        t.eq(Waves.SECTORS[Waves.sector(1)], "shallows")
        t.eq(Waves.SECTORS[Waves.sector(12)], "abyss")
    end,

    -- The top's slots sit above the player's zone; the flanks' columns stand
    -- against the walls, clear of the top formation (swarm.lua FLANK).
    ["slots are unique; the top sits above the zone, the flanks by the walls"] = function(t)
        local F = require("swarm").FLANK
        for n = 1, 14 do
            local seen, topHalf, flanks = {}, 0, 0
            local k = Waves.scale(n)
            for _, s in ipairs(Waves.build(n).slots) do
                local key = (s.zone == "top") and (s.x0 .. "," .. s.y0) or (s.zone .. s.row .. "," .. s.col)
                t.ok(not seen[key], "duplicate slot in wave " .. n)
                seen[key] = true
                if s.zone == "top" then
                    -- The world (zone, formation top, width) scales with depth.
                    t.ok(Waves.TOP * k + s.y0 * 1.05 + 20 < 400 * k, "slot too low in wave " .. n)
                    t.ok(math.abs(s.x0) * 1.06 + 28 + 24 < 480 * k, "slot too wide in wave " .. n)
                    topHalf = math.max(topHalf, math.abs(s.x0) * 1.06 + 28 + 17)
                else
                    flanks = flanks + 1
                    t.ok(s.zone == "left" or s.zone == "right", "a flank is left or right")
                end
            end
            t.ok(flanks > 0, "flanks in wave " .. n)
            for _, s in ipairs(Waves.build(n).slots) do
                if s.zone ~= "top" then
                    local edge = 48 * k + F.INSET + (s.col - 1) * F.COL + 17
                    t.ok(edge < 480 * k - topHalf, "a flank overlaps the top formation in wave " .. n)
                    local mid, half = (64 + 656) * k / 2, ((s.rows + 1) / 2) * F.ROW + F.SWAY + 15
                    t.ok(mid - half > 64 * k and mid + half < 656 * k, "a flank leaves the water in wave " .. n)
                end
            end
        end
    end,
}
