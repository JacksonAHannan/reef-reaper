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
    return { id = id, api = api, name = m.name, desc = m.text, milestone = mid,
        test = function(p) return Milestones.done(p, m) or m.value(p) >= m.goal end }
end

local function row(id, api, name, desc, test)
    return { id = id, api = api, name = name, desc = desc, test = test }
end

-- In the order the store lists them.
Achievements.LIST = {
    row("first_dive", "ACH_FIRST_DIVE", "First Dive", "Finish your first run.",
        function(p) return (p.runs or 0) >= 1 end),
    row("past_shallows", "ACH_PAST_SHALLOWS", "Past the Shallows", "Clear wave 4.",
        function(p) return best(p, "wave") >= 4 end),
    milestone("abyss", "ACH_ABYSS", "abyss"),
    milestone("first_giant", "ACH_FIRST_GIANT", "first_boss"),
    milestone("gulpers_bane", "ACH_GULPERS_BANE", "shellbreaker"),
    row("third_depth", "ACH_THIRD_DEPTH", "Eight Arms Down", "Beat the third depth's boss.",
        function(p) return Boss.beaten(p, 3) end),
    milestone("apex", "ACH_APEX", "apex"),
    row("win_spitfin", "ACH_WIN_SPITFIN", "Spitfin Ascendant", "Win with the Spitfin.", wonWith("spitfin")),
    row("win_tiger", "ACH_WIN_TIGER", "Tiger Ascendant", "Win with the Tiger.", wonWith("harpoon_eel")),
    row("win_moray", "ACH_WIN_MORAY", "Moray Ascendant", "Win with the Moray.", wonWith("moray")),
    row("win_medusa", "ACH_WIN_MEDUSA", "Medusa Ascendant", "Win with the Glass Medusa.", wonWith("glass_medusa")),
    row("win_deepshell", "ACH_WIN_DEEPSHELL", "Deepshell Ascendant", "Win with the Deepshell.", wonWith("deepshell")),
    row("win_angler", "ACH_WIN_ANGLER", "Angler Ascendant", "Win with the Anglerfish.", wonWith("anglerfish")),
    milestone("every_predator", "ACH_EVERY_PREDATOR", "every_predator"),
    row("twilight_win", "ACH_TWILIGHT_WIN", "Twilight Hunter", "Win at Twilight I or deeper.", wonAt(2)),
    milestone("rising_tide", "ACH_RISING_TIDE", "rising_tide"),
    row("abyssal_win", "ACH_ABYSSAL_WIN", "Abyssal", "Win at Abyssal I or deeper.", wonAt(6)),
    milestone("deep_wakes", "ACH_DEEP_WAKES", "deep_wakes"),
    row("the_bottom", "ACH_THE_BOTTOM", "The Bottom", "Win at Hadal II.", wonAt(9)),
    milestone("devourer", "ACH_DEVOURER", "devourer"),
    milestone("bottomless", "ACH_BOTTOMLESS", "bottomless"),
    row("feast", "ACH_FEAST", "Feast", "Eat 2,200 fish in one run.",
        function(p) return best(p, "kills") >= Achievements.FEAST end),
    row("unbroken", "ACH_UNBROKEN", "Unbroken", "Reach a chain of 125.",
        function(p) return best(p, "chain") >= Achievements.CHAIN end),
    row("quick_kill", "ACH_QUICK_KILL", "Quick Kill", "Win a run in under 35 minutes.",
        function(p) local s = best(p, "winTime"); return s > 0 and s < Achievements.QUICK_WIN end),
    milestone("old_hunter", "ACH_OLD_HUNTER", "veteran"),
    row("endless_16", "ACH_ENDLESS_16", "Deeper Still", "Reach endless wave 16.",
        function(p) return best(p, "endless") >= 16 end),
    row("endless_24", "ACH_ENDLESS_24", "No Floor", "Reach endless wave 24.",
        function(p) return best(p, "endless") >= 24 end),
    row("family_ties", "ACH_FAMILY_TIES", "Family Ties", "Grow any family to rank 4 in a run.",
        function(p) return familiesAt(p, 4) >= 1 end),
    row("pure_blood", "ACH_PURE_BLOOD", "Pure Blood", "Grow any family to rank 6 in a run.",
        function(p) return familiesAt(p, 6) >= 1 end),
    row("all_families", "ACH_ALL_FAMILIES", "All in the Family", "Grow every family to rank 4, across your runs.",
        function(p) return familiesAt(p, 4) >= #Families.ORDER end),
    row("pearls_1000", "ACH_PEARLS_1000", "Pearl Diver", "Earn 1,000 Pearls.",
        function(p) return (p.coresEarned or 0) >= 1000 end),
    row("pearls_10000", "ACH_PEARLS_10000", "Hoard", "Earn 10,000 Pearls.",
        function(p) return (p.coresEarned or 0) >= 10000 end),
    row("fully_grown", "ACH_FULLY_GROWN", "Fully Grown", "Max out one creature's Workshop.",
        function(p) return anyCreature(p, function(c, id)
            return (c.prestige or 0) >= 1 or Workshop.complete(p.tree and p.tree[id], id) end) end),
    row("second_skin", "ACH_SECOND_SKIN", "Second Skin", "Prestige a creature.",
        function(p) return anyCreature(p, function(c) return (c.prestige or 0) >= 1 end) end),
    row("first_variant", "ACH_FIRST_VARIANT", "Something Glows", "Find a card variant.",
        function(p)
            for _, v in ipairs(Cards.VARIANT_ORDER) do if variantFound(p, v) then return true end end
            return false
        end),
    row("all_variants", "ACH_ALL_VARIANTS", "Four Colours of the Deep", "Find all four card variants.",
        function(p) return hasAll(Cards.VARIANT_ORDER, function(v) return variantFound(p, v) end) end),
    row("cards_seen", "ACH_CARDS_SEEN", "Curious Hunter", "See 100 different cards.",
        function(p) return cardsIn(p.seen) >= Achievements.CARDS_SEEN end),
    row("cards_won", "ACH_CARDS_WON", "Trophy Case", "Win with 50 different cards.",
        function(p) return cardsIn(p.badge) >= Achievements.CARDS_BADGED end),
    row("field_notes", "ACH_FIELD_NOTES", "Field Notes", "Meet 12 kinds of fish.",
        function(p) return fishMet(p) >= Achievements.FISH_MET end),
    row("whole_book", "ACH_WHOLE_BOOK", "The Whole Book", "Meet every fish.",
        function(p) return fishMet(p) >= #Fishbook.ORDER end),
    row("all_champions", "ACH_ALL_CHAMPIONS", "Something Big", "Eat all three champions.",
        function(p) return hasAll(Champions.ORDER, function(id) return p.champBeat and p.champBeat[id] end) end),
    row("first_fusion", "ACH_FIRST_FUSION", "Two Become One", "Fuse two cards.",
        function(p) return next(p.fused or {}) ~= nil end),
    row("flawless_boss", "ACH_FLAWLESS_BOSS", "Untouched", "Beat a boss without losing a chitin layer.",
        function(p) return next(p.flawless or {}) ~= nil end),
    milestone("whaler", "ACH_WHALER", "whaler"),
}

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
