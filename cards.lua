-- Reef Reaper -- the card set (the UI and item overhaul, phase D). Pure data.
--
-- 106 part cards: 12 for each of the eight open parts and 10 keystones in
-- the Crest, drafted from the engine and reviewed by the owner, part by part
-- (2026-11-30: research/card-set.md, local, with their answers). Generated
-- once from that draft by research/card-set-to-lua.py, with the owner's
-- answers applied ("paralyse" everywhere; inked fish can't aim at you, since 2026-12-01 they fire on their own school; damage
-- in 10% steps, per-stack ramps 10% a stack); kept by hand from here on.
--
-- A card: part (body.lua); family and, for a bridge, its second; rarity
-- (common, rare, epic, keystone); creatures (nil: all six; else the ids it
-- is for); requires (brood, paralyse, corrode, poison: a card that needs
-- another source to work); art, an old card whose icon and picture it
-- borrows until its own are drawn. Its words are in lang/en.lua: its name
-- "card.<id>.name", its text a tier "card.<id>.text.<1-3>", and a
-- creature's own text "card.<id>.alt.<creature>.<1-3>" (pool.lua Pool.name
-- and Pool.text). A card that returns under an old name keeps its old id
-- (its art and saves follow it).

local Lang = require("lang")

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
        part = "MAW", family = "VENOM", rarity = "common",
    },
    caustic_spit = {
        part = "MAW", family = "ACID", rarity = "common",
    },
    numbing_spit = {
        part = "MAW", family = "LIGHT", rarity = "common",
    },
    mindrot = {
        part = "MAW", family = "SPORE", rarity = "rare",
        -- (A chance on any hit, the owner's pick, 2026-12-02: "every 4th hit on
        -- the same fish" rarely came, the fish dead first.)
    },
    sepia_spit = {
        part = "MAW", family = "INK", rarity = "common",
    },
    rending_teeth = {
        part = "MAW", family = "BLOOD", rarity = "common",
    },
    nacre_throat = {
        creatures = { "spitfin", "harpoon_eel", "glass_medusa", "deepshell", "anglerfish" },
        part = "MAW", family = "SHELL", rarity = "epic",
    },
    thrashing_jaw = {
        part = "MAW", family = "BLOOD", rarity = "epic",
        creatures = { "moray", "harpoon_eel" },
    },
    cold_light = {
        part = "MAW", family = "LIGHT", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
    },
    bone_crusher = {
        part = "MAW", family = "SHELL", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
    },
    jaw_volley = {
        part = "MAW", family = "SPORE", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
    },
    gastric_jaw = {
        part = "MAW", family = "ACID", rarity = "rare",
        creatures = { "moray", "harpoon_eel" },
    },
    pierce = {
        part = "SPINE", family = "ACID", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
    },
    acid_jet = {
        part = "SPINE", family = "ACID", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell", "anglerfish" },
    },
    arc_nerve = {
        part = "SPINE", family = "LIGHT", rarity = "rare",
    },
    shock_coil = {
        part = "SPINE", family = "LIGHT", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell", "anglerfish" },
    },
    spread = {
        part = "SPINE", family = "SPORE", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
        -- (A new effect, the owner's pick, 2026-12-04: the Maws make the fan
        -- now, a glob a Maw card; cardfx.lua CardFx.sac.)
    },
    sporing_glow = {
        part = "SPINE", family = "SPORE", rarity = "common",
        creatures = { "anglerfish" },
    },
    ghostwater = {
        part = "SPINE", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "harpoon_eel" },
    },
    tidal_glow = {
        part = "SPINE", family = "INK", rarity = "common",
        creatures = { "anglerfish" },
    },
    rebound = {
        part = "SPINE", family = "SHELL", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
    },
    spine_burst = {
        part = "SPINE", family = "SHELL", rarity = "epic",
        shot = true,                       -- (a shot type: a run grows one at most, pool.lua)
        creatures = { "spitfin", "glass_medusa", "deepshell" },
    },
    reel_line = {
        part = "SPINE", family = "BLOOD", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
    },
    nettle_burst = {
        part = "SPINE", family = "VENOM", rarity = "common",
    },
    barbed_fins = {
        part = "FINS", family = "VENOM", rarity = "common",
    },
    acid_wake = {
        part = "FINS", family = "ACID", rarity = "common",
    },
    glow_decoy = {
        part = "FINS", family = "LIGHT", rarity = "rare",
    },
    charged_fins = {
        part = "FINS", family = "LIGHT", rarity = "rare",
    },
    spore_puff = {
        part = "FINS", family = "SPORE", rarity = "common",
    },
    roe_drop = {
        part = "FINS", family = "SPORE", rarity = "rare",
    },
    ink_gland = {
        part = "FINS", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "moray", "harpoon_eel", "anglerfish" },
    },
    slip_skin = {
        part = "FINS", family = "INK", rarity = "rare",
    },
    razor_fins = {
        part = "FINS", family = "BLOOD", rarity = "epic",
    },
    barracuda_fang = {
        part = "FINS", family = "BLOOD", rarity = "common",
    },
    pearl_gullet = {
        part = "FINS", family = "SHELL", bridge = "ACID", rarity = "epic",
    },
    quill_trail = {
        part = "FINS", family = "SHELL", rarity = "common",
    },
    stinging_cells = {
        part = "GILLS", family = "VENOM", rarity = "common",
    },
    jellyfish_halo = {
        part = "GILLS", family = "VENOM", bridge = "LIGHT", rarity = "rare",
    },
    remora = {
        part = "GILLS", family = "ACID", rarity = "common",
    },
    acid_bubbles = {
        part = "GILLS", family = "ACID", rarity = "common",
    },
    lantern_bulb = {
        part = "GILLS", family = "LIGHT", bridge = "SPORE", rarity = "epic",
    },
    bait_ball = {
        part = "GILLS", family = "SPORE", rarity = "common",
    },
    pilot_fish = {
        part = "GILLS", family = "SHELL", rarity = "common",
    },
    bone_shards = {
        part = "GILLS", family = "SHELL", rarity = "rare",
    },
    ink_veil = {
        part = "GILLS", family = "INK", rarity = "common",
    },
    shadow_twin = {
        part = "GILLS", family = "INK", rarity = "rare",
    },
    leech_tendrils = {
        part = "GILLS", family = "BLOOD", rarity = "common",
    },
    pack_hunter = {
        part = "GILLS", family = "BLOOD", rarity = "epic",
    },
    stonefish_gaze = {
        part = "EYES", family = "VENOM", rarity = "rare",
        requires = "poison",
    },
    fever_sight = {
        part = "EYES", family = "VENOM", rarity = "common",
        requires = "poison",
    },
    giants_bane = {
        part = "EYES", family = "ACID", rarity = "rare",
    },
    shock_reflex = {
        part = "EYES", family = "LIGHT", rarity = "common",
        requires = "paralyse",
    },
    predators_eye = {
        part = "EYES", family = "LIGHT", rarity = "epic",
    },
    brood_eye = {
        part = "EYES", family = "SPORE", rarity = "rare",
        requires = "brood",
    },
    ambush = {
        part = "EYES", family = "INK", rarity = "common",
    },
    slipstream = {
        part = "EYES", family = "INK", rarity = "rare",
    },
    wounded_prey = {
        part = "EYES", family = "BLOOD", rarity = "common",
    },
    heart_of_the_eaten = {
        part = "EYES", family = "BLOOD", rarity = "epic",
    },
    nautilus_eye = {
        part = "EYES", family = "SHELL", rarity = "rare",
    },
    still_water = {
        part = "EYES", family = "SHELL", rarity = "common",
    },
    red_tide_vial = {
        part = "BELLY", family = "VENOM", rarity = "common",
        requires = "poison",
    },
    death_bloom = {
        part = "BELLY", family = "VENOM", rarity = "epic",
    },
    acid_bloat = {
        part = "BELLY", family = "ACID", rarity = "common",
        requires = "corrode",
    },
    storm_gut = {
        part = "BELLY", family = "LIGHT", rarity = "epic",
    },
    rupture_cysts = {
        part = "BELLY", family = "SPORE", rarity = "rare",
    },
    carrion_lice = {
        part = "BELLY", family = "SPORE", rarity = "common",
    },
    ink_gut = {
        part = "BELLY", family = "INK", rarity = "common",
    },
    ink_bladder = {
        part = "BELLY", family = "INK", rarity = "rare",
    },
    predator_scent = {
        part = "BELLY", family = "BLOOD", rarity = "common",
    },
    feeding_frenzy = {
        part = "BELLY", family = "BLOOD", rarity = "common",
    },
    shrapnel_bones = {
        part = "BELLY", family = "SHELL", rarity = "common",
    },
    leech_barb = {
        part = "BELLY", family = "SHELL", rarity = "rare",
    },
    toxic_hide = {
        part = "HIDE", family = "VENOM", rarity = "common",
    },
    fevered_hide = {
        part = "HIDE", family = "VENOM", rarity = "rare",
        requires = "poison",
    },
    caustic_hide = {
        part = "HIDE", family = "ACID", rarity = "common",
    },
    static_hide = {
        part = "HIDE", family = "LIGHT", rarity = "common",
    },
    brood_hide = {
        part = "HIDE", family = "SPORE", rarity = "common",
    },
    husk_pod = {
        part = "HIDE", family = "SPORE", rarity = "rare",
    },
    evasive = {
        part = "HIDE", family = "INK", rarity = "common",
    },
    cuttle_ghost = {
        part = "HIDE", family = "INK", rarity = "rare",
    },
    last_stand = {
        part = "HIDE", family = "BLOOD", rarity = "rare",
    },
    blood_oath = {
        part = "HIDE", family = "BLOOD", rarity = "epic",
    },
    spined_hide = {
        part = "HIDE", family = "SHELL", rarity = "common",
    },
    nacre_bulwark = {
        part = "HIDE", family = "SHELL", rarity = "epic",
    },
    anemone = {
        part = "HEART", family = "VENOM", rarity = "common",
    },
    vampire_squid = {
        part = "HEART", family = "VENOM", bridge = "INK", rarity = "epic",
    },
    hydrothermal_vent = {
        part = "HEART", family = "ACID", rarity = "common",
    },
    acid_rain = {
        part = "HEART", family = "ACID", rarity = "rare",
    },
    flare_gland = {
        part = "HEART", family = "LIGHT", rarity = "rare",
    },
    leviathans_call = {
        part = "HEART", family = "BLOOD", bridge = "LIGHT", rarity = "epic",
    },
    hatchlings = {
        part = "HEART", family = "SPORE", rarity = "common",
    },
    spore_storm = {
        part = "HEART", family = "SPORE", rarity = "rare",
    },
    maelstrom = {
        part = "HEART", family = "INK", rarity = "epic",
    },
    pounding_heart = {
        part = "HEART", family = "BLOOD", rarity = "rare",
    },
    reef_heart = {
        part = "HEART", family = "SHELL", rarity = "common",
    },
    coral_heart = {
        part = "HEART", family = "SHELL", rarity = "rare",
    },
    pestilence = {
        part = "CREST", family = "VENOM", rarity = "keystone", keystone = true,
    },
    skewer = {
        part = "CREST", family = "ACID", rarity = "keystone", keystone = true,
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" },
    },
    stilling_light = {
        part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true,
    },
    thrall = {
        part = "CREST", family = "SPORE", rarity = "keystone", keystone = true,
    },
    undertow = {
        part = "CREST", family = "INK", rarity = "keystone", keystone = true,
    },
    living_jaw = {
        part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
        creatures = { "moray", "harpoon_eel" },
    },
    endless_hunger = {
        part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true,
    },
    meat_shield = {
        part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
    },
    thornback = {
        part = "CREST", family = "SHELL", rarity = "keystone", keystone = true,
    },
    twin_cannons = {
        part = "CREST", family = nil, rarity = "keystone", keystone = true,
    },
}

