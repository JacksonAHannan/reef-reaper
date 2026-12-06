-- Reef Reaper -- achievements (1.0: research/store-prep.md's list, local,
-- brought up to the game; Steam first). Platform-neutral: each is a test of
-- the profile (save.lua), so a profile from before them earns them on load,
-- and a store call that failed is sent again on the next. The ids are what a
-- profile saves and the api names what the store is set up with: neither
-- changes once published. Pure Lua: no LOVE calls.
--
-- The profile keeps its own unlocked set (p.achieved): once earned, an
-- achievement stays, whatever a prestige or a retune later does to the
-- numbers behind it. Tests are asked when the profile is loaded and every
-- time it is saved (a run ended or left, a Workshop purchase), never in
-- play: Achievements.start.

local Cards = require("cards")
local Champions = require("champions")
local Creatures = require("creatures")
local Families = require("families")
local Fishbook = require("fishbook")
local Milestones = require("milestones")
local Platform = require("platform")
local Save = require("save")
local Workshop = require("workshop")
local Boss = require("boss")
local Lang = require("lang")

local Achievements = {}

-- The counts a few of them ask (Estimates; pace logs to settle them). The
-- first three are set for the waves of 60-75 s (waves.lua BUDGET_BY_WAVE) so
-- each keeps the place store prep's number had before the pace table, by the
-- lab's pace step (lovec lab pace: the mid build, untouchable) and boss step:
--   FEAST      500 came during wave 5; so does 2,200 now;
--   CHAIN      the longest chain of a run's waves went from about 415 to
--              1,060, so 50 is now 125;
--   QUICK_WIN  a win's play (waves and bosses) went from about 8.4 min (the
--              slowest creature 11) to 21.5 (27), so 15 min is now 35.
-- (milestones.lua's Devourer and Bottomless likewise.)
Achievements.FEAST, Achievements.CHAIN, Achievements.QUICK_WIN = 2200, 125, 35 * 60
Achievements.CARDS_SEEN, Achievements.CARDS_BADGED, Achievements.FISH_MET = 100, 50, 12
-- The Pearls (coresEarned) Pearl Diver and Hoard ask, and the levels in one
-- creature's tree Fully Grown asks: since every Pearl went x5 and the tree
-- endless (2026-12-06; research/workshop-incremental.md section 6, each kept
-- near its old place in the model: run 13 and about run 49; 1,000 and 10,000
-- before, and a full finite tree). The ids keep their old numbers: profiles
-- save them, and the store's names are not shown to players.
Achievements.PEARL_DIVER, Achievements.HOARD, Achievements.GROWN_LEVELS = 5000, 100000, 100

local function best(p, key) return (p.best and p.best[key]) or 0 end

local function creature(p, id) return (p.creature and p.creature[id]) or {} end

local function anyCreature(p, test)
    for _, id in ipairs(Creatures.ORDER) do
        if test(creature(p, id), id) then return true end
    end
    return false
end

-- A win at Threat level n or deeper, with any creature.
local function wonAt(n)
    return function(p) return anyCreature(p, function(c) return (c.wins or 0) > 0 and (c.threat or 0) >= n end) end
end

local function wonWith(id)
    return function(p) return (creature(p, id).wins or 0) > 0 end
end

local function familiesAt(p, rank)
    local n = 0
    for _, fam in ipairs(Families.ORDER) do
        if ((p.famBest and p.famBest[fam]) or 0) >= rank then n = n + 1 end
    end
    return n
end

-- How many of the profile's keys in set name a card in the game (a card
-- since removed, or a fish, does not count).
local function cardsIn(set)
    local n = 0
    for id in pairs(set or {}) do
        if Cards.DEFS[id] then n = n + 1 end
    end
    return n
end

local function fishMet(p)
    local n = 0
    for _, kind in ipairs(Fishbook.ORDER) do
        if p.seen and p.seen[Fishbook.key(kind)] then n = n + 1 end
    end
    return n
end

local function hasAll(order, has)
    for _, id in ipairs(order) do
        if not has(id) then return false end
    end
    return true
end

