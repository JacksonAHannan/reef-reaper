-- Reef Reaper -- the profile: Cores, run counts, records and Workshop levels
-- (Phase 5).
-- Pure Lua except Save.load and Save.write, which take a filesystem
-- (love.filesystem, or a stand-in in the tests), so game.lua stays free of
-- LOVE calls (PLAN.md, "Saving").
--
-- The file is "key = value" lines of numbers; a dotted key nests
-- (best.wave = 7, creature.moray.wins = 1). It is parsed, never loaded as
-- Lua, so a save file cannot run code. Unknown keys and bad values are
-- skipped, so an older or damaged file never breaks the game. Every write
-- first copies the last good file to a backup, and loading falls back to the
-- backup when the main file is missing or unreadable.

local Threat = require("threat")

local Save = {}
-- 2: the five depth zones (threat.lua), from the old ten Threat levels;
-- 3: the Collection starts fresh with the card set (every card's badge and
-- variants found cleared once; Pearls, milestones and creature records kept:
-- the owner's pick, 2026-12-02).
-- 4: the card expansion opens by family (milestones.lua); every profile
-- from before keeps all of it open (the owner's pick, 2026-12-02).
-- 5: ten Threat levels, a I and a II of each zone (threat.lua); a zone a
-- profile had reached opens at its I (the owner's pick, 2026-12-04): its
-- open level, each creature's best and each card's badge, doubled.
-- 6: a new profile meets the game's systems in steps (milestones.lua
-- Milestones.closed); every profile that had played a run keeps all of them
-- open (allOpen; the owner's ladder, 2026-12-05).
-- 7: each creature opens its own depths (Save.openLevel; the owner,
-- 2026-12-07): the one level shared by all of them ("threat") is no longer
-- kept or read, so a creature that never won starts at Threat 0.
-- 8: Strong Acid left the Spitfin's Workshop (the owner, 2026-12-08): its
-- bought levels go and their Pearls come back (workshop.lua Workshop.refund).
Save.VERSION = 8
Save.FILE, Save.BACKUP = "profile.txt", "profile.bak"
Save.VARIANT_BIT = { shiny = 1, foil = 2, holo = 4, negative = 8 }

-- Whether profile p has found item id's variant v.
function Save.hasVariant(p, id, v)
    local m = p and p.variant and p.variant[id] or 0
    local bit = Save.VARIANT_BIT[v]
    return bit ~= nil and math.floor(m / bit) % 2 == 1
end

-- The currency is "cores" in the profile and the code, and is shown as
-- Pearls (renamed on screen at the user's request, 2026-11-29; the save key
-- stays, so profiles keep their balance).
-- Cores by progress (PLAN.md, "Failed-run payout"): each cleared wave, each
-- beaten boss, every KILLS_PER_CORE fish eaten, and a win. Estimates, to
-- balance once the Workshop gives Cores a price. (KILLS_PER_CORE was 25 until
-- the pace table's longer waves brought about 2.6x the fish, 2026-12-05: at 65
-- a Threat 0 win paid about what it had; 45 since the owner's base buff,
-- 2026-12-06: the early waves hold fewer fish, so a run dying in wave 2 or 3
-- still affords something in the Workshop.) (The scrap conversion in
-- the original plan has no counterpart now that meat is experience.)
Save.CORES_PER_WAVE, Save.CORES_PER_BOSS, Save.KILLS_PER_CORE, Save.CORES_FOR_WIN = 2, 8, 45, 20

-- allOpen: 1 for a profile from before the systems opened in steps.
local TOP = { "version", "cores", "coresEarned", "runs", "wins", "bosses", "prestige", "fish", "allOpen" }
-- winTime: the fastest win, s (0 = none); endless: the deepest endless wave;
-- reached: the deepest wave begun, and bosses: the most beaten in a run, both
-- noted for a run left part way too (Save.progress).
local BEST = { "wave", "score", "chain", "kills", "winTime", "endless", "reached", "bosses" }
-- threat: the highest Threat level the creature has won at (when wins > 0).
local PER_CREATURE = { "runs", "wins", "bestWave", "threat", "prestige" }   -- prestige: its Workshop tree's

local function set(list)
    local s = {}
    for _, k in ipairs(list) do s[k] = true end
    return s
end
local TOP_SET, BEST_SET, CREATURE_SET = set(TOP), set(BEST), set(PER_CREATURE)

-- What a run did once and the profile remembers having done (run[key][id],
-- game.lua Game.feat): kept as "key.id = 1".
Save.FEATS = { "champBeat", "fused", "flawless" }
-- The profile's tables of such flags.
local FLAGS = { "champBeat", "fused", "flawless", "achieved" }
local FLAG_SET = set(FLAGS)

function Save.defaults()
    -- beat: bosses beaten, by kind; milestone: milestones claimed (milestones.lua)
    -- tree: each creature's Workshop levels (workshop.lua); workshop and the
    -- top-level prestige are the old shared ones, read to migrate them.
    -- badge: each item's highest Threat won while holding it (the user's
    -- playtest notes, 2026-11-29: a badge for each difficulty, for every
    -- creature and item; a creature's is creature[id].threat).
    -- variant: each item's card variants found (a mask: 1 shiny, 2 foil,
    -- 4 holographic, 8 negative; Save.VARIANT_BIT), kept apart from badges.
    -- seen: the cards a run has offered (the Collection shows the rest as
    -- "?": discovery, the systems review 4.9, the owner's picks 2026-12-02).
    -- famBest: each family's highest rank (gems) grown in a run; expansion:
    -- the families whose expansion cards are bought open (milestones.lua).
    -- aspect: each creature's aspect family, by its index in Families.ORDER
    -- (the file holds numbers only). tips: the first-time tips shown (tips.lua).
    -- champBeat: champions eaten, by id; fused: fusions made, by duo;
    -- flawless: bosses beaten with no chitin layer lost, by kind (Save.FEATS);
    -- achieved: achievements unlocked (achievements.lua).
    local p = { best = {}, creature = {}, workshop = {}, beat = {}, milestone = {}, tree = {}, badge = {}, variant = {},
        seen = {}, famBest = {}, expansion = {}, aspect = {}, tips = {}, champBeat = {}, fused = {}, flawless = {},
        achieved = {} }
    for _, k in ipairs(TOP) do p[k] = 0 end
    for _, k in ipairs(BEST) do p.best[k] = 0 end
    p.version = Save.VERSION
    return p
end

local function creatureEntry(p, id)
    local c = p.creature[id]
    if not c then
        c = {}
        for _, k in ipairs(PER_CREATURE) do c[k] = 0 end
        p.creature[id] = c
    end
    return c
end

-- Parse a profile. Returns the profile and whether the text looked like a
-- profile at all (it names a version).
function Save.parse(text)
    local p = Save.defaults()
    local valid = false
    local seen = {}
    for line in (text or ""):gmatch("[^\r\n]+") do
        local key, v = line:match("^%s*([%w_%.]+)%s*=%s*(%S+)%s*$")
        local n = tonumber(v)
        -- Numbers only, finite and not negative.
        if key and n and n == n and n >= 0 and n < math.huge then
            local a, b, c = key:match("^([%w_]+)%.?([%w_]*)%.?([%w_]*)$")
            if a and b == "" and TOP_SET[a] then
                p[a] = n
                seen[a] = true
                if a == "version" then valid = true end
            elseif a == "best" and BEST_SET[b] and c == "" then
                p.best[b] = n
            elseif a == "creature" and b ~= "" and CREATURE_SET[c] then
                creatureEntry(p, b)[c] = n
            elseif a == "beat" and b ~= "" and c == "" then
                p.beat[b] = n
            elseif a == "workshop" and b ~= "" and c == "" then
                p.workshop[b] = math.floor(n)          -- workshop.lua ignores ids it does not know
            elseif a == "badge" and b ~= "" and c == "" then
                p.badge[b] = math.floor(n)
            elseif a == "variant" and b ~= "" and c == "" then
                p.variant[b] = math.floor(n) % 16
            elseif a == "seen" and b ~= "" and c == "" then
                if n > 0 then p.seen[b] = 1 end
            elseif a == "famBest" and b ~= "" and c == "" then
                p.famBest[b] = math.floor(n)
            elseif a == "expansion" and b ~= "" and c == "" then
                if n > 0 then p.expansion[b] = 1 end
            elseif a == "tips" and b ~= "" and c == "" then
                if n > 0 then p.tips[b] = 1 end
            elseif FLAG_SET[a] and b ~= "" and c == "" then
                if n > 0 then p[a][b] = 1 end
            elseif a == "aspect" and b ~= "" and c == "" then
                local fam = require("families").ORDER[math.floor(n)]
                if fam then p.aspect[b] = fam end
            elseif a == "tree" and b ~= "" and c ~= "" then
                p.tree[b] = p.tree[b] or {}
                p.tree[b][c] = math.floor(n)           -- workshop.lua ignores ids it does not know
            elseif a == "milestone" and b ~= "" and c == "" then
                p.milestone[b] = n
            end
        end
    end
    -- Profiles from before the depth zones (version 1): their Threat levels,
    -- 0-10, become zones, 0-4 (the deepest zone whose rules they had all
    -- reached): each creature's best win.
    local from = p.version or 1
    if valid and from < 2 then
        for _, c in pairs(p.creature) do c.threat = Threat.fromOld(c.threat) end
    end
    -- Profiles from before the card set (version 2 and older): the
    -- Collection starts fresh.
    if valid and from < 3 then p.badge, p.variant = {}, {} end
    -- Profiles from before the expansion opened by family: all of it open.
    if valid and from < 4 then
        for _, fam in ipairs(require("families").ORDER) do p.expansion[fam] = 1 end
    end
    -- Profiles of the five zones: each zone at its I (Midnight: Midnight I).
    if valid and from < 5 then
        for _, c in pairs(p.creature) do c.threat = Threat.clamp(2 * (c.threat or 0)) end
        for id, b in pairs(p.badge) do p.badge[id] = Threat.clamp(2 * b) end
    end
    -- A card badged or found in a variant was seen (the profiles from before
    -- the seen list).
    for id in pairs(p.badge) do p.seen[id] = 1 end
    for id in pairs(p.variant) do p.seen[id] = 1 end
    -- Profiles from before the systems opened in steps that had played a run
    -- (banked, or left part way: a card seen, a tip shown): all open, and the
    -- notes new with the steps counted as read.
    if valid and from < 6 and ((p.runs or 0) > 0 or next(p.seen) or next(p.tips)) then
        p.allOpen = 1
        for _, id in ipairs(require("tips").OPENING) do p.tips[id] = 1 end
    end
    -- Version 7 converts nothing: what a creature has open follows from its
    -- own wins (Save.openLevel), and an older file's shared "threat" line is
    -- a key no longer read.
    -- Removed Workshop items give their Pearls back; p.refunded, never
    -- written, tells the title (ui_settings.lua ui.loadProfile).
    if valid and from < 8 then
        local back = require("workshop").refund(p)
        if back > 0 then p.refunded = back end
    end
    if valid then p.version = Save.VERSION end
    -- Profiles from before the fish total and the bosses-by-kind counters:
    -- the first boss is always the Bloom Matriarch, and the best run's fish
    -- are a floor for the total.
    if valid and not seen.fish then
        p.fish = math.max(p.fish, p.best.kills)
        if p.bosses >= 1 and not p.beat.bloom then p.beat.bloom = 1 end
    end
    return p, valid
end

local function num(n)
    if n == math.floor(n) then return string.format("%d", n) end
    return string.format("%.3f", n)
end

function Save.serialize(p)
    local out = {}
    for _, k in ipairs(TOP) do out[#out + 1] = k .. " = " .. num(k == "version" and Save.VERSION or (p[k] or 0)) end
    for _, k in ipairs(BEST) do out[#out + 1] = "best." .. k .. " = " .. num(p.best[k] or 0) end
    local ids = {}
    for id in pairs(p.creature) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        for _, k in ipairs(PER_CREATURE) do
            out[#out + 1] = "creature." .. id .. "." .. k .. " = " .. num(p.creature[id][k] or 0)
        end
    end
    local kinds = {}
    for k in pairs(p.beat or {}) do kinds[#kinds + 1] = k end
    table.sort(kinds)
    for _, k in ipairs(kinds) do out[#out + 1] = "beat." .. k .. " = " .. num(p.beat[k]) end
    local items = {}
    for id in pairs(p.workshop or {}) do items[#items + 1] = id end
    table.sort(items)
    for _, id in ipairs(items) do out[#out + 1] = "workshop." .. id .. " = " .. num(p.workshop[id]) end
    local found = {}
    for id in pairs(p.variant or {}) do found[#found + 1] = id end
    table.sort(found)
    for _, id in ipairs(found) do out[#out + 1] = "variant." .. id .. " = " .. num(p.variant[id]) end
    local badged = {}
    for id in pairs(p.badge or {}) do badged[#badged + 1] = id end
    table.sort(badged)
    for _, id in ipairs(badged) do out[#out + 1] = "badge." .. id .. " = " .. num(p.badge[id]) end
    local seenIds = {}
    for id in pairs(p.seen or {}) do seenIds[#seenIds + 1] = id end
    table.sort(seenIds)
    for _, id in ipairs(seenIds) do out[#out + 1] = "seen." .. id .. " = 1" end
    local fams = {}
    for f in pairs(p.famBest or {}) do fams[#fams + 1] = f end
    table.sort(fams)
    for _, f in ipairs(fams) do out[#out + 1] = "famBest." .. f .. " = " .. num(p.famBest[f]) end
    local opened = {}
    for f in pairs(p.expansion or {}) do opened[#opened + 1] = f end
    table.sort(opened)
    for _, f in ipairs(opened) do out[#out + 1] = "expansion." .. f .. " = 1" end
    local shown = {}
    for id in pairs(p.tips or {}) do shown[#shown + 1] = id end
    table.sort(shown)
    for _, id in ipairs(shown) do out[#out + 1] = "tips." .. id .. " = 1" end
    for _, key in ipairs(FLAGS) do
        local flagged = {}
        for id in pairs(p[key] or {}) do flagged[#flagged + 1] = id end
        table.sort(flagged)
        for _, id in ipairs(flagged) do out[#out + 1] = key .. "." .. id .. " = 1" end
    end
    local aspected = {}
    for c in pairs(p.aspect or {}) do aspected[#aspected + 1] = c end
    table.sort(aspected)
    for _, c in ipairs(aspected) do
        for i, f in ipairs(require("families").ORDER) do
            if f == p.aspect[c] then out[#out + 1] = "aspect." .. c .. " = " .. i end
        end
    end
    local trees = {}
    for c in pairs(p.tree or {}) do trees[#trees + 1] = c end
    table.sort(trees)
    for _, c in ipairs(trees) do
        local ids = {}
        for id in pairs(p.tree[c]) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do out[#out + 1] = "tree." .. c .. "." .. id .. " = " .. num(p.tree[c][id]) end
    end
    local reached = {}
    for id in pairs(p.milestone or {}) do reached[#reached + 1] = id end
    table.sort(reached)
    for _, id in ipairs(reached) do out[#out + 1] = "milestone." .. id .. " = " .. num(p.milestone[id]) end
    return table.concat(out, "\n") .. "\n"
end

-- The Cores a finished run earns, more at a higher Threat (threat.lua).
function Save.payout(run)
    local base = (run.wavesCleared or 0) * Save.CORES_PER_WAVE
        + (run.bosses or 0) * Save.CORES_PER_BOSS
        + math.floor((run.kills or 0) / Save.KILLS_PER_CORE)
        + ((run.result == "won") and Save.CORES_FOR_WIN or 0)
        + (run.bonusPearls or 0)               -- Calm Waters with chitin and health full (game.lua)
    return math.floor(base * Threat.coreMul(run.threat) + 0.5)
end

-- The deepest Threat level a creature may be played at (the owner,
-- 2026-12-07: "you should need to unlock new depths by completing the previous
-- depth"; each creature its own): one past the deepest it has won at, or 0
-- before its first win.
function Save.openLevel(p, creatureId)
    local c = p and p.creature and p.creature[creatureId]
    if not c or (c.wins or 0) <= 0 then return 0 end
    return Threat.clamp((c.threat or 0) + 1)
end

-- The deepest level any creature has open (the records' DEPTH).
function Save.deepestOpen(p)
    local deepest = 0
    for id in pairs(p and p.creature or {}) do deepest = math.max(deepest, Save.openLevel(p, id)) end
    return deepest
end

-- An endless dive ends (its win was banked when it was won): the deepest
-- wave reached, and ENDLESS_PEARLS for each wave cleared past the last, times
-- the Threat bonus. Returns the Pearls earned and whether it is a record.
Save.ENDLESS_PEARLS = 15
function Save.recordEndless(p, run, wave, coreMul)
    Save.feats(p, run)
    local cleared = math.max(0, (run.wavesCleared or wave) - (run.endlessFrom or wave))
    local earned = math.floor(cleared * Save.ENDLESS_PEARLS * (coreMul or 1) + 0.5)
    p.cores = p.cores + earned
    p.coresEarned = p.coresEarned + earned
    local record = wave > (p.best.endless or 0)
    if record then p.best.endless = wave end
    return earned, record
end

-- Whether profile p has seen card id offered (the Collection's discovery).
function Save.hasSeen(p, id)
    return (p and p.seen and p.seen[id]) ~= nil
end

-- The cards run offered or took join p's seen list, and how far it got is
-- kept (Save.progress). (Save.record does it; main.lua too for a run left
-- from the pause menu, which is not banked.)
function Save.see(p, run)
    Save.progress(p, run)
    p.seen = p.seen or {}
    for id in pairs(run.seen or {}) do p.seen[id] = 1 end
    for _, id in ipairs(run.picks or {}) do p.seen[id] = 1 end
    for _, v in ipairs(run.variants or {}) do if v.id then p.seen[v.id] = 1 end end
end

-- The run's feats (Save.FEATS) join the profile's. They are flags, so a run
-- counted twice (left, continued, ended) adds nothing.
function Save.feats(p, run)
    for _, key in ipairs(Save.FEATS) do
        p[key] = p[key] or {}
        for id in pairs(run[key] or {}) do p[key][id] = 1 end
    end
end

-- How far run got, for the milestones that open the game's systems
-- (milestones.lua), and its feats: kept for a run left part way too.
function Save.progress(p, run)
    Save.feats(p, run)
    p.best.reached = math.max(p.best.reached or 0, run.reached or 0)
    p.best.bosses = math.max(p.best.bosses or 0, run.bosses or 0)
end

-- Bank a finished run into the profile: Cores, counts, records. Returns the
-- Cores earned and the records it beat ({ wave = true, ... }); a win that
-- opens a deeper level for the creature reports it (beat.threat, the level;
-- beat.creature).
function Save.record(p, run, score, creatureId)
    Save.see(p, run)
    -- Each family's highest rank grown (the expansion's milestones).
    p.famBest = p.famBest or {}
    for fam, n in pairs(run.famPeak or {}) do
        if n > (p.famBest[fam] or 0) then p.famBest[fam] = n end
    end
    local earned = Save.payout(run)
    local won = run.result == "won"
    p.cores = p.cores + earned
    p.coresEarned = p.coresEarned + earned
    p.runs = p.runs + 1
    p.bosses = p.bosses + (run.bosses or 0)
    p.fish = p.fish + (run.kills or 0)
    for kind in pairs(run.beaten or {}) do p.beat[kind] = (p.beat[kind] or 0) + 1 end
    if won then p.wins = p.wins + 1 end

    local beat = {}
    local function higher(key, v)
        if (v or 0) > p.best[key] then p.best[key], beat[key] = v, true end
    end
    higher("wave", run.wavesCleared)
    higher("score", math.floor(score or 0))
    higher("chain", run.bestChain)
    higher("kills", run.kills)
    if won and (p.best.winTime == 0 or run.time < p.best.winTime) then
        p.best.winTime, beat.winTime = run.time, true
    end
    local level = Threat.clamp(run.threat)

    if creatureId then
        local c = creatureEntry(p, creatureId)
        local open = Save.openLevel(p, creatureId)
        c.runs = c.runs + 1
        if won then
            c.threat = (c.wins > 0) and math.max(c.threat, level) or level
            c.wins = c.wins + 1
            local now = Save.openLevel(p, creatureId)
            if now > open then beat.threat, beat.creature = now, creatureId end
        end
        if (run.wavesCleared or 0) > c.bestWave then c.bestWave = run.wavesCleared end
    end
    -- Every variant taken this run is found (won or not).
    p.variant = p.variant or {}
    for _, v in ipairs(run.variants or {}) do
        local bit = Save.VARIANT_BIT[v.variant]
        if bit then
            local m = p.variant[v.id] or 0
            if math.floor(m / bit) % 2 == 0 then p.variant[v.id] = m + bit end
        end
    end
    -- A win badges every item taken this run with its Threat (the highest).
    if won then
        p.badge = p.badge or {}
        for _, id in ipairs(run.picks or {}) do
            if (p.badge[id] or -1) < level then p.badge[id] = level end
        end
    end
    return earned, beat
end

-- Load from fs (love.filesystem's read/getInfo): the main file, else the
-- backup, else a new profile.
function Save.load(fs)
    for _, name in ipairs({ Save.FILE, Save.BACKUP }) do
        if fs.getInfo(name) then
            local text = fs.read(name)
            local p, valid = Save.parse(text)
            if valid then return p, name end
        end
    end
    return Save.defaults(), nil
end

-- Called with the profile before each write, when set (achievements.lua
-- Achievements.start: every change worth saving is a chance to have earned
-- one). A fault in it never stops the write.
Save.beforeWrite = nil

-- Write to fs, first keeping the last good file as the backup. Returns
-- whether the write succeeded.
function Save.write(fs, p)
    if Save.beforeWrite then
        local ok, err = pcall(Save.beforeWrite, p)
        if not ok then print("Save.beforeWrite: " .. tostring(err)) end
    end
    if fs.getInfo(Save.FILE) then
        local old = fs.read(Save.FILE)
        local _, valid = Save.parse(old)
        if valid then fs.write(Save.BACKUP, old) end
    end
    return fs.write(Save.FILE, Save.serialize(p)) and true or false
end

-- Erase all progress (2026-12-05, the owner's list for 1.0: an erase-progress
-- option): a fresh profile, saved over the old. The old one is kept first as
-- profile-erased-<stamp>.txt (never read again by the game), so an erase
-- made by mistake can still be put back by hand. Returns the new profile and
-- the kept file's name (nil when there was nothing to keep).
function Save.erase(fs, stamp)
    local kept
    if fs.getInfo(Save.FILE) then
        kept = "profile-erased-" .. tostring(stamp) .. ".txt"
        fs.write(kept, fs.read(Save.FILE))
    end
    local p = Save.defaults()
    fs.write(Save.FILE, Save.serialize(p))
    if fs.getInfo(Save.BACKUP) then fs.write(Save.BACKUP, Save.serialize(p)) end   -- (no way back through the backup)
    return p, kept
end

return Save
