-- Reef Reaper -- elite fish (Phase 6; research/enemy-design.md 2.5, the ocean
-- affix set: the first three). Pure Lua: no LOVE calls.
--
-- A wave turns a few of its formation fish elite (CAP by wave, as the
-- research proposes: none in the Shallows' first three waves, then one, two,
-- three). An elite carries one affix with a visible tell (main.lua) and pays
-- MEAT times the meat and score. game.lua reads what an affix changes from
-- fields it sets on the fish:
--   taken          x damage taken (Armoured; a dash bite or the Jaw still
--                  kills outright)
--   diveSpeedMul   x dive speed (Frenzied)
--   diveWeightMul  x its chance to lead a dive (Frenzied)
--   deathSpawn     { kind, n }: fish it releases on death (Parasitic)
--   worthMul       x the meat and score it pays

local Elites = {}

Elites.AFFIXES = {
    armoured  = { name = "ARMOURED",  tell = "barnacle crust",
                  text = "Twice the health, and it takes half damage; a dash bite or the Jaw still kills it." },
    frenzied  = { name = "FRENZIED",  tell = "red flicker",
                  text = "Dives half again as fast, and twice as often." },
    parasitic = { name = "PARASITIC", tell = "pale growths",
                  text = "On death, three parasites crawl out and home in. One hit kills each." },
}
Elites.ORDER = { "armoured", "frenzied", "parasitic" }

Elites.CAP = { 0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3 }      -- elites per wave (research 2.5)
Elites.MEAT = 2                                         -- an elite's meat and score
Elites.ARMOUR_TAKEN = 0.5
Elites.FRENZY_SPEED, Elites.FRENZY_DIVES = 1.5, 2
Elites.PARASITES = 3
-- The fish that can turn elite (not the mothership, nor the small fish).
Elites.CAN = { drone = true, diver = true, plated = true, sniper = true, sporepuff = true }
-- Anchors never dive, so a Frenzied roll makes them Armoured instead.
Elites.ANCHOR = { plated = true, sniper = true }

-- How many elites wave n holds (extra: more, from a tide).
function Elites.cap(wave, extra)
    local n = Elites.CAP[math.max(1, math.min(wave or 1, #Elites.CAP))]
    return math.max(0, n + (extra or 0))
end

-- An affix for a fish of kind, from rng (a :random() stream).
function Elites.roll(rng, kind)
    local affix = Elites.ORDER[math.floor(rng:random() * #Elites.ORDER) + 1]
    if affix == "frenzied" and Elites.ANCHOR[kind] then affix = "armoured" end
    return affix
end

-- Make fish a elite with affix.
function Elites.apply(a, affix)
    a.elite, a.worthMul = affix, Elites.MEAT
    if affix == "armoured" then
        a.hp = a.hp * 2
        a.taken = Elites.ARMOUR_TAKEN
    elseif affix == "frenzied" then
        a.diveSpeedMul, a.diveWeightMul = Elites.FRENZY_SPEED, Elites.FRENZY_DIVES
    elseif affix == "parasitic" then
        a.deathSpawn = { kind = "parasite", n = Elites.PARASITES }
    end
end

return Elites
