-- Reef Reaper -- the flag items: the former trophies and the phase 2 items
-- (research/items-design.md).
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
    -- Phase 2 (research/items-design.md): glob modifiers, familiars and verbs.
    -- traits.lua and familiars.lua do their work.
    "seeker_barbs", "brood_sacs", "rebound", "arc_nerve", "caustic_burst", "ghostwater", "eel_wave", "orbit_eggs",
    "remora", "pilot_fish", "bait_ball", "cleaner_shrimp",
    "death_roll", "blood_in_the_water", "thrashing_jaw", "cold_light",
    -- Phase 3: shot types (shots.lua). Each replaces the spit; one at a time.
    "acid_jet", "spine_burst", "shock_coil", "roe_mortar", "tongue_lash",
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

-- Phase 2, by tier.
Items.SEEKER_TURN = { 2.5, 4, 6 }      -- Seeker Barbs: rad/s a glob turns toward its fish
Items.SEEKER_RANGE = 420               -- px it looks for one
Items.BROOD_SPLIT = { 2, 3, 4 }        -- Brood Sacs: globs a kill splits into
Items.BROOD_SHARE = 0.5                -- each child's share of the glob's damage
Items.REBOUNDS = { 1, 2, 3 }           -- Rebound: bounces off the sides and top
Items.ARC_JUMPS = { 1, 2, 3 }          -- Arc Nerve: fish a hit jumps to, one after another
Items.ARC_RANGE, Items.ARC_SHARE = 100, 0.5
Items.CAUSTIC_SHARE = { 0.6, 0.8, 1 }  -- Caustic Burst: splash damage share
Items.CAUSTIC_RADIUS = { 40, 50, 60 }
Items.GHOST_REACH = { 1, 1.6, 1.6 }    -- Ghostwater: how far past the glob it erases shots
Items.WAVE_WIDTH = { 1.5, 1.75, 2 }    -- Eel Wave: the glob's hit, wider
Items.WAVE_AMP, Items.WAVE_FREQ = 16, 12
Items.EGG_TIME = { 2, 3, 4 }           -- Orbit Eggs: seconds an egg circles you
Items.EGG_ORBIT, Items.EGG_SPIN, Items.EGG_MAX = 56, 3.2, 8
Items.REMORA_EVERY = { 0.8, 0.6, 0.45 } -- Remora: seconds between its globs
Items.REMORA_DAMAGE = 0.75             -- its globs' share of your damage
Items.PILOT_EVERY = { 3, 2, 1.25 }     -- Pilot Fish: seconds between blocked shots
Items.PILOT_REACH = 26
Items.BAIT_FISH = { 3, 4, 5 }          -- Bait Ball: fish circling you
Items.BAIT_DAMAGE = { 0.5, 0.5, 0.75 } -- their nip, as a share of your damage
Items.BAIT_ORBIT, Items.BAIT_SPIN, Items.BAIT_HIT, Items.BAIT_REBITE = 44, 4.2, 9, 0.5
Items.SHRIMP_SPEED = { 240, 300, 360 } -- Cleaner Shrimp
Items.SHRIMP_RANGE = 320               -- px from you it fetches meat
Items.ROLL_REACH = { 40, 55, 70 }      -- Death Roll: px round the dash it bites
Items.BLOOD_TIME = { 2, 3, 4 }         -- Blood in the Water: seconds a pool lasts
Items.BLOOD_DPS = { 0.5, 0.75, 1 }     -- its damage a second, as a share of your damage
Items.BLOOD_RADIUS, Items.BLOOD_SLOW, Items.BLOOD_MAX = 36, 0.5, 12
Items.THRASH_DELAY = 0.3               -- Thrashing Jaw: seconds between strikes
Items.THRASH = { { 1 }, { 1.3 }, { 1, 1 } }   -- each extra strike's radius, by tier
Items.COLD_FREEZE = { 1, 1.5, 2 }      -- Cold Light: seconds every fish freezes

