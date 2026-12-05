-- Reef Reaper -- the card set (the UI and item overhaul, phase D). Pure data.
--
-- 106 part cards: 12 for each of the eight open parts and 10 keystones in
-- the Crest, drafted from the engine and reviewed by the owner, part by part
-- (2026-11-30: research/card-set.md, local, with their answers). Generated
-- once from that draft by research/card-set-to-lua.py, with the owner's
-- answers applied ("paralyse" everywhere; inked fish can't aim at you, since 2026-12-01 they fire on their own school; damage
-- in 10% steps, per-stack ramps 10% a stack); kept by hand from here on.
--
-- A card: name; part (body.lua); family and, for a bridge, its second;
-- rarity (common, rare, epic, keystone); creatures (nil: all six; else the
-- ids it is for); requires (brood, paralyse, corrode, poison: a card that
-- needs another source to work); text[1..3], one a tier; alt[creature]
-- [1..3], a creature's own text; art, an old card whose icon and picture
-- it borrows until its own are drawn. A card that returns under an old name
-- keeps its old id (its art and saves follow it).

local Cards = {}

-- Whether id is a card. (Phase D switched the parts to the new set one by
-- one; at D11 the old cards and the switches went.)
function Cards.live(id) return Cards.DEFS[id] ~= nil end

-- Whether the run's creature can use card id (its creatures list).
function Cards.forCreature(id, creature)
    local d = Cards.DEFS[id]
    if not (d and d.creatures) then return true end
    for _, c in ipairs(d.creatures) do if c == creature then return true end end
    return false
end

Cards.ORDER = {
    "venom_glands", "caustic_spit", "numbing_spit", "mindrot", "sepia_spit", "rending_teeth",
    "nacre_throat", "thrashing_jaw", "cold_light", "bone_crusher", "jaw_volley", "gastric_jaw",
    "pierce", "acid_jet", "arc_nerve", "shock_coil", "spread", "sporing_glow",
    "ghostwater", "tidal_glow", "rebound", "spine_burst", "reel_line", "nettle_burst",
    "barbed_fins", "acid_wake", "glow_decoy", "charged_fins", "spore_puff", "roe_drop",
    "ink_gland", "slip_skin", "razor_fins", "barracuda_fang", "pearl_gullet", "quill_trail",
    "stinging_cells", "jellyfish_halo", "remora", "acid_bubbles", "lantern_bulb", "bait_ball",
    "pilot_fish", "bone_shards", "ink_veil", "shadow_twin", "leech_tendrils", "pack_hunter",
    "stonefish_gaze", "fever_sight", "giants_bane", "shock_reflex", "predators_eye", "brood_eye",
    "ambush", "slipstream", "wounded_prey", "heart_of_the_eaten", "nautilus_eye", "still_water",
    "red_tide_vial", "death_bloom", "acid_bloat", "storm_gut", "rupture_cysts", "carrion_lice",
    "ink_gut", "ink_bladder", "predator_scent", "feeding_frenzy", "shrapnel_bones", "leech_barb",
    "toxic_hide", "fevered_hide", "caustic_hide", "static_hide", "brood_hide", "husk_pod",
    "evasive", "cuttle_ghost", "last_stand", "blood_oath", "spined_hide", "nacre_bulwark",
    "anemone", "vampire_squid", "hydrothermal_vent", "acid_rain", "flare_gland", "leviathans_call",
    "hatchlings", "spore_storm", "maelstrom", "pounding_heart", "reef_heart", "coral_heart",
    "pestilence", "skewer", "stilling_light", "thrall", "undertow", "living_jaw",
    "endless_hunger", "meat_shield", "thornback", "twin_cannons",
}

