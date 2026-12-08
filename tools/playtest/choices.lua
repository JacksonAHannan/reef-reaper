-- Reef Reaper -- the playtest report's choices section (tools/playtest): what
-- the choices log (playtest/choices-v1.csv; pacelog.lua) says of the offers
-- the players met and what they did with them, for deciding which cards to
-- replace. Pure Lua, no LOVE calls: tests/test_playtest_choices.lua runs it
-- on small fixture CSVs.
--
-- Input: the parsed rows (PaceLog.parse) of the choices log and of the runs
-- log. The choices log has no cheat flag of its own; each of its rows names
-- its run by date, build, seed, creature and threat, and the run's row in
-- runs-v1.csv says whether the F1 cheats were on. Rows of a run with cheats
-- on are left out of every figure and counted apart; so are rows whose run
-- has no row (a folder with only one of the two files), because their cheats
-- are unknown.
--
-- What counts as an offer is every row whose event is taken (buy, tray, pick),
-- passed over (skip) or banished (banish). Upgrades, sales, rerolls and
-- fusions are things done, not offers.

local Choices = {}

-- An item with fewer offers than this is marked: too few to replace it on.
Choices.MIN_OFFERS = 10

-- The report's groups, in order: which `at` values of the log are in each.
Choices.GROUPS = {
    { id = "cards", title = "Cards", noun = "card", at = { "shop", "molt", "spoils", "item" } },
    { id = "keystones", title = "Keystones", noun = "keystone", at = { "keystone" } },
    { id = "trophies", title = "Boss rewards", noun = "trophy", at = { "trophy", "graft" } },   -- (graft: logs before W60)
    { id = "tides", title = "Tides", noun = "tide", at = { "tide" } },
    { id = "descents", title = "Descent stops", noun = "stop", at = { "descent" } },
    { id = "stats", title = "Level stat picks", noun = "stat", at = { "stat" } },
}

local TAKEN = { buy = true, tray = true, pick = true }
local BANISHED = { banish = true }
local PASSED = { skip = true }
local ATS_OF = {}
for _, g in ipairs(Choices.GROUPS) do
    for _, at in ipairs(g.at) do ATS_OF[at] = g end
end

-- A run's key, as its rows in the two logs spell it.
function Choices.runKey(r)
    return string.format("%s|%s|%s|%s|%s", tostring(r.date), tostring(r.build), tostring(r.seed),
        tostring(r.creature), tostring(r.threat))
end

-- The runs' cheat flags: key -> true (cheats on) or false.
local function cheatFlags(runs)
    local flags = {}
    for _, r in ipairs(runs or {}) do
        if r.cheats == "yes" then flags[Choices.runKey(r)] = true
        elseif r.cheats == "no" and flags[Choices.runKey(r)] == nil then flags[Choices.runKey(r)] = false end
    end
    return flags
end

