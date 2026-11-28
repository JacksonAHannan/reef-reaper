-- Reef Reaper -- run upgrades ("mutations") and the between-wave draft.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A run keeps stacks = { [id] = count }. Each upgrade stacks to MAX_STACKS;
-- Pierce, Spread and Hull Plating evolve when they reach it. From the stacks
-- this module derives two things, always rebuilt and never edited in place:
--   Upgrades.modifiers(stacks) -> stat modifiers for Stats.derive
--   Upgrades.weapon(stacks)    -> the shot pattern and on-hit behaviour
-- The game owns the draft flow and prices (game.lua); this module only says
-- what can be offered.

local Upgrades = {}

Upgrades.MAX_STACKS = 5
Upgrades.RARITY_WEIGHT = { common = 10, rare = 5, epic = 3 }

-- Weapon tuning.
Upgrades.BARREL_GAP = 14          -- px between parallel spitters (Twin Cannons)
Upgrades.FAN_STEP = math.rad(10)  -- angle between neighbouring Spread globs
Upgrades.SKEWER_SPLASH = 0.5      -- splash damage, as a share of the glob's damage
Upgrades.SKEWER_RADIUS = 60       -- px around each enemy a Skewer glob hits
Upgrades.SPORE_RING_EVERY = 2.5   -- seconds between Spore Storm rings
Upgrades.SPORE_RING_GLOBS = 12

-- Display order (draft ties, summaries). Every id has art: an icon in
-- icons_upgrades and a mutation sprite mut_<id>.
Upgrades.ORDER = {
    "rapid_fire", "heavy_rounds", "velocity", "pierce", "spread", "twin_cannons",
    "hull_plating", "evasive", "thrusters", "magnet", "salvager",
}

-- text[i] describes what taking stack i adds. The final stack of an
-- evolving upgrade describes the evolution.
Upgrades.DEFS = {
    rapid_fire = {
        name = "Rapid Fire", rarity = "common",
        text = { "Spit 15% faster.", "Spit 15% faster.", "Spit 15% faster.",
                 "Spit 15% faster.", "Spit 15% faster." },
    },
    heavy_rounds = {
        name = "Heavy Rounds", rarity = "common",
        text = { "+0.4 damage per glob.", "+0.4 damage per glob.", "+0.4 damage per glob. Globs swell.",
                 "+0.4 damage per glob.", "+0.4 damage per glob." },
    },
    velocity = {
        name = "Velocity", rarity = "common",
        text = { "Globs fly 15% faster.", "Globs fly 15% faster.", "Globs fly 15% faster.",
                 "Globs fly 15% faster.", "Globs fly 15% faster." },
    },
    pierce = {
        name = "Pierce", rarity = "rare",
        evolution = { id = "skewer", name = "Skewer" },
        text = { "Globs pass through 1 more enemy.", "Globs pass through 1 more enemy.",
                 "Globs pass through 1 more enemy.", "Globs pass through 1 more enemy.",
                 "Globs pass through every enemy and splash acid on enemies nearby." },
    },
    spread = {
        name = "Spread", rarity = "rare",
        evolution = { id = "spore_storm", name = "Spore Storm" },
        text = { "Spit a 3-way fan.", "Spit 10% faster.", "Widen to a 5-way fan.", "Spit 10% faster.",
                 "A 7-way fan, plus a ring of 12 globs every 2.5 s." },
    },
    twin_cannons = {
        name = "Twin Cannons", rarity = "epic",
        text = { "Grow a second spitter.", "Spit 10% faster.", "Grow a third spitter.",
                 "Spit 10% faster.", "Grow a fourth spitter." },
    },
    hull_plating = {
        name = "Hull Plating", rarity = "rare",
        evolution = { id = "living_carapace", name = "Living Carapace" },
        text = { "+1 shield layer.", "+1 shield layer.", "+1 shield layer.", "+1 shield layer.",
                 "+1 shield layer, and every shield break sets off a free Bomb." },
    },
    evasive = {
        name = "Evasive", rarity = "common",
        text = { "+0.25 s of safety after a shield breaks.", "+0.25 s of safety after a shield breaks.",
                 "+0.25 s of safety after a shield breaks.", "+0.25 s of safety after a shield breaks.",
                 "+0.25 s of safety after a shield breaks." },
    },
    thrusters = {
        name = "Thrusters", rarity = "common",
        text = { "Swim 8% faster; Dash recharges 10% sooner.", "Swim 8% faster; Dash recharges 10% sooner.",
                 "Swim 8% faster; Dash recharges 10% sooner.", "Swim 8% faster; Dash recharges 10% sooner.",
                 "Swim 8% faster; Dash recharges 10% sooner." },
    },
    magnet = {
        name = "Magnet", rarity = "common",
        text = { "Collect pickups from 16 px further away.", "Collect pickups from 16 px further away.",
                 "Collect pickups from 16 px further away.", "Collect pickups from 16 px further away.",
                 "Collect pickups from 16 px further away." },
    },
    salvager = {
        name = "Salvager", rarity = "common",
        text = { "+20% scrap from pickups.", "+20% scrap from pickups.", "+20% scrap from pickups.",
                 "+20% scrap from pickups.", "+20% scrap from pickups." },
    },
}