Cards.DEFS = {
    venom_glands = {
        name = "Venom Glands", part = "MAW", family = "VENOM", rarity = "common",
        text = {
            "Your attack's hits poison fish: 1 stack each.",
            "Your attack's hits poison fish: 1 stack each, lasting 6 s instead of 4.",
            "Hits poison: 1 stack, lasting 6 s. A fish reaching 8 stacks spills 2 onto fish within 60 px.",
        },
        alt = {
            glass_medusa = {
                "Your stings add 2 poison stacks instead of 1.",
                "Your stings add 2 poison stacks, lasting 6 s instead of 4.",
                "Stings add 2 stacks, lasting 6 s. A fish reaching 8 stacks spills 2 onto fish within 60 px.",
            },
        },
    },
    caustic_spit = {
        name = "Caustic Spit", part = "MAW", family = "ACID", rarity = "common",
        text = {
            "Your attack's hits corrode fish: each stack, up to 5, makes them take 10% more for 4 s.",
            "Your attack's hits corrode fish: each stack, up to 5, makes them take 10% more for 6 s.",
            "Hits corrode, 10% a stack, for 6 s. Hits on a fish at 5 stacks splash half within 50 px.",
        },
    },
    numbing_spit = {
        name = "Numbing Spit", part = "MAW", family = "LIGHT", rarity = "common",
        text = {
            "Your attack's hits have a 10% chance to paralyse a fish for 1 s.",
            "Your attack's hits have a 15% chance to paralyse a fish for 1 s.",
            "Hits: 15% chance to paralyse for 1 s. Hits on paralysed fish arc to the nearest fish for half.",
        },
    },
    mindrot = {
        name = "Mindrot", part = "MAW", family = "SPORE", rarity = "rare",
        -- (A chance on any hit, the owner's pick, 2026-12-02: "every 4th hit on
        -- the same fish" rarely came, the fish dead first.)
        text = {
            "15% of your hits turn the fish on its school until it kills one.",
            "20% of your hits turn the fish on its school until it kills one.",
            "20% of your hits turn the fish on its school. A turned fish that dies bursts into 2 spores.",
        },
        alt = {
            glass_medusa = {
                "15% of your stings also turn the fish (with your own 15%).",
                "20% of your stings also turn the fish, and a turned fish hunts until it kills 2.",
                "20% of stings also turn fish, hunting until they kill 2; a turned fish that dies bursts into 2 spores.",
            },
        },
    },
    sepia_spit = {
        name = "Sepia Spit", part = "MAW", family = "INK", rarity = "common",
        text = {
            "Your attack's hits ink fish: they fire on their own school for 1.5 s.",
            "Your attack's hits ink fish: they fire on their own school for 2.5 s.",
            "Hits ink fish for 2.5 s. A fish you ink, by any ink, fires at once on its own school.",
        },
    },
    rending_teeth = {
        name = "Rending Teeth", part = "MAW", family = "BLOOD", rarity = "common",
        text = {
            "Your attack's hits make fish bleed, stacking to 3. A bleeding fish counts as wounded.",
            "Your attack's hits make fish bleed 50% harder, stacking to 3. Bleeding fish count as wounded.",
            "Hits bleed fish 50% harder, stacking to 3. A bleeding fish that dies adds 2 to your chain.",
        },
    },
    nacre_throat = {
        creatures = { "spitfin", "harpoon_eel", "glass_medusa", "deepshell", "anglerfish" },
        name = "Nacre Throat", part = "MAW", family = "SHELL", rarity = "epic",
        text = {
            "Your globs swallow the enemy shots they touch. Every 3 swallowed load a shell.",
            "Your globs swallow the enemy shots they touch. Every 2 swallowed load a shell.",
            "Globs swallow shots; every 2 load a shell. Your shells swallow every shot in their path.",
        },
        alt = {
            deepshell = {
                "Your globs swallow the shots they touch too, and your shells hit 20% harder.",
                "Your globs swallow the shots they touch too, and your shells hit 40% harder.",
                "Globs swallow shots; shells hit 40% harder and swallow every shot in their path.",
            },
            harpoon_eel = {
                "Your bite swallows the shots in its cone. Every 3 swallowed prime a gorging dash.",
                "Your bite swallows the shots in its cone. Every 2 swallowed prime a gorging dash.",
                "Your bite swallows shots; every 2 prime a gorge. Shots a gorging bite wipes count too.",
            },
            anglerfish = {
                "Each pulse swallows 1 enemy shot in your glow. Every 3 swallowed make the next pulse twice as wide.",
                "Each pulse swallows 1 shot in your glow. Every 2 make the next pulse twice as wide.",
                "Pulses swallow 1 shot; every 2 widen the next pulse. A wide pulse swallows every shot inside it.",
            },
        },
    },
    thrashing_jaw = {
        name = "Thrashing Jaw", part = "MAW", family = "BLOOD", rarity = "epic",
        creatures = { "moray", "harpoon_eel" },
        text = {
            "The Jaw strikes twice, 0.3 s apart.",
            "The Jaw strikes twice, the second strike 30% wider.",
            "The Jaw strikes three times. Fish its strikes kill add 2 each to your chain.",
        },
        alt = {
            harpoon_eel = {
                -- (II's echo was 30% wider until a gorge's width cap; it echoes
                -- twice since, the owner's pick, 2026-12-05: traits.lua THRASH_GORGE.)
                "A gorging bite bites again 0.3 s later.",
                "A gorging bite bites three times, 0.3 s apart.",
                "A gorging bite bites three times. Fish it kills add 2 each to your chain.",
            },
        },
    },
    cold_light = {
        name = "Cold Light", part = "MAW", family = "LIGHT", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
        text = {
            "Each Jaw flashes: every fish in the water is paralysed for 1 s.",
            "Each Jaw flashes: every fish in the water is paralysed for 1.5 s.",
            "Each Jaw flashes, paralysing every fish 1.5 s, and arcs from its strike to the 4 nearest fish.",
        },
        alt = {
            harpoon_eel = {
                "Priming a gorge flashes: every fish in the water is paralysed for 1 s.",
                "Priming a gorge flashes: every fish in the water is paralysed for 1.5 s.",
                "Priming a gorge paralyses every fish 1.5 s; the gorging bite arcs to the 4 nearest fish.",
            },
        },
    },
    bone_crusher = {
        name = "Bone Crusher", part = "MAW", family = "SHELL", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
        text = {
            "Where the Jaw strikes, crushed bone hangs in the water for 2 s, cutting fish.",
            "Where the Jaw strikes, crushed bone hangs in the water for 3 s, cutting fish.",
            "Crushed bone hangs where the Jaw strikes for 3 s, cutting fish and swallowing shots that drift in.",
        },
        alt = {
            harpoon_eel = {
                "Where a gorging bite lands, crushed bone hangs for 2 s, cutting fish.",
                "Where a gorging bite lands, crushed bone hangs for 3 s, cutting fish.",
                "Crushed bone hangs where a gorge lands for 3 s, cutting fish and swallowing shots that drift in.",
            },
        },
    },
    jaw_volley = {
        name = "Jaw Volley", part = "MAW", family = "SPORE", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
        text = {
            "Each Jaw strike bursts into 6 spores that hunt fish.",
            "Each Jaw strike bursts into 9 spores that hunt fish.",
            "Each Jaw strike bursts into 9 spores. A spore's kill hatches one more spore.",
        },
        alt = {
            harpoon_eel = {
                "Each gorging bite throws 6 spores that hunt fish.",
                "Each gorging bite throws 9 spores that hunt fish.",
                "Each gorging bite throws 9 spores. A spore's kill hatches one more spore.",
            },
        },
    },
    gastric_jaw = {
        name = "Gastric Jaw", part = "MAW", family = "ACID", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
        text = {
            "Fish around the Jaw's strike, out to twice its reach, corrode 3 stacks.",
            "Fish around the Jaw's strike, out to twice its reach, corrode 5 stacks.",
            "Fish out to twice the Jaw's reach corrode 5 stacks; the strike leaves an acid pool for 3 s.",
        },
        alt = {
            harpoon_eel = {
                "Fish around a gorging bite, out to twice its reach, corrode 3 stacks.",
                "Fish around a gorging bite, out to twice its reach, corrode 5 stacks.",
                "Fish out to twice a gorge's reach corrode 5 stacks; the bite leaves an acid pool for 3 s.",
            },
        },
    },
    pierce = {
        name = "Barbed Spines", part = "SPINE", family = "ACID", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Globs pass through 1 more fish.",
            "Globs pass through 2 more fish.",
            "Globs pass through every fish, corroding each one 1 stack.",
        },
        alt = {
            harpoon_eel = {
                "Your bite reaches 20% farther.",
                "Your bite reaches 40% farther.",
                "Your bite reaches 40% farther, corroding each fish it hits 1 stack.",
            },
        },
    },
    acid_jet = {
        name = "Acid Jet", part = "SPINE", family = "ACID", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell", "anglerfish" },
        text = {
            "Replaces your spit: an acid beam pours along your aim, burning every fish in its line.",
            "Replaces your spit: a longer acid beam, 30% hotter, burning every fish in its line.",
            "An acid beam, longer and 30% hotter, replaces your spit. It corrodes every fish it burns.",
        },
        alt = {
            anglerfish = {
                "Your glow pours into a beam ahead of you, three times as long, burning every fish in it.",
                "Your glow pours into a beam three times your reach, 30% hotter, burning every fish in it.",
                "A beam three times your reach, 30% hotter, replaces your glow. It corrodes every fish it burns.",
            },
        },
    },
    arc_nerve = {
        name = "Arc Nerve", part = "SPINE", family = "LIGHT", rarity = "rare",
        text = {
            "Your attack's hits arc to 1 fish nearby for half damage.",
            "Your attack's hits arc on through 2 fish nearby, for half damage.",
            "Hits arc through 2 fish nearby for half. The last fish an arc reaches is paralysed 0.5 s.",
        },
        alt = {
            anglerfish = {
                "Each pulse arcs from your glow's edge to the nearest fish outside it, for half.",
                "Each pulse arcs from your glow's edge to the 2 nearest fish outside it, for half.",
                "Pulses arc to the 2 nearest fish outside your glow, for half, paralysing the last 0.5 s.",
            },
        },
    },
    shock_coil = {
        name = "Shock Coil", part = "SPINE", family = "LIGHT", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell", "anglerfish" },
        text = {
            "Replaces your spit: an electric ring pulses out from you, hitting each fish it crosses.",
            "Replaces your spit: a wider, faster electric ring hits each fish it crosses.",
            "A wider, faster ring replaces your spit. 25% of its hits paralyse the fish 1 s.",
        },
        alt = {
            anglerfish = {
                "Each pulse rolls outward as a ring to twice your glow's reach, hitting each fish once.",
                "Each pulse rolls outward as a ring to 2.5 times your glow's reach, hitting each fish once.",
                "Pulses roll out as rings to 2.5 times your reach. 25% of their hits paralyse the fish 1 s.",
            },
        },
    },
    spread = {
        name = "Spore Sacs", part = "SPINE", family = "SPORE", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        -- (A new effect, the owner's pick, 2026-12-04: the Maws make the fan
        -- now, a glob a Maw card; cardfx.lua CardFx.sac.)
        text = {
            "Every 4th volley adds a spore sac that bursts on its first hit into 4 hunting spores.",
            "Every 4th volley adds a spore sac that bursts on its first hit into 6 hunting spores.",
            "Every 3rd volley adds a spore sac that bursts on its first hit into 6 hunting spores.",
        },
        alt = {
            harpoon_eel = {
                "Every 4th bite adds a spore sac that bursts on its first hit into 4 hunting spores.",
                "Every 4th bite adds a spore sac that bursts on its first hit into 6 hunting spores.",
                "Every 3rd bite adds a spore sac that bursts on its first hit into 6 hunting spores.",
            },
        },
    },
    sporing_glow = {
        name = "Sporing Glow", part = "SPINE", family = "SPORE", rarity = "common",
        creatures = { "anglerfish" },
        text = {
            "Each pulse throws a spore from your glow's edge to hunt the nearest fish.",
            "Each pulse throws 2 spores from your glow's edge to hunt the nearest fish.",
            "Each pulse throws 2 spores. A fish that dies inside your glow bursts into one more.",
        },
    },
    ghostwater = {
        name = "Ghostwater", part = "SPINE", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "harpoon_eel" },
        text = {
            "Globs take the enemy shots they cross: each becomes yours, flying at the nearest fish.",
            "Globs take the enemy shots they pass near: each becomes yours, flying at the nearest fish.",
            "Globs take the shots they pass near: each becomes yours and inks the fish it hits.",
        },
        alt = {
            harpoon_eel = {
                "Your bite erases the enemy shots in its cone.",
                "Your bite erases enemy shots out to 50% past its reach.",
                "Your bite erases shots out to 50% past its reach. Each inks the fish nearest it.",
            },
        },
    },
    tidal_glow = {
        name = "Tidal Glow", part = "SPINE", family = "INK", rarity = "common",
        creatures = { "anglerfish" },
        text = {
            "Each pulse shoves the fish in your glow 40 px outward.",
            "Each pulse shoves the fish in your glow 80 px outward.",
            "Each pulse shoves fish in your glow 80 px outward, inking them for 1.5 s.",
        },
    },
    rebound = {
        name = "Rebound", part = "SPINE", family = "SHELL", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Globs bounce once off the walls and the top.",
            "Globs bounce twice off the walls and the top.",
            "Globs bounce three times. A glob that has bounced swallows the next shot it touches.",
        },
        alt = {
            -- (Its dash at full worth: the Tiger's own share, half, is
            -- Cards.REFUND_LINES's, below, which these lines give way to.)
            harpoon_eel = {
                "A bite that hits nothing gives back 30% of a dash.",
                "A bite that hits nothing gives back 60% of a dash.",
                "A bite that hits nothing gives back 60% of a dash, and your next bite hits 30% harder.",
            },
        },
    },
    spine_burst = {
        name = "Spine Burst", part = "SPINE", family = "SHELL", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell" },
        text = {
            "Replaces your spit: every second, a cone of 12 spines, each piercing a fish.",
            "Replaces your spit: every second, a cone of 16 spines, each piercing a fish.",
            "A cone of 16 spines a second replaces your spit. Spines that miss stick 2 s, cutting fish.",
        },
    },
    reel_line = {
        name = "Reel Line", part = "SPINE", family = "BLOOD", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Globs turn back at the water's edge, hitting fish on their way home for half.",
            "Globs turn back at the water's edge, hitting fish on their way home for 80%.",
            "Globs turn back at the edge for full damage, dragging the first fish they hit toward you.",
        },
        alt = {
            harpoon_eel = {
                "Your bite drags the fish it hits 40 px toward you.",
                "Your bite drags the fish it hits 80 px toward you.",
                "Your bite drags the fish it hits 80 px toward you, paralysing them 0.5 s.",
            },
        },
    },
    nettle_burst = {
        name = "Nettle Burst", part = "SPINE", family = "VENOM", rarity = "common",
        text = {
            "Your attack bursts into nettles on a hit: fish within 40 px gain a poison stack.",
            "Your attack bursts into nettles on a hit: fish within 60 px gain a poison stack.",
            "Hits burst into nettles: fish within 60 px gain a stack. The nettles linger 1.5 s, stinging again.",
        },
        alt = {
            anglerfish = {
                "Fish leaving your glow carry nettles: a poison stack each second for 3 s.",
                "Fish leaving your glow carry nettles: a poison stack each second for 5 s.",
                "Fish leaving your glow gain a stack a second for 5 s. A nettled fish that dies passes them on.",
            },
        },
    },
    barbed_fins = {
        name = "Barbed Fins", part = "FINS", family = "VENOM", rarity = "common",
        text = {
            "Fish your dash bites gain 3 poison stacks.",
            "Fish your dash bites gain 5 poison stacks.",
            "Fish your dash bites gain 5 poison stacks, and their poison leaps to the 2 fish nearest them.",
        },
        alt = {
            harpoon_eel = {
                "Fish your dash bites gain 3 poison stacks.",
                "Fish your dash bites gain 5 poison stacks.",
                "Fish your dash bites gain 5 stacks, and their poison leaps to the 2 nearest.",
            },
        },
    },
    acid_wake = {
        name = "Acid Wake", part = "FINS", family = "ACID", rarity = "common",
        text = {
            "Your dash leaves acid along its path for 2 s; fish in it corrode 1 stack a second.",
            "Your dash leaves acid along its path for 3 s; fish in it corrode 1 stack a second.",
            "Your dash leaves acid for 3 s: fish in it corrode 1 stack and burn half damage a second.",
        },
    },
    glow_decoy = {
        name = "Glow Decoy", part = "FINS", family = "LIGHT", rarity = "rare",
        text = {
            "Each dash leaves a glowing decoy. Diving fish chase it; after 1 s it flashes, paralysing them 1 s.",
            "Each dash leaves a glowing decoy. Diving fish chase it; after 1 s it flashes, paralysing them 1.5 s.",
            "Each dash leaves a glowing decoy that draws divers and flashes twice, 1 s apart, paralysing 1.5 s.",
        },
    },
    charged_fins = {
        name = "Charged Fins", part = "FINS", family = "LIGHT", rarity = "rare",
        text = {
            "A dash made after 2 s without dashing ends in a flash, paralysing fish within 100 px for 1 s.",
            "A dash made after 2 s without dashing ends in a flash, paralysing fish within 140 px for 1 s.",
            "A rested dash (2 s since the last) flashes, paralysing fish within 140 px, and arcs to 3 beyond.",
        },
    },
    spore_puff = {
        name = "Spore Puff", part = "FINS", family = "SPORE", rarity = "common",
        text = {
            "Each dash sheds 3 spores that hunt the nearest fish.",
            "Each dash sheds 5 spores that hunt the nearest fish.",
            "Each dash sheds 5 hunting spores. A spore's kill hatches a hatchling.",
        },
    },
    roe_drop = {
        name = "Roe Drop", part = "FINS", family = "SPORE", rarity = "rare",
        text = {
            "Each dash drops a roe sac that bursts when a fish comes near, hurting fish within 60 px.",
            "Each dash drops a roe sac that bursts when a fish comes near, hurting fish within 80 px.",
            "Each dash drops a roe sac that bursts near fish, within 80 px, scattering 3 hunting spores.",
        },
    },
    ink_gland = {
        name = "Ink Gland", part = "FINS", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "moray", "harpoon_eel", "anglerfish" },
        text = {
            "Each dash starts and ends in an ink cloud 120 px across: it takes enemy shots and hides you.",
            "Each dash starts and ends in an ink cloud 170 px across: it takes enemy shots and hides you.",
            "Each dash starts and ends in an ink cloud 170 px across, and the fish inside are inked 2 s.",
        },
    },
    slip_skin = {
        name = "Slip Skin", part = "FINS", family = "INK", rarity = "rare",
        text = {
            "A slip (a dash through an enemy shot) gives back half a dash.",
            "A slip gives back three quarters of a dash.",
            "A slip gives back three quarters of a dash, inks fish within 120 px and leaves an ink cloud.",
        },
    },
    razor_fins = {
        name = "Razor Fins", part = "FINS", family = "BLOOD", rarity = "epic",
        text = {
            "Your dash cuts every fish within 40 px of its path, as dash bites.",
            "Your dash cuts every fish within 55 px of its path, as dash bites.",
            "Your dash bites every fish within 55 px of its path. Each bite kill gives back 25% of a dash.",
        },
    },
    barracuda_fang = {
        name = "Barracuda Fang", part = "FINS", family = "BLOOD", rarity = "common",
        text = {
            "A dash that bites 3 fish gives the dash back.",
            "A dash that bites 2 fish gives the dash back.",
            "A dash that bites 2 fish gives the dash back. Its bite kills add 2 each to your chain.",
        },
    },
    pearl_gullet = {
        name = "Pearl Gullet", part = "FINS", family = "SHELL", bridge = "ACID", rarity = "epic",
        text = {
            "Each shot your dash swallows and each fish it bites loads a shell: a huge spit through 3 fish.",
            "Each shot your dash swallows and fish it bites loads a shell, 30% harder, through 3 fish.",
            "Shots swallowed and fish bitten load shells, 30% harder, through 3 fish, leaving acid lines.",
        },
        alt = {
            deepshell = {
                "Your shells hit 30% harder and corrode every fish they pass through, 1 stack.",
                "Your shells hit 60% harder and corrode every fish they pass through, 1 stack.",
                "Shells hit 60% harder, corrode the fish they pass through, and leave a line of acid.",
            },
        },
    },
    quill_trail = {
        name = "Quill Trail", part = "FINS", family = "SHELL", rarity = "common",
        text = {
            "Each dash drops 4 quills along its path for 2 s; each cuts the first fish to touch it.",
            "Each dash drops 6 quills along its path for 2 s; each cuts the first fish to touch it.",
            "Each dash drops 6 quills for 2 s. Quills cut fish and swallow the enemy shots they touch.",
        },
    },
    stinging_cells = {
        name = "Stinging Cells", part = "GILLS", family = "VENOM", rarity = "common",
        text = {
            "Fish within 60 px of you gain a poison stack every second.",
            "Fish within 80 px of you gain a poison stack every second.",
            "Fish within 80 px gain a poison stack a second. One dying there spills its poison onto the nearest.",
        },
    },
    jellyfish_halo = {
        name = "Jellyfish Halo", part = "GILLS", family = "VENOM", bridge = "LIGHT", rarity = "rare",
        text = {
            "A glowing jelly circles you wide; fish it touches take a hit and a poison stack.",
            "Two glowing jellies circle you wide; fish they touch take a hit and a poison stack.",
            "Two jellies circle you wide, hitting and poisoning. A fish they touch at 4 stacks or more is paralysed.",
        },
    },
    remora = {
        name = "Remora", part = "GILLS", family = "ACID", rarity = "common",
        text = {
            "A remora clings to you and spits at the nearest fish.",
            "A remora clings to you and spits at the nearest fish, faster.",
            "A remora clings to you, spitting fast at the nearest fish. Its spit corrodes 2 stacks.",
        },
    },
    acid_bubbles = {
        name = "Acid Bubbles", part = "GILLS", family = "ACID", rarity = "common",
        text = {
            "Three acid bubbles circle you. Each pops on a fish, corroding it 2 stacks, and regrows in 2 s.",
            "Four acid bubbles circle you. Each pops on a fish, corroding it 2 stacks, and regrows in 2 s.",
            "Four acid bubbles circle you, popping on fish: 2 corrode stacks and a splash within 40 px. They regrow.",
        },
    },
    lantern_bulb = {
        name = "Lantern Bulb", part = "GILLS", family = "LIGHT", bridge = "SPORE", rarity = "epic",
        text = {
            "Two glowing lures circle you, biting the fish they touch.",
            "Three glowing lures circle you, biting the fish they touch.",
            "Three glowing lures circle you, biting. A fish a lure kills bursts into a spore.",
        },
    },
    bait_ball = {
        name = "Bait Ball", part = "GILLS", family = "SPORE", rarity = "common",
        text = {
            "Three little fish circle you and nip what they touch.",
            "Four little fish circle you and nip what they touch.",
            "Four little fish circle you; they dart out to nip fish within 120 px, then return.",
        },
    },
    pilot_fish = {
        name = "Pilot Fish", part = "GILLS", family = "SHELL", rarity = "common",
        text = {
            "A pilot fish swims ahead of you and swallows an enemy shot every 3 s, loading a shell.",
            "A pilot fish swims ahead of you and swallows an enemy shot every 2 s, loading a shell.",
            "A pilot fish swallows a shot every 2 s. When you crack, it swallows every shot within 150 px.",
        },
    },
    bone_shards = {
        name = "Bone Shards", part = "GILLS", family = "SHELL", rarity = "rare",
        text = {
            "Two bone shards circle close, cutting fish and blocking shots.",
            "Three bone shards circle close, cutting fish and blocking shots.",
            "Three bone shards circle close. A shard that blocks a shot flings a splinter at the nearest fish.",
        },
    },
    ink_veil = {
        name = "Ink Veil", part = "GILLS", family = "INK", rarity = "common",
        text = {
            "Enemy shots crossing a ring 100 px around you slow to half speed.",
            "Enemy shots crossing a ring 140 px around you slow to half speed.",
            "Shots crossing a ring 140 px around you slow to half speed. Fish inside the ring are inked.",
        },
    },
    shadow_twin = {
        name = "Shadow Twin", part = "GILLS", family = "INK", rarity = "rare",
        text = {
            "An ink double swims a step behind you. One fish shot in three aims at it.",
            "An ink double swims a step behind you. One fish shot in two aims at it.",
            "An ink double draws one fish shot in two. When a shot hits it, it bursts, inking fish nearby.",
        },
    },
    leech_tendrils = {
        name = "Leech Tendrils", part = "GILLS", family = "BLOOD", rarity = "common",
        text = {
            "A tendril lashes the nearest fish within 150 px every 0.7 s.",
            "A tendril lashes the nearest fish within 150 px every 0.55 s.",
            "A tendril lashes the nearest fish within 150 px every 0.55 s, making it bleed.",
        },
    },
    pack_hunter = {
        name = "Pack Hunter", part = "GILLS", family = "BLOOD", rarity = "epic",
        text = {
            "A shadow of you lunges at a fish every 3 s, biting it.",
            "A shadow of you lunges at a fish every 2 s, biting it.",
            "A shadow of you lunges every 2 s. Its bite kills a wounded fish outright.",
        },
    },
    stonefish_gaze = {
        name = "Stonefish Gaze", part = "EYES", family = "VENOM", rarity = "rare",
        art = "venom_bulb",                     -- (its pictures, borrowed until its own are drawn)
        requires = "poison",
        text = {
            "Poisoned fish take 10% more from you for each poison stack.",
            "Poisoned fish take 10% more for each poison stack, and your poison stacks to 10.",
            "10% more per stack; poison stacks to 10. A poisoned fish dying passes its stacks to the nearest fish.",
        },
    },
    fever_sight = {
        name = "Fever Sight", part = "EYES", family = "VENOM", rarity = "common",
        art = "bloodlust",                     -- (its pictures, borrowed until its own are drawn)
        requires = "poison",
        text = {
            "+10% damage for each poisoned fish in the water, up to +80%.",
            "+10% damage for each poisoned fish in the water, up to +100%.",
            "+10% damage per poisoned fish, up to +100%. At the cap, your hits add a poison stack.",
        },
    },
    giants_bane = {
        name = "Giant's Bane", part = "EYES", family = "ACID", rarity = "rare",
        text = {
            "Elites, big fish and boss parts take 20% more from you.",
            "Elites, big fish and boss parts take 40% more from you.",
            "Elites, big fish and boss parts take 40% more. Your corrode works on boss parts too.",
        },
    },
    shock_reflex = {
        name = "Shock Reflex", part = "EYES", family = "LIGHT", rarity = "common",
        requires = "paralyse",
        text = {
            "Paralysed fish take 20% more from you.",
            "Paralysed fish take 40% more from you.",
            "Paralysed fish take 40% more from you, and each of your hits on one paralyses it 0.5 s longer.",
        },
    },
    predators_eye = {
        name = "Predator's Eye", part = "EYES", family = "LIGHT", rarity = "epic",
        text = {
            "Your hits have a 10% chance to deal triple damage.",
            "Your hits have a 15% chance to deal triple damage.",
            "Your hits have a 15% chance to deal triple damage; a triple hit arcs to the nearest fish.",
        },
    },
    brood_eye = {
        name = "Brood Eye", part = "EYES", family = "SPORE", rarity = "rare",
        art = "hatchlings",                     -- (its pictures, borrowed until its own are drawn)
        requires = "brood",
        text = {
            "Your brood hits 20% harder.",
            "Your brood hits 40% harder.",
            "Your brood hits 40% harder. A kill by your brood hatches a spore, once a second.",
        },
    },
    ambush = {
        name = "Ambush", part = "EYES", family = "INK", rarity = "common",
        text = {
            "Your first hit on each fish, and every hit on an inked fish, deals 20% more.",
            "Your first hit on each fish, and every hit on an inked fish, deals 40% more.",
            "First hits and hits on inked fish deal 40% more. A first hit also inks the fish 1 s.",
        },
    },
    slipstream = {
        name = "Slipstream", part = "EYES", family = "INK", rarity = "rare",
        text = {
            "After a slip, your next 3 attacks deal 30% more.",
            "After a slip, your next 5 attacks deal 30% more.",
            "After a slip, your next 5 attacks deal 30% more and take the enemy shots they cross.",
        },
    },
    wounded_prey = {
        name = "Wounded Prey", part = "EYES", family = "BLOOD", rarity = "common",
        text = {
            "Wounded fish (below 3/4 health, or bleeding) take 20% more from you.",
            "Wounded fish (below 3/4 health, or bleeding) take 40% more from you.",
            "Wounded fish take 40% more from you. Killing one keeps your chain alive 0.5 s longer.",
        },
    },
    heart_of_the_eaten = {
        name = "Heart of the Eaten", part = "EYES", family = "BLOOD", rarity = "epic",
        text = {
            "After a dash-bite kill, your next 5 attacks deal 50% more.",
            "After a dash-bite kill, your next 8 attacks deal 50% more.",
            "After a dash-bite kill or a dash bite on a boss, your next 8 attacks deal 50% more.",
        },
    },
    nautilus_eye = {
        name = "Nautilus Eye", part = "EYES", family = "SHELL", rarity = "rare",
        art = "plated_hide",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "You deal 10% more for each chitin layer you have.",
            "You deal 10% more for each chitin layer you have, and you have one more layer.",
            "10% more per layer, one more layer, and each loaded shell counts as a layer.",
        },
    },
    still_water = {
        name = "Still Water", part = "EYES", family = "SHELL", rarity = "common",
        text = {
            "Keep still for 1 s: +20% damage and 20% faster tempo until you move.",
            "Keep still for 1 s: +40% damage and 30% faster tempo until you move.",
            "Still for 1 s: +40% damage, 30% faster tempo; the next shot to hit you is swallowed (6 s cooldown).",
        },
    },
    red_tide_vial = {
        name = "Red Tide Vial", part = "BELLY", family = "VENOM", rarity = "common",
        requires = "poison",
        text = {
            "A poisoned fish that dies poisons the fish within 70 px: 2 stacks each.",
            "A poisoned fish that dies poisons the fish within 105 px: 2 stacks each.",
            "A poisoned fish that dies gives fish within 105 px 2 stacks that last twice as long.",
        },
    },
    death_bloom = {
        name = "Death Bloom", part = "BELLY", family = "VENOM", rarity = "epic",
        text = {
            "Elites and big fish burst when they die, hurting fish within 110 px.",
            "Elites and big fish burst when they die, hurting fish within 130 px.",
            "Elites and big fish burst when they die, hurting and poisoning fish within 130 px: 4 stacks.",
        },
    },
    acid_bloat = {
        name = "Acid Bloat", part = "BELLY", family = "ACID", rarity = "common",
        art = "second_stomach",                     -- (its pictures, borrowed until its own are drawn)
        requires = "corrode",
        text = {
            "A corroded fish that dies leaves an acid pool for 2 s: fish in it corrode 1 stack a second.",
            "A corroded fish that dies leaves an acid pool for 3 s: fish in it corrode 1 stack a second.",
            "A corroded fish that dies leaves acid for 3 s: fish in it corrode and burn half damage a second.",
        },
    },
    storm_gut = {
        name = "Storm Gut", part = "BELLY", family = "LIGHT", rarity = "epic",
        art = "electric_organ",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 12th kill sets off a storm: fish within 150 px are paralysed 1 s and take a hit.",
            "Every 9th kill sets off a storm: fish within 150 px are paralysed 1 s and take a hit.",
            "Every 9th kill, a storm paralyses fish within 150 px for 1 s, hits them, and arcs to 4 beyond.",
        },
    },
    rupture_cysts = {
        name = "Rupture Cysts", part = "BELLY", family = "SPORE", rarity = "rare",
        text = {
            "Kills have a 15% chance to rupture, hurting fish within 60 px. Ruptures can chain.",
            "Kills have a 20% chance to rupture, hurting fish within 60 px. Ruptures can chain.",
            "Kills have a 20% chance to rupture, hurting fish nearby. Each rupture throws 3 hunting spores.",
        },
    },
    carrion_lice = {
        name = "Carrion Lice", part = "BELLY", family = "SPORE", rarity = "common",
        text = {
            "Kills release 2 lice that bite the nearest fish.",
            "Kills release 3 lice that bite the nearest fish.",
            "Kills release 3 lice. A louse that kills burrows in and hatches a spore.",
        },
    },
    ink_gut = {
        name = "Ink Gut", part = "BELLY", family = "INK", rarity = "common",
        art = "tapeworm",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Kills made within 1 s of a dash ink the fish within 100 px for 2 s.",
            "Kills made within 1 s of a dash ink the fish within 140 px for 2 s.",
            "Kills within 1 s of a dash ink fish within 140 px and leave an ink cloud 100 px across.",
        },
    },
    ink_bladder = {
        name = "Ink Bladder", part = "BELLY", family = "INK", rarity = "rare",
        art = "siphon",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 20 kills you vanish in an ink cloud 140 px across, untouchable for 1 s.",
            "Every 15 kills you vanish in an ink cloud 140 px across, untouchable for 1 s.",
            "Every 15 kills you vanish in an ink cloud, untouchable 1 s, and fish within 140 px are inked.",
        },
    },
    predator_scent = {
        name = "Blood Scent", part = "BELLY", family = "BLOOD", rarity = "common",
        text = {
            "In a chain of 5 or more, each kill hurts the fish within 60 px.",
            "In a chain of 4 or more, each kill hurts the fish within 60 px.",
            "In a chain of 4 or more, each kill hurts and bleeds the fish within 60 px.",
        },
    },
    feeding_frenzy = {
        name = "Feeding Frenzy", part = "BELLY", family = "BLOOD", rarity = "common",
        text = {
            "Wounded fish you kill drop 1 more meat.",
            "Wounded fish you kill drop 2 more meat.",
            "Wounded fish you kill drop 2 more meat; each meat eaten gives 3% tempo for 2 s, up to 30%.",
        },
    },
    shrapnel_bones = {
        name = "Shrapnel Bones", part = "BELLY", family = "SHELL", rarity = "common",
        text = {
            "Kills throw 3 bone splinters, each hitting for 40% of your spit.",
            "Kills throw 4 bone splinters, each hitting for 40% of your spit.",
            "Kills throw 4 bone splinters, 1 more a chitin layer, each hitting for 40% of your spit.",
        },
        alt = {
            harpoon_eel = {
                "Kills throw 3 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, 1 more a chitin layer, each hitting for 40% of your damage.",
            },
            moray = {
                "Kills throw 3 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, 1 more a chitin layer, each hitting for 40% of your damage.",
            },
            anglerfish = {
                "Kills throw 3 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, each hitting for 40% of your damage.",
                "Kills throw 4 bone splinters, 1 more a chitin layer, each hitting for 40% of your damage.",
            },
        },
    },
    leech_barb = {
        name = "Leech Barb", part = "BELLY", family = "SHELL", rarity = "rare",
        text = {
            "Eating 40 meat regrows a chitin layer, once a wave.",
            "Eating 30 meat regrows a chitin layer, once a wave.",
            "Eating 30 meat regrows a layer, once a wave. At full chitin it grows a spare layer instead.",
        },
    },
    toxic_hide = {
        name = "Toxic Hide", part = "HIDE", family = "VENOM", rarity = "common",
        art = "venom_bulb",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack poisons every fish within 200 px: 4 stacks.",
            "A crack poisons every fish within 200 px: 6 stacks.",
            "A crack poisons every fish within 200 px, 6 stacks, and stings them again 2 s later.",
        },
    },
    fevered_hide = {
        name = "Fevered Hide", part = "HIDE", family = "VENOM", rarity = "rare",
        art = "maddening_toxin",                     -- (its pictures, borrowed until its own are drawn)
        requires = "poison",
        text = {
            "While you're missing a chitin layer, each poison stack you apply counts as 2.",
            "While you're missing a chitin layer, each poison stack you apply counts as 2, lasting 6 s.",
            "Missing a layer, your poison stacks count double and last 6 s; with none left, triple.",
        },
    },
    caustic_hide = {
        name = "Caustic Hide", part = "HIDE", family = "ACID", rarity = "common",
        art = "corrosive_bile",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack sprays acid: fish within 200 px corrode 3 stacks.",
            "A crack sprays acid: fish within 200 px corrode 5 stacks.",
            "A crack corrodes fish within 200 px 5 stacks and leaves an acid pool where you were, for 4 s.",
        },
    },
    static_hide = {
        name = "Static Hide", part = "HIDE", family = "LIGHT", rarity = "common",
        art = "electric_organ",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack paralyses every fish within 220 px for 1.5 s.",
            "A crack paralyses every fish within 220 px for 2 s.",
            "A crack paralyses every fish within 220 px for 2 s, and pulses again 2 s later.",
        },
    },
    brood_hide = {
        name = "Brood Hide", part = "HIDE", family = "SPORE", rarity = "common",
        art = "spore_pod",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack hatches 3 hatchlings that hunt fish.",
            "A crack hatches 4 hatchlings that hunt fish.",
            "A crack hatches 4 hatchlings, and 3 more hatch 2 s later.",
        },
    },
    husk_pod = {
        name = "Husk Pod", part = "HIDE", family = "SPORE", rarity = "rare",
        art = "molt_husk",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack leaves your husk behind; 1 s later it bursts into 6 hunting spores.",
            "A crack leaves your husk behind; 1 s later it bursts into 9 hunting spores.",
            "A crack leaves your husk behind. It bursts into 9 hunting spores, then again 2 s later.",
        },
    },
    evasive = {
        name = "Ink Sac", part = "HIDE", family = "INK", rarity = "common",
        text = {
            "A crack wipes shots twice as far, and you stay untouchable 1 s longer.",
            "A crack wipes shots twice as far, and you stay untouchable 1.5 s longer.",
            "Cracks wipe shots twice as far, +1.5 s untouchable, ink fish within 250 px and leave an ink cloud.",
        },
    },
    cuttle_ghost = {
        name = "Cuttle Ghost", part = "HIDE", family = "INK", rarity = "rare",
        art = "cuttle_decoy",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack leaves an ink double where you were; fish aim at it for 2 s.",
            "A crack leaves an ink double where you were; fish aim at it for 3 s.",
            "A crack leaves an ink double that draws fire for 3 s, then bursts, inking fish within 120 px.",
        },
    },
    last_stand = {
        name = "Last Stand", part = "HIDE", family = "BLOOD", rarity = "rare",
        text = {
            "With no chitin left: +20% damage and 20% faster tempo.",
            "With no chitin left: +40% damage and 30% faster tempo.",
            "With no chitin: +40% damage, 30% faster tempo, and every 20 kills regrow a layer, once a wave.",
        },
    },
    blood_oath = {
        name = "Blood Oath", part = "HIDE", family = "BLOOD", rarity = "epic",
        art = "blood_in_the_water",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A crack doesn't break your kill chain, and it wounds every fish within 200 px.",
            "A crack doesn't break your kill chain, and it wounds every fish within 300 px.",
            "A crack keeps your chain and wounds fish within 300 px. For 3 s, bite kills refund your dash.",
        },
    },
    spined_hide = {
        name = "Spined Hide", part = "HIDE", family = "SHELL", rarity = "common",
        text = {
            "A crack throws 8 spines.",
            "A crack throws 12 spines.",
            "A crack throws 12 spines, then 12 more 1 s later.",
        },
    },
    nacre_bulwark = {
        name = "Nacre Bulwark", part = "HIDE", family = "SHELL", rarity = "epic",
        art = "plated_hide",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "A cracked layer regrows after 20 s, once a wave.",
            "A cracked layer regrows after 14 s, once a wave.",
            "A cracked layer regrows after 14 s, once a wave, setting off your crack cards again.",
        },
    },
    anemone = {
        name = "Anemone Seed", part = "HEART", family = "VENOM", rarity = "common",
        text = {
            "Every 12 s, plant an anemone that stings fish near it for 8 s: a hit and a poison stack.",
            "Every 12 s, plant an anemone that stings fish near it for 12 s: a hit and a poison stack.",
            "Every 12 s, plant an anemone that stings for 12 s. Each fish dying near it adds 2 s.",
        },
    },
    vampire_squid = {
        name = "Vampire Squid", part = "HEART", family = "VENOM", bridge = "INK", rarity = "epic",
        text = {
            "Every 12 s, a cloak of ink: 2 s untouchable, poisoning every fish within 120 px.",
            "Every 10 s, a cloak of ink: 2 s untouchable, poisoning every fish within 120 px.",
            "Every 10 s, a cloak of ink: 2 s untouchable, poisoning and inking every fish within 120 px.",
        },
    },
    hydrothermal_vent = {
        name = "Hydrothermal Vent", part = "HEART", family = "ACID", rarity = "common",
        text = {
            "Every 8 s, a vent erupts under the nearest fish, burning everything in its column.",
            "Every 6 s, a vent erupts under the nearest fish, burning everything in its column.",
            "Every 6 s, a vent erupts under the nearest fish. Its column burns and corrodes fish to 5 stacks.",
        },
    },
    acid_rain = {
        name = "Acid Rain", part = "HEART", family = "ACID", rarity = "rare",
        art = "bitter_bile",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 10 s, acid rains on the thickest school: fish within 110 px corrode 3 stacks and take a hit.",
            "Every 8 s, acid rains on the thickest school: fish within 110 px corrode 3 stacks and take a hit.",
            "Every 8 s, acid rains on the thickest school, corroding and hitting, and leaves pools there for 3 s.",
        },
    },
    flare_gland = {
        name = "Flare Gland", part = "HEART", family = "LIGHT", rarity = "rare",
        text = {
            "Every 6 s, a flash hits every fish in the water.",
            "Every 5 s, a flash hits every fish in the water.",
            "Every 5 s, a flash hits every fish in the water and paralyses it for 0.5 s.",
        },
    },
    leviathans_call = {
        name = "Leviathan's Call", part = "HEART", family = "BLOOD", bridge = "LIGHT", rarity = "epic",
        text = {
            "Every 10 s, a huge jaw rises from below and bites the column above you.",
            "Every 8 s, a huge jaw rises from below and bites the column above you.",
            "Every 8 s, a huge jaw bites the column above you, eating wounded fish whole.",
        },
    },
    hatchlings = {
        name = "Hatchery", part = "HEART", family = "SPORE", rarity = "common",
        text = {
            "Every 15 s, 2 hatchlings hatch and hunt the nearest fish.",
            "Every 15 s, 3 hatchlings hatch and hunt the nearest fish.",
            "Every 15 s, 3 hatchlings hatch. A hatchling that has bitten 5 times splits into 2 spores.",
        },
    },
    spore_storm = {
        name = "Spore Storm", part = "HEART", family = "SPORE", rarity = "rare",
        art = "puffer_gland",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 4 s, a ring of 8 spores bursts out of you.",
            "Every 3 s, a ring of 8 spores bursts out of you.",
            "Every 3 s, a ring of 8 spores bursts out. A ring that kills 3 fires another at once.",
        },
    },
    maelstrom = {
        name = "Maelstrom", part = "HEART", family = "INK", rarity = "epic",
        text = {
            "Every 10 s, a whirlpool at the thickest school pulls fish in and grinds them for 3 s.",
            "Every 10 s, a whirlpool at the thickest school pulls fish in and grinds them for 4 s.",
            "Every 10 s, a whirlpool grinds the thickest school for 4 s, inking the fish it caught.",
        },
    },
    pounding_heart = {
        name = "Pounding Heart", part = "HEART", family = "BLOOD", rarity = "rare",
        art = "adrenal_core",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 6 s your heart pounds; a dash bite in the next second hits three times as hard.",
            "Every 5 s your heart pounds; a dash bite in the next second hits three times as hard.",
            "Every 5 s your heart pounds; a dash bite in the next second hits triple and gives the dash back.",
        },
    },
    reef_heart = {
        name = "Reef Heart", part = "HEART", family = "SHELL", rarity = "common",
        text = {
            "Every 10 s, a pulse hurts fish within 160 px and wipes the shots there.",
            "Every 8 s, a pulse hurts fish within 160 px and wipes the shots there.",
            "Every 8 s, a pulse hurts fish within 160 px and swallows the shots there, loading shells.",
        },
    },
    coral_heart = {
        name = "Coral Heart", part = "HEART", family = "SHELL", rarity = "rare",
        art = "hollow_bones",                     -- (its pictures, borrowed until its own are drawn)
        text = {
            "Every 20 s, a coral layer grows over you: an extra chitin layer until it cracks.",
            "Every 16 s, a coral layer grows over you: an extra chitin layer until it cracks.",
            "Every 16 s, a coral layer grows over you. When it cracks, it throws 8 spines.",
        },
    },
    pestilence = {
        name = "Pestilence", part = "CREST", family = "VENOM", rarity = "keystone", keystone = true,
        text = {
            "Poison never wears off: stacks stay until the fish dies.",
            "Poison never wears off, and it stacks 2 higher.",
            "Poison never wears off and stacks 2 higher. A dying fish passes all its stacks to the nearest.",
        },
    },
    skewer = {
        name = "Skewer", part = "CREST", family = "ACID", rarity = "keystone", keystone = true,
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Your attack passes through every fish, splashing acid on the fish beside each for half damage.",
            "Your attack passes through every fish, splashing acid on the fish beside each for 80% damage.",
            "Your attack passes through every fish, splashing 80% and corroding every fish it touches 1 stack.",
        },
    },
    stilling_light = {
        name = "Stilling Light", part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true,
        text = {
            "Paralysed fish stay paralysed until you hit them again; that hit deals double.",
            "Paralysed fish stay paralysed until you hit them again; that hit deals triple.",
            "Paralysed fish stay paralysed until hit; the hit deals triple and paralyses the nearest fish.",
        },
    },
    thrall = {
        name = "Thrall", part = "CREST", family = "SPORE", rarity = "keystone", keystone = true,
        text = {
            "Kills have a 10% chance to rise as your ally and hunt for 8 s.",
            "Kills have a 15% chance to rise as your ally and hunt for 8 s.",
            "Kills have a 15% chance to rise as allies for 8 s. A thrall's own kills can rise too.",
        },
    },
    undertow = {
        name = "Undertow", part = "CREST", family = "INK", rarity = "keystone", keystone = true,
        text = {
            "Enemy shots within 70 px turn back as your own, one every 0.6 s.",
            "Enemy shots within 85 px turn back as your own, one every 0.45 s.",
            "Shots within 85 px turn back as yours, one every 0.45 s; turned shots ink what they hit.",
        },
    },
    living_jaw = {
        name = "Living Jaw", part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
        creatures = { "moray", "harpoon_eel" },
        text = {
            "Every 12 s the Jaw strikes the thickest school on its own, without a charge.",
            "Every 9 s the Jaw strikes the thickest school on its own, without a charge.",
            "Every 9 s the Jaw strikes the thickest school on its own. Its kills add 2 each to your chain.",
        },
    },
    endless_hunger = {
        name = "Endless Hunger", part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
        text = {
            "Your kill chain never times out: only a crack ends it.",
            "Your kill chain never times out, and its meat steps come a fifth sooner.",
            "Your chain never times out; only cracks end it. Every 25 kills in one chain regrow a layer.",
        },
    },
    meat_shield = {
        name = "Meat Shield", part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
        text = {
            "A hit takes 15 meat from your purse instead of cracking your chitin, while you have it.",
            "A hit takes 10 meat from your purse instead of cracking your chitin, while you have it.",
            "A hit takes 10 meat instead of cracking you, and swallows the shots within 120 px.",
        },
    },
    thornback = {
        name = "Thornback", part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
        text = {
            "While you have 2 or more chitin layers, fish that ram you die without cracking you.",
            "While you have 1 or more chitin layers, fish that ram you die without cracking you.",
            "With 1+ layers, fish that ram you die without cracking you and burst into 6 spines.",
        },
    },
    twin_cannons = {
        name = "Twin Maws", part = "CREST", family = nil, rarity = "keystone", keystone = true,
        text = {
            "Grow a third Maw, for a third Maw card.",
            "Grow a third Maw, for a third Maw card. Maw upgrades cost half.",
            "Grow a third and a fourth Maw. Maw upgrades cost half.",
        },
    },
}

