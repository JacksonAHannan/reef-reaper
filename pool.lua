-- Reef Reaper -- the item pool (research/items-design.md): one pool of
-- distinct items, each taken at most once a run. Pure Lua: no LOVE calls.
--
-- Every item is a card (cards.lua). Every card has three tiers, I to III
-- (the user's idea, 2026-11-29): instead of taking an offer, a pick can
-- upgrade a held card. state.tiers[id] and state.items[id] are a held
-- card's tier. Pool decides what a pick offers:
--   * each level-up offers 2 items (game.lua DRAFT_CARDS); a boss's pick
--     offers rare and epic items only;
--   * an item held is never offered again, and an item a creature cannot use
--     (cards.lua creatures, and requires: what the run can cause) is never
--     offered to it; a run holds one shot type at most (def.shot: a
--     creature has one maw), and while one is grown the cards it leaves
--     nothing to do are not offered (shots.lua Shots.silenced);
--   * weight = rarity x a halving for each time the item was passed over,
--     so new items surface.

local Families = require("families")
local Body = require("body")
local Cards = require("cards")
local Lang = require("lang")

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
Pool.EMPTY_BIAS = 1.5                 -- a card for an open, empty body part, in the shop
-- The item overhaul's offers (research/item-overhaul.md 6; the owner, "all
-- four"): each card draws a family first, then an item in it. Card 1, the
-- Build card, draws from the families the run has grown, by count; card 2,
-- the Native card, leans NATIVE_LEAN to the creature's two native families;
-- the rest are Wild, from any family (Gut, the neutral growth cards, is one
-- more family there). After PITY_AFTER shops (their opening deals: shop.lua
-- Shop.open) with no rare or better, the first Wild card is rare or better.
Pool.ROLES = { "build", "native", "wild", "wild" }
Pool.PITY_AFTER = 3
-- The molt's shop (the owner, 2026-12-08: "a wider variety of parts than just
-- eyes ... Have two guaranteed picks from those parts but keep the rest of the
-- shop logic the same"): this many cards for each part just opened
-- (opts.slot).
Pool.NEW_PART = 2

-- Display order: the cards' (cards.lua).
Pool.ORDER = {}
for _, id in ipairs(Cards.ORDER) do Pool.ORDER[#Pool.ORDER + 1] = id end

function Pool.def(id)
    return Cards.DEFS[id] or require("trophies").CARDS[id]    -- (a boss's trophy, as a card: trophies.lua)
end

function Pool.rarity(id)
    return Pool.def(id).rarity or "common"
end

-- Where an item's words are in lang/en.lua: "card.<id>", or for a boss's
-- trophy (trophies.lua) "trophy.<id>".
local function words(id)
    local d = Pool.def(id)
    if d and d.trophy then return "trophy." .. d.trophy end
    return "card." .. id
end

-- An item's name (a deepened trophy's with its II: trophy.deep).
function Pool.name(id)
    local d = Pool.def(id)
    if d and d.deep then return Lang.t("trophy.deep", { name = Lang.t(words(id) .. ".name") }) end
    return Lang.t(words(id) .. ".name")
end

-- The text of item id at a tier (default I) for a creature (the Eel, the
-- Moray and the Anglerfish read their own for a few: "card.<id>.alt.
-- <creature>.<tier>", and the Tiger its dash refunds, cards.lua
-- REFUND_LINES). english: in English, whatever the language (the rules
-- that read a card's words: cardfx.lua CardFx.canCause, the first-pick
-- guarantee below). A trophy has one text, its number filled in: {n}
-- (a deepened copy's, x1.5: trophies.lua).
function Pool.text(id, creature, tier, english)
    local say = english and Lang.english or Lang.t
    tier = tier or 1
    local d = Pool.def(id)
    if d.trophy then
        local T = require("trophies")
        local n = T.num(nil, d.trophy, d.deep and 2 or 1)
        return say(words(id) .. ".text", { n = T.show(d.trophy, n) })
    end
    local refund = creature and Cards.refundLine(id, creature, tier, say)
    if refund then return refund end
    local alt = creature and ("card." .. id .. ".alt." .. creature .. "." .. tier)
    if alt and Lang.has(alt) then return say(alt) end
    return say("card." .. id .. ".text." .. tier)
end

-- Item id's short text at a tier for the narrow four-card pick (the owner's
-- L6: a short text there, the whole one in the inspect pane): "card.<id>.
-- short.<tier>", or nil (its text fits; a card face cuts what does not:
-- ui_cards.lua drawCardShell). A creature that reads its own text for the
-- card (its words differ) reads its own short, "card.<id>.short.<creature>.
-- <tier>", with {dash} where its refund line has it (Cards.refundDash).
function Pool.short(id, creature, tier)
    local d = Pool.def(id)
    if not d or d.trophy then return nil end
    tier = tier or 1
    if creature and Pool.text(id, creature, tier, true) ~= Pool.text(id, nil, tier, true) then
        local own = "card." .. id .. ".short." .. creature .. "." .. tier
        if not Lang.has(own) then return nil end
        local dash = Cards.refundDash(id, creature, tier)
        return dash and Lang.t(own, { dash = dash }) or Lang.t(own)
    end
    local key = "card." .. id .. ".short." .. tier
    if not Lang.has(key) then return nil end
    return Lang.t(key)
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
    state.items[id] = tier
end

function Pool.held(state, id)
    return (state.items and state.items[id]) and true or false
end

-- Take an item into the run, at tier I. grownAt: the order cards were grown
-- in (fuse.lua: of two pairs ready at once, the partner grown first fuses).
function Pool.take(state, id)
    if not Pool.held(state, id) then
        state.grownN = (state.grownN or 0) + 1
        state.grownAt = state.grownAt or {}
        state.grownAt[id] = state.grownN
    end
    apply(state, id, 1)
end

-- Let a held item go (a slot card replaced by another: body.lua).
function Pool.remove(state, id)
    if state.tiers then state.tiers[id] = nil end
    if state.items then state.items[id] = nil end
    if state.variants then state.variants[id] = nil end
    if state.grownAt then state.grownAt[id] = nil end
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


-- A card's variant (cards.lua VARIANTS): one roll, the rarest first. About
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

-- A plain card (the first shops of a new profile: opts.plain): a common that
-- needs no other card to work.
function Pool.isPlain(id)
    return Pool.rarity(id) == "common" and not Pool.def(id).requires
end

-- Up to n distinct items for a pick, drawn with rng (an rng.lua stream).
-- opts: avoid (ids left out while enough others remain: a reroll shows new
-- items), provides (what the run can use, Traits.provides), held (family
-- counts, Traits.familyCounts), natives (the creature's native families),
-- passed ({ [id] = times passed over }), boss (rare and epic only),
-- banished ({ [id] = true }: never offered), pity (the first Wild card is
-- rare or better), slotOnly (Maw, Fins and Gills cards only: a run's first
-- picks), slot (the parts just opened: NEW_PART cards for each lead the
-- offers, as many as are left, and the rest are dealt as ever, so they can be
-- for those parts too: the molt's shop), plain (plain cards only, while there
-- are enough). A card for a slot not yet open (body.lua) is never offered.
-- A keystone in a boss's spoils (the systems synthesis, 2026-12-02, the
-- owner's pick: keystones as the families' legendaries): at the first boss,
-- one of a family you have grown; from the second, of a family at rank 4.
-- Twin Maws, of no family, is open to all.
Pool.KEYSTONE_RANK = 4
function Pool.keystoneOpen(state, def)
    if not def.family then return true end
    local n = (state.ranks and state.ranks[def.family]) or 0
    local bosses = (state.run and state.run.bosses) or 0
    if bosses >= 2 then return n >= Pool.KEYSTONE_RANK end
    return n >= 1
end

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
        local usable = require("cardfx").canCause(state, def.requires, provides)
            and Cards.forCreature(id, state.creatureId)                   -- (a card's creatures)
            and not (def.needsRank and not require("traits").rank(state, def.family, def.needsRank))   -- (a banner)
            and not require("game").deadPick(state, id)                    -- (Heavy Pearls at the Tiger's width cap)
            and not require("shots").silenced(state, id, 1)                -- (dormant under the grown shot type)
        local rarityOk = not opts.boss or Pool.BOSS_RARITIES[def.rarity or "common"]
        if def.keystone and (not opts.boss or hasKeystone or locked[id]) then rarityOk = false end
        if def.keystone and not Pool.keystoneOpen(state, def) then rarityOk = false end   -- (by family)
        if opts.keystoneOnly and not def.keystone then rarityOk = false end
        local banished = opts.banished and opts.banished[id]
        local slot = Body.slot(id)
        local fits = Body.isOpen(state, slot)
            and not (opts.slotOnly and not (slot and Body.OPENING[slot]))
        if usable and rarityOk and fits and not banished and not Pool.held(state, id) and not (def.shot and hasShot) then
            open[#open + 1] = id
            if not avoidSet[id] then fresh[#fresh + 1] = id end
        end
    end
    if opts.plain then
        local function plainOf(list)
            local out = {}
            for _, id in ipairs(list) do if Pool.isPlain(id) then out[#out + 1] = id end end
            return out
        end
        local simple = plainOf(open)
        if #simple >= n then open, fresh = simple, plainOf(fresh) end
    end
    local pool = (#fresh >= n) and fresh or open

    -- A card for a body part the run has open and empty weighs a little more
    -- (opts.emptyBias; the shop: the owner, 2026-12-01, "the odds being
    -- slightly weighted towards getting cards for unoccupied body parts").
    local empty = {}
    if opts.emptyBias then
        for _, s in ipairs(Body.ORDER) do
            if s ~= "CREST" and Body.isOpen(state, s) and #Body.occupants(state, s) == 0 then empty[s] = true end
        end
    end
    local function weight(id)
        local def = Pool.def(id)
        local w = Pool.RARITY_WEIGHT[def.rarity or "common"] * Pool.PASSED_MUL ^ (passed[id] or 0)
        if empty[Body.slot(id) or ""] then w = w * opts.emptyBias end
        return w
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
            -- (the water: a family neither in it nor grown deals rarely)
            if opts.water and role ~= "build" and not Families.inWater(opts.water, fam) and (held[fam] or 0) <= 0 then
                w = w * Families.OUT_OF_WATER
            end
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
    -- The parts just opened: their sure cards first, by weight.
    local parts = type(opts.slot) == "string" and { opts.slot } or opts.slot or {}
    for _, part in ipairs(parts) do
        local only = {}
        for _, id in ipairs(pool) do if Body.slot(id) == part then only[#only + 1] = id end end
        for _ = 1, Pool.NEW_PART do
            if #picks >= n or #only == 0 then break end
            local id = table.remove(only, draw(only, weight))
            picks[#picks + 1] = id
            for i, x in ipairs(pool) do
                if x == id then table.remove(pool, i); break end
            end
        end
    end
    -- The rest, dealt as ever: their roles count from the first of them.
    local sure = #picks
    while #picks < n and #pool > 0 do
        local role = Pool.ROLES[#picks - sure + 1] or "wild"
        -- (Too few of them for a Wild card, and the pity rule is due: the last.)
        if pityLeft and sure > 0 and #picks == n - 1 then role = "wild" end
        local id = dealOne(role)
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
            -- A new card shapes the Tiger's bite when its own text for the
            -- Tiger names it (its own text for the Tiger; not the lines made only for its
            -- dash refunds' figure, cards.lua REFUND_LINES).
            local own = Cards.live(id) and Lang.has("card." .. id .. ".alt.harpoon_eel.1")
            return own and Pool.text(id, "harpoon_eel", 1, true):lower():find(g, 1, true) ~= nil or false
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
