-- Reef Reaper -- Threat: the challenge ladder (PLAN.md decisions: "Prestige +
-- Threat"; Phase 6 "Threat 1-10"). Pure Lua: no LOVE calls.
--
-- Threat 0 is the
-- base game, and each level adds one rule on top of every level below it.
-- Winning a run at a level opens the next (save.lua); each level pays
-- CORE_BONUS more Cores. Regular waves pressure you by diving and ramming
-- (the design direction), so most rules sharpen the swarm; one is the
-- bosses' turn. The numbers are first guesses to tune in playtest.
--
-- A rule is a table of factors game.lua reads from state.threatRules:
--   dive        x the mean seconds between dives (smaller = more dives)
--   shotSpeed   x every enemy shot's speed (the boss's too)
--   older       chance a fish comes one form older than its depth (adults in
--               the Shallows, elders in the Twilight), with that form's
--               health and attacks; the largest chance held applies
--   meat        x the growth each piece of meat gives (eaten or dash-bitten);
--               not the pieces dropped, which are too few to scale evenly
--   shard       x a mothership's chance to drop a chitin shard
--   budget      x the fish in a wave
--   bossHp      x every boss part's health
--   bossTempo   x the boss's clock (its attacks and sway come faster)
--   rerolls     + the reroll charges a run starts with
--   speed       x how fast fish fly and dive

local Threat = {}

Threat.MAX = 10
Threat.CORE_BONUS = 0.15

Threat.LEVELS = {
    { name = "Hungry Schools",     text = "Fish dive 20% more often.",                       rule = { dive = 0.8 } },
    { name = "Sharper Spit",       text = "Enemy shots fly 15% faster.",                     rule = { shotSpeed = 1.15 } },
    { name = "Older Blood",        text = "A quarter of the fish come one form older.",      rule = { older = 0.25 } },
    { name = "Lean Hunting",       text = "Meat feeds 20% less growth.",                     rule = { meat = 0.8 } },
    { name = "Brittle Shell",      text = "Chitin shards drop half as often.",               rule = { shard = 0.5 } },
    { name = "Bigger Shoals",      text = "Waves bring 20% more fish.",                      rule = { budget = 1.2 } },
    { name = "Boss Fury",          text = "Bosses have 30% more health and attack faster.",  rule = { bossHp = 1.3, bossTempo = 1.15 } },
    { name = "Fewer Second Looks", text = "One reroll fewer per run.",                       rule = { rerolls = -1 } },
    { name = "Swift Predators",    text = "Fish swim and dive 15% faster.",                  rule = { speed = 1.15 } },
    { name = "The Deep Wakes",     text = "Half the fish come one form older.",              rule = { older = 0.5 } },
}

local IDENTITY = { dive = 1, shotSpeed = 1, older = 0, meat = 1, shard = 1, budget = 1,
                   bossHp = 1, bossTempo = 1, rerolls = 0, speed = 1 }

-- A level clamped to 0..MAX (whole numbers).
function Threat.clamp(level)
    return math.max(0, math.min(Threat.MAX, math.floor(tonumber(level) or 0)))
end

-- The rules in force at a level: every level up to it, combined (factors
-- multiply, rerolls add, the largest older chance holds).
function Threat.rules(level)
    local r = {}
    for k, v in pairs(IDENTITY) do r[k] = v end
    for i = 1, Threat.clamp(level) do
        for k, v in pairs(Threat.LEVELS[i].rule) do
            if k == "rerolls" then
                r[k] = r[k] + v
            elseif k == "older" then
                r[k] = math.max(r[k], v)
            else
                r[k] = r[k] * v
            end
        end
    end
    return r
end

-- The Cores multiplier for a run at a level.
function Threat.coreMul(level)
    return 1 + Threat.CORE_BONUS * Threat.clamp(level)
end

return Threat