-- The card expansion (2026-11-30, the owner: "drastically increase the item
-- variety, adding two more of every kind of body part to every family";
-- research/card-expansion.md, local; their behaviours in cardfx2.lua). Each
-- goes into ORDER after its part's last card, and borrows the pictures of
-- the old card it names in like until its own are drawn (art/QUEUE.md).
local MORE = {
    -- The Maw.
    { "lionfish_barbs", { name = "Lionfish Barbs", part = "MAW", family = "VENOM", rarity = "common",
        text = {
            "Your attack's hits on a poisoned fish add 1 more poison stack.",
            "Your attack's hits on a poisoned fish add 2 more poison stacks.",
            "Hits on a poisoned fish add 2 more stacks. At 8 stacks, 1 spreads to the nearest clean fish.",
        } } },
    { "cone_dart", { name = "Cone Snail Dart", part = "MAW", family = "VENOM", rarity = "rare",
        text = {
            "Every 5th hit fires a dart at the nearest unpoisoned fish: 3 poison stacks.",
            "Every 4th hit fires a dart at the nearest unpoisoned fish: 3 poison stacks.",
            "Every 4th hit fires a poison dart: 3 stacks, and 1 more on each fish within 50 px.",
        } } },
    { "acid_drool", { name = "Acid Drool", part = "MAW", family = "ACID", rarity = "common",
        text = {
            "Your attack's hits drip acid: a small pool for 1 s that corrodes fish 1 stack a second.",
            "Your attack's hits drip acid: a small pool for 2 s that corrodes fish 1 stack a second.",
            "Hits drip acid pools for 2 s that corrode 1 stack a second and burn for half damage.",
        } } },
    { "dissolving_spit", { name = "Dissolving Spit", part = "MAW", family = "ACID", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" }, requires = "corrode",
        text = {
            "Your attack passes through fish at 5 corrode stacks.",
            "Your attack passes through fish at 3 or more corrode stacks.",
            "Your attack passes through fish at 3+ corrode stacks; the next fish it hits corrodes 2.",
        } } },
    { "static_spit", { name = "Static Spit", part = "MAW", family = "LIGHT", rarity = "common",
        text = {
            "20% of your hits paralyse the fish for 0.5 s.",
            "25% of your hits paralyse the fish for 1 s.",
            "25% of your hits paralyse the fish 1 s and arc to 1 fish nearby for half.",
        } } },
    { "photophore_spit", { name = "Photophore Spit", part = "MAW", family = "LIGHT", rarity = "rare",
        text = {
            "Hits light fish for 3 s. A lit fish that dies flashes, paralysing fish within 80 px for 0.5 s.",
            "Hits light fish for 3 s. A lit fish that dies flashes, paralysing fish within 80 px for 1 s.",
            "Hits light fish 3 s. A lit fish's death flashes: fish within 80 px paralysed 1 s, hit for half.",
        } } },
    { "seeding_spit", { name = "Seeding Spit", part = "MAW", family = "SPORE", rarity = "common",
        text = {
            "20% of your hits make the fish sprout a spore every 2 s until it dies.",
            "25% of your hits make the fish sprout a spore every 1.5 s until it dies.",
            "25% of your hits make it sprout a spore every 1.5 s; it bursts into 3 spores at death.",
        } } },
    { "cordyceps_bite", { name = "Cordyceps Bite", part = "MAW", family = "SPORE", rarity = "epic",
        text = {
            "Your attack's hits on a fish below 1/4 health turn it on its school.",
            "Your attack's hits on a fish below 1/3 health turn it on its school.",
            "Hits on a fish below 1/3 health turn it, and 2 spores burst from it as it turns.",
        } } },
    { "murk_spit", { name = "Murk Spit", part = "MAW", family = "INK", rarity = "common",
        text = {
            "Your attack's hits slow fish to half speed for 1 s.",
            "Your attack's hits slow fish to half speed for 2 s.",
            "Hits slow fish 2 s. Hits on a slowed fish ink it: it fires on its school 1 s.",
        } } },
    { "shroud_spit", { name = "Shroud Spit", part = "MAW", family = "INK", rarity = "rare",
        text = {
            "Your attack's hits take the enemy shots within 30 px of the fish: each becomes yours.",
            "Your attack's hits take the enemy shots within 50 px of the fish: each becomes yours.",
            "Hits take the enemy shots within 50 px of the fish; each one taken gives back 5% of a dash.",
        } } },
    { "serrated_teeth", { name = "Serrated Teeth", part = "MAW", family = "BLOOD", rarity = "common",
        text = {
            "Your attack's hits on wounded fish make them bleed, stacking to 3.",
            "Your attack's hits on wounded fish make them bleed for 6 s instead of 4, stacking to 3.",
            "Hits on wounded fish make them bleed 6 s. A bleeding fish's death bleeds fish within 60 px.",
        } } },
    { "gutting_bite", { name = "Gutting Bite", part = "MAW", family = "BLOOD", rarity = "epic",
        text = {
            "Your attack's hits finish off fish below 10% health.",
            "Your attack's hits finish off fish below 20% health.",
            "Hits finish off fish below 20% health; each one finished adds 2 to your kill chain.",
        } } },
    { "pearl_spit", { name = "Pearl Spit", part = "MAW", family = "SHELL", rarity = "common",
        text = {
            "Every 30 hits regrow a missing chitin layer, once a wave.",
            "Every 20 hits regrow a missing chitin layer, once a wave.",
            "Every 20 hits regrow a chitin layer, once a wave; at full chitin, they load a shell.",
        } } },
    { "clam_lip", { name = "Clamshell Lip", part = "MAW", family = "SHELL", rarity = "rare",
        text = {
            "Every 6th hit on a fish within 150 px of you loads a shell.",
            "Every 4th hit on a fish within 150 px of you loads a shell.",
            "Every 4th hit within 150 px of you loads a shell, and hits that close shove the fish 40 px.",
        } } },
    -- The Spine.
    { "venom_streamers", { name = "Venom Streamers", part = "SPINE", family = "VENOM", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Your globs trail venom for 1 s; fish touching it gain a poison stack each second.",
            "Your globs trail venom for 1.5 s; fish touching it gain a poison stack each second.",
            "Globs trail venom 1.5 s, a stack a second. A fish dying in it spreads 2 within 50 px.",
        },
        alt = { harpoon_eel = {
            "Your dash trails venom for 1 s; fish touching it gain a poison stack each second.",
            "Your dash trails venom for 1.5 s; fish touching it gain a poison stack each second.",
            "Your dash trails venom 1.5 s, a stack a second. A fish dying in it spreads 2 within 50 px.",
        } } } },
    { "venom_darts", { name = "Venom Darts", part = "SPINE", family = "VENOM", rarity = "rare",
        text = {
            "Every 2 s, 2 venom darts fly from you at the nearest fish: 2 poison stacks each.",
            "Every 2 s, 3 venom darts fly from you at the nearest fish: 2 poison stacks each.",
            "Every 2 s, 3 venom darts: 2 poison stacks each, and 1 on fish within 40 px.",
        } } },
    { "acid_lance", { name = "Acid Lance", part = "SPINE", family = "ACID", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" },
        text = {
            "Your globs fly 30% faster, and each fish they hit corrodes 1 stack.",
            "Your globs fly 30% faster, and each fish they hit corrodes 2 stacks.",
            "Globs fly 30% faster, corrode 2 stacks a hit and pass through 1 more fish.",
        },
        alt = { harpoon_eel = {
            "Each fish your bite hits corrodes 1 stack.",
            "Each fish your bite hits corrodes 2 stacks.",
            "Each fish your bite hits corrodes 2 stacks, and your bite reaches 20% farther.",
        },
        moray = {
            "Your Jaw flies 30% faster, and fish its strike marks corrode 1 stack.",
            "Your Jaw flies 30% faster, and fish its strike marks corrode 2 stacks.",
            "Your Jaw flies 30% faster, and fish its strike marks corrode 3 stacks.",
        } } } },
    { "bursting_globs", { name = "Bursting Globs", part = "SPINE", family = "ACID", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" },
        text = {
            "Where a glob ends, it bursts into an acid pool for 1.5 s, corroding 1 stack a second.",
            "Where a glob ends, it bursts into an acid pool for 2.5 s, corroding 1 stack a second.",
            "Globs burst into acid pools where they end: 2.5 s, corroding 1 stack a second, burning for half.",
        },
        alt = { harpoon_eel = {
            "Your bite leaves an acid pool in its cone for 1.5 s, corroding 1 stack a second.",
            "Your bite leaves an acid pool in its cone for 2.5 s, corroding 1 stack a second.",
            "Your bite leaves an acid pool for 2.5 s, corroding 1 stack a second and burning for half.",
        },
        moray = {
            "Where your Jaw strikes, an acid pool bursts for 1.5 s, corroding 1 stack a second.",
            "Where your Jaw strikes, an acid pool bursts for 2.5 s, corroding 1 stack a second.",
            "Where your Jaw strikes, an acid pool bursts for 2.5 s, corroding 1 stack a second, burning for half.",
        } } } },
    { "static_wake", { name = "Static Wake", part = "SPINE", family = "LIGHT", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Your globs zap fish they pass within 30 px for 30% of their damage.",
            "Your globs zap fish they pass within 50 px for 30% of their damage.",
            "Globs zap fish they pass within 50 px for 30% damage, paralysing them 0.3 s.",
        },
        alt = { harpoon_eel = {
            "Your dash zaps fish within 30 px of its path for 30% of your bite's damage.",
            "Your dash zaps fish within 50 px of its path for 30% of your bite's damage.",
            "Your dash zaps fish within 50 px for 30% of your bite's damage, paralysing them 0.3 s.",
        } } } },
    { "flash_bulbs", { name = "Flash Bulbs", part = "SPINE", family = "LIGHT", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" },
        text = {
            "Every 3rd glob flashes where it ends: fish within 60 px are paralysed for 0.5 s.",
            "Every 3rd glob flashes where it ends: fish within 90 px are paralysed for 0.5 s.",
            "Every 3rd glob flashes where it ends: fish within 90 px paralysed 0.5 s and hit for half.",
        },
        alt = { harpoon_eel = {
            "Every 3rd bite flashes: fish in its cone are paralysed for 0.5 s.",
            "Every 3rd bite flashes, paralysing fish out to 50% past its reach for 0.5 s.",
            "Every 3rd bite flashes 50% past its reach: fish there are paralysed 0.5 s and hit for half.",
        },
        moray = {
            "Every 3rd Jaw strike flashes: fish within 60 px are paralysed for 0.5 s.",
            "Every 3rd Jaw strike flashes: fish within 90 px are paralysed for 0.5 s.",
            "Every 3rd Jaw strike flashes: fish within 90 px are paralysed 0.5 s and hit for half.",
        } } } },
    { "seeking_spit", { name = "Seeking Spit", part = "SPINE", family = "SPORE", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell" },
        text = {
            "Your globs curve toward the nearest fish.",
            "Your globs curve sharply toward the nearest fish.",
            "Globs curve sharply toward fish; a glob that misses hatches a spore where it leaves.",
        } } },
    { "budding_globs", { name = "Budding Globs", part = "SPINE", family = "SPORE", rarity = "epic",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "A glob's first hit buds 2 small globs that fly on at 40% damage.",
            "A glob's first hit buds 3 small globs that fly on at 40% damage.",
            "A glob's first hit buds 3 small globs at 40% damage that hunt fish like spores.",
        },
        alt = { harpoon_eel = {
            "Your bite's first fish buds 2 small globs that fly on at 40% damage.",
            "Your bite's first fish buds 3 small globs that fly on at 40% damage.",
            "Your bite's first fish buds 3 small globs at 40% damage that hunt fish like spores.",
        } } } },
    { "siphon_spout", { name = "Siphon Spout", part = "SPINE", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell" },
        text = {
            "Your spit also fires 1 glob behind you.",
            "Your spit also fires 2 globs behind you.",
            "Your spit fires 2 globs behind you; their hits ink fish: they fire on their own school 1.5 s.",
        } } },
    { "ink_lines", { name = "Ink Lines", part = "SPINE", family = "INK", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Your globs leave an ink line for 1 s; enemy shots crossing it slow to half speed.",
            "Your globs leave an ink line for 2 s; enemy shots crossing it slow to half speed.",
            "Globs leave an ink line for 2 s; enemy shots crossing it become yours.",
        },
        alt = { harpoon_eel = {
            "Your dash leaves an ink line for 1 s; enemy shots crossing it slow to half speed.",
            "Your dash leaves an ink line for 2 s; enemy shots crossing it slow to half speed.",
            "Your dash leaves an ink line for 2 s; enemy shots crossing it are wiped.",
        } } } },
    { "bloodhound", { name = "Bloodhound Spit", part = "SPINE", family = "BLOOD", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "A glob that kills a fish turns to the nearest wounded fish and flies on.",
            "A glob that kills a fish turns to the nearest fish and flies on.",
            "A glob that kills turns to the nearest fish and flies on; its next hit makes it bleed.",
        },
        alt = { harpoon_eel = {
            "A bite that kills also bites the nearest wounded fish within 300 px.",
            "A bite that kills also bites the nearest fish within 300 px.",
            "A bite that kills also bites the nearest fish within 300 px, making it bleed.",
        } } } },
    { "lamprey_globs", { name = "Lamprey Globs", part = "SPINE", family = "BLOOD", rarity = "epic",
        creatures = { "spitfin", "glass_medusa", "deepshell" },
        text = {
            "Every 4th glob latches on the fish it hits, biting 3 more times over 1 s for 30%.",
            "Every 3rd glob latches on the fish it hits, biting 3 more times over 1 s for 30%.",
            "Every 3rd glob latches on, biting 3 more times over 1 s for 30%; the fish bleeds.",
        } } },
    { "heavy_pearls", { name = "Heavy Pearls", part = "SPINE", family = "SHELL", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        text = {
            "Your globs are 50% bigger and 10% slower.",
            "Your globs are twice as big and 10% slower.",
            "Globs are twice as big and 10% slower; a glob's first hit shoves the fish 30 px.",
        },
        -- (The Tiger's bite's cap, 2026-12-05: a third of a circle at most,
        -- so II's twice as wide stops there; a gorge never widens.)
        alt = { harpoon_eel = {
            "Your bite's cone is 50% wider, to a third of a circle at most.",
            "Your bite's cone opens to its widest: a third of a circle.",
            "Your bite's cone opens to a third of a circle, and it shoves the fish it hits 30 px.",
        } } } },
    { "orbit_pearls", { name = "Orbit Pearls", part = "SPINE", family = "SHELL", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell" },
        text = {
            "Every 4th glob circles you once, blocking enemy shots, then flies at the nearest fish.",
            "Every 3rd glob circles you once, blocking enemy shots, then flies at the nearest fish.",
            "Every 3rd glob circles you once, swallowing shots (4 load a shell), then flies at a fish.",
        } } },
    -- The Fins.
    { "nettle_wake", { name = "Nettle Wake", part = "FINS", family = "VENOM", rarity = "common",
        text = {
            "Your dash leaves nettles along its path for 2 s; fish touching them gain a poison stack a second.",
            "Your dash leaves nettles along its path for 3 s; fish touching them gain a poison stack a second.",
            "Your dash leaves nettles 3 s, a stack a second; a fish dying in them spreads 2 within 50 px.",
        } } },
    { "venom_flare", { name = "Venom Flare", part = "FINS", family = "VENOM", rarity = "rare",
        text = {
            "Where your dash ends, venom flares: fish within 90 px gain 2 poison stacks.",
            "Where your dash ends, venom flares: fish within 120 px gain 2 poison stacks.",
            "Where your dash ends, fish within 120 px gain 2 poison stacks, and each passes 1 to a neighbour.",
        } } },
    { "jet_spray", { name = "Corrosive Jet", part = "FINS", family = "ACID", rarity = "common",
        text = {
            "Each dash sprays acid where it starts: fish within 80 px corrode 2 stacks.",
            "Each dash sprays acid where it starts: fish within 80 px corrode 3 stacks.",
            "Each dash sprays acid where it starts: fish within 80 px corrode 3, and a pool stays 2 s.",
        } } },
    { "melting_fins", { name = "Melting Fins", part = "FINS", family = "ACID", rarity = "rare",
        text = {
            "Fish your dash bites corrode 2 stacks.",
            "Fish your dash bites corrode 3 stacks.",
            "Dash bites corrode 3 stacks; a bite on a fish already at 5 stacks bites twice.",
        } } },
    { "spark_trail", { name = "Spark Trail", part = "FINS", family = "LIGHT", rarity = "common",
        text = {
            "Your dash leaves 3 sparks along its path for 2 s; a fish touching one is paralysed 0.5 s.",
            "Your dash leaves 5 sparks along its path for 2 s; a fish touching one is paralysed 0.5 s.",
            "Your dash leaves 5 sparks for 2 s; one touched paralyses its fish 0.5 s and arcs to another.",
        } } },
    { "storm_dash", { name = "Storm Dash", part = "FINS", family = "LIGHT", rarity = "rare",
        text = {
            "Where your dash ends, lightning arcs to up to 3 fish near its path, for half damage.",
            "Where your dash ends, lightning arcs to up to 5 fish near its path, for half damage.",
            "Where your dash ends, lightning arcs to 5 fish near its path for half, paralysing them 0.5 s.",
        } } },
    { "seed_pod", { name = "Seed Pod", part = "FINS", family = "SPORE", rarity = "common",
        text = {
            "Each dash plants a pod where it starts; 2 s later it hatches a hatchling.",
            "Each dash plants a pod where it starts; 1 s later it hatches a hatchling.",
            "Each dash plants a pod that hatches a hatchling in 1 s; a fish touching it bursts 3 spores.",
        } } },
    { "spawning_run", { name = "Spawning Run", part = "FINS", family = "SPORE", rarity = "epic",
        text = {
            "Fish your dash bites are infected: when they die, they burst into 2 spores.",
            "Fish your dash bites are infected: when they die, they burst into 3 spores.",
            "Dash-bitten fish burst into 3 spores when they die; the 3rd fish a dash bites turns.",
        } } },
    { "ink_trail", { name = "Ink Trail", part = "FINS", family = "INK", rarity = "common",
        text = {
            "Your dash leaves ink for 2 s; fish crossing it fire on their own school for 2 s.",
            "Your dash leaves ink for 3 s; fish crossing it fire on their own school for 3 s.",
            "Your dash leaves ink for 3 s: fish crossing it fire on their school; shots crossing it become yours.",
        } } },
    { "phantom_fins", { name = "Phantom Fins", part = "FINS", family = "INK", rarity = "rare",
        text = {
            "For 0.3 s after each dash, enemy shots still pass through you.",
            "For 0.5 s after each dash, enemy shots still pass through you.",
            "For 0.5 s after each dash, shots pass through you, and one doing so counts as a slip.",
        } } },
    { "hunters_lunge", { name = "Hunter's Lunge", part = "FINS", family = "BLOOD", rarity = "common",
        text = {
            "A dash bite on a wounded fish gives back a third of a dash, once a dash.",
            "A dash bite on a wounded fish gives back half a dash, once a dash.",
            "Once a dash, a bite on a wounded fish gives back half a dash and adds 1 to the chain.",
        } } },
    { "tearing_fins", { name = "Tearing Fins", part = "FINS", family = "BLOOD", rarity = "rare",
        text = {
            "Fish your dash bites bleed 2 stacks.",
            "Fish your dash bites bleed 3 stacks.",
            "Dash-bitten fish bleed 3 stacks; a bite on a fish already bleeding bites twice.",
        } } },
    { "pearl_bite", { name = "Pearl Bite", part = "FINS", family = "SHELL", rarity = "common",
        text = {
            "Every 5th fish your dash bites loads a shell.",
            "Every 3rd fish your dash bites loads a shell.",
            "Every 3rd fish your dash bites loads a shell; a dash with 3 loaded wipes shots within 150 px.",
        } } },
    { "coral_wake", { name = "Coral Wake", part = "FINS", family = "SHELL", rarity = "epic",
        text = {
            "Your dash leaves a coral line for 2 s that blocks enemy shots.",
            "Your dash leaves a coral line for 3 s that blocks enemy shots.",
            "Your dash leaves a coral line for 3 s that blocks enemy shots; every 4 blocked load a shell.",
        } } },
    -- The Gills.
    { "urchin", { name = "Sea Urchin", part = "GILLS", family = "VENOM", rarity = "common",
        text = {
            "A sea urchin circles close to you; fish it touches gain 2 poison stacks.",
            "Two sea urchins circle close to you; fish they touch gain 2 poison stacks.",
            "Two urchins circle close: 2 stacks a touch; a fish already at 8 spills 2 within 60 px.",
        } } },
    { "pufferfish", { name = "Pufferfish", part = "GILLS", family = "VENOM", rarity = "rare",
        text = {
            "A pufferfish swims with you; every 4 s it puffs: fish within 80 px gain 2 poison stacks.",
            "A pufferfish swims with you; every 3 s it puffs: fish within 80 px gain 2 poison stacks.",
            "Every 3 s your pufferfish puffs: fish within 80 px gain 2 stacks; poisoned ones also take a hit.",
        } } },
    { "acid_mist", { name = "Acid Mist", part = "GILLS", family = "ACID", rarity = "common",
        text = {
            "Fish within 70 px of you corrode a stack every second.",
            "Fish within 100 px of you corrode a stack every second.",
            "Fish within 100 px corrode a stack a second; those at 5 stacks also burn for half.",
        } } },
    { "sea_cucumber", { name = "Sea Cucumber", part = "GILLS", family = "ACID", rarity = "rare",
        text = {
            "A sea cucumber spews acid on the nearest thick school every 5 s: a corroding pool for 2 s.",
            "A sea cucumber spews acid on the nearest thick school every 4 s: a corroding pool for 2 s.",
            "A sea cucumber spews acid every 4 s: a pool for 2 s that corrodes and burns for half.",
        } } },
    { "firefly_squid", { name = "Firefly Squid", part = "GILLS", family = "LIGHT", rarity = "common",
        text = {
            "A firefly squid circles you, zapping the nearest fish within 160 px every 2 s.",
            "A firefly squid circles you, zapping the nearest fish within 160 px every 1.5 s.",
            "A firefly squid zaps the nearest fish every 1.5 s, paralysing it for 0.5 s.",
        } } },
    { "light_ring", { name = "Comb Ring", part = "GILLS", family = "LIGHT", rarity = "epic",
        text = {
            "A ring of light 80 px round you paralyses fish crossing into it for 0.5 s.",
            "A ring of light 80 px round you paralyses fish crossing into it for 1 s.",
            "Fish crossing your 80 px light ring are paralysed 1 s; held fish inside take a hit a second.",
        } } },
    { "polyp_ring", { name = "Polyp Ring", part = "GILLS", family = "SPORE", rarity = "common",
        text = {
            "Every 4 s a polyp grows round you, up to 4; a fish touching one bursts it into 2 spores.",
            "Every 3 s a polyp grows round you, up to 4; a fish touching one bursts it into 2 spores.",
            "Every 3 s a polyp grows round you, up to 4; a fish touching one bursts it into 3 spores.",
        } } },
    { "egg_clutch", { name = "Egg Clutch", part = "GILLS", family = "SPORE", rarity = "rare",
        text = {
            "Three eggs circle you; a fish touching one hatches it into a hatchling. Each regrows in 5 s.",
            "Three eggs circle you; a fish touching one hatches it into a hatchling. Each regrows in 4 s.",
            "Four eggs circle you; a fish touching one hatches a hatchling. Each regrows in 4 s.",
        } } },
    { "ink_halo", { name = "Ink Halo", part = "GILLS", family = "INK", rarity = "common",
        text = {
            "Fish within 90 px of you are inked: they fire on their own school.",
            "Fish within 120 px of you are inked: they fire on their own school.",
            "Fish within 120 px of you fire on their own school, and swim at half speed.",
        } } },
    { "sea_hare", { name = "Sea Hare", part = "GILLS", family = "INK", rarity = "rare",
        text = {
            "A sea hare follows you; every 5 s it squirts an ink cloud 100 px across.",
            "A sea hare follows you; every 4 s it squirts an ink cloud 100 px across.",
            "Every 4 s your sea hare squirts an ink cloud lasting 3 s; fish near it are inked 2 s.",
        } } },
    { "lampreys", { name = "Lampreys", part = "GILLS", family = "BLOOD", rarity = "common",
        text = {
            "Two lampreys latch onto the nearest fish within 140 px, draining 30% damage a second for 3 s.",
            "Three lampreys latch onto the nearest fish within 140 px, draining 30% damage a second for 3 s.",
            "Three lampreys latch onto fish within 140 px, draining 30% damage a second; their fish bleed.",
        } } },
    { "cookiecutter", { name = "Cookiecutter", part = "GILLS", family = "BLOOD", rarity = "rare",
        text = {
            "A cookiecutter shark circles you; every 2 s it bites a tenth of the nearest fish's health away.",
            "A cookiecutter shark circles you; every 1.5 s it bites a tenth of the nearest fish's health away.",
            "Every 1.5 s your cookiecutter bites a tenth of the nearest fish's health away, and it bleeds.",
        } } },
    { "pearl_orbit", { name = "Pearl Orbit", part = "GILLS", family = "SHELL", rarity = "common",
        text = {
            "A pearl circles you, swallowing the enemy shots it touches; every 4 load a shell.",
            "Two pearls circle you, swallowing the enemy shots they touch; every 4 load a shell.",
            "Two pearls circle you, swallowing the shots they touch; every 3 load a shell.",
        } } },
    { "sea_turtle", { name = "Sea Turtle", part = "GILLS", family = "SHELL", rarity = "epic",
        text = {
            "A sea turtle swims with you and takes one hit a wave that would crack you.",
            "A sea turtle swims with you and takes two hits a wave that would crack you.",
            "Your sea turtle takes two hits a wave for you, each time shoving fish within 150 px away.",
        } } },
    -- The Eyes.
    { "necrotic_eye", { name = "Necrotic Eye", part = "EYES", family = "VENOM", rarity = "common",
        text = {
            "Poisoned fish below a quarter of their health die.",
            "Poisoned fish below a third of their health die.",
            "Poisoned fish below a third of their health die, spreading half their stacks within 60 px.",
        } } },
    { "lurking_eye", { name = "Lurking Eye", part = "EYES", family = "VENOM", rarity = "rare",
        text = {
            "Keep still for 1 s: your hits add 1 more poison stack until you move.",
            "Keep still for 1 s: your hits add 2 more poison stacks until you move.",
            "Kept still 1 s, your hits add 2 more poison stacks and your poison lasts 2 s longer.",
        } } },
    { "weak_point", { name = "Weak Point", part = "EYES", family = "ACID", rarity = "common",
        text = {
            "Your first hit on each elite or big fish corrodes it 3 stacks.",
            "Your first hit on each elite or big fish corrodes it 5 stacks.",
            "Your first hit on each elite or big fish corrodes it 5 stacks and fish within 60 px 1.",
        } } },
    { "etchers_eye", { name = "Etcher's Eye", part = "EYES", family = "ACID", rarity = "rare",
        text = {
            "+10% damage for each corroded fish in the water, up to +40%.",
            "+10% damage for each corroded fish in the water, up to +60%.",
            "+10% damage per corroded fish, up to +60%. A corroded fish's death corrodes the nearest fish 2.",
        } } },
    { "flash_eye", { name = "Flash Eye", part = "EYES", family = "LIGHT", rarity = "common",
        text = {
            "Your first hit after each dash paralyses the fish for 1 s.",
            "Your first hit after each dash paralyses the fish for 1.5 s.",
            "Your first hit after each dash paralyses the fish 1.5 s and arcs to 2 more for half.",
        } } },
    { "storm_eye", { name = "Eye of the Storm", part = "EYES", family = "LIGHT", rarity = "epic",
        text = {
            "+10% damage for each paralysed fish in the water, up to +60%.",
            "+10% damage for each paralysed fish in the water, up to +80%.",
            "+10% damage per paralysed fish, up to +80%. Paralysis you cause lasts 0.5 s longer.",
        } } },
    { "hive_eye", { name = "Hive Eye", part = "EYES", family = "SPORE", rarity = "common",
        text = {
            "+10% damage for each of your brood alive, up to +40%.",
            "+10% damage for each of your brood alive, up to +60%.",
            "+10% damage per brood alive, up to +60%. Your brood's kills hatch a spore.",
        } } },
    { "puppeteer_eye", { name = "Puppeteer's Eye", part = "EYES", family = "SPORE", rarity = "rare",
        text = {
            "Turned fish bite 50% harder.",
            "Turned fish bite twice as hard.",
            "Turned fish bite twice as hard, and a turned fish's kill turns the fish nearest it.",
        } } },
    { "far_sight", { name = "Far Sight", part = "EYES", family = "INK", rarity = "common",
        text = {
            "Fish more than 300 px from you take 20% more from you.",
            "Fish more than 300 px from you take 30% more from you.",
            "Fish over 300 px away take 30% more and are inked 1 s. Inking hits also ink 2 fish behind.",
        } } },
    { "calm_eye", { name = "Calm Eye", part = "EYES", family = "INK", rarity = "rare",
        text = {
            "With no enemy shot within 150 px of you: +20% damage.",
            "With no enemy shot within 150 px of you: +30% damage.",
            "With no enemy shot within 150 px of you: +30% damage and 20% faster tempo.",
        } } },
    { "chain_focus", { name = "Chain Focus", part = "EYES", family = "BLOOD", rarity = "common",
        text = {
            "+10% damage for every 5 in your kill chain, up to +30%.",
            "+10% damage for every 5 in your kill chain, up to +50%.",
            "+10% damage for every 5 in your chain, up to +50%. Each kill keeps the chain 0.5 s longer.",
        } } },
    { "killers_eye", { name = "Killer's Eye", part = "EYES", family = "BLOOD", rarity = "epic",
        text = {
            "Fish below a third of their health take 40% more from you.",
            "Fish below a third of their health take 60% more from you.",
            "Fish below a third of their health take 60% more; killing one gives back 10% of a dash.",
        } } },
    { "pearl_eye", { name = "Pearl Eye", part = "EYES", family = "SHELL", rarity = "common",
        text = {
            "+10% damage for each shell you have loaded.",
            "+20% damage for each shell you have loaded.",
            "+20% damage per shell loaded. Firing your last shell wipes the shots within 150 px.",
        } } },
    { "bastion_eye", { name = "Bastion", part = "EYES", family = "SHELL", rarity = "rare",
        text = {
            "Keep still for 1 s: enemy shots reaching 50 px of you are swallowed; every 4 load a shell.",
            "Keep still for 1 s: enemy shots reaching 50 px of you are swallowed; every 3 load a shell.",
            "Keep still for 1 s: enemy shots reaching 70 px of you are swallowed; every 3 load a shell.",
        } } },
    -- The Belly.
    { "toxic_carcass", { name = "Toxic Carcass", part = "BELLY", family = "VENOM", rarity = "common",
        text = {
            "A poisoned fish that dies leaves a venom cloud for 2 s: fish in it gain a stack a second.",
            "A poisoned fish that dies leaves a venom cloud for 3 s: fish in it gain a stack a second.",
            "A poisoned fish that dies leaves a wide venom cloud for 3 s: a stack a second in it.",
        } } },
    { "bile_sac", { name = "Bile Sac", part = "BELLY", family = "VENOM", rarity = "rare",
        text = {
            "Every 10 meat you eat, your next 3 hits add 3 poison stacks each.",
            "Every 10 meat you eat, your next 5 hits add 3 poison stacks each.",
            "Every 10 meat eaten, your next 5 hits add 3 poison stacks, and 1 to fish within 40 px.",
        } } },
    { "digestive_acid", { name = "Digestive Acid", part = "BELLY", family = "ACID", rarity = "common",
        text = {
            "Kills corrode the fish within 50 px 1 stack.",
            "Kills corrode the fish within 50 px 2 stacks.",
            "Kills corrode fish within 50 px 2 stacks; a corroded fish's kill also splashes them for half.",
        } } },
    { "acid_reflux", { name = "Acid Reflux", part = "BELLY", family = "ACID", rarity = "rare",
        text = {
            "Every 20 meat you eat, you spit acid on the thickest school: 3 corrode stacks and a hit.",
            "Every 15 meat you eat, you spit acid on the thickest school: 3 corrode stacks and a hit.",
            "Every 15 meat eaten, acid lands on the thickest school: 3 stacks, a hit, and a pool for 2 s.",
        } } },
    { "flash_gut", { name = "Flash Gut", part = "BELLY", family = "LIGHT", rarity = "common",
        text = {
            "Kills flash: fish within 50 px are paralysed for 0.3 s.",
            "Kills flash: fish within 70 px are paralysed for 0.3 s.",
            "Kills flash, paralysing fish within 70 px 0.3 s; a flash catching 3 arcs to 1 more.",
        } } },
    { "lure_gut", { name = "Lure Gut", part = "BELLY", family = "LIGHT", rarity = "rare",
        text = {
            "Every 10 meat eaten grows a hunting lure for 6 s that bites what it touches; 3 at most.",
            "Every 10 meat eaten grows a hunting lure for 8 s that bites what it touches; 3 at most.",
            "Every 10 meat eaten grows a hunting lure for 8 s; its bites paralyse fish 0.3 s. 3 at most.",
        } } },
    { "brood_feast", { name = "Brood Feast", part = "BELLY", family = "SPORE", rarity = "common",
        text = {
            "Every 10 meat you eat hatches a hatchling.",
            "Every 8 meat you eat hatches a hatchling.",
            "Every 8 meat you eat hatches a hatchling and throws 2 spores.",
        } } },
    { "fruiting_body", { name = "Fruiting Body", part = "BELLY", family = "SPORE", rarity = "epic",
        text = {
            "Every 8th kill grows a fruiting body that bursts 2 s later into 5 spores.",
            "Every 6th kill grows a fruiting body that bursts 2 s later into 5 spores.",
            "Every 6th kill grows a fruiting body that bursts into 5 spores; their kills hatch one more.",
        } } },
    { "snuffing_gut", { name = "Snuffing Gut", part = "BELLY", family = "INK", rarity = "common",
        text = {
            "Kills take the enemy shots within 50 px: each becomes yours.",
            "Kills take the enemy shots within 80 px: each becomes yours.",
            "Kills take the enemy shots within 80 px; every 5 taken give back half a dash.",
        } } },
    { "ink_reserve", { name = "Ink Reserve", part = "BELLY", family = "INK", rarity = "epic",
        text = {
            "Every 25 meat you eat banks a dodge: the next hit on you is a slip, not a crack.",
            "Every 20 meat you eat banks a dodge: the next hit on you is a slip, not a crack.",
            "Every 20 meat banks a dodge: the next hit on you is a slip, and inks fish near you.",
        } } },
    { "blood_trail", { name = "Blood Trail", part = "BELLY", family = "BLOOD", rarity = "common",
        text = {
            "Damage left over from a kill carries to the nearest fish within 100 px.",
            "Damage left over from a kill carries to the nearest fish within 150 px.",
            "A kill's leftover damage carries to the nearest fish within 150 px and makes it bleed.",
        } } },
    { "glutton", { name = "Glutton", part = "BELLY", family = "BLOOD", rarity = "rare",
        text = {
            "Every 10th kill in a chain drops 2 more meat.",
            "Every 10th kill in a chain drops 3 more meat.",
            "Every 10th kill in a chain drops 3 more meat and keeps the chain 0.5 s longer.",
        } } },
    { "calcified_gut", { name = "Calcified Gut", part = "BELLY", family = "SHELL", rarity = "common",
        text = {
            "Every 50 meat you eat loads a shell.",
            "Every 35 meat you eat loads a shell.",
            "Every 35 meat eaten loads a shell; with 3 loaded, kills throw 2 bone splinters.",
        } } },
    { "bone_feast", { name = "Bone Feast", part = "BELLY", family = "SHELL", rarity = "rare",
        text = {
            "Killing an elite regrows a chitin layer, once a wave.",
            "Killing an elite regrows a chitin layer, twice a wave.",
            "Killing an elite regrows a chitin layer, twice a wave, and loads a shell.",
        } } },
    -- The Hide.
    { "weeping_hide", { name = "Weeping Hide", part = "HIDE", family = "VENOM", rarity = "common",
        text = {
            "For 3 s after a crack, fish within 80 px of you gain a poison stack every 0.5 s.",
            "For 5 s after a crack, fish within 80 px of you gain a poison stack every 0.5 s.",
            "For 5 s after a crack, fish within 120 px of you gain a poison stack every 0.5 s.",
        } } },
    { "puffer_hide", { name = "Puffer Hide", part = "HIDE", family = "VENOM", rarity = "rare",
        text = {
            "A crack puffs you up for 3 s: fish touching you gain 4 poison stacks and take a hit.",
            "A crack puffs you up for 5 s: fish touching you gain 4 poison stacks and take a hit.",
            "A crack puffs you up for 5 s: fish touching you gain 6 poison stacks and take a hit.",
        } } },
    { "acid_blood", { name = "Acid Blood", part = "HIDE", family = "ACID", rarity = "common",
        text = {
            "A crack bleeds acid: a pool 120 px wide for 4 s, corroding 1 stack a second.",
            "A crack bleeds acid: a pool 120 px wide for 6 s, corroding 1 stack a second.",
            "A crack bleeds an acid pool 120 px wide for 6 s that corrodes and burns for half.",
        } } },
    { "seeping_hide", { name = "Seeping Hide", part = "HIDE", family = "ACID", rarity = "rare",
        text = {
            "While you're missing a chitin layer, your hits corrode 1 more stack.",
            "While you're missing a chitin layer, your hits corrode 2 more stacks.",
            "While missing a chitin layer, your hits corrode 2 more stacks, lasting 6 s.",
        } } },
    { "charged_hide", { name = "Charged Hide", part = "HIDE", family = "LIGHT", rarity = "common",
        text = {
            "For 4 s after a crack, your hits arc to 1 fish nearby for half damage.",
            "For 6 s after a crack, your hits arc to 1 fish nearby for half damage.",
            "For 6 s after a crack, your hits arc to 2 fish in a row for half damage.",
        } } },
    { "lightning_rod", { name = "Lightning Rod", part = "HIDE", family = "LIGHT", rarity = "epic",
        text = {
            "A crack strikes the 5 fish nearest you with lightning for double damage.",
            "A crack strikes the 8 fish nearest you with lightning for double damage.",
            "A crack strikes the 8 fish nearest you for double damage, paralysing them 1 s.",
        } } },
    { "mould_hide", { name = "Mould Hide", part = "HIDE", family = "SPORE", rarity = "common",
        text = {
            "While you're missing a chitin layer, a spore leaves you every 2 s.",
            "While you're missing a chitin layer, a spore leaves you every 1.5 s.",
            "While you're missing a chitin layer, 2 spores leave you every 1.5 s.",
        } } },
    { "mindspore_hide", { name = "Mindspore Hide", part = "HIDE", family = "SPORE", rarity = "rare",
        text = {
            "A crack turns the 3 fish nearest you on their school.",
            "A crack turns the 5 fish nearest you on their school.",
            "A crack turns the 5 fish nearest you; each bursts into a spore when it dies.",
        } } },
    { "smoke_screen", { name = "Smoke Screen", part = "HIDE", family = "INK", rarity = "common",
        text = {
            "A crack inks every fish in the water: they fire on their own school for 2 s.",
            "A crack inks every fish in the water: they fire on their own school for 3 s.",
            "A crack inks every fish: for 3 s they fire on their own school and swim at half speed.",
        } } },
    { "escape_reflex", { name = "Escape Reflex", part = "HIDE", family = "INK", rarity = "rare",
        text = {
            "A crack gives you back a dash.",
            "A crack gives you back two dashes.",
            "A crack gives back two dashes, and your next dash leaves ink that takes enemy shots.",
        } } },
    { "blood_rage", { name = "Blood Rage", part = "HIDE", family = "BLOOD", rarity = "common",
        text = {
            "For 5 s after a crack, +30% damage.",
            "For 8 s after a crack, +30% damage.",
            "For 8 s after a crack, +30% damage, and each kill adds 1 more to your chain.",
        } } },
    { "vengeful_hide", { name = "Vengeful Hide", part = "HIDE", family = "BLOOD", rarity = "epic",
        text = {
            "After a crack, your next 3 dash bites hit three times as hard.",
            "After a crack, your next 5 dash bites hit three times as hard.",
            "After a crack, your next 5 dash bites hit three times as hard and make fish bleed.",
        } } },
    { "shed_skin", { name = "Shed Skin", part = "HIDE", family = "SHELL", rarity = "common",
        text = {
            "A crack loads 2 shells.",
            "A crack loads 3 shells.",
            "A crack loads 3 shells, and you stay untouchable 0.5 s longer.",
        } } },
    { "gulping_hide", { name = "Gulping Hide", part = "HIDE", family = "SHELL", rarity = "rare",
        text = {
            "Every 3 shots a crack wipes load a shell.",
            "Every 2 shots a crack wipes load a shell.",
            "A crack wipes shots twice as far; every 2 it wipes load a shell.",
        } } },
    -- The Heart.
    { "sea_wasp", { name = "Sea Wasp", part = "HEART", family = "VENOM", rarity = "common",
        text = {
            "Every 8 s, venom pulses from you: fish within 140 px gain 3 poison stacks.",
            "Every 8 s, venom pulses from you: fish within 180 px gain 3 poison stacks.",
            "Every 8 s, fish within 180 px gain 3 poison stacks; those at 8 also take a hit.",
        } } },
    { "plague_heart", { name = "Plague Heart", part = "HEART", family = "VENOM", rarity = "rare", like = "vampire_squid",
        text = {
            "Every 10 s, every poisoned fish passes 1 poison stack to its nearest neighbour.",
            "Every 7 s, every poisoned fish passes 1 poison stack to its nearest neighbour.",
            "Every 7 s, every poisoned fish passes 2 poison stacks to its nearest neighbour.",
        } } },
    { "bile_heart", { name = "Bile Heart", part = "HEART", family = "ACID", rarity = "common", like = "hydrothermal_vent",
        text = {
            "Every 8 s, acid spills round you: a pool 140 px wide for 3 s, corroding 1 stack a second.",
            "Every 8 s, acid spills round you: a pool 140 px wide for 4 s, corroding 1 stack a second.",
            "Every 8 s, an acid pool 140 px wide spills round you for 4 s, corroding and burning for half.",
        } } },
    { "meltdown", { name = "Meltdown", part = "HEART", family = "ACID", rarity = "epic", like = "acid_rain",
        text = {
            "Every 12 s, each corroded fish takes half your damage for each corrode stack on it.",
            "Every 9 s, each corroded fish takes half your damage for each corrode stack on it.",
            "Every 9 s, each corroded fish takes half your damage per corrode stack, and its stacks refresh.",
        } } },
    { "thunderheart", { name = "Thunderheart", part = "HEART", family = "LIGHT", rarity = "common", like = "flare_gland",
        text = {
            "Every 7 s, lightning strikes the 3 fish nearest you: a hit, and paralysed for 1 s.",
            "Every 7 s, lightning strikes the 5 fish nearest you: a hit, and paralysed for 1 s.",
            "Every 7 s, lightning strikes the 5 fish nearest you, paralysing them 1 s, and arcs on from each.",
        } } },
    { "lighthouse", { name = "Lighthouse", part = "HEART", family = "LIGHT", rarity = "rare", like = "flare_gland",
        text = {
            "Every 10 s, a beam sweeps once round you, hitting each fish it crosses and paralysing it 0.5 s.",
            "Every 8 s, a beam sweeps once round you, hitting each fish it crosses and paralysing it 0.5 s.",
            "Every 8 s, a beam sweeps once round you, hitting each fish it crosses and paralysing it 1 s.",
        } } },
    { "bloom_heart", { name = "Bloom Heart", part = "HEART", family = "SPORE", rarity = "common", like = "spore_storm",
        text = {
            "Every 8 s, a spore bloom bursts at the thickest school: 6 spores.",
            "Every 8 s, a spore bloom bursts at the thickest school: 8 spores.",
            "Every 8 s, a bloom bursts 8 spores at the thickest school; their kills hatch one more.",
        } } },
    { "puppet_heart", { name = "Puppet Heart", part = "HEART", family = "SPORE", rarity = "rare", like = "hatchlings",
        text = {
            "Every 10 s, the healthiest fish within 250 px of you turns on its school.",
            "Every 7 s, the healthiest fish within 250 px of you turns on its school.",
            "Every 7 s, the 2 healthiest fish within 250 px of you turn on their school.",
        } } },
    { "ink_heart", { name = "Ink Heart", part = "HEART", family = "INK", rarity = "common", like = "maelstrom",
        text = {
            "Every 8 s, ink bursts from you: a cloud 160 px across; fish within 160 px are inked 3 s.",
            "Every 8 s, ink bursts from you: a cloud 220 px across; fish within 220 px are inked 3 s.",
            "Every 8 s, ink bursts from you: a cloud 220 px across for 5 s; fish within 220 px inked.",
        } } },
    { "tidal_heart", { name = "Tidal Heart", part = "HEART", family = "INK", rarity = "rare", like = "maelstrom",
        text = {
            "Every 8 s, a dash regrows at once.",
            "Every 6 s, a dash regrows at once.",
            "Every 6 s, a dash regrows at once, and your next dash leaves ink that takes enemy shots.",
        } } },
    { "blood_pulse", { name = "Blood Pulse", part = "HEART", family = "BLOOD", rarity = "common", like = "pounding_heart",
        text = {
            "Every 8 s, fish within 150 px of you bleed 2 stacks.",
            "Every 8 s, fish within 200 px of you bleed 2 stacks.",
            "Every 8 s, fish within 200 px of you bleed 3 stacks.",
        } } },
    { "killing_beat", { name = "Killing Beat", part = "HEART", family = "BLOOD", rarity = "epic", like = "leviathans_call",
        text = {
            "Every 10 s, your next dash bite kills any fish below half its health.",
            "Every 7 s, your next dash bite kills any fish below half its health.",
            "Every 7 s, your next dash bite kills any fish below half its health and adds 3 to the chain.",
        } } },
    { "pearl_heart", { name = "Pearl Heart", part = "HEART", family = "SHELL", rarity = "common", like = "coral_heart",
        text = {
            "Every 15 s, load a shell.",
            "Every 12 s, load a shell.",
            "Every 12 s, load a shell; with 3 loaded, wipe the shots within 150 px instead.",
        } } },
    { "clam_heart", { name = "Clam Heart", part = "HEART", family = "SHELL", rarity = "rare", like = "reef_heart",
        text = {
            "Every 12 s you close your shell for 1 s: untouchable, and each shot that touches you loads a shell.",
            "Every 9 s you close your shell for 1 s: untouchable, and each shot that touches you loads a shell.",
            "Every 9 s you close your shell for 1.5 s: untouchable, and each shot that touches you loads a shell.",
        } } },
    -- The Crest: keystones.
    { "blight", { name = "Blight", part = "CREST", family = "VENOM", rarity = "keystone", keystone = true,
        text = {
            "Poison stacks to 20 instead of 8.",
            "Poison stacks to 20 instead of 8, and lasts 2 s longer.",
            "Poison stacks to 20 and lasts 2 s longer; a fish reaching 20 spreads 5 within 80 px.",
        } } },
    { "toxic_bloom", { name = "Toxic Bloom", part = "CREST", family = "VENOM", rarity = "keystone", keystone = true,
        text = {
            "A fish reaching 8 poison stacks bursts: its poison's damage all at once, and 4 stacks within 80 px.",
            "A fish reaching 8 poison stacks bursts: its poison's damage all at once, and 6 stacks within 80 px.",
            "A fish reaching 8 poison stacks bursts: its poison's damage at once, and 6 stacks within 120 px.",
        } } },
    { "deep_corrosion", { name = "Deep Corrosion", part = "CREST", family = "ACID", rarity = "keystone", keystone = true,
        text = {
            "Corrode stacks to 10 instead of 5.",
            "Corrode stacks to 10 instead of 5, and lasts 6 s.",
            "Corrode stacks to 10 and lasts 6 s; a fish reaching 10 splashes 2 stacks within 60 px.",
        } } },
    { "meltwater", { name = "Meltwater", part = "CREST", family = "ACID", rarity = "keystone", keystone = true,
        text = {
            "Every fish you kill leaves an acid pool for 2 s, corroding 1 stack a second.",
            "Every fish you kill leaves an acid pool for 3 s, corroding 1 stack a second.",
            "Every fish you kill leaves an acid pool for 3 s that corrodes and burns for half.",
        } } },
    { "thunderclap", { name = "Thunderclap", part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true,
        text = {
            "Every 10th hit is a thunderclap: triple damage, and it arcs to 4 fish for half.",
            "Every 8th hit is a thunderclap: triple damage, and it arcs to 4 fish for half.",
            "Every 8th hit is a thunderclap: triple damage, and it arcs to 6 fish for half.",
        } } },
    { "galvanic", { name = "Galvanic", part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true,
        text = {
            "Every hit of your attack paralyses its fish for 0.2 s.",
            "Every hit of your attack paralyses its fish for 0.3 s.",
            "Every hit paralyses its fish 0.3 s, and the fish nearest it too.",
        } } },
    { "spore_queen", { name = "Spore Queen", part = "CREST", family = "SPORE", rarity = "keystone", keystone = true,
        text = {
            "Every fish you kill releases a spore.",
            "Every fish you kill releases 2 spores.",
            "Every fish you kill releases 2 spores; their kills hatch one more.",
        } } },
    { "puppet_master", { name = "Puppet Master", part = "CREST", family = "SPORE", rarity = "keystone", keystone = true,
        text = {
            "Turned fish stay turned until they die.",
            "Turned fish stay turned until they die, and 10% of your hits turn a fish.",
            "Turned fish stay turned; 10% of your hits turn a fish; a turned fish's death turns its nearest.",
        } } },
    { "blackwater", { name = "Blackwater", part = "CREST", family = "INK", rarity = "keystone", keystone = true,
        text = {
            "Enemy shots fly at 70% speed.",
            "Enemy shots fly at 60% speed.",
            "Enemy shots fly at 60% speed, and at 40% within 100 px of you.",
        } } },
    { "smoke_body", { name = "Smoke Body", part = "CREST", family = "INK", rarity = "keystone", keystone = true,
        text = {
            "Fish aim where you were 0.4 s ago.",
            "Fish aim where you were 0.6 s ago.",
            "Fish aim where you were 0.6 s ago, and fish within 150 px of you fire on their own school.",
        } } },
    { "apex_predator", { name = "Apex Predator", part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
        text = {
            "Your dash bites kill any fish below half its health.",
            "Your dash bites kill any fish below 60% of its health.",
            "Dash bites kill any fish below 60% of its health; each such kill gives back a third of a dash.",
        } } },
    { "frenzied_blood", { name = "Bloodlust", part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
        text = {
            "+10% tempo for every 10 in your kill chain, without limit.",
            "+10% tempo for every 5 in your kill chain, without limit.",
            "+10% tempo for every 5 in your chain, and +10% damage for every 10, without limit.",
        } } },
    { "pearl_cannon", { name = "Pearl Cannon", part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
        text = {
            "A shell loads on its own every 4 s.",
            "A shell loads on its own every 3 s.",
            "A shell loads on its own every 3 s; firing one wipes the enemy shots within 100 px.",
        } } },
    { "turtle_shell", { name = "Turtle Shell", part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
        text = {
            "+2 chitin layers, but you swim 20% slower.",
            "+3 chitin layers, but you swim 20% slower.",
            "+3 chitin layers, but you swim 20% slower; a crack shoves fish within 150 px away.",
        } } },
}
for _, e in ipairs(MORE) do
    local id, d = e[1], e[2]
    assert(not Cards.DEFS[id], id)
    d.more = true                                   -- (an expansion card: the tests count them apart)
    Cards.DEFS[id] = d
    local at = #Cards.ORDER + 1
    for i, other in ipairs(Cards.ORDER) do
        if Cards.DEFS[other].part == d.part then at = i + 1 end
    end
    table.insert(Cards.ORDER, at, id)
