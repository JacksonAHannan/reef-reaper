-- Reef Reaper -- trophies: unique items claimed at wave clears.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A run holds items = { [id] = true }. Each trophy can be held once. Some are
-- the partners that let a maxed mutation evolve (upgrades.lua); every trophy
-- also does something on its own. Stat effects come from Items.modifiers;
-- the rest are flags game.lua checks (items.<id>).
--
-- This is the starter set. research/upgrade-synergy.md proposes the full
-- pool.

local Items = {}

Items.ORDER = {
    "barbed_tongue", "spore_pod", "molt_husk",
    "second_stomach", "lure_light", "blood_frenzy", "gorge", "ink_gland",
}

-- Tuning for the flag trophies.
Items.BARB_RADIUS = 70        -- Barbed Tongue: px around a dash kill
Items.BARB_DAMAGE = 1
Items.SPORE_POD_EVERY = 12    -- Spore Pod: kills per burst
Items.SPORE_POD_GLOBS = 8
Items.LURE_RANGE = 2          -- Lure Light: pull from this many times the pickup radius
Items.LURE_SPEED = 260        -- px/second the meat drifts toward you
Items.INK_RADIUS = 120        -- Ink Gland: px of enemy shots wiped where a dash starts

-- partner = the mutation this trophy lets evolve.
Items.DEFS = {
    barbed_tongue = {
        name = "Barbed Tongue", partner = "pierce",
        text = "Dash kills spray barbs: fish near the kill take 1 damage.",
    },
    spore_pod = {
        name = "Spore Pod", partner = "spread", needs = "glob",
        text = "Every 12th kill bursts 8 globs out of you.",
    },
    molt_husk = {
        name = "Molt Husk", partner = "hull_plating",
        text = "+1 chitin layer.",
    },
    second_stomach = {
        name = "Second Stomach",
        text = "+1 dash charge: dash twice in a row.",
    },
    lure_light = {
        name = "Lure Light",
        text = "Meat drifts to you from twice as far.",
    },
    blood_frenzy = {
        name = "Blood Frenzy",
        text = "Kill chains last 0.8 s longer.",
    },
    gorge = {
        name = "Gorge",
        text = "+40% growth from meat, but swim 8% slower.",
    },
    ink_gland = {
        name = "Ink Gland",
        text = "Each dash leaves an ink cloud that wipes enemy shots around where you started.",
    },
}

-- Stat modifiers for Stats.derive.
function Items.modifiers(items)
    local mods = {}
    if not items then return mods end
    if items.molt_husk then mods[#mods + 1] = { stat = "shieldMax", add = 1 } end
    if items.second_stomach then mods[#mods + 1] = { stat = "dashCharges", add = 1 } end
    if items.blood_frenzy then mods[#mods + 1] = { stat = "chainWindow", add = 0.8 } end
    if items.gorge then
        mods[#mods + 1] = { stat = "meatMult", add = 0.4 }
        mods[#mods + 1] = { stat = "moveSpeed", mul = 0.92 }
    end
    return mods
end

-- Up to n distinct trophies the run does not hold yet, drawn with the given
-- RNG. A partner trophy whose mutation the run already has is twice as
-- likely, so evolutions come within reach. Ids in avoid are left out while
-- enough others remain (rerolls).
function Items.offer(rng, items, stacks, n, avoid, provides)
    local avoidSet = {}
    for _, id in ipairs(avoid or {}) do avoidSet[id] = true end
    local open, fresh = {}, {}
    for _, id in ipairs(Items.ORDER) do
        local needs = Items.DEFS[id].needs
        if not (items and items[id]) and not (needs and provides and not provides[needs]) then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    local pool = (#fresh >= n) and fresh or open

    local function weight(id)
        local partner = Items.DEFS[id].partner
        return (partner and stacks and (stacks[partner] or 0) > 0) and 2 or 1
    end
    local picks = {}
    while #picks < n and #pool > 0 do
        local total = 0
        for _, id in ipairs(pool) do total = total + weight(id) end
        local roll = rng:random() * total
        local chosen = #pool
        for i, id in ipairs(pool) do
            roll = roll - weight(id)
            if roll < 0 then chosen = i; break end
        end
        picks[#picks + 1] = table.remove(pool, chosen)
    end
    return picks
end

return Items
