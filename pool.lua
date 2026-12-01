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
local Families = require("families")
local Body = require("body")
local Cards = require("cards")

local Pool = {}

Pool.MAX_TIER = 3
Pool.ROMAN = { "I", "II", "III" }
-- Rare and epic cards turn up less (the user, 2026-11-30: "getting these
-- items is too consistent"; were rare 4, epic 1.5).
Pool.RARITY_WEIGHT = { common = 10, rare = 3, epic = 1, keystone = 1.5 }
-- Keystones (Phase 6) come only in a boss's spoils, a run holds at most one,
-- and one stays out of every offer until a milestone opens it (opts.locked).
Pool.BOSS_RARITIES = { rare = true, epic = true, keystone = true }
Pool.PASSED_MUL = 0.5     -- per time an item was offered and not taken
-- The item overhaul's offers (research/item-overhaul.md 6; the owner, "all
-- four"): each card draws a family first, then an item in it. Card 1, the
-- Build card, draws from the families the run has grown, by count; card 2,
-- the Native card, leans NATIVE_LEAN to the creature's two native families;
-- the rest are Wild, from any family (Gut, the neutral growth cards, is one
-- more family there). After PITY_AFTER level picks with no rare or better,
-- the first Wild card is rare or better.
Pool.ROLES = { "build", "native", "wild", "wild" }
Pool.PITY_AFTER = 3
Pool.PARTNER_MUL = 2      -- the run holds the other half of its evolution

-- Display order: the former mutations, then the former trophies, then the
-- new cards of the live parts (cards.lua, phase D); a retired card is left
-- out. Rebuilt when a part goes live.
Pool.ORDER = {}
local function rebuildOrder()
    for k = #Pool.ORDER, 1, -1 do Pool.ORDER[k] = nil end
    local function add(id)
        if not Body.retired(id) and not Cards.live(id) then Pool.ORDER[#Pool.ORDER + 1] = id end
    end
    for _, id in ipairs(Upgrades.ORDER) do add(id) end
    for _, id in ipairs(Items.ORDER) do add(id) end
    for _, id in ipairs(Cards.ORDER) do
        if Cards.live(id) then Pool.ORDER[#Pool.ORDER + 1] = id end
    end
end
rebuildOrder()
Cards.onChange(rebuildOrder)

-- "card" (cards.lua, a live part's), "mutation" or "trophy" (which module
-- holds its effects and art), or nil.
function Pool.source(id)
    if Cards.live(id) then return "card" end
    if Upgrades.DEFS[id] then return "mutation" end
    if Items.DEFS[id] then return "trophy" end
    return nil
end

function Pool.def(id)
    if Cards.live(id) then return Cards.DEFS[id] end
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
    if Pool.source(id) == "mutation" then
        state.upgrades[id] = Upgrades.power(id, tier)
    else
        state.items[id] = tier                     -- (a trophy, or a new card: its tier)
    end
end

function Pool.held(state, id)
    if Pool.source(id) == "mutation" then return ((state.upgrades and state.upgrades[id]) or 0) > 0 end
    return (state.items and state.items[id]) and true or false
end

-- Take an item into the run, at tier I.
function Pool.take(state, id)
    apply(state, id, 1)
end

-- Let a held item go (a slot card replaced by another: body.lua).
function Pool.remove(state, id)
    if state.tiers then state.tiers[id] = nil end
    if Pool.source(id) == "mutation" then
        if state.upgrades then state.upgrades[id] = nil end
    elseif state.items then
        state.items[id] = nil
    end
    if state.variants then state.variants[id] = nil end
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
    if Cards.live(id) then return nil end       -- (the new cards have no evolution partners)
    local def = Upgrades.DEFS[id]
    if def then return def.evolution and def.evolution.item end
    def = Items.DEFS[id]
    return def and def.partner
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
-- items), provides (what the run can use, Traits.provides), held (family
-- counts, Traits.familyCounts), natives (the creature's native families),
-- passed ({ [id] = times passed over }), boss (rare and epic only),
-- banished ({ [id] = true }: never offered), pity (the first Wild card is
-- rare or better), slotOnly (Maw, Fins and Gills cards only: a run's first
-- picks), slot (cards for that slot, while there are enough: the molt
-- pick). A card for a slot not yet open (body.lua) is never offered.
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
        local usable = require("cardfx").canCause(state, Cards.live(id) and def.requires or nil, provides)
            and not (def.needs and provides and not provides[def.needs]
            and not (def.orNeeds and provides[def.orNeeds]))
            and (not Cards.live(id) or Cards.forCreature(id, state.creatureId))   -- (a live new card's creatures)
        local rarityOk = not opts.boss or Pool.BOSS_RARITIES[def.rarity or "common"]
        if def.keystone and (not opts.boss or hasKeystone or locked[id]) then rarityOk = false end
        local banished = (opts.banished and opts.banished[id]) or Families.MERGED[id] or Body.retired(id)
            or require("statbuffs").FOLDED[id]                    -- a stat buff now
        local slot = Body.slot(id)
        local fits = Body.isOpen(state, slot)
            and not (opts.slotOnly and not (slot and Body.OPENING[slot]))
        if usable and rarityOk and fits and not banished and not Pool.held(state, id) and not (def.shot and hasShot) then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    local pool = (#fresh >= n) and fresh or open
    -- The molt pick: cards for the slot just opened, while there are enough;
    -- too few, and every one of them is dealt first, the rest filled.
    local first
    if opts.slot then
        local want = {}
        for _, s in ipairs(type(opts.slot) == "table" and opts.slot or { opts.slot }) do want[s] = true end
        local only = {}
        for _, id in ipairs(pool) do if want[Body.slot(id) or ""] then only[#only + 1] = id end end
        if #only >= n then pool = only else first = only end
    end

    local function weight(id)
        local def = Pool.def(id)
        local partner = Pool.partner(id)
        return Pool.RARITY_WEIGHT[def.rarity or "common"]
            * ((partner and Pool.held(state, partner)) and Pool.PARTNER_MUL or 1)
            * Pool.PASSED_MUL ^ (passed[id] or 0)
    end
    -- Draw one of list by weight; returns its index.
    local function draw(list, w)
        local total = 0
        for _, x in ipairs(list) do total = total + w(x) end
        local roll = rng:random() * total
        for i, x in ipairs(list) do
            roll = roll - w(x)
            if roll < 0 then return i end
        end
        return #list
    end
    local held, natives = opts.held or {}, {}
    for _, f in ipairs(opts.natives or {}) do natives[f] = true end
    local function inFamily(id, fam)
        if fam == Families.GUT then return Families.of(id) == Families.GUT end
        for _, f in ipairs(Families.list(id)) do if f == fam then return true end end
        return false
    end
    -- A card for a role: a family drawn for the role from those with a card
    -- left (rare or better only, for a pity card), then an item in it.
    local pityLeft = opts.pity
    local function dealOne(role)
        local cands = pool
        if role == "wild" and pityLeft then
            local rare = {}
            for _, id in ipairs(pool) do if Pool.rarity(id) ~= "common" then rare[#rare + 1] = id end end
            if #rare > 0 then cands, pityLeft = rare, false end
        end
        -- A family is drawn by its role's lean times what it can deal (its
        -- cards' rarity weights summed), so a family thinned to one epic is
        -- drawn as rarely as that epic: a rarer card stays rarer (the owner,
        -- 2026-11-30, as parts went live and families thinned).
        local fams, famW = {}, {}
        local function contents(fam)
            local sum = 0
            for _, id in ipairs(cands) do if inFamily(id, fam) then sum = sum + weight(id) end end
            return sum
        end
        for _, fam in ipairs(Families.ORDER) do
            local w = 1
            if role == "build" then w = held[fam] or 0
            elseif role == "native" then w = natives[fam] and Families.NATIVE_LEAN or 1 end
            if w > 0 then
                local c = contents(fam)
                if c > 0 then fams[#fams + 1] = fam; famW[fam] = w * c end
            end
        end
        if role ~= "build" then
            local c = contents(Families.GUT)
            if c > 0 then fams[#fams + 1] = Families.GUT; famW[Families.GUT] = c end
        end
        if #fams == 0 then
            if role == "build" then return dealOne("native") end   -- nothing grown yet: a Native card
            return nil
        end
        local fam = fams[draw(fams, function(f) return famW[f] end)]
        local inFam = {}
        for _, id in ipairs(cands) do if inFamily(id, fam) then inFam[#inFam + 1] = id end end
        local id = inFam[draw(inFam, weight)]
        for i, x in ipairs(pool) do
            if x == id then table.remove(pool, i); break end
        end
        return id
    end
    local picks = {}
    while first and #first > 0 and #picks < n do     -- (the molt's few cards)
        local id = table.remove(first, draw(first, weight))
        picks[#picks + 1] = id
        for i, x in ipairs(pool) do
            if x == id then table.remove(pool, i); break end
        end
    end
    while #picks < n and #pool > 0 do
        local id = dealOne(Pool.ROLES[#picks + 1] or "wild")
        if not id then break end
        picks[#picks + 1] = id
    end
    -- When no offer fits, the last becomes one that does, drawn by weight:
    -- opts.guarantee (a creature's first pick, creatures.lua firstPick: one
    -- of its items), and opts.build (the molt pick: one of a family the run
    -- has grown, when it has any; the Build card usually is).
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
            if def.needs == g or def.orNeeds == g then return true end
            -- A new card shapes the Eel's harpoon when its own text for the
            -- Eel names it (cards.lua alt).
            local own = Cards.live(id) and def.alt and def.alt.harpoon_eel
            return own and own[1]:lower():find(g, 1, true) ~= nil or false
        end)
    end
    if opts.build and opts.held and next(opts.held) then
        ensure(function(id)
            for _, f in ipairs(Families.list(id)) do
                if (opts.held[f] or 0) > 0 then return true end
            end
            return false
        end)
    end
    return picks
end

return Pool
