-- Reef Reaper -- the pace log: what each wave of a run took, for tuning from
-- playtests (2026-12-05, the owner: "Pacing and balance measurement tools",
-- the first step to 1.0; the waves had grown long and no one could say
-- where the time went). Pure Lua: no LOVE calls.
--
-- game.lua feeds it as a run plays (a wave's start and end, each tick,
-- kills, hits, dashes, the damage dealt; attackers.lua the Wrasses' mending;
-- the Shieldbacks' blocks; the Bellshells' wards). main.lua writes each
-- run's waves into lastrun.txt and appends them to the save folder's
-- playtest/waves-v1.csv and runs-v1.csv, which pile up run after run (a
-- friend can send theirs). tools/playtest reads them and writes the report
-- (PaceLog.report).
--
-- A wave's record (run.waves[i]; run.paceCur while it plays):
--   wave, theme ("" plain, a waves.lua theme id, "boss"), boss (its kind),
--   result ("cleared", "died", "won", or "" if the run stopped there),
--   time    seconds of play, from its first fish to its last
--   tail    seconds after its last fish set out (budget spent) to the clear:
--           the hunt for the last ones
--   wait    seconds the water stood thin while fish were still to come:
--           waiting on spawns
--   kills, maxGap (the longest stretch without a kill, s)
--   layers  chitin layers lost (a fatal hit too); passes, hits met while
--           untouchable; hits, what cost a layer (cause -> n)
--   dashes, dealt (damage dealt, overkill left out), mended (health the
--   Wrasses mended), blocked (globs glanced off shells), warded (damage the
--   Bellshells' wards took away), latched (seconds slowed by Latchers),
--   champ (seconds from a champion's arrival to its death)

local PaceLog = {}

PaceLog.VERSION = 1
PaceLog.COLUMNS = { "date", "build", "seed", "creature", "threat", "speed", "wave", "theme", "boss", "result",
    "time", "tail", "wait", "kills", "kps", "maxGap", "layers", "passes", "dashes", "dealt", "mended",
    "blocked", "warded", "latched", "champ", "hits" }
PaceLog.RUN_COLUMNS = { "date", "build", "seed", "creature", "threat", "speed", "result", "wave", "time", "kills",
    "layers", "cause", "cards", "endless" }
PaceLog.WAVES_FILE = "playtest/waves-v" .. PaceLog.VERSION .. ".csv"
PaceLog.RUNS_FILE = "playtest/runs-v" .. PaceLog.VERSION .. ".csv"

local function cur(state) local run = state and state.run; return run and run.paceCur end

local function newRecord(state, theme, boss)
    return { wave = state.wave or 0, theme = theme or "", boss = boss, result = "", time = 0, tail = 0, wait = 0,
        kills = 0, gap = 0, maxGap = 0, layers = 0, passes = 0, hits = {}, dashes = 0, dealt = 0, mended = 0,
        blocked = 0, warded = 0, latched = 0 }
end

local function begin(state, rec)
    local run = state and state.run
    if not run then return end
    if run.paceCur then PaceLog.endWave(state, "") end
    run.waves = run.waves or {}
    run.waves[#run.waves + 1] = rec
    run.paceCur = rec
end

-- A wave's fish begin (swarm.lua spawnWave); a boss fight (game.lua startBoss).
function PaceLog.startWave(state)
    begin(state, newRecord(state, state.spec and state.spec.theme or ""))
end
function PaceLog.startBoss(state, kind)
    begin(state, newRecord(state, "boss", kind))
end

-- The record ends: "cleared", "died", "won" (or "" when cut short).
function PaceLog.endWave(state, result)
    local w = cur(state)
    if not w then return end
    w.result = result or ""
    state.run.paceCur = nil
end

-- Seconds into the current wave (for a champion's arrival).
function PaceLog.now(state) local w = cur(state); return w and w.time or 0 end

-- Each tick of play. info: budgetLeft, thin (the water thin), boss (a boss up), latched.
function PaceLog.tick(state, dt, info)
    local w = cur(state)
    if not w then return end
    w.time = w.time + dt
    if not info.boss and (info.budgetLeft or 0) <= 0 then w.tail = w.tail + dt end
    if (info.budgetLeft or 0) > 0 and info.thin then w.wait = w.wait + dt end
    if info.latched then w.latched = w.latched + dt end
    w.gap = w.gap + dt
    if w.gap > w.maxGap then w.maxGap = w.gap end
end

function PaceLog.kill(state, a)
    local w = cur(state)
    if not w then return end
    w.kills, w.gap = w.kills + 1, 0
    if a and a.champion and a.paceT0 then w.champ = w.time - a.paceT0 end
end

-- What reached the creature (game.lua logHit's outcome and cause).
function PaceLog.hit(state, outcome, cause)
    local w = cur(state)
    if not w then return end
    if outcome == "cracked chitin" or outcome == "fatal" then
        w.layers = w.layers + 1
        local c = cause and (tostring(cause.kind) .. (cause.who and (":" .. tostring(cause.who)) or "")) or "?"
        w.hits[c] = (w.hits[c] or 0) + 1
    elseif tostring(outcome):find("^untouchable") then
        w.passes = w.passes + 1
    end
end

local function adder(field)
    return function(state, n)
        local w = cur(state)
        if w then w[field] = w[field] + (n or 1) end
    end
end
PaceLog.dash = adder("dashes")
PaceLog.dealt = adder("dealt")
PaceLog.mended = adder("mended")
PaceLog.blocked = adder("blocked")
PaceLog.warded = adder("warded")

-- ---------------------------------------------------------------------------
-- Writing it out
-- ---------------------------------------------------------------------------

local function fmt(v)
    if type(v) == "number" then
        if v == math.floor(v) then return tostring(v) end
        return string.format("%.2f", v)
    end
    return (tostring(v == nil and "" or v):gsub("[,\r\n]", " "))
end

local function hitsText(h)
    local list = {}
    for k, n in pairs(h or {}) do list[#list + 1] = { k, n } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = e[1] .. "=" .. e[2] end
    return table.concat(out, ";")
end

function PaceLog.header() return table.concat(PaceLog.COLUMNS, ",") end
function PaceLog.runHeader() return table.concat(PaceLog.RUN_COLUMNS, ",") end

-- The run's waves as CSV lines, from wave record `from` on (1 when nil).
-- meta: date, build, seed, creature, threat.
function PaceLog.waveRows(run, meta, from)
    local rows = {}
    local list = run and run.waves or {}
    for i = from or 1, #list do
        local w = list[i]
        local v = {
            date = meta.date, build = meta.build, seed = meta.seed, creature = meta.creature, threat = meta.threat,
            speed = meta.speed or 1, wave = w.wave, theme = w.theme, boss = w.boss or "", result = w.result,
            time = w.time, tail = w.tail, wait = w.wait, kills = w.kills,
            kps = (w.time > 0) and (w.kills / w.time) or 0, maxGap = w.maxGap, layers = w.layers, passes = w.passes,
            dashes = w.dashes, dealt = w.dealt, mended = w.mended, blocked = w.blocked, warded = w.warded,
            latched = w.latched, champ = w.champ or "", hits = hitsText(w.hits),
        }
        local cells = {}
        for i, c in ipairs(PaceLog.COLUMNS) do cells[i] = fmt(v[c]) end
        rows[#rows + 1] = table.concat(cells, ",")
    end
    return rows
end

-- The run as one CSV line. meta as above, plus result, wave, time, kills,
-- cause, cards (how many), endless.
function PaceLog.runRow(run, meta)
    local layers = 0
    for _, w in ipairs(run and run.waves or {}) do layers = layers + w.layers end
    local v = {}
    for k, x in pairs(meta) do v[k] = x end
    v.layers = layers
    local cells = {}
    for i, c in ipairs(PaceLog.RUN_COLUMNS) do cells[i] = fmt(v[c]) end
    return table.concat(cells, ",")
end

local function mmss(s)
    s = math.floor((s or 0) + 0.5)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- The run's waves as a table for lastrun.txt.
function PaceLog.table(run)
    local L = { "Wave by wave (time; tail: after the last fish set out; wait: thin water, fish still to come):",
        "  wave  what            time   tail   wait  kills  kills/s  no-kill  layers  dashes  mended  blocked" }
    for _, w in ipairs(run and run.waves or {}) do
        local what = (w.theme == "boss") and ("boss " .. tostring(w.boss or "")) or ((w.theme ~= "") and w.theme or "plain")
        L[#L + 1] = string.format("  %4d  %-14s %6s %6s %6s %6d %8.2f %7.1fs %7d %7d %7d %8d%s",
            w.wave, what:sub(1, 14), mmss(w.time), mmss(w.tail), mmss(w.wait), w.kills,
            (w.time > 0) and (w.kills / w.time) or 0, w.maxGap, w.layers, w.dashes, math.floor(w.mended + 0.5), w.blocked,
            (w.result ~= "" and w.result ~= "cleared") and ("  " .. w.result) or "")
    end
    return L
end

-- ---------------------------------------------------------------------------
-- Reading it back (tools/playtest)
-- ---------------------------------------------------------------------------

-- CSV text -> rows (tables by column name; numbers as numbers).
function PaceLog.parse(text)
    local rows, head = {}, nil
    for line in (text or ""):gmatch("[^\r\n]+") do
        local cells = {}
        for c in (line .. ","):gmatch("([^,]*),") do cells[#cells + 1] = c end
        if not head then
            head = cells
        else
            local r = {}
            for i, k in ipairs(head) do
                local c = cells[i] or ""
                r[k] = tonumber(c) or c
            end
            rows[#rows + 1] = r
        end
    end
    return rows
end

local function median(list)
    if #list == 0 then return nil end
    table.sort(list)
    local m = (#list + 1) / 2
    return (list[math.floor(m)] + list[math.ceil(m)]) / 2
end
local function mean(list)
    if #list == 0 then return nil end
    local s = 0
    for _, v in ipairs(list) do s = s + v end
    return s / #list
end
PaceLog.median, PaceLog.mean = median, mean

-- The report (Markdown lines) from waves rows and runs rows.
function PaceLog.report(waves, runs)
    local L = {}
    local function add(s) L[#L + 1] = s end
    add("# Playtest pace report")
    add("")
    local builds, creatures = {}, {}
    for _, r in ipairs(runs or {}) do
        builds[tostring(r.build)] = true
        creatures[tostring(r.creature)] = (creatures[tostring(r.creature)] or 0) + 1
    end
    local blist = {}
    for b in pairs(builds) do blist[#blist + 1] = b end
    table.sort(blist)
    local nRuns = 0
    for _, r in ipairs(runs or {}) do if r.endless ~= "yes" then nRuns = nRuns + 1 end end   -- (an endless dive: its run's sequel)
    add(string.format("%d runs, %d waves. Builds: %s.", nRuns, #(waves or {}), (#blist > 0) and table.concat(blist, ", ") or "-"))
    add("")
    -- Per wave number: plain and themed waves (boss fights apart).
    add("## Waves (plain and themed)")
    add("")
    add("| Wave | n | time (median) | tail | tail share | wait | kills/s | longest no-kill | layers lost (mean) | mended / dealt | blocked | latched |")
    add("|---|---|---|---|---|---|---|---|---|---|---|---|")
    local byWave = {}
    for _, w in ipairs(waves or {}) do
        if w.theme ~= "boss" and w.result ~= "" then
            local n = tonumber(w.wave) or 0
            byWave[n] = byWave[n] or {}
            table.insert(byWave[n], w)
        end
    end
    local nums = {}
    for n in pairs(byWave) do nums[#nums + 1] = n end
    table.sort(nums)
    local function col(list, f) local out = {}; for _, w in ipairs(list) do out[#out + 1] = f(w) end; return out end
    for _, n in ipairs(nums) do
        local list = byWave[n]
        local time = median(col(list, function(w) return w.time end))
        local tail = median(col(list, function(w) return w.tail end))
        local dealt, mended = 0, 0
        for _, w in ipairs(list) do dealt, mended = dealt + (w.dealt or 0), mended + (w.mended or 0) end
        add(string.format("| %d | %d | %.0f s | %.0f s | %.0f%% | %.0f s | %.2f | %.1f s | %.2f | %.0f%% | %.1f | %.1f s |", n, #list,
            time, tail, (time and time > 0) and (100 * tail / time) or 0,
            median(col(list, function(w) return w.wait end)), median(col(list, function(w) return w.kps end)),
            median(col(list, function(w) return w.maxGap end)), mean(col(list, function(w) return w.layers end)),
            (dealt > 0) and (100 * mended / dealt) or 0, mean(col(list, function(w) return w.blocked end)),
            mean(col(list, function(w) return w.latched end))))
    end
    add("")
    -- Themes: each themed wave against the plain waves of its number.
    add("## Themed waves against plain ones (median time)")
    add("")
    local themes = {}
    for _, w in ipairs(waves or {}) do
        if w.theme ~= "" and w.theme ~= "boss" and w.result ~= "" then
            themes[w.theme] = themes[w.theme] or {}
            table.insert(themes[w.theme], w)
        end
    end
    local tlist = {}
    for t in pairs(themes) do tlist[#tlist + 1] = t end
    table.sort(tlist)
    if #tlist == 0 then add("(none yet)") end
    for _, t in ipairs(tlist) do
        local list = themes[t]
        add(string.format("- %s: %d waves, %.0f s (kills/s %.2f, layers lost %.2f)", t, #list,
            median(col(list, function(w) return w.time end)), median(col(list, function(w) return w.kps end)),
            mean(col(list, function(w) return w.layers end))))
    end
    add("")
    -- Bosses and champions.
    add("## Bosses and champions")
    add("")
    local bosses = {}
    for _, w in ipairs(waves or {}) do
        if w.theme == "boss" and w.result ~= "" then
            local k = tostring(w.boss)
            bosses[k] = bosses[k] or {}
            table.insert(bosses[k], w)
        end
    end
    local bl = {}
    for k in pairs(bosses) do bl[#bl + 1] = k end
    table.sort(bl)
    for _, k in ipairs(bl) do
        local list = bosses[k]
        local died = 0
        for _, w in ipairs(list) do if w.result == "died" then died = died + 1 end end
        add(string.format("- boss %s: %d fights, %.0f s median, %.2f layers lost, %d died there", k, #list,
            median(col(list, function(w) return w.time end)), mean(col(list, function(w) return w.layers end)), died))
    end
    local champs = {}
    for _, w in ipairs(waves or {}) do
        if tonumber(w.champ) then champs[#champs + 1] = w.champ end
    end
    if #champs > 0 then add(string.format("- champions: %d fought, %.0f s median from arrival to death", #champs, median(champs))) end
    if #bl == 0 and #champs == 0 then add("(none yet)") end
    add("")
    -- What cost layers, by depth.
    add("## What cost layers")
    add("")
    local causes, total = {}, 0
    for _, w in ipairs(waves or {}) do
        for c, n in tostring(w.hits or ""):gmatch("([^=;]+)=(%d+)") do
            causes[c] = (causes[c] or 0) + tonumber(n)
            total = total + tonumber(n)
        end
    end
    local cl = {}
    for c, n in pairs(causes) do cl[#cl + 1] = { c, n } end
    table.sort(cl, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    if #cl == 0 then add("(none yet)") end
    for i = 1, math.min(15, #cl) do
        add(string.format("- %s: %d (%.0f%%)", cl[i][1], cl[i][2], 100 * cl[i][2] / total))
    end
    add("")
    -- Runs.
    add("## Runs")
    add("")
    local ended = {}
    for _, r in ipairs(runs or {}) do
        local k = tostring(r.result)
        ended[k] = (ended[k] or 0) + 1
    end
    local el = {}
    for k, n in pairs(ended) do el[#el + 1] = k .. " " .. n end
    table.sort(el)
    add("Ended: " .. ((#el > 0) and table.concat(el, ", ") or "-"))
    local deaths = {}
    for _, r in ipairs(runs or {}) do
        if r.result == "dead" then deaths[#deaths + 1] = tonumber(r.wave) or 0 end
    end
    if #deaths > 0 then add(string.format("Deaths: median wave %.0f (of %d).", median(deaths), #deaths)) end
    return L
end

return PaceLog
