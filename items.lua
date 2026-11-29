-- Reef Reaper -- the former trophies, now items (research/items-design.md).
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A run holds items = { [id] = true }; each is taken at most once (pool.lua
-- decides the offers). Some are the partners that let a former mutation
-- evolve (upgrades.lua); every one also does something on its own. Stat
-- effects come from Items.modifiers; the rest are flags game.lua and
-- traits.lua check (items.<id>). rarity is common unless set.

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

-- Tiers (the user's idea, 2026-11-29): every item has I, II and III. A pick
-- can upgrade a held item instead of taking a new one. items[id] holds the
-- tier (1-3; true counts as 1), and a tuned number is a list by tier.
Items.BARB_RADIUS = 70                 -- Barbed Tongue: px around a dash kill
Items.BARB_DAMAGE = { 1, 2, 3 }
Items.SPORE_POD_EVERY = { 12, 9, 6 }   -- Spore Pod: kills per burst
Items.SPORE_POD_GLOBS = 8
Items.LURE_RANGE = { 2, 3, 4 }         -- Lure Light: pull from this many times the pickup radius
Items.LURE_SPEED = 260                 -- px/second the meat drifts toward you
Items.INK_RADIUS = { 120, 170, 220 }   -- Ink Gland: px of enemy shots wiped where a dash starts
Items.SERRATED_HIT = { 1, 1.5, 2 }     -- Serrated Tooth: burst damage on a poisoned fish
Items.PEARL_HIT = { 1, 1.3, 1.6 }      -- Pearl Gullet: shell damage
Items.BURST_REACH = { 1, 1.25, 1.5 }   -- Burst Bladder: burst radius

-- An item's tier in a run's items table: 0 when not held.
function Items.tier(items, id)
    local v = items and items[id]
    if v == true then return 1 end
    return v or 0
end

-- partner = the former mutation this item lets evolve. text[tier] is what the
-- item does at that tier.
Items.DEFS = {
    barbed_tongue = {
        tags = { "BITE", "ACID" },
        name = "Barbed Tongue", partner = "pierce",
        text = { "Dash kills spray barbs: fish near the kill take 1 damage.",
                 "Dash kills spray barbs: fish near the kill take 2 damage.",
                 "Dash kills spray barbs: fish near the kill take 3 damage." },
    },
    spore_pod = {
        tags = { "SPORE" },
        name = "Spore Pod", partner = "spread", needs = "glob",
        text = { "Every 12th kill bursts 8 globs out of you.", "Every 9th kill bursts 8 globs out of you.",
                 "Every 6th kill bursts 8 globs out of you." },
    },
    molt_husk = {
        rarity = "rare",
        tags = { "CHITIN" },
        name = "Molt Husk", partner = "hull_plating",
        text = { "+1 chitin layer, and a lost layer regrows at each new depth.",
                 "+2 chitin layers, and a lost layer regrows at each new depth.",
                 "+3 chitin layers, and a lost layer regrows at each new depth." },
    },
    second_stomach = {
        rarity = "rare",
        tags = { "BITE", "INK" },
        name = "Second Stomach",
        text = { "+1 dash charge: dash twice in a row.", "+1 dash charge, and dashes regrow 20% sooner.",
                 "+2 dash charges, and dashes regrow 20% sooner." },
    },
    lure_light = {
        tags = { "MEAT", "LIGHT" },
        name = "Lure Light", partner = "lantern_bulb",
        text = { "Meat drifts to you from twice as far.", "Meat drifts to you from three times as far.",
                 "Meat drifts to you from four times as far." },
    },
    blood_frenzy = {
        tags = { "FRENZY" },
        name = "Blood Frenzy",
        text = { "Kill chains last 0.8 s longer.", "Kill chains last 1.4 s longer.", "Kill chains last 2 s longer." },
    },
    gorge = {
        rarity = "rare",
        tags = { "MEAT" },
        name = "Gorge",
        text = { "+50% growth from meat, but swim 8% slower.", "+75% growth from meat, but swim 8% slower.",
                 "Double growth from meat, but swim 8% slower." },
    },
    ink_gland = {
        tags = { "INK" },
        name = "Ink Gland",
        text = { "Each dash leaves an ink cloud that wipes enemy shots around where you started.",
                 "Each dash leaves a wider ink cloud that wipes enemy shots around where you started.",
                 "Each dash leaves a huge ink cloud that wipes enemy shots around where you started." },
    },

    -- Batch 1.
    heart_of_the_eaten = { rarity = "rare", tags = { "BITE", "ACID" }, name = "Heart of the Eaten",
        text = { "After a dash-bite kill, your next 5 attacks deal double damage.",
                 "After a dash-bite kill, your next 8 attacks deal double damage.",
                 "After a dash-bite kill, your next 12 attacks deal double damage." } },
    leech_barb = { tags = { "MEAT", "CHITIN" }, name = "Leech Barb",
        text = { "Eating 40 meat regrows a chitin layer, once a wave.",
                 "Eating 30 meat regrows a chitin layer, once a wave.",
                 "Eating 20 meat regrows a chitin layer, once a wave." } },
    dying_breath = { tags = { "INK", "CHITIN" }, name = "Dying Breath",
        text = { "The rescue window lasts twice as long, and a rescue keeps you safe 0.5 s longer.",
                 "The rescue window lasts 2.5 times as long, and a rescue keeps you safe 0.75 s longer.",
                 "The rescue window lasts three times as long, and a rescue keeps you safe 1 s longer." } },
    eel_coil = { tags = { "FRENZY", "ACID" }, name = "Eel Coil", partner = "adrenal_core",
        text = { "Chain 5: globs pierce 1 more fish. Chain 10: 30% faster tempo.",
                 "Chain 4: globs pierce 1 more fish. Chain 8: 30% faster tempo.",
                 "Chain 3: globs pierce 1 more fish. Chain 6: 30% faster tempo." } },
    puffer_gland = { tags = { "SPORE", "BITE" }, name = "Puffer Gland", needs = "glob",
        text = { "Each dash starts with a ring of 8 globs.", "Each dash starts with a ring of 12 globs.",
                 "Each dash starts with a ring of 16 globs." } },
    hollow_bones = { rarity = "rare", tags = { "INK", "BITE" }, name = "Hollow Bones",
        text = { "-1 chitin layer, but swim 25% faster and dashes regrow 25% sooner.",
                 "-1 chitin layer, but swim 35% faster and dashes regrow 35% sooner.",
                 "-1 chitin layer, but swim 45% faster and dashes regrow 45% sooner." } },
    tapeworm = { rarity = "rare", tags = { "MEAT" }, name = "Tapeworm", partner = "feeding_frenzy",
        text = { "+60% growth, but after 3 s without a kill you lose 1 meat a second.",
                 "+90% growth, but after 3 s without a kill you lose 1 meat a second.",
                 "+120% growth, but after 3 s without a kill you lose 1 meat a second." } },
    barracuda_fang = { tags = { "BITE", "FRENZY" }, name = "Barracuda Fang",
        text = { "A dash that bites 3 fish gives the dash back.", "A dash that bites 2 fish gives the dash back.",
                 "A dash that bites a fish gives the dash back." } },
    bitter_bile = { rarity = "rare", tags = { "ACID" }, name = "Bitter Bile",
        text = { "+50% damage, but spit 20% slower.", "+75% damage, but spit 20% slower.",
                 "Double damage, but spit 20% slower." } },
    still_water = { tags = { "INK", "ACID" }, name = "Still Water",
        text = { "Hold still for 1 s: +50% damage and 20% faster tempo until you move.",
                 "Hold still for 1 s: +75% damage and 30% faster tempo until you move.",
                 "Hold still for 1 s: double damage and 40% faster tempo until you move." } },
    lamprey_mouth = { tags = { "MEAT", "VENOM" }, name = "Lamprey Mouth", needs = "venom",
        text = { "Poisoned fish drop 1 more meat.", "Poisoned fish drop 2 more meat.",
                 "Poisoned fish drop 3 more meat." } },
    red_tide_vial = { tags = { "VENOM", "FRENZY" }, name = "Red Tide Vial", needs = "venom", partner = "venom_glands",
        text = { "A poisoned fish that dies poisons the fish around it.",
                 "A poisoned fish that dies poisons the fish in a wider ring around it.",
                 "A poisoned fish that dies poisons the fish in a wide ring around it." } },
    serrated_tooth = { tags = { "BITE", "VENOM" }, name = "Serrated Tooth", needs = "burst",
        text = { "Your dash bursts poison every fish they hit.",
                 "Your dash bursts poison every fish they hit, and hit poisoned fish 50% harder.",
                 "Your dash bursts poison every fish they hit, and hit poisoned fish twice as hard." } },
    numbing_barbs = { tags = { "VENOM", "INK" }, name = "Numbing Barbs",
        text = { "Every hit has a 12% chance to paralyse the fish.", "Every hit has an 18% chance to paralyse the fish.",
                 "Every hit has a 24% chance to paralyse the fish." } },
    maddening_toxin = { rarity = "rare", tags = { "VENOM", "FRENZY" }, name = "Maddening Toxin", needs = "venom",
        text = { "A fish stung 3 times turns on its own school.", "A fish stung twice turns on its own school.",
                 "A fish you sting turns on its own school." } },
    pearl_gullet = { rarity = "epic", tags = { "CHITIN", "ACID" }, name = "Pearl Gullet", needs = "glob",
        text = { "Dash through enemy shots to swallow them: each stores a huge piercing shell.",
                 "Dash through enemy shots to swallow them: each stores a huge piercing shell that hits 30% harder.",
                 "Dash through enemy shots to swallow them: each stores a huge piercing shell that hits 60% harder." } },
    burst_bladder = { rarity = "rare", tags = { "BITE", "SPORE" }, name = "Burst Bladder",
        text = { "Every dash ends in a burst that hurts the fish around you.",
                 "Every dash ends in a wider burst that hurts the fish around you.",
                 "Every dash ends in a huge burst that hurts the fish around you." } },
}

-- Stat modifiers for Stats.derive, by tier.
function Items.modifiers(items)
    local mods = {}
    if not items then return mods end
    local function add(stat, v) mods[#mods + 1] = { stat = stat, add = v } end
    local function mul(stat, v) mods[#mods + 1] = { stat = stat, mul = v } end
    local function tier(id) return Items.tier(items, id) end
    local n = tier("molt_husk");      if n > 0 then add("shieldMax", n) end
    n = tier("second_stomach")
    if n > 0 then
        add("dashCharges", (n >= 3) and 2 or 1)
        if n >= 2 then mul("dashCooldown", 0.8) end
    end
    n = tier("blood_frenzy");         if n > 0 then add("chainWindow", ({ 0.8, 1.4, 2 })[n]) end
    n = tier("gorge")
    if n > 0 then
        add("meatMult", ({ 0.5, 0.75, 1 })[n])
        mul("moveSpeed", 0.92)
    end
    n = tier("hollow_bones")
    if n > 0 then
        add("shieldMax", -1)
        mul("moveSpeed", ({ 1.25, 1.35, 1.45 })[n])
        mul("dashCooldown", ({ 0.75, 0.65, 0.55 })[n])
    end
    n = tier("tapeworm");             if n > 0 then add("meatMult", ({ 0.6, 0.9, 1.2 })[n]) end
    n = tier("bitter_bile")
    if n > 0 then
        local m = ({ 1.5, 1.75, 2 })[n]
        mul("damage", m)
        mul("lureDamage", m)
        mul("fireCooldown", 1.25)
    end
    n = tier("burst_bladder");        if n > 0 then mul("burstRadius", Items.BURST_REACH[n]) end
    return mods
end

return Items
