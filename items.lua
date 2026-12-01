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
    -- Phase 5 (research/items-design.md: more sources of damage); arsenal.lua
    -- does their work.
    "stinging_cells",
    "electric_organ",
    "flare_gland",
    "scalding_wake",
    "leech_tendrils",
    "spined_hide",
    "bone_shards",
    "jellyfish_halo",
    "anemone",
    "hatchlings",
    "pack_hunter",
    "cuttle_decoy",
    "detonating_roe",
    "shrapnel_bones",
    "carrion_lice",
    "death_bloom",
    "rending_teeth",
    "corrosive_bile",
    "shock_reflex",
    "predators_eye",
    "wounded_prey",
    "ambush",
    "giants_bane",
    "close_quarters",
    "bloodlust",
    "momentum",
    "last_stand",
    "fat_reserves",
    "ink_mines",
    "quill_trail",
    "slipstream",
    "jaw_volley",
    "bone_crusher",
    "leviathans_call",
    "maelstrom",
    "hydrothermal_vent",
    "reef_heart",
    "predator_scent",
    "siphon",
    "twin_jaw",
    "vampire_squid",
    -- The Harpoon Eel's own (harpoon.lua): only it throws a harpoon.
    "reel_line", "twin_barbs", "pinning_barb", "blood_line",
    -- The lures' own (game.lua updateLures): for the Anglerfish, and anyone
    -- with Lantern Bulb's lures.
    "glow_swarm", "venom_bulb", "king_esca", "storm_lure", "gravity_well", "warding_lights",
    -- Keystones (Phase 6; keystones.lua): each changes a rule of the game.
    "undertow", "living_jaw", "thrall", "meat_shield",
}

