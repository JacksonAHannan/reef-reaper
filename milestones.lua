-- Reef Reaper -- milestones (Phase 6): goals across runs, read from the
-- profile (save.lua). Each pays Cores once when it is reached, and four open
-- the keystones (keystones.lua), which stay out of every offer until then.
-- A milestone can open a perk instead: a lasting change to a creature's kit
-- (m.perk; the game reads them with Game:setPerks). And some open
-- the game's systems to a new profile, which meets them in steps (m.opens:
-- "Progressive disclosure", below).
-- Pure Lua: no LOVE calls.

local Boss = require("boss")
local Lang = require("lang")

local Milestones = {}

local function creatureWins(p, minThreat)
    local n = 0
    for _, c in pairs(p.creature or {}) do
        if (c.wins or 0) > 0 and (c.threat or 0) >= (minThreat or 0) then n = n + 1 end
    end
    return n
end

-- Whether profile p has ever beaten a boss, in a run banked or left.
local function beatABoss(p)
    return (p.bosses or 0) > 0 or (p.best.bosses or 0) > 0 or next(p.beat or {}) ~= nil
end

-- value(profile) counts toward goal; a milestone is reached at value >= goal.
Milestones.LIST = {
    -- (It pays Pearls like the early milestones beside what it opens, the
    -- owner's pick, 2026-12-05. fullpool: the first shops' plain pool ends,
    -- pool.lua opts.plain.)
    { id = "first_boss", goal = 1,
      value = function(p) return beatABoss(p) and 1 or 0 end, cores = 300,
      opens = { "tray", "banish", "fusions", "fullpool" } },
    -- (best.reached: the deepest wave begun; best.wave, the waves cleared,
    -- stands in for profiles from before it was kept.)
    { id = "abyss", goal = 9,
      value = function(p) return math.max(p.best.wave or 0, p.best.reached or 0) end, cores = 300, keystone = "undertow",
      opens = { "routes", "descent" } },
    -- (Named for the second depth's boss since 2026-12-05, the owner; the id
    -- kept, as profiles save it.)
    { id = "shellbreaker", goal = 1,
      value = function(p) return Boss.beaten(p, 2) and 1 or 0 end, cores = 300, keystone = "meat_shield" },
    -- (Devourer and Bottomless count fish, set for the waves of 60-75 s: a
    -- winning run eats about 7,200 fish, about 2,800 before the pace table
    -- (lovec lab pace). They were 2,500 and 10,000, 0.9 and 3.6 such runs,
    -- and are the same share of a run now.)
    { id = "devourer", goal = 6500,
      value = function(p) return p.fish or 0 end, cores = 400, keystone = "thrall" },
    { id = "apex", goal = 1,
      value = function(p) return p.wins or 0 end, cores = 500, keystone = "living_jaw",
      opens = { "variants" } },
    { id = "whaler", goal = 8,
      value = function(p) return ((p.creature or {}).harpoon_eel or {}).bestWave or 0 end, cores = 400,
      perk = "harpoon_tip" },
    { id = "veteran", goal = 50,
      value = function(p) return p.runs or 0 end, cores = 600 },
    { id = "bottomless", goal = 26000,
      value = function(p) return p.fish or 0 end, cores = 1000 },
    { id = "rising_tide", goal = 1,
      value = function(p) return creatureWins(p, 4) end, cores = 1250 },        -- (threat.lua: Midnight I)
    { id = "every_predator", goal = 6,
      value = function(p) return creatureWins(p, 0) end, cores = 1500 },
    { id = "deep_wakes", goal = 1,
      value = function(p) return creatureWins(p, 8) end, cores = 2500 },        -- (Hadal I)
}

