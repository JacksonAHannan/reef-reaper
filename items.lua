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
    -- Batch 1 of the pool expansion (research/build-design.md); traits.lua
    -- does their work.
    "heart_of_the_eaten", "leech_barb", "dying_breath", "eel_coil", "puffer_gland",
    "hollow_bones", "tapeworm", "barracuda_fang", "bitter_bile", "still_water",
    "lamprey_mouth", "red_tide_vial", "serrated_tooth", "numbing_barbs", "maddening_toxin",
    "pearl_gullet", "burst_bladder",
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
        tags = { "BITE", "ACID" },
        name = "Barbed Tongue", partner = "pierce",
        text = "Dash kills spray barbs: fish near the kill take 1 damage.",
    },
    spore_pod = {
        tags = { "SPORE" },
        name = "Spore Pod", partner = "spread", needs = "glob",
        text = "Every 12th kill bursts 8 globs out of you.",
    },
    molt_husk = {
        tags = { "CHITIN" },
        name = "Molt Husk", partner = "hull_plating",
        text = "+1 chitin layer.",
    },
    second_stomach = {
        tags = { "BITE", "INK" },
        name = "Second Stomach",
        text = "+1 dash charge: dash twice in a row.",
    },
    lure_light = {
        tags = { "MEAT", "LIGHT" },
        name = "Lure Light", partner = "lantern_bulb",
        text = "Meat drifts to you from twice as far.",
    },
    blood_frenzy = {
        tags = { "FRENZY" },
        name = "Blood Frenzy",
        text = "Kill chains last 0.8 s longer.",
    },
    gorge = {
        tags = { "MEAT" },
        name = "Gorge",
        text = "+40% growth from meat, but swim 8% slower.",
    },
    ink_gland = {
        tags = { "INK" },
        name = "Ink Gland",
        text = "Each dash leaves an ink cloud that wipes enemy shots around where you started.",
    },

    -- Batch 1.
    heart_of_the_eaten = { tags = { "BITE", "ACID" }, name = "Heart of the Eaten",
        text = "After a dash-bite kill, your next 5 attacks deal double damage." },
    leech_barb = { tags = { "MEAT", "CHITIN" }, name = "Leech Barb",
        text = "Eating 40 meat regrows a chitin layer, once a wave." },
    dying_breath = { tags = { "INK", "CHITIN" }, name = "Dying Breath",
        text = "The rescue window lasts twice as long, and a rescue keeps you safe 0.5 s longer." },
    eel_coil = { tags = { "FRENZY", "ACID" }, name = "Eel Coil", partner = "adrenal_core",
        text = "Chain 5: globs pierce 1 more fish. Chain 10: 30% faster tempo." },
    puffer_gland = { tags = { "SPORE", "BITE" }, name = "Puffer Gland", needs = "glob",
        text = "Each dash starts with a ring of 8 globs." },
    hollow_bones = { tags = { "INK", "BITE" }, name = "Hollow Bones",
        text = "-1 chitin layer, but swim 25% faster and dashes regrow 25% sooner." },
    tapeworm = { tags = { "MEAT" }, name = "Tapeworm", partner = "feeding_frenzy",
        text = "+60% growth, but after 3 s without a kill you lose 1 meat a second." },
    barracuda_fang = { tags = { "BITE", "FRENZY" }, name = "Barracuda Fang",
        text = "A dash that bites 3 fish gives the dash back." },
    bitter_bile = { tags = { "ACID" }, name = "Bitter Bile",
        text = "+50% damage, but spit 20% slower." },
    still_water = { tags = { "INK", "ACID" }, name = "Still Water",
        text = "Hold still for 1 s: +50% damage and 20% faster tempo until you move." },
    lamprey_mouth = { tags = { "MEAT", "VENOM" }, name = "Lamprey Mouth", needs = "venom",
        text = "Poisoned fish drop 1 more meat." },
    red_tide_vial = { tags = { "VENOM", "FRENZY" }, name = "Red Tide Vial", needs = "venom", partner = "venom_glands",
        text = "A poisoned fish that dies poisons the fish around it." },
    serrated_tooth = { tags = { "BITE", "VENOM" }, name = "Serrated Tooth", needs = "burst",
        text = "Your dash bursts poison every fish they hit." },
    numbing_barbs = { tags = { "VENOM", "INK" }, name = "Numbing Barbs",
        text = "Every hit has a 12% chance to paralyse the fish." },
    maddening_toxin = { tags = { "VENOM", "FRENZY" }, name = "Maddening Toxin", needs = "venom",
        text = "A fish stung 3 times turns on its own school." },
    pearl_gullet = { tags = { "CHITIN", "ACID" }, name = "Pearl Gullet", needs = "glob",
        text = "Dash through enemy shots to swallow them: each stores a huge piercing shell." },
    burst_bladder = { tags = { "BITE", "SPORE" }, name = "Burst Bladder",
        text = "Every dash ends in a burst that hurts the fish around you." },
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
    if items.hollow_bones then
        mods[#mods + 1] = { stat = "shieldMax", add = -1 }
        mods[#mods + 1] = { stat = "moveSpeed", mul = 1.25 }
        mods[#mods + 1] = { stat = "dashCooldown", mul = 0.75 }
    end
    if items.tapeworm then mods[#mods + 1] = { stat = "meatMult", add = 0.6 } end
    if items.bitter_bile then
        mods[#mods + 1] = { stat = "damage", mul = 1.5 }
        mods[#mods + 1] = { stat = "lureDamage", mul = 1.5 }
        mods[#mods + 1] = { stat = "fireCooldown", mul = 1.25 }
    end
    return mods
end

-- Up to n distinct trophies the run does not hold yet, drawn with the given
-- RNG. A partner trophy whose mutation the run already has is twice as
-- likely, so evolutions come within reach. Ids in avoid are left out while
-- enough others remain (rerolls).
function Items.offer(rng, items, stacks, n, avoid, provides, held, tagBoost)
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
        local def = Items.DEFS[id]
        local partner = def.partner
        local w = (partner and stacks and (stacks[partner] or 0) > 0) and 2 or 1
        return w * (tagBoost and tagBoost(def.tags, held) or 1)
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