-- Tiers (the user's idea, 2026-11-29): every item has I, II and III. A pick
-- can upgrade a held item instead of taking a new one. items[id] holds the
-- tier (1-3; true counts as 1), and a tuned number is a list by tier.
Items.BARB_RADIUS = 90                 -- Barbed Tongue: px around a dash kill (was 70)
Items.BARB_DAMAGE = { 1, 1.25, 1.5 }   -- area cap (damage-scaling R2; was 2, 3, 4)
Items.SPORE_POD_EVERY = { 12, 9, 6 }   -- Spore Pod: kills per burst
Items.SPORE_POD_GLOBS = 8
-- Lure Light: pull from this many times the pickup radius (2/3/4 before every
-- creature drew meat in from 2x; the user's playtest notes, 2026-11-29).
Items.LURE_RANGE = { 3, 4, 5 }
Items.LURE_SPEED = 260                 -- px/second the meat drifts toward you
Items.LURE_DARK = { 1.4, 1.7, 2.0 }     -- Lure Light: the Deep Dark's pool of light, times this
-- The lures' items (the user's playtest notes, 2026-11-29: "lots of ways to
-- upgrade the orbitals, and possibly special items for individual powerful
-- orbs"). Venom Bulb: s its bite poisons. Kingly Esca: the first lure's size
-- and bite, times. Storm Lure: s between its arcs, px it reaches, fish it
-- strikes and its damage (times a lure bite).
Items.VENOM_BULB_TIME = { 2, 3, 4 }
Items.KING_SIZE, Items.KING_BITE = 2, { 3, 4, 5 }
Items.STORM_EVERY, Items.STORM_RANGE, Items.STORM_JUMPS, Items.STORM_DAMAGE = { 0.9, 0.75, 0.6 }, 150, 3, 1   -- R2: was 2 every 1.2/1/0.8
-- The lures' pull and their shot-swallowing were the base kit's; they shred
-- everything that early (the user's playtest notes, 2026-11-29: "I like that
-- as an end state, but it's an instant win right now"), so items give them.
-- Gravity Well: px/s loose fish are drawn in, from px. Warding Lights: how
-- much wider than a bite a lure catches a shot.
Items.GRAVITY_PULL, Items.GRAVITY_RANGE = { 80, 110, 140 }, { 90, 110, 130 }
Items.WARD_SIZE = { 1, 1.3, 1.6 }
-- Without Lure Light, meat near you drifts in slowly (the user's playtest
-- notes, 2026-11-29: "light attraction when nearby"): from this many times
-- the pickup radius, at this speed.
Items.MEAT_PULL_RANGE, Items.MEAT_PULL_SPEED = 2, 90
Items.INK_RADIUS = { 120, 170, 170 }   -- Ink Gland: px of enemy shots wiped where a dash starts
Items.SERRATED_HIT = { 1, 1.5, 2 }     -- Serrated Tooth: burst damage on a poisoned fish
Items.PEARL_HIT = { 1, 1.3, 1.6 }      -- Pearl Gullet: shell damage
Items.BURST_REACH = { 1, 1.25, 1.5 }   -- Burst Bladder: burst radius

-- Phase 2, by tier.
Items.SEEKER_TURN = { 1.0, 2.8, 6 }    -- Seeker Barbs: rad/s a glob turns toward its fish (gentle at I, 2026-11-30)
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
Items.REMORA_EVERY = { 0.8, 0.6, 0.6 }  -- Remora: seconds between its globs
Items.REMORA_DAMAGE = 0.75             -- its globs' share of your damage
Items.PILOT_EVERY = { 3, 2, 2 }        -- Pilot Fish: seconds between blocked shots
Items.PILOT_REACH = 26
Items.BAIT_FISH = { 3, 4, 4 }          -- Bait Ball: fish circling you
Items.BAIT_DAMAGE = { 0.5, 0.5, 0.75 } -- their nip, as a share of your damage
Items.BAIT_ORBIT, Items.BAIT_SPIN, Items.BAIT_HIT, Items.BAIT_REBITE = 44, 4.2, 9, 0.5
Items.SHRIMP_SPEED = { 240, 300, 360 } -- Cleaner Shrimp
Items.SHRIMP_RANGE = 320               -- px from you it fetches meat
Items.ROLL_REACH = { 40, 55, 70 }      -- Death Roll: px round the dash it bites
Items.BLOOD_TIME = { 2, 3, 4 }         -- Blood in the Water: seconds a pool lasts
Items.BLOOD_DPS = { 0.5, 0.75, 1 }     -- its damage a second, as a share of your damage
Items.BLOOD_RADIUS, Items.BLOOD_SLOW = 36, 0.5
Items.THRASH_DELAY = 0.3               -- Thrashing Jaw: seconds between strikes
Items.THRASH = { { 1 }, { 1.3 }, { 1, 1 } }   -- each extra strike's radius, by tier
Items.COLD_FREEZE = { 1, 1.5, 1.5 }      -- Cold Light: seconds every fish freezes

-- Phase 3, the shot types (shots.lua), by tier. A cycle is in seconds at the
-- base spit rate; the creature's own rate and the spit-rate items scale it.
Items.JET_CYCLE, Items.JET_TICK = 1.2, 0.15             -- Acid Jet
Items.JET_TIME = { 0.6, 0.75, 0.75 }
Items.JET_DAMAGE = { 0.9, 1.17, 1.17 }                    -- per tick, a share of your damage
Items.JET_WIDTH = { 20, 26, 26 }
Items.SPINE_CYCLE, Items.SPINE_CONE, Items.SPINE_DAMAGE = 1.0, math.rad(40), 0.55   -- Spine Burst
Items.SPINE_COUNT = { 12, 16, 16 }
-- Shock Coil: the weakest item in the balance pass (12 deaths where 4.6 were
-- expected): it was about 1 damage a second per fish, and nothing at range.
Items.COIL_CYCLE = { 0.75, 0.65, 0.65 }          -- faster: its hit is capped (damage-scaling R2)
Items.COIL_RADIUS = { 220, 260, 260 }
Items.COIL_DAMAGE = { 1, 1, 1 }                  -- was 2.5, 3, 3.5
Items.COIL_SPEED = 420
Items.MORTAR_CYCLE, Items.MORTAR_FLIGHT, Items.MORTAR_DAMAGE = 1.4, 0.9, 1   -- Roe Mortar (damage was 4: R2)
Items.MORTAR_SACS = { 2, 2, 3 }                 -- more sacs for the capped hit (was 1, 1, 2)
Items.MORTAR_RADIUS = { 70, 85, 85 }
Items.TONGUE_CYCLE = { 0.6, 0.53, 0.45 }                -- Tongue Lash (faster: its hit is capped, R2)
Items.TONGUE_REACH = { 220, 260, 300 }
-- The tongue snaps out (TONGUE_OUT s), sweeps across an arc of TONGUE_ARC
-- radians in front of you (TONGUE_SWEEP s), and snaps back (the user's
-- playtest notes, 2026-11-29: "the tongue should sweep across in an arc,
-- like a sword"); each lash sweeps the other way. A fish it crosses takes one
-- hit each lash.
Items.TONGUE_OUT, Items.TONGUE_WIDTH, Items.TONGUE_DAMAGE = 0.07, 16, 1   -- was 1.5 (R2)
Items.TONGUE_SWEEP, Items.TONGUE_ARC = { 0.26, 0.23, 0.2 }, math.rad(200)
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
        text = { "Dash kills spray barbs: fish near the kill take 2 damage.",
                 "Dash kills spray barbs: fish near the kill take 3 damage.",
                 "Dash kills spray barbs: fish near the kill take 4 damage." },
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
        text = { "Meat rushes in from 3x your reach. Your light opens the Deep Dark 40% wider.",
                 "Meat rushes in from 4x your reach. Your light opens the Deep Dark 70% wider.",
                 "Meat rushes in from 5x your reach. Your light opens the Deep Dark twice as wide." },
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
        text = { "+50% growth from meat.", "+75% growth from meat.", "Double growth from meat." },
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
        text = { "After a dash-bite kill, your next 5 attacks deal 50% more damage.",
                 "After a dash-bite kill, your next 8 attacks deal 50% more damage.",
                 "After a dash-bite kill, your next 12 attacks deal 50% more damage." } },
    leech_barb = { tags = { "MEAT", "CHITIN" }, name = "Leech Barb",
        text = { "Eating 40 meat regrows a chitin layer, once a wave.",
                 "Eating 30 meat regrows a chitin layer, once a wave.",
                 "Eating 20 meat regrows a chitin layer, once a wave." } },
    -- needs a Jaw: the rescue window opens only with a Jaw charge (game.lua
    -- hurtPlayer), so the four creatures without one could take it for
    -- nothing (the design review, 2026-11-30).
    dying_breath = { tags = { "INK", "CHITIN" }, needs = "jaw", name = "Dying Breath",
        text = { "The rescue window lasts twice as long, and a rescue keeps you safe 0.5 s longer.",
                 "The rescue window lasts 2.5 times as long, and a rescue keeps you safe 0.75 s longer.",
                 "The rescue window lasts three times as long, and a rescue keeps you safe 1 s longer." } },
    eel_coil = { tags = { "FRENZY", "ACID" }, name = "Eel Coil", partner = "adrenal_core",
        text = { "Chain 5: globs pierce 1 more fish. Chain 10: 30% faster tempo.",
                 "Chain 4: globs pierce 1 more fish. Chain 8: 30% faster tempo.",
                 "Chain 3: globs pierce 1 more fish. Chain 6: 30% faster tempo." } },
    puffer_gland = { tags = { "SPORE", "BITE" }, name = "Puffer Gland", needs = "glob", partner = "rupture_cysts",
        text = { "Each dash starts with a ring of 8 globs.", "Each dash starts with a ring of 12 globs.",
                 "Each dash starts with a ring of 16 globs." } },
    hollow_bones = { rarity = "rare", tags = { "INK", "BITE" }, name = "Hollow Bones",
        text = { "-1 chitin layer, but swim 25% faster and dashes regrow 25% sooner.",
                 "-1 chitin layer, but swim 35% faster and dashes regrow 35% sooner.",
                 "-1 chitin layer, but swim 45% faster and dashes regrow 45% sooner." } },
    -- Its downside is back (the user's playtest notes, 2026-11-29).
    tapeworm = { rarity = "rare", tags = { "MEAT" }, name = "Tapeworm", partner = "feeding_frenzy",
        text = { "+60% growth, but after 3 s without a kill you lose 1 meat a second.",
                 "+90% growth, but after 3 s without a kill you lose 1 meat a second.",
                 "+120% growth, but after 3 s without a kill you lose 1 meat a second." } },
    barracuda_fang = { tags = { "BITE", "FRENZY" }, name = "Barracuda Fang",
        text = { "A dash that bites 3 fish gives the dash back.", "A dash that bites 2 fish gives the dash back.",
                 "A dash that bites a fish gives the dash back." } },
    bitter_bile = { rarity = "rare", tags = { "ACID" }, name = "Bitter Bile",
        text = { "+20% damage.", "+35% damage.", "+50% damage." } },
    still_water = { tags = { "INK", "ACID" }, name = "Still Water",
        text = { "Hold still for 1 s: +20% damage and 20% faster tempo until you move.",
                 "Hold still for 1 s: +35% damage and 30% faster tempo until you move.",
                 "Hold still for 1 s: +50% damage and 40% faster tempo until you move." } },
    lamprey_mouth = { tags = { "MEAT", "VENOM" }, name = "Lamprey Mouth", needs = "venom",
        text = { "Poisoned fish drop 1 more meat.", "Poisoned fish drop 2 more meat.",
                 "Poisoned fish drop 3 more meat." } },
    red_tide_vial = { tags = { "VENOM", "FRENZY" }, name = "Red Tide Vial", needs = "venom", partner = "venom_glands",
        text = { "A poisoned fish that dies poisons the fish around it.",
                 "A poisoned fish that dies poisons the fish in a wider ring around it.",
                 "A poisoned fish that dies poisons the fish in a wide ring around it." } },
    serrated_tooth = { tags = { "BITE", "VENOM" }, name = "Serrated Tooth", needs = "burst", partner = "razor_fins",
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
    seeker_barbs = { tags = { "ACID", "LIGHT" }, name = "Seeker Barbs", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "Your harpoon homes harder on the nearest fish.",
            "Your harpoon homes sharply on the nearest fish.",
            "Your harpoon hunts the nearest fish, turning hard." } },
        text = { "Globs curve gently toward the nearest fish.", "Globs curve toward the nearest fish.",
                 "Globs hunt the nearest fish, turning hard." } },
    brood_sacs = { rarity = "rare", tags = { "SPORE", "MEAT" }, name = "Brood Sacs", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "A harpoon kill splits off 2 small globs.",
            "A harpoon kill splits off 3 small globs.",
            "A harpoon kill splits off 4 small globs." } },
        text = { "A glob that kills splits into 2 small globs.", "A glob that kills splits into 3 small globs.",
                 "A glob that kills splits into 4 small globs." } },
    rebound = { tags = { "ACID", "INK" }, name = "Rebound", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "Your harpoon bounces once off the walls and the top.",
            "Your harpoon bounces twice off the walls and the top.",
            "Your harpoon bounces three times off the walls and the top." } },
        text = { "Globs bounce once off the walls and the top.", "Globs bounce twice off the walls and the top.",
                 "Globs bounce three times off the walls and the top." } },
    arc_nerve = { rarity = "rare", tags = { "FRENZY", "LIGHT" }, name = "Arc Nerve", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "A harpoon hit arcs to a fish nearby for half damage.",
            "A harpoon hit arcs on through 2 fish nearby for half damage.",
            "A harpoon hit arcs on through 3 fish nearby for half damage." } },
        text = { "A glob's hit arcs to a fish nearby for half damage.",
                 "A glob's hit arcs on through 2 fish nearby for half damage.",
                 "A glob's hit arcs on through 3 fish nearby for half damage." } },
    caustic_burst = { rarity = "rare", tags = { "SPORE", "ACID" }, name = "Caustic Burst", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "Your harpoon bursts on a hit, splashing fish nearby for 60%.",
            "Your harpoon bursts on a hit, splashing fish nearby for 80%.",
            "Your harpoon bursts wide on a hit, splashing fish nearby for full damage." } },
        text = { "Globs burst on a hit, splashing fish nearby for 60%.",
                 "Globs burst on a hit, splashing fish nearby for 80%.",
                 "Globs burst wide on a hit, splashing fish nearby for full damage." } },
    ghostwater = { tags = { "INK" }, name = "Ghostwater", needs = "glob", orNeeds = "harpoon",
        alt = { harpoon_eel = { "Your harpoon erases the enemy shots it crosses.",
            "Your harpoon erases the enemy shots it passes near.",
            "Your harpoon erases the enemy shots it passes near, and the shots turn to meat." } },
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
    thrashing_jaw = { rarity = "rare", tags = { "FRENZY", "BITE" }, needs = "jaw", name = "Thrashing Jaw",
        text = { "The Jaw strikes twice.", "The Jaw strikes twice, the second time wider.",
                 "The Jaw strikes three times." } },
    cold_light = { rarity = "rare", tags = { "LIGHT", "INK" }, needs = "jaw", name = "Cold Light",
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
                 "Replaces your spit: a huge ring, pulsing faster still." } },
    roe_mortar = { rarity = "epic", tags = { "SPORE", "MEAT" }, name = "Roe Mortar", needs = "glob", shot = true,
        text = { "Replaces your spit: lob a roe sac at the thickest school; it bursts for heavy damage.",
                 "Replaces your spit: a roe sac with a wider burst.",
                 "Replaces your spit: two roe sacs at a time, wide bursts." } },
    tongue_lash = { rarity = "epic", tags = { "BITE" }, name = "Tongue Lash", needs = "glob", shot = true,
        text = { "Replaces your spit: your tongue sweeps across in a wide arc, hitting every fish it crosses.",
                 "Replaces your spit: a longer, faster sweep.",
                 "Replaces your spit: a very long, very fast sweep." } },

    -- Phase 5: more sources of damage (arsenal.lua).
    stinging_cells = { tags = { "VENOM", "BITE" }, name = "Stinging Cells",
        text = { "Fish within 50 px of you burn for 1 damage a second.",
                 "Fish within 60 px of you burn for 1.5 damage a second.",
                 "Fish within 70 px of you burn for 2 damage a second." } },
    electric_organ = { rarity = "rare", tags = { "LIGHT", "FRENZY" }, name = "Electric Organ",
        text = { "Every 2 s, a shock hits the 3 nearest fish within 220 px.",
                 "Every 2 s, a shock hits the 4 nearest fish within 220 px.",
                 "Every 1.6 s, a shock hits the 5 nearest fish within 220 px." } },
    flare_gland = { rarity = "rare", tags = { "LIGHT" }, name = "Flare Gland",
        text = { "Every 6 s, a flash burns every fish in the water for 1 damage.",
                 "Every 6 s, a flash burns every fish in the water for 1.5 damage.",
                 "Every 5 s, a flash burns every fish in the water for 2 damage." } },
    scalding_wake = { tags = { "ACID", "INK" }, name = "Scalding Wake",
        text = { "You leave acid where you swim; it burns fish for a moment.",
                 "Your acid wake burns for longer.",
                 "Your acid wake burns longer and hotter." } },
    leech_tendrils = { rarity = "rare", tags = { "MEAT", "BITE" }, name = "Leech Tendrils",
        text = { "A tendril lashes the nearest fish within 150 px.",
                 "A tendril lashes the nearest fish within 150 px, faster.",
                 "Two tendrils lash the nearest fish within 150 px." } },
    spined_hide = { tags = { "CHITIN", "BITE" }, name = "Spined Hide", partner = "plated_hide",
        text = { "When your chitin cracks, 8 spines fly out.",
                 "When your chitin cracks, 12 spines fly out.",
                 "When your chitin cracks, 16 spines fly out." } },
    bone_shards = { tags = { "CHITIN", "SPORE" }, name = "Bone Shards",
        text = { "2 bone shards circle close, cutting fish and blocking shots.",
                 "3 bone shards circle close, cutting fish and blocking shots.",
                 "4 bone shards circle close, cutting fish and blocking shots." } },
    jellyfish_halo = { rarity = "rare", tags = { "VENOM", "LIGHT" }, name = "Jellyfish Halo",
        text = { "A small jelly circles wide, poisoning what it touches.",
                 "Two small jellies circle wide, poisoning what they touch.",
                 "Three small jellies circle wide, poisoning what they touch." } },
    anemone = { rarity = "rare", tags = { "SPORE", "VENOM" }, name = "Anemone Seed",
        text = { "Every 12 s you plant an anemone that stings the fish around it for 8 s.",
                 "Every 12 s you plant an anemone that stings the fish around it for 10 s.",
                 "Every 12 s you plant an anemone that stings harder, for 12 s." } },
    hatchlings = { tags = { "MEAT", "BITE" }, name = "Hatchlings",
        text = { "Each wave, 2 hatchlings hatch and hunt the nearest fish.",
                 "Each wave, 3 hatchlings hatch and hunt the nearest fish.",
                 "Each wave, 4 hatchlings hatch and hunt the nearest fish." } },
    pack_hunter = { rarity = "epic", tags = { "BITE", "FRENZY" }, name = "Pack Hunter",
        text = { "A shadow of you lunges at a fish every 3 s.",
                 "A shadow of you lunges at a fish every 2 s.",
                 "A shadow of you lunges at a fish every 1.5 s." } },
    cuttle_decoy = { tags = { "INK" }, name = "Cuttle Decoy",
        text = { "Each dash leaves an ink decoy that bursts a moment later, hurting and stunning fish.",
                 "Each dash leaves an ink decoy with a bigger burst.",
                 "Each dash leaves an ink decoy with a huge burst." } },
    detonating_roe = { tags = { "SPORE" }, name = "Detonating Roe",
        text = { "Kills have a 25% chance to leave roe that bursts.",
                 "Kills have a 35% chance to leave roe that bursts.",
                 "Kills have a 45% chance to leave roe that bursts." } },
    shrapnel_bones = { tags = { "BITE", "CHITIN" }, name = "Shrapnel Bones",
        text = { "Kills throw 3 bone splinters.",
                 "Kills throw 4 bone splinters.",
                 "Kills throw 5 bone splinters." } },
    carrion_lice = { rarity = "rare", tags = { "MEAT", "VENOM" }, name = "Carrion Lice",
        text = { "Kills release 2 lice that bite the nearest fish.",
                 "Kills release 3 lice that bite the nearest fish.",
                 "Kills release 4 lice that bite the nearest fish." } },
    death_bloom = { rarity = "epic", tags = { "SPORE", "VENOM" }, name = "Death Bloom",
        text = { "Elites and big fish burst when they die, hurting the fish around them.",
                 "Elites and big fish burst wider when they die.",
                 "Elites and big fish burst wide and poison the fish around them." } },
    rending_teeth = { tags = { "BITE" }, name = "Rending Teeth",
        text = { "Your hits make fish bleed; bleeding stacks three deep.",
                 "Your hits make fish bleed harder; it stacks three deep.",
                 "Your hits make fish bleed much harder; it stacks three deep." } },
    -- These two pay off only against a status, so they wait until the run
    -- can cause it (needs; Traits.VENOM_SOURCES, Traits.FREEZE_SOURCES).
    corrosive_bile = { rarity = "rare", tags = { "ACID", "VENOM" }, name = "Corrosive Bile", needs = "venom",
        text = { "Poisoned fish take 20% more damage.",
                 "Poisoned fish take 35% more damage.",
                 "Poisoned fish take 50% more damage." } },
    shock_reflex = { tags = { "LIGHT", "INK" }, name = "Shock Reflex", needs = "freeze",
        text = { "Frozen, stunned or paralysed fish take 20% more damage.",
                 "Frozen, stunned or paralysed fish take 35% more damage.",
                 "Frozen, stunned or paralysed fish take 50% more damage." } },
    predators_eye = { tags = { "LIGHT", "ACID" }, name = "Predator's Eye",
        text = { "Hits have a 10% chance to deal triple damage.",
                 "Hits have a 15% chance to deal triple damage.",
                 "Hits have a 20% chance to deal triple damage." } },
    wounded_prey = { tags = { "BITE" }, name = "Wounded Prey",
        text = { "Fish below 3/4 health take 20% more damage.",
                 "Fish below 3/4 health take 35% more damage.",
                 "Fish below 3/4 health take 50% more damage." } },
    ambush = { tags = { "INK", "BITE" }, name = "Ambush",
        text = { "Your first hit on each fish deals 20% more damage.",
                 "Your first hit on each fish deals 35% more damage.",
                 "Your first hit on each fish deals 50% more damage." } },
    giants_bane = { rarity = "rare", tags = { "BITE" }, name = "Giant's Bane",
        text = { "Elites, big fish and bosses take 20% more damage.",
                 "Elites, big fish and bosses take 35% more damage.",
                 "Elites, big fish and bosses take 50% more damage." } },
    close_quarters = { tags = { "BITE", "ACID" }, name = "Close Quarters",
        text = { "Fish within 150 px of you take 20% more damage.",
                 "Fish within 150 px of you take 35% more damage.",
                 "Fish within 150 px of you take 50% more damage." } },
    bloodlust = { tags = { "FRENZY" }, name = "Bloodlust",
        text = { "+2% damage for each kill in your chain, up to +20%.",
                 "+2.5% damage for each kill in your chain, up to +35%.",
                 "+3% damage for each kill in your chain, up to +50%." } },
    momentum = { tags = { "INK", "FRENZY" }, name = "Momentum",
        text = { "+20% damage while you swim.",
                 "+35% damage while you swim.",
                 "+50% damage while you swim." } },
    last_stand = { rarity = "rare", tags = { "CHITIN", "FRENZY" }, name = "Last Stand",
        text = { "With no chitin left: +20% damage and 20% faster tempo.",
                 "With no chitin left: +35% damage and 30% faster tempo.",
                 "With no chitin left: +50% damage and 40% faster tempo." } },
    fat_reserves = { tags = { "MEAT" }, name = "Fat Reserves",
        text = { "+1% damage for every level you have grown.",
                 "+1.75% damage for every level you have grown.",
                 "+2.5% damage for every level you have grown." } },
    ink_mines = { rarity = "rare", tags = { "INK", "SPORE" }, name = "Ink Mines",
        text = { "Each dash leaves a mine that bursts when a fish comes near.",
                 "Each dash leaves a mine at both ends.",
                 "Each dash leaves two big mines." } },
    quill_trail = { tags = { "SPORE", "BITE" }, name = "Quill Trail",
        text = { "Each dash drops 4 quills along its path for 2 s.",
                 "Each dash drops 6 quills along its path for 2 s.",
                 "Each dash drops 8 quills along its path for 2 s." } },
    slipstream = { tags = { "INK", "BITE" }, name = "Slipstream",
        text = { "For 2 s after a dash, your next 3 attacks deal 20% more and pierce a fish.",
                 "For 2 s after a dash, your next 4 attacks deal 35% more and pierce a fish.",
                 "For 2 s after a dash, your next 5 attacks deal 50% more and pierce a fish." } },
    jaw_volley = { rarity = "rare", tags = { "ACID", "FRENZY" }, needs = "jaw", name = "Jaw Volley",
        text = { "Each Jaw also bursts 12 globs in a ring.",
                 "Each Jaw also bursts 18 globs in a ring.",
                 "Each Jaw also bursts 24 globs in a ring." } },
    bone_crusher = { rarity = "rare", tags = { "BITE", "CHITIN" }, needs = "jaw", name = "Bone Crusher",
        text = { "Where the Jaw strikes, crushed bone hangs in the water for 2 s, cutting fish.",
                 "Where the Jaw strikes, crushed bone hangs in the water for 3 s, cutting fish.",
                 "Where the Jaw strikes, crushed bone hangs in the water for 4 s, cutting fish." } },
    leviathans_call = { rarity = "epic", tags = { "BITE", "LIGHT" }, name = "Leviathan's Call",
        text = { "Every 20 s, a huge jaw rises from below and bites the column above you.",
                 "Every 16 s, a huge jaw rises from below and bites the column above you.",
                 "Every 12 s, a huge jaw rises from below and bites the column above you." } },
    maelstrom = { rarity = "epic", tags = { "INK", "FRENZY" }, name = "Maelstrom",
        text = { "Every 10 s, a whirlpool at the thickest school pulls fish in and grinds them for 3 s.",
                 "Every 9 s, a whirlpool at the thickest school pulls fish in and grinds them for 4 s.",
                 "Every 8 s, a whirlpool at the thickest school pulls fish in and grinds them for 5 s." } },
    hydrothermal_vent = { rarity = "epic", tags = { "ACID", "SPORE" }, name = "Hydrothermal Vent",
        text = { "Every 8 s, a vent erupts under the nearest fish, burning a column.",
                 "Every 6 s, a vent erupts under the nearest fish, burning a column.",
                 "Every 5 s, a vent erupts under the nearest fish, burning a column." } },
    reef_heart = { rarity = "rare", tags = { "CHITIN", "LIGHT" }, name = "Reef Heart",
        text = { "Every 15 s, a pulse hurts every fish within 160 px and wipes the shots there.",
                 "Every 12 s, a pulse hurts every fish within 160 px and wipes the shots there.",
                 "Every 10 s, a pulse hurts every fish within 160 px and wipes the shots there." } },
    predator_scent = { tags = { "MEAT", "FRENZY" }, name = "Blood Scent",
        text = { "In a chain of 5 or more, a kill hurts the fish beside it.",
                 "In a chain of 4 or more, a kill hurts the fish beside it.",
                 "In a chain of 3 or more, a kill hurts the fish beside it harder." } },
    siphon = { rarity = "rare", tags = { "MEAT", "LIGHT" }, name = "Siphon",
        text = { "Every 25 kills regrows a layer of chitin.",
                 "Every 20 kills regrows a layer of chitin.",
                 "Every 15 kills regrows a layer of chitin." } },
    twin_jaw = { rarity = "rare", tags = { "BITE" }, needs = "jawlaunch", name = "Second Bite",
        text = { "The Jaw strikes 25% wider.",
                 "The Jaw strikes 40% wider.",
                 "The Jaw strikes 55% wider." } },
    vampire_squid = { rarity = "epic", tags = { "INK", "VENOM" }, name = "Vampire Squid",
        text = { "Every 12 s, a cloak of ink: 2 s untouchable, poisoning every fish within 120 px.",
                 "Every 10 s, a cloak of ink: 2 s untouchable, poisoning every fish within 120 px.",
                 "Every 8 s, a cloak of ink: 3 s untouchable, poisoning every fish within 120 px." } },

    -- The Harpoon Eel's own items (harpoon.lua; the user, 2026-11-29): only a
    -- creature that throws a harpoon is offered them.
    reel_line = { tags = { "BITE", "INK" }, name = "Reel Line", needs = "harpoon",
        text = { "Your harpoon reels back to you, hitting fish again on the way for half damage.",
                 "Your harpoon reels back to you, hitting fish again on the way for 75% damage.",
                 "Your harpoon reels back to you, hitting fish again on the way for full damage." } },
    twin_barbs = { rarity = "rare", tags = { "BITE", "FRENZY" }, name = "Twin Barbs", needs = "harpoon",
        text = { "Throw 2 harpoons in a narrow fan.",
                 "Throw 3 harpoons in a fan.",
                 "Throw 3 harpoons in a fan, each running through 1 more fish." } },
    pinning_barb = { tags = { "INK", "BITE" }, name = "Pinning Barb", needs = "harpoon",
        text = { "Fish your harpoon hits are pinned in place for 0.6 s.",
                 "Fish your harpoon hits are pinned in place for 1 s.",
                 "Fish your harpoon hits are pinned in place for 1.4 s." } },
    blood_line = { rarity = "rare", tags = { "FRENZY", "MEAT" }, name = "Blood Line", needs = "harpoon",
        text = { "A harpoon that kills 3 fish gives the dash back.",
                 "A harpoon that kills 2 fish gives the dash back.",
                 "A harpoon that kills a fish gives the dash back." } },

    -- The lures' own items (needs = "orbit": the Anglerfish, or Lantern Bulb).
    glow_swarm = { tags = { "LIGHT", "SPORE" }, name = "Glow Swarm", needs = "orbit",
        text = { "One more lure in the ring.", "Two more lures in the ring.", "Three more lures in the ring." } },
    venom_bulb = { tags = { "VENOM", "LIGHT" }, name = "Venom Bulb", needs = "orbit",
        text = { "Your lures poison what they bite for 2 s.", "Your lures poison what they bite for 3 s.",
                 "Your lures poison what they bite for 4 s." } },
    king_esca = { rarity = "epic", tags = { "LIGHT", "BITE" }, name = "Kingly Esca", needs = "orbit",
        text = { "One lure grows into a great orb: twice the size, biting 3 times as hard.",
                 "One lure grows into a great orb: twice the size, biting 4 times as hard.",
                 "One lure grows into a great orb: twice the size, biting 5 times as hard." } },
    gravity_well = { rarity = "rare", tags = { "LIGHT", "INK" }, name = "Gravity Well", needs = "orbit",
        text = { "Your lures draw loose fish in, gently.", "Your lures draw loose fish in from farther.",
                 "Your lures draw loose fish in hard, from farther still." } },
    warding_lights = { tags = { "LIGHT", "CHITIN" }, name = "Warding Lights", needs = "orbit",
        text = { "Your lures swallow the enemy shots they touch.",
                 "Your lures swallow enemy shots, catching them 30% wider.",
                 "Your lures swallow enemy shots, catching them 60% wider." } },
    storm_lure = { rarity = "rare", tags = { "LIGHT", "FRENZY" }, name = "Storm Lure", needs = "orbit",
        text = { "One lure crackles: every 1.2 s it arcs to the 3 nearest fish for double a lure's bite.",
                 "One lure crackles: every 1 s it arcs to the 3 nearest fish for double a lure's bite.",
                 "One lure crackles: every 0.8 s it arcs to the 3 nearest fish for double a lure's bite." } },

    -- Keystones (Phase 6; keystones.lua). Each changes one rule of the game.
    -- Only in a boss's spoils, at most one a run (pool.lua), each opened by a
    -- milestone (milestones.lua).
    undertow = { rarity = "keystone", keystone = true, tags = { "INK", "LIGHT" }, name = "Undertow",
        text = { "Enemy shots that come within 70 px turn back as your own, one every 0.6 s.",
                 "Enemy shots that come within 85 px turn back as your own, one every 0.45 s.",
                 "Enemy shots that come within 100 px turn back as your own, one every 0.3 s." } },
    living_jaw = { rarity = "keystone", keystone = true, tags = { "BITE", "FRENZY" }, needs = "jaw", name = "Living Jaw",
        text = { "Every 12 s the Jaw strikes the thickest school on its own, without a charge.",
                 "Every 9 s the Jaw strikes the thickest school on its own, without a charge.",
                 "Every 6 s the Jaw strikes the thickest school on its own, without a charge." } },
    thrall = { rarity = "keystone", keystone = true, tags = { "VENOM", "MEAT" }, name = "Thrall",
        text = { "Kills have a 10% chance to rise as your ally and hunt for 8 s.",
                 "Kills have a 15% chance to rise as your ally and hunt for 8 s.",
                 "Kills have a 20% chance to rise as your ally and hunt for 8 s." } },
    meat_shield = { rarity = "keystone", keystone = true, tags = { "MEAT", "CHITIN" }, name = "Meat Shield",
        text = { "A hit eats 40 meat of growth instead of cracking your chitin, if you have it.",
                 "A hit eats 30 meat of growth instead of cracking your chitin, if you have it.",
                 "A hit eats 20 meat of growth instead of cracking your chitin, if you have it." } },
}