local function variantFound(p, v)
    for id in pairs(p.variant or {}) do
        if Save.hasVariant(p, id, v) then return true end
    end
    return false
end

-- An achievement that is a milestone's twin: its name, words and test are
-- the milestone's (milestones.lua), so the two cannot drift apart.
local function milestone(id, api, mid)
    local m = assert(Milestones.BY_ID[mid], "no milestone " .. mid)
    return { id = id, api = api, milestone = mid,
        test = function(p) return Milestones.done(p, m) or m.value(p) >= m.goal end }
end

local function row(id, api, test)
    return { id = id, api = api, test = test }
end

-- In the order the store lists them.
Achievements.LIST = {
    row("first_dive", "ACH_FIRST_DIVE",
        function(p) return (p.runs or 0) >= 1 end),
    row("past_shallows", "ACH_PAST_SHALLOWS",
        function(p) return best(p, "wave") >= 4 end),
    milestone("abyss", "ACH_ABYSS", "abyss"),
    milestone("first_giant", "ACH_FIRST_GIANT", "first_boss"),
    milestone("gulpers_bane", "ACH_GULPERS_BANE", "shellbreaker"),
    row("third_depth", "ACH_THIRD_DEPTH",
        function(p) return Boss.beaten(p, 3) end),
    milestone("apex", "ACH_APEX", "apex"),
    row("win_spitfin", "ACH_WIN_SPITFIN", wonWith("spitfin")),
    row("win_tiger", "ACH_WIN_TIGER", wonWith("harpoon_eel")),
    row("win_moray", "ACH_WIN_MORAY", wonWith("moray")),
    row("win_medusa", "ACH_WIN_MEDUSA", wonWith("glass_medusa")),
    row("win_deepshell", "ACH_WIN_DEEPSHELL", wonWith("deepshell")),
    row("win_angler", "ACH_WIN_ANGLER", wonWith("anglerfish")),
    milestone("every_predator", "ACH_EVERY_PREDATOR", "every_predator"),
    row("twilight_win", "ACH_TWILIGHT_WIN", wonAt(2)),
    milestone("rising_tide", "ACH_RISING_TIDE", "rising_tide"),
    row("abyssal_win", "ACH_ABYSSAL_WIN", wonAt(6)),
    milestone("deep_wakes", "ACH_DEEP_WAKES", "deep_wakes"),
    row("the_bottom", "ACH_THE_BOTTOM", wonAt(9)),
    milestone("devourer", "ACH_DEVOURER", "devourer"),
    milestone("bottomless", "ACH_BOTTOMLESS", "bottomless"),
    row("feast", "ACH_FEAST",
        function(p) return best(p, "kills") >= Achievements.FEAST end),
    row("unbroken", "ACH_UNBROKEN",
        function(p) return best(p, "chain") >= Achievements.CHAIN end),
    row("quick_kill", "ACH_QUICK_KILL",
        function(p) local s = best(p, "winTime"); return s > 0 and s < Achievements.QUICK_WIN end),
    milestone("old_hunter", "ACH_OLD_HUNTER", "veteran"),
    row("endless_16", "ACH_ENDLESS_16",
        function(p) return best(p, "endless") >= 16 end),
    row("endless_24", "ACH_ENDLESS_24",
        function(p) return best(p, "endless") >= 24 end),
    row("family_ties", "ACH_FAMILY_TIES",
        function(p) return familiesAt(p, 4) >= 1 end),
    row("pure_blood", "ACH_PURE_BLOOD",
        function(p) return familiesAt(p, 6) >= 1 end),
    row("all_families", "ACH_ALL_FAMILIES",
        function(p) return familiesAt(p, 4) >= #Families.ORDER end),
    row("pearls_1000", "ACH_PEARLS_1000",
        function(p) return (p.coresEarned or 0) >= Achievements.PEARL_DIVER end),
    row("pearls_10000", "ACH_PEARLS_10000",
        function(p) return (p.coresEarned or 0) >= Achievements.HOARD end),
    row("fully_grown", "ACH_FULLY_GROWN",
        function(p) return anyCreature(p, function(c, id)
            -- (A prestige from before meant a full tree.)
            return (c.prestige or 0) >= 1
                or Workshop.totalLevels(p.tree and p.tree[id], id) >= Achievements.GROWN_LEVELS end) end),
    row("second_skin", "ACH_SECOND_SKIN",
        function(p) return anyCreature(p, function(_, id) return Workshop.aspectOpen(p, id) end) end),
    row("first_variant", "ACH_FIRST_VARIANT",
        function(p)
            for _, v in ipairs(Cards.VARIANT_ORDER) do if variantFound(p, v) then return true end end
            return false
        end),
    row("all_variants", "ACH_ALL_VARIANTS",
        function(p) return hasAll(Cards.VARIANT_ORDER, function(v) return variantFound(p, v) end) end),
    row("cards_seen", "ACH_CARDS_SEEN",
        function(p) return cardsIn(p.seen) >= Achievements.CARDS_SEEN end),
    row("cards_won", "ACH_CARDS_WON",
        function(p) return cardsIn(p.badge) >= Achievements.CARDS_BADGED end),
    row("field_notes", "ACH_FIELD_NOTES",
        function(p) return fishMet(p) >= Achievements.FISH_MET end),
    row("whole_book", "ACH_WHOLE_BOOK",
        function(p) return fishMet(p) >= #Fishbook.ORDER end),
    row("all_champions", "ACH_ALL_CHAMPIONS",
        function(p) return hasAll(Champions.ORDER, function(id) return p.champBeat and p.champBeat[id] end) end),
    row("first_fusion", "ACH_FIRST_FUSION",
        function(p) return next(p.fused or {}) ~= nil end),
    row("flawless_boss", "ACH_FLAWLESS_BOSS",
        function(p) return next(p.flawless or {}) ~= nil end),
    milestone("whaler", "ACH_WHALER", "whaler"),
}

-- Achievement a's name and description: a milestone's twin has the
-- milestone's, and the rest are lang/en.lua's "achievement.<id>.*".
function Achievements.name(a)
    if a.milestone then return Milestones.name(Milestones.BY_ID[a.milestone]) end
    return Lang.t("achievement." .. a.id .. ".name")
end
function Achievements.desc(a)
    if a.milestone then return Milestones.text(Milestones.BY_ID[a.milestone]) end
    return Lang.t("achievement." .. a.id .. ".desc")
end

Achievements.BY_ID = {}
for _, a in ipairs(Achievements.LIST) do Achievements.BY_ID[a.id] = a end

-- Whether profile p has achievement id unlocked.
function Achievements.unlocked(p, id) return ((p.achieved and p.achieved[id]) or 0) >= 1 end

-- Mark every achievement p has earned and not yet unlocked. Returns the ones
-- unlocked now, in LIST order.
function Achievements.award(p)
    p.achieved = p.achieved or {}
    local now = {}
    for _, a in ipairs(Achievements.LIST) do
        if not Achievements.unlocked(p, a.id) and a.test(p) then
            p.achieved[a.id] = 1
            now[#now + 1] = a
        end
    end
    return now
end

local function send(list)
    for _, a in ipairs(list) do Platform.unlock(a.api) end
    if #list > 0 then Platform.storeStats() end
end

-- Award what p has newly earned and tell the platform. Returns the list.
function Achievements.update(p)
    local now = Achievements.award(p)
    send(now)
    return now
end

-- Tell the platform every achievement p has unlocked: one it missed (no
-- connection, a failed call, a profile from another machine) lands now, and
-- one it has is unchanged.
function Achievements.resend(p)
    local all = {}
    for _, a in ipairs(Achievements.LIST) do
        if Achievements.unlocked(p, a.id) then all[#all + 1] = a end
    end
    send(all)
    return all
end

-- The game's one call, once its profile p is loaded (main.lua
-- ui.loadProfile): start the platform, award what p has already earned, send
-- everything unlocked, and from now on ask again at every save of the
-- profile. Returns whether anything was awarded (so p wants saving).
function Achievements.start(p)
    Platform.init()
    Save.beforeWrite = Achievements.update
    local now = Achievements.award(p)
    Achievements.resend(p)
    return #now > 0
end

return Achievements
