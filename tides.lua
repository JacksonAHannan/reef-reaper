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
--   spoils      after the wave, a free upgrade of a card grown, kept for the
--               shop
--   banishes    + banishes, granted when the tide is chosen; pick rerolls
--               instead while banish is not open (milestones.lua)
--   tierUp      the next item taken arrives this many tiers higher

local Tides = {}

-- (dangerShort and rewardShort: the shop's tide buttons, where the next
-- wave is chosen since the owner put the tides there, 2026-11-30. Meat is
-- growth and money since phase B: "more meat" fills both.)
Tides.DEFS = {
    calm = { name = "CALM WATERS", lamp = "glow", danger = "The wave as it comes.",
             reward = "A chitin layer mended, or Pearls if none is missing.", rules = { mend = true },
             dangerShort = "NONE", rewardShort = "A LAYER MENDED" },
    blood = { name = "BLOOD TIDE", lamp = "ember", danger = "Two more elites hunt in this wave.",
              reward = "50% more meat, and a free upgrade after the wave.",
              rules = { eliteBonus = 2, meat = 1.5, spoils = true },
              dangerShort = "TWO MORE ELITES", rewardShort = "+50% MEAT, A FREE UPGRADE" },
    riptide = { name = "RIPTIDE", lamp = "amber", danger = "A current sweeps you and the shots sideways, again and again.",
                reward = "30% more meat, and a banish.", rules = { current = true, meat = 1.3, banishes = 1 },
                dangerShort = "CURRENTS", rewardShort = "+30% MEAT, A BANISH",
                rewardNoBanish = "30% more meat, and a pick reroll.", rewardShortNoBanish = "+30% MEAT, A PICK REROLL" },
    dark = { name = "DEEP DARK", lamp = "violet", danger = "The water goes dark. Only living light shows.",
             reward = "40% more meat, and the next card you buy arrives a tier higher.",
             rules = { dark = true, meat = 1.4, tierUp = 1 },
             dangerShort = "DARKNESS", rewardShort = "+40% MEAT, NEXT CARD A TIER UP" },
}
Tides.RISKY = { "blood", "riptide", "dark" }

-- A surge of current: CURRENT.warn s of warning, then CURRENT.flow s pushing
-- at CURRENT.push px/s (well under the creature's 340, so it can always swim
-- free), every CURRENT.gap[1]..[2] s.
Tides.CURRENT = { warn = 2.0, flow = 6.0, push = 55, gap = { 9, 13 } }

-- Tide id's REWARD line, and its short one, in a run whose systems closed
-- names are not open yet (milestones.lua): before banish opens, a pick
-- reroll is paid in its place, and said (the owner's pick, 2026-12-05).
function Tides.reward(id, closed)
    local d = Tides.DEFS[id]
    if closed and closed.banish and d.rewardNoBanish then return d.rewardNoBanish, d.rewardShortNoBanish end
    return d.reward, d.rewardShort or d.reward:upper()
end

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
