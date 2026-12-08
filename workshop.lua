-- Reef Reaper -- the Workshop (Phase 5): permanent power bought with Cores
-- between runs. Pure Lua 5.1 / LuaJIT.
--
-- A finite track (PLAN.md decision: "Finite + prestige reset"): every item
-- has a last level. A full Workshop can be reset to nothing for a prestige:
-- each one makes the creature permanently PRESTIGE_POWER stronger (damage
-- and meat; the user's choice, 2026-11-28), stacking. Items are the planned Hull, Cannons, Reactor,
-- Engines, Salvage Bay, Reroll Stock, Extra Card and Revive, renamed for a
-- creature. Prices and effects are estimates, to tune toward the first win
-- after 25+ runs.
--
-- Levels live in the profile (save.lua) as { [id] = level }; unknown ids
-- are ignored, so a renamed or removed item never breaks a save.
--
-- Each creature has its own tree (the user's playtest notes, 2026-11-29:
-- "Each creature should have its own independent upgrade path"), bought
-- with one currency (Pearls): its signature items (Workshop.SIGNATURE)
-- first, then the shared eight, each bought for that creature alone. The
-- profile holds tree[creature][id] and creature[id].prestige; the old
-- shared levels and prestige carry over to every creature once
-- (Workshop.migrate).

local Lang = require("lang")
local Creatures = require("creatures")

local Workshop = {}

Workshop.ORDER = { "chitin", "teeth", "glands", "fins", "gut", "instinct", "eye", "molt" }

-- costs[n] is the price of level n. stats(n, creature) lists the stat
-- modifiers (stats.lua format) that n levels grant that creature: a shared
-- item may do its own thing for a creature that lacks what it was written
-- for (Spit Glands: the Tiger does not spit).
Workshop.DEFS = {
    -- Five levels since W70 (the base halved to 50 health, health.lua: the
    -- whole row climbs back to 100). Costs about halved, and the row named
    -- Deep Blood for what it gives (W73, the owner's pick, 2026-12-08); its id
    -- stays "chitin", so bought levels carry over.
    chitin = {
        costs = { 20, 45, 60, 75, 90 },
        stats = function(n) return { { stat = "hpMax", add = n * 10 } } end,   -- 10 more health a level (the owner's pick, 2026-12-07; W52 gave chitin)
    },
    teeth = {
        costs = { 8, 25, 40, 60, 85 },
        stats = function(n)
            return { { stat = "damage", mul = 1.08 ^ n }, { stat = "lureDamage", mul = 1.08 ^ n } }
        end,
    },
    -- Spit Glands: the creature's rate of fire. The Spitfin, the Medusa and the
    -- Deepshell spit faster; the Anglerfish's glow pulses faster (it follows
    -- the spit's rate: game.lua Game.deriveStats; the owner, 2026-12-06: its
    -- lure spin is left out, so its 6% is the others'); the Moray's Jaw bites
    -- wider (the owner's pick, 2026-12-06: its regrowth is Regrowth's alone;
    -- a wider Jaw hits a boss harder too, game.lua jawDevour); the Tiger, whose dash bite is its weapon and which
    -- does not spit, has its dash regrow sooner instead (the owner, 2026-12-06:
    -- no upgrade for a thing a creature does not have; W48's +10% rate does the same).
    glands = {
        costs = { 8, 25, 40, 60, 85 },
        stats = function(n, creature)
            local def = creature and Creatures.DEFS[creature]
            if def and def.dashBurst then
                return { { stat = "dashCooldown", mul = 0.94 ^ n } }
            end
            if def and def.jawWeapon then
                return { { stat = "jawRadius", mul = 1.04 ^ n } }
            end
            if def and def.aura then
                return { { stat = "fireCooldown", mul = 0.94 ^ n } }
            end
            return { { stat = "fireCooldown", mul = 0.94 ^ n }, { stat = "lureSpin", mul = 1.06 ^ n } }
        end,
    },
    fins = {
        costs = { 8, 25, 40, 60 },
        stats = function(n)
            return { { stat = "moveSpeed", mul = 1.05 ^ n }, { stat = "dashCooldown", mul = 0.95 ^ n } }
        end,
    },
    gut = {
        costs = { 8, 20, 32, 48, 70 },
        stats = function(n) return { { stat = "meatMult", mul = 1.08 ^ n } } end,
    },
    instinct = {
        costs = { 20, 40, 70 },
    },
    eye = {
        costs = { 150 },
    },
    molt = {
        costs = { 200 },
    },
}

-- An item's name and what it does (lang/en.lua "workshop.<id>.*"). A shared
-- item may have a creature's own words, "workshop.<id>.name.<creature>" and
-- "workshop.<id>.text.<creature>", for what it does for that creature alone.
local function words(id, part, creature)
    local key = "workshop." .. id .. "." .. part
    if creature and Lang.has(key .. "." .. creature) then return Lang.t(key .. "." .. creature) end
    return Lang.t(key)
end
function Workshop.name(id, creature) return words(id, "name", creature) end
function Workshop.text(id, creature) return words(id, "text", creature) end

-- The signature items: each creature's own power, ahead of the shared eight.
-- The Moray's restores the Jaw it lost at the start (creatures.lua): fully
-- bought, 3 charges, 15 kills a charge and a charge every 1.1 s.
Workshop.SIGNATURE = {
    spitfin = { "spitfin_throat", "spitfin_needle" },
    harpoon_eel = { "eel_barb", "eel_line", "eel_eye" },
    moray = { "moray_marrow", "moray_regrowth", "moray_hunger" },
    glass_medusa = { "medusa_venom", "medusa_linger", "medusa_numb" },
    deepshell = { "deepshell_store", "deepshell_shell" },
    anglerfish = { "angler_lure", "angler_bait", "angler_ring" },
}
local function mul(stat, k) return function(n) return { { stat = stat, mul = k ^ n } } end end
local function add(stat, k) return function(n) return { { stat = stat, add = k * n } } end end
local SIG = {
    spitfin_throat = { costs = { 20, 45 }, stats = mul("bulletSpeed", 1.15) },
    spitfin_needle = { costs = { 120 }, stats = add("globPierce", 1) },
    -- (The Eel's snap, 2026-12-04: its harpoon's three, the ids kept as
    -- profiles save them.)
    -- Barbed Teeth (W76, the owner's pick, 2026-12-08: it was the bite 20%
    -- harder, the shared Teeth's job): the bite's cone finishes fish under 5
    -- points more health a level, 30, 35, 40% (cardfx2.lua X.snapExecute).
    eel_barb = { costs = { 20, 40, 70 }, stats = add("snapFinish", 0.05) },
    eel_line = { costs = { 30, 60 }, stats = mul("burstRadius", 1.15) },
    eel_eye = { costs = { 20, 45 }, stats = mul("snapWidth", 1.2) },
    moray_marrow = { costs = { 30, 60 }, startJaw = true },
    -- (It made a Jaw with no timed regrowth regrow, every 60, 45 or 30 s, until
    -- the owner gave the Moray's one every 4 s, 2026-11-30, then 2 s: now faster.)
    moray_regrowth = { costs = { 25, 45, 80 },
        stats = function(n) return { { stat = "jawRegen", mul = ({ 0.875, 0.75, 0.625 })[n] } } end },
    moray_hunger = { costs = { 20, 40, 70 },
        stats = function(n) return { { stat = "bombKills", mul = ({ 0.9, 0.8, 0.75 })[n] } } end },
    medusa_venom = { costs = { 20, 40, 70 }, stats = mul("venomMul", 1.25) },
    medusa_linger = { costs = { 25, 50 }, stats = add("venomTime", 1) },
    medusa_numb = { costs = { 30, 60 }, stats = add("stingPara", 0.05) },
    deepshell_store = { costs = { 30, 60 }, stats = add("shellMax", 1) },
    deepshell_shell = { costs = { 20, 40, 70 }, stats = mul("shellDamage", 1.2) },
    -- The Anglerfish's aura (2026-11-30): the ids stay, so bought levels carry over.
    -- (W76, the owner's picks, 2026-12-08: they were the pulse 15% faster and
    -- the burn 10% harder, the shared Glands' and Teeth's jobs.) Biting Esca:
    -- each pulse burns the nearest fish or boss part again, at 1.5 then 2
    -- times the pulse's burn (game.lua escaStrike). Bright Bait: the fish a
    -- pulse holds swim 10, 20, 30% slower still (cardfx.lua CardFx.bait).
    angler_lure = { costs = { 40, 90 }, stats = function(n) return { { stat = "escaStrike", add = ({ 1.5, 2 })[n] } } end },
    angler_bait = { costs = { 20, 40, 70 }, stats = add("baitSlow", 0.1) },
    angler_ring = { costs = { 20, 45 }, stats = mul("lureOrbit", 1.1) },
}
for c, ids in pairs(Workshop.SIGNATURE) do
    for _, id in ipairs(ids) do
        local d = assert(SIG[id], id)
        d.creature, d.signature = c, true
        Workshop.DEFS[id] = d
    end
end
-- Items no longer sold, with the prices their levels were bought at: a
-- profile gets those Pearls back (Workshop.refund). Strong Acid went in W76
-- (the owner, 2026-12-08: the Spitfin's identity is its pierce).
Workshop.REMOVED = { spitfin_acid = { 20, 40, 70 } }

-- Take the removed items out of every creature's tree and give back the
-- Pearls their levels cost. Returns the Pearls given back. (Save.parse calls
-- it for a file from before; the levels go, so it pays once.)
function Workshop.refund(profile)
    local back = 0
    for _, levels in pairs(profile.tree or {}) do
        for id, costs in pairs(Workshop.REMOVED) do
            for n = 1, math.min(#costs, levels[id] or 0) do back = back + costs[n] end
            levels[id] = nil
        end
    end
    profile.cores = (profile.cores or 0) + back
    return back
end

-- Every item, in a fixed order (the shared eight, then each creature's).
Workshop.ALL = {}
for _, id in ipairs(Workshop.ORDER) do Workshop.ALL[#Workshop.ALL + 1] = id end
for _, c in ipairs({ "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }) do
    for _, id in ipairs(Workshop.SIGNATURE[c]) do Workshop.ALL[#Workshop.ALL + 1] = id end
end

-- A creature's tree: its signature items, then the shared eight.
function Workshop.orderFor(creature)
    local out = {}
    for _, id in ipairs(Workshop.SIGNATURE[creature] or {}) do out[#out + 1] = id end
    for _, id in ipairs(Workshop.ORDER) do out[#out + 1] = id end
    return out
end

-- A creature's levels in the profile (a live table: buying writes to it).
function Workshop.levels(profile, creature)
    profile.tree = profile.tree or {}
    profile.tree[creature] = profile.tree[creature] or {}
    return profile.tree[creature]
end

-- A creature's prestiges.
function Workshop.prestigeOf(profile, creature)
    local c = profile.creature and profile.creature[creature]
    return (c and c.prestige) or 0
end

-- Every creature's prestiges: { [creature] = n }.
function Workshop.prestiges(profile)
    local out = {}
    for c, e in pairs(profile.creature or {}) do out[c] = e.prestige or 0 end
    return out
end

-- The old shared Workshop (one set of levels and prestiges for every
-- creature) carries over to every creature's tree once, then empties.
function Workshop.migrate(profile, creatures)
    local legacy, prestige = profile.workshop or {}, profile.prestige or 0
    if next(legacy) == nil and prestige <= 0 then return false end
    profile.creature = profile.creature or {}
    for _, c in ipairs(creatures) do
        local levels = Workshop.levels(profile, c)
        for _, id in ipairs(Workshop.ORDER) do
            local n = Workshop.level(legacy, id)
            if n > Workshop.level(levels, id) then levels[id] = n end
        end
        local e = profile.creature[c] or { runs = 0, wins = 0, bestWave = 0, threat = 0 }
        profile.creature[c] = e
        e.prestige = math.max(e.prestige or 0, prestige)
    end
    profile.workshop, profile.prestige = {}, 0
    return true
end

Workshop.PRESTIGE_POWER = 0.10

-- The stat modifiers n prestiges grant: damage (globs, bites, bursts and the
-- lure) and meat, each (1 + PRESTIGE_POWER)^n.
function Workshop.prestigeMods(n)
    if not n or n <= 0 then return {} end
    local k = (1 + Workshop.PRESTIGE_POWER) ^ n
    return { { stat = "damage", mul = k }, { stat = "lureDamage", mul = k }, { stat = "meatMult", mul = k } }
end

-- Reset a creature's full tree for a prestige. Returns true, or false and
-- "incomplete".
function Workshop.prestige(profile, creature)
    if not Workshop.complete(Workshop.levels(profile, creature), creature) then return false, "incomplete" end
    profile.tree[creature] = {}
    profile.creature = profile.creature or {}
    local e = profile.creature[creature] or { runs = 0, wins = 0, bestWave = 0, threat = 0 }
    profile.creature[creature] = e
    e.prestige = (e.prestige or 0) + 1
    return true
end

function Workshop.max(id)
    return #Workshop.DEFS[id].costs
end

-- An item's level in a levels table (0 when absent; never past its max).
function Workshop.level(levels, id)
    local d = Workshop.DEFS[id]
    if not d then return 0 end
    local n = math.floor(tonumber(levels and levels[id]) or 0)
    return math.max(0, math.min(#d.costs, n))
end

-- The price of an item's next level, or nil once it is maxed.
function Workshop.nextCost(levels, id)
    return Workshop.DEFS[id].costs[Workshop.level(levels, id) + 1]
end

-- Buy the next level of an item in a creature's tree with the profile's
-- Pearls ("cores" in the profile). Returns true, or false and "maxed",
-- "cores" or "other" (another creature's signature item).
function Workshop.buy(profile, creature, id)
    local d = Workshop.DEFS[id]
    if d.creature and d.creature ~= creature then return false, "other" end
    local levels = Workshop.levels(profile, creature)
    local cost = Workshop.nextCost(levels, id)
    if not cost then return false, "maxed" end
    if (profile.cores or 0) < cost then return false, "cores" end
    profile.cores = profile.cores - cost
    levels[id] = Workshop.level(levels, id) + 1
    return true
end

-- The stat modifiers all bought levels (and any prestiges) grant a creature.
function Workshop.mods(levels, prestige, creature)
    local out = Workshop.prestigeMods(prestige)
    for _, id in ipairs(Workshop.ALL) do
        local n = Workshop.level(levels, id)
        local f = Workshop.DEFS[id].stats
        if n > 0 and f then
            for _, m in ipairs(f(n, creature)) do out[#out + 1] = m end
        end
    end
    return out
end

function Workshop.rerolls(levels)
    return Workshop.level(levels, "instinct")
end

function Workshop.extraCards(levels)
    return Workshop.level(levels, "eye")
end

function Workshop.revives(levels)
    return Workshop.level(levels, "molt")
end

-- Deep Marrow: Jaw charges the run starts with, beyond the creature's own.
function Workshop.startJaw(levels)
    return Workshop.level(levels, "moray_marrow")
end

-- Whether every item is maxed (the prestige reset opens then): a
-- creature's whole tree, or the shared eight without one.
function Workshop.complete(levels, creature)
    for _, id in ipairs(creature and Workshop.orderFor(creature) or Workshop.ORDER) do
        if Workshop.level(levels, id) < Workshop.max(id) then return false end
    end
    return true
end

-- Pearls to buy a creature's whole tree (or the shared eight).
function Workshop.total(creature)
    local sum = 0
    for _, id in ipairs(creature and Workshop.orderFor(creature) or Workshop.ORDER) do
        for _, c in ipairs(Workshop.DEFS[id].costs) do sum = sum + c end
    end
    return sum
end

return Workshop
