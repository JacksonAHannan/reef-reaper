-- Achievements (achievements.lua): the list, each one's test on made-up
-- profiles, awarding from a profile that had played before them, and the
-- feats a run records for them (game.lua Game.feat, save.lua Save.FEATS).
local Lang = require("lang")
local Achievements = require("achievements")
local Boss = require("boss")
local Cards = require("cards")
local Champions = require("champions")
local Creatures = require("creatures")
local Families = require("families")
local Fishbook = require("fishbook")
local Game = require("game")
local Platform = require("platform")
local Pool = require("pool")
local Save = require("save")
local Workshop = require("workshop")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function memfs()
    local files = {}
    return {
        files = files,
        getInfo = function(name) return files[name] and { type = "file" } or nil end,
        read = function(name) return files[name] end,
        write = function(name, text) files[name] = text; return true end,
    }
end

local function creature(p, id, fields)
    local c = { runs = 0, wins = 0, bestWave = 0, threat = 0, prestige = 0 }
    for k, v in pairs(fields or {}) do c[k] = v end
    p.creature[id] = c
end

local function cardIds()
    local out = {}
    for id in pairs(Cards.DEFS) do out[#out + 1] = id end
    table.sort(out)
    return out
end

local function cards(set, n)
    local ids = cardIds()
    assert(#ids >= n, "the game has fewer than " .. n .. " cards")
    for i = 1, n do set[ids[i]] = 1 end
end

local function fish(p, n)
    for i = 1, n do p.seen[Fishbook.key(Fishbook.ORDER[i])] = 1 end
end

local function winsWith(p, n)
    for i = 1, n do creature(p, Creatures.ORDER[i], { runs = 1, wins = 1 }) end
end

local function won(id, threat)
    return function(p) creature(p, id, { runs = 1, wins = 1, threat = threat }) end
end

local function maxTree(p, id, short)
    p.tree[id] = {}
    local order = Workshop.orderFor(id)
    for i, item in ipairs(order) do
        p.tree[id][item] = Workshop.max(item) - ((short and i == #order) and 1 or 0)
    end
end

local function set(fn) return function(p) fn(p) end end
local function top(key, v) return set(function(p) p[key] = v end) end
local function bestOf(key, v) return set(function(p) p.best[key] = v end) end
local function famAt(n, rank)
    return set(function(p) for i = 1, n do p.famBest[Families.ORDER[i]] = rank end end)
end

-- For each achievement: a profile that falls short of it, and one that has it.
local CASES = {
    first_dive = { top("runs", 0), top("runs", 1) },
    past_shallows = { bestOf("wave", 3), bestOf("wave", 4) },
    abyss = { bestOf("wave", 8), bestOf("reached", 9) },                    -- (wave 9 begun)
    first_giant = { top("wins", 0), bestOf("bosses", 1) },                  -- (a run left after it counts)
    gulpers_bane = { set(function(p) p.beat[Boss.forDepth(1)] = 9 end), set(function(p) p.beat[Boss.forDepth(2)] = 1 end) },
    third_depth = { set(function(p) p.beat[Boss.forDepth(2)] = 9 end), set(function(p) p.beat[Boss.forDepth(3)] = 1 end) },
    apex = { top("wins", 0), top("wins", 1) },
    win_spitfin = { won("harpoon_eel", 0), won("spitfin", 0) },
    win_tiger = { won("spitfin", 0), won("harpoon_eel", 0) },
    win_moray = { won("spitfin", 0), won("moray", 0) },
    win_medusa = { won("spitfin", 0), won("glass_medusa", 0) },
    win_deepshell = { won("spitfin", 0), won("deepshell", 0) },
    win_angler = { won("spitfin", 0), won("anglerfish", 0) },
    every_predator = { set(function(p) winsWith(p, #Creatures.ORDER - 1) end), set(function(p) winsWith(p, #Creatures.ORDER) end) },
    twilight_win = { won("moray", 1), won("moray", 2) },
    rising_tide = { won("moray", 3), won("moray", 4) },
    abyssal_win = { won("moray", 5), won("moray", 6) },
    deep_wakes = { won("moray", 7), won("moray", 8) },
    the_bottom = { won("moray", 8), won("moray", 9) },
    devourer = { top("fish", 6499), top("fish", 6500) },
    bottomless = { top("fish", 25999), top("fish", 26000) },
    feast = { bestOf("kills", 2199), bestOf("kills", 2200) },
    unbroken = { bestOf("chain", 124), bestOf("chain", 125) },
    quick_kill = { bestOf("winTime", 2100), bestOf("winTime", 2099) },
    old_hunter = { top("runs", 49), top("runs", 50) },
    endless_16 = { bestOf("endless", 15), bestOf("endless", 16) },
    endless_24 = { bestOf("endless", 23), bestOf("endless", 24) },
    family_ties = { famAt(7, 3), famAt(1, 4) },
    pure_blood = { famAt(7, 5), famAt(1, 6) },
    all_families = { famAt(6, 6), famAt(7, 4) },
    pearls_1000 = { top("coresEarned", 999), top("coresEarned", 1000) },
    pearls_10000 = { top("coresEarned", 9999), top("coresEarned", 10000) },
    fully_grown = { set(function(p) maxTree(p, "moray", true) end), set(function(p) maxTree(p, "moray") end) },
    second_skin = { set(function(p) maxTree(p, "moray") end), set(function(p) creature(p, "moray", { prestige = 1 }) end) },
    first_variant = { set(function(p) p.variant.spread = 0 end), set(function(p) p.variant.spread = 8 end) },
    all_variants = { set(function(p) p.variant.spread, p.variant.skewer = 3, 6 end),
        set(function(p) p.variant.spread, p.variant.skewer = 3, 12 end) },
    cards_seen = { set(function(p) cards(p.seen, 99); fish(p, 12) end), set(function(p) cards(p.seen, 100) end) },
    cards_won = { set(function(p) cards(p.badge, 49); p.badge.no_such_card = 1 end), set(function(p) cards(p.badge, 50) end) },
    field_notes = { set(function(p) fish(p, 11); cards(p.seen, 20) end), set(function(p) fish(p, 12) end) },
    whole_book = { set(function(p) fish(p, #Fishbook.ORDER - 1) end), set(function(p) fish(p, #Fishbook.ORDER) end) },
    all_champions = {                                                       -- (eaten, not just met)
        set(function(p)
            for _, id in ipairs(Champions.ORDER) do p.seen[Fishbook.champKey(id)] = 1 end
            p.champBeat.bellwether, p.champBeat.tyrant = 1, 1
        end),
        set(function(p) for _, id in ipairs(Champions.ORDER) do p.champBeat[id] = 1 end end) },
    first_fusion = { top("wins", 3), set(function(p) p.fused.caustic_rot = 1 end) },
    flawless_boss = { set(function(p) p.beat.jelly = 5 end), set(function(p) p.flawless.jelly = 1 end) },
    whaler = { set(function(p) creature(p, "harpoon_eel", { bestWave = 7 }); creature(p, "moray", { bestWave = 12 }) end),
        set(function(p) creature(p, "harpoon_eel", { bestWave = 8 }) end) },
}

local function ids(list)
    local out = {}
    for _, a in ipairs(list) do out[a.id] = true end
    return out
end

-- (W75, the owner 2026-12-08: "Trophy Case" clashed with the bosses'
-- trophies. The id and the store's id stay, so what is unlocked stays.)
local function renamed(t)
    local a = Achievements.BY_ID.cards_won
    t.eq(Achievements.name(a), "Shapeshifter")
    t.eq(a.api, "ACH_CARDS_WON", "the store's id")
    for _, other in ipairs(Achievements.LIST) do
        t.ok(not Achievements.name(other):lower():find("trophy", 1, true), other.id .. ": no trophy but the bosses'")
    end
end

-- Run fn with a recording backend in place and Save's hook cleared after.
local function withStore(fn)
    local log = { unlocked = {}, stores = 0 }
    Platform.use({ name = "test",
        unlock = function(api) log.unlocked[#log.unlocked + 1] = api; return true end,
        storeStats = function() log.stores = log.stores + 1; return true end })
    local ok, err = pcall(fn, log)
    Save.beforeWrite = nil
    Platform.use(nil)
    if not ok then error(err, 0) end
end

-- A champion arrived at wave 3 (test_champions.lua's setup).
local function championUp()
    local Champs = require("champions")
    Champs.ON = true
    local g = H.started(1)
    g.wave = 3
    g.run.themes = {}
    require("swarm").spawnWave(g)
    g.mode = "playing"
    local function step(s)
        for _ = 1, math.max(1, math.floor(s / DT)) do
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            g:update(DT, {})
        end
    end
    step(3)
    g.budgetLeft, g.aliens = 0, {}
    for _ = 1, math.floor(3 / DT) do
        step(DT)
        if g.championAt and g.championAt.state == "formation" then break end
    end
    Champs.ON = false
    return g, g.championAt
end

-- The first depth's boss up and down to its last sliver. hurt: a shot reaches
-- the creature first. setup(g): before the killing blow.
local function beatBoss(hurt, setup)
    local g = H.startAtWave(4)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})
    g.waveTimer = 0
    g:update(DT, {})
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    if hurt then
        g.player.invulnerable = 0
        g.bullets = {}
        if hurt ~= "chitin" then g.chitin = 0 end   -- (else the chitin soaks it whole: health.lua)
        H.shootPlayer(g)
        g:update(DT, {})
    end
    g.player.invulnerable = 999
    for _, p in ipairs(b.list) do
        if not p.core then p.hp, p.dead = 0, true end
    end
    b.parts.core.hp = 0.5
    b.open = 1
    if setup then setup(g) end
    local x, y, w, h = Boss.box(b, b.parts.core)
    g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 10 } }
    g:update(DT, {})
    assert(not g.boss, "the boss fell")
    return g, b
end

return {
    ["the 50-card win is Shapeshifter, its ids unchanged"] = renamed,

    ["the list: ids, store names and names all their own, in player words"] = function(t)
        local seen = {}
        for _, a in ipairs(Achievements.LIST) do
            for _, key in ipairs({ "id:" .. a.id, "api:" .. a.api, "name:" .. Achievements.name(a) }) do
                t.ok(not seen[key], "twice: " .. key)
                seen[key] = true
            end
            t.ok(a.id:match("^[a-z0-9_]+$"), "a profile key: " .. a.id)
            t.ok(a.api:match("^ACH_[A-Z0-9_]+$"), "a store name: " .. a.api)
            local name, desc = Achievements.name(a), Achievements.desc(a)
            t.ok(not Lang.missing["achievement." .. a.id .. ".name"] and not Lang.missing["achievement." .. a.id .. ".desc"],
                a.id .. "'s words are in lang/en.lua")
            t.ok(#name > 0 and #desc > 0 and type(a.test) == "function", a.id)
            t.ok(not (name .. " " .. desc):lower():find("%f[%a]held%f[%A]"), "grown, never held: " .. a.id)
        end
        t.eq(#Achievements.LIST, 44)
        t.ok(#Achievements.LIST <= 100, "Steam's limit for a new app")
    end,

    ["a new profile has earned nothing"] = function(t)
        local p = Save.defaults()
        for _, a in ipairs(Achievements.LIST) do t.ok(not a.test(p), a.id) end
        t.eq(#Achievements.award(p), 0)
    end,

    ["every achievement's test: short of it, then earned"] = function(t)
        for _, a in ipairs(Achievements.LIST) do
            local case = CASES[a.id]
            t.ok(case, "no case for " .. a.id)
            local short = Save.defaults()
            case[1](short)
            t.ok(not a.test(short), a.id .. ": not yet")
            local full = Save.defaults()
            case[2](full)
            t.ok(a.test(full), a.id .. ": earned")
        end
        for id in pairs(CASES) do t.ok(Achievements.BY_ID[id], "a case for no achievement: " .. id) end
    end,

    ["the counts asked for are within what the game has"] = function(t)
        t.ok(#cardIds() >= Achievements.CARDS_SEEN)
        t.ok(#Fishbook.ORDER >= Achievements.FISH_MET)
        t.eq(#Champions.ORDER, 3, "Something Big says three")
        t.eq(#Cards.VARIANT_ORDER, 4, "Four Colours says four")
    end,

    ["the milestones' twins keep the milestones' names and words"] = function(t)
        local Milestones = require("milestones")
        local n = 0
        for _, a in ipairs(Achievements.LIST) do
            if a.milestone then
                n = n + 1
                t.eq(Achievements.name(a), Milestones.name(Milestones.BY_ID[a.milestone]))
                t.eq(Achievements.desc(a), Milestones.text(Milestones.BY_ID[a.milestone]))
                t.ok(not Lang.has("achievement." .. a.id .. ".name"), a.id .. ": no words of its own to drift")
            end
        end
        t.eq(n, 11, "every milestone but the families'")
        t.eq(Achievements.name(Achievements.BY_ID.first_giant), "First Giant")
        t.eq(Achievements.desc(Achievements.BY_ID.abyss), "Reach wave 9.")
        t.eq(Achievements.name(Achievements.BY_ID.gulpers_bane), "Gulper's Bane")
        -- (One claimed in a profile stands, whatever its numbers say.)
        local p = Save.defaults()
        p.milestone.abyss = 1
        t.ok(Achievements.BY_ID.abyss.test(p))
    end,

    ["the counts are those their descriptions name"] = function(t)
        local Milestones = require("milestones")
        local function says(id, words) t.ok(Achievements.desc(Achievements.BY_ID[id]):find(words, 1, true), id .. ": " .. words) end
        local function thousands(n) return (tostring(n):gsub("(%d)(%d%d%d)$", "%1,%2")) end
        says("feast", thousands(Achievements.FEAST) .. " fish")
        says("unbroken", "chain of " .. Achievements.CHAIN)
        says("quick_kill", "under " .. (Achievements.QUICK_WIN / 60) .. " minutes")
        for _, id in ipairs({ "devourer", "bottomless" }) do
            says(id, thousands(Milestones.BY_ID[id].goal) .. " fish")
        end
        -- (A profile that claimed Devourer at 2,500 keeps it, and its keystone.)
        local p = Save.defaults()
        p.fish, p.milestone.devourer = 2600, 1
        t.ok(Achievements.BY_ID.devourer.test(p))
        t.ok(not Milestones.lockedKeystones(p).thrall, "Thrall stays open")
        t.eq(#Milestones.claim(p), 0, "and it does not pay again")
    end,

    ["a profile that had played before them is awarded on load, once"] = function(t)
        local old = [[
version = 6
runs = 12
wins = 2
fish = 3100
milestone.devourer = 1
coresEarned = 1400
best.wave = 12
best.reached = 12
best.kills = 320
best.winTime = 1100
best.chain = 130
creature.spitfin.runs = 8
creature.spitfin.wins = 2
creature.spitfin.bestWave = 12
creature.spitfin.threat = 2
beat.jelly = 4
beat.shellwarden = 3
beat.squid = 2
famBest.ACID = 4
variant.spread = 1
]]
        local p, valid = Save.parse(old)
        t.ok(valid)
        for _, key in ipairs({ "champBeat", "fused", "flawless", "achieved" }) do
            t.ok(p[key] and next(p[key]) == nil, "without the new stats: " .. key .. " empty")
        end
        local got = ids(Achievements.award(p))
        for _, id in ipairs({ "first_dive", "past_shallows", "abyss", "first_giant", "gulpers_bane", "third_depth",
            "apex", "win_spitfin", "twilight_win", "devourer", "unbroken", "quick_kill", "family_ties",
            "pearls_1000", "first_variant" }) do
            t.ok(got[id], id .. " awarded")
            got[id] = nil
        end
        t.eq(next(got), nil, "and nothing else")
        t.eq(#Achievements.award(p), 0, "once")
        -- The unlocked set is saved, and stands though its numbers go.
        local q = Save.parse(Save.serialize(p))
        t.ok(Achievements.unlocked(q, "apex"))
        q.wins = 0
        t.eq(#Achievements.award(q), 0)
        t.ok(Achievements.unlocked(q, "apex"), "stays")
    end,

    ["tables a profile lacks are made as needed"] = function(t)
        local p = Save.defaults()
        p.champBeat, p.fused, p.flawless, p.achieved = nil, nil, nil, nil
        p.runs = 1
        t.eq(#Achievements.award(p), 1)
        t.ok(Achievements.unlocked(p, "first_dive"))
        Save.feats(p, { champBeat = { tyrant = true } })
        t.eq(p.champBeat.tyrant, 1)
    end,

    ["the feats a run records join the profile, counted once, left or ended or dived"] = function(t)
        local p = Save.defaults()
        local run = { champBeat = { bellwether = true }, fused = { ironjaw = true }, reached = 4 }
        Save.see(p, run)                                         -- (left from the pause menu)
        Save.record(p, { wavesCleared = 4, kills = 0, bestChain = 0, time = 100, result = "dead",
            champBeat = run.champBeat, fused = run.fused, flawless = { jelly = true } }, 0, "spitfin")
        Save.recordEndless(p, { endlessFrom = 12, wavesCleared = 15, champBeat = { greatcoiler = true } }, 16, 1)
        local q = Save.parse(Save.serialize(p))
        t.eq(q.champBeat.bellwether, 1); t.eq(q.champBeat.greatcoiler, 1)
        t.eq(q.fused.ironjaw, 1); t.eq(q.flawless.jelly, 1)
        t.eq(q.champBeat.tyrant, nil)
    end,

    ["a champion eaten is a feat"] = function(t)
        local g, e = championUp()
        t.ok(e and e.champion == "bellwether")
        t.ok(not (g.run.champBeat and g.run.champBeat.bellwether), "not while it swims")
        H.shootDead(g, e)
        g.player.invulnerable = 999; g.fireCooldown = math.huge
        g:update(DT, {})
        t.ok(g.run.champBeat.bellwether)
    end,

    ["a fusion made is a feat, in a run saved before feats too"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
        g.run.fused = nil
        for _, id in ipairs({ "venom_glands", "caustic_spit" }) do
            Pool.take(g, id)
            while Pool.tier(g, id) < 3 do Pool.upgrade(g, id) end
        end
        Game.applyUpgrades(g)
        t.ok(g.run.fused.caustic_rot)
    end,

    ["a boss beaten with no health lost is flawless; hurt once, or under god mode, it is not"] = function(t)
        local g, b = beatBoss(false)
        t.ok(g.run.flawless[b.kind], "untouched")
        local s, sb = beatBoss("chitin")
        t.ok(s.chitin < s.stats.chitinMax and s.hp == s.stats.hpMax, "the chitin took the shot whole")
        t.ok(not sb.cracked and s.run.flawless[sb.kind], "a hit the chitin soaks is still flawless")
        local h, c = beatBoss(true)
        t.ok(c.cracked, "the shot reached its health")
        t.ok(not (h.run.flawless and h.run.flawless[c.kind]))
        local d, e = beatBoss(false, function(g2) g2.devGod = true end)
        t.ok(not (d.run.flawless and d.run.flawless[e.kind]), "the cheat earns none")
    end,

    ["started: old awards are sent on load, new ones at the next save, and a store's fault stops nothing"] = function(t)
        withStore(function(log)
            local fs = memfs()
            local p = Save.defaults()
            p.runs = 3
            p.achieved.apex = 1                       -- (unlocked before: sent again)
            t.ok(Achievements.start(p), "something awarded: the profile wants saving")
            table.sort(log.unlocked)
            t.eq(table.concat(log.unlocked, " "), "ACH_APEX ACH_FIRST_DIVE")
            t.eq(log.stores, 1)
            log.unlocked, log.stores = {}, 0
            Save.write(fs, p)
            t.eq(#log.unlocked, 0, "nothing new")
            t.eq(log.stores, 0)
            p.fish = 6500
            Save.write(fs, p)
            t.eq(table.concat(log.unlocked, " "), "ACH_DEVOURER")
            t.eq(log.stores, 1)
            t.ok(Achievements.unlocked(Save.load(fs), "devourer"), "in the file written")
        end)
        withStore(function()
            local fs = memfs()
            Save.beforeWrite = function() error("boom") end
            t.ok(Save.write(fs, Save.defaults()), "written all the same")
            t.ok(fs.files[Save.FILE])
        end)
    end,
}