-- The card expansion (Phase 6, the owner's picks, 2026-12-02): a new profile
-- starts with the core cards and the Crest's. A family's expansion cards
-- (cards.lua MORE: def.more) open when it is grown to EXPANSION_RANK in a run
-- (its milestone, below) or bought in the Workshop for EXPANSION_PRICE
-- Pearls (p.expansion). Profiles from before keep every family open
-- (save.lua, version 4).
local Families = require("families")
-- (Pearls x5 with the Workshop's endless tree, 2026-12-06: 150 and 40 before;
-- every milestone's Pearls likewise.)
Milestones.EXPANSION_RANK, Milestones.EXPANSION_PRICE, Milestones.EXPANSION_PEARLS = 4, 750, 200
for _, fam in ipairs(Families.ORDER) do
    Milestones.LIST[#Milestones.LIST + 1] = { id = "grown_" .. fam:lower(),
        goal = Milestones.EXPANSION_RANK, cores = Milestones.EXPANSION_PEARLS, family = fam,
        value = function(p) return (p.famBest and p.famBest[fam]) or 0 end }
end
-- The perks a milestone can open (m.perk; cardfx2.lua snapHit reads
-- harpoon_tip: the id kept, as profiles save it; the harpoon's, until the
-- snap), named in lang/en.lua "perk.<id>.*".
function Milestones.perkName(id) return Lang.t("perk." .. id .. ".name") end
function Milestones.perkText(id) return Lang.t("perk." .. id .. ".text") end

-- Milestone m's name and what to do, in lang/en.lua "milestone.<id>.*" (a
-- family's expansion milestones share "milestone.grown.*").
function Milestones.name(m)
    if m.family then return Lang.t("milestone.grown.name", { family = Families.name(m.family) }) end
    return Lang.t("milestone." .. m.id .. ".name")
end
function Milestones.text(m)
    if m.family then
        return Lang.t("milestone.grown.text", { family = Families.name(m.family), rank = Milestones.EXPANSION_RANK })
    end
    return Lang.t("milestone." .. m.id .. ".text")
end

Milestones.BY_ID = {}
for _, m in ipairs(Milestones.LIST) do Milestones.BY_ID[m.id] = m end

-- Progressive disclosure (2026-12-05, the owner's ladder for 1.0): a new
-- profile's first runs have the waves, the dash, levels, the shop, the parts,
-- the family ranks, Calm Waters and a risky tide, and the grafts and
-- keystones. The rest opens with the milestones above (m.opens):
--   First Giant     the tray, banish, fusions; the first shops' full pool
--   Into the Abyss  themed waves as a choice of routes, and the descent
--   Apex            card variants (and Threat, as before)
-- (Aspects open with the Workshop's aspect node and a family's expansion at rank 4 or for
-- Pearls, as before.) A system not open is absent, never greyed. A profile
-- that had played before this has everything (save.lua allOpen, version 6).
-- A run keeps what it started with (game.lua state.run.closed).
Milestones.SYSTEMS = { "tray", "banish", "fusions", "fullpool", "routes", "descent", "variants" }
-- What each is called where it is announced is lang/en.lua
-- "system.<id>.name" (fullpool has none: nobody saw it go).
-- The one switch that opens everything, whatever the profile says: the
-- screen walk and the render harness set it. (A game never handed a set,
-- Game:setGates, has everything too: the tests, the lab and the bot.)
Milestones.ALL_OPEN = false

-- The systems profile p has yet to open: { [system] = true }, or nil for
-- none.
function Milestones.closed(p)
    if Milestones.ALL_OPEN or not p or (p.allOpen or 0) > 0 then return nil end
    local out
    for _, m in ipairs(Milestones.LIST) do
        if m.opens and not (Milestones.done(p, m) or m.value(p) >= m.goal) then
            out = out or {}
            for _, s in ipairs(m.opens) do out[s] = true end
        end
    end
    return out
end

-- Whether the run under way in state has system.
function Milestones.runHas(state, system)
    local c = state and state.run and state.run.closed
    return not (c and c[system])
end

-- The milestone that opens system.
function Milestones.opener(system)
    for _, m in ipairs(Milestones.LIST) do
        for _, s in ipairs(m.opens or {}) do
            if s == system then return m end
        end
    end
    return nil
end

-- A list of systems in words ("THE TRAY, BANISH AND FUSIONS"), or nil.
function Milestones.namesOf(systems)
    local names = {}
    for _, s in ipairs(systems or {}) do
        if Lang.has("system." .. s .. ".name") then names[#names + 1] = Lang.t("system." .. s .. ".name") end
    end
    return Lang.list(names)
end

-- What milestone m opens, in words, or nil.
function Milestones.opensText(m) return Milestones.namesOf(m.opens) end

-- The systems closed before (a Milestones.closed set) and open after, in
-- SYSTEMS order.
function Milestones.newlyOpen(before, after)
    local out = {}
    for _, s in ipairs(Milestones.SYSTEMS) do
        if before and before[s] and not (after and after[s]) then out[#out + 1] = s end
    end
    return out
end

-- Whether milestone m is claimed in profile p.
function Milestones.done(p, m)
    return p.milestone and (p.milestone[m.id] or 0) >= 1
end

-- Progress toward m: value (capped at the goal) and goal.
function Milestones.progress(p, m)
    return math.min(m.goal, m.value(p)), m.goal
end

-- Claim every milestone p has reached and not yet claimed: mark it and pay
-- its Cores. Returns the list claimed now (in LIST order).
function Milestones.claim(p)
    p.milestone = p.milestone or {}
    local now = {}
    for _, m in ipairs(Milestones.LIST) do
        if not Milestones.done(p, m) and m.value(p) >= m.goal then
            p.milestone[m.id] = 1
            p.cores = (p.cores or 0) + m.cores
            p.coresEarned = (p.coresEarned or 0) + m.cores
            now[#now + 1] = m
        end
    end
    return now
end

-- Whether family fam's expansion cards are open in profile p.
function Milestones.familyOpen(p, fam)
    if p and p.expansion and p.expansion[fam] then return true end
    local m = Milestones.BY_ID["grown_" .. fam:lower()]
    return (p and m and Milestones.done(p, m)) or false
end

-- How many expansion cards family fam has.
function Milestones.familySize(fam)
    local n = 0
    for _, d in pairs(require("cards").DEFS) do
        if d.more and d.family == fam then n = n + 1 end
    end
    return n
end

-- Buy family fam's expansion in the Workshop. Returns true, or false and
-- why ("open" or "pearls").
function Milestones.buyFamily(p, fam)
    if Milestones.familyOpen(p, fam) then return false, "open" end
    if (p.cores or 0) < Milestones.EXPANSION_PRICE then return false, "pearls" end
    p.cores = p.cores - Milestones.EXPANSION_PRICE
    p.expansion = p.expansion or {}
    p.expansion[fam] = 1
    return true
end

-- Every card still locked in p: the keystones whose milestones are not
-- reached, and the expansion cards of the families not open. { [id] = true }.
function Milestones.locked(p)
    local out = Milestones.lockedKeystones(p)
    for id, d in pairs(require("cards").DEFS) do
        if d.more and d.family and not Milestones.familyOpen(p, d.family) then out[id] = true end
    end
    return out
end

-- The keystones still locked in p: { [id] = true }.
function Milestones.lockedKeystones(p)
    local out = {}
    for _, m in ipairs(Milestones.LIST) do
        if m.keystone and not (p and Milestones.done(p, m)) then out[m.keystone] = true end
    end
    return out
end

-- The perks p has opened: { [id] = true }. all: every perk (the dev cheat).
function Milestones.perks(p, all)
    local out = {}
    for _, m in ipairs(Milestones.LIST) do
        if m.perk and (all or (p and Milestones.done(p, m))) then out[m.perk] = true end
    end
    return out
end

-- The milestone that opens keystone id, or nil.
function Milestones.forKeystone(id)
    for _, m in ipairs(Milestones.LIST) do
        if m.keystone == id then return m end
    end
    return nil
end

return Milestones
