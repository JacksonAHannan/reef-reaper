-- Reef Reaper -- mutations: the stacking upgrades picked with banked levels.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A run keeps stacks = { [id] = count } and the trophies it holds
-- (items.lua). Each mutation stacks to MAX_STACKS. Barbed Spines, Spore Sacs
-- and Chitinous Layer evolve once they are maxed AND the run holds their
-- partner trophy. From stacks and trophies this
-- module derives two things, always rebuilt and never edited in place:
--   Upgrades.modifiers(stacks)       -> stat modifiers for Stats.derive
--   Upgrades.weapon(stacks, items)   -> the shot pattern and on-hit behaviour
-- Internal ids keep their original names (art files are named after them);
-- the names players see are in DEFS.

local Upgrades = {}

Upgrades.MAX_STACKS = 5
Upgrades.RARITY_WEIGHT = { common = 10, rare = 5, epic = 3 }

-- Weapon tuning.
Upgrades.BARREL_GAP = 14          -- px between parallel maws (Twin Maws)
Upgrades.FAN_STEP = math.rad(10)  -- angle between neighbouring Spore Sac globs
Upgrades.SKEWER_SPLASH = 0.5      -- splash damage, as a share of the glob's damage
Upgrades.SKEWER_RADIUS = 60       -- px around each fish a Skewer glob hits
Upgrades.SPORE_RING_EVERY = 2.5   -- seconds between Spore Storm rings
Upgrades.SPORE_RING_GLOBS = 12

-- Display order (draft ties, summaries). Every id has art: an icon in
-- icons_upgrades and a mutation sprite mut_<id>; a new mutation borrows
-- another's (art = its sprite, icon = its icon) until its own is drawn.
Upgrades.ORDER = {
    "rapid_fire", "heavy_rounds", "velocity", "pierce", "spread", "twin_cannons",
    "hull_plating", "evasive", "thrusters", "magnet", "salvager",
    -- Batch 1 of the pool expansion (research/build-design.md).
    "venom_glands", "razor_fins", "feeding_frenzy", "adrenal_core", "rupture_cysts",
    "plated_hide", "exposed_nerve", "lantern_bulb",
}

-- The tags (research/build-design.md). Every card has one or two; offers
-- lean toward tags the run already holds, and cards show them.
Upgrades.TAGS = { "ACID", "BITE", "CHITIN", "MEAT", "FRENZY", "SPORE", "VENOM", "INK", "LIGHT" }

-- text[i] describes what taking stack i adds. An evolving mutation also has
-- evolution = { id, name, item (the partner trophy), text }.
local function same(s) return { s, s, s, s, s } end