-- Phase 3, the shot types (shots.lua), by tier. A cycle is in seconds at the
-- base spit rate; the creature's own rate and the spit-rate items scale it.
Items.JET_CYCLE, Items.JET_TICK = 1.2, 0.15             -- Acid Jet
Items.JET_TIME = { 0.6, 0.75, 0.9 }
Items.JET_DAMAGE = { 0.9, 1.1, 1.3 }                    -- per tick, a share of your damage
Items.JET_WIDTH = { 20, 26, 32 }
Items.SPINE_CYCLE, Items.SPINE_CONE, Items.SPINE_DAMAGE = 1.0, math.rad(40), 0.55   -- Spine Burst
Items.SPINE_COUNT = { 12, 16, 20 }
Items.COIL_CYCLE = { 1.5, 1.25, 1.0 }                   -- Shock Coil
Items.COIL_RADIUS = { 170, 200, 230 }
Items.COIL_DAMAGE = { 1.6, 2.0, 2.4 }
Items.COIL_SPEED = 420
Items.MORTAR_CYCLE, Items.MORTAR_FLIGHT, Items.MORTAR_DAMAGE = 1.4, 0.9, 4   -- Roe Mortar
Items.MORTAR_SACS = { 1, 1, 2 }
Items.MORTAR_RADIUS = { 70, 85, 85 }
Items.MORTAR_RANGE = 520
Items.TONGUE_CYCLE = { 0.8, 0.7, 0.6 }                  -- Tongue Lash
Items.TONGUE_REACH = { 220, 260, 300 }
Items.TONGUE_OUT, Items.TONGUE_HOLD, Items.TONGUE_WIDTH, Items.TONGUE_DAMAGE = 0.16, 0.04, 16, 1.5
-- The shot types that replace the glob altogether (Spine Burst still fires
-- globs, so the spit items keep working with it).
Items.SHOTS = { acid_jet = true, spine_burst = true, shock_coil = true, roe_mortar = true, tongue_lash = true }
Items.NOT_GLOB = { acid_jet = true, shock_coil = true, roe_mortar = true, tongue_lash = true }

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

    -- Phase 2: glob modifiers.
    seeker_barbs = { tags = { "ACID", "LIGHT" }, name = "Seeker Barbs", needs = "glob",
        text = { "Globs curve toward the nearest fish.", "Globs curve sharply toward the nearest fish.",
                 "Globs hunt the nearest fish, turning hard." } },
    brood_sacs = { rarity = "rare", tags = { "SPORE", "MEAT" }, name = "Brood Sacs", needs = "glob",
        text = { "A glob that kills splits into 2 small globs.", "A glob that kills splits into 3 small globs.",
                 "A glob that kills splits into 4 small globs." } },
    rebound = { tags = { "ACID", "INK" }, name = "Rebound", needs = "glob",
        text = { "Globs bounce once off the walls and the top.", "Globs bounce twice off the walls and the top.",
                 "Globs bounce three times off the walls and the top." } },
    arc_nerve = { rarity = "rare", tags = { "FRENZY", "LIGHT" }, name = "Arc Nerve", needs = "glob",
        text = { "A glob's hit arcs to a fish nearby for half damage.",
                 "A glob's hit arcs on through 2 fish nearby for half damage.",
                 "A glob's hit arcs on through 3 fish nearby for half damage." } },
    caustic_burst = { rarity = "rare", tags = { "SPORE", "ACID" }, name = "Caustic Burst", needs = "glob",
        text = { "Globs burst on a hit, splashing fish nearby for 60%, but spit 20% slower.",
                 "Globs burst on a hit, splashing fish nearby for 80%, but spit 20% slower.",
                 "Globs burst wide on a hit, splashing fish nearby for full damage, but spit 20% slower." } },
    ghostwater = { tags = { "INK" }, name = "Ghostwater", needs = "glob",
        text = { "Globs erase the enemy shots they cross.", "Globs erase the enemy shots they pass near.",
                 "Globs erase the enemy shots they pass near, and the shots turn to meat." } },
    eel_wave = { tags = { "BITE", "ACID" }, name = "Eel Wave", needs = "glob",
        text = { "Globs swim a wave path and hit 50% wider.", "Globs swim a wave path and hit 75% wider.",
                 "Globs swim a wave path and hit twice as wide." } },
    orbit_eggs = { tags = { "SPORE", "CHITIN" }, name = "Orbit Eggs", needs = "glob",
        text = { "Globs that reach the top come back and circle you for 2 s, blocking shots.",
                 "Globs that reach the top come back and circle you for 3 s, blocking shots.",
                 "Globs that reach the top come back and circle you for 4 s, blocking shots." } },

    -- Phase 2: familiars (familiars.lua), for every creature.
    remora = { rarity = "rare", tags = { "ACID", "MEAT" }, name = "Remora",
        text = { "A remora clings to you and spits at the nearest fish.", "A remora clings to you and spits faster.",
                 "A remora clings to you and spits very fast." } },
    pilot_fish = { tags = { "CHITIN", "INK" }, name = "Pilot Fish",
        text = { "A pilot fish swims ahead of you and blocks a shot every 3 s.",
                 "A pilot fish swims ahead of you and blocks a shot every 2 s.",
                 "A pilot fish swims ahead of you and blocks a shot every 1.25 s." } },
    bait_ball = { rarity = "rare", tags = { "BITE", "SPORE" }, name = "Bait Ball",
        text = { "Three little fish circle you and nip what they touch.",
                 "Four little fish circle you and nip what they touch.",
                 "Five little fish circle you and nip hard." } },
    cleaner_shrimp = { tags = { "MEAT" }, name = "Cleaner Shrimp",
        text = { "A shrimp fetches the meat around you.", "A quicker shrimp fetches the meat around you.",
                 "A darting shrimp fetches the meat around you." } },

    -- Phase 2: verbs, for every creature.
    death_roll = { rarity = "rare", tags = { "BITE" }, name = "Death Roll",
        text = { "Your dash spins, biting fish within 40 px of its path.",
                 "Your dash spins, biting fish within 55 px of its path.",
                 "Your dash spins, biting fish within 70 px of its path." } },
    blood_in_the_water = { tags = { "MEAT", "VENOM" }, name = "Blood in the Water",
        text = { "Kills leave blood for 2 s; fish in it slow and take damage.",
                 "Kills leave blood for 3 s; fish in it slow and take damage.",
                 "Kills leave blood for 4 s; fish in it slow and take more damage." } },
    thrashing_jaw = { rarity = "rare", tags = { "FRENZY", "BITE" }, name = "Thrashing Jaw",
        text = { "The Jaw strikes twice.", "The Jaw strikes twice, the second time wider.",
                 "The Jaw strikes three times." } },
    cold_light = { rarity = "rare", tags = { "LIGHT", "INK" }, name = "Cold Light",
        text = { "Each Jaw flashes: every fish freezes for 1 s.", "Each Jaw flashes: every fish freezes for 1.5 s.",
                 "Each Jaw flashes: every fish freezes for 2 s." } },

    -- Phase 3: shot types. Each replaces your spit (shots.lua); only one at a
    -- time. Taking one that is not Spine Burst ends the spit items' work.
    acid_jet = { rarity = "epic", tags = { "ACID" }, name = "Acid Jet", needs = "glob", shot = true,
        text = { "Replaces your spit: an acid beam pours up from your maw, burning every fish in its line.",
                 "Replaces your spit: a longer, stronger acid beam.",
                 "Replaces your spit: a wide, long, searing acid beam." } },
    spine_burst = { rarity = "epic", tags = { "BITE", "SPORE" }, name = "Spine Burst", needs = "glob", shot = true,
        text = { "Replaces your spit: every second, a cone of 12 spines. Spit items still apply.",
                 "Replaces your spit: every second, a cone of 16 spines. Spit items still apply.",
                 "Replaces your spit: every second, a cone of 20 spines. Spit items still apply." } },
    shock_coil = { rarity = "epic", tags = { "LIGHT", "FRENZY" }, name = "Shock Coil", needs = "glob", shot = true,
        text = { "Replaces your spit: an electric ring pulses out from you, shocking every fish it crosses.",
                 "Replaces your spit: a wider, faster, stronger ring.",
                 "Replaces your spit: a huge ring, pulsing every second." } },
    roe_mortar = { rarity = "epic", tags = { "SPORE", "MEAT" }, name = "Roe Mortar", needs = "glob", shot = true,
        text = { "Replaces your spit: lob a roe sac at the thickest school; it bursts for heavy damage.",
                 "Replaces your spit: a roe sac with a wider burst.",
                 "Replaces your spit: two roe sacs at a time, wide bursts." } },
    tongue_lash = { rarity = "epic", tags = { "BITE" }, name = "Tongue Lash", needs = "glob", shot = true,
        text = { "Replaces your spit: your tongue lashes up and back, hitting every fish both ways.",
                 "Replaces your spit: a longer, faster tongue.",
                 "Replaces your spit: a very long, very fast tongue." } },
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
    if tier("caustic_burst") > 0 then mul("fireCooldown", 1.25) end
    return mods
end

return Items
