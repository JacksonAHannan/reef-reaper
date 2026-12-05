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
--             damage"; StatBuffs.def). The Medusa's alone since the owner,
--             2026-12-05: "get rid of poison upgrades for all creatures
--             other than Medusa. Have the venom class give 10% to poison for
--             common cards so that other creatures can still build poison":
--             the chance retired from the picks, a run's stacks still
--             counting (as Swifter Spit's), and each common Venom card grown
--             adds its own chance (families.lua EACH; StatBuffs.poisonChance).
--   Acidic    each stack: a hit's ACID_CHANCE to corrode the fish a stack
--             (Acid's mark, marks.lua), as Venomous poisons. (The owner's
--             pick, 2026-12-02; it was its own flat 15% a stack for 3 s,
--             called corrode but not the mark, so Acid's rules missed it.)
-- (The nine pure-number cards folded into these; the buffs keep their art.)
-- Retired (the owner, 2026-12-02): Extra Dash ("Instead of having dashes as
-- a stat upgrade, lets have each fin part give +1 dash": traits.lua, a dash
-- a Fins card) and the Anglerfish's Drawing Glow ("it doesn't improve your
-- run and if anything makes it harder").
-- The creature builds (the owner's picks, 2026-12-01; research/creature-
-- builds-study.md, local): Swifter Spit retired (+12% glob speed rarely
-- decided a hit); Venomous and Acidic ride every attack that marks (the
-- glow at half chance, the dash burst, the Moray's Jaw ring), not only the
-- spit; Sharper named for what it feeds (the Medusa's sting and poison,
-- the Anglerfish's glow, which it now feeds); and each creature's own
-- (only: the creature it is for; cap: stacks at most).
-- For the Moray, whose weapon is its Jaw (creatures.lua jawWeapon), Sharper,
-- Quicker and Swifter are the Jaw's (StatBuffs.JAW; game.lua applies them),
-- and Wider Jaw is its own (the owner, 2026-12-01: "a stat upgrade, specific
-- to the moray eel, to increase the radius that the jaw hits in"): the
-- bite JAW_WIDER wider a stack (on a boss, harder too: game.lua jawDevour).

local StatBuffs = {}

StatBuffs.VENOM_CHANCE = 0.2            -- Venomous: a stack's chance to poison
StatBuffs.ACID_CHANCE = 0.2             -- Acidic: a stack's chance to corrode a stack
StatBuffs.ORDER = { "sharper", "quicker", "swifter", "wider", "gullet", "pierce", "burst", "lunge", "linger", "numb", "nacre", "gulp",
    "tail", "shell", "hungrier", "keener", "glow", "venomous", "quickvenom", "acidic" }
-- (swifter: Swifter Spit is retired from the picks, its stacks still
-- counting; the Moray's Swifter Jaw is offered: the owner's pick, 2026-12-02)
StatBuffs.JAW_WIDER = 0.10              -- Wider Jaw: the bite's radius, a stack
StatBuffs.HUNGRIER_CAP = 5              -- Hungrier: stacks at most (the owner's pick, 2026-12-01)
StatBuffs.SPREAD = { chance = 0.20, r = 130 }   -- Spreading Venom: a stack's chance; the reach, px (Death Bloom's)

-- name, the line shown, the art (an item whose icon it borrows), who may
-- have it (needs: a Traits.provides key; aura: the Anglerfish).
StatBuffs.DEFS = {
    sharper  = { name = "Sharper", short = "+10% DAMAGE", text = "+10% damage", art = "heavy_rounds" },
    quicker  = { name = "Quicker Spit", short = "+10% SPIT RATE", text = "+10% spit rate", art = "rapid_fire", needs = "glob" },
    swifter  = { name = "Swifter Spit", short = "+12% GLOB SPEED", text = "+12% glob speed", art = "velocity", needs = "glob",
                 retired = true },
    -- (10% steps from 5%: the owner's pick, 2026-12-03.)
    tail     = { name = "Stronger Tail", short = "+10% SWIM AND DASH", text = "+10% swim speed; dashes regrow 10% sooner", art = "thrusters" },
    wider    = { name = "Wider Jaw", short = "+10% JAW BITE", text = "The Jaw bites 10% wider", art = "thrashing_jaw", jaw = true },
    -- each creature's own
    gullet   = { name = "Deeper Gullet", short = "+1 JAW CHARGE", text = "Hold 1 more Jaw charge (3 at most)", art = "twin_jaw",
                 jaw = true, cap = 3 },
    pierce   = { name = "Piercing Spit", short = "+1 PIERCE", text = "Your globs pass through 1 more fish (3 at most)",
                 art = "pierce", only = "spitfin", cap = 3 },
    -- (Wider Burst until the Eel's snap, 2026-12-04: the same stat, its length.
    -- Its cap, 2026-12-05: twice its base, every source counting; game.lua SNAP.)
    burst    = { name = "Longer Bite", short = "+10% BITE", text = "Your dash's bite reaches 10% farther (twice its base at most)",
                 art = "nettle_burst", only = "harpoon_eel" },
    -- Quicker Lunge, the Eel's rate (the owner's pick, 2026-12-03, for Longer
    -- Lunge: its burst and harpoon went off where the dash ended, so a longer
    -- dash carried them past the fish it was aimed at, 18% fewer a stack in
    -- the lab; the Eel's dash is its weapon, and it has no Quicker Spit).
    lunge    = { name = "Quicker Lunge", short = "+10% DASH REGROWTH", text = "Your dashes regrow 10% sooner", art = "death_roll",
                 only = "harpoon_eel" },
    -- Spreading Venom (the owner's pick, 2026-12-03, for Lingering Venom: a
    -- longer poison measured nothing, the fish dead first and a boss's kept
    -- topped up by the stings): game.lua Game.spreadVenom, SPREAD below.
    linger   = { name = "Spreading Venom", short = "20% POISON SPREADS",
                 text = "A poisoned fish's death has a 20% chance to pass its poison on",
                 art = "jellyfish_halo", only = "glass_medusa" },
    numb     = { name = "Numbing Sting", short = "+4% PARALYSE", text = "+4% chance a sting paralyses (to +20%)",
                 art = "numbing_spit", only = "glass_medusa", cap = 5 },
    -- (The owner's pick, 2026-12-02: poison's speed as its own pick, every
    -- poison of yours, the cards' too; a step of 10%.)
    quickvenom = { name = "Quicker Venom", short = "+10% POISON SPEED", text = "All your poison burns 10% faster",
                 art = "venom_flare", only = "glass_medusa" },
    -- (+5% damage and +10% size a stack: the owner's pick, 2026-12-03, an
    -- exception to the 10% damage step.)
    -- (+20% size a stack and Wide Gullet's +20% reach: the owner's picks,
    -- 2026-12-03, from the lab: +10% size measured 3% a stack on a school.)
    nacre    = { name = "Thicker Nacre", short = "+5% HIT +20% SIZE", text = "Your shells hit 5% harder and grow 20% bigger",
                 art = "pearl_spit", only = "deepshell" },
    gulp     = { name = "Wide Gullet", short = "+20% SWALLOW", text = "You swallow shots and bite from 20% farther",
                 art = "nacre_throat", only = "deepshell" },
    shell    = { name = "Thicker Shell", short = "+1 CHITIN LAYER", text = "+1 chitin layer (one a depth)", art = "hull_plating" },
    -- (Hungrier takes Keener Light's reach: the owner's pick, 2026-12-03; it
    -- only saved chasing meat. Keener Light is retired, its stacks counting.)
    hungrier = { name = "Hungrier", short = "+10% MEAT +30% REACH",
                 text = "+10% meat (to grow and spend), pulled from 30% farther (5 at most)", art = "gorge" },
    keener   = { name = "Keener Light", short = "+30% MEAT REACH", text = "Meat comes from 30% further", art = "lure_light",
                 retired = true },
    glow     = { name = "Wider Glow", short = "+10% AURA REACH", text = "+10% aura reach", art = "lantern_bulb", aura = true },
    -- (Retired from the picks, 2026-12-05: the Glass Medusa's own, STINGER
    -- below, is offered; a run's stacks of this still count.)
    venomous = { name = "Venomous", short = "20% HITS POISON", text = "20% of your hits poison fish (half by the glow)",
                 art = "venom_glands", needsAny = { "glob", "burst", "aura", "jawlaunch" }, retired = true },
    acidic   = { name = "Acidic", short = "20% HITS CORRODE", text = "20% of your hits corrode fish (half by the glow)",
                 art = "caustic_burst", needsAny = { "glob", "burst", "aura", "jawlaunch" } },
}

-- Sharper for the Medusa (its damage is its sting and poison: a stack's
-- poison scales with damage) and the Anglerfish (it feeds the glow too).
StatBuffs.STING_SHARPER = { name = "Sharper Sting", short = "+10% STING", text = "+10% sting and poison damage",
    art = "heavy_rounds" }
-- (row: the stats row its pick card shows, of those it changes)
StatBuffs.GLOW_SHARPER = { name = "Brighter Glow", short = "+10% GLOW BURN", text = "Your glow burns 10% hotter",
    art = "heavy_rounds", row = "GLOW BURN" }
StatBuffs.GLOW_CHANCE = 0.5             -- Venomous by the glow: its chance x this (a school, twice a second)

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

-- The Moray's (its weapon is its Jaw): the spit's buffs go to the Jaw.
StatBuffs.JAW = {
    sharper = { name = "Sharper Jaw", short = "+10% JAW DAMAGE", text = "+10% Jaw damage", art = "heavy_rounds" },
    quicker = { name = "Jaw Regrowth", short = "+10% JAW REGROWTH", text = "The Jaw regrows 10% sooner", art = "rapid_fire" },
    -- (Retired, the owner's pick, 2026-12-03: the Jaw's speed never held the
    -- Moray back, +25% a stack measuring nothing; a stack taken still counts.)
    swifter = { name = "Swifter Jaw", short = "+12% JAW SPEED", text = "The Jaw flies and snaps back 12% faster", art = "velocity",
                retired = true },
}
-- The Anglerfish's (its glow is its weapon): the spit rate's buff quickens
-- its pulse (game.lua deriveStats; the owner, 2026-12-02).
StatBuffs.GLOW = {
    quicker = { name = "Quicker Glow", short = "+10% PULSE RATE", text = "Your glow pulses 10% faster", art = "rapid_fire" },
}
local function glower(state)
    local c = state and state.creatureId and require("creatures").get(state.creatureId)
    return (c and c.aura) and true or false
end
StatBuffs.glower = glower

local function jawWeapon(state)
    local c = state and state.creatureId and require("creatures").get(state.creatureId)
    return (c and c.jawWeapon) and true or false
end

-- kind's definition for this run: the Medusa's Venomous is its own, and the
-- Moray's spit buffs are its Jaw's.
function StatBuffs.def(kind, state)
    if kind == "venomous" and stinger(state) then return StatBuffs.STINGER end
    if StatBuffs.JAW[kind] and jawWeapon(state) then return StatBuffs.JAW[kind] end
    if kind == "sharper" and stinger(state) then return StatBuffs.STING_SHARPER end
    if kind == "sharper" and glower(state) then return StatBuffs.GLOW_SHARPER end
    if StatBuffs.GLOW[kind] and glower(state) then return StatBuffs.GLOW[kind] end
    return StatBuffs.DEFS[kind]
end

local function count(state, kind)
    return (state.statBuffs and state.statBuffs[kind]) or 0
end
StatBuffs.count = count

-- Whether the run may be offered kind: its creature can use it, and a
-- Thicker Shell at most once a depth.
function StatBuffs.allowed(state, kind, provides, aura, sector)
    local d = StatBuffs.def(kind, state)
    if d.retired then return false end
    if require("game").deadPick(state, kind) then return false end      -- (Longer Bite at the Tiger's reach cap)
    if d.needs and not (provides and provides[d.needs]) then return false end
    if d.needsAny then
        local any = false
        for _, k in ipairs(d.needsAny) do if provides and provides[k] then any = true end end
        if not any then return false end
    end
    if d.only and not (state and state.creatureId == d.only) then return false end
    if d.cap and count(state, kind) >= d.cap then return false end
    if d.aura and not aura then return false end
    if d.jaw and not jawWeapon(state) then return false end            -- (the Moray's own)
    if kind == "shell" and state.shellDepths and state.shellDepths[sector or 1] then return false end
    if kind == "hungrier" and count(state, "hungrier") >= StatBuffs.HUNGRIER_CAP then return false end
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
    -- (Every 6% buff now 10%: the owner's pick, 2026-12-03.)
    if n("quicker") > 0 then out[#out + 1] = { stat = "fireCooldown", mul = 1 / (1 + 0.10 * n("quicker")) } end
    if n("swifter") > 0 then out[#out + 1] = { stat = "bulletSpeed", mul = 1 + 0.12 * n("swifter") } end
    if n("tail") > 0 then
        out[#out + 1] = { stat = "moveSpeed", mul = 1 + 0.10 * n("tail") }
        out[#out + 1] = { stat = "dashCooldown", mul = 1 / (1 + 0.10 * n("tail")) }
    end
    if n("wider") > 0 then out[#out + 1] = { stat = "jawRadius", mul = 1 + StatBuffs.JAW_WIDER * n("wider") } end
    if n("sharper") > 0 and glower(state) then out[#out + 1] = { stat = "lureDamage", mul = 1 + 0.10 * n("sharper") } end
    if n("gullet") > 0 then out[#out + 1] = { stat = "bombMax", add = math.min(3, n("gullet")) } end
    if n("pierce") > 0 then out[#out + 1] = { stat = "globPierce", add = math.min(3, n("pierce")) } end
    if n("burst") > 0 then out[#out + 1] = { stat = "burstRadius", mul = 1 + 0.10 * n("burst") } end
    if n("lunge") > 0 then out[#out + 1] = { stat = "dashCooldown", mul = 1 / (1 + 0.10 * n("lunge")) } end
    -- (linger, Spreading Venom: no stat; game.lua Game.spreadVenom reads its stacks)
    if n("numb") > 0 then out[#out + 1] = { stat = "stingPara", add = 0.04 * math.min(5, n("numb")) } end
    if n("nacre") > 0 then
        out[#out + 1] = { stat = "shellDamage", mul = 1 + 0.05 * n("nacre") }
        out[#out + 1] = { stat = "shellSize", mul = 1 + 0.20 * n("nacre") }
    end
    if n("gulp") > 0 then out[#out + 1] = { stat = "biteReach", mul = 1 + 0.20 * n("gulp") } end
    if n("shell") > 0 then out[#out + 1] = { stat = "shieldMax", add = n("shell") } end
    if n("hungrier") > 0 then
        out[#out + 1] = { stat = "meatMult", mul = 1 + 0.10 * math.min(StatBuffs.HUNGRIER_CAP, n("hungrier")) }
    end
    if n("keener") > 0 then out[#out + 1] = { stat = "pickupRadius", mul = 1 + 0.30 * n("keener") } end
    if n("hungrier") > 0 then               -- (Keener Light's reach, folded in)
        out[#out + 1] = { stat = "pickupRadius", mul = 1 + 0.30 * math.min(StatBuffs.HUNGRIER_CAP, n("hungrier")) }
    end
    if n("glow") > 0 then out[#out + 1] = { stat = "lureOrbit", mul = 1 + 0.10 * n("glow") } end
    if n("quickvenom") > 0 then out[#out + 1] = { stat = "venomRate", mul = 1 + 0.10 * n("quickvenom") } end
    if n("venomous") > 0 and stinger(state) then          -- the Medusa's: poison bites harder (adds)
        out[#out + 1] = { stat = "venomMul", mul = 1 + StatBuffs.VENOM_DMG * n("venomous") }
    end
    return out
end

-- A hit's chance to poison: Venomous's stacks (a run's from before
-- 2026-12-05) and each common Venom card grown (stats.poisonChance:
-- families.lua EACH), added, with no cap; none for a creature whose stings
-- poison already. stats, buffs: a preview's (the stats screen's).
function StatBuffs.poisonChance(state, stats, buffs)
    if stinger(state) then return 0 end
    local v = ((buffs or state.statBuffs or {}).venomous) or 0
    return StatBuffs.VENOM_CHANCE * v + ((stats or state.stats or {}).poisonChance or 0)
end

-- A hit of yours on fish a (traits.lua onHit), or on a boss part (game.lua
-- markPart): Venomous and the Venom cards' chance to poison, Acidic.
-- (chance: its chance times this; the glow's is half)
function StatBuffs.onHit(state, a, poison, chance)
    local p = StatBuffs.poisonChance(state)
    if p > 0 and state.rng:random() < p * (chance or 1) then poison(state, a) end
    local c = count(state, "acidic")
    if c > 0 and not a.dead and state.rng:random() < StatBuffs.ACID_CHANCE * c * (chance or 1) then
        require("marks").corrode(state, a, 1)
    end
end

return StatBuffs
