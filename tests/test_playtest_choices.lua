-- The playtest report's choices section (tools/playtest/choices.lua): take
-- rates per card, keystone, trophy, tide and descent stop from the choices log,
-- cheat runs left out. Runs on small fixture CSVs, spelled with pacelog.lua's
-- own columns so the fixtures follow them.
local PaceLog = require("pacelog")
local Choices = require("tools.playtest.choices")

-- A run's meta, as the game writes it.
local function meta(seed, extra)
    local m = { date = "2026-12-06 09:0" .. seed, build = "0.11.0+abc", seed = seed, creature = "tiger", threat = 0 }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end

-- Fixture files as text: runs-v1.csv from { seed, cheats } and choices-v1.csv
-- from { seed, at, event, id, tier, price, note }.
local function runsCsv(list)
    local lines = { PaceLog.runHeader() }
    for _, r in ipairs(list) do
        local m = meta(r[1])
        m.result, m.wave, m.time, m.kills, m.cards, m.endless, m.release = "dead", 5, 300, 90, 4, "", "no"
        local cells = {}
        for i, c in ipairs(PaceLog.RUN_COLUMNS) do
            local v = m[c]
            if c == "cheats" then v = r[2] end
            cells[i] = tostring(v == nil and "" or v)
        end
        lines[#lines + 1] = table.concat(cells, ",")
    end
    return table.concat(lines, "\n") .. "\n"
end

local function choicesCsv(list)
    local lines = { PaceLog.choiceHeader() }
    for _, r in ipairs(list) do
        local m = meta(r[1])
        local v = { m.date, m.build, m.seed, m.creature, m.threat, r.wave or 2, r[2], r[3], r[4], r.tier or "common",
            "", r.price or 45, 100, r.note or "" }
        for i, x in ipairs(v) do v[i] = tostring(x) end
        lines[#lines + 1] = table.concat(v, ",")
    end
    return table.concat(lines, "\n") .. "\n"
end

local function find(S, groupId, id)
    for _, G in ipairs(S.groups) do
        if G.group.id == groupId then
            for _, it in ipairs(G.items) do if it.id == id then return it end end
        end
    end
end

local function many(list, n, seed, at, event, id)
    for _ = 1, n do list[#list + 1] = { seed, at, event, id } end
end

return {
    ["the fixtures parse back as the game wrote them"] = function(t)
        local rows = PaceLog.parse(choicesCsv({ { 1, "shop", "buy", "acid_lance" } }))
        t.eq(#rows, 1); t.eq(rows[1].at, "shop"); t.eq(rows[1].event, "buy"); t.eq(rows[1].id, "acid_lance")
        local runs = PaceLog.parse(runsCsv({ { 1, "no" }, { 2, "yes" } }))
        t.eq(runs[1].cheats, "no"); t.eq(runs[2].cheats, "yes")
        t.eq(Choices.runKey(rows[1]), Choices.runKey(runs[1]), "a choices row and its run share a key")
        t.ok(Choices.runKey(rows[1]) ~= Choices.runKey(runs[2]))
    end,

    ["a card's offers are counted as taken, banished and passed over, with its take rate"] = function(t)
        local list = {}
        many(list, 6, 1, "shop", "skip", "acid_lance")
        many(list, 2, 1, "shop", "buy", "acid_lance")
        many(list, 1, 1, "molt", "tray", "acid_lance")
        many(list, 1, 1, "shop", "banish", "acid_lance")
        -- (Things done are not offers.)
        many(list, 3, 1, "shop", "upgrade", "acid_lance")
        many(list, 1, 1, "shop", "sell", "acid_lance")
        list[#list + 1] = { 1, "shop", "reroll", "" }
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)), PaceLog.parse(runsCsv({ { 1, "no" } })))
        local it = find(S, "cards", "acid_lance")
        t.eq(it.offered, 10); t.eq(it.taken, 3); t.eq(it.banished, 1); t.eq(it.passed, 6)
        t.near(it.rate, 0.3, 1e-9); t.eq(it.runs, 1)
        t.ok(not it.low, "ten offers is a sample")
        t.eq(S.runs.counted, 1)
    end,

    ["runs with cheats on, and runs the runs log does not know, are left out and counted apart"] = function(t)
        local list = {}
        many(list, 4, 1, "shop", "buy", "acid_lance")             -- a clean run
        many(list, 5, 2, "shop", "skip", "acid_lance")            -- a cheat run: not in any figure
        many(list, 3, 2, "shop", "buy", "cheat_only_card")
        many(list, 2, 3, "shop", "buy", "acid_lance")             -- no row in the runs log
        local runs = PaceLog.parse(runsCsv({ { 1, "no" }, { 2, "yes" } }))
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)), runs)
        t.eq(S.runs.counted, 1); t.eq(S.runs.cheats, 1); t.eq(S.runs.unknown, 1)
        t.eq(S.rows.counted, 4); t.eq(S.rows.cheats, 8); t.eq(S.rows.unknown, 2)
        local it = find(S, "cards", "acid_lance")
        t.eq(it.offered, 4, "only the clean run's offers"); t.eq(it.taken, 4); t.eq(it.passed, 0)
        t.eq(find(S, "cards", "cheat_only_card"), nil, "a card met only with cheats is not in the figures")
        local text = table.concat(Choices.report(S), "\n")
        t.ok(text:find("3 runs in the choices log; the figures below are from the 1 without cheats (4 rows)", 1, true), text)
        t.ok(text:find("Left out: 1 run with the F1 cheats on (8 rows).", 1, true), text)
        t.ok(text:find("Left out: 1 run with no row in runs-v1.csv", 1, true), text)
    end,

    ["a run whose cheat flag is not recorded is not counted either way"] = function(t)
        local list = {}
        many(list, 2, 1, "shop", "buy", "acid_lance")
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)), PaceLog.parse(runsCsv({ { 1, "" } })))
        t.eq(S.runs.unknown, 1); t.eq(S.runs.counted, 0); t.eq(find(S, "cards", "acid_lance"), nil)
    end,

    ["low-sample cards are marked and listed after the others; the rest by take rate, lowest first"] = function(t)
        local list = {}
        many(list, 10, 1, "shop", "buy", "keen_card")             -- 100%
        many(list, 10, 1, "shop", "skip", "dull_card")            -- 0%
        many(list, 5, 1, "shop", "buy", "mid_card"); many(list, 5, 1, "shop", "skip", "mid_card")   -- 50%
        many(list, 3, 1, "shop", "skip", "rare_card")             -- 0% of 3: too few
        many(list, 9, 1, "shop", "buy", "almost_card")            -- 9: still too few
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)), PaceLog.parse(runsCsv({ { 1, "no" } })))
        local order = {}
        for _, it in ipairs(S.groups[1].items) do order[#order + 1] = it.id end
        t.eq(table.concat(order, " "), "dull_card mid_card keen_card almost_card rare_card")
        t.ok(find(S, "cards", "rare_card").low); t.ok(find(S, "cards", "almost_card").low)
        t.ok(not find(S, "cards", "keen_card").low)
        local text = table.concat(Choices.report(S), "\n")
        t.ok(text:find("| dull_card | 10 | 1 | 0 | 0 | 10 | 0% |  |", 1, true), text)
        t.ok(text:find("| rare_card | 3 | 1 | 0 | 0 | 3 | 0% | low sample |", 1, true), text)
        t.ok(text:find("Fewer than 10 offers is a low sample", 1, true))
    end,

    ["keystones, boss rewards (trophies, and grafts before W60), tides, descent stops and level stats are summed apart, and fusions counted"] = function(t)
        local list = {
            { 1, "keystone", "pick", "meat_shield" }, { 1, "keystone", "skip", "glass_cannon" },
            { 1, "graft", "pick", "jaw" }, { 1, "graft", "skip", "fin" }, { 1, "graft", "skip", "spine" },
            { 1, "trophy", "pick", "trophy:barb" }, { 1, "trophy", "skip", "trophy:polyp" },
            { 1, "tide", "pick", "ebb", note = "reef" }, { 1, "tide", "skip", "flood" },
            { 1, "descent", "skip", "wreck" }, { 1, "descent", "pick", "vent" },
            { 1, "stat", "pick", "might" }, { 1, "stat", "skip", "swim" },
            { 1, "boss", "pick", "mystery" },                    -- a pick screen of a kind not known
            { 1, "fusion", "fuse", "caustic_rot", note = "acid_lance+venom_streamers" },
            { 1, "fusion", "fuse", "caustic_rot" }, { 1, "fusion", "fuse", "static_maw" },
            { 1, "spoils", "pick", "tooth" },                    -- spoils cards are cards
            { 1, "item", "skip", "tooth" },
        }
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)), PaceLog.parse(runsCsv({ { 1, "no" } })))
        local ids = {}
        for _, G in ipairs(S.groups) do ids[#ids + 1] = G.group.id end
        t.eq(table.concat(ids, " "), "cards keystones trophies tides descents stats at:boss")
        t.eq(find(S, "keystones", "meat_shield").taken, 1); t.eq(find(S, "keystones", "glass_cannon").passed, 1)
        t.eq(find(S, "trophies", "jaw").taken, 1); t.eq(find(S, "trophies", "fin").passed, 1)
        t.eq(find(S, "trophies", "trophy:barb").taken, 1); t.eq(find(S, "trophies", "trophy:polyp").passed, 1)
        t.eq(find(S, "tides", "ebb").taken, 1); t.eq(find(S, "tides", "flood").passed, 1)
        t.eq(find(S, "descents", "vent").taken, 1); t.eq(find(S, "descents", "wreck").passed, 1)
        t.eq(find(S, "stats", "might").offered, 1)
        t.eq(find(S, "at:boss", "mystery").taken, 1)
        local tooth = find(S, "cards", "tooth")
        t.eq(tooth.offered, 2); t.eq(tooth.taken, 1); t.eq(tooth.passed, 1)
        t.eq(#S.fusions, 2); t.eq(S.fusions[1].id, "caustic_rot"); t.eq(S.fusions[1].n, 2); t.eq(S.fusions[2].id, "static_maw")
        t.eq(find(S, "cards", "caustic_rot"), nil, "a fusion is not an offer")
        local text = table.concat(Choices.report(S), "\n")
        for _, head in ipairs({ "### Cards", "### Keystones", "### Boss rewards", "### Tides", "### Descent stops",
                "### Level stat picks", "### Other picks (boss)", "### Fusions made" }) do
            t.ok(text:find(head, 1, true), head)
        end
        t.ok(text:find("- caustic_rot: 2", 1, true))
    end,

    ["a card offered in many runs says how many, and the same run's rows are not counted twice"] = function(t)
        local list = {}
        many(list, 3, 1, "shop", "skip", "acid_lance"); many(list, 2, 2, "shop", "skip", "acid_lance")
        many(list, 4, 3, "shop", "buy", "acid_lance")
        local S = Choices.summarise(PaceLog.parse(choicesCsv(list)),
            PaceLog.parse(runsCsv({ { 1, "no" }, { 2, "no" }, { 3, "no" } })))
        t.eq(find(S, "cards", "acid_lance").runs, 3); t.eq(S.runs.counted, 3)
    end,

    ["with no choices logged the report says so, and never fails on empty input"] = function(t)
        local S = Choices.summarise({}, {})
        local text = table.concat(Choices.report(S), "\n")
        t.ok(text:find("## Choices", 1, true)); t.ok(text:find("(none yet", 1, true))
        S = Choices.summarise(nil, nil)
        t.eq(#S.groups, 0)
        -- Rows of unrelated events only: the section still reads.
        S = Choices.summarise(PaceLog.parse(choicesCsv({ { 1, "shop", "reroll", "" } })),
            PaceLog.parse(runsCsv({ { 1, "no" } })))
        text = table.concat(Choices.report(S), "\n")
        t.ok(text:find("no offers among the counted rows", 1, true), text)
    end,

    ["a choices file begun with fewer columns is still read by name"] = function(t)
        -- The header and the rows stop at `id`; cells past them read as empty.
        local rows = PaceLog.parse("date,build,seed,creature,threat,wave,at,event,id\n" ..
            "2026-12-06 09:01,dev,1,tiger,0,2,shop,buy,acid_lance\n")
        t.eq(rows[1].id, "acid_lance"); t.eq(rows[1].event, "buy")
    end,

    ["the whole report reads: PaceLog's sections, then the choices"] = function(t)
        local list = {}
        many(list, 2, 1, "shop", "buy", "acid_lance")
        local choices = PaceLog.parse(choicesCsv(list))
        local runs = PaceLog.parse(runsCsv({ { 1, "no" } }))
        local L = PaceLog.report({}, runs)
        for _, line in ipairs(Choices.report(Choices.summarise(choices, runs))) do L[#L + 1] = line end
        local text = table.concat(L, "\n")
        t.ok(text:find("# Playtest pace report", 1, true)); t.ok(text:find("| acid_lance | 2 | 1 | 2 |", 1, true), text)
    end,
    ["the pace figures leave cheat runs out too, and keep runs that say nothing"] = function(t)
        local runs = PaceLog.parse(runsCsv({ { 1, "no" }, { 2, "yes" }, { 3, "" } }))
        local function wave(seed, n)
            local w = meta(seed); w.wave = tostring(n); return w
        end
        local waves = { wave(1, 1), wave(2, 1), wave(2, 2), wave(3, 1), wave(4, 1) }
        local kw, kr, dropped = Choices.dropCheatRuns(waves, runs)
        t.eq(dropped, 1); t.eq(#kr, 2); t.eq(#kw, 3)
        for _, w in ipairs(kw) do t.ok(tostring(w.seed) ~= "2", "a cheat run's wave kept") end
        local kw2, kr2, d2 = Choices.dropCheatRuns(nil, nil)
        t.eq(#kw2, 0); t.eq(#kr2, 0); t.eq(d2, 0)
    end,
}
