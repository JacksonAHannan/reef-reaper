-- Reef Reaper -- stat buffs (the owner's system, 2026-11-30; research/body-
-- system.md 3.6 and 4). Pure Lua: no LOVE calls.
--
-- The owner: "we should add choices for stat buffs. So we'd have
-- evolutions, the set of items, and then stat buffs ... you have to push
-- your limited major buffs for synergies and then for completion have to
-- take weaker cards." A stat buff is small, never runs out and stacks: about
-- a third of a part card. Every level is a pick of stat buffs (the owner,
-- 2026-11-30: "levels from meat let you select from stat upgrades"), drawn
-- favouring kinds the run has stacked least. Stat buffs count toward no family. Besides the plain numbers there
-- are family-flavoured ones (the owner: "also enable stats like poison or
-- acid (acid resulting in enemies taking more damage from sources)"):
--   Venomous  each stack: a 20% chance your hit poisons (Game.poison); for
--             a creature whose own hits poison (the Glass Medusa's stings),
--             +20% poison damage instead (the owner, 2026-11-30: "The poison
--             stat upgrade for the medusa should be to increase poison
--             damage"; StatBuffs.def).
--   Acidic    each stack: a fish you hit takes 5% more from every source
--             for ACID_TIME s.
-- The nine pure-number cards fold into these (FOLDED: never offered; their
-- ids stay for the Collection and saves, and their art is the buffs' art).

local StatBuffs = {}

StatBuffs.ACID_TIME = 3
StatBuffs.ORDER = { "sharper", "quicker", "swifter", "tail", "shell", "hungrier", "keener", "glow", "venomous", "acidic" }

-- name, the line shown, the art (an item whose icon it borrows), who may
-- have it (needs: a Traits.provides key; aura: the Anglerfish).
StatBuffs.DEFS = {
    sharper  = { name = "Sharper", short = "+10% DAMAGE", text = "+10% damage", art = "heavy_rounds" },
    quicker  = { name = "Quicker Spit", short = "+6% SPIT RATE", text = "+6% spit rate", art = "rapid_fire", needs = "glob" },
    swifter  = { name = "Swifter Spit", short = "+12% GLOB SPEED", text = "+12% glob speed", art = "velocity", needs = "glob" },
    tail     = { name = "Stronger Tail", short = "+5% SWIM AND DASH", text = "+5% swim speed; dashes regrow 5% sooner", art = "thrusters" },
    shell    = { name = "Thicker Shell", short = "+1 CHITIN LAYER", text = "+1 chitin layer (one a depth)", art = "hull_plating" },
    hungrier = { name = "Hungrier", short = "+10% MEAT", text = "+10% meat: growth and meat to spend", art = "gorge" },
    keener   = { name = "Keener Light", short = "+30% MEAT REACH", text = "Meat comes from 30% further", art = "lure_light" },
    glow     = { name = "Wider Glow", short = "+6% AURA REACH", text = "+6% aura reach", art = "lantern_bulb", aura = true },
    venomous = { name = "Venomous", short = "20% HITS POISON", text = "Your hits have a 20% chance to poison", art = "venom_glands", needs = "glob" },
    acidic   = { name = "Acidic", short = "HITS CORRODE 15%", text = "Fish you hit take 15% more from everything for 3 s", art = "caustic_burst", needs = "glob" },
}

-- The Glass Medusa's Venomous (its stings poison every fish already).
StatBuffs.VENOM_DMG = 0.2               -- a stack: +20% poison damage (a step of 10%, the owner's rule)
StatBuffs.STINGER = { name = "Venomous", short = "+20% POISON DAMAGE", text = "+20% poison damage",
    art = "venom_glands", needs = "glob" }

-- Whether the run's creature poisons with its own hits (creatures.lua
-- provides.venom: the Glass Medusa).
local function stinger(state)
    local c = state and state.creatureId and require("creatures").get(state.creatureId)
    return (c and c.provides and c.provides.venom) and true or false
end
StatBuffs.stinger = stinger

-- kind's definition for this run: the Medusa's Venomous is its own.
function StatBuffs.def(kind, state)
    if kind == "venomous" and stinger(state) then return StatBuffs.STINGER end
    return StatBuffs.DEFS[kind]
end

-- The pure-number cards the stat buffs replace: never offered now.
StatBuffs.FOLDED = { heavy_rounds = true, exposed_nerve = true, bitter_bile = true, velocity = true,
    thrusters = true, hull_plating = true, gorge = true, lure_light = true, fat_reserves = true }

local function count(state, kind)
    return (state.statBuffs and state.statBuffs[kind]) or 0
end
StatBuffs.count = count

-- Whether the run may be offered kind: its creature can use it, and a
-- Thicker Shell at most once a depth.
function StatBuffs.allowed(state, kind, provides, aura, sector)
    local d = StatBuffs.DEFS[kind]
    if d.needs and not (provides and provides[d.needs]) then return false end
    if d.aura and not aura then return false end
    if kind == "shell" and state.shellDepths and state.shellDepths[sector or 1] then return false end
    return true
end

-- The stat buff a level pick offers, drawn with rng, favouring kinds the
-- run has stacked least (weight 1 / (1 + stacks)). Nil if none fits.
function StatBuffs.roll(rng, state, provides, aura, sector)
    local kinds, total = {}, 0
    for _, k in ipairs(StatBuffs.ORDER) do
        if StatBuffs.allowed(state, k, provides, aura, sector) then
            kinds[#kinds + 1] = k
            total = total + 1 / (1 + count(state, k))
        end
    end
    if #kinds == 0 then return nil end
    local roll = rng:random() * total
    for _, k in ipairs(kinds) do
        roll = roll - 1 / (1 + count(state, k))
        if roll < 0 then return k end
    end
    return kinds[#kinds]
end

-- Take one: a stack more.
function StatBuffs.take(state, kind, sector)
    state.statBuffs = state.statBuffs or {}
    state.statBuffs[kind] = count(state, kind) + 1
    if kind == "shell" then
        state.shellDepths = state.shellDepths or {}
        state.shellDepths[sector or 1] = true
    end
end

-- Stat modifiers (stats.lua format) for the run's stacks.
function StatBuffs.mods(state)
    local out = {}
    local function n(k) return count(state, k) end
    -- Damage buffs come in 10% steps (the owner, 2026-11-30).
    if n("sharper") > 0 then out[#out + 1] = { stat = "damageBonus", add = 0.10 * n("sharper") } end   -- adds (the damage law)
    if n("quicker") > 0 then out[#out + 1] = { stat = "fireCooldown", mul = 1 / (1 + 0.06 * n("quicker")) } end
    if n("swifter") > 0 then out[#out + 1] = { stat = "bulletSpeed", mul = 1 + 0.12 * n("swifter") } end
    if n("tail") > 0 then
        out[#out + 1] = { stat = "moveSpeed", mul = 1 + 0.05 * n("tail") }
        out[#out + 1] = { stat = "dashCooldown", mul = 1 / (1 + 0.05 * n("tail")) }
    end
    if n("shell") > 0 then out[#out + 1] = { stat = "shieldMax", add = n("shell") } end
    if n("hungrier") > 0 then out[#out + 1] = { stat = "meatMult", mul = 1 + 0.10 * n("hungrier") } end
    if n("keener") > 0 then out[#out + 1] = { stat = "pickupRadius", mul = 1 + 0.30 * n("keener") } end
    if n("glow") > 0 then out[#out + 1] = { stat = "lureOrbit", mul = 1 + 0.06 * n("glow") } end
    if n("venomous") > 0 and stinger(state) then          -- the Medusa's: poison bites harder (adds)
        out[#out + 1] = { stat = "venomMul", mul = 1 + StatBuffs.VENOM_DMG * n("venomous") }
    end
    return out
end

-- A hit of yours on fish a (traits.lua onHit): Venomous and Acidic.
function StatBuffs.onHit(state, a, poison)
    local v = count(state, "venomous")
    if v > 0 and not stinger(state) and state.rng:random() < 0.2 * v then poison(state, a) end
    local c = count(state, "acidic")
    if c > 0 then
        a.corrode = 0.15 * c                  -- 15% a stack (the owner, 2026-11-30)
        a.corrodeUntil = (state.waveTime or 0) + StatBuffs.ACID_TIME
    end
end

-- How much more fish a takes now (Acidic), as a multiplier.
function StatBuffs.corrodeMul(state, a)
    if a.corrode and (state.waveTime or 0) < (a.corrodeUntil or 0) then return 1 + a.corrode end
    return 1
end

return StatBuffs
