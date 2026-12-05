-- Reef Reaper -- milestones (Phase 6): goals across runs, read from the
-- profile (save.lua). Each pays Cores once when it is reached, and four open
-- the keystones (keystones.lua), which stay out of every offer until then.
-- A milestone can open a perk instead: a lasting change to a creature's kit
-- (Milestones.PERKS; the game reads them with Game:setPerks).
-- Pure Lua: no LOVE calls.

local Boss = require("boss")

local Milestones = {}

local function creatureWins(p, minThreat)
    local n = 0
    for _, c in pairs(p.creature or {}) do
        if (c.wins or 0) > 0 and (c.threat or 0) >= (minThreat or 0) then n = n + 1 end
    end
    return n
end

-- value(profile) counts toward goal; a milestone is reached at value >= goal.
Milestones.LIST = {
    { id = "abyss", name = "Into the Abyss", text = "Reach wave 9.", goal = 9,
      value = function(p) return p.best.wave or 0 end, cores = 60, keystone = "undertow" },
    -- (Named for the second depth's boss since 2026-12-05, the owner; the id
    -- kept, as profiles save it.)
    { id = "shellbreaker", name = "Gulper's Bane", text = "Beat the " .. Boss.DEFS[Boss.forDepth(2)].name .. ".", goal = 1,
      value = function(p) return Boss.beaten(p, 2) and 1 or 0 end, cores = 60, keystone = "meat_shield" },
    { id = "devourer", name = "Devourer", text = "Eat 2,500 fish across all runs.", goal = 2500,
      value = function(p) return p.fish or 0 end, cores = 80, keystone = "thrall" },
    { id = "apex", name = "Apex", text = "Win a run.", goal = 1,
      value = function(p) return p.wins or 0 end, cores = 100, keystone = "living_jaw" },
    { id = "whaler", name = "Whaler", text = "Clear wave 8 with the Tiger.", goal = 8,
      value = function(p) return ((p.creature or {}).harpoon_eel or {}).bestWave or 0 end, cores = 80,
      perk = "harpoon_tip" },
    { id = "veteran", name = "Old Hunter", text = "Play 50 runs.", goal = 50,
      value = function(p) return p.runs or 0 end, cores = 120 },
    { id = "bottomless", name = "Bottomless", text = "Eat 10,000 fish across all runs.", goal = 10000,
      value = function(p) return p.fish or 0 end, cores = 200 },
    { id = "rising_tide", name = "Rising Tide", text = "Win at Midnight I or deeper.", goal = 1,
      value = function(p) return creatureWins(p, 4) end, cores = 250 },        -- (threat.lua: Midnight I)
    { id = "every_predator", name = "Every Predator", text = "Win with every creature.", goal = 6,
      value = function(p) return creatureWins(p, 0) end, cores = 300 },
    { id = "deep_wakes", name = "The Deep Wakes", text = "Win at Hadal I or deeper.", goal = 1,
      value = function(p) return creatureWins(p, 8) end, cores = 500 },        -- (Hadal I)
}

-- The card expansion (Phase 6, the owner's picks, 2026-12-02): a new profile
-- starts with the core cards and the Crest's. A family's expansion cards
-- (cards.lua MORE: def.more) open when it is grown to EXPANSION_RANK in a run
-- (its milestone, below) or bought in the Workshop for EXPANSION_PRICE
-- Pearls (p.expansion). Profiles from before keep every family open
-- (save.lua, version 4).
local Families = require("families")
Milestones.EXPANSION_RANK, Milestones.EXPANSION_PRICE, Milestones.EXPANSION_PEARLS = 4, 150, 40
for _, fam in ipairs(Families.ORDER) do
    local name = Families.NAME[fam]
    Milestones.LIST[#Milestones.LIST + 1] = { id = "grown_" .. fam:lower(), name = name .. " Grown",
        text = "Grow " .. name .. " to rank " .. Milestones.EXPANSION_RANK .. " in a run.",
        goal = Milestones.EXPANSION_RANK, cores = Milestones.EXPANSION_PEARLS, family = fam,
        value = function(p) return (p.famBest and p.famBest[fam]) or 0 end }
end
-- The perks a milestone can open (cardfx2.lua snapHit reads harpoon_tip:
-- the id kept, as profiles save it; the harpoon's, until the snap).
Milestones.PERKS = {
    harpoon_tip = { name = "Explosive Bite",
        text = "Every fish the Tiger's bite kills bursts, hurting the fish around it." },
}

Milestones.BY_ID = {}
for _, m in ipairs(Milestones.LIST) do Milestones.BY_ID[m.id] = m end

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
