-- The content pass (the user, 2026-11-29: "implement the content"; designs:
-- research/enemy-design.md 2.1-2.6): the Spineburr, the Lantern Shoal, the
-- Hookfang, the Riftworm, the giant shadow and its gape, and the Venomous,
-- Ink and Flashstep elites.
local Game = require("game")
local Waves = require("waves")
local Elites = require("elites")
local Hazards = require("hazards")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function find(list, kind)
    for _, a in ipairs(list) do if a.type == kind then return a end end
end

local function indexOf(g, a)
    for i, o in ipairs(g.aliens) do if o == a then return i end end
end

local function alienShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end

local function meat(g)
    local n = 0
    for _, k in ipairs(g.pickups) do if k.kind == "meat" then n = n + 1 end end
    return n
end

-- A settled wave n, the creature untouchable, the swarm calm.
local function settled(n)
    local g = H.startAtWave(n)
    local formed = H.settle(g)
    g.player.invulnerable = 999
    g.bullets = {}
    return g, formed
end

return {
    ["each species comes in at its depth"] = function(t)
        local function has(n, kind)
            for _, s in ipairs(Waves.build(n).slots) do if s.type == kind then return true end end
            return false
        end
        t.ok(not has(2, "spineburr") and has(3, "spineburr"), "the first Spineburrs on wave 3")
        t.ok(not has(4, "lanternfish") and has(5, "lanternfish"), "the Lantern Shoal from the Twilight")
        t.ok(not has(4, "hookfang") and has(5, "hookfang"), "the Hookfang from the Twilight")
        t.ok(not Waves.build(9).rift and Waves.build(10).rift, "Riftworms from wave 10")
        t.ok(Waves.build(11).shadow and not Waves.build(11).gape, "the shadow crosses wave 11")
        t.ok(Waves.build(12).shadow and Waves.build(12).gape, "and gapes on wave 12")
    end,

    ["a Spineburr drifts to the zone's edge, swells on its fuse, and bursts into spines"] = function(t)
        local g, formed = settled(3)
        local burr = find(formed, "spineburr")
        t.ok(burr, "wave 3 holds one")
        local score, pieces = g.score, meat(g)
        burr.state = "drifting"
        for _ = 1, math.floor(10 / DT) do
            g:update(DT, {})
            if burr.state == "fusing" then break end
        end
        t.eq(burr.state, "fusing", "it reached the zone's edge")
        t.near(burr.cy, g.world.zoneTop - 30 * g.world.scale, 1e-6)
        t.eq(alienShots(g), 0, "nothing yet")
        H.run(g, Game.ENEMY_TYPES.spineburr.mine.fuse + 0.05)
        t.eq(alienShots(g), Game.ENEMY_TYPES.spineburr.mine.spokes, "a ring of spines")
        t.ok(not H.contains(g.aliens, burr), "spent")
        t.eq(g.score, score, "a burst pays nothing")
        t.eq(meat(g), pieces)
    end,

    ["an adult Hookfang locks a lane over the creature, rushes it leaving a line, and rushes back"] = function(t)
        local g, formed = settled(5)
        local fang = find(formed, "hookfang")
        t.ok(fang and fang.form == 2, "an adult")
        local px = g.player.x + g.player.w / 2
        fang.state, fang.hookX = "hooking", px
        local locked, rushedDown, cameBack = false, false, false
        local slow
        for _ = 1, math.floor(8 / DT) do
            g:update(DT, {})
            if fang.state == "rushing" and fang.vy < 0 and not slow then
                -- The line it left on the way down (counted before it drifts away).
                slow = 0
                for _, b in ipairs(g.bullets) do
                    if b.owner == "alien" and math.abs(b.vy) < 60 then slow = slow + 1 end
                end
            end
            if fang.state == "locking" and not locked then
                locked = true
                t.near(fang.laneX, px, 1, "its lane is over the creature")
                t.near(fang.cy, g.world.zoneTop - 70 * g.world.scale, 1e-6)
                t.eq(alienShots(g), 0, "nothing during the lock")
            end
            if fang.state == "rushing" and fang.vy > 0 then rushedDown = true end
            if fang.state == "rushing" and fang.vy < 0 then cameBack = true end
            if fang.state == "formation" then break end
        end
        t.ok(locked and rushedDown, "locked, then rushed")
        t.ok(cameBack, "an adult rushes back up its lane")
        t.eq(slow, Game.ENEMY_TYPES.hookfang.hook.wake, "a line of slow pellets down the lane")
        t.eq(fang.state, "formation", "home again")
    end,

    ["a Lantern Shoal scatters when its leader dies; an adult leader throws pellets"] = function(t)
        local g, formed = settled(5)
        local school = {}
        for _, a in ipairs(formed) do
            if a.type == "lanternfish" and #school < 3 then school[#school + 1] = a end
        end
        t.eq(#school, 3)
        local lead = school[1]
        lead.state, lead.windup, lead.school, lead.leader = "windup", 0.05, 99, nil
        for i = 2, 3 do
            local m = school[i]
            m.state, m.windup, m.school, m.leader = "windup", 0.05 + i * 0.12, 99, lead
        end
        H.run(g, 0.6)
        t.eq(lead.state, "diving")
        lead.hp = 0
        g:update(DT, {})
        for i = 2, 3 do
            t.eq(school[i].state, "scatter", "follower " .. i .. " scatters")
            local away = (school[i].cx - lead.cx) * school[i].vx + (school[i].cy - lead.cy) * school[i].vy
            t.ok(away > 0, "outward")
        end
        t.eq(alienShots(g), 4, "the adult leader's pellets")
        -- Then home (it may reach its slot quickly when it scattered toward it).
        local after
        for _ = 1, math.ceil(1.5 / DT) do
            g:update(DT, {})
            if school[2].state ~= "scatter" then after = school[2].state; break end
        end
        t.eq(after, "returning", "then home")
    end,

    ["a Riftworm telegraphs at the creature, strikes up its lane, then lies exposed"] = function(t)
        local g = settled(10)
        g.riftTimer = 0
        g:update(DT, {})
        local worm = find(g.aliens, "riftworm")
        t.ok(worm, "it came")
        t.eq(worm.state, "rifttell")
        t.near(worm.cx, g.player.x + g.player.w / 2, 1, "under the creature")
        H.run(g, Hazards.RIFT_TELL + DT)
        t.eq(worm.state, "riftstrike")
        t.near(worm.h, Game.ENEMY_TYPES.riftworm.h, 1e-6, "its whole length up the lane")
        t.near(worm.y + worm.h, g.world.bottom, 1e-6, "from the seabed")
        H.run(g, Hazards.RIFT_STRIKE + DT)
        t.eq(worm.state, "riftexposed")
        t.ok(worm.h < Game.ENEMY_TYPES.riftworm.h, "its head out")
        local pieces = meat(g)
        worm.hp = 0
        g:update(DT, {})
        t.ok(not H.contains(g.aliens, worm), "killed while exposed")
        t.ok(meat(g) > pieces, "and it pays its meat")
    end,

    ["the gape strikes the creature outside its safe lane, not inside, and takes the school"] = function(t)
        local function gaped(moveIn)
            local g, formed = settled(12)
            g.player.invulnerable = 0
            H.whole(g)
            g.shadow, g.shadowDone = { t = 0, dur = Hazards.SHADOW_TIME, dir = 1 }, true
            H.run(g, Hazards.SHADOW_TIME + DT)
            local G = g.shadow and g.shadow.gape
            t.ok(G and G.stage == "tell", "it turns and warns")
            if moveIn then g.player.x = G.x - g.player.w / 2 end
            local pieces = meat(g)
            H.run(g, Hazards.GAPE_TELL - 2 * DT)
            -- Which side of the lane each fish is on as the jaws close.
            local outside, inside = 0, 0
            for _, a in ipairs(formed) do
                if math.abs(a.cx - G.x) > G.half then outside = outside + 1 else inside = inside + 1 end
            end
            H.run(g, 4 * DT)
            local left = 0
            for _, a in ipairs(formed) do if H.contains(g.aliens, a) then left = left + 1 end end
            return g, outside, inside, left, meat(g) - pieces
        end
        local g = gaped(false)
        t.ok(H.life(g) < g.stats.hpMax + g.stats.chitinMax, "caught outside the lane")
        local g2, outside, inside, left, gained = gaped(true)
        t.eq(H.life(g2), g2.stats.hpMax + g2.stats.chitinMax, "safe inside it")
        t.ok(outside > 0 and inside > 0, "fish on both sides")
        t.eq(left, inside, "it took every fish outside the lane")
        t.ok(gained > 0, "and they dropped their meat")
    end,

    ["a Venomous elite dies in a cloud that stings only once it has armed"] = function(t)
        local g, formed = settled(4)
        g.player.invulnerable = 0
        H.whole(g)
        local life = H.life(g)
        local fish = formed[1]
        Elites.apply(fish, "venomous")
        fish.hp = 0
        g:update(DT, {})
        local c = g.clouds[1]
        t.ok(c and c.kind == "venom", "a venom cloud")
        g.player.x, g.player.y = c.x - g.player.w / 2, c.y - g.player.h / 2
        H.run(g, Hazards.CLOUD.venom.arm - 0.05, {})
        t.eq(H.life(g), life, "not before it arms")
        g.player.x, g.player.y = c.x - g.player.w / 2, c.y - g.player.h / 2
        H.run(g, 0.1, {})
        t.near(H.life(g), life - require("health").damageFor(g, { kind = "cloud" }), 1e-6, "then it stings")
    end,

    ["an Ink elite leaves ink when hit, and the ink swallows globs"] = function(t)
        local g, formed = settled(4)
        local fish = formed[1]
        Elites.apply(fish, "ink")
        fish.hp = 50
        H.shootAt(g, fish)
        H.run(g, 0.3)
        local c = g.clouds[1]
        t.ok(c and c.kind == "ink", "ink where it was hit")
        g.bullets = { { x = c.x - 4, y = c.y - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 1 } }
        g:update(DT, {})
        local globs = 0
        for _, b in ipairs(g.bullets) do if b.owner == "player" then globs = globs + 1 end end
        t.eq(globs, 0, "swallowed")
    end,

    ["a Flashstep elite flashes, then hops sideways while it swims free"] = function(t)
        local g, formed = settled(4)
        local fish
        for _, a in ipairs(formed) do if a.type == "drone" then fish = a; break end end
        Elites.apply(fish, "flashstep")
        fish.state, fish.windup = "windup", 0
        H.run(g, 0.2)
        fish.blinkAt = 0.6
        H.run(g, 0.15)
        t.ok(fish.blinkTell, "the flash first")
        local x = fish.cx
        local hopped = false
        for _ = 1, math.floor(0.5 / DT) do
            local before = fish.cx
            g:update(DT, {})
            if math.abs(fish.cx - before) >= 60 then hopped = true end
        end
        t.ok(hopped, "then a hop (" .. math.floor(fish.cx - x) .. " px)")
    end,

    ["the water's clouds keep fading in the clear"] = function(t)
        local g = settled(4)
        Hazards.cloud(g, "venom", 300, 300)
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        local c = g.clouds[1]
        local t0 = c.t
        H.run(g, 0.5)
        t.ok(c.t > t0 + 0.4, "it ages in the clear")
        H.run(g, Hazards.CLOUD.venom.life)
        t.eq(#g.clouds, 0, "and is gone")
    end,
}
