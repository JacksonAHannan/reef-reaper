-- Reef Reaper -- starting creatures: one core mechanic each.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A creature sets the run's base stat modifiers, its weapon, what its Jaw
-- does, and which tags it provides. A mutation or trophy can need a tag
-- (DEFS[id].needs); a creature is only offered cards whose need it
-- provides, so it never draws cards that do nothing for it. Some shared
-- mutations are remapped for a creature (Upgrades.DEFS[id].alt).
--
--   weapon = "glob"   auto-fired acid globs (upgrades.lua shapes them)
--            "none"   no ranged weapon
--   jaw    = "launch" the Jaw shoots out of the maw (game.lua launchJaw)
--            "gorge"  a charge primes the next dash: a much bigger end burst
--   dashBurst         every dash ends in an area burst (stats.burstRadius)
--   fallbackArt       art to draw until the creature's own art exists
--   jawNote, spitNote short notes for the title screen's controls
--   weaponNote        what it does instead, when it has no spit
--   startJaw          Jaw charges held at the start of a run
--   sting             globs sting (game.lua stingFish): { venom = s, para =
--                     chance, frenzyAt = stings }
--   absorbs           dashing through enemy shots, or biting, stores shell
--                     charges; each turns the next volley into a shell

local Creatures = {}

Creatures.ORDER = { "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }
Creatures.DEFAULT = "spitfin"

Creatures.DEFS = {
    spitfin = {
        name = "Spitfin", art = "interceptor",
        blurb = "Spits acid globs and launches its second Jaw.",
        weapon = "glob", jaw = "launch", jawNote = "kills grow charges",
        provides = { glob = true },
        mods = {},
    },
    harpoon_eel = {
        name = "Harpoon Eel", art = "lancer",
        blurb = "Kills only by dashing. Every dash ends in a burst. Two dash charges; the Jaw primes a gorging dash.",
        weapon = "none", jaw = "gorge", dashBurst = true, jawNote = "primes a gorging dash",
        weaponNote = "EVERY DASH ENDS IN A BURST",
        provides = { burst = true },
        mods = { { stat = "dashCharges", add = 1 } },
    },
    -- The Jaw is the main weapon (research/creatures-and-shots.md): it starts with
    -- 3 charges, regrows twice as fast (15 kills, not 30) and bites 25%
    -- wider; the spit is a thin glob at half rate.
    moray = {
        name = "Moray", art = "moray", fallbackArt = "lancer",
        blurb = "Its spit is thin and slow; its second Jaw is the real weapon, regrowing fast and biting wide.",
        weapon = "glob", jaw = "launch", jawNote = "regrows from 15 kills", spitNote = "half rate",
        provides = { glob = true, jaw = true },
        startJaw = 3,
        mods = {
            { stat = "fireCooldown", mul = 2 },
            { stat = "bombKills", mul = 0.5 },
            { stat = "jawRadius", mul = 1.25 },
        },
    },
    -- Weak stinging globs: venom eats at fish, one sting in five paralyses,
    -- and every third sting sends a fish into a frenzy against its neighbours.
    glass_medusa = {
        name = "Glass Medusa", art = "hornet",
        blurb = "Weak stinging globs. Venom eats at fish, some freeze, and thrice-stung fish frenzy and eat their neighbours.",
        weapon = "glob", jaw = "launch", jawNote = "kills grow charges", spitNote = "stings",
        provides = { glob = true, venom = true },
        sting = { venom = 3, para = 0.2, frenzyAt = 3 },
        mods = { { stat = "damage", mul = 0.6 } },
    },
    -- The user's design: dash into enemy shots or fish to charge an especially
    -- powerful basic attack. The plain spit is slow.
    deepshell = {
        name = "Deepshell", art = "bulwark",
        blurb = "Dash through enemy shots or bite fish to store up to three charges. Each turns the next spit into a huge piercing shell.",
        weapon = "glob", jaw = "launch", jawNote = "kills grow charges", spitNote = "dash in to load shells",
        provides = { glob = true, shell = true },
        absorbs = true,
        mods = { { stat = "fireCooldown", mul = 1.6 } },
    },
    -- No globs: a glowing lure orbits it, biting fish, drawing loose ones in
    -- and swallowing the shots it meets.
    anglerfish = {
        name = "Anglerfish", art = "anglerfish", fallbackArt = "interceptor",
        blurb = "Spits nothing. A glowing lure circles it, biting the fish it touches, drawing strays in and swallowing their shots.",
        weapon = "none", jaw = "launch", jawNote = "kills grow charges",
        weaponNote = "A LURE CIRCLES YOU",
        provides = { orbit = true },
        mods = { { stat = "lureCount", add = 1 } },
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

return Creatures