Upgrades.DEFS = {
    rapid_fire = {
        tags = { "ACID", "FRENZY" },
        name = "Frenzied Glands", rarity = "common",
        text = same("Spit 15% faster."),
        alt = { harpoon_eel = same("Dash regrows 12% sooner."), moray = same("The Jaw regrows 12% sooner."),
                anglerfish = same("The lure circles 12% faster.") },
    },
    heavy_rounds = {
        tags = { "ACID", "BITE" },
        name = "Bone Spit", rarity = "common",
        text = { "+0.4 damage per glob.", "+0.4 damage per glob.", "+0.4 damage per glob. Globs swell.",
                 "+0.4 damage per glob.", "+0.4 damage per glob." },
        alt = { harpoon_eel = same("Dash bursts hit 0.8 harder."), moray = same("The Jaw bites 10% wider."),
                anglerfish = same("The lure bites 0.5 harder.") },
    },
    velocity = {
        tags = { "ACID", "INK" },
        name = "Jet Gills", rarity = "common",
        text = same("Globs fly 15% faster."),
        alt = { harpoon_eel = same("Dash bursts reach 15% wider."), anglerfish = same("The lure circles 10% wider.") },
    },
    pierce = {
        tags = { "ACID", "BITE" },
        name = "Barbed Spines", rarity = "rare", needs = "glob",
        text = same("Globs pass through 1 more fish."),
        evolution = { id = "skewer", name = "Skewer", item = "barbed_tongue",
                      text = "Globs pass through every fish and splash acid on fish nearby." },
    },
    spread = {
        tags = { "SPORE", "ACID" },
        name = "Spore Sacs", rarity = "rare", needs = "glob",
        text = { "Spit a 3-way fan.", "Spit 10% faster.", "Widen to a 5-way fan.", "Spit 10% faster.",
                 "Widen to a 7-way fan." },
        evolution = { id = "spore_storm", name = "Spore Storm", item = "spore_pod",
                      text = "A ring of 12 globs bursts out of you every 2.5 s." },
    },
    twin_cannons = {
        tags = { "ACID", "BITE" },
        name = "Twin Maws", rarity = "epic", needs = "glob",
        text = { "Grow a second spitting maw. Each maw spits your whole fan.", "Spit 10% faster.",
                 "Grow a third maw.", "Spit 10% faster.", "Grow a fourth maw." },
    },
    hull_plating = {
        tags = { "CHITIN" },
        name = "Chitinous Layer", rarity = "rare",
        text = same("+1 chitin layer."),
        evolution = { id = "living_carapace", name = "Living Carapace", item = "molt_husk",
                      text = "Every time your chitin cracks, it sets off a free Bomb." },
    },
    evasive = {
        tags = { "INK", "CHITIN" },
        name = "Ink Sac", rarity = "common",
        text = same("+0.25 s of safety after your chitin cracks."),
    },
    thrusters = {
        tags = { "BITE", "INK" },
        name = "Tail Muscle", rarity = "common",
        text = same("Swim 8% faster; Dash regrows 10% sooner."),
    },
    magnet = {
        tags = { "MEAT" },
        name = "Blood Scent", rarity = "common",
        text = same("Eat meat from 16 px further away."),
    },
    salvager = {
        tags = { "MEAT" },
        name = "Gluttony", rarity = "common",
        text = same("+20% growth from meat."),
    },

    -- Batch 1 (traits.lua does the work beyond stats).
    venom_glands = {
        tags = { "VENOM", "ACID" }, art = "ricochet",
        name = "Venom Glands", rarity = "rare",
        text = { "Every hit poisons the fish for 3 s.", "Poison 50% stronger.", "Poison 50% stronger.",
                 "Poison 50% stronger.", "Poison 50% stronger." },
        evolution = { id = "plague_bloom", name = "Plague Bloom", item = "red_tide_vial",
                      text = "Each second, poison leaps from every poisoned fish to its nearest clean neighbour." },
    },
    razor_fins = {
        tags = { "BITE", "FRENZY" }, art = "thrusters",
        name = "Razor Fins", rarity = "rare",
        text = same("Dash bites reach 5 px further; each bite kill refunds 10% of a dash."),
    },
    feeding_frenzy = {
        tags = { "MEAT", "FRENZY" }, art = "salvager",
        name = "Feeding Frenzy", rarity = "rare",
        text = same("Each meat eaten: +4% tempo for 2 s, up to +12% per stack."),
        evolution = { id = "endless_hunger", name = "Endless Hunger", item = "tapeworm",
                      text = "Tapeworm stops draining you, and the frenzy can climb twice as high." },
    },
    adrenal_core = {
        tags = { "FRENZY", "MEAT" }, art = "overcharge", icon = "rapid_fire",
        name = "Adrenal Core", rarity = "rare",
        text = same("The Jaw regrows 12% sooner; every meat eaten feeds it."),
        evolution = { id = "storm_heart", name = "Storm Heart", item = "eel_coil",
                      text = "Every 10th kill in a chain sets off a pulse that tears the fish around you." },
    },
    rupture_cysts = {
        tags = { "SPORE", "FRENZY" }, art = "chain_reaction", icon = "spread",
        name = "Rupture Cysts", rarity = "rare",
        text = same("Kills have a 7% chance to rupture, hurting fish nearby. Ruptures can chain."),
    },
    plated_hide = {
        tags = { "CHITIN", "ACID" }, art = "deflector",
        name = "Plated Hide", rarity = "rare",
        text = same("+6% damage for every chitin layer you hold."),
    },
    exposed_nerve = {
        tags = { "ACID", "FRENZY" }, art = "glass_cannon", icon = "heavy_rounds",
        name = "Exposed Nerve", rarity = "epic",
        text = same("+20% damage, but 0.15 s less safety after a crack."),
    },
    lantern_bulb = {
        tags = { "LIGHT", "SPORE" }, art = "escort_drone",
        name = "Lantern Bulb", rarity = "rare",
        text = { "A glowing lure circles you, biting fish and swallowing shots.", "Lures bite 0.5 harder.",
                 "A second lure.", "Lures bite 0.5 harder.", "A third lure." },
        evolution = { id = "constellation", name = "Abyssal Constellation", item = "lure_light",
                      text = "Lures bite twice as hard and eat the meat they touch." },
    },
}