-- Card variants (the user's playtest notes, 2026-11-29): an offered card can
-- come shiny, foil, holographic or negative (Pool.rollVariant). Every variant
-- makes its item VARIANT_POWER times stronger (its stat bonuses and its
-- damage; Items.power); foil also adds FOIL_DAMAGE to all damage while held,
-- holographic HOLO_GROWTH to growth, and a negative card is free: taking it
-- does not spend the pick (game.lua draftPick).
-- Each variant's job (the item overhaul 4.9; the owner, "Yes, all three"):
-- a Nacre (foil) card arrives a tier up (tierUp), an Iridescent (holo) one
-- counts twice toward its family's rank (families.lua), an Abyssal
-- (negative) one grows an extra slot in its body part (body.lua). Each is
-- VARIANT_POWER stronger besides. The names are deep-sea ones (the owner,
-- 2026-11-30: "rename and change the presentation of these to something
-- deep sea themed while modifying the filters associated with each one");
-- the keys stay, for saves and badges.
Items.VARIANTS = {
    shiny = { name = "GLOWING", rank = 1 },
    foil = { name = "NACRE", rank = 2, tierUp = 1 },
    holo = { name = "IRIDESCENT", rank = 3, doubleRank = true },
    negative = { name = "ABYSSAL", rank = 4, noSlot = true },
}
Items.VARIANT_ORDER = { "shiny", "foil", "holo", "negative" }
Items.VARIANT_POWER = 1.25

-- How much stronger a held item is (its variant): 1, or VARIANT_POWER.
function Items.power(state, id)
    local v = state and state.variants and state.variants[id]
    return v and Items.VARIANT_POWER or 1
end

-- Scale a stat modifier by power p: an add by p (not a downside, such as
-- Hollow Bones' lost layer), a mul's change from 1 by p. Counts stay whole
-- (a layer, a dash, a lure): they are not scaled.
Items.WHOLE_STATS = { shieldMax = true, dashCharges = true, lureCount = true, bombMax = true,
    harpoonPierce = true, globPierce = true, shellMax = true }
function Items.scaleMod(m, p)
    if not p or p == 1 or Items.WHOLE_STATS[m.stat] then return m end
    if m.add and m.add > 0 then return { stat = m.stat, add = m.add * p } end
    if m.mul then return { stat = m.stat, mul = 1 + (m.mul - 1) * p } end
    return m
end

-- Stat modifiers for Stats.derive, by tier. power: { [id] = multiplier }
-- (the variants), or nil.
function Items.modifiers(items, power)
    local mods = {}
    if not items then return mods end
    local cur
    local function add(stat, v) mods[#mods + 1] = Items.scaleMod({ stat = stat, add = v }, power and power[cur]) end
    local function mul(stat, v) mods[#mods + 1] = Items.scaleMod({ stat = stat, mul = v }, power and power[cur]) end
    local function tier(id) cur = id; return Items.tier(items, id) end
    local n = tier("molt_husk");      if n > 0 then add("shieldMax", n) end
    n = tier("glow_swarm");           if n > 0 then add("lureCount", n) end
    n = tier("second_stomach")
    if n > 0 then
        add("dashCharges", (n >= 3) and 2 or 1)
        if n >= 2 then mul("dashCooldown", 0.8) end
    end
    n = tier("blood_frenzy");         if n > 0 then add("chainWindow", ({ 0.8, 1.4, 2 })[n]) end
    n = tier("gorge")
    if n > 0 then
        add("meatMult", ({ 0.5, 0.75, 1 })[n])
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
        add("damageBonus", ({ 0.2, 0.35, 0.5 })[n])       -- general: adds (the damage law)
        mul("lureDamage", m)
    end
    n = tier("burst_bladder");        if n > 0 then mul("burstRadius", Items.BURST_REACH[n]) end
    n = tier("twin_jaw");             if n > 0 then mul("jawRadius", ({ 1.25, 1.4, 1.55 })[n]) end
    return mods
end

return Items