local function count(stacks, id)
    return (stacks and stacks[id]) or 0
end

-- Whether an upgrade has evolved (reached its last stack and evolves).
function Upgrades.evolved(stacks, id)
    local def = Upgrades.DEFS[id]
    return def ~= nil and def.evolution ~= nil and count(stacks, id) >= Upgrades.MAX_STACKS
end

-- Mutation art stage for a stack count: 0 none, 1 for 1-2 stacks, 2 for 3-4,
-- 3 at the maximum (the evolved look for upgrades that evolve).
function Upgrades.stage(n)
    if n <= 0 then return 0 end
    if n >= Upgrades.MAX_STACKS then return 3 end
    if n >= 3 then return 2 end
    return 1
end

-- Stat modifiers for Stats.derive.
function Upgrades.modifiers(stacks)
    local mods = {}
    local function add(stat, v) mods[#mods + 1] = { stat = stat, add = v } end
    local function mul(stat, v) mods[#mods + 1] = { stat = stat, mul = v } end

    local n = count(stacks, "rapid_fire")
    if n > 0 then mul("fireCooldown", 0.87 ^ n) end
    -- Spread and Twin Cannons speed up the spitting on their even stacks.
    local faster = math.floor(count(stacks, "spread") / 2) + math.floor(count(stacks, "twin_cannons") / 2)
    if faster > 0 then mul("fireCooldown", (1 / 1.1) ^ faster) end

    n = count(stacks, "heavy_rounds");  if n > 0 then add("damage", 0.4 * n) end
    n = count(stacks, "velocity");      if n > 0 then mul("bulletSpeed", 1.15 ^ n) end
    n = count(stacks, "hull_plating");  if n > 0 then add("shieldMax", n) end
    n = count(stacks, "evasive");       if n > 0 then add("invulnTime", 0.25 * n) end
    n = count(stacks, "thrusters")
    if n > 0 then
        mul("moveSpeed", 1.08 ^ n)
        mul("dashCooldown", 0.9 ^ n)
    end
    n = count(stacks, "magnet");        if n > 0 then add("pickupRadius", 16 * n) end
    n = count(stacks, "salvager");      if n > 0 then add("scrapMult", 0.2 * n) end
    return mods
end

-- The shot pattern. barrels are x offsets of parallel spitters that fire
-- straight up (1, 2, 3 or 4 of them). fan holds the angles of the extra
-- angled globs fired from the centre (radians from straight up; a 3-way fan
-- is the straight shot plus two). look picks the art for straight globs.
function Upgrades.weapon(stacks)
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
    local skewer = Upgrades.evolved(stacks, "pierce")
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
        sporeStorm = Upgrades.evolved(stacks, "spread"),
        carapace = Upgrades.evolved(stacks, "hull_plating"),
        look = look,
    }
end

-- Up to n distinct upgrade ids that can still stack, drawn by rarity weight
-- with the given RNG (an rng.lua stream). Ids in avoid are left out while
-- enough other choices remain, so a reroll shows new cards.
function Upgrades.offer(rng, stacks, n, avoid)
    local avoidSet = {}
    for _, id in ipairs(avoid or {}) do avoidSet[id] = true end

    local open, fresh = {}, {}
    for _, id in ipairs(Upgrades.ORDER) do
        if count(stacks, id) < Upgrades.MAX_STACKS then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    local pool = (#fresh >= n) and fresh or open

    local picks = {}
    while #picks < n and #pool > 0 do
        local total = 0
        for _, id in ipairs(pool) do total = total + Upgrades.RARITY_WEIGHT[Upgrades.DEFS[id].rarity] end
        local roll = rng:random() * total
        local chosen = #pool
        for i, id in ipairs(pool) do
            roll = roll - Upgrades.RARITY_WEIGHT[Upgrades.DEFS[id].rarity]
            if roll < 0 then chosen = i; break end
        end
        picks[#picks + 1] = table.remove(pool, chosen)
    end
    return picks
end

-- Card text for taking the next stack of id.
function Upgrades.nextText(stacks, id)
    local def = Upgrades.DEFS[id]
    local n = math.min(Upgrades.MAX_STACKS, count(stacks, id) + 1)
    return def.text[n]
end

-- Whether taking the next stack of id evolves it.
function Upgrades.evolvesNext(stacks, id)
    local def = Upgrades.DEFS[id]
    return def.evolution ~= nil and count(stacks, id) + 1 == Upgrades.MAX_STACKS
end

return Upgrades
