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
--   mend        Calm Waters: as the wave begins, the chitin mended whole
--               and Health.HEAL of the most healed (W73: it healed alone
--               from W52), or Pearls with both full
--   spoils      after the wave, a free upgrade of a card grown, kept for the
--               shop
--   banishes    + banishes, granted when the tide is chosen; pick rerolls
--               instead while banish is not open (milestones.lua)
--   tierUp      the next item taken arrives this many tiers higher

local Lang = require("lang")

local Tides = {}

-- Each tide's words are lang/en.lua's "tide.<id>.*": its name, its danger
-- and reward, and their short forms for the shop's tide buttons, where the
-- next wave is chosen since the owner put the tides there, 2026-11-30.
-- (Meat is growth and money since phase B: "more meat" fills both. The risky
-- waters' were x1.5, x1.3 and x1.4 until W70, the owner, 2026-12-08: "the
-- event decision needs more meat to make it worth it".)
Tides.DEFS = {
    calm = { lamp = "glow", rules = { mend = true } },
    blood = { lamp = "ember", rules = { eliteBonus = 2, meat = 2.0, spoils = true } },
    riptide = { lamp = "amber", rules = { current = true, meat = 1.8, banishes = 1 } },
    dark = { lamp = "violet", rules = { dark = true, meat = 1.9, tierUp = 1 } },
}
Tides.RISKY = { "blood", "riptide", "dark" }

-- A surge of current: CURRENT.warn s of warning, then CURRENT.flow s pushing
-- at CURRENT.push px/s (well under the creature's 340, so it can always swim
-- free), every CURRENT.gap[1]..[2] s.
Tides.CURRENT = { warn = 2.0, flow = 6.0, push = 55, gap = { 9, 13 } }

-- Tide id's name, its DANGER line and that line's short form.
function Tides.name(id) return Lang.t("tide." .. id .. ".name") end
function Tides.danger(id) return Lang.t("tide." .. id .. ".danger") end
function Tides.dangerShort(id) return Lang.t("tide." .. id .. ".danger_short") end

-- Tide id's REWARD line, and its short one, in a run whose systems closed
-- names are not open yet (milestones.lua): before banish opens, a pick
-- reroll is paid in its place, and said (the owner's pick, 2026-12-05).
function Tides.reward(id, closed)
    local k = "tide." .. id
    if closed and closed.banish and Lang.has(k .. ".reward_no_banish") then
        return Lang.t(k .. ".reward_no_banish"), Lang.t(k .. ".reward_short_no_banish")
    end
    return Lang.t(k .. ".reward"), Lang.t(k .. ".reward_short")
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