-- The art a mutation shows: its own, or the one it borrows until then.
function Upgrades.art(id)
    local def = Upgrades.DEFS[id]
    return (def and def.art) or id
end

function Upgrades.icon(id)
    local def = Upgrades.DEFS[id]
    return (def and (def.icon or def.art)) or id
end

local function count(stacks, id)
    return (stacks and stacks[id]) or 0
end

-- Whether a mutation has evolved: maxed, and its partner trophy is held.
function Upgrades.evolved(stacks, items, id)
    local def = Upgrades.DEFS[id]
    if not (def and def.evolution) or count(stacks, id) < Upgrades.MAX_STACKS then return false end
    return (items and items[def.evolution.item]) and true or false
end

-- Mutation art stage: 0 none, 1 for 1-2 stacks, 2 for 3-4, 3 at the maximum.
-- An evolving mutation keeps its stage-2 look at 5 stacks until it evolves:
-- its stage-3 art is the evolved form.
function Upgrades.stage(n, id, stacks, items)
    if n <= 0 then return 0 end
    if n >= Upgrades.MAX_STACKS then
        local def = id and Upgrades.DEFS[id]
        if def and def.evolution and not Upgrades.evolved(stacks, items, id) then return 2 end
        return 3
    end
    if n >= 3 then return 2 end
    return 1
end

