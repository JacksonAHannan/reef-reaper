-- Reef Reaper -- the shop (the UI overhaul, phase B: research/ui-shop-
-- overhaul.md; the owner's answers in research/design-review.md, "The UI and
-- item overhaul"). Pure Lua: no LOVE calls.
--
-- Meat is experience and currency (the owner: "levels from meat let you
-- select from stat upgrades and then the meat as currency is used to buy
-- body parts. So it doubles as experience and currency."): every meat eaten
-- grows you and fills your purse; spending it never takes a level away.
-- After every wave (before the next tide; after the boss when there is one)
-- the shop opens:
--   buy       an offer, for its price: it grows on its body part (body.lua).
--             A full part gives up its card to the tray, or, the tray full,
--             sells it.
--   tray      TRAY spare cards, not grown (no effect): snap one back onto
--             its part (the part's card trades places with it), or sell it.
--   sell      any card on the body or in the tray, for SELL of what it cost
--             in all (its price and upgrades; a card that came free, half
--             its price).
--   upgrade   a card on the body one tier, for its price times its tier
--             (free while a Blood Tide's free upgrade is kept: freeUpgrades)
--             (I to II its price, II to III twice).
--   reroll    the offers, for REROLL meat, STEP more each time in a shop.
--   mend      the broken chitin, all of it, for MEND meat a Health.LAYER
--             (W70: it no longer regrows).
--   banish    an offer (the run's banishes): it leaves the run's pool.
--   leave     by one of the shop's two tides (tides.lua: Calm Waters and a
--             riskier one): the next wave in that water. (Leaving with no
--             tide goes on to the tide screen, as before the owner put the
--             tides in the shop, 2026-11-30.)
-- A card can also be bought straight into the tray, and a grown card moved
-- to the tray (free): the body screen's cards are picked up and moved.
-- A run without the tray yet (a new profile: milestones.lua) sells what a
-- full part gives up; one without banish has no banish.
-- A boss's spoils (the owner's pick, 2026-12-01; it was the old centred
-- draft) open in the same layout (Shop.openSpoils): SPOILS rare or epic
-- cards, free; take one, or upgrade a grown card free instead, and the rest
-- go; reroll and banish as in the shop; then on (the molt's shop, the shop).
-- Prices grow with depth (DEPTH a wave) and with the wave's fish (FISH_PRICES,
-- below), as the meat a wave brings does, and never fall from one shop to the
-- next (Shop.priceFactor). The PRICE numbers are before all of it.
-- Every number here is an Estimate for the owner's playtests: the plan's
-- ratios (research/ui-shop-overhaul.md: common 10, rare 18, epic 30,
-- keystone 40; reroll 3, +2) scaled so wave 1 bought about one common card
-- and a reroll, its intent; then halved, the owner finding them too high
-- in play (2026-11-30): two or three commons in wave 1. The invulnerable bot ate about 145 meat in wave
-- 1, 450 by wave 4, 850 by wave 8, 1100-1500 late (bot levels spitfin 3,
-- 2026-11-30); a player eats less.

local Pool = require("pool")
local Body = require("body")
local PaceLog = require("pacelog")                 -- (what was taken and what was not: playtest/choices-v1.csv)

local Shop = {}

-- Six cards to buy (the owner, 2026-12-01: "there need to be more slots to
-- buy body parts"; was four), seven with the Third Eye: the row narrows to fit.
Shop.SIZE = 6
Shop.MAX = 7
Shop.TRAY = 2
Shop.PRICE = { common = 45, rare = 80, epic = 135, keystone = 180 }   -- halved: "Prices are too high" (the owner, 2026-11-30)
Shop.DEPTH = 0.4                   -- prices x(1 + this per wave after the first)
Shop.TIER_COST = { 1, 1.75, 3.25 } -- an offer at II or III: a little under buying and upgrading
Shop.VARIANT_PRICE = 1.25
Shop.SELL = 0.5
Shop.REROLL, Shop.STEP = 14, 9      -- (by depth too)
-- Mending broken chitin (W70, the owner: "a small charge in meat"): this much
-- for each Health.LAYER (10 points) missing, by depth as the cards are. 50
-- (W73, the owner's pick, 2026-12-08: "50 meat per 10 broken chitin"; W70
-- built 7, a first reroll for the whole 20 of a run's start).
Shop.MEND = 50
Shop.SPOILS = 3                     -- a boss's spoils: cards (the Third Eye's one more)

-- From game.lua (Shop.bind).
local B = {}
function Shop.bind(t) for k, v in pairs(t) do B[k] = v end end

-- Whether the run has system (milestones.lua).
local function has(state, system) return require("milestones").runHas(state, system) end

-- The tray's places in this run: TRAY, or none before it is open.
function Shop.traySize(state) return has(state, "tray") and Shop.TRAY or 0 end
-- Whether a card more would fit the tray.
function Shop.trayFree(state) return #(state.tray or {}) < Shop.traySize(state) end

-- The pace table (waves.lua Waves.BUDGET_BY_WAVE, 2026-12-05) brings x times
-- the fish, so x times the meat, and meat is the purse too. FISH_PRICES on:
-- prices, upgrades and rerolls grow by the same x (waves.lua Waves.fishScale)
-- and the shop keeps the pace it had before the table, as the levels do. Off:
-- by depth alone. On by the orchestrator's decision, under the owner's
-- delegation (2026-12-05: research/pacing-proposal.md, local).
Shop.FISH_PRICES = true
-- The table gives some waves far fewer fish than the one before (7, 9, 11),
-- and prices never fall from one shop to the next (the orchestrator,
-- 2026-12-05, under the owner's delegation): over the run's FIT_WAVES the
-- factor is the closest one that never falls. Where it rises already it is
-- left alone; a stretch that dips shares one factor, its geometric mean, so
-- the run's meat buys about what it did. Past them (endless) it never goes
-- back down.
Shop.FIT_WAVES = 12

-- A wave's own factor: depth, and its fish (FISH_PRICES).
local function waveFactor(n)
    local d = 1 + Shop.DEPTH * (n - 1)
    if Shop.FISH_PRICES then d = d * require("waves").fishScale(n) end
    return d
end

-- What the PRICE numbers are multiplied by in the shop after wave. At a
-- Threat level (threat; a run's state.threat), times its fish factor
-- (threat.lua Threat.fishFactor: the fish a wave holds, so the meat it
-- brings, are x0.70 at Threat 0 up to x1.00 at Threat 5, the owner,
-- 2026-12-06), so a run's meat buys about what it did: it scales every price
-- alike, so the never-falling fit below is the same.
function Shop.priceFactor(wave, threat)
    local mul = (threat and Shop.FISH_PRICES) and require("threat").fishFactor(threat) or 1
    return mul * Shop.basePriceFactor(wave)
end

function Shop.basePriceFactor(wave)
    wave = math.max(1, wave or 1)
    local at = math.min(wave, Shop.FIT_WAVES)
    local logs = {}
    for n = 1, Shop.FIT_WAVES do logs[n] = math.log(waveFactor(n)) end
    -- (isotonic regression in its min-max form)
    local fit = -math.huge
    for i = 1, at do
        local sum, low = 0, math.huge
        for j = i, Shop.FIT_WAVES do
            sum = sum + logs[j]
            if j >= at then low = math.min(low, sum / (j - i + 1)) end
        end
        fit = math.max(fit, low)
    end
    local f = (math.abs(fit - logs[at]) < 1e-12) and waveFactor(at) or math.exp(fit)
    for n = Shop.FIT_WAVES + 1, wave do f = math.max(f, waveFactor(n)) end
    return f
end

-- The wave's fish scale as the shop prices it: for the meat that grows along
-- with the prices (descent.lua's stops, keystones.lua's Meat Shield).
function Shop.fishScale(wave, threat)
    wave = math.max(1, wave or 1)
    return Shop.priceFactor(wave, threat) / (1 + Shop.DEPTH * (wave - 1))
end

-- An offer's price: its rarity's, by depth, its tier and its variant.
function Shop.price(state, id, tier, variant)
    local base = Shop.PRICE[Pool.rarity(id)] or Shop.PRICE.common
    local p = base * Shop.priceFactor(state.wave, state.threat or 0) * Shop.TIER_COST[math.max(1, math.min(Pool.MAX_TIER, tier or 1))]
    if variant then p = p * Shop.VARIANT_PRICE end
    return math.floor(p + 0.5)
end

-- What upgrading a grown card one tier costs (nil at III).
function Shop.upgradeCost(state, id)
    local t = Pool.tier(state, id)
    if t < 1 or t >= Pool.MAX_TIER then return nil end
    return math.floor(Shop.PRICE[Pool.rarity(id)] * Shop.priceFactor(state.wave, state.threat or 0) * t * require("cardfx").upgradeMul(state, id) + 0.5)   -- (Twin Maws II)
end

-- What selling a card brings: SELL of what it cost (paid), or of its price.
function Shop.sellValue(state, id, paid)
    paid = paid or (state.paid and state.paid[id]) or Shop.price(state, id, 1)
    return math.floor(paid * Shop.SELL + 0.5)
end

local function addPurse(state, n)
    state.purse = (state.purse or 0) + n
end

-- Open the shop: its offers, drawn as a pick's are.
-- After a molt (state.shopSlots, set by game.lua) the opening offers are sure
-- to hold cards for each part it grew (pool.lua Pool.NEW_PART), the rest dealt
-- as ever. The opening deal only: a reroll's and a banish's follow the usual
-- rules (shop.newParts).
function Shop.open(state)
    state.mode = "shop"
    state.shop = { rerolls = 0, offers = {}, variants = {}, tiers = {}, gifts = {}, molt = state.shopSlots,
        newParts = state.shopSlots }
    -- Between waves the creature heals a share of its most health (W52, the
    -- owner's pick, 2026-12-07: health.lua Health.SHOP_HEAL; no full heal,
    -- and meat heals nothing). (Not at a boss's spoils: Shop.openSpoils.)
    local H = require("health")
    state.shop.healed = B.heal and B.heal(state, H.hpMax(state) * H.SHOP_HEAL) or 0
    Shop.deal(state)
    state.shop.newParts = nil
    -- The pity count (Pool.PITY_AFTER; the owner's pick, 2026-12-08: it only
    -- rose on level-pick drafts, which no longer open): a shop whose opening
    -- deal has no rare or better counts one, any rare or better clears it.
    local rare = false
    for _, id in ipairs(state.shop.offers) do
        if Pool.rarity(id) ~= "common" then rare = true end
    end
    state.pityCount = rare and 0 or ((state.pityCount or 0) + 1)
    state.shop.tides = require("tides").offer(state.draftRng)   -- the next wave's water: how you leave
    -- (before a themed wave: each water's theme, once routes are open)
    state.shop.routes = has(state, "routes") and require("waves").routes(state.run, state.wave + 1) or nil
    B.emit(state, "shopopen", state.world.w / 2, state.world.h / 2)
    if state.shopSlots then B.emit(state, "moltpick", state.world.w / 2, state.world.h / 2) end
end

-- A boss's spoils: its rare and epic cards, free, in the shop's layout; after
-- a trophy, a keystone pick, or those cards again when no keystone can be dealt
-- (one grown already, or none open; the owner's pick, 2026-12-05: the screen
-- was skipped, and the free upgrade with it).
function Shop.openSpoils(state)
    state.mode = "shop"
    state.shop = { spoils = true, from = state.spoilsFrom, rerolls = 0, offers = {}, variants = {}, tiers = {}, gifts = {},
        keystones = state.keystoneSpoils }
    Shop.deal(state)
    state.keystoneSpoils = nil
    if state.shop.keystones and #state.shop.offers == 0 then
        state.shop.keystones = nil
        Shop.deal(state)
    end
    B.emit(state, "spoilsopen", state.world.w / 2, state.world.h / 2)
end

-- Whether the spoils are still to take (none taken yet).
local function spoilsOpen(state)
    local s = state.shop
    return (s and s.spoils and not s.taken) and true or false
end
Shop.spoilsOpen = spoilsOpen

-- Every offer still in the row goes untaken (the choices log).
local function passAll(state)
    for i = 1, #state.shop.offers do PaceLog.shopOffer(state, i, "skip", Shop.offerPrice(state, i)) end
end

-- One taken (a card, or a grown card's free upgrade): the rest go.
local function takeSpoils(state)
    local s = state.shop
    passAll(state)
    s.taken = true
    s.offers, s.variants, s.tiers, s.gifts = {}, {}, {}, {}
end

-- How many offers a shop deals: the Third Eye's extra card too.
function Shop.size(state)
    if state.shop and state.shop.spoils then return math.min(Shop.MAX, Shop.SPOILS + (state.extraCards or 0)) end
    return math.min(Shop.MAX, Shop.SIZE + (state.extraCards or 0))
end

-- Dress offers (variants, tiers). The Deep Dark's gift (state.tierUp)
-- raises them all a tier, free: it is not in the price, and the first card
-- bought spends it (the others drop back).
local function dress(state, offers)
    local gift = state.tierUp or 0
    state.tierUp = 0
    local d = { offers = offers }
    B.dress(state, d)
    state.tierUp = gift
    d.gifts = {}
    for i in ipairs(offers) do
        local t = math.min(Pool.MAX_TIER, d.tiers[i] + gift)
        d.gifts[i], d.tiers[i] = t - d.tiers[i], t
    end
    return d
end

function Shop.deal(state, avoid)
    local s = state.shop
    s.offers = B.offers(state, Shop.size(state), avoid)
    local d = dress(state, s.offers)
    s.variants, s.tiers, s.gifts = d.variants, d.tiers, d.gifts
end

-- What offer i costs (its gift tiers free).
function Shop.offerPrice(state, i)
    local s = state.shop
    local id = s and s.offers[i]
    if not id then return nil end
    if s.spoils then return 0 end                         -- (a boss's spoils: free)
    return Shop.price(state, id, (s.tiers[i] or 1) - ((s.gifts and s.gifts[i]) or 0), s.variants[i])
end

-- Take id into the body at tier with variant (and what was paid for it).
local function grow(state, id, tier, variant, paid)
    Pool.take(state, id)
    for _ = 2, tier do Pool.upgrade(state, id) end
    if variant then state.variants[id] = variant end
    state.paid = state.paid or {}
    state.paid[id] = paid
end

-- Let a grown card go from the body; returns its record.
local function ungrow(state, id)
    local rec = { id = id, tier = Pool.tier(state, id), variant = state.variants and state.variants[id],
                  paid = state.paid and state.paid[id] }
    Pool.remove(state, id)
    if state.paid then state.paid[id] = nil end
    return rec
end

-- A card leaving its part for a new one: to the tray, or sold when full.
-- Returns "tray" or "sold" and the meat from a sale.
local function makeRoom(state, old)
    local rec = ungrow(state, old)
    state.tray = state.tray or {}
    if Shop.trayFree(state) then
        state.tray[#state.tray + 1] = rec
        return "tray", 0
    end
    local v = Shop.sellValue(state, old, rec.paid)
    addPurse(state, v)
    return "sold", v
end

-- Take offer i out of the row, its lists in step. The variants list has
-- holes (most offers roll none), which table.remove does not shift past, so
-- each list shifts by the offers' count.
local function dropOffer(s, i)
    local n = #s.offers
    for _, list in ipairs({ s.offers, s.variants, s.tiers, s.gifts }) do
        for k = i, n - 1 do list[k] = list[k + 1] end
        list[n] = nil
    end
end
Shop.dropOffer = dropOffer

-- A card just grown can bring the Anglerfish's glow to its cap (game.lua
-- Game.GLOW_CAP, the owner's pick, 2026-12-06): the offers that would widen
-- it more go from the row (a Maw card that would grow another Maw).
local function dropGlowPast(state)
    local s = state.shop
    if not s then return end
    for j = #s.offers, 1, -1 do
        if require("game").glowDead(state, s.offers[j], (s.variants or {})[j]) then dropOffer(s, j) end
    end
end

-- Pay for offer i (false when short): the Deep Dark's gift is spent on it,
-- and the other offers drop back.
local function pay(state, i)
    local s = state.shop
    local price = Shop.offerPrice(state, i)
    if (state.purse or 0) < price then return nil end
    state.purse = state.purse - price
    if (state.tierUp or 0) > 0 then
        state.tierUp = 0
        for j in ipairs(s.offers) do
            if j ~= i then s.tiers[j] = s.tiers[j] - (s.gifts[j] or 0) end
            s.gifts[j] = 0
        end
    end
    return price
end

-- Buy offer i. Returns true and the id, what happened to the card it
-- displaced (nil, "tray" or "sold"), and that card's id.
function Shop.buy(state, i)
    local s = state.shop
    if state.mode ~= "shop" or not s then return false end
    local id = s.offers[i]
    if not id then return false end
    local tier, variant = s.tiers[i] or 1, s.variants[i]
    if not require("body").isOpen(state, require("body").slot(id)) then return false end
    local price = pay(state, i)
    if not price then return false end
    local old = Body.replaces(state, id, variant)
    local fate
    if old then fate = makeRoom(state, old) end
    grow(state, id, tier, variant, price)
    if variant then state.run.variants[#state.run.variants + 1] = { id = id, variant = variant } end
    state.run.picks[#state.run.picks + 1] = id
    PaceLog.shopOffer(state, i, "buy", price, old and (old .. ":" .. fate))
    dropOffer(s, i)
    if s.spoils then takeSpoils(state) end
    B.apply(state)
    dropGlowPast(state)
    local x, y = B.playerCenter(state)
    B.emit(state, "shopbuy", x, y, { id = id, tier = tier, price = price, old = old, fate = fate })
    return true, id, fate, old
end

-- Buy offer i into the tray, a spare not grown, while a space is free.
function Shop.buyToTray(state, i)
    local s = state.shop
    if state.mode ~= "shop" or not s or not s.offers[i] then return false end
    state.tray = state.tray or {}
    if not Shop.trayFree(state) then return false end
    local id, tier, variant = s.offers[i], s.tiers[i] or 1, s.variants[i]
    local price = pay(state, i)
    if not price then return false end
    state.tray[#state.tray + 1] = { id = id, tier = tier, variant = variant, paid = price }
    if variant then state.run.variants[#state.run.variants + 1] = { id = id, variant = variant } end
    state.run.picks[#state.run.picks + 1] = id
    PaceLog.shopOffer(state, i, "tray", price)
    dropOffer(s, i)
    if s.spoils then takeSpoils(state) end
    local x, y = B.playerCenter(state)
    B.emit(state, "shopbuy", x, y, { id = id, tier = tier, price = price, tray = true })
    return true, id
end

-- Move a grown card off the body into the tray (free), while a space is free
-- (not a fused card: it is one combined card with its partner, sold whole).
function Shop.toTray(state, id)
    if state.mode ~= "shop" or not (id and Pool.held(state, id)) then return false end
    if require("fuse").ofCard(state, id) then return false end
    state.tray = state.tray or {}
    if not Shop.trayFree(state) then return false end
    state.tray[#state.tray + 1] = ungrow(state, id)
    B.apply(state)
    return true
end

-- Sell a card on the body (id) or in the tray (tray index n).
function Shop.sell(state, id, n)
    if state.mode ~= "shop" then return false end
    local v
    local function sold(card, tier, variant, value, note)       -- (the choices log)
        PaceLog.choice(state, PaceLog.shopAt(state.shop), "sell",
            { id = card, tier = tier, variant = variant, price = value, note = note })
    end
    local spare, gone
    if n then
        local rec = state.tray and state.tray[n]
        if not rec then return false end
        v = Shop.sellValue(state, rec.id, rec.paid)
        table.remove(state.tray, n)
        id, spare, gone = rec.id, "tray", { rec }
    else
        if not (id and Pool.held(state, id)) then return false end
        -- A fused card sells whole: both its cards, and the fusion ends.
        local f = require("fuse").ofCard(state, id)
        local ids = f and { f.a, f.b } or { id }
        v, gone = 0, {}
        for _, k in ipairs(ids) do
            local rec = ungrow(state, k)
            gone[#gone + 1] = rec
            v = v + Shop.sellValue(state, k, rec.paid)
        end
        B.apply(state)
        if f then
            addPurse(state, v)
            for _, rec in ipairs(gone) do sold(rec.id, rec.tier, rec.variant, Shop.sellValue(state, rec.id, rec.paid)) end
            local x, y = B.playerCenter(state)
            B.emit(state, "shopsell", x, y, { id = id, value = v, duo = f.duo, a = f.a, b = f.b })
            return true, v
        end
    end
    addPurse(state, v)
    sold(id, gone[1].tier, gone[1].variant, v, spare)
    local x, y = B.playerCenter(state)
    B.emit(state, "shopsell", x, y, { id = id, value = v })
    return true, v
end

-- Snap tray card n back onto its part; the part's card (if full) takes its
-- place in the tray.
function Shop.fromTray(state, n)
    if state.mode ~= "shop" then return false end
    local rec = state.tray and state.tray[n]
    if not rec then return false end
    if not Body.isOpen(state, Body.slot(rec.id)) then return false end
    local old = Body.replaces(state, rec.id, rec.variant)
    table.remove(state.tray, n)
    if old then table.insert(state.tray, n, ungrow(state, old)) end
    grow(state, rec.id, rec.tier, rec.variant, rec.paid)
    B.apply(state)
    dropGlowPast(state)
    return true, old
end

-- Whether an upgrade here is free: a boss's spoils not yet taken (the
-- upgrade is the take), or a Blood Tide's free upgrade kept.
function Shop.freeUpgrade(state)
    return spoilsOpen(state) or (state.freeUpgrades or 0) > 0
end

-- Upgrade a grown card one tier (free, spending a kept free upgrade).
function Shop.upgrade(state, id)
    if state.mode ~= "shop" then return false end
    local cost = Shop.upgradeCost(state, id)
    if not cost then return false end
    local spoils = spoilsOpen(state)
    local free = Shop.freeUpgrade(state)
    if free then cost = 0 end
    if (state.purse or 0) < cost then return false end
    if spoils then takeSpoils(state)                          -- (instead of a card)
    elseif free then state.freeUpgrades = state.freeUpgrades - 1 end
    state.purse = state.purse - cost
    Pool.upgrade(state, id)
    state.paid = state.paid or {}
    state.paid[id] = (state.paid[id] or Shop.price(state, id, 1)) + cost
    state.run.upgrades[#state.run.upgrades + 1] = id
    PaceLog.choice(state, PaceLog.shopAt(state.shop), "upgrade",
        { id = id, tier = Pool.tier(state, id), variant = state.variants and state.variants[id], price = cost })
    B.apply(state)
    return true, Pool.tier(state, id)
end

-- What mending the broken chitin costs, and how much is broken; nil when it
-- is whole.
function Shop.mendCost(state)
    local broken = require("health").broken(state)
    if broken < 0.5 then return nil end
    local cost = Shop.MEND * broken / require("health").LAYER * Shop.priceFactor(state.wave, state.threat or 0)
    return math.max(1, math.floor(cost + 0.5)), broken
end

-- Mend it, whole, for its price (not at a boss's spoils: no meat is spent
-- there but on rerolls).
function Shop.mend(state)
    local s = state.shop
    if state.mode ~= "shop" or not s or s.spoils then return false end
    local cost = Shop.mendCost(state)
    if not cost or (state.purse or 0) < cost then return false end
    state.purse = state.purse - cost
    local mended = require("health").mend(state)
    PaceLog.choice(state, PaceLog.shopAt(s), "mend", { price = cost })
    return true, mended
end

function Shop.rerollCost(state)
    return math.floor((Shop.REROLL + Shop.STEP * ((state.shop and state.shop.rerolls) or 0)) * Shop.priceFactor(state.wave, state.threat or 0) + 0.5)
end

function Shop.reroll(state)
    local s = state.shop
    if state.mode ~= "shop" or not s or (s.spoils and s.taken) then return false end
    local cost = Shop.rerollCost(state)
    if (state.purse or 0) < cost then return false end
    state.purse = state.purse - cost
    s.rerolls = s.rerolls + 1
    passAll(state)
    PaceLog.choice(state, PaceLog.shopAt(s), "reroll", { price = cost })
    Shop.deal(state, s.offers)
    return true
end

-- Banish offer i: gone from the run's pool; one new offer in its place.
function Shop.banish(state, i)
    local s = state.shop
    if state.mode ~= "shop" or not s or (state.banishes or 0) <= 0 or not s.offers[i] then return false end
    if not has(state, "banish") then return false end
    state.banishes = state.banishes - 1
    state.banished = state.banished or {}
    local id = s.offers[i]
    state.banished[id] = true
    PaceLog.shopOffer(state, i, "banish", Shop.offerPrice(state, i))
    local new = B.offers(state, 1, s.offers)[1]
    if new then
        s.offers[i] = new
        local d = dress(state, { new })
        s.variants[i], s.tiers[i], s.gifts[i] = d.variants[1], d.tiers[1], d.gifts[1]
    else
        dropOffer(s, i)
    end
    return true, id
end

-- Leave by tide i of the shop's two (the next wave begins in it), or with
-- none (the tide screen).
function Shop.leave(state, i)
    if state.mode ~= "shop" then return false end
    if state.shop and state.shop.spoils then
        -- A boss's spoils: on (the molt's shop, the shop, then the tide).
        passAll(state)
        state.shop = nil
        B.continue(state)
        return true
    end
    local tides = state.shop and state.shop.tides
    if i and not (tides and tides[i]) then return false end
    -- Levels still banked: their picks first (the Den), then this leave.
    if (state.levelsBanked or 0) > 0 then return B.grow(state, i or true) end
    state.shopLeaveNext = nil
    state.pendingTides = tides
    state.pendingRoutes = state.shop and state.shop.routes
    if state.shop then passAll(state) end
    state.shop, state.shopSlots = nil, nil
    state.shopDone = true
    B.continue(state)
    if i and state.mode == "tide" then return B.chooseTide(state, i) end
    return true
end

return Shop
