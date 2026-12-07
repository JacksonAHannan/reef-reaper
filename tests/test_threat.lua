-- Threat: the challenge ladder, ten levels, a I and a II of each depth zone
-- (the owner, 2026-12-04; five zones from 2026-11-30), each adding its rules
-- to the levels above; a win opens the next; deeper pays more. The Torchfins
-- join the waves from Midnight I (the owner's pick).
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
    ["the levels: ten, a I and a II of each zone, each adding its rules to the levels above"] = function(t)
        t.eq(Threat.MAX, 9)
        t.eq(#Threat.RULES, 11, "the old ladder's ten rules and the Torchfins")
        local names = { "Sunlight I", "Sunlight II", "Twilight I", "Twilight II", "Midnight I", "Midnight II",
            "Abyssal I", "Abyssal II", "Hadal I", "Hadal II" }
        for z = 0, 9 do
            t.eq(Threat.name(z), names[z + 1])
            t.eq(Threat.ZONES[z].zone, math.floor(z / 2), "two levels a zone")
        end
        t.eq(Threat.badge(0), "SI"); t.eq(Threat.badge(5), "MII"); t.eq(Threat.badge(9), "HII")
        local function adds(level) local o = {}; for _, r in ipairs(Threat.added(level)) do o[#o + 1] = Threat.ruleName(r) end; return table.concat(o, ", ") end
        t.eq(adds(0), "", "Sunlight I is the base game")
        t.eq(adds(1), "Hungry Schools"); t.eq(adds(2), "Sharper Spit"); t.eq(adds(3), "Older Blood")
        t.eq(adds(4), "Torchfins"); t.eq(adds(5), "Lean Hunting, Brittle Shell"); t.eq(adds(6), "Bigger Shoals")
        t.eq(adds(7), "Boss Fury"); t.eq(adds(8), "Fewer Second Looks, Swift Predators"); t.eq(adds(9), "The Deep Wakes")
        local r0 = Threat.rules(0)
        t.eq(r0.dive, 1); t.eq(r0.older, 0); t.eq(r0.rerolls, 0); t.eq(r0.meat, 1); t.eq(r0.torchfin, false)
        local r2 = Threat.rules(2)
        t.near(r2.dive, 0.8, 1e-12); t.near(r2.shotSpeed, 1.15, 1e-12)
        t.eq(r2.older, 0, "Twilight II's rule is not in force at Twilight I")
        t.eq(Threat.rules(3).torchfin, false, "no Torchfins above Midnight I")
        t.eq(Threat.rules(4).torchfin, true, "the Torchfins from Midnight I")
        local r9 = Threat.rules(9)
        t.near(r9.older, 0.5, 1e-12, "the larger older chance holds")
        t.eq(r9.rerolls, -1); t.near(r9.budget, 1.2, 1e-12); t.near(r9.bossHp, 1.3, 1e-12)
        t.near(r9.speed, 1.15, 1e-12); t.near(r9.shard, 0.5, 1e-12); t.eq(r9.torchfin, true)
        t.eq(Threat.clamp(-3), 0); t.eq(Threat.clamp(99), 9); t.eq(Threat.clamp(2.7), 2)
        t.near(Threat.coreMul(9), 1 + 0.15 * 11, 1e-12, "+15% a rule in force")
        for i, r in ipairs(Threat.RULES) do
            t.ok(#Threat.ruleName(r) > 0 and #Threat.ruleText(r) > 0 and #Threat.ruleShort(r) > 0, "rule " .. i .. " is named")
            t.ok(require("lang").has("threat.rule." .. r.id .. ".name"), r.id)
        end
        -- The ten levels of before the zones, in the five zones they became
        -- (save version 1 to 2; version 5 then halves each zone).
        local want = { [0] = 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 4 }
        for old = 0, 10 do t.eq(Threat.fromOld(old), want[old], "old Threat " .. old) end
    end,

    ["the Torchfins join the waves from Midnight I; above it a Loosejaw holds each of their places"] = function(t)
        local function wave6(level)
            local g = Game.new({ seed = 9 })
            g:setThreat(level)
            g:keypressed("return")
            g.mode, g.wave, g.bullets = "draft", 5, {}
            g.levelsBanked, g.bossPickDue = 0, false
            g.draft = { kind = "trophy", offers = {} }
            g:draftSkip()
            H.calmTide(g)
            local n = { torchfin = 0, sniper = 0 }
            for _, sl in ipairs(g.slots) do if n[sl.type] then n[sl.type] = n[sl.type] + 1 end end
            for _, a in ipairs(g.aliens) do t.ok(a.type ~= "torchfin" or level >= 4, "no Torchfin above Midnight I") end
            return g, n
        end
        local spec = Waves.build(6)
        local planned = 0
        for _, sl in ipairs(spec.slots) do if sl.type == "torchfin" then planned = planned + 1 end end
        t.ok(planned > 0 and spec.beam, "wave 6 plans its Torchfins")
        local g3, n3 = wave6(3)
        t.eq(n3.torchfin, 0, "Twilight II: none")
        t.eq(g3.spec.beam, nil, "and no beam timer")
        local g4, n4 = wave6(4)
        t.eq(n4.torchfin, planned, "Midnight I: every one")
        t.ok(g4.spec.beam, "and their beams")
        t.eq(n3.sniper, n4.sniper + planned, "a Loosejaw in each of their places")
    end,

    ["Threat is chosen between runs and stays with the run"] = function(t)
        local g = Game.new({ seed = 3 })
        t.ok(g:setThreat(3)); t.eq(g.threat, 3)
        g:keypressed("return")
        t.eq(g.run.threat, 3, "the run remembers its zone")
        t.eq(g:setThreat(1), false, "not mid-run")
        t.eq(g.threat, 3)
        t.ok(g.threatRules.dive < 1, "its rules are in force")
    end,

    ["Threat 0 plays the base game"] = function(t)
        local g = runAt(0)
        local base = Waves.build(1)
        -- (the base game's fish are 0.70 of the table's: the owner, 2026-12-06)
        t.eq(g.spec.budget, math.floor(base.budget * 0.70 + 0.5)); t.eq(g.spec.dive, base.dive); t.eq(g.spec.speed, base.speed)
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
        local s2, s4 = share(3), share(9)
        t.ok(s2 > 0.15 and s2 < 0.35, string.format("Older Blood: about a quarter (%.2f)", s2))
        t.ok(s4 > 0.38 and s4 < 0.62, string.format("The Deep Wakes: about half (%.2f)", s4))
        local deep = runAt(9)
        for _, a in ipairs(deep.aliens) do
            if a.form == 2 then
                t.near(a.hp, Game.ENEMY_TYPES[a.type].hp * Game.FORM_HP[2], 1e-9,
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
        t.near(growth(5) / growth(0), 0.8, 1e-9)
    end,

    ["Fewer Second Looks: one reroll fewer"] = function(t)
        t.eq(runAt(8).rerolls, Game.REROLLS_PER_RUN - 1)
        t.eq(runAt(7).rerolls, Game.REROLLS_PER_RUN, "not above Hadal I")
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
        local plain = Boss.new(g.boss.kind, g.world)                -- (its unscaled health)
        t.near(g.boss.parts.core.max, plain.parts.core.max * 1.3, 1e-9)
        t.near(g.boss.parts.core.hp, g.boss.parts.core.max, 1e-9, "at full health")
    end,

    ["the profile: a win opens the creature's next level, Threat pays more, records per creature"] = function(t)
        local p = Save.defaults()
        t.eq(Save.openLevel(p, "spitfin"), 0, "a new profile has only Threat 0")
        local won = { result = "won", wavesCleared = 12, bosses = 3, kills = 500, time = 900, threat = 0 }
        local _, beat = Save.record(p, won, 1000, "spitfin")
        t.eq(Save.openLevel(p, "spitfin"), 1, "a win at 0 opens 1"); t.eq(beat.threat, 1)
        local lost = { result = "dead", wavesCleared = 5, bosses = 1, kills = 200, time = 300, threat = 1 }
        local _, beat2 = Save.record(p, lost, 100, "spitfin")
        t.eq(Save.openLevel(p, "spitfin"), 1, "a loss opens nothing"); t.eq(beat2.threat, nil)
        won.threat = 1
        Save.record(p, won, 1000, "moray")
        t.eq(Save.openLevel(p, "moray"), 2)
        won.threat = 0
        local _, beat3 = Save.record(p, won, 1000, "moray")
        t.eq(Save.openLevel(p, "moray"), 2, "a win below the top does not lower it"); t.eq(beat3.threat, nil)
        t.eq(p.creature.moray.threat, 1, "the creature's highest Threat won")
        t.eq(p.creature.spitfin.threat, 0)
        won.threat = Threat.MAX
        Save.record(p, won, 1000, "spitfin")
        t.eq(Save.openLevel(p, "spitfin"), Threat.MAX, "nothing past the top")
        t.eq(p.creature.spitfin.threat, Threat.MAX)
        local _, beat4 = Save.record(p, won, 1000, "spitfin")
        t.eq(beat4.threat, nil, "and a win at the top opens nothing more")
        -- Payout: +15% a rule in force (Twilight I: two).
        local run = { result = "dead", wavesCleared = 10, bosses = 0, kills = 0 }
        local base = Save.payout(run)
        run.threat = 2
        t.eq(Save.payout(run), math.floor(base * 1.3 + 0.5))
        -- Round trip, and an older profile without Threat.
        local back = Save.parse(Save.serialize(p))
        t.eq(Save.openLevel(back, "spitfin"), Threat.MAX); t.eq(back.creature.moray.threat, 1)
        local old = Save.parse("version = 1\ncores = 5\n")
        t.eq(Save.deepestOpen(old), 0)
        -- A profile from the old ten levels: each level becomes its zone.
        local ten = Save.parse("version = 1\nthreat = 7\ncreature.moray.runs = 2\ncreature.moray.wins = 1\n" ..
            "creature.moray.threat = 10\nbadge.bitter_bile = 3\n")
        t.eq(ten.creature.moray.threat, 8, "a win at 10: the Hadal Zone, now Hadal I")
        t.eq(Save.openLevel(ten, "moray"), 9, "and the level past it open")
        t.eq(ten.badge.bitter_bile, nil, "its card badges cleared with the card set (save version 3)")
        t.eq(Save.parse(Save.serialize(ten)).creature.moray.threat, 8, "and saved as levels")
        -- A profile of the five zones (save version 4): each zone opens at its
        -- I (the owner's pick, 2026-12-04); its badges and records the same.
        local five = Save.parse("version = 4\nthreat = 2\ncreature.moray.runs = 3\ncreature.moray.wins = 2\n" ..
            "creature.moray.threat = 4\nbadge.bitter_bile = 3\n")
        t.eq(five.creature.moray.threat, 8, "a win in the Hadal Zone: Hadal I")
        t.eq(Save.openLevel(five, "moray"), 9)
        t.eq(five.badge.bitter_bile, 6, "a card's Abyssal badge: Abyssal I")
        local again = Save.parse(Save.serialize(five))
        t.eq(again.creature.moray.threat, 8, "and kept, not halved again"); t.eq(again.badge.bitter_bile, 6)
    end,
}
