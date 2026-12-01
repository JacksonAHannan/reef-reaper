-- Reef Reaper -- the spit's shape before the cards shape it.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- This held the former mutations (the old card set) until phase D11 of the
-- card set's rebuild retired them (cards.lua holds every card now). What
-- is left: the default shot pattern and the numbers the cards that shape it
-- still read (cardfx.lua weapon, game.lua's Skewer splash).

local Upgrades = {}

Upgrades.FAN_STEP = math.rad(10)  -- angle between neighbouring Spore Sac globs
Upgrades.SKEWER_SPLASH = 0.5      -- splash damage, as a share of the glob's damage
Upgrades.SKEWER_RADIUS = 60       -- px around each fish a Skewer glob hits

-- The shot pattern before the cards shape it (cardfx.lua weapon: Spore
-- Sacs' fan, Skewer): one maw spitting straight up. barrels are the x
-- offsets of the maws, fan the angles of the angled globs (radians from
-- straight up), globDamage each glob's share, look the art.
function Upgrades.weapon()
    return { barrels = { 0 }, fan = {}, pierce = 0, globDamage = 1, look = "basic" }
end

return Upgrades