end

-- The shop's Crest cards (the owner, 2026-12-02: "We need to create more
-- 'crest' cards"; their picks, research/crest-cards.md, local): two a
-- family, bought like any part's (keystones stay the boss's). The crest
-- flashes (common) and the banners (rare, offered from the family's rank 2:
-- needsRank). Their numbers and behaviour: crestfx.lua.
local CREST_SHOP = {
    { "wasp_crest", { name = "Wasp Crest", part = "CREST", family = "VENOM", rarity = "common",
        text = {
            "Every 10th hit flashes your crest: fish within 90 px are poisoned 1 stack.",
            "Every 10th hit flashes your crest: fish within 90 px are poisoned 2 stacks.",
            "Every 10th hit flashes your crest: fish within 130 px are poisoned 3 stacks.",
        } } },
    { "bile_crest", { name = "Bile Crest", part = "CREST", family = "ACID", rarity = "common",
        text = {
            "Every 10th hit flashes your crest: fish within 90 px corrode 1 stack.",
            "Every 10th hit flashes your crest: fish within 90 px corrode 2 stacks.",
            "Every 10th hit flashes your crest: fish within 130 px corrode 2 stacks, and acid pools for 2 s.",
        } } },
    { "lamp_crest", { name = "Lamp Crest", part = "CREST", family = "LIGHT", rarity = "common",
        text = {
            "Every 10th hit flashes your crest: fish within 90 px are paralysed 0.3 s.",
            "Every 10th hit flashes your crest: fish within 90 px are paralysed 0.5 s.",
            "Every 10th hit flashes your crest: fish within 130 px are paralysed 0.5 s; it lights the dark.",
        } } },
    { "puffball_crest", { name = "Puffball Crest", part = "CREST", family = "SPORE", rarity = "common",
        text = {
            "Every 10th hit flashes your crest, releasing a spore that hunts fish.",
            "Every 10th hit flashes your crest, releasing 2 spores that hunt fish.",
            "Every 10th hit flashes your crest, releasing 3 spores; a fish they kill releases one more.",
        } } },
    { "sepia_crest", { name = "Sepia Crest", part = "CREST", family = "INK", rarity = "common",
        text = {
            "Every 10th hit flashes your crest: fish within 90 px are inked.",
            "Every 10th hit flashes your crest: fish within 130 px are inked.",
            "Every 10th hit flashes your crest: fish within 130 px are inked, and an ink cloud forms on you.",
        } } },
    { "red_crest", { name = "Red Crest", part = "CREST", family = "BLOOD", rarity = "common",
        text = {
            "Every 10th hit flashes your crest: fish within 90 px are wounded, bleeding 2 s.",
            "Every 10th hit flashes your crest: fish within 90 px are wounded, bleeding 3 s.",
            "Every 10th hit flashes your crest: fish within 130 px bleed 3 s, and your chain's timer refills.",
        } } },
    { "pearl_crest", { name = "Pearl Crest", part = "CREST", family = "SHELL", rarity = "common",
        text = {
            "Every 10th hit flashes your crest, swallowing the enemy shots within 60 px of you.",
            "Every 10th hit flashes your crest, swallowing the enemy shots within 90 px of you.",
            "Every 10th hit flashes your crest, swallowing shots within 90 px of you; each one loads a shell.",
        } } },
    { "venom_banner", { name = "Venom Banner", part = "CREST", family = "VENOM", rarity = "rare", needsRank = 2,
        text = {
            "Venom's rank 2, Virulence: poison stacks 4 higher instead of 2.",
            "Virulence stacks 4 higher; rank 4, Contagion: a dying fish passes all its poison, not half.",
            "Virulence 4 higher, Contagion passes all, and rank 6, Plague Carrier: poison spreads every 1 s, not 2.",
        } } },
    { "acid_banner", { name = "Acid Banner", part = "CREST", family = "ACID", rarity = "rare", needsRank = 2,
        text = {
            "Acid's rank 2, Corrosive Maw: its pools burn 4 s instead of 2.5.",
            "Maw pools burn 4 s; rank 4, Brittle: the shatter is the whole hit, within 80 px.",
            "Maw pools burn 4 s, Brittle shatters whole within 80 px, and rank 6: pools corrode 2 more stacks.",
        } } },
    { "light_banner", { name = "Light Banner", part = "CREST", family = "LIGHT", rarity = "rare", needsRank = 2,
        text = {
            "Light's rank 2, Abyssal Lantern: +2 lures instead of +1.",
            "Abyssal Lantern +2 lures; rank 4: paralysed fish take 80% more from you, not 50%.",
            "+2 lures, paralysed fish take 80% more, and rank 6, Conduct: a hit paralyses the 2 nearest fish.",
        } } },
    { "spore_banner", { name = "Spore Banner", part = "CREST", family = "SPORE", rarity = "rare", needsRank = 2,
        text = {
            "Spore's rank 2, Spore Mother: spores every 5th kill instead of every 8th.",
            "Spore Mother every 5th kill; rank 4, Seeded: a turned fish bursts into 5 spores, not 3.",
            "Spore Mother every 5th kill, Seeded 5 spores, and rank 6: the first 3 fish each wave turn.",
        } } },
    { "ink_banner", { name = "Ink Banner", part = "CREST", family = "INK", rarity = "rare", needsRank = 2,
        text = {
            "Ink's rank 2, Spilled Ink: the clouds inked fish spill are 50% wider and last 50% longer.",
            "Spills 50% bigger; rank 4, Cover: your first hit after leaving an ink cloud deals double.",
            "Bigger spills, double from cover, and rank 6: a taken shot's ink also inks fish within 40 px.",
        } } },
    { "blood_banner", { name = "Blood Banner", part = "CREST", family = "BLOOD", rarity = "rare", needsRank = 2,
        text = {
            "Blood's rank 2, Blood Frenzy: kill chains last 1.6 s longer instead of 0.8.",
            "Chains last 1.6 s longer; rank 4, Bloodrush: once at 6, the chain never drops below 6.",
            "Chains 1.6 s longer, never below 6, and rank 6: dash bites and the Jaw hit bosses 3x.",
        } } },
    { "shell_banner", { name = "Shell Banner", part = "CREST", family = "SHELL", rarity = "rare", needsRank = 2,
        text = {
            "Shell's rank 2, Living Reef: a crack paralyses fish within 300 px for 2 s.",
            "Living Reef paralyses 2 s within 300 px; rank 4, Coral Crown: a layer every 4th shell, twice a wave.",
            "Reef 2 s in 300 px, Crown every 4th shell twice a wave; rank 6: sent-back shots pierce 3 fish.",
        } } },
}
for _, e in ipairs(CREST_SHOP) do
    local id, d = e[1], e[2]
    assert(not Cards.DEFS[id], id)
    d.crestShop = true                              -- (the shop's Crest: the tests count them apart)
    Cards.DEFS[id] = d
    local at = #Cards.ORDER + 1
    for i, other in ipairs(Cards.ORDER) do
        if Cards.DEFS[other].part == d.part then at = i + 1 end
    end
    table.insert(Cards.ORDER, at, id)
end
-- Borrowed pictures: like's own, or what like borrows.
for _, d in pairs(Cards.DEFS) do
    if d.like and not d.art then
        local L = Cards.DEFS[d.like]
        d.art = L and (L.art or d.like) or nil
    end
end

-- A dash given back, in words ("half a dash"), or as a share of one
-- ("12.5% of a dash") when pct.
local DASH_WORDS = { { 2, "two dashes" }, { 1, "a dash" }, { 3 / 4, "three quarters of a dash" },
    { 1 / 2, "half a dash" }, { 3 / 8, "three eighths of a dash" }, { 1 / 3, "a third of a dash" },
    { 1 / 4, "a quarter of a dash" }, { 1 / 6, "a sixth of a dash" }, { 1 / 8, "an eighth of a dash" } }
function Cards.dashWords(d, pct)
    if not pct then
        for _, w in ipairs(DASH_WORDS) do if math.abs(w[1] - d) < 1e-9 then return w[2] end end
    end
    local p = d * 100
    local whole = math.floor(p + 0.5)
    return ((math.abs(p - whole) < 1e-9) and tostring(whole) or string.format("%.1f", p)) .. "% of a dash"
end

-- A creature's own lines on the cards that give dash back (the owner,
-- 2026-12-05: the Tiger's refunds are worth half, and its cards say so).
-- Each tier's line has %s where the dash given back goes (a literal % is
-- %%), with that tier's dash at full worth and "pct" when it reads as a
-- share; a tier left out keeps the card's own line. The figure is that dash
-- times the creature's refundShare (creatures.lua), the number the rule
-- uses too (cardfx.lua CardFx.refundShare), so the two cannot drift apart.
-- (refundOnly[creature]: lines made here for a card with none of its own
-- for it; pool.lua's first-pick guarantee reads only a card's own.)
Cards.REFUND_LINES = {
    harpoon_eel = {
        escape_reflex = { { "A crack gives you back %s.", 1 }, { "A crack gives you back %s.", 2 },
            { "A crack gives back %s, and your next dash leaves ink that takes enemy shots.", 2 } },
        hunters_lunge = { { "A dash bite on a wounded fish gives back %s, once a dash.", 1 / 3 },
            { "A dash bite on a wounded fish gives back %s, once a dash.", 1 / 2 },
            { "Once a dash, biting a wounded fish gives back %s and adds 1 to the chain.", 1 / 2 } },
        razor_fins = { [3] = { "Your dash bites every fish within 55 px of its path. Each bite kill gives back %s.", 0.25, "pct" } },
        slip_skin = { { "A slip (a dash through an enemy shot) gives back %s.", 1 / 2 }, { "A slip gives back %s.", 3 / 4 },
            { "A slip gives back %s, inks fish within 120 px and leaves an ink cloud.", 3 / 4 } },
        blood_oath = { [3] = { "A crack keeps your chain and wounds fish within 300 px. For 3 s, bite kills refund %s.", 1 } },
        pounding_heart = { [3] = { "Every 5 s your heart pounds; a dash bite within a second hits triple and gives back %s.", 1 } },
        killers_eye = { [3] = { "Fish below a third of their health take 60%% more; killing one gives back %s.", 0.1, "pct" } },
        apex_predator = { [3] = { "Dash bites kill any fish below 60%% of its health; each such kill gives back %s.", 1 / 3 } },
        shroud_spit = { [3] = { "Hits take the enemy shots within 50 px of the fish; each one taken gives back %s.", 0.05, "pct" } },
        snuffing_gut = { [3] = { "Kills take the enemy shots within 80 px; every 5 taken give back %s.", 1 / 2 } },
        barracuda_fang = { { "A dash that bites 3 fish gives back %s.", 1 }, { "A dash that bites 2 fish gives back %s.", 1 },
            { "A dash that bites 2 fish gives back %s. Its bite kills add 2 each to your chain.", 1 } },
        tidal_heart = { { "Every 8 s, %s regrows at once.", 1 }, { "Every 6 s, %s regrows at once.", 1 },
            { "Every 6 s, %s regrows at once, and your next dash leaves ink that takes enemy shots.", 1 } },
        rebound = { { "A bite that hits nothing gives back %s.", 0.3, "pct" }, { "A bite that hits nothing gives back %s.", 0.6, "pct" },
            { "A bite that hits nothing gives back %s, and your next bite hits 30%% harder.", 0.6, "pct" } },
    },
}
do
    local Creatures = require("creatures")
    for c, cards in pairs(Cards.REFUND_LINES) do
        local share = Creatures.DEFS[c].refundShare or 1
        for id, lines in pairs(cards) do
            local d = assert(Cards.DEFS[id], id)
            local own = (d.alt and d.alt[c]) or d.text
            local out = {}
            for k = 1, 3 do
                local L = lines[k]
                out[k] = L and string.format(L[1], Cards.dashWords(L[2] * share, L[3] == "pct")) or own[k]
            end
            if not (d.alt and d.alt[c]) then
                d.refundOnly = d.refundOnly or {}
                d.refundOnly[c] = true
            end
            d.alt = d.alt or {}
            d.alt[c] = out
        end
    end
