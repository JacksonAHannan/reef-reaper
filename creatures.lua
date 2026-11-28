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

local Creatures = {}

Creatures.ORDER = { "spitfin", "harpoon_eel", "moray" }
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
        provides = { burst = true },
        mods = { { stat = "dashCharges", add = 1 } },
    },
    -- The Jaw is the main weapon: it regrows from 12 kills instead of 30 and
    -- bites 25% wider; the spit is thin and weak (half damage, 30% slower).
    moray = {
        name = "Moray", art = "moray", fallbackArt = "lancer",
        blurb = "Its spit is thin and weak; its second Jaw is the real weapon, regrowing fast and biting wide.",
        weapon = "glob", jaw = "launch", jawNote = "regrows from 12 kills", spitNote = "thin and weak",
        provides = { glob = true, jaw = true },
        mods = {
            { stat = "damage", mul = 0.5 },
            { stat = "fireCooldown", mul = 1.3 },
            { stat = "bombKills", mul = 0.4 },
            { stat = "jawRadius", mul = 1.25 },
        },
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
