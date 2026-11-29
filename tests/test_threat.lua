-- Threat (Phase 6): the challenge ladder. Ten levels, each adding one rule to
-- those below; a win opens the next; higher Threat pays more Cores.
local Game = require("game")
local Threat = require("threat")
local Waves = require("waves")
local Boss = require("boss")
local Save = require("save")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at a Threat level (seeded), started from the title.
local function runAt(level, seed)
    local g = Game.new({ seed = seed or 7 })
    g:setThreat(level)
    g:keypressed("return")
    return g
end

local function forms(g)
    local n = { 0, 0, 0 }
    for _, a in ipairs(g.aliens) do n[a.form] = n[a.form] + 1 end
    return n
end

return {
    ["the ladder: ten levels, each adding one rule to the ones below"] = function(t)
        t.eq(#Threat.LEVELS, Threat.MAX)
        local r0 = Threat.rules(0)
        t.eq(r0.dive, 1); t.eq(r0.older, 0); t.eq(r0.rerolls, 0); t.eq(r0.meat, 1)
        local r3 = Threat.rules(3)
        t.near(r3.dive, 0.8, 1e-12); t.near(r3.shotSpeed, 1.15, 1e-12); t.near(r3.older, 0.25, 1e-12)
        t.eq(r3.meat, 1, "level 4's rule is not in force at 3")
        local r10 = Threat.rules(10)
        t.near(r10.older, 0.5, 1e-12, "the larger older chance holds")
        t.eq(r10.rerolls, -1); t.near(r10.budget, 1.2, 1e-12); t.near(r10.bossHp, 1.3, 1e-12)
        t.near(r10.speed, 1.15, 1e-12); t.near(r10.shard, 0.5, 1e-12)
        t.eq(Threat.clamp(-3), 0); t.eq(Threat.clamp(99), 10); t.eq(Threat.clamp(2.7), 2)
        t.near(Threat.coreMul(4), 1.6, 1e-12)
        for i, lv in ipairs(Threat.LEVELS) do t.ok(#lv.name > 0 and #lv.text > 0, "level " .. i .. " is named") end
    end,

    ["Threat is chosen between runs and stays with the run"] = function(t)
        local g = Game.new({ seed = 3 })
        t.ok(g:setThreat(4)); t.eq(g.threat, 4)
        g:keypressed("return")
        t.eq(g.run.threat, 4, "the run remembers its level")
        t.eq(g:setThreat(9), false, "not mid-run")
        t.eq(g.threat, 4)
        t.ok(g.threatRules.dive < 1, "its rules are in force")
    end,

    ["Threat 0 plays the base game"] = function(t)
        local g = runAt(0)
        local base = Waves.build(1)
        t.eq(g.spec.budget, base.budget); t.eq(g.spec.dive, base.dive); t.eq(g.spec.speed, base.speed)
        t.eq(g.rerolls, Game.REROLLS_PER_RUN)
        local n = forms(g)
        t.eq(n[2] + n[3], 0, "every Shallows fish is a juvenile")
    end,

    ["Older Blood: some fish come one form older"] = function(t)
        -- The share of adults in the Shallows over eight runs (192 fish; a
        -- single wave's 24 is too few to compare levels).
        local function share(level)
            local older, all = 0, 0
            for seed = 1, 8 do
                local n = forms(runAt(level, seed))
                older, all = older + n[2], all + n[1] + n[2]
            end
            return older / all
        end
        local s3, s10 = share(3), share(10)
        t.ok(s3 > 0.15 and s3 < 0.35, string.format("Older Blood: about a quarter (%.2f)", s3))
        t.ok(s10 > 0.38 and s10 < 0.62, string.format("The Deep Wakes: about half (%.2f)", s10))
        local deep = runAt(10)
        for _, a in ipairs(deep.aliens) do
            if a.form == 2 then
                t.near(a.hp, ({ drone = 1, diver = 1, plated = 3, sniper = 2 })[a.type] * Game.FORM_HP[2], 1e-9,
                    "an older fish has its form's health")
                break
            end
        end
    end,

    ["the swarm: more fish, diving more often, flying faster"] = function(t)
        local g = runAt(9)
        local base = Waves.build(1)
        t.eq(g.spec.budget, math.max(#base.slots, math.floor(base.budget * 1.2 + 0.5)), "Bigger Shoals")
        t.near(g.spec.dive, base.dive * 0.8, 1e-9, "Hungry Schools")
        t.near(g.spec.speed, base.speed * 1.15, 1e-9, "Swift Predators")
    end,

    ["Sharper Spit: enemy shots fly faster"] = function(t)
        local function firstShotSpeed(level)
            local g = runAt(level, 11)
            g.player.invulnerable = 999
            for _ = 1, 120 * 30 do
                g:update(DT, {})
                g.player.invulnerable = 999
                for _, b in ipairs(g.bullets) do
                    if b.owner == "alien" then return math.sqrt(b.vx * b.vx + b.vy * b.vy) end
                end
            end
        end
        local v0, v2 = firstShotSpeed(0), firstShotSpeed(2)
        t.ok(v0 and v2, "both runs fired")
        if v0 and v2 then t.near(v2 / v0, 1.15, 0.02, "15% faster") end
    end,

    ["Lean Hunting: meat feeds less growth"] = function(t)
        local function growth(level)
            local g = runAt(level)
            g.pickups = {}
            for _ = 1, 10 do g.pickups[#g.pickups + 1] = H.meatOnPlayer(g) end
            g:update(DT, {})
            return g.meat + g.meatCarry
        end
        t.near(growth(4) / growth(0), 0.8, 1e-9)
    end,

    ["Fewer Second Looks: one reroll fewer"] = function(t)
        t.eq(runAt(8).rerolls, Game.REROLLS_PER_RUN - 1)
    end,

    ["Boss Fury: bosses are tougher"] = function(t)
        local g = Game.new({ seed = 5 })
        g:setThreat(7)
        g:keypressed("return")
        g.mode, g.wave, g.bullets = "draft", 3, {}
        g.levelsBanked, g.bossPickDue = 0, false
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        H.calmTide(g)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        t.ok(g.boss, "the boss arrived")
        t.near(g.boss.parts.core.max, Boss.DEFS.bloom.parts[3].hp * 1.3, 1e-9)
        t.near(g.boss.parts.core.hp, g.boss.parts.core.max, 1e-9, "at full health")
    end,

    ["the profile: a win opens the next level, Threat pays more, records per creature"] = function(t)
        local p = Save.defaults()
        t.eq(p.threat, 0, "a new profile has only Threat 0")
        local won = { result = "won", wavesCleared = 12, bosses = 3, kills = 500, time = 900, threat = 0 }
        local _, beat = Save.record(p, won, 1000, "spitfin")
        t.eq(p.threat, 1, "a win at 0 opens 1"); t.ok(beat.threat)
        local lost = { result = "dead", wavesCleared = 5, bosses = 1, kills = 200, time = 300, threat = 1 }
        local _, beat2 = Save.record(p, lost, 100, "spitfin")
        t.eq(p.threat, 1, "a loss opens nothing"); t.eq(beat2.threat, nil)
        won.threat = 1
        Save.record(p, won, 1000, "moray")
        t.eq(p.threat, 2)
        won.threat = 0
        Save.record(p, won, 1000, "moray")
        t.eq(p.threat, 2, "a win below the top does not lower it")
        t.eq(p.creature.moray.threat, 1, "the creature's highest Threat won")
        t.eq(p.creature.spitfin.threat, 0)
        won.threat = Threat.MAX
        p.threat = Threat.MAX
        Save.record(p, won, 1000, "spitfin")
        t.eq(p.threat, Threat.MAX, "nothing past the top")
        t.eq(p.creature.spitfin.threat, Threat.MAX)
        -- Payout: +15% a level.
        local run = { result = "dead", wavesCleared = 10, bosses = 0, kills = 0 }
        local base = Save.payout(run)
        run.threat = 4
        t.eq(Save.payout(run), math.floor(base * 1.6 + 0.5))
        -- Round trip, and an older profile without Threat.
        local back = Save.parse(Save.serialize(p))
        t.eq(back.threat, Threat.MAX); t.eq(back.creature.moray.threat, 1)
        local old = Save.parse("version = 1\ncores = 5\n")
        t.eq(old.threat, 0)
    end,
}
