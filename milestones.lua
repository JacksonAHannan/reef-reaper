-- Reef Reaper -- milestones (Phase 6): goals across runs, read from the
-- profile (save.lua). Each pays Cores once when it is reached, and four open
-- the keystones (keystones.lua), which stay out of every offer until then.
-- A milestone can open a perk instead: a lasting change to a creature's kit
-- (Milestones.PERKS; the game reads them with Game:setPerks).
-- Pure Lua: no LOVE calls.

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
    { id = "shellbreaker", name = "Shell Breaker", text = "Beat the Shellwarden.", goal = 1,
      value = function(p) return (p.beat and p.beat.shellwarden) or 0 end, cores = 60, keystone = "meat_shield" },
    { id = "devourer", name = "Devourer", text = "Eat 2,500 fish across all runs.", goal = 2500,
      value = function(p) return p.fish or 0 end, cores = 80, keystone = "thrall" },
    { id = "apex", name = "Apex", text = "Win a run.", goal = 1,
      value = function(p) return p.wins or 0 end, cores = 100, keystone = "living_jaw" },
    { id = "whaler", name = "Whaler", text = "Clear wave 8 with the Harpoon Eel.", goal = 8,
      value = function(p) return ((p.creature or {}).harpoon_eel or {}).bestWave or 0 end, cores = 80,
      perk = "harpoon_tip" },
    { id = "veteran", name = "Old Hunter", text = "Play 50 runs.", goal = 50,
      value = function(p) return p.runs or 0 end, cores = 120 },
    { id = "bottomless", name = "Bottomless", text = "Eat 10,000 fish across all runs.", goal = 10000,
      value = function(p) return p.fish or 0 end, cores = 200 },
    { id = "rising_tide", name = "Rising Tide", text = "Win in the Midnight Zone or deeper.", goal = 1,
      value = function(p) return creatureWins(p, 2) end, cores = 250 },
    { id = "every_predator", name = "Every Predator", text = "Win with every creature.", goal = 6,
      value = function(p) return creatureWins(p, 0) end, cores = 300 },
    { id = "deep_wakes", name = "The Deep Wakes", text = "Win in the Hadal Zone.", goal = 1,
      value = function(p) return creatureWins(p, 4) end, cores = 500 },
}
-- The perks a milestone can open (harpoon.lua reads harpoon_tip).
Milestones.PERKS = {
    harpoon_tip = { name = "Explosive Harpoon",
        text = "The Harpoon Eel's harpoon bursts on every fish it hits." },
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
