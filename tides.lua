-- Reef Reaper -- tides: the choice before each wave (Phase 6, "wave
-- modifiers and elite-wave choice"; research/enemy-design.md 2.5-2.6).
-- Pure Lua: no LOVE calls.
--
-- After the picks, before every wave from the second, the game offers Calm
-- Waters and one riskier tide that pays more. The danger and the reward are
-- both written on the card. A tide lasts its wave. game.lua reads its rules
-- from state.tideRules:
--   eliteBonus  + elites in the wave (elites.lua)
--   current     a current sweeps the creature and the enemy shots sideways
--               (CURRENT), each surge warned before it starts
--   dark        the water goes dark; only living light shows (main.lua)
--   meat        x the growth each piece of meat gives
--   rerolls     + reroll charges, granted when the tide is chosen
-- Each tide pays its own reward (the design review, 2026-11-30):
--   mend        Calm Waters: one chitin layer mended as the wave begins, or
--               Pearls when none is missing
--   spoils      after the wave, a pick of rare and epic items
--   banishes    + banishes, granted when the tide is chosen
--   tierUp      the next item taken arrives this many tiers higher

local Tides = {}

Tides.DEFS = {
    calm = { name = "CALM WATERS", lamp = "glow", danger = "The wave as it comes.",
             reward = "A chitin layer mended, or Pearls if none is missing.", rules = { mend = true } },
    blood = { name = "BLOOD TIDE", lamp = "ember", danger = "Two more elites hunt in this wave.",
              reward = "Meat feeds 50% more growth, and a rare or epic item after the wave.",
              rules = { eliteBonus = 2, meat = 1.5, spoils = true } },
    riptide = { name = "RIPTIDE", lamp = "amber", danger = "A current sweeps you and the shots sideways, again and again.",
                reward = "Meat feeds 30% more growth, and a banish.", rules = { current = true, meat = 1.3, banishes = 1 } },
    dark = { name = "DEEP DARK", lamp = "violet", danger = "The water goes dark. Only living light shows.",
             reward = "Meat feeds 40% more growth, and your next item arrives a tier higher.",
             rules = { dark = true, meat = 1.4, tierUp = 1 } },
}
Tides.RISKY = { "blood", "riptide", "dark" }

-- A surge of current: CURRENT.warn s of warning, then CURRENT.flow s pushing
-- at CURRENT.push px/s (well under the creature's 340, so it can always swim
-- free), every CURRENT.gap[1]..[2] s.
Tides.CURRENT = { warn = 2.0, flow = 6.0, push = 55, gap = { 9, 13 } }

-- The choices before a wave: Calm Waters first, then one risky tide.
function Tides.offer(rng)
    return { "calm", Tides.RISKY[math.floor(rng:random() * #Tides.RISKY) + 1] }
end

-- A tide's rules with every field filled.
function Tides.rules(id)
    local r = (Tides.DEFS[id] or Tides.DEFS.calm).rules
    return { eliteBonus = r.eliteBonus or 0, current = r.current or false, dark = r.dark or false,
             meat = r.meat or 1, rerolls = r.rerolls or 0, mend = r.mend or false, spoils = r.spoils or false,
             banishes = r.banishes or 0, tierUp = r.tierUp or 0 }
end

return Tides