-- The figures: choices rows and runs rows (parsed) -> a table:
--   runs      { counted, cheats, unknown } runs in the choices log, by whether
--             their rows are counted, left out for cheats, or for no run row
--   rows      { counted, cheats, unknown } the same, in rows
--   groups    { { group, items = { { id, offered, runs, taken, banished,
--             passed, rate, low } } } } by Choices.GROUPS (an `at` the groups
--             do not know gets a group of its own, id "at:<at>", after them)
--   fusions   { { id, n } } duos fused, most first
function Choices.summarise(choices, runs)
    local flags = cheatFlags(runs)
    local S = { runs = { counted = 0, cheats = 0, unknown = 0 }, rows = { counted = 0, cheats = 0, unknown = 0 },
        groups = {}, fusions = {} }
    local seen = {}          -- key -> kind of run, counted once
    local byGroup, order = {}, {}
    local fused = {}

    local function groupOf(at)
        local g = ATS_OF[at] or { id = "at:" .. at, title = "Other picks (" .. at .. ")", noun = "item" }
        if not byGroup[g.id] then
            byGroup[g.id] = { group = g, byId = {}, items = {} }
            order[#order + 1] = byGroup[g.id]
        end
        return byGroup[g.id]
    end

    for _, r in ipairs(choices or {}) do
        local key = Choices.runKey(r)
        local kind = (flags[key] == nil) and "unknown" or (flags[key] and "cheats" or "counted")
        if not seen[key] then seen[key] = kind; S.runs[kind] = S.runs[kind] + 1 end
        S.rows[kind] = S.rows[kind] + 1
        local event, id, at = tostring(r.event), tostring(r.id or ""), tostring(r.at or "")
        if kind == "counted" and id ~= "" then
            if event == "fuse" and at == "fusion" then
                fused[id] = (fused[id] or 0) + 1
            elseif TAKEN[event] or BANISHED[event] or PASSED[event] then
                local G = groupOf(at)
                local it = G.byId[id]
                if not it then
                    it = { id = id, offered = 0, taken = 0, banished = 0, passed = 0, runSet = {} }
                    G.byId[id] = it
                    G.items[#G.items + 1] = it
                end
                it.offered = it.offered + 1
                it.runSet[key] = true
                if TAKEN[event] then it.taken = it.taken + 1
                elseif BANISHED[event] then it.banished = it.banished + 1
                else it.passed = it.passed + 1 end
            end
        end
    end

    -- Known groups in their own order, then any other `at`, by name.
    local rank = {}
    for i, g in ipairs(Choices.GROUPS) do rank[g.id] = i end
    table.sort(order, function(a, b)
        local ra, rb = rank[a.group.id] or 1000, rank[b.group.id] or 1000
        if ra ~= rb then return ra < rb end
        return a.group.id < b.group.id
    end)
    for _, G in ipairs(order) do
        for _, it in ipairs(G.items) do
            it.runs = 0
            for _ in pairs(it.runSet) do it.runs = it.runs + 1 end
            it.runSet = nil
            it.rate = it.taken / it.offered
            it.low = it.offered < Choices.MIN_OFFERS
        end
        -- The ones to look at first: the least taken among those offered often
        -- enough; the low-sample ones after them, the most offered first.
        table.sort(G.items, function(a, b)
            if a.low ~= b.low then return not a.low end
            if a.low then
                if a.offered ~= b.offered then return a.offered > b.offered end
            elseif a.rate ~= b.rate then
                return a.rate < b.rate
            end
            return a.id < b.id
        end)
        S.groups[#S.groups + 1] = { group = G.group, items = G.items }
    end
    for id, n in pairs(fused) do S.fusions[#S.fusions + 1] = { id = id, n = n } end
    table.sort(S.fusions, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
    return S
end

local function plural(n, one, many) return string.format("%d %s", n, n == 1 and one or many) end

-- The section as Markdown lines.
function Choices.report(S)
    local L = {}
    local function add(s) L[#L + 1] = s end
    add("## Choices: what was offered and what was done")
    add("")
    local total = S.runs.counted + S.runs.cheats + S.runs.unknown
    if total == 0 then
        add("(none yet: no playtest/choices-v1.csv found, or it has no rows)")
        add("")
        return L
    end
    add(string.format("%s in the choices log; the figures below are from the %d without cheats (%s).",
        plural(total, "run", "runs"), S.runs.counted, plural(S.rows.counted, "row", "rows")))
    if S.runs.cheats > 0 then
        add(string.format("Left out: %s with the F1 cheats on (%s).", plural(S.runs.cheats, "run", "runs"),
            plural(S.rows.cheats, "row", "rows")))
    end
    if S.runs.unknown > 0 then
        add(string.format("Left out: %s with no row in runs-v1.csv to say whether cheats were on (%s).",
            plural(S.runs.unknown, "run", "runs"), plural(S.rows.unknown, "row", "rows")))
    end
    add("")
    add(string.format("Taken is bought, bought into the tray, or picked. Passed over is an offer left when the screen was left or rerolled, or when another was taken; in the shop it includes cards too dear for the purse. Take rate is taken over offered. Fewer than %d offers is a low sample: don't replace a card on it.", Choices.MIN_OFFERS))
    add("")
    for _, G in ipairs(S.groups) do
        add("### " .. G.group.title)
        add("")
        add("| " .. G.group.noun:gsub("^%l", string.upper) .. " | offered | runs | taken | banished | passed over | take rate | |")
        add("|---|---|---|---|---|---|---|---|")
        for _, it in ipairs(G.items) do
            add(string.format("| %s | %d | %d | %d | %d | %d | %.0f%% | %s |", it.id, it.offered, it.runs, it.taken,
                it.banished, it.passed, 100 * it.rate, it.low and "low sample" or ""))
        end
        add("")
    end
    if #S.groups == 0 then
        add("(no offers among the counted rows)")
        add("")
    end
    add("### Fusions made")
    add("")
    if #S.fusions == 0 then add("(none)") end
    for _, f in ipairs(S.fusions) do add(string.format("- %s: %d", f.id, f.n)) end
    add("")
    return L
end

-- The waves and runs of runs played with cheats on, left out (the pace
-- figures, like the choices, count honest runs only). A wave with no run
-- row, or a run from before the cheats column, is kept: nothing says it
-- cheated. Returns the kept waves, the kept runs and how many runs went.
function Choices.dropCheatRuns(waves, runs)
    local flags = cheatFlags(runs)
    local keptWaves, keptRuns, dropped = {}, {}, 0
    for _, w in ipairs(waves or {}) do
        if not flags[Choices.runKey(w)] then keptWaves[#keptWaves + 1] = w end
    end
    for _, r in ipairs(runs or {}) do
        if flags[Choices.runKey(r)] then dropped = dropped + 1 else keptRuns[#keptRuns + 1] = r end
    end
    return keptWaves, keptRuns, dropped
end

return Choices
