-- Reef Reaper -- starting creatures: one core mechanic each.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A creature sets the run's base stat modifiers, its weapon, what its Jaw
-- does, and which tags it provides. A mutation or trophy can need a tag
-- (DEFS[id].needs); a creature is only offered cards whose need it
-- provides, so it never draws cards that do nothing for it. Some shared
-- mutations are remapped for a creature (a card's alt texts, cards.lua).
--
--   weapon = "glob"   auto-fired acid globs (the cards shape them: cardfx.lua weapon)
--            "none"   no ranged weapon
--   jaw    = "launch" the Jaw shoots out of the maw (game.lua launchJaw)
--            "gorge"  a charge primes the next dash: a much bigger end burst
--            nil      no Jaw: no charges, no rescue (the Jaw is the Moray's,
--                     and the Eel's gorge; the user's playtest notes, 2026-11-29)
--   dashBurst         every dash ends in an area burst (stats.burstRadius)
--   fallbackArt       art to draw until the creature's own art exists
--   jawWeapon         the Jaw is its weapon (the Moray: no spit): the spit's
--                     damage, rate and speed go to the Jaw (game.lua
--                     Game.deriveStats; statbuffs.lua StatBuffs.JAW)
--   jawNote, spitNote short notes for the title screen's controls
--   weaponNote        what it does instead, when it has no spit
--   unlock            how it is earned (Phase 5, the user's choice: milestones):
--                     { text = shown on the title, test = function(profile) };
--                     none means it is open from the first run
--   startJaw          Jaw charges held at the start of a run
--   sting             globs sting (game.lua stingFish): { venom = s, para =
--                     chance, frenzyChance = a sting's chance to frenzy it }
--   absorbs           dashing through enemy shots, or biting, stores shell
--                     charges; each turns the next volley into a shell

local Boss = require("boss")

local Creatures = {}

Creatures.ORDER = { "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }
Creatures.DEFAULT = "spitfin"

Creatures.DEFS = {
    spitfin = {
        name = "Spitfin", art = "interceptor",
        blurb = "Spits acid globs.",
        weapon = "glob",
        provides = { glob = true },
        -- Its spit kills a Shallows fish in one (research/damage-scaling.md
        -- R1, the user's rule, 2026-11-30): the volley's globs hit x2.4.
        -- Area damage that keys off a glob (splashes, arcs) leaves it out.
        volley = 2.4,
        mods = {},
    },
    harpoon_eel = {
        -- Tiger, a tiger shark (the owner, 2026-12-04: "rework the art and
        -- creature model for the harpoon eel to a tiger shark called
        -- 'Tiger'"; its stripes its light). The id stays harpoon_eel: saved
        -- profiles, its Workshop and milestones key on it.
        name = "Tiger", art = "tiger_shark", fallbackArt = "lancer",   -- (the eel's until the shark's is drawn: art/QUEUE.md job 20)
        blurb = "Kills only by dashing. Its dash runs farther and stays untouchable a little longer, and every one ends in a bite: a cone of jaws ahead that finishes any fish it leaves under a quarter health. Dash refunds are worth half to it; the Jaw primes a gorging dash.",
        weapon = "none", jaw = "gorge", dashBurst = true, jawNote = "primes a gorging dash",
        -- Its snap (the owner, 2026-12-04: a cone "bite" on each dash, in
        -- place of the harpoon and the round burst; game.lua dashBurst).
        weaponNote = "EVERY DASH ENDS IN A BITE",
        -- burst: its snap (the dash-end burst's cards). jaw: its gorging dash
        -- runs on Jaw charges, so the charge items fit.
        provides = { burst = true, jaw = true },
        firstPick = "bite",              -- its first pick of a run offers a card shaping its bite (its snap, in the code)
        -- Its dash is its only weapon, so it is longer (220 -> 308 px in the
        -- same 0.24 s) and a little more forgiving: untouchable 0.35 s, not
        -- 0.30 s. One dash charge, as every creature starts with, and its dash
        -- refunds worth half (cardfx.lua CardFx.refundShare). (The owner,
        -- 2026-12-05: "Tiger is way too easy to become untouchable on"; it
        -- had two charges and 0.14 s more grace, 0.44 s a dash.)
        mods = {
            { stat = "dashDistance", mul = 1.4 },
            { stat = "dashGrace", add = 0.05 },
        },
        -- The share of every dash refund it gets: the rule (cardfx.lua
        -- CardFx.refundShare) and its cards' lines (cards.lua REFUND_LINES)
        -- both read this.
        refundShare = 0.5,
    },
    -- The Jaw is the main weapon (research/creatures-and-shots.md): it starts with
    -- 3 charges, regrows twice as fast (15 kills, not 30) and on its own (a
    -- charge every 30 s, the user's call: it is the signature; over 150 bot runs it
    -- won 61% at 20 s, 37% at 30 s, 31% with none), and bites 25%
    -- wider; the spit is a thin glob at half rate.
    moray = {
        name = "Moray", art = "moray", fallbackArt = "lancer",
        blurb = "No spit: its second Jaw is its weapon, biting wide and regrowing every 2 s. Damage, rate and speed go to the Jaw.",
        -- The owner (2026-12-01): "the jaw needs to have a faster reload, and
        -- the stat upgrades (damage, spit frequency, speed) should be applied
        -- to the jaw instead. In fact, get rid of the spit for the moray
        -- eel." So no spit (and no glob cards), a charge every 2 s (was 4),
        -- and jawWeapon: its damage hits a boss harder, its spit rate
        -- regrows the Jaw sooner, its glob speed flies the Jaw faster.
        weapon = "none", jaw = "launch", jawWeapon = true, jawNote = "regrows every 2 s, and from 20 kills",
        weaponNote = "NO SPIT: THE JAW IS ITS WEAPON",
        -- jawlaunch: the items for a launched Jaw (Twin Jaw).
        provides = { jaw = true, jawlaunch = true },
        -- Much weaker at the start (the user's playtest notes, 2026-11-29:
        -- "Definitely too strong with the normal jaws"): one charge, not
        -- three; 20 kills a charge, not 15; no timed regrowth (it was every
        -- 30 s). Its own upgrade tree is to restore it.
        -- Then the owner (2026-11-30): "the moray eels jaw replenishes too
        -- slowly for the current build of the game. Make it recharge every
        -- four seconds. Also make the AOE smaller": a charge every 4 s on its
        -- own (kills still grow them), and a bite 0.8 of the base (was 1.25).
        startJaw = 1,
        mods = {
            { stat = "bombKills", mul = 2 / 3 },
            { stat = "jawRadius", mul = 0.8 },
            { stat = "jawRegen", add = 2 },
        },
    },
    -- Weak stinging globs: venom eats at fish, one sting in five paralyses,
    -- and every third sting sends a fish into a frenzy against its neighbours.
    glass_medusa = {
        name = "Glass Medusa", art = "hornet",
        blurb = "Weak stinging globs. Venom eats at fish, some freeze, and some stung fish frenzy and eat their neighbours.",
        weapon = "glob", spitNote = "stings",
        provides = { glob = true, venom = true, freeze = true },   -- its sting poisons, and some freeze
        sting = { venom = 4, para = 0.2, frenzyChance = 0.15 },   -- venom: s a stack lasts (game.lua VENOM_*)
        -- Its globs alone are weak (x0.6; its bites and cards hit in full: the owner's pick,
        -- 2026-12-03, from the lab: its x0.6 damage had cut them too, slowest at every boss); its
        -- venom stacks (game.lua VENOM_*) and bites x2.7, the same poison as before, so on one
        -- fish it trails the Spitfin's spit at first and passes it after a few seconds
        -- (research/damage-scaling.md R4; tests/test_damage_model.lua).
        mods = { { stat = "globMul", mul = 0.6 }, { stat = "venomMul", mul = 2.7 } },
    },
    -- The user's design: dash into enemy shots or fish to charge an especially
    -- powerful basic attack. The plain spit is slow.
    deepshell = {
        name = "Deepshell", art = "bulwark",
        blurb = "Dash through enemy shots or into fish to store up to three charges. Each turns the next spit into a huge piercing shell.",
        weapon = "glob", spitNote = "dash in to load shells",
        provides = { glob = true, shell = true },
        absorbs = true,
        -- Its plain spit hits as hard as the Spitfin's (x2.4, one glob a
        -- Shallows fish) at 1.3x its gap: the slower, heavier spitter (the
        -- owner's pick, 2026-12-03, "Buff the deepshell's basic attacks":
        -- at 1 damage and 1.6x it had a quarter of the Spitfin's spit, and
        -- standing still took 69 s for wave 1 against 24). Its shells are
        -- built from its base damage, so the x2.4 leaves them as they were.
        volley = 2.4,
        mods = { { stat = "fireCooldown", mul = 1.3 } },
    },
    -- No globs: a ring of glowing lures orbits it, biting fish. Drawing loose
    -- fish in and swallowing shots are items now (Gravity Well, Warding
    -- Lights; the user's playtest notes, 2026-11-29: an instant win as base).
    anglerfish = {
        name = "Anglerfish", art = "anglerfish", fallbackArt = "interceptor",
        -- An aura (the user, 2026-11-30: "Instead of orbitals, the anglerfish
        -- should have an AOE aura type attack ... This should scale and get
        -- bigger with levels"): its lure's glow burns every fish near it on
        -- a steady pulse and slows them, wider and hotter each level
        -- (game.lua AURA). The lure stats now shape it: lureDamage its burn,
        -- lureOrbit its reach, lureSpin its pulse. (Lantern Bulb still gives
        -- any creature a lure ring.)
        blurb = "Spits nothing. The glow of its lure burns every fish near it and slows them, growing wider and hotter as it levels up.",
        aura = true,
        weapon = "none",
        weaponNote = "YOUR LURE'S GLOW BURNS FISH NEAR YOU",
        provides = { aura = true },
        mods = {},
    },
}

function Creatures.get(id)
    return Creatures.DEFS[id] or Creatures.DEFS[Creatures.DEFAULT]
end

-- The creature after (step 1) or before (step -1) id in the pick order.
function Creatures.cycle(id, step)
    local n = #Creatures.ORDER
    for i, c in ipairs(Creatures.ORDER) do
        if c == id then return Creatures.ORDER[(i - 1 + step) % n + 1] end
    end
    return Creatures.DEFAULT
end

-- Milestones that open the later creatures (save.lua's profile fields).
-- In order of difficulty (the design review, 2026-11-30): the Moray, then
-- the Anglerfish, the Glass Medusa, and the Deepshell, the hardest, last.
-- A depth's boss opens one: the text and the test follow whichever boss leads
-- that depth now (boss.lua).
local function beatBoss(depth)
    return { text = "BEAT THE " .. Boss.DEFS[Boss.forDepth(depth)].name:upper(),
        test = function(p) return Boss.beaten(p, depth) end }
end
local UNLOCKS = {
    moray = beatBoss(1),
    anglerfish = beatBoss(2),
    glass_medusa = { text = "CLEAR WAVE 9",
        test = function(p) return ((p.best or {}).wave or 0) >= 9 end },
    deepshell = { text = "WIN A RUN",
        test = function(p) return (p.wins or 0) >= 1 end },
}
for id, u in pairs(UNLOCKS) do Creatures.DEFS[id].unlock = u end

-- The creatures a profile has open: { [id] = true }. No profile: all of them.
-- A creature already played stays open, so the reorder (2026-11-30) takes
-- none away from an existing save.
function Creatures.unlocked(profile)
    local set = {}
    for _, id in ipairs(Creatures.ORDER) do
        local u = Creatures.DEFS[id].unlock
        local played = profile and ((profile.creature or {})[id] or {}).runs
        set[id] = (not profile) or (not u) or u.test(profile) or (played or 0) > 0
    end
    return set
end

return Creatures