-- The card expansion (2026-11-30, the owner: "drastically increase the item
-- variety, adding two more of every kind of body part to every family";
-- research/card-expansion.md, local; their behaviours in cardfx2.lua). Each
-- goes into ORDER after its part's last card, and borrows the pictures of
-- the old card it names in like until its own are drawn (art/QUEUE.md).
local MORE = {
    -- The Maw.
    { "lionfish_barbs", { part = "MAW", family = "VENOM", rarity = "common" } },
    { "cone_dart", { part = "MAW", family = "VENOM", rarity = "rare" } },
    { "acid_drool", { part = "MAW", family = "ACID", rarity = "common" } },
    { "dissolving_spit", { part = "MAW", family = "ACID", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" }, requires = "corrode" } },
    { "static_spit", { part = "MAW", family = "LIGHT", rarity = "common" } },
    { "photophore_spit", { part = "MAW", family = "LIGHT", rarity = "rare" } },
    { "seeding_spit", { part = "MAW", family = "SPORE", rarity = "common" } },
    { "cordyceps_bite", { part = "MAW", family = "SPORE", rarity = "epic" } },
    { "murk_spit", { part = "MAW", family = "INK", rarity = "common" } },
    { "shroud_spit", { part = "MAW", family = "INK", rarity = "rare" } },
    { "serrated_teeth", { part = "MAW", family = "BLOOD", rarity = "common" } },
    { "gutting_bite", { part = "MAW", family = "BLOOD", rarity = "epic" } },
    { "pearl_spit", { part = "MAW", family = "SHELL", rarity = "common" } },
    { "clam_lip", { part = "MAW", family = "SHELL", rarity = "rare" } },
    -- The Spine.
    { "venom_streamers", { part = "SPINE", family = "VENOM", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "venom_darts", { part = "SPINE", family = "VENOM", rarity = "rare" } },
    { "acid_lance", { part = "SPINE", family = "ACID", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" } } },
    { "bursting_globs", { part = "SPINE", family = "ACID", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" } } },
    { "static_wake", { part = "SPINE", family = "LIGHT", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "flash_bulbs", { part = "SPINE", family = "LIGHT", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel", "moray" } } },
    { "seeking_spit", { part = "SPINE", family = "SPORE", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell" } } },
    { "budding_globs", { part = "SPINE", family = "SPORE", rarity = "epic",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "siphon_spout", { part = "SPINE", family = "INK", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell" } } },
    { "ink_lines", { part = "SPINE", family = "INK", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "bloodhound", { part = "SPINE", family = "BLOOD", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "lamprey_globs", { part = "SPINE", family = "BLOOD", rarity = "epic",
        creatures = { "spitfin", "glass_medusa", "deepshell" } } },
    { "heavy_pearls", { part = "SPINE", family = "SHELL", rarity = "common",
        creatures = { "spitfin", "glass_medusa", "deepshell", "harpoon_eel" } } },
    { "orbit_pearls", { part = "SPINE", family = "SHELL", rarity = "rare",
        creatures = { "spitfin", "glass_medusa", "deepshell" } } },
    -- The Fins.
    { "nettle_wake", { part = "FINS", family = "VENOM", rarity = "common" } },
    { "venom_flare", { part = "FINS", family = "VENOM", rarity = "rare" } },
    { "jet_spray", { part = "FINS", family = "ACID", rarity = "common" } },
    { "melting_fins", { part = "FINS", family = "ACID", rarity = "rare" } },
    { "spark_trail", { part = "FINS", family = "LIGHT", rarity = "common" } },
    { "storm_dash", { part = "FINS", family = "LIGHT", rarity = "rare" } },
    { "seed_pod", { part = "FINS", family = "SPORE", rarity = "common" } },
    { "spawning_run", { part = "FINS", family = "SPORE", rarity = "epic" } },
    { "ink_trail", { part = "FINS", family = "INK", rarity = "common" } },
    { "phantom_fins", { part = "FINS", family = "INK", rarity = "rare" } },
    { "hunters_lunge", { part = "FINS", family = "BLOOD", rarity = "common" } },
    { "tearing_fins", { part = "FINS", family = "BLOOD", rarity = "rare" } },
    { "pearl_bite", { part = "FINS", family = "SHELL", rarity = "common" } },
    { "coral_wake", { part = "FINS", family = "SHELL", rarity = "epic" } },
    -- The Gills.
    { "urchin", { part = "GILLS", family = "VENOM", rarity = "common" } },
    { "pufferfish", { part = "GILLS", family = "VENOM", rarity = "rare" } },
    { "acid_mist", { part = "GILLS", family = "ACID", rarity = "common" } },
    { "sea_cucumber", { part = "GILLS", family = "ACID", rarity = "rare" } },
    { "firefly_squid", { part = "GILLS", family = "LIGHT", rarity = "common" } },
    { "light_ring", { part = "GILLS", family = "LIGHT", rarity = "epic" } },
    { "polyp_ring", { part = "GILLS", family = "SPORE", rarity = "common" } },
    { "egg_clutch", { part = "GILLS", family = "SPORE", rarity = "rare" } },
    { "ink_halo", { part = "GILLS", family = "INK", rarity = "common" } },
    { "sea_hare", { part = "GILLS", family = "INK", rarity = "rare" } },
    { "lampreys", { part = "GILLS", family = "BLOOD", rarity = "common" } },
    { "cookiecutter", { part = "GILLS", family = "BLOOD", rarity = "rare" } },
    { "pearl_orbit", { part = "GILLS", family = "SHELL", rarity = "common" } },
    { "sea_turtle", { part = "GILLS", family = "SHELL", rarity = "epic" } },
    -- The Eyes.
    { "necrotic_eye", { part = "EYES", family = "VENOM", rarity = "common" } },
    { "lurking_eye", { part = "EYES", family = "VENOM", rarity = "rare" } },
    { "weak_point", { part = "EYES", family = "ACID", rarity = "common" } },
    { "etchers_eye", { part = "EYES", family = "ACID", rarity = "rare" } },
    { "flash_eye", { part = "EYES", family = "LIGHT", rarity = "common" } },
    { "storm_eye", { part = "EYES", family = "LIGHT", rarity = "epic" } },
    { "hive_eye", { part = "EYES", family = "SPORE", rarity = "common" } },
    { "puppeteer_eye", { part = "EYES", family = "SPORE", rarity = "rare" } },
    { "far_sight", { part = "EYES", family = "INK", rarity = "common" } },
    { "calm_eye", { part = "EYES", family = "INK", rarity = "rare" } },
    { "chain_focus", { part = "EYES", family = "BLOOD", rarity = "common" } },
    { "killers_eye", { part = "EYES", family = "BLOOD", rarity = "epic" } },
    { "pearl_eye", { part = "EYES", family = "SHELL", rarity = "common" } },
    { "bastion_eye", { part = "EYES", family = "SHELL", rarity = "rare" } },
    -- The Belly.
    { "toxic_carcass", { part = "BELLY", family = "VENOM", rarity = "common" } },
    { "bile_sac", { part = "BELLY", family = "VENOM", rarity = "rare" } },
    { "digestive_acid", { part = "BELLY", family = "ACID", rarity = "common" } },
    { "acid_reflux", { part = "BELLY", family = "ACID", rarity = "rare" } },
    { "flash_gut", { part = "BELLY", family = "LIGHT", rarity = "common" } },
    { "lure_gut", { part = "BELLY", family = "LIGHT", rarity = "rare" } },
    { "brood_feast", { part = "BELLY", family = "SPORE", rarity = "common" } },
    { "fruiting_body", { part = "BELLY", family = "SPORE", rarity = "epic" } },
    { "snuffing_gut", { part = "BELLY", family = "INK", rarity = "common" } },
    { "ink_reserve", { part = "BELLY", family = "INK", rarity = "epic" } },
    { "blood_trail", { part = "BELLY", family = "BLOOD", rarity = "common" } },
    { "glutton", { part = "BELLY", family = "BLOOD", rarity = "rare" } },
    { "calcified_gut", { part = "BELLY", family = "SHELL", rarity = "common" } },
    { "bone_feast", { part = "BELLY", family = "SHELL", rarity = "rare" } },
    -- The Hide.
    { "weeping_hide", { part = "HIDE", family = "VENOM", rarity = "common" } },
    { "puffer_hide", { part = "HIDE", family = "VENOM", rarity = "rare" } },
    { "acid_blood", { part = "HIDE", family = "ACID", rarity = "common" } },
    { "seeping_hide", { part = "HIDE", family = "ACID", rarity = "rare" } },
    { "charged_hide", { part = "HIDE", family = "LIGHT", rarity = "common" } },
    { "lightning_rod", { part = "HIDE", family = "LIGHT", rarity = "epic" } },
    { "mould_hide", { part = "HIDE", family = "SPORE", rarity = "common" } },
    { "mindspore_hide", { part = "HIDE", family = "SPORE", rarity = "rare" } },
    { "smoke_screen", { part = "HIDE", family = "INK", rarity = "common" } },
    { "escape_reflex", { part = "HIDE", family = "INK", rarity = "rare" } },
    { "blood_rage", { part = "HIDE", family = "BLOOD", rarity = "common" } },
    { "vengeful_hide", { part = "HIDE", family = "BLOOD", rarity = "epic" } },
    { "shed_skin", { part = "HIDE", family = "SHELL", rarity = "common" } },
    { "gulping_hide", { part = "HIDE", family = "SHELL", rarity = "rare" } },
    -- The Heart.
    { "sea_wasp", { part = "HEART", family = "VENOM", rarity = "common" } },
    { "plague_heart", { part = "HEART", family = "VENOM", rarity = "rare" } },
    { "bile_heart", { part = "HEART", family = "ACID", rarity = "common" } },
    { "meltdown", { part = "HEART", family = "ACID", rarity = "epic" } },
    { "thunderheart", { part = "HEART", family = "LIGHT", rarity = "common" } },
    { "lighthouse", { part = "HEART", family = "LIGHT", rarity = "rare" } },
    { "bloom_heart", { part = "HEART", family = "SPORE", rarity = "common" } },
    { "puppet_heart", { part = "HEART", family = "SPORE", rarity = "rare" } },
    { "ink_heart", { part = "HEART", family = "INK", rarity = "common" } },
    { "tidal_heart", { part = "HEART", family = "INK", rarity = "rare" } },
    { "blood_pulse", { part = "HEART", family = "BLOOD", rarity = "common" } },
    { "killing_beat", { part = "HEART", family = "BLOOD", rarity = "epic" } },
    { "pearl_heart", { part = "HEART", family = "SHELL", rarity = "common" } },
    { "clam_heart", { part = "HEART", family = "SHELL", rarity = "rare" } },
    -- The Crest: keystones.
    { "blight", { part = "CREST", family = "VENOM", rarity = "keystone", keystone = true } },
    { "toxic_bloom", { part = "CREST", family = "VENOM", rarity = "keystone", keystone = true } },
    { "deep_corrosion", { part = "CREST", family = "ACID", rarity = "keystone", keystone = true } },
    { "meltwater", { part = "CREST", family = "ACID", rarity = "keystone", keystone = true } },
    { "thunderclap", { part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true } },
    { "galvanic", { part = "CREST", family = "LIGHT", rarity = "keystone", keystone = true } },
    { "spore_queen", { part = "CREST", family = "SPORE", rarity = "keystone", keystone = true } },
    { "puppet_master", { part = "CREST", family = "SPORE", rarity = "keystone", keystone = true } },
    { "blackwater", { part = "CREST", family = "INK", rarity = "keystone", keystone = true } },
    { "smoke_body", { part = "CREST", family = "INK", rarity = "keystone", keystone = true } },
    { "apex_predator", { part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true } },
    { "frenzied_blood", { part = "CREST", family = "BLOOD", rarity = "keystone", keystone = true } },
    { "pearl_cannon", { part = "CREST", family = "SHELL", rarity = "keystone", keystone = true } },
    { "turtle_shell", { part = "CREST", family = "SHELL", rarity = "keystone", keystone = true } },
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
    { "wasp_crest", { part = "CREST", family = "VENOM", rarity = "common" } },
    { "bile_crest", { part = "CREST", family = "ACID", rarity = "common" } },
    { "lamp_crest", { part = "CREST", family = "LIGHT", rarity = "common" } },
    { "puffball_crest", { part = "CREST", family = "SPORE", rarity = "common" } },
    { "sepia_crest", { part = "CREST", family = "INK", rarity = "common" } },
    { "red_crest", { part = "CREST", family = "BLOOD", rarity = "common" } },
    { "pearl_crest", { part = "CREST", family = "SHELL", rarity = "common" } },
    { "venom_banner", { part = "CREST", family = "VENOM", rarity = "rare", needsRank = 2 } },
    { "acid_banner", { part = "CREST", family = "ACID", rarity = "rare", needsRank = 2 } },
    { "light_banner", { part = "CREST", family = "LIGHT", rarity = "rare", needsRank = 2 } },
    { "spore_banner", { part = "CREST", family = "SPORE", rarity = "rare", needsRank = 2 } },
    { "ink_banner", { part = "CREST", family = "INK", rarity = "rare", needsRank = 2 } },
    { "blood_banner", { part = "CREST", family = "BLOOD", rarity = "rare", needsRank = 2 } },
    { "shell_banner", { part = "CREST", family = "SHELL", rarity = "rare", needsRank = 2 } },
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

-- A dash given back, in words ("half a dash": lang/en.lua "dash.<words>"),
-- or as a share of one ("12.5% of a dash", "dash.share") when pct. say: the
-- lookup (Lang.t, or Lang.english for the rules that read a card's words).
local DASH_WORDS = { { 2, "two" }, { 1, "one" }, { 3 / 4, "three_quarters" }, { 1 / 2, "half" },
    { 3 / 8, "three_eighths" }, { 1 / 3, "third" }, { 1 / 4, "quarter" }, { 1 / 6, "sixth" }, { 1 / 8, "eighth" } }
function Cards.dashWords(d, pct, say)
    say = say or Lang.t
    if not pct then
        for _, w in ipairs(DASH_WORDS) do if math.abs(w[1] - d) < 1e-9 then return say("dash." .. w[2]) end end
    end
    local p = d * 100
    local whole = math.floor(p + 0.5)
    return say("dash.share", { share = (math.abs(p - whole) < 1e-9) and tostring(whole) or string.format("%.1f", p) })
end

-- A creature's own lines on the cards that give dash back (the owner,
-- 2026-12-05: the Tiger's refunds are worth half, and its cards say so).
-- Each tier's line is lang/en.lua "card.<id>.refund.<creature>.<tier>",
-- {dash} where the dash given back goes; here, that tier's dash at full
-- worth, and pct when it reads as a share. A tier left out keeps the card's
-- own line. The figure is that dash times the creature's refundShare
-- (creatures.lua), the number the rule uses too (cardfx.lua
-- CardFx.refundShare), so the two cannot drift apart. (refundOnly
-- [creature]: a card with none of its own text for it, only these lines;
-- pool.lua's first-pick guarantee reads only a card's own.)
Cards.REFUND_LINES = {
    harpoon_eel = {
        escape_reflex = { { dash = 1 }, { dash = 2 },
            { dash = 2 } },
        hunters_lunge = { { dash = 1 / 3 },
            { dash = 1 / 2 },
            { dash = 1 / 2 } },
        razor_fins = { [3] = { dash = 0.25, pct = true } },
        slip_skin = { { dash = 1 / 2 }, { dash = 3 / 4 },
            { dash = 3 / 4 } },
        blood_oath = { [3] = { dash = 1 } },
        pounding_heart = { [3] = { dash = 1 } },
        killers_eye = { [3] = { dash = 0.1, pct = true } },
        apex_predator = { [3] = { dash = 1 / 3 } },
        shroud_spit = { [3] = { dash = 0.05, pct = true } },
        snuffing_gut = { [3] = { dash = 1 / 2 } },
        barracuda_fang = { { dash = 1 }, { dash = 1 },
            { dash = 1 } },
        tidal_heart = { { dash = 1 }, { dash = 1 },
            { dash = 1 } },
        rebound = { { dash = 0.3, pct = true }, { dash = 0.6, pct = true },
            { dash = 0.6, pct = true } },
    },
}
for c, cards in pairs(Cards.REFUND_LINES) do
    for id in pairs(cards) do
        local d = assert(Cards.DEFS[id], id)
        if not Lang.has("card." .. id .. ".alt." .. c .. ".1") then
            d.refundOnly = d.refundOnly or {}
            d.refundOnly[c] = true
        end
    end
end

-- The dash a creature's refund line for card id at tier gives back, in words
-- (its share of the dash), or nil when it has none (say: as Cards.dashWords).
function Cards.refundDash(id, creature, tier, say)
    local L = Cards.REFUND_LINES[creature] and Cards.REFUND_LINES[creature][id]
    L = L and L[tier]
    if not L then return nil end
    local share = require("creatures").DEFS[creature].refundShare or 1
    return Cards.dashWords(L.dash * share, L.pct, say or Lang.t)
end

-- A creature's refund line for card id at tier, filled with its share of the
-- dash, or nil (say: as Cards.dashWords).
function Cards.refundLine(id, creature, tier, say)
    local dash = Cards.refundDash(id, creature, tier, say)
    if not dash then return nil end
    return (say or Lang.t)("card." .. id .. ".refund." .. creature .. "." .. tier, { dash = dash })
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
-- (body.lua). Swapped (the owner, 2026-12-08: "swap the effect of glowing
-- and iridescent. iridescent looks cooler and should be +20% damage"): now
-- an Iridescent card +20% damage, a Glowing one counts twice for its family
-- (Cards.doubles); each keeps its look and its rarity.
-- They no longer strengthen the card itself or raise its tier.
-- The names are deep-sea ones (the owner, 2026-11-30); the keys stay, for
-- saves and badges.
Cards.VARIANTS = {
    shiny = { rank = 1, doubleRank = true },
    foil = { rank = 2, chitin = 1 },
    holo = { rank = 3, damage = 0.20 },
    negative = { rank = 4, noSlot = true },
}

-- A variant's name, and what it does in full and short (lang/en.lua
-- "variant.<key>.*").
function Cards.variantName(v) return Lang.t("variant." .. v .. ".name") end
function Cards.variantJob(v) return Lang.t("variant." .. v .. ".job") end
function Cards.variantShort(v) return Lang.t("variant." .. v .. ".short") end
Cards.VARIANT_ORDER = { "shiny", "foil", "holo", "negative" }

-- Whether a card of variant v counts twice toward its family's rank.
function Cards.doubles(v)
    local V = v and Cards.VARIANTS[v]
    return (V and V.doubleRank) or false
end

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
    if chitin > 0 then out[#out + 1] = { stat = "chitinMax", add = chitin * require("health").LAYER } end   -- (a layer: 10 chitin)
    return out
end

return Cards
