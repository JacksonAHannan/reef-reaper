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

    -- W55 (the owner, 2026-12-07: the later waves "more structured"; their
    -- pick, "one clear idea per wave: from mid-game on, every wave is a
    -- themed wave"). beat.lua, waves.lua Waves.STRUCTURED.
    ["from wave 5 every wave is themed and on the beat, through endless; the first four as they were"] = function(t)
        local Beat = require("beat")
        local was = Beat.ON
        Beat.ON = true
        local ok, err = pcall(function()
            t.eq(Waves.STRUCTURED, 5)
            for n = 1, 4 do
                t.eq(Waves.build(n).beat, nil, "wave " .. n .. " fires as it did")
                t.eq(Waves.isThemed(n), n == 2 or n == 3, "wave " .. n .. "'s theme as it was")
            end
            local last
            for n = 5, 40 do
                local spec = Waves.build(n)
                t.ok(spec.beat and spec.beat.every > 0, "wave " .. n .. " on the beat")
                t.ok(Waves.isThemed(n), "wave " .. n .. " themed")
                if last then t.ok(spec.beat.every <= last + 1e-9, "the beat never slows, wave " .. n) end
                t.ok(spec.beat.every >= Beat.FLOOR - 1e-9, "never under its floor")
                last = spec.beat.every
                local th = Waves.build(n, "lines")
                t.ok(th.beat and th.volleyRows, "a theme keeps the beat, wave " .. n)
            end
            t.near(Waves.build(5).beat.every, Beat.EVERY, 1e-9)
            t.near(Waves.build(40).beat.every, Beat.FLOOR, 1e-9, "deep in endless, at its floor")
        end)
        Beat.ON = was
        if not ok then error(err, 0) end
    end,

    ["the theme schedule: seeded; every structured wave from its depth's pool, none twice; endless from the deep forms"] = function(t)
        local RNG = require("rng")
        local differs = false
        local first = Waves.drawThemes(RNG.new(1), Waves.LAST_DEFINED + 40)
        for seed = 1, 30 do
            local th = Waves.drawThemes(RNG.new(seed), Waves.LAST_DEFINED + 40)
            local again = Waves.drawThemes(RNG.new(seed), Waves.LAST_DEFINED + 40)
            for n = 1, Waves.LAST_DEFINED + 40 do t.eq(th[n], again[n], "seeded, wave " .. n) end
            for n = 5, Waves.LAST_DEFINED + 40 do
                t.ok(th[n], "wave " .. n .. " has its idea (seed " .. seed .. ")")
                local pool, inPool = Waves.poolFor(n), false
                for _, id in ipairs(pool) do inPool = inPool or id == th[n] end
                t.ok(inPool, th[n] .. " from wave " .. n .. "'s pool")
                if n > Waves.LAST_DEFINED then t.ok(Waves.THEMES[th[n]].by[3], "endless: a deep form") end
                if th[n] ~= first[n] then differs = true end
            end
            for _, d in ipairs({ { 5, 8 }, { 9, 12 } }) do
                for a = d[1], d[2] do
                    for b = a + 1, d[2] do t.ok(th[a] ~= th[b], "none twice in a depth: waves " .. a .. ", " .. b) end
                end
            end
            t.eq(th[1], nil); t.eq(th[4], nil)
        end
        t.ok(differs, "runs differ: a pool for each depth")
        -- The new formations are in the later depths' pools and endless's.
        for _, id in ipairs({ "lines", "columns" }) do
            local in2, in3, inE = false, false, false
            for _, x in ipairs(Waves.pool(2)) do in2 = in2 or x == id end
            for _, x in ipairs(Waves.pool(3)) do in3 = in3 or x == id end
            for _, x in ipairs(Waves.poolFor(Waves.LAST_DEFINED + 1)) do inE = inE or x == id end
            t.ok(in2 and in3 and inE, id .. " in the Twilight, the Abyss and endless")
        end
    end,

    ["a structured wave's extra rows are the plain wave's own (or the plain bodies, by SUPPORT)"] = function(t)
        local Beat = require("beat")
        local was, wasSupport = Beat.ON, Waves.SUPPORT
        local plainKinds = { drone = true, diver = true, plated = true, lanternfish = true }
        Beat.ON = true
        local ok, err = pcall(function()
            for _, support in ipairs({ false, true }) do
                Waves.SUPPORT = support and "DVPL" or nil
                for _, id in ipairs({ "pack", "ring", "columns" }) do
                    local spec = Waves.build(10, id)
                    local n, other = 0, 0
                    for _, s in ipairs(spec.slots) do
                        if s.support then
                            n = n + 1
                            if not plainKinds[s.type] then other = other + 1 end
                        end
                    end
                    t.ok(n > 0, id .. " made up with support rows")
                    if support then
                        t.eq(other, 0, id .. ": SUPPORT, plain bodies only")
                    else
                        t.ok(other > 0, id .. ": the plain wave's own species among them")
                    end
                end
            end
            -- No species of the deep plain waves lost from waves 5-12 as runs
            -- draw them (support rows of plain bodies left eight in none).
            Waves.SUPPORT = nil
            local RNG = require("rng")
            local want, seen = {}, {}
            for n = 5, 12 do
                for _, s in ipairs(Waves.build(n).slots) do want[s.type] = true end
            end
            for seed = 1, 40 do
                local themes = Waves.drawThemes(RNG.new(seed * 17 + 3), Waves.LAST_DEFINED)
                for n = 5, 12 do
                    for _, s in ipairs(Waves.build(n, themes[n]).slots) do seen[s.type] = true end
                end
            end
            for kind in pairs(want) do t.ok(seen[kind], kind .. " still in waves 5-12") end
        end)
        Beat.ON, Waves.SUPPORT = was, wasSupport
        if not ok then error(err, 0) end
        -- Off the beat (before wave 5), the plain wave's rows as they are.
        local spec = Waves.build(3, "ring")
        t.eq(spec.beat, nil)
    end,

    ["Battle Lines: three lines two deep, a row apart, its columns stretched with the depth, never its rows"] = function(t)
        for _, n in ipairs({ 6, 10 }) do
            local spec = Waves.build(n, "lines")
            t.eq(spec.shape, "lines")
            local lines, rowsOf, cols = {}, {}, 0
            for _, s in ipairs(spec.slots) do
                if s.zone == "top" and s.line then
                    lines[s.line] = lines[s.line] or {}
                    lines[s.line][s.row] = true
                    rowsOf[s.row] = s.line
                    cols = math.max(cols, s.col)
                end
            end
            t.eq(#lines, 3, "three lines at wave " .. n)
            for _, rows in ipairs(lines) do
                local c = 0
                for _ in pairs(rows) do c = c + 1 end
                t.eq(c, 2, "each two deep")
            end
            t.eq(rowsOf[3], nil, "a row between the first lines"); t.eq(rowsOf[6], nil, "and the next")
            t.eq(cols, math.floor(10 * Waves.scale(n) + 0.5), "its columns stretched")
        end
    end,

    ["Sweeping Columns: columns of places top to floor, each with its gap"] = function(t)
        for _, n in ipairs({ 6, 10 }) do
            local spec = Waves.build(n, "columns")
            local by = Waves.THEMES.columns.by[Waves.sector(n)].columns
            local k = Waves.scale(n)
            local rows = math.floor(by.rows * k + 0.5)
            local gap = math.max(1, math.floor(by.gap * k + 0.5))
            local cols = {}
            for _, s in ipairs(spec.slots) do
                if s.zone == "column" then
                    cols[s.col] = cols[s.col] or {}
                    cols[s.col][s.row] = true
                    t.eq(s.count, rows); t.eq(s.cols, by.n)
                end
            end
            t.eq(#cols, by.n, by.n .. " columns at wave " .. n)
            for c, places in ipairs(cols) do
                local g0 = math.floor(by.gaps[c] * k + 0.5)
                for r = 1, rows do
                    t.eq(places[r] or false, r < g0 or r >= g0 + gap, "column " .. c .. " row " .. r)
                end
            end
        end
    end,
}