-- Stat modifiers for Stats.derive. creature (an id from creatures.lua)
-- picks the remapped effect of cards that have one (DEFS[id].alt).
function Upgrades.modifiers(stacks, creature)
    local mods = {}
    local function add(stat, v) mods[#mods + 1] = { stat = stat, add = v } end
    local function mul(stat, v) mods[#mods + 1] = { stat = stat, mul = v } end
    local eel = (creature == "harpoon_eel")
    local moray = (creature == "moray")
    local angler = (creature == "anglerfish")

    local n = count(stacks, "rapid_fire")
    if n > 0 then
        if eel then
            mul("dashCooldown", 0.88 ^ n)
        elseif moray then
            mul("bombKills", 0.88 ^ n)
        elseif angler then
            mul("lureSpin", 1.12 ^ n)
        else
            mul("fireCooldown", 0.87 ^ n)
        end
    end
    -- Spore Sacs and Twin Maws speed up the spitting on their even stacks.
    local faster = math.floor(count(stacks, "spread") / 2) + math.floor(count(stacks, "twin_cannons") / 2)
    if faster > 0 then mul("fireCooldown", (1 / 1.1) ^ faster) end

    n = count(stacks, "heavy_rounds")
    if n > 0 then
        if moray then
            mul("jawRadius", 1.1 ^ n)
        elseif angler then
            add("lureDamage", 0.5 * n)
        else
            add("damage", 0.4 * n)
        end
    end
    n = count(stacks, "velocity")
    if n > 0 then
        if eel then
            mul("burstRadius", 1.15 ^ n)
        elseif angler then
            mul("lureOrbit", 1.1 ^ n)
        else
            mul("bulletSpeed", 1.15 ^ n)
        end
    end
    n = count(stacks, "hull_plating");  if n > 0 then add("shieldMax", n) end
    n = count(stacks, "evasive");       if n > 0 then add("invulnTime", 0.25 * n) end
    n = count(stacks, "thrusters")
    if n > 0 then
        mul("moveSpeed", 1.08 ^ n)
        mul("dashCooldown", 0.9 ^ n)
    end
    n = count(stacks, "magnet");        if n > 0 then add("pickupRadius", 16 * n) end
    n = count(stacks, "salvager");      if n > 0 then add("meatMult", 0.2 * n) end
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
        add("lureCount", math.floor((n + 1) / 2))       -- stacks 1, 3, 5
        add("lureDamage", 0.5 * math.floor(n / 2))      -- stacks 2, 4
    end
    return mods
end

-- The shot pattern. barrels are x offsets of parallel maws that fire
-- straight up (1, 2, 3 or 4 of them). fan holds the angles of the extra
-- angled globs each maw fires beside its straight one (radians from straight
-- up; a 3-way fan is the straight shot plus two), so Twin Maws and Spore
-- Sacs multiply. look picks the art for straight globs.
function Upgrades.weapon(stacks, items)
    local twin = count(stacks, "twin_cannons")
    local nBarrels = 1 + math.ceil(twin / 2)              -- 2, 2, 3, 3, 4
    local barrels = {}
    for i = 1, nBarrels do
        barrels[i] = (i - (nBarrels + 1) / 2) * Upgrades.BARREL_GAP
    end

    local fanPairs = math.ceil(count(stacks, "spread") / 2)   -- 1, 1, 2, 2, 3
    local fan = {}
    for k = 1, fanPairs do
        fan[#fan + 1] = -k * Upgrades.FAN_STEP
        fan[#fan + 1] = k * Upgrades.FAN_STEP
    end

    local pierce = count(stacks, "pierce")
    local skewer = Upgrades.evolved(stacks, items, "pierce")
    local look = "basic"
    if pierce > 0 then
        look = "pierce"
    elseif count(stacks, "heavy_rounds") >= 3 then
        look = "heavy"
    end
    return {
        barrels = barrels,
        fan = fan,
        pierce = skewer and math.huge or pierce,
        skewer = skewer,
        sporeStorm = Upgrades.evolved(stacks, items, "spread"),
        carapace = Upgrades.evolved(stacks, items, "hull_plating"),
        look = look,
    }
end

-- Up to n distinct mutation ids that can still stack, drawn by rarity
-- weight with the given RNG (an rng.lua stream). Ids in avoid are left out
-- while enough other choices remain, so a reroll shows new cards. provides
-- (a creature's tag set) leaves out cards that need a tag it lacks.
-- How strongly an offer leans toward tags the run holds: weight x(1 + this
-- per shared tag), at most 3 tags counted.
Upgrades.TAG_BIAS = 0.5

-- A card's weight boost from the tags it shares with held (a count by tag).
function Upgrades.tagBoost(tags, held)
    if not (tags and held) then return 1 end
    local shared = 0
    for _, t in ipairs(tags) do
        if (held[t] or 0) > 0 then shared = shared + 1 end
    end
    return 1 + Upgrades.TAG_BIAS * math.min(3, shared)
end

function Upgrades.offer(rng, stacks, n, avoid, provides, held)
    local avoidSet = {}
    for _, id in ipairs(avoid or {}) do avoidSet[id] = true end

    local open, fresh = {}, {}
    for _, id in ipairs(Upgrades.ORDER) do
        local needs = Upgrades.DEFS[id].needs
        if count(stacks, id) < Upgrades.MAX_STACKS and not (needs and provides and not provides[needs]) then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    local pool = (#fresh >= n) and fresh or open

    local function weight(id)
        local def = Upgrades.DEFS[id]
        return Upgrades.RARITY_WEIGHT[def.rarity] * Upgrades.tagBoost(def.tags, held)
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

-- Card text for taking the next stack of id (remapped for creature).
function Upgrades.nextText(stacks, id, creature)
    local def = Upgrades.DEFS[id]
    local n = math.min(Upgrades.MAX_STACKS, count(stacks, id) + 1)
    local text = (def.alt and def.alt[creature]) or def.text
    return text[n]
end

-- Whether taking the next stack of id evolves it right away (its partner
-- trophy is already held).
function Upgrades.evolvesNext(stacks, items, id)
    local def = Upgrades.DEFS[id]
    return def.evolution ~= nil and count(stacks, id) + 1 == Upgrades.MAX_STACKS
        and (items and items[def.evolution.item]) and true or false
end

return Upgrades
