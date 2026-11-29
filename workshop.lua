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

local Workshop = {}

Workshop.ORDER = { "chitin", "teeth", "glands", "fins", "gut", "instinct", "eye", "molt" }

-- costs[n] is the price of level n. stats(n) lists the stat modifiers
-- (stats.lua format) that n levels grant.
Workshop.DEFS = {
    chitin = {
        name = "Thick Chitin", text = "Start every run with one more chitin layer.",
        costs = { 40, 90 },
        stats = function(n) return { { stat = "shieldMax", add = n } } end,
    },
    teeth = {
        name = "Serrated Teeth", text = "Spit, bites, bursts and the lure all hit 8% harder.",
        costs = { 15, 25, 40, 60, 85 },
        stats = function(n)
            return { { stat = "damage", mul = 1.08 ^ n }, { stat = "lureDamage", mul = 1.08 ^ n } }
        end,
    },
    glands = {
        name = "Spit Glands", text = "Spit 6% faster. The lure circles 6% faster.",
        costs = { 15, 25, 40, 60, 85 },
        stats = function(n)
            return { { stat = "fireCooldown", mul = 0.94 ^ n }, { stat = "lureSpin", mul = 1.06 ^ n } }
        end,
    },
    fins = {
        name = "Strong Fins", text = "Swim 5% faster and regrow dashes 5% sooner.",
        costs = { 15, 25, 40, 60 },
        stats = function(n)
            return { { stat = "moveSpeed", mul = 1.05 ^ n }, { stat = "dashCooldown", mul = 0.95 ^ n } }
        end,
    },
    gut = {
        name = "Deep Gut", text = "Every piece of meat feeds you 8% more.",
        costs = { 12, 20, 32, 48, 70 },
        stats = function(n) return { { stat = "meatMult", mul = 1.08 ^ n } } end,
    },
    instinct = {
        name = "Old Instinct", text = "One more reroll in every run.",
        costs = { 20, 40, 70 },
    },
    eye = {
        name = "Third Eye", text = "Every pick offers a fourth card.",
        costs = { 150 },
    },
    molt = {
        name = "Second Molt", text = "Once a run, a killing blow only sheds your skin.",
        costs = { 200 },
    },
}

Workshop.PRESTIGE_POWER = 0.10

-- The stat modifiers n prestiges grant: damage (globs, bites, bursts and the
-- lure) and meat, each (1 + PRESTIGE_POWER)^n.
function Workshop.prestigeMods(n)
    if not n or n <= 0 then return {} end
    local k = (1 + Workshop.PRESTIGE_POWER) ^ n
    return { { stat = "damage", mul = k }, { stat = "lureDamage", mul = k }, { stat = "meatMult", mul = k } }
end

-- Reset a full Workshop for a prestige. Returns true, or false and
-- "incomplete".
function Workshop.prestige(profile)
    if not Workshop.complete(profile.workshop) then return false, "incomplete" end
    profile.workshop = {}
    profile.prestige = (profile.prestige or 0) + 1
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

-- Buy the next level of an item with the profile's Cores. Returns true, or
-- false and "maxed" or "cores".
function Workshop.buy(profile, id)
    profile.workshop = profile.workshop or {}
    local cost = Workshop.nextCost(profile.workshop, id)
    if not cost then return false, "maxed" end
    if (profile.cores or 0) < cost then return false, "cores" end
    profile.cores = profile.cores - cost
    profile.workshop[id] = Workshop.level(profile.workshop, id) + 1
    return true
end

-- The stat modifiers all bought levels (and any prestiges) grant.
function Workshop.mods(levels, prestige)
    local out = Workshop.prestigeMods(prestige)
    for _, id in ipairs(Workshop.ORDER) do
        local n = Workshop.level(levels, id)
        local f = Workshop.DEFS[id].stats
        if n > 0 and f then
            for _, m in ipairs(f(n)) do out[#out + 1] = m end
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

-- Whether every item is maxed (the prestige reset opens then).
function Workshop.complete(levels)
    for _, id in ipairs(Workshop.ORDER) do
        if Workshop.level(levels, id) < Workshop.max(id) then return false end
    end
    return true
end

-- Cores to buy everything.
function Workshop.total()
    local sum = 0
    for _, id in ipairs(Workshop.ORDER) do
        for _, c in ipairs(Workshop.DEFS[id].costs) do sum = sum + c end
    end
    return sum
end

return Workshop