end

-- A card's tier in a run's items table: 0 when not grown. (This and the
-- variants were items.lua's, retired with the old card set, D11.)
function Cards.tier(items, id)
    local v = items and items[id]
    if v == true then return 1 end
    return v or 0
end

-- The variants (pool.lua rollVariant), each a stat buff while its card is
-- grown, or a job (the owner's picks, 2026-12-02: Abyssal kept, Glowing and
-- Nacre "just stat buffs"; then Iridescent's double count back, "I liked
-- that"): a Glowing card +20% damage, a Nacre one +1 chitin layer
-- (Cards.variantMods); an Iridescent one counts twice toward its family's
-- rank (families.lua); an Abyssal one takes no place in its body part
-- (body.lua). They no longer strengthen the card itself or raise its tier.
-- The names are deep-sea ones (the owner, 2026-11-30); the keys stay, for
-- saves and badges.
Cards.VARIANTS = {
    shiny = { name = "GLOWING", rank = 1, damage = 0.20, job = "+20% damage while it's grown", short = "+20% damage" },
    foil = { name = "NACRE", rank = 2, chitin = 1, job = "+1 chitin layer while it's grown", short = "+1 chitin layer" },
    holo = { name = "IRIDESCENT", rank = 3, doubleRank = true, job = "it counts twice toward its family's rank",
        short = "counts twice for its family" },
    negative = { name = "ABYSSAL", rank = 4, noSlot = true, job = "it grows an extra slot in its body part",
        short = "an extra slot" },
}
Cards.VARIANT_ORDER = { "shiny", "foil", "holo", "negative" }

-- How much stronger a grown card is: 1 (a variant no longer strengthens the
-- card itself; kept for the cards that ask).
function Cards.power(state, id) return 1 end

-- The variants' stat buffs, from the cards grown now (game.lua upgradeMods).
function Cards.variantMods(state)
    local dmg, chitin = 0, 0
    for id, v in pairs(state.variants or {}) do
        local V = Cards.VARIANTS[v]
        if V and Cards.tier(state.items, id) > 0 then
            dmg, chitin = dmg + (V.damage or 0), chitin + (V.chitin or 0)
        end
    end
    local out = {}
    if dmg > 0 then out[#out + 1] = { stat = "damageBonus", add = dmg } end      -- (adds, the damage law)
    if chitin > 0 then out[#out + 1] = { stat = "shieldMax", add = chitin } end
    return out
end

return Cards
