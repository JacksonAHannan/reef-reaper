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
--   layers  hits taken, on the chitin or the health (a fatal hit too; the
--           name kept from the chitin layers before W52, health.lua);
--           passes, hits met while untouchable; hits, what hit it (cause -> n)
--   dashes, dealt (damage dealt, overkill left out), mended (health the
--   Wrasses mended), blocked (globs glanced off shells), warded (damage the
--   Bellshells' wards took away), latched (seconds slowed by Latchers),
--   champ (seconds from a champion's arrival to its death)
--   grazes  enemy shots it swam or dashed close past untouched (game.lua
--           Game.grazed, W56: close calls pay), paid or not; dashGrazes,
--           those of them made dashing (W59: they pay half)
--   m       real (wall-clock) seconds by screen, unscaled by GAME SPEED
--           (2026-12-05, the owner's 20-minute run: how much of one is menus):
--           fight (in play), then the menus from its end to the next one's
--           start: shop (the growth picks opened in it too), picks (stat
--           picks), spoils (a boss's spoils, trophies, keystones), molt, tide
--           (the tide or route screen; a water taken from the shop is the
--           shop's), descent, other (the clear's swim and the rest); body
--           (YOUR BODY) and pause, whenever opened, mid-wave too. away and
--           mAway: pauses longer than AWAY s (their count, and their
--           seconds, which are inside pause too): away from the keyboard,
--           not deciding. A record from before this has no m: not recorded.
--
-- The choices (playtest/choices-v1.csv; 2026-12-05, for the outside
-- playtest: the waves' log told nothing of what was picked). game.lua and
-- shop.lua add a row (run.choices) for each option put before the player as
-- it leaves them, and for what was done there:
--   wave    the wave last begun
--   at      shop; molt (the shop after a molt); spoils; keystone (a boss's
--           keystone pick); stat (a level's stat pick); trophy, or another
--           pick screen's kind; tide; descent; fusion
--   event   taken: buy, tray (bought into the tray), pick. Not taken: skip
--           (the screen left or rerolled, or another taken), banish.
--           Done: upgrade, sell, reroll; fuse (a pair fused)
--   id      the card, stat, trophy, water, stop or duo
--   tier, variant   the card's
--   price   meat: an offer's price, an upgrade's cost, a sale's pay, a reroll's cost
--   purse   meat in hand after it
--   note    buy: the card it moved off its part (id:tray or id:sold);
--           sell: "tray" for a spare; tide: the water's route theme;
--           fuse: its two cards
-- Offers still on screen when a run is left have no row.
--
-- The run's row ends with cheats (yes when the F1 cheats were on at any time
-- in the run, or something they leave on was: PaceLog.cheat) and release
-- (yes for a store build, build.lua).

local PaceLog = {}

PaceLog.AWAY = 60
-- The screens counted as menus (pause is counted apart): the field, the
-- column, the report's heading.
PaceLog.MENUS = {
    { "shop", "mShop", "shop" }, { "picks", "mPicks", "stat picks" }, { "spoils", "mSpoils", "spoils, trophies" },
    { "molt", "mMolt", "molt" }, { "tide", "mTide", "tide, route" }, { "descent", "mDescent", "descent" },
    { "body", "mBody", "YOUR BODY" }, { "other", "mOther", "other" },
}

PaceLog.VERSION = 1
PaceLog.COLUMNS = { "date", "build", "seed", "creature", "threat", "speed", "wave", "theme", "boss", "result",
    "time", "tail", "wait", "kills", "kps", "maxGap", "layers", "passes", "dashes", "dealt", "mended",
    "blocked", "warded", "latched", "champ", "hits",
    -- (appended 2026-12-05; older rows end before them)
    "fight", "mShop", "mPicks", "mSpoils", "mMolt", "mTide", "mDescent", "mBody", "mOther", "mPause", "away", "mAway",
    -- (appended 2026-12-07, W56)
    "grazes",
    -- (appended 2026-12-07, W59)
    "dashGrazes" }
PaceLog.RUN_COLUMNS = { "date", "build", "seed", "creature", "threat", "speed", "result", "wave", "time", "kills",
    "layers", "cause", "cards", "endless",
    -- (appended 2026-12-05: real seconds; the share in percent)
    "combat", "menus", "paused", "menuShare", "away", "mAway", "cheats", "release" }
PaceLog.CHOICE_COLUMNS = { "date", "build", "seed", "creature", "threat", "wave", "at", "event", "id", "tier",
    "variant", "price", "purse", "note" }
PaceLog.WAVES_FILE = "playtest/waves-v" .. PaceLog.VERSION .. ".csv"
PaceLog.RUNS_FILE = "playtest/runs-v" .. PaceLog.VERSION .. ".csv"
PaceLog.CHOICES_FILE = "playtest/choices-v" .. PaceLog.VERSION .. ".csv"

local function cur(state) local run = state and state.run; return run and run.paceCur end

local function newRecord(state, theme, boss)
    return { wave = state.wave or 0, theme = theme or "", boss = boss, result = "", time = 0, tail = 0, wait = 0,
        kills = 0, gap = 0, maxGap = 0, layers = 0, passes = 0, hits = {}, dashes = 0, dealt = 0, mended = 0,
        blocked = 0, warded = 0, latched = 0, grazes = 0, dashGrazes = 0,
        m = { fight = 0, shop = 0, picks = 0, spoils = 0, molt = 0, tide = 0, descent = 0, body = 0, other = 0,
            pause = 0, away = 0, mAway = 0 } }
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

-- What reached the creature (game.lua logHit's outcome and cause). A hit
-- taken: on the chitin, through it to the health, on the health alone, fatal.
local TAKEN = { ["cracked chitin"] = true, ["chitin+health"] = true, health = true, fatal = true }
function PaceLog.hit(state, outcome, cause)
    local w = cur(state)
    if not w then return end
    if TAKEN[outcome] then
        w.layers = w.layers + 1
        local c = cause and (tostring(cause.kind) .. (cause.who and (":" .. tostring(cause.who)) or "")) or "?"
        w.hits[c] = (w.hits[c] or 0) + 1
    elseif tostring(outcome):find("^untouchable") then
        w.passes = w.passes + 1
    elseif outcome == "graze" or outcome == "dashgraze" then
        w.grazes = (w.grazes or 0) + 1
        if outcome == "dashgraze" then w.dashGrazes = (w.dashGrazes or 0) + 1 end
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
-- Choices and cheats
-- ---------------------------------------------------------------------------

-- One row. c (optional): id, tier, variant, price, note.
function PaceLog.choice(state, at, event, c)
    local run = state and state.run
    if not run then return end
    c = c or {}
    run.choices = run.choices or {}
    run.choices[#run.choices + 1] = { wave = state.wave or 0, at = at, event = event, id = c.id, tier = c.tier,
        variant = c.variant, price = c.price, purse = state.purse or 0, note = c.note }
end

-- The shop's screen, as at names it.
function PaceLog.shopAt(shop)
    if not shop then return "shop" end
    if shop.spoils then return shop.keystones and "keystone" or "spoils" end
    return shop.molt and "molt" or "shop"
end

-- The shop's offer i, as it is now.
function PaceLog.shopOffer(state, i, event, price, note)
    local s = state.shop
    PaceLog.choice(state, PaceLog.shopAt(s), event,
        { id = s.offers[i], tier = s.tiers[i], variant = s.variants[i], price = price, note = note })
end

-- A pick screen's offer i (state.draft).
function PaceLog.draftOffer(state, i, event)
    local d = state.draft
    PaceLog.choice(state, d.kind, event,
        { id = d.offers[i], tier = d.tiers and d.tiers[i], variant = d.variants and d.variants[i] })
end

-- Its offers go untaken (but the one taken).
function PaceLog.draftPass(state, taken)
    for i = 1, #state.draft.offers do
        if i ~= taken then PaceLog.draftOffer(state, i, "skip") end
    end
end

-- A screen of one choice among ids (the tide, the descent's stop): i picked.
function PaceLog.pickOne(state, at, ids, i, notes)
    for k, id in ipairs(ids) do
        PaceLog.choice(state, at, (k == i) and "pick" or "skip", { id = id, note = notes and notes[k] })
    end
end

-- A cheat was on in this run (main.lua, each frame one is).
function PaceLog.cheat(state)
    if state and state.run then state.run.cheats = true end
end

-- ---------------------------------------------------------------------------
-- Real time by screen (main.lua ui.paceScreen, once a frame)
-- ---------------------------------------------------------------------------

-- The screen a run is on, as m names it; nil off a run (the title, the
-- summaries). body: YOUR BODY is open.
function PaceLog.screenOf(state, body)
    local run, mode = state and state.run, state and state.mode
    if not run or mode == "title" or mode == "gameover" or mode == "victory" then return nil end
    if body then return "body" end
    if mode == "paused" then return "pause" end
    if mode == "playing" or mode == "rescue" then return run.paceCur and "fight" or "other" end
    if mode == "tide" or mode == "descent" then return mode end
    if mode == "draft" and not (state.draft and state.draft.fromShop) then
        local kind = state.draft and state.draft.kind
        if kind == "stat" then return "picks" end
        if kind == "trophy" or kind == "boss" then return "spoils" end
        if kind == "molt" then return "molt" end
        return "other"
    end
    if mode == "shop" or mode == "draft" then          -- (the shop, or a growth pick opened in it)
        local shop = state.shop
        if shop and (shop.spoils or shop.keystones) then return "spoils" end
        if shop and shop.molt then return "molt" end
        return "shop"
    end
    return "other"
end

-- Called each frame with the real time t (s): the time since the last call
-- goes to the screen seen then, on the record playing then, or else the last
-- one ended (so a gap belongs to the wave or fight it follows). watch: the
-- caller's own table, kept between calls (never in the run, which is saved).
function PaceLog.observe(watch, state, body, t)
    local rec, screen = watch.rec, watch.screen
    if rec and screen and t > watch.t then
        local m, d = rec.m, t - watch.t
        m[screen] = m[screen] + d
        if screen == "pause" then
            local before = watch.paused
            watch.paused = before + d
            if before > PaceLog.AWAY then
                m.mAway = m.mAway + d
            elseif watch.paused > PaceLog.AWAY then                -- (the whole pause, once it is long)
                m.away, m.mAway = m.away + 1, m.mAway + watch.paused
            end
        end
    end
    local nextScreen = PaceLog.screenOf(state, body)
    local nextRec
    if nextScreen then
        local run = state.run
        nextRec = run.paceCur or (run.waves and run.waves[#run.waves])
        if nextRec and not nextRec.m then nextRec = nil end        -- (from an older build's save)
    end
    if not (screen == "pause" and nextScreen == "pause" and nextRec == rec) then watch.paused = 0 end
    watch.rec, watch.screen, watch.t = nextRec, nextScreen, t
end

-- A record's menu seconds (pause apart), or nil when not recorded.
function PaceLog.menuTime(w)
    if not (w and w.m) then return nil end
    local s = 0
    for _, e in ipairs(PaceLog.MENUS) do s = s + w.m[e[1]] end
    return s
end

-- The run's real seconds: combat, menus, paused, menuShare (percent of
-- combat and menus; pauses left out), away, mAway. Nil when it has no
-- record, or any is from before the screens were timed (a run continued from
-- an older build's save).
function PaceLog.totals(run)
    local list = run and run.waves or {}
    if #list == 0 then return nil end
    local v = { combat = 0, menus = 0, paused = 0, away = 0, mAway = 0 }
    for _, w in ipairs(list) do
        if not w.m then return nil end
        v.combat, v.menus, v.paused = v.combat + w.m.fight, v.menus + PaceLog.menuTime(w), v.paused + w.m.pause
        v.away, v.mAway = v.away + w.m.away, v.mAway + w.m.mAway
    end
    local all = v.combat + v.menus
    v.menuShare = (all > 0) and (100 * v.menus / all) or 0
    return v
end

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
function PaceLog.choiceHeader() return table.concat(PaceLog.CHOICE_COLUMNS, ",") end

-- The run's choices as CSV lines, from row `from` on. meta as for waveRows.
function PaceLog.choiceRows(run, meta, from)
    local rows = {}
    local list = run and run.choices or {}
    for i = from or 1, #list do
        local cells = {}
        for k, c in ipairs(PaceLog.CHOICE_COLUMNS) do
            local v = list[i][c]
            if k <= 5 then v = meta[c] end
            cells[k] = fmt(v)
        end
        rows[#rows + 1] = table.concat(cells, ",")
    end
    return rows
end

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
            latched = w.latched, champ = w.champ or "", hits = hitsText(w.hits), grazes = w.grazes or "",
            dashGrazes = w.dashGrazes or "",
        }
        if w.m then
            v.fight, v.mPause, v.away, v.mAway = w.m.fight, w.m.pause, w.m.away, w.m.mAway
            for _, e in ipairs(PaceLog.MENUS) do v[e[2]] = w.m[e[1]] end
        end
        local cells = {}
        for i, c in ipairs(PaceLog.COLUMNS) do cells[i] = fmt(v[c]) end
        rows[#rows + 1] = table.concat(cells, ",")
    end
    return rows
end

-- The run as one CSV line. meta as above, plus result, wave, time, kills,
-- cause, cards (how many), endless, release.
function PaceLog.runRow(run, meta)
    local layers = 0
    for _, w in ipairs(run and run.waves or {}) do layers = layers + w.layers end
    local v = {}
    for k, x in pairs(meta) do v[k] = x end
    v.layers = layers
    v.cheats = (run and run.cheats) and "yes" or "no"
    for k, x in pairs(PaceLog.totals(run) or {}) do v[k] = x end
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
    local L = { "Wave by wave (time; tail: after the last fish set out; wait: thin water, fish still to come; menus: real time in menus up to the next, pauses apart):",
        "  wave  what            time   tail   wait  kills  kills/s  no-kill  layers  dashes  grazes  mended  blocked   menus" }
    for _, w in ipairs(run and run.waves or {}) do
        local what = (w.theme == "boss") and ("boss " .. tostring(w.boss or "")) or ((w.theme ~= "") and w.theme or "plain")
        local menus = PaceLog.menuTime(w)
        L[#L + 1] = string.format("  %4d  %-14s %6s %6s %6s %6d %8.2f %7.1fs %7d %7d %7d %7d %8d %7s%s",
            w.wave, what:sub(1, 14), mmss(w.time), mmss(w.tail), mmss(w.wait), w.kills,
            (w.time > 0) and (w.kills / w.time) or 0, w.maxGap, w.layers, w.dashes, w.grazes or 0, math.floor(w.mended + 0.5), w.blocked,
            menus and mmss(menus) or "-",
            (w.result ~= "" and w.result ~= "cleared") and ("  " .. w.result) or "")
    end
    return L
end

-- The run's close calls in a line, for lastrun.txt (game.lua Game.grazed,
-- W56: close calls pay).
function PaceLog.grazeLine(run)
    local z = run and run.grazes or {}
    local G = require("clarity").GRAZE
    return string.format("Close calls: %d grazes (%d dashing), %d paid (%d meat; %.2f of a dash each, %.2f dashing)",
        z.n or 0, z.dash or 0, z.paid or 0, z.meat or 0, G.DASH, G.DASH * G.DASHING)
end

-- The run's real time in a line, for lastrun.txt.
function PaceLog.timeLine(run)
    local v = PaceLog.totals(run)
    if not v then return "Real time in combat and menus: not recorded." end
    local away = (v.away > 0) and string.format(" (away from the keyboard: %d pause(s) over %d s, %s)",
        v.away, PaceLog.AWAY, mmss(v.mAway)) or ""
    return string.format("Real time: combat %s, menus %s (%.0f%% of the two), paused %s%s.", mmss(v.combat), mmss(v.menus),
        v.menuShare, mmss(v.paused), away)
end

-- ---------------------------------------------------------------------------
-- Reading it back (tools/playtest)
-- ---------------------------------------------------------------------------

-- A file begun by an older build keeps its shorter header while newer rows
-- are appended: cells past it are named from today's columns (which only
-- ever grow at the end). The file itself is never rewritten.
local function fullHeader(head)
    for _, cols in ipairs({ PaceLog.COLUMNS, PaceLog.RUN_COLUMNS, PaceLog.CHOICE_COLUMNS }) do
        local same = #head <= #cols
        for i = 1, #head do same = same and head[i] == cols[i] end
        if same then return cols end
    end
    return head
end

-- CSV text -> rows (tables by column name; numbers as numbers).
function PaceLog.parse(text)
    local rows, head = {}, nil
    for line in (text or ""):gmatch("[^\r\n]+") do
        local cells = {}
        for c in (line .. ","):gmatch("([^,]*),") do cells[#cells + 1] = c end
        if not head then
            head = fullHeader(cells)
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

local function rowMenus(w)
    local s = 0
    for _, e in ipairs(PaceLog.MENUS) do s = s + (tonumber(w[e[2]]) or 0) end
    return s
end

-- The report's menu time after each wave and boss fight, by screen.
local function reportMenus(add, waves)
    add("## Menu time after each wave, by screen (real seconds, medians)")
    add("")
    local groups, keys, old = {}, {}, 0
    for _, w in ipairs(waves or {}) do
        if w.result ~= "" then
            if not tonumber(w.fight) then
                old = old + 1
            else
                local boss = w.theme == "boss"
                local n = tonumber(w.wave) or 0
                local key = n * 2 + (boss and 1 or 0)
                if not groups[key] then
                    groups[key] = { name = (boss and "boss at wave " or "wave ") .. n }
                    keys[#keys + 1] = key
                end
                table.insert(groups[key], w)
            end
        end
    end
    table.sort(keys)
    if #keys == 0 then
        add((old > 0) and string.format("Menu time: not recorded (%d rows from before it was logged).", old) or "(none yet)")
        add("")
        return
    end
    local head, rule = "| After | n |", "|---|---|"
    for _, e in ipairs(PaceLog.MENUS) do head, rule = head .. " " .. e[3] .. " |", rule .. "---|" end
    add(head .. " all menus | pause | pauses over " .. PaceLog.AWAY .. " s (count) |")
    add(rule .. "---|---|---|")
    for _, key in ipairs(keys) do
        local list = groups[key]
        local function med(f)
            local out = {}
            for _, w in ipairs(list) do out[#out + 1] = f(w) end
            return median(out)
        end
        local line = string.format("| %s | %d |", list.name, #list)
        for _, e in ipairs(PaceLog.MENUS) do
            line = line .. string.format(" %.0f s |", med(function(w) return tonumber(w[e[2]]) or 0 end))
        end
        local away = 0
        for _, w in ipairs(list) do away = away + (tonumber(w.away) or 0) end
        add(line .. string.format(" %.0f s | %.0f s | %d |", med(rowMenus),
            med(function(w) return tonumber(w.mPause) or 0 end), away))
    end
    add("")
    add("Each screen's median is its own, so they need not add up to the median of all menus. YOUR BODY and pauses opened mid-wave count in that wave's row.")
    if old > 0 then add(string.format("Menu time not recorded in %d older rows.", old)) end
    add("")
end

-- The report's runs: combat against menus.
local function reportRunTimes(add, runs)
    add("")
    add("### Combat against menus (real time)")
    add("")
    if #(runs or {}) == 0 then add("(none yet)"); return end
    add("| Run | creature | result | wave | combat | menus | menu share | paused | pauses over " .. PaceLog.AWAY .. " s |")
    add("|---|---|---|---|---|---|---|---|---|")
    local shares = {}
    for _, r in ipairs(runs) do
        local head = string.format("| %s%s | %s | %s | %s |", tostring(r.date),
            (r.endless == "yes") and " (endless: the whole run)" or "", tostring(r.creature), tostring(r.result), tostring(r.wave))
        if tonumber(r.combat) then
            add(head .. string.format(" %s | %s | %.0f%% | %s | %d |", mmss(r.combat), mmss(r.menus), r.menuShare,
                mmss(r.paused), r.away))
            if r.endless ~= "yes" then shares[#shares + 1] = r.menuShare end
        else
            add(head .. " not recorded | not recorded | not recorded | not recorded | not recorded |")
        end
    end
    add("")
    if #shares > 0 then
        add(string.format("Menu share (menus against combat and menus, pauses left out): median %.0f%% of %d runs.",
            median(shares), #shares))
    else
        add("Menu share: not recorded.")
    end
end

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
    reportMenus(add, waves)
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
    reportRunTimes(add, runs)
    return L
end

return PaceLog
