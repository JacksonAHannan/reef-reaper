-- Reef Reaper -- item families (the item overhaul, phase 2:
-- research/item-overhaul.md 4.1, 4.4, 6 and 7; the owner's answers in
-- research/design-review.md, batches 11-13). Pure Lua: no LOVE calls.
--
-- Every item belongs to one family, or to Gut (neutral growth: no family).
-- A few bridge cards count for a second family too (the owner: "a bridge
-- card counts toward both families' ranks"). A family's rank is how many of
-- its cards a run has grown (a holographic card counts twice); at ranks 2, 3
-- and 4 it adds a rule (RANKS; were 2, 4 and 6 until the body's slots made a
-- run hold fewer cards of a family: the owner, 2026-11-30). The ranks replace the old tag sets; the
-- rules that need the fish marks (phase 4) or the evolutions' move into
-- ranks (phase 5) come with those phases.
--
-- Offers draw a family first (pool.lua): the Build card from the families a
-- run holds, the Native card leaning to the creature's two native families,
-- the Wild card from any.

local Families = {}

Families.ORDER = { "VENOM", "ACID", "LIGHT", "SPORE", "INK", "BLOOD", "SHELL" }
Families.GUT = "GUT"

local MEMBERS = {
    VENOM = { "venom_glands", "serrated_tooth", "stinging_cells", "jellyfish_halo", "anemone", "lamprey_mouth",
              "red_tide_vial", "death_bloom", "corrosive_bile", "maddening_toxin", "venom_bulb" },
    ACID  = { "caustic_burst", "acid_jet", "scalding_wake", "remora", "hydrothermal_vent", "heavy_rounds",
              "velocity", "pierce", "bitter_bile", "eel_wave", "giants_bane", "jaw_volley" },
    LIGHT = { "numbing_barbs", "shock_coil", "lantern_bulb", "electric_organ", "flare_gland", "seeker_barbs",
              "arc_nerve", "cold_light", "shock_reflex", "predators_eye", "glow_swarm", "king_esca",
              "storm_lure", "gravity_well" },
    SPORE = { "roe_mortar", "puffer_gland", "burst_bladder", "bait_ball", "hatchlings", "thrall", "spread",
              "rupture_cysts", "spore_pod", "brood_sacs", "detonating_roe", "carrion_lice" },
    INK   = { "ink_gland", "cuttle_decoy", "ink_mines", "evasive", "dying_breath", "maelstrom", "undertow",
              "rapid_fire", "thrusters", "second_stomach", "hollow_bones", "ghostwater", "ambush", "momentum",
              "slipstream", "pinning_barb", "vampire_squid" },
    BLOOD = { "tongue_lash", "rending_teeth", "razor_fins", "death_roll", "leech_tendrils", "pack_hunter",
              "last_stand", "leviathans_call", "living_jaw", "feeding_frenzy", "adrenal_core", "barbed_tongue",
              "heart_of_the_eaten", "eel_coil", "barracuda_fang", "blood_in_the_water", "thrashing_jaw",
              "wounded_prey", "bloodlust", "predator_scent", "twin_jaw", "reel_line", "twin_barbs", "blood_line",
              "blood_frenzy" },
    SHELL = { "spine_burst", "pearl_gullet", "quill_trail", "pilot_fish", "bone_shards", "molt_husk",
              "spined_hide", "reef_heart", "meat_shield", "hull_plating", "plated_hide", "leech_barb",
              "still_water", "rebound", "orbit_eggs", "shrapnel_bones", "close_quarters", "bone_crusher",
              "warding_lights", "siphon" },
    GUT   = { "twin_cannons", "exposed_nerve", "lure_light", "gorge", "tapeworm", "cleaner_shrimp", "fat_reserves" },
}

-- Bridge cards: both of their old tags matter to what they do, so they
-- count toward a second family's rank too.
Families.BRIDGE = {
    corrosive_bile = "ACID",      -- Venom: poisoned fish take more; Acid: it eats them
    death_bloom    = "SPORE",     -- Venom: the school is poisoned; Spore: big fish burst
    jellyfish_halo = "LIGHT",     -- Venom: its jelly stings; Light: it glows and circles
    lantern_bulb   = "SPORE",     -- Light: lures; Spore: the brood they draw in
    pearl_gullet   = "ACID",      -- Shell: swallowed shots; Acid: shells it spits
    ink_mines      = "SPORE",     -- Ink: dash mines; Spore: they burst
}

-- Cards folded into a rank rule: never offered (kept for the Collection
-- and saves). Blood Frenzy is Blood's rank 2.
Families.MERGED = { blood_frenzy = true }

-- Each creature's two native families (the owner: "as proposed").
Families.NATIVE = {
    spitfin = { "ACID", "INK" }, harpoon_eel = { "BLOOD", "INK" }, moray = { "BLOOD", "SHELL" },
    glass_medusa = { "VENOM", "LIGHT" }, deepshell = { "SHELL", "ACID" }, anglerfish = { "LIGHT", "SPORE" },
}
Families.NATIVE_LEAN = 1.5        -- the Native card weighs native families this much more

Families.NAME = { VENOM = "Venom", ACID = "Acid", LIGHT = "Light", SPORE = "Spore", INK = "Ink",
                  BLOOD = "Blood", SHELL = "Shell", GUT = "Gut" }

-- The rank rules built so far: [family][2|4|6] = { name, text }. The rest
-- (research/item-overhaul.md 4.4) need the marks or the evolutions' move.
Families.RANKS = {
    VENOM = {
        [2] = { name = "Virulence", text = "Poison stacks 2 higher." },
        [3] = { name = "Contagion", text = "A poisoned fish that dies passes half its poison to the nearest fish." },
        [4] = { name = "Plague Carrier", text = "Every 2 s, poison spreads from each poisoned fish to a clean neighbour." },
    },
    ACID = {
        [2] = { name = "Corrosive Maw", text = "Your hits splash acid: a wide pool on the fish that burns for 2.5 s." },
    },
    LIGHT = {
        [2] = { name = "Abyssal Lantern", text = "+1 lure, and your lures light the Deep Dark." },
        [3] = { name = "Stunning Light", text = "Paralysed fish take 50% more from you." },
    },
    SPORE = {
        [2] = { name = "Spore Mother", text = "Every 8th kill releases 3 spores that hunt fish." },
    },
    INK = {
        [2] = { name = "Phantom", text = "The first hit each wave passes through you." },
    },
    BLOOD = {
        [2] = { name = "Blood Frenzy", text = "Kill chains last 0.8 s longer." },
        [3] = { name = "Bloodrush", text = "Once a kill chain reaches 3, it never drops below 3." },
        [4] = { name = "Apex Jaws", text = "Dash bites and the Jaw hit bosses twice as hard, and a dash bite kills a wounded fish outright." },
    },
    SHELL = {
        [2] = { name = "Living Reef", text = "+1 chitin layer, and a crack stuns the fish around you for 1 s." },
        [4] = { name = "Return to Sender", text = "Every shot you swallow is spat back at the nearest fish." },
    },
}
Families.RANK_STEPS = { 2, 3, 4 }

local OF = {}
for fam, ids in pairs(MEMBERS) do
    for _, id in ipairs(ids) do
        assert(not OF[id], "item in two families: " .. id)
        OF[id] = fam
    end
end
Families.MEMBERS = MEMBERS

-- An item's family ("GUT" for the neutral growth cards), or nil for an id
-- that is not an item.
function Families.of(id)
    local Cards = require("cards")
    if Cards.live(id) then return Cards.DEFS[id].family or Families.GUT end   -- (Twin Maws: none)
    return OF[id]
end

-- The families an item counts for: its own, and a bridge's second. Gut
-- counts for none.
function Families.list(id)
    local Cards = require("cards")
    if Cards.live(id) then
        local d = Cards.DEFS[id]
        if not d.family then return {} end
        return d.bridge and { d.family, d.bridge } or { d.family }
    end
    local f = OF[id]
    if not f or f == "GUT" then return {} end
    local b = Families.BRIDGE[id]
    return b and { f, b } or { f }
end

-- How many cards of each family the run has grown (a holographic card
-- counts twice: the owner, "holo counts twice toward its family's rank").
-- held(id) answers whether the run holds it; variants maps id -> variant.
function Families.counts(heldIds, variants)
    local n = {}
    for _, id in ipairs(heldIds) do
        local w = (variants and variants[id] == "holo") and 2 or 1
        for _, f in ipairs(Families.list(id)) do n[f] = (n[f] or 0) + w end
    end
    return n
end

-- The next rank step above count c that has a rule, or nil.
function Families.nextRule(fam, c)
    local R = Families.RANKS[fam] or {}
    for _, step in ipairs(Families.RANK_STEPS) do
        if c < step and R[step] then return step, R[step] end
    end
    return nil
end

-- The next rank step above count c (rule or not), for "2/4" progress.
function Families.nextStep(c)
    for _, step in ipairs(Families.RANK_STEPS) do
        if c < step then return step end
    end
    return nil
end

return Families
