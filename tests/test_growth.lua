-- Phase 3b Stage B: molting into a larger world, and adult and elder forms.
local Game = require("game")
local Waves = require("waves")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function find(g, kind)
    for _, a in ipairs(g.aliens) do if a.type == kind then return a end end
end

local function count(g, owner)
    return H.count(g, owner)
end

-- A lone enemy of a given kind and form, already solid, in no slot.
local function enemy(g, kind, form, cx, cy)
    local t = Game.ENEMY_TYPES[kind]
    local a = { type = kind, hp = t.hp * Game.FORM_HP[form], w = t.w, h = t.h, form = form,
                state = "cruise", cx = cx, cy = cy, vx = 0, vy = 0 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["a new depth molts the creature into a larger world"] = function(t)
        local g = H.startAtWave(4)
        t.eq(g.world.scale, 1)
        local p = g.player
        local fromCentre, fromBottom = p.x - g.world.w / 2, g.world.h - p.y
        g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        H.calmTide(g)                                     -- on to wave 5
        t.eq(g.wave, 5)
        t.eq(g.world.scale, Waves.WORLD_SCALE[2])
        t.ok(H.hasEvent(g, "molt"), "molt event")
        t.near(p.x - g.world.w / 2, fromCentre, 1e-9, "it keeps its place around the bottom centre")
        t.near(g.world.h - p.y, fromBottom, 1e-9)
        t.near(g.world.zoneTop, Game.ZONE_TOP * g.world.scale, 1e-9, "the swimming zone grew too")
        H.run(g, 3, { moveY = -1 })
        t.near(p.y, g.world.ceiling, 1e-9, "and the creature can swim up to the new ceiling")
    end,

    ["a new run starts back in the shallows' world"] = function(t)
        local g = H.startAtWave(9)
        t.eq(g.world.scale, Waves.WORLD_SCALE[3])
        g.mode = "gameover"
        g:keypressed("return")
        t.eq(g.world.scale, 1)
        t.near(g.player.y, 620, 1e-9)
    end,

    ["adults and elders are tougher"] = function(t)
        local base = Game.ENEMY_TYPES.drone.hp
        t.eq(find(H.startAtWave(1), "drone").hp, base)
        -- (and every wave grows them a little: Waves.hpScale)
        local adult = find(H.startAtWave(5), "drone")
        t.eq(adult.form, 2); t.near(adult.hp, base * Game.FORM_HP[2] * Waves.hpScale(5), 1e-12)
        local elder = find(H.startAtWave(9), "drone")
        t.eq(elder.form, 3); t.near(elder.hp, base * Game.FORM_HP[3] * Waves.hpScale(9), 1e-12)
    end,

    ["adult lancers loop back up through the zone for a second pass"] = function(t)
        local g = H.startAtWave(5)
        local formed = H.settle(g)
        local diver
        for _, a in ipairs(formed) do if a.type == "diver" then diver = a; break end end
        t.ok(diver and diver.form == 2, "an adult lancer")
        diver.state, diver.windup = "windup", 0
        local looped, cameUp, returned = false, false, false
        local lowest = 0
        for _ = 1, math.floor(10 / DT) do
            g:update(DT, {})
            g.player.invulnerable = 1
            if not H.contains(g.aliens, diver) then break end
            if diver.looped then
                looped = true
                if diver.cy < lowest - 100 then cameUp = true end
            else
                lowest = math.max(lowest, diver.cy)
            end
            if diver.state == "returning" then returned = true; break end
        end
        t.ok(looped, "it looped instead of returning")
        t.ok(cameUp, "and swam back up through the water")
        t.ok(returned, "then went home")
    end,

    ["elder lancers leave a wake of pellets"] = function(t)
        local g = H.startAtWave(9)
        local formed = H.settle(g)
        g.bullets = {}
        local diver
        for _, a in ipairs(formed) do if a.type == "diver" then diver = a; break end end
        t.eq(diver.form, 3)
        diver.state, diver.windup = "windup", 0
        H.run(g, 1.6)
        t.eq(diver.wakes, Game.WAKE_PELLETS, "a full wake")
    end,

    ["adult bonehelms fire a fan of three"] = function(t)
        local g = H.startAtWave(5)
        local formed = H.settle(g)
        for _, a in ipairs(formed) do if a.type ~= "plated" then a.state = "queued" end end
        g.bullets, g.fireTimer = {}, 0
        g:update(DT, {})
        t.eq(count(g, "alien"), 3)
    end,

    ["elder bonehelms die in a ring of shards"] = function(t)
        local g = H.startAtWave(9)
        H.calm(g)
        g.aliens, g.bullets = {}, {}
        local a = enemy(g, "plated", 3, 480, 200)
        a.hp = 0.5
        H.shootAt(g, a); g:update(DT, {})
        t.ok(not H.contains(g.aliens, a))
        t.eq(count(g, "alien"), Game.DEATH_RING)
    end,

    ["adult lanternmaws fire a second bolt; elders a fan after a longer warning"] = function(t)
        local function volley(wave)
            local g = H.startAtWave(wave)
            local formed = H.settle(g)
            g.bullets = {}
            local sniper
            for _, a in ipairs(formed) do if a.type == "sniper" then sniper = a; break end end
            g.snipeTimer = 0
            g:update(DT, {})
            g.snipeTimer = math.huge
            local charging
            for _, a in ipairs(g.aliens) do if a.charge then charging = a end end
            local total = charging.chargeTotal
            H.run(g, total + 0.3)
            local bolts = 0
            for _, b in ipairs(g.bullets) do if b.kind == "bolt" then bolts = bolts + 1 end end
            return bolts, total
        end
        local b1, c1 = volley(4)
        local b2 = volley(5)
        local b3, c3 = volley(9)
        t.eq(b1, 1, "juvenile: one bolt"); t.near(c1, Game.SNIPER_CHARGE, 1e-12)
        t.eq(b2, 2, "adult: two bolts")
        t.eq(b3, 3, "elder: a three-bolt fan"); t.near(c3, Game.SNIPER_CHARGE_ELDER, 1e-12)
    end,

    ["adult gnashers send a mirrored pair of schools"] = function(t)
        local function schools(wave)
            local g = H.startAtWave(wave)
            local formed = H.settle(g)
            for _, a in ipairs(formed) do
                if a.type ~= "drone" then a.state = "queued" end
            end
            g.diveTimer = 0
            g:update(DT, {})
            local ids, n = {}, 0
            for _, a in ipairs(g.aliens) do
                if a.school and not ids[a.school] then ids[a.school] = true; n = n + 1 end
            end
            return n
        end
        -- Only drones dive here, so the schools' size is pinned to the old
        -- one: wave 9's drones fill three schools of that size (the count of
        -- schools is the point, not their size).
        local Waves = require("waves")
        local school = Waves.PRESSURE.SCHOOL
        Waves.PRESSURE.SCHOOL = 0
        t.eq(schools(1), 1, "juveniles: one school")
        t.eq(schools(5), 2, "adults: a mirrored pair")
        t.eq(schools(9), 3, "elders: three")
        Waves.PRESSURE.SCHOOL = school
    end,
}
