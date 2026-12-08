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
-- acid (acid resulting in enemies taking more damage from sources)"), each
-- offered only while the creature has a card of its family grown (the owner,
-- 2026-12-08, W77: "certain stat upgrades only show up if a creature has the
-- relevant parts ... Acid as a base upgrade is just kind of out of place";
-- family = a families.lua id, StatBuffs.hasFamily: a bridge card is both its
-- families', a fused or Abyssal card counts, a tray card does not). Stacks
-- taken count for the rest of the run, the family's cards sold or not. A
-- pick that would show fewer cards than usual (a late run, its other kinds
-- capped) is filled with them, cards or not (game.lua offersFor).
--   Venomous  VENOM. Each stack: a 20% chance your hit poisons (Game.poison),
--             added to the common Venom cards' own (families.lua EACH;
--             StatBuffs.poisonChance). For a creature whose own hits poison
--             (the Glass Medusa's stings), +20% poison damage instead, with
--             no gate (the owner, 2026-11-30: "The poison stat upgrade for
--             the medusa should be to increase poison damage"; StatBuffs.def).
--             (The chance was out of the picks from 2026-12-05, when the
--             owner made it the Medusa's alone and gave the common Venom
--             cards their chance, to 2026-12-08, W77.)
--   Acidic    ACID. Each stack: a hit's ACID_CHANCE to corrode the fish a stack
--             (Acid's mark, marks.lua), as Venomous poisons. (The owner's
--             pick, 2026-12-02; it was its own flat 15% a stack for 3 s,
--             called corrode but not the mark, so Acid's rules missed it.)
-- Five more families' picks (the owner, 2026-12-08, W81), each by its
-- family's own mark and rule code (StatBuffs.onHit, onKill, tick):
--   Crackling     LIGHT. 5% of hits paralyse 0.5 s, 5 stacks at most; not the
--                 Medusa's, who has Numbing Sting. Fish only (marks.lua).
--   Spore-Laden   SPORE. 20% of kills release a spore (10% as built; the
--                 owner's pick, 2026-12-08); a spore's kill (any
--                 spore's hit that kills) releases none.
--   Inky          INK. 20% of hits ink 1.5 s, 5 stacks at most (the owner's
--                 pick, 2026-12-08: at 5 every hit inks). Fish only (marks.lua).
--   Bloodletting  BLOOD. 20% of hits add a bleed stack, 5 stacks at most (the
--                 owner's pick, as Inky's) (cardfx2.lua X.bleed;
--                 a boss part's too), never weakening a card's bleed.
--   Pearling      SHELL. A shell loads every 45 s (cardfx2.lua X.loadShell:
--                 the Tiger's gorge, the Anglerfish's wide pulse), each stack
--                 as often again, 3 at most; lost when none has room, as
--                 Pearl Cannon's is.
-- The hit chances roll where Venomous and Acidic do, and nowhere else (no
-- poison or bleed tick, no pool, no splash), at half by the glow.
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

local Lang = require("lang")

local StatBuffs = {}

StatBuffs.VENOM_CHANCE = 0.2            -- Venomous: a stack's chance to poison
StatBuffs.ACID_CHANCE = 0.2             -- Acidic: a stack's chance to corrode a stack
StatBuffs.CRACKLE_CHANCE, StatBuffs.CRACKLE_TIME, StatBuffs.CRACKLE_CAP = 0.05, 0.5, 5   -- Crackling, a stack
StatBuffs.SPORE_CHANCE = 0.2            -- Spore-Laden: a stack's chance a kill releases a spore
StatBuffs.INK_CHANCE, StatBuffs.INK_TIME, StatBuffs.INK_CAP = 0.2, 1.5, 5   -- Inky, a stack
StatBuffs.BLEED_CHANCE, StatBuffs.BLEED_CAP = 0.2, 5   -- Bloodletting: a stack's chance a hit adds a bleed stack
StatBuffs.PEARL_EVERY, StatBuffs.PEARL_CAP = 45, 3    -- Pearling: s a shell, at one stack
StatBuffs.ORDER = { "sharper", "quicker", "swifter", "wider", "gullet", "pierce", "burst", "lunge", "linger", "numb", "nacre", "gulp",
    "tail", "shell", "hungrier", "keener", "glow", "venomous", "quickvenom", "acidic",
    "crackling", "sporeladen", "inky", "bloodletting", "pearling" }
-- (swifter: Swifter Spit is retired from the picks, its stacks still
-- counting; the Moray's Swifter Jaw is offered: the owner's pick, 2026-12-02)
StatBuffs.JAW_WIDER = 0.10              -- Wider Jaw: the bite's radius, a stack
StatBuffs.HUNGRIER_CAP = 5              -- Hungrier: stacks at most (the owner's pick, 2026-12-01)
StatBuffs.SPREAD = { chance = 0.20, r = 130 }   -- Spreading Venom: a stack's chance; the reach, px (Death Bloom's)

-- key: its words in lang/en.lua, "statbuff.<key>.*" (StatBuffs.name, short
-- and text); the art (an item whose icon it borrows), who may have it
-- (needs: a Traits.provides key; aura: the Anglerfish; family: only with a
-- card of that family grown; notFor: a creature never offered it).
StatBuffs.DEFS = {
    sharper  = { key = "sharper", art = "heavy_rounds" },
    quicker  = { key = "quicker", art = "rapid_fire", needs = "glob" },
    swifter  = { key = "swifter", art = "velocity", needs = "glob",
                 retired = true },
    -- (10% steps from 5%: the owner's pick, 2026-12-03.)
    tail     = { key = "tail", art = "thrusters" },
    wider    = { key = "wider", art = "thrashing_jaw", jaw = true },
    -- each creature's own
    gullet   = { key = "gullet", art = "twin_jaw",
                 jaw = true, cap = 3 },
    pierce   = { key = "pierce",
                 art = "pierce", only = "spitfin", cap = 3 },
    -- (Wider Burst until the Eel's snap, 2026-12-04: the same stat, its length.
    -- Its cap, 2026-12-05: twice its base, every source counting; game.lua SNAP.)
    burst    = { key = "burst",
                 art = "nettle_burst", only = "harpoon_eel" },
    -- Quicker Lunge, the Eel's rate (the owner's pick, 2026-12-03, for Longer
    -- Lunge: its burst and harpoon went off where the dash ended, so a longer
    -- dash carried them past the fish it was aimed at, 18% fewer a stack in
    -- the lab; the Eel's dash is its weapon, and it has no Quicker Spit).
    -- (Retired from the picks, 2026-12-08, W72's audit and the owner's pick:
    -- Stronger Tail gives its +10% dash regrowth and +10% swim; a run's
    -- stacks of this still count.)
    lunge    = { key = "lunge", art = "death_roll",
                 only = "harpoon_eel", retired = true },
    -- Spreading Venom (the owner's pick, 2026-12-03, for Lingering Venom: a
    -- longer poison measured nothing, the fish dead first and a boss's kept
    -- topped up by the stings): game.lua Game.spreadVenom, SPREAD below.
    linger   = { key = "linger",
                 art = "jellyfish_halo", only = "glass_medusa" },
    numb     = { key = "numb",
                 art = "numbing_spit", only = "glass_medusa", cap = 5 },
    -- (The owner's pick, 2026-12-02: poison's speed as its own pick, every
    -- poison of yours, the cards' too; a step of 10%.)
    quickvenom = { key = "quickvenom",
                 art = "venom_flare", only = "glass_medusa" },
    -- (+5% damage and +10% size a stack: the owner's pick, 2026-12-03, an
    -- exception to the 10% damage step.)
    -- (+20% size a stack and Wide Gullet's +20% reach: the owner's picks,
    -- 2026-12-03, from the lab: +10% size measured 3% a stack on a school.)
    nacre    = { key = "nacre",
                 art = "pearl_spit", only = "deepshell" },
    gulp     = { key = "gulp",
                 art = "nacre_throat", only = "deepshell" },
    shell    = { key = "shell", art = "hull_plating" },
    -- (Hungrier takes Keener Light's reach: the owner's pick, 2026-12-03; it
    -- only saved chasing meat. Keener Light is retired, its stacks counting.)
    hungrier = { key = "hungrier", art = "gorge" },
    keener   = { key = "keener", art = "lure_light",
                 retired = true },
    glow     = { key = "glow", art = "lantern_bulb", aura = true },
    -- (No attack is asked of these two: every creature's hits mark, and so do
    -- the shot types that replace the spit, so a run with Acid Jet is offered
    -- Acidic, W77.)
    venomous = { key = "venomous",
                 art = "venom_glands", family = "VENOM" },
    acidic   = { key = "acidic",
                 art = "caustic_burst", family = "ACID" },
    crackling = { key = "crackling", art = "shock_reflex", family = "LIGHT",
                 cap = StatBuffs.CRACKLE_CAP, notFor = "glass_medusa" },
    sporeladen = { key = "sporeladen", art = "spore_puff", family = "SPORE" },
    inky     = { key = "inky", art = "ink_gland", family = "INK", cap = StatBuffs.INK_CAP },
    bloodletting = { key = "bloodletting", art = "serrated_teeth", family = "BLOOD",
                 cap = StatBuffs.BLEED_CAP },
    pearling = { key = "pearling", art = "pearl_heart", family = "SHELL",
                 cap = StatBuffs.PEARL_CAP },
}

-- Pearling for the creatures that prime their shell (cardfx2.lua
-- X.primesShell): its words are the gorge's and the wide pulse's.
StatBuffs.PRIMES = {
    harpoon_eel = { key = "pearling_gorge", art = "pearl_heart", family = "SHELL",
                    cap = StatBuffs.PEARL_CAP },
    anglerfish = { key = "pearling_pulse", art = "pearl_heart", family = "SHELL",
                    cap = StatBuffs.PEARL_CAP },
}

-- Sharper for the Medusa (its damage is its sting and poison: a stack's
-- poison scales with damage) and the Anglerfish (it feeds the glow too).
StatBuffs.STING_SHARPER = { key = "sharper_sting",
    art = "heavy_rounds" }
-- (row: the stats row its pick card shows, of those it changes)
StatBuffs.GLOW_SHARPER = { key = "sharper_glow",
    art = "heavy_rounds", row = "GLOW BURN" }
StatBuffs.GLOW_CHANCE = 0.5             -- Venomous by the glow: its chance x this (a school, twice a second)

-- The Glass Medusa's Venomous (its stings poison every fish already).
StatBuffs.VENOM_DMG = 0.2               -- a stack: +20% poison damage (a step of 10%, the owner's rule)
-- (No attack is asked of it: her sting poisons whatever her shot, so Acid
-- Jet and Shock Coil keep it, W81.)
StatBuffs.STINGER = { key = "venomous_sting",
    art = "venom_glands" }
-- Venomous once a hit's chance to poison is 100% (the owner, 2026-12-08:
-- "When poison percentage rolls over to more than 100%, convert it into
-- poison crit chance"): what a stack adds past 100% is a poisoning's chance
-- to crit, two stacks at once (StatBuffs.poisonCrit; 100% at most, the
-- owner's pick, so Venomous is no longer offered at 200%).
StatBuffs.CRIT = { key = "venomous_crit", art = "venom_glands", family = "VENOM" }

-- Whether the run's creature poisons with its own hits (creatures.lua
-- provides.venom: the Glass Medusa).
local function stinger(state)
    local c = state and state.creatureId and require("creatures").get(state.creatureId)
    return (c and c.provides and c.provides.venom) and true or false
end
StatBuffs.stinger = stinger

-- The Moray's (its weapon is its Jaw): the spit's buffs go to the Jaw.
StatBuffs.JAW = {
    sharper = { key = "jaw_sharper", art = "heavy_rounds" },
    quicker = { key = "jaw_quicker", art = "rapid_fire" },
    -- (Retired, the owner's pick, 2026-12-03: the Jaw's speed never held the
    -- Moray back, +25% a stack measuring nothing; a stack taken still counts.)
    swifter = { key = "jaw_swifter", art = "velocity",
                retired = true },
}
-- The Anglerfish's (its glow is its weapon): the spit rate's buff quickens
-- its pulse (game.lua deriveStats; the owner, 2026-12-02).
StatBuffs.GLOW = {
    quicker = { key = "glow_quicker", art = "rapid_fire" },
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

-- A buff's words (S: StatBuffs.def's): its name, its line in capitals, and
-- what it does.
function StatBuffs.name(S) return Lang.t("statbuff." .. S.key .. ".name") end
function StatBuffs.short(S) return Lang.t("statbuff." .. S.key .. ".short") end
function StatBuffs.text(S) return Lang.t("statbuff." .. S.key .. ".text") end

-- kind's definition for this run: the Medusa's Venomous is its own, the
-- Moray's spit buffs are its Jaw's, and Pearling is a gorge's or a pulse's
-- where the shell is primed.
function StatBuffs.def(kind, state)
    if kind == "venomous" and stinger(state) then return StatBuffs.STINGER end
    if kind == "venomous" and state and StatBuffs.poisonChance(state) >= 1 - 1e-9 then return StatBuffs.CRIT end
    if StatBuffs.JAW[kind] and jawWeapon(state) then return StatBuffs.JAW[kind] end
    if kind == "sharper" and stinger(state) then return StatBuffs.STING_SHARPER end
    if kind == "sharper" and glower(state) then return StatBuffs.GLOW_SHARPER end
    if StatBuffs.GLOW[kind] and glower(state) then return StatBuffs.GLOW[kind] end
    if kind == "pearling" and state and StatBuffs.PRIMES[state.creatureId] then return StatBuffs.PRIMES[state.creatureId] end
    return StatBuffs.DEFS[kind]
end

local function count(state, kind)
    return (state.statBuffs and state.statBuffs[kind]) or 0
end
StatBuffs.count = count

-- Whether the run has a card of family fam grown (traits.lua familyCounts:
-- a bridge card is both its families'; trophies are no family's).
function StatBuffs.hasFamily(state, fam)
    return (require("traits").familyCounts(state)[fam] or 0) > 0
end

-- Whether the run may be offered kind: its creature can use it, a
-- family's pick only with that family grown (anyFamily: that aside, for a
-- pick that would show too few), and a Thicker Shell at most once a depth.
function StatBuffs.allowed(state, kind, provides, aura, sector, anyFamily)
    local d = StatBuffs.def(kind, state)
    if d.retired then return false end
    if d.family and not anyFamily and not StatBuffs.hasFamily(state, d.family) then return false end
    if require("game").deadPick(state, kind) then return false end      -- (Longer Bite at the Tiger's reach cap)
    if d.needs and not (provides and provides[d.needs]) then return false end
    if d.only and not (state and state.creatureId == d.only) then return false end
    if d.notFor and state and state.creatureId == d.notFor then return false end
    if d.cap and count(state, kind) >= d.cap then return false end
    if d == StatBuffs.CRIT and StatBuffs.poisonCrit(state) >= 1 - 1e-9 then return false end   -- (crits at 100%: no more)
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
    if n("shell") > 0 then out[#out + 1] = { stat = "chitinMax", add = n("shell") * require("health").LAYER } end   -- (a layer: 10 chitin)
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

-- A hit's chance to poison: Venomous's stacks and each common Venom card
-- grown (stats.poisonChance: families.lua EACH), added, with no cap; none
-- for a creature whose stings poison already. stats, buffs: a preview's (the
-- stats screen's).
function StatBuffs.poisonChance(state, stats, buffs)
    if stinger(state) then return 0 end
    local v = ((buffs or state.statBuffs or {}).venomous) or 0
    return StatBuffs.VENOM_CHANCE * v + ((stats or state.stats or {}).poisonChance or 0)
end

-- A poisoning's chance to crit, two stacks at once: the chance to poison
-- past 100%, 100% at most (StatBuffs.CRIT). stats, buffs: as poisonChance's.
function StatBuffs.poisonCrit(state, stats, buffs)
    return math.max(0, math.min(1, StatBuffs.poisonChance(state, stats, buffs) - 1))
end

-- Bloodletting's stack on a: the family's bleed (cardfx2.lua X.bleed); a
-- stronger or longer bleed already there keeps its strength, its time and its
-- credit (Rending Teeth II is 0.6 a stack, a plain bleed 0.4), as every
-- bleed's does since W86 (arsenal.lua Arsenal.bleed).
local function letBlood(state, a)
    require("cardfx2").bleed(state, a, "bloodletting")
end

-- A hit of yours on fish a (traits.lua onHit), or on a boss part (game.lua
-- markPart): Venomous and the Venom cards' chance to poison, Acidic,
-- Crackling, Inky, Bloodletting. (Paralysis and ink never roll on a part.)
-- (chance: its chance times this; the glow's is half)
function StatBuffs.onHit(state, a, poison, chance)
    local p = StatBuffs.poisonChance(state)
    if p > 0 and state.rng:random() < p * (chance or 1) then
        poison(state, a)
        local crit = StatBuffs.poisonCrit(state)                -- (a crit: a second stack at once)
        if crit > 0 and not a.dead and state.rng:random() < crit * (chance or 1) then poison(state, a) end
    end
    local c = count(state, "acidic")
    if c > 0 and not a.dead and state.rng:random() < StatBuffs.ACID_CHANCE * c * (chance or 1) then
        require("marks").corrode(state, a, 1)
    end
    local function rolls(kind, each, most)
        local n = math.min(count(state, kind), most or math.huge)
        return n > 0 and not a.dead and state.rng:random() < each * n * (chance or 1)
    end
    if not a.boss and rolls("crackling", StatBuffs.CRACKLE_CHANCE, StatBuffs.CRACKLE_CAP) then
        require("marks").paralyse(state, a, StatBuffs.CRACKLE_TIME)
    end
    if not a.boss and rolls("inky", StatBuffs.INK_CHANCE, StatBuffs.INK_CAP) then
        require("marks").ink(state, a, StatBuffs.INK_TIME)
    end
    if rolls("bloodletting", StatBuffs.BLEED_CHANCE, StatBuffs.BLEED_CAP) then letBlood(state, a) end
end

-- A kill of yours on fish a, or a boss's kill's worth at a part (cardfx.lua
-- onKill): Spore-Laden. A spore's own kill releases none (game.lua sets
-- state.hitGlob to the glob while it hits).
function StatBuffs.onKill(state, a)
    local n = count(state, "sporeladen")
    if n <= 0 or (state.hitGlob and state.hitGlob.spore) then return end
    if state.rng:random() < StatBuffs.SPORE_CHANCE * n then
        require("cardfx").spores(state, a.cx, a.cy, 1, "spore_laden")
    end
end

-- Each tick (cardfx.lua tick: in play and the clear, as Pearl Cannon's):
-- Pearling's clock, state.pearlingT, which carries over from wave to wave.
function StatBuffs.tick(state, dt)
    local n = math.min(count(state, "pearling"), StatBuffs.PEARL_CAP)
    local p = state.player
    if n <= 0 or not p then return end
    state.pearlingT = (state.pearlingT or 0) + dt * n
    if state.pearlingT >= StatBuffs.PEARL_EVERY - 1e-6 then
        state.pearlingT = math.max(0, state.pearlingT - StatBuffs.PEARL_EVERY)
        require("cardfx2").loadShell(state, p.x + p.w / 2, p.y + p.h / 2)
    end
end

return StatBuffs
