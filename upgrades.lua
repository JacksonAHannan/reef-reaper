-- Reef Reaper -- the former mutations, now items (research/items-design.md).
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- Every item is taken at most once a run (pool.lua decides the offers), and
-- has three tiers, I to III: a pick can upgrade a held item instead of taking
-- a new one (the user's idea, 2026-11-29). Holding one of these sets
-- state.upgrades[id] to its power at its tier (Upgrades.power): the stack
-- count its effects read, here and in traits.lua. A few evolve
-- when the run holds them AND their partner (an items.lua item). From the
-- held items this module derives, always rebuilt and never edited in place:
--   Upgrades.modifiers(stacks, creature) -> stat modifiers for Stats.derive
--   Upgrades.weapon(stacks, items)       -> the shot pattern
-- The stat items (Frenzied Glands, Bone Spit, Jet Gills, Barbed Spines,
-- Spore Sacs, Twin Maws, Chitinous Layer, Ink Sac, Tail Muscle, Plated
-- Hide, Exposed Nerve) are rare and carry a twist. Extra shots add, never
-- multiply: Twin Maws' second maw and Spore Sacs' fan together spit 4.
-- Internal ids keep their original names (art files are named after them);
-- the names players see are in DEFS.

local Upgrades = {}

-- An item's power at tiers I, II and III: the stack count its effects read
-- (default 1, 2, 3: the stat items read their tier). The rest start at the
-- old III-stack strength and reach the old maximum (V) at tier III.
local STEP = { 3, 4, 5 }
Upgrades.POWER = {
    venom_glands = STEP, razor_fins = STEP, feeding_frenzy = STEP, adrenal_core = STEP, rupture_cysts = STEP,
    plated_hide = STEP, exposed_nerve = STEP, lantern_bulb = STEP, evasive = { 4, 6, 8 },
}
local TIERS = { 1, 2, 3 }

function Upgrades.power(id, tier)
    return (Upgrades.POWER[id] or TIERS)[tier or 1]
end

-- Weapon tuning.
Upgrades.BARREL_GAP = 14          -- px between the two maws (Twin Maws)
Upgrades.FAN_STEP = math.rad(10)  -- angle between neighbouring Spore Sac globs
Upgrades.SKEWER_SPLASH = 0.5      -- splash damage, as a share of the glob's damage
Upgrades.SKEWER_RADIUS = 60       -- px around each fish a Skewer glob hits
Upgrades.SPORE_RING_EVERY = 2.5   -- seconds between Spore Storm rings
Upgrades.SPORE_RING_GLOBS = 12
Upgrades.TWIN_DAMAGE = 0.6        -- Twin Maws: each glob's share of your damage
Upgrades.SPINES_DAMAGE = { 0.7, 0.85, 1 }   -- Barbed Spines by tier: globs that pierce every fish

-- Display order. Every id has art: an icon in icons_items and a mutation
-- sprite mut_<id> (a card may borrow another's sprite with art = until its
-- own is drawn). Blood Scent (magnet) and Gluttony (salvager) are gone: Lure
-- Light and Gorge do the same things (research/items-design.md).
Upgrades.ORDER = {
    "rapid_fire", "heavy_rounds", "velocity", "pierce", "spread", "twin_cannons",
    "hull_plating", "evasive", "thrusters",
    -- Batch 1 of the pool expansion (research/build-design.md).
    "venom_glands", "razor_fins", "feeding_frenzy", "adrenal_core", "rupture_cysts",
    "plated_hide", "exposed_nerve", "lantern_bulb",
}

-- The tags (research/build-design.md). Every card has one or two; offers
-- lean toward tags the run already holds, and cards show them.
Upgrades.TAGS = { "ACID", "BITE", "CHITIN", "MEAT", "FRENZY", "SPORE", "VENOM", "INK", "LIGHT" }

-- text[tier] is what the item does at that tier; alt[creature][tier]
-- replaces it where the item does something else for that creature: the
-- three spit stat items feed the Harpoon Eel's dash, the Moray's Jaw and the
-- Anglerfish's lure instead. An
-- evolving item has evolution = { id, name, item (its partner), text }.
Upgrades.DEFS = {
    rapid_fire = {
        tags = { "ACID", "FRENZY" },
        name = "Frenzied Glands", rarity = "rare",
        text = { "Spit 50% faster while you swim; normal speed while you hold still.",
                 "Spit 75% faster while you swim; normal speed while you hold still.",
                 "Spit twice as fast while you swim; normal speed while you hold still." },
        alt = {
            moray = { "The Jaw regrows 30% sooner, but you spit 20% slower.",
                      "The Jaw regrows 40% sooner, but you spit 20% slower.",
                      "The Jaw regrows 50% sooner, but you spit 20% slower." },
            harpoon_eel = { "Dashes regrow 30% sooner, but your bursts hit 20% softer.",
                            "Dashes regrow 40% sooner, but your bursts hit 20% softer.",
                            "Dashes regrow 50% sooner, but your bursts hit 20% softer." },
            anglerfish = { "The lure ring spins 35% faster, but bites 15% softer.",
                           "The lure ring spins 55% faster, but bites 15% softer.",
                           "The lure ring spins 75% faster, but bites 15% softer." },
        },
    },
    heavy_rounds = {
        tags = { "ACID", "BITE" },
        name = "Bone Spit", rarity = "rare",
        text = { "+1.5 damage per glob and globs swell, but spit 25% slower.",
                 "+2.25 damage per glob and globs swell, but spit 25% slower.",
                 "+3 damage per glob and globs swell, but spit 25% slower." },
        alt = {
            moray = { "The Jaw bites 30% wider, but regrows 15% slower.",
                      "The Jaw bites 45% wider, but regrows 15% slower.",
                      "The Jaw bites 60% wider, but regrows 15% slower." },
            harpoon_eel = { "Dash bursts hit 60% harder, but dashes regrow 20% slower.",
                            "Dash bursts hit 90% harder, but dashes regrow 20% slower.",
                            "Dash bursts hit 120% harder, but dashes regrow 20% slower." },
            anglerfish = { "The lure ring bites 1.5 harder, but spins 20% slower.",
                           "The lure ring bites 2.25 harder, but spins 20% slower.",
                           "The lure ring bites 3 harder, but spins 20% slower." },
        },
    },
    velocity = {
        tags = { "ACID", "INK" },
        name = "Jet Gills", rarity = "rare",
        text = { "Globs fly twice as fast and hit 20% harder, but you swim 10% slower.",
                 "Globs fly twice as fast and hit 35% harder, but you swim 10% slower.",
                 "Globs fly twice as fast and hit 50% harder, but you swim 10% slower." },
        alt = {
            harpoon_eel = { "Dash bursts reach 40% wider, but you swim 10% slower.",
                            "Dash bursts reach 60% wider, but you swim 10% slower.",
                            "Dash bursts reach 80% wider, but you swim 10% slower." },
            anglerfish = { "The lure ring circles 30% wider, but you swim 10% slower.",
                           "The lure ring circles 45% wider, but you swim 10% slower.",
                           "The lure ring circles 60% wider, but you swim 10% slower." },
        },
    },
    pierce = {
        tags = { "ACID", "BITE" },
        name = "Barbed Spines", rarity = "rare", needs = "glob",
        text = { "Globs pass through every fish, but deal 30% less damage.",
                 "Globs pass through every fish, but deal 15% less damage.",
                 "Globs pass through every fish at full damage." },
        evolution = { id = "skewer", name = "Skewer", item = "barbed_tongue",
                      text = "Globs pass through every fish and splash acid on fish nearby." },
    },
    spread = {
        tags = { "SPORE", "ACID" },
        name = "Spore Sacs", rarity = "rare", needs = "glob",
        text = { "Spit a 3-way fan, but spit 30% slower.", "Spit a 5-way fan, but spit 30% slower.",
                 "Spit a 7-way fan, but spit 30% slower." },
        evolution = { id = "spore_storm", name = "Spore Storm", item = "spore_pod",
                      text = "A ring of 12 globs bursts out of you every 2.5 s." },
    },
    twin_cannons = {
        tags = { "ACID", "BITE" },
        name = "Twin Maws", rarity = "epic", needs = "glob",
        text = { "Grow a second maw beside the first, but each glob deals 60% damage.",
                 "Grow a third maw, but each glob deals 60% damage.",
                 "Grow a fourth maw, but each glob deals 60% damage." },
    },
    hull_plating = {
        tags = { "CHITIN" },
        name = "Chitinous Layer", rarity = "rare",
        text = { "+2 chitin layers, but swim 10% slower.", "+3 chitin layers, but swim 10% slower.",
                 "+4 chitin layers, but swim 10% slower." },
        evolution = { id = "living_carapace", name = "Living Carapace", item = "molt_husk",
                      text = "Every time your chitin cracks, it sets off a free Bomb." },
    },
    evasive = {
        tags = { "INK", "CHITIN" },
        name = "Ink Sac", rarity = "rare",
        text = { "1 s more safety after your chitin cracks, and the crack wipes shots twice as far.",
                 "1.5 s more safety after your chitin cracks, and the crack wipes shots twice as far.",
                 "2 s more safety after your chitin cracks, and the crack wipes shots twice as far." },
    },
    thrusters = {
        tags = { "BITE", "INK" },
        name = "Tail Muscle", rarity = "rare",
        text = { "Swim 20% faster and dashes regrow 20% sooner, but dashes go 20% shorter.",
                 "Swim 30% faster and dashes regrow 30% sooner, but dashes go 20% shorter.",
                 "Swim 40% faster and dashes regrow 40% sooner, but dashes go 20% shorter." },
    },

    -- Batch 1 (traits.lua does the work beyond stats).
    venom_glands = {
        tags = { "VENOM", "ACID" },
        name = "Venom Glands", rarity = "rare",
        text = { "Every hit poisons the fish for 3 s, at double strength.",
                 "Every hit poisons the fish for 3 s, at 2.5 times strength.",
                 "Every hit poisons the fish for 3 s, at triple strength." },
        evolution = { id = "plague_bloom", name = "Plague Bloom", item = "red_tide_vial",
                      text = "Each second, poison leaps from every poisoned fish to its nearest clean neighbour." },
    },
    razor_fins = {
        tags = { "BITE", "FRENZY" },
        name = "Razor Fins", rarity = "common",
        text = { "Dash bites reach 15 px further; each bite kill refunds 30% of a dash.",
                 "Dash bites reach 20 px further; each bite kill refunds 40% of a dash.",
                 "Dash bites reach 25 px further; each bite kill refunds 50% of a dash." },
    },
    feeding_frenzy = {
        tags = { "MEAT", "FRENZY" },
        name = "Feeding Frenzy", rarity = "common",
        text = { "Each meat eaten: +4% tempo for 2 s, up to +36%.", "Each meat eaten: +4% tempo for 2 s, up to +48%.",
                 "Each meat eaten: +4% tempo for 2 s, up to +60%." },
        evolution = { id = "endless_hunger", name = "Endless Hunger", item = "tapeworm",
                      text = "Tapeworm stops draining you, and the frenzy can climb twice as high." },
    },
    adrenal_core = {
        tags = { "FRENZY", "MEAT" },
        name = "Adrenal Core", rarity = "common",
        text = { "The Jaw regrows 32% sooner; every meat eaten feeds it.",
                 "The Jaw regrows 40% sooner; every meat eaten feeds it.",
                 "The Jaw regrows 47% sooner; every meat eaten feeds it." },
        evolution = { id = "storm_heart", name = "Storm Heart", item = "eel_coil",
                      text = "Every 10th kill in a chain sets off a pulse that tears the fish around you." },
    },
    rupture_cysts = {
        tags = { "SPORE", "FRENZY" },
        name = "Rupture Cysts", rarity = "rare",
        text = { "Kills have a 21% chance to rupture, hurting fish nearby. Ruptures can chain.",
                 "Kills have a 28% chance to rupture, hurting fish nearby. Ruptures can chain.",
                 "Kills have a 35% chance to rupture, hurting fish nearby. Ruptures can chain." },
    },
    plated_hide = {
        tags = { "CHITIN", "ACID" },
        name = "Plated Hide", rarity = "rare",
        text = { "+18% damage for every chitin layer you hold.", "+24% damage for every chitin layer you hold.",
                 "+30% damage for every chitin layer you hold." },
    },
    exposed_nerve = {
        tags = { "ACID", "FRENZY" },
        name = "Exposed Nerve", rarity = "epic",
        text = { "+73% damage, but 0.45 s less safety after a crack.",
                 "+107% damage, but 0.6 s less safety after a crack.",
                 "+149% damage, but 0.75 s less safety after a crack." },
    },
    lantern_bulb = {
        tags = { "LIGHT", "SPORE" },
        name = "Lantern Bulb", rarity = "epic",
        text = { "Two glowing lures circle you, biting fish and swallowing shots.",
                 "Two glowing lures circle you, and they bite 0.5 harder.",
                 "Three glowing lures circle you, and they bite 0.5 harder." },
        evolution = { id = "constellation", name = "Abyssal Constellation", item = "lure_light",
                      text = "Lures bite twice as hard and eat the meat they touch." },
    },
}

-- The art a mutation shows: its own, or the one it borrows until then.
function Upgrades.art(id)
    local def = Upgrades.DEFS[id]
    return (def and def.art) or id
end

-- Every mutation has its own icon (a card may name another with icon =).
function Upgrades.icon(id)
    local def = Upgrades.DEFS[id]
    return (def and def.icon) or id
end

local function count(stacks, id)
    return (stacks and stacks[id]) or 0
end

-- Whether an item has evolved: it and its partner are both held.
function Upgrades.evolved(stacks, items, id)
    local def = Upgrades.DEFS[id]
    if not (def and def.evolution) or count(stacks, id) <= 0 then return false end
    return (items and items[def.evolution.item]) and true or false
end

-- Whether taking item id evolves something now: a former mutation whose
-- partner is held, or a partner whose former mutation is held.
function Upgrades.evolvesNext(stacks, items, id)
    local def = Upgrades.DEFS[id]
    if def then
        return def.evolution ~= nil and count(stacks, id) == 0
            and (items and items[def.evolution.item]) and true or false
    end
    for _, mid in ipairs(Upgrades.ORDER) do
        local evo = Upgrades.DEFS[mid].evolution
        if evo and evo.item == id and count(stacks, mid) > 0 then return true end
    end
    return false
end

-- The art stage of a held item's mutation sprite: its tier (0 not held). An
-- evolving item keeps its stage-2 look at III until it evolves: its stage-3
-- art is the evolved form.
function Upgrades.stage(tier, id, stacks, items)
    if tier <= 0 then return 0 end
    local def = id and Upgrades.DEFS[id]
    if def and def.evolution then
        if Upgrades.evolved(stacks, items, id) then return 3 end
        return math.min(tier, 2)
    end
    return math.min(tier, 3)
end

-- Stat modifiers for Stats.derive. creature (an id from creatures.lua) picks
-- its own effect where an item has one (DEFS[id].alt). The spitters'
-- Frenzied Glands (faster while swimming) is Traits.spitRate.
function Upgrades.modifiers(stacks, creature)
    local mods = {}
    local function add(stat, v) mods[#mods + 1] = { stat = stat, add = v } end
    local function mul(stat, v) mods[#mods + 1] = { stat = stat, mul = v } end
    local function has(id) return count(stacks, id) > 0 end
    local eel = (creature == "harpoon_eel")
    local moray = (creature == "moray")
    local angler = (creature == "anglerfish")

    local n = count(stacks, "rapid_fire")
    if n > 0 then
        if eel then
            mul("dashCooldown", ({ 0.7, 0.6, 0.5 })[n])
            mul("damage", 0.8)
        elseif moray then
            mul("bombKills", ({ 0.7, 0.6, 0.5 })[n])
            mul("fireCooldown", 1.2)
        elseif angler then
            mul("lureSpin", ({ 1.35, 1.55, 1.75 })[n])
            mul("lureDamage", 0.85)
        end                                   -- spitters: Traits.spitRate
    end
    n = count(stacks, "heavy_rounds")
    if n > 0 then
        if eel then
            mul("damage", ({ 1.6, 1.9, 2.2 })[n])
            mul("dashCooldown", 1.2)
        elseif moray then
            mul("jawRadius", ({ 1.3, 1.45, 1.6 })[n])
            mul("bombKills", 1.15)
        elseif angler then
            add("lureDamage", ({ 1.5, 2.25, 3 })[n])
            mul("lureSpin", 0.8)
        else
            add("damage", ({ 1.5, 2.25, 3 })[n])
            mul("fireCooldown", 1.25)
        end
    end
    n = count(stacks, "velocity")
    if n > 0 then
        if eel then
            mul("burstRadius", ({ 1.4, 1.6, 1.8 })[n])
        elseif angler then
            mul("lureOrbit", ({ 1.3, 1.45, 1.6 })[n])
        else
            mul("bulletSpeed", 2)
            mul("damage", ({ 1.2, 1.35, 1.5 })[n])
        end
        mul("moveSpeed", 0.9)
    end
    if has("spread") then mul("fireCooldown", 1.3) end
    n = count(stacks, "hull_plating")
    if n > 0 then
        add("shieldMax", n + 1)
        mul("moveSpeed", 0.9)
    end
    n = count(stacks, "evasive");   if n > 0 then add("invulnTime", 0.25 * n) end
    n = count(stacks, "thrusters")
    if n > 0 then
        mul("moveSpeed", ({ 1.2, 1.3, 1.4 })[n])
        mul("dashCooldown", ({ 0.8, 0.7, 0.6 })[n])
        mul("dashDistance", 0.8)
    end
    -- Batch 1's stat parts (the rest is in traits.lua).
    n = count(stacks, "razor_fins");    if n > 0 then add("biteReach", 5 * n) end
    n = count(stacks, "adrenal_core");  if n > 0 then mul("bombKills", 0.88 ^ n) end
    n = count(stacks, "exposed_nerve")
    if n > 0 then
        mul("damage", 1.2 ^ n)
        mul("lureDamage", 1.2 ^ n)
        add("invulnTime", -0.15 * n)
    end
    n = count(stacks, "lantern_bulb")
    if n > 0 then
        add("lureCount", math.floor((n + 1) / 2))       -- power 3: two lures
        add("lureDamage", 0.5 * math.floor(n / 2))      -- and 0.5 harder
    end
    return mods
end

-- The shot pattern. barrels are the x offsets of the maws that spit straight
-- up (Twin Maws: 2, 3 or 4 by tier). fan holds the angles of the angled globs
-- (radians from straight up; Spore Sacs: 2, 4 or 6) spat once from your
-- centre, not from every maw: extra shots add (Twin Maws plus Spore Sacs at
-- I spit 4; both at III, 10), never multiply. globDamage scales
-- each glob (Twin Maws and Barbed Spines' twists). look picks the art for
-- straight globs.
function Upgrades.weapon(stacks, items)
    local twinTier = count(stacks, "twin_cannons")
    local twin = twinTier > 0
    local nMaws = 1 + twinTier                          -- 2, 3 or 4 maws
    local barrels = {}
    for i = 1, nMaws do barrels[i] = (i - (nMaws + 1) / 2) * Upgrades.BARREL_GAP end
    local fan = {}
    for k = 1, count(stacks, "spread") do               -- a 3-, 5- or 7-way fan
        fan[#fan + 1] = -k * Upgrades.FAN_STEP
        fan[#fan + 1] = k * Upgrades.FAN_STEP
    end
    local spinesTier = count(stacks, "pierce")
    local spines = spinesTier > 0
    local look = "basic"
    if spines then
        look = "pierce"
    elseif count(stacks, "heavy_rounds") > 0 then
        look = "heavy"
    end
    return {
        barrels = barrels,
        fan = fan,
        pierce = spines and math.huge or 0,
        globDamage = (twin and Upgrades.TWIN_DAMAGE or 1) * (spines and Upgrades.SPINES_DAMAGE[spinesTier] or 1),
        skewer = Upgrades.evolved(stacks, items, "pierce"),
        sporeStorm = Upgrades.evolved(stacks, items, "spread"),
        carapace = Upgrades.evolved(stacks, items, "hull_plating"),
        look = look,
    }
end

return Upgrades
