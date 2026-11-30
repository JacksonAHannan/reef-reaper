-- Reef Reaper -- the item pool (research/items-design.md): one pool of
-- distinct items, each taken at most once a run. Pure Lua: no LOVE calls.
--
-- Every item is either a former mutation (upgrades.lua) or a former trophy
-- (items.lua), and keeps its effects there. Every item has three tiers, I to
-- III (the user's idea, 2026-11-29): instead of taking an offer, a pick can
-- upgrade a held item. state.tiers[id] is a held item's tier, and:
--   a mutation item sets state.upgrades[id] to its power at that tier
--     (Upgrades.power), the stack count its effects read;
--   a trophy item sets state.items[id] to its tier.
-- Pool merges the two lists and decides what a pick offers:
--   * each level-up offers 2 items (game.lua DRAFT_CARDS); a boss's pick
--     offers rare and epic items only;
--   * an item held is never offered again, and an item a creature cannot use
--     (needs = "glob", "venom", "burst") is never offered to it; a run holds
--     one shot type at most (def.shot: a creature has one maw);
--   * weight = rarity x a lean toward tags the run holds x 2 when the run
--     holds its evolution partner (so evolutions come within reach) x a
--     halving for each time the item was passed over, so new items surface.

local Upgrades = require("upgrades")
local Items = require("items")

local Pool = {}

Pool.MAX_TIER = 3
Pool.ROMAN = { "I", "II", "III" }
Pool.RARITY_WEIGHT = { common = 10, rare = 4, epic = 1.5, keystone = 1.5 }
-- The molt pick's better odds (opts.molt; the design review, 2026-11-30):
-- each rarity's weight times this, so commons fall from about 65% of a
-- pick to about 30%. Estimates, to tune with the bot.
Pool.MOLT_RARITY = { common = 0.4, rare = 1.5, epic = 2.5, keystone = 1 }
-- Keystones (Phase 6) come only in a boss's spoils, a run holds at most one,
-- and one stays out of every offer until a milestone opens it (opts.locked).
Pool.BOSS_RARITIES = { rare = true, epic = true, keystone = true }
Pool.TAG_BIAS = 0.25      -- weight x(1 + this per held tag the item shares)
Pool.TAG_CAP = 2          -- at most this many shared tags counted
Pool.PASSED_MUL = 0.5     -- per time an item was offered and not taken
Pool.PARTNER_MUL = 2      -- the run holds the other half of its evolution

-- Display order: the former mutations, then the former trophies.
Pool.ORDER = {}
for _, id in ipairs(Upgrades.ORDER) do Pool.ORDER[#Pool.ORDER + 1] = id end
for _, id in ipairs(Items.ORDER) do Pool.ORDER[#Pool.ORDER + 1] = id end

-- "mutation" or "trophy" (which module holds its effects and art), or nil.
function Pool.source(id)
    if Upgrades.DEFS[id] then return "mutation" end
    if Items.DEFS[id] then return "trophy" end
    return nil
end

function Pool.def(id)
    return Upgrades.DEFS[id] or Items.DEFS[id]
end

function Pool.rarity(id)
    return Pool.def(id).rarity or "common"
end

-- The text of item id at a tier (default I) for a creature (the Eel, the
-- Moray and the Anglerfish read their own for a few).
function Pool.text(id, creature, tier)
    local def = Pool.def(id)
    local list = (def.alt and creature and def.alt[creature]) or def.text
    return list[tier or 1]
end

-- A held item's tier: 1-3, or 0 when not held.
function Pool.tier(state, id)
    local t = state.tiers and state.tiers[id]
    if t then return t end
    return Pool.held(state, id) and 1 or 0
end

-- Set a held item's effects to its tier.
local function apply(state, id, tier)
    state.tiers = state.tiers or {}
    state.tiers[id] = tier
    if Upgrades.DEFS[id] then
        state.upgrades[id] = Upgrades.power(id, tier)
    else
        state.items[id] = tier
    end
end

function Pool.held(state, id)
    if Upgrades.DEFS[id] then return ((state.upgrades and state.upgrades[id]) or 0) > 0 end
    return (state.items and state.items[id]) and true or false
end

-- Take an item into the run, at tier I.
function Pool.take(state, id)
    apply(state, id, 1)
end

-- Raise a held item one tier. False when it is not held or already III.
function Pool.upgrade(state, id)
    local t = Pool.tier(state, id)
    if t < 1 or t >= Pool.MAX_TIER then return false end
    apply(state, id, t + 1)
    return true
end

-- The held items a pick could upgrade (below III), in display order.
function Pool.upgradeable(state)
    local out = {}
    for _, id in ipairs(Pool.ORDER) do
        local t = Pool.tier(state, id)
        if t >= 1 and t < Pool.MAX_TIER then out[#out + 1] = id end
    end
    return out
end

-- How many items the run holds.
function Pool.count(state)
    local n = 0
    for _, id in ipairs(Pool.ORDER) do
        if Pool.held(state, id) then n = n + 1 end
    end
    return n
end

-- The other half of item id's evolution, or nil.
function Pool.partner(id)
    local def = Upgrades.DEFS[id]
    if def then return def.evolution and def.evolution.item end
    def = Items.DEFS[id]
    return def and def.partner
end

-- An item's weight boost from the tags it shares with held (a count by tag).
function Pool.tagBoost(tags, held)
    if not (tags and held) then return 1 end
    local shared = 0
    for _, t in ipairs(tags) do
        if (held[t] or 0) > 0 then shared = shared + 1 end
    end
    return 1 + Pool.TAG_BIAS * math.min(Pool.TAG_CAP, shared)
end

-- A card's variant (items.lua VARIANTS): one roll, the rarest first. About
-- 1 in 120 negative, 1 in 60 holographic, 1 in 30 foil, 1 in 12 shiny.
Pool.VARIANT_CHANCE = { { "negative", 1 / 120 }, { "holo", 1 / 60 }, { "foil", 1 / 30 }, { "shiny", 1 / 12 } }
function Pool.rollVariant(rng)
    local r, acc = rng:random(), 0
    for _, v in ipairs(Pool.VARIANT_CHANCE) do
        acc = acc + v[2]
        if r < acc then return v[1] end
    end
    return nil
end

-- A rarer card can come already levelled up (the user's playtest notes,
-- 2026-11-29): its tier, by rarity. Chances of tier III, then of tier II.
Pool.PRELEVEL = { rare = { 0, 0.15 }, epic = { 0.05, 0.20 }, keystone = { 0, 0.20 } }
function Pool.rollTier(rng, id)
    local odds = Pool.PRELEVEL[Pool.rarity(id)]
    if not odds then return 1 end
    local r = rng:random()
    if r < odds[1] then return 3 end
    if r < odds[1] + odds[2] then return 2 end
    return 1
end

-- Up to n distinct items for a pick, drawn with rng (an rng.lua stream).
-- opts: avoid (ids left out while enough others remain: a reroll shows new
-- items), provides (what the run can use, Traits.provides), held (tag
-- counts, Traits.tagCounts), passed ({ [id] = times passed over }), boss
-- (rare and epic only), banished ({ [id] = true }: never offered).
function Pool.offer(rng, state, n, opts)
    opts = opts or {}
    local avoidSet = {}
    for _, id in ipairs(opts.avoid or {}) do avoidSet[id] = true end
    local provides, passed = opts.provides, opts.passed or {}
    local hasShot, hasKeystone = false, false
    for _, id in ipairs(Pool.ORDER) do
        if Pool.def(id).shot and Pool.held(state, id) then hasShot = true end
        if Pool.def(id).keystone and Pool.held(state, id) then hasKeystone = true end
    end
    local locked = opts.locked or {}

    local open, fresh = {}, {}
    for _, id in ipairs(Pool.ORDER) do
        local def = Pool.def(id)
        -- orNeeds: a second way in (the spit items the harpoon carries).
        local usable = not (def.needs and provides and not provides[def.needs]
            and not (def.orNeeds and provides[def.orNeeds]))
        local rarityOk = not opts.boss or Pool.BOSS_RARITIES[def.rarity or "common"]
        if def.keystone and (not opts.boss or hasKeystone or locked[id]) then rarityOk = false end
        local banished = opts.banished and opts.banished[id]
        if usable and rarityOk and not banished and not Pool.held(state, id) and not (def.shot and hasShot) then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    local pool = (#fresh >= n) and fresh or open

    local function weight(id)
        local def = Pool.def(id)
        local partner = Pool.partner(id)
        return Pool.RARITY_WEIGHT[def.rarity or "common"] * Pool.tagBoost(def.tags, opts.held)
            * (opts.molt and Pool.MOLT_RARITY[def.rarity or "common"] or 1)
            * ((partner and Pool.held(state, partner)) and Pool.PARTNER_MUL or 1)
            * Pool.PASSED_MUL ^ (passed[id] or 0)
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
    -- When no offer fits, the last becomes one that does, drawn by weight:
    -- opts.guarantee (a creature's first pick, creatures.lua firstPick: one
    -- of its items), and opts.build (the molt pick: one that shares a tag
    -- with the run's items, when it has any).
    local function ensure(fits)
        if #picks == 0 then return end
        local have = false
        for _, id in ipairs(picks) do if fits(id) then have = true end end
        local cands, total = {}, 0
        for _, id in ipairs(pool) do
            if fits(id) then cands[#cands + 1] = id; total = total + weight(id) end
        end
        if not have and #cands > 0 then
            local roll = rng:random() * total
            local chosen = cands[#cands]
            for _, id in ipairs(cands) do
                roll = roll - weight(id)
                if roll < 0 then chosen = id; break end
            end
            picks[#picks] = chosen
        end
    end
    local g = opts.guarantee
    if g then
        ensure(function(id)
            local def = Pool.def(id)
            return def.needs == g or def.orNeeds == g
        end)
    end
    if opts.build and opts.held and next(opts.held) then
        ensure(function(id)
            for _, tag in ipairs(Pool.def(id).tags or {}) do
                if (opts.held[tag] or 0) > 0 then return true end
            end
            return false
        end)
    end
    return picks
end

return Pool
