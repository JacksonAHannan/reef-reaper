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

local Creatures = {}

Creatures.ORDER = { "spitfin", "harpoon_eel" }
Creatures.DEFAULT = "spitfin"

Creatures.DEFS = {
    spitfin = {
        name = "Spitfin", art = "interceptor",
        blurb = "Spits acid globs and launches its second Jaw.",
        weapon = "glob", jaw = "launch",
        provides = { glob = true },
        mods = {},
    },
    harpoon_eel = {
        name = "Harpoon Eel", art = "lancer",
        blurb = "Kills only by dashing. Every dash ends in a burst. Two dash charges; the Jaw primes a gorging dash.",
        weapon = "none", jaw = "gorge", dashBurst = true,
        provides = { burst = true },
        mods = { { stat = "dashCharges", add = 1 } },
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
