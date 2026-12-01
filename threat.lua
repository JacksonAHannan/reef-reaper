-- Reef Reaper -- Threat: the challenge ladder (PLAN.md decisions: "Prestige +
-- Threat"). Pure Lua: no LOVE calls.
--
-- Five levels, the ocean's zones (the owner, 2026-11-30: "condense our
-- difficulty adjuster to five levels"): 0 the Sunlight Zone, the base game,
-- down to 4 the Hadal Zone. Each zone adds its rules (RULES, the ten of the
-- old ladder, grouped in order) on top of every zone above it. Winning a run
-- in a zone opens the next (save.lua); each pays CORE_BONUS more Cores, the
-- Hadal Zone as much as the old Threat 10. Regular waves pressure you by
-- diving and ramming (the design direction), so most rules sharpen the
-- swarm; one is the bosses' turn. The numbers are first guesses.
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

Threat.MAX = 4
Threat.CORE_BONUS = 0.15                 -- a rule in force: a zone pays what the old ladder did at its depth

Threat.RULES = {
    { name = "Hungry Schools", short = "More dives",     text = "Fish dive 20% more often.",                       rule = { dive = 0.8 } },
    { name = "Sharper Spit", short = "Faster shots",       text = "Enemy shots fly 15% faster.",                     rule = { shotSpeed = 1.15 } },
    { name = "Older Blood", short = "Older fish",        text = "A quarter of the fish come one form older.",      rule = { older = 0.25 } },
    { name = "Lean Hunting", short = "Less growth",       text = "Meat feeds 20% less growth.",                     rule = { meat = 0.8 } },
    { name = "Brittle Shell", short = "Fewer shards",      text = "Chitin shards drop half as often.",               rule = { shard = 0.5 } },
    { name = "Bigger Shoals", short = "Bigger waves",      text = "Waves bring 20% more fish.",                      rule = { budget = 1.2 } },
    { name = "Boss Fury", short = "Fiercer bosses",          text = "Bosses have 30% more health and attack faster.",  rule = { bossHp = 1.3, bossTempo = 1.15 } },
    { name = "Fewer Second Looks", short = "One reroll less", text = "One reroll fewer per run.",                       rule = { rerolls = -1 } },
    { name = "Swift Predators", short = "Faster fish",    text = "Fish swim and dive 15% faster.",                  rule = { speed = 1.15 } },
    { name = "The Deep Wakes", short = "Older still",     text = "Half the fish come one form older.",              rule = { older = 0.5 } },
}

-- (short: a rule in a few words, for the depth picker beside its bar.)

-- The zones, surface to trench: each holds the rules up to upTo (the old
-- ladder's Threat 0, 2, 5, 8 and 10); initial, its badge's letter.
Threat.ZONES = {
    [0] = { name = "Sunlight Zone", initial = "S", upTo = 0 },
    { name = "Twilight Zone", initial = "T", upTo = 2 },
    { name = "Midnight Zone", initial = "M", upTo = 5 },
    { name = "Abyssal Zone",  initial = "A", upTo = 8 },
    { name = "Hadal Zone",    initial = "H", upTo = 10 },
}

-- The zone a level of the old ten-level ladder falls in (a profile saved
-- before the zones: the deepest zone whose rules it had all reached).
function Threat.fromOld(old)
    old = math.max(0, math.floor(tonumber(old) or 0))
    local z = 0
    for i = 1, Threat.MAX do if old >= Threat.ZONES[i].upTo then z = i end end
    return z
end

-- A zone's name.
function Threat.name(level) return Threat.ZONES[Threat.clamp(level)].name end

-- The rules a zone adds to those above it (none for the Sunlight Zone).
function Threat.added(level)
    level = Threat.clamp(level)
    local out = {}
    if level == 0 then return out end
    for i = Threat.ZONES[level - 1].upTo + 1, Threat.ZONES[level].upTo do out[#out + 1] = Threat.RULES[i] end
    return out
end

local IDENTITY = { dive = 1, shotSpeed = 1, older = 0, meat = 1, shard = 1, budget = 1,
                   bossHp = 1, bossTempo = 1, rerolls = 0, speed = 1 }

-- A level clamped to 0..MAX (whole numbers).
function Threat.clamp(level)
    return math.max(0, math.min(Threat.MAX, math.floor(tonumber(level) or 0)))
end

-- The rules in force in a zone: every rule up to its last, combined
-- (factors multiply, rerolls add, the largest older chance holds).
function Threat.rules(level)
    local r = {}
    for k, v in pairs(IDENTITY) do r[k] = v end
    for i = 1, Threat.ZONES[Threat.clamp(level)].upTo do
        for k, v in pairs(Threat.RULES[i].rule) do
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

-- The Cores multiplier for a run in a zone: +15% a rule in force (+30%,
-- +75%, +120%, +150%: the old ladder's at the same depth).
function Threat.coreMul(level)
    return 1 + Threat.CORE_BONUS * Threat.ZONES[Threat.clamp(level)].upTo
end

return Threat
