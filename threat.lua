-- Reef Reaper -- Threat: the challenge ladder (PLAN.md decisions: "Prestige +
-- Threat"). Pure Lua: no LOVE calls.
--
-- Ten levels, a I and a II of each of the ocean's five zones (the owner,
-- 2026-12-04: "break the layers in half like 'Sunlight I' 'Sunlight II'
-- 'Abyssal I' 'Abyssal II' ... to have ten levels of difficulty"; five zones
-- from 2026-11-30): 0 Sunlight I, the base game, down to 9 Hadal II. Each
-- level adds its rules (RULES, in order) on top of every level above it.
-- Winning a run at a level opens the next (save.lua); each rule in force pays
-- CORE_BONUS more Cores. The Torchfins, whose beam sweeps the water, join the
-- waves from Midnight I (the owner's pick: a difficulty, not a base enemy;
-- above it a Loosejaw holds each of their places: swarm.lua spawnWave).
-- Regular waves pressure you by diving and ramming (the design direction),
-- so most rules sharpen the swarm; one is the bosses' turn. The numbers are
-- first guesses.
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
--   torchfin    the Torchfins come (true: their places in waves 5-12 and
--               their beams; false: a Loosejaw in each place)

local Threat = {}

Threat.MAX = 9
Threat.CORE_BONUS = 0.15                 -- a rule in force: a zone pays what the old ladder did at its depth

Threat.RULES = {
    { name = "Hungry Schools", short = "More dives",     text = "Fish dive 20% more often.",                       rule = { dive = 0.8 } },
    { name = "Sharper Spit", short = "Faster shots",       text = "Enemy shots fly 15% faster.",                     rule = { shotSpeed = 1.15 } },
    { name = "Older Blood", short = "Older fish",        text = "A quarter of the fish come one form older.",      rule = { older = 0.25 } },
    { name = "Torchfins", short = "Torchfins",          text = "Torchfins join waves 5 to 12: their beams sweep the water.", rule = { torchfin = true } },
    { name = "Lean Hunting", short = "Less growth",       text = "Meat feeds 20% less growth.",                     rule = { meat = 0.8 } },
    { name = "Brittle Shell", short = "Fewer shards",      text = "Chitin shards drop half as often.",               rule = { shard = 0.5 } },
    { name = "Bigger Shoals", short = "Bigger waves",      text = "Waves bring 20% more fish.",                      rule = { budget = 1.2 } },
    { name = "Boss Fury", short = "Fiercer bosses",          text = "Bosses have 30% more health and attack faster.",  rule = { bossHp = 1.3, bossTempo = 1.15 } },
    { name = "Fewer Second Looks", short = "One pick reroll less", text = "One pick reroll fewer per run.",             rule = { rerolls = -1 } },
    { name = "Swift Predators", short = "Faster fish",    text = "Fish swim and dive 15% faster.",                  rule = { speed = 1.15 } },
    { name = "The Deep Wakes", short = "Older still",     text = "Half the fish come one form older.",              rule = { older = 0.5 } },
}

-- (short: a rule in a few words, for the depth picker beside its bar.)

-- The levels, surface to trench: each holds the rules up to upTo; zone, its
-- depth zone (0 Sunlight to 4 Hadal: its band of the depth picker's art, its
-- badge and colour); initial and half, its badge's letters.
Threat.ZONES = {
    [0] = { name = "Sunlight I", initial = "S", half = "I", zone = 0, upTo = 0 },
    { name = "Sunlight II", initial = "S", half = "II", zone = 0, upTo = 1 },
    { name = "Twilight I",  initial = "T", half = "I",  zone = 1, upTo = 2 },
    { name = "Twilight II", initial = "T", half = "II", zone = 1, upTo = 3 },
    { name = "Midnight I",  initial = "M", half = "I",  zone = 2, upTo = 4 },
    { name = "Midnight II", initial = "M", half = "II", zone = 2, upTo = 6 },
    { name = "Abyssal I",   initial = "A", half = "I",  zone = 3, upTo = 7 },
    { name = "Abyssal II",  initial = "A", half = "II", zone = 3, upTo = 8 },
    { name = "Hadal I",     initial = "H", half = "I",  zone = 4, upTo = 10 },
    { name = "Hadal II",    initial = "H", half = "II", zone = 4, upTo = 11 },
}

-- The five zones a level of the ten-level ladder of before the zones fell in
-- (save version 1 to 2: the deepest zone whose rules it had all reached, by
-- that ladder's Threat 2, 5, 8 and 10); save version 5 then opens each
-- zone at its I.
local OLD_ZONE_UPTO = { 2, 5, 8, 10 }
function Threat.fromOld(old)
    old = math.max(0, math.floor(tonumber(old) or 0))
    local z = 0
    for i, upTo in ipairs(OLD_ZONE_UPTO) do if old >= upTo then z = i end end
    return z
end

-- A level's name ("Midnight II").
function Threat.name(level) return Threat.ZONES[Threat.clamp(level)].name end

-- Its badge's letters: the zone's initial and the half ("MII").
function Threat.badge(level)
    local Z = Threat.ZONES[Threat.clamp(level)]
    return Z.initial .. Z.half
end

-- The rules a zone adds to those above it (none for the Sunlight Zone).
function Threat.added(level)
    level = Threat.clamp(level)
    local out = {}
    if level == 0 then return out end
    for i = Threat.ZONES[level - 1].upTo + 1, Threat.ZONES[level].upTo do out[#out + 1] = Threat.RULES[i] end
    return out
end

local IDENTITY = { dive = 1, shotSpeed = 1, older = 0, meat = 1, shard = 1, budget = 1,
                   bossHp = 1, bossTempo = 1, rerolls = 0, speed = 1, torchfin = false }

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
            if type(v) == "boolean" then
                r[k] = r[k] or v
            elseif k == "rerolls" then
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

-- The Cores multiplier for a run at a level: +15% a rule in force (Hadal II,
-- every rule: +165%).
function Threat.coreMul(level)
    return 1 + Threat.CORE_BONUS * Threat.ZONES[Threat.clamp(level)].upTo
end

return Threat
