-- Phase 6: elite fish (elites.lua) and death spawns, with the Splitter
-- (the Sporepuff, which bursts into fry) and a parasitic elite's parasites.
local Game = require("game")
local Elites = require("elites")
local Waves = require("waves")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function elites(g)
    local n = 0
    for _, a in ipairs(g.aliens) do if a.elite then n = n + 1 end end
    return n
end

-- A settled formation fish of kind, made the only fish in the water.
local function lone(g, kind)
    local fish = H.settle(g)
    for _, a in ipairs(fish) do
        if a.type == kind then
            g.aliens = { a }
            g.pulses = {}               -- a staged scene: no flank swims in (swarm.lua pulses)
            return a
        end
    end
end

local function byState(g, kind, state)
    local n = 0
    for _, a in ipairs(g.aliens) do
        if a.type == kind and (not state or a.state == state) then n = n + 1 end
    end
    return n
end

return {
    -- A crash the balance bot found (2026-11-29): fry that settle into a free
    -- formation slot have no fire weight, and the formation's fire roll
    -- summed nil. They hold their slot and never fire or dive.
-- The second crash the bot found: an adult gnasher's mirrored school was
    -- led by whatever fish sat nearest the mirrored column, a settled fry
    -- included, and fry have no windup. Only fish that can dive lead.
    ["an adult gnasher's mirrored school never picks a fry to lead"] = function(t)
        local g = H.startAtWave(4)
        local formed = H.settle(g)
        local lead
        for _, a in ipairs(formed) do
            if a.type == "drone" and not a.elite then lead = a; break end
        end
        t.ok(lead, "a gnasher in formation")
        lead.form = 2
        for _, a in ipairs(formed) do
            if a ~= lead then a.type, a.elite = "fry", nil end
        end
        g.player.invulnerable = 999
        for _ = 1, 30 do
            g.diveTimer = 0
            g:update(H.DT, {})
        end
        t.ok(lead.state == "windup" or lead.state == "diving", "the gnasher dived (" .. lead.state .. ")")
        for _, a in ipairs(formed) do
            if a.type == "fry" then t.eq(a.state, "formation", "a fry never leaves to lead") end
        end
    end,

    ["fry settled in the formation: the formation still fires"] = function(t)
        local g = H.startAtWave(4)
        local fry = 0
        for _, a in ipairs(H.settle(g)) do
            if not a.elite and fry < 3 then a.type, fry = "fry", fry + 1 end
        end
        t.eq(fry, 3)
        g.player.invulnerable = 999
        for _ = 1, 20 do
            g.fireTimer = 0
            g:update(H.DT, {})
        end
        local shots = 0
        for _, b in ipairs(g.bullets) do if b.owner == "alien" then shots = shots + 1 end end
        t.ok(shots > 0, "the formation fired")
    end,

    ["elites come by wave: none early, then one, two, three"] = function(t)
        t.eq(elites(H.started(1)), 0, "wave 1")
        t.eq(elites(H.startAtWave(3)), 0, "wave 3")
        t.eq(elites(H.startAtWave(4)), 1, "wave 4")
        t.eq(elites(H.startAtWave(8)), 2, "wave 8")
        t.eq(elites(H.startAtWave(10)), 3, "wave 10")
        for _, a in ipairs(H.startAtWave(10).aliens) do
            if a.elite then
                t.ok(Elites.CAN[a.type], "only fish that can turn elite (" .. a.type .. ")")
                t.ok(Elites.AFFIXES[a.elite], "with a known affix")
            end
        end
    end,

    ["Armoured: twice the health, half the damage"] = function(t)
        local g = H.started(1)
        local a = lone(g, "drone")
        Elites.apply(a, "armoured")
        local full = 2 * Game.ENEMY_TYPES.drone.hp
        t.eq(a.hp, full)
        H.shootAt(g, a)
        g:update(DT, {})
        t.near(a.hp, full - 0.5, 1e-9, "a glob does half")
        t.ok(not a.dead)
        local globs = full / 0.5                -- twice the health at half the damage
        for _ = 1, globs - 2 do H.shootAt(g, a); g:update(DT, {}) end
        t.ok(not a.dead, "alive one glob short")
        H.shootAt(g, a); g:update(DT, {})
        t.ok(a.dead, globs .. " globs to kill an armoured drone")
    end,

    ["Frenzied: it dives half again as fast"] = function(t)
        local g = H.started(1)
        local a = lone(g, "drone")
        Elites.apply(a, "frenzied")
        g.diveTimer = 0
        for _ = 1, 120 do
            g:update(DT, {})
            if a.state == "diving" then break end
        end
        t.eq(a.state, "diving", "it led a dive")
        t.near(a.speed, Game.ENEMY_TYPES.drone.diveSpeed * g.spec.speed * 1.5, 1e-9)
    end,

    ["Parasitic: it dies into parasites that crawl at you"] = function(t)
        local g = H.started(1)
        local a = lone(g, "drone")
        Elites.apply(a, "parasitic")
        g.bullets = { { x = a.x, y = a.y, w = a.w, h = a.h, owner = "player", vx = 0, vy = 0, damage = 5 } }
        g:update(DT, {})
        t.ok(a.dead)
        t.eq(byState(g, "parasite", "crawling"), Elites.PARASITES, "three parasites")
        t.ok(H.hasEvent(g, "brood"))
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local function nearest()
            local best = math.huge
            for _, e in ipairs(g.aliens) do best = math.min(best, math.sqrt((e.cx - px) ^ 2 + (e.cy - py) ^ 2)) end
            return best
        end
        local d0 = nearest()
        p.invulnerable = 999
        H.run(g, 1.0)
        t.ok(nearest() < d0 - 50, "they close in")
        -- One hit kills a parasite.
        local par = g.aliens[1]
        H.shootAt(g, par)
        g:update(DT, {})
        t.ok(par.dead, "a parasite dies to any hit")
        -- Touching one costs a chitin layer.
        local other = g.aliens[1]
        p.invulnerable = 0
        local shields = g.shields
        other.cx, other.cy = px, py
        g:update(DT, {})
        t.eq(g.shields, shields - 1, "a parasite that reaches you bites")
    end,

    ["the Sporepuff bursts into fry that take free slots"] = function(t)
        local g = H.startAtWave(4)
        local puffs = 0
        for _, a in ipairs(g.aliens) do if a.type == "sporepuff" then puffs = puffs + 1 end end
        t.ok(puffs >= 2, "Sporepuffs from wave 4 (" .. puffs .. ")")
        local fish = H.settle(g)
        local puff
        for _, a in ipairs(fish) do if a.type == "sporepuff" then puff = a; break end end
        t.ok(puff, "one in formation")
        g.bullets = { { x = puff.x, y = puff.y, w = puff.w, h = puff.h, owner = "player", vx = 0, vy = 0, damage = 5 } }
        g:update(DT, {})
        t.ok(puff.dead)
        t.eq(byState(g, "fry"), 3, "three fry")
        t.ok(byState(g, "fry", "returning") >= 1, "fry swim to free slots (its own, at least)")
        g.player.invulnerable = 999
        H.calm(g)
        H.run(g, 3.0)
        t.ok(byState(g, "fry", "formation") >= 1, "and join the formation")
    end,

    ["an elite pays double meat and score"] = function(t)
        local function meatFrom(elite)
            local g = H.started(1)
            local a = lone(g, "drone")
            if elite then Elites.apply(a, "frenzied") end
            g.pickups = {}
            local score = g.score
            g.bullets = { { x = a.x, y = a.y, w = a.w, h = a.h, owner = "player", vx = 0, vy = 0, damage = 5 } }
            g:update(DT, {})
            local n = 0
            for _, k in ipairs(g.pickups) do if k.kind == "meat" then n = n + 1 end end
            return n, g.score - score
        end
        local m0, s0 = meatFrom(false)
        local m1, s1 = meatFrom(true)
        t.eq(m1, m0 * 2, "meat"); t.eq(s1, s0 * 2, "score")
    end,

    ["every wave's layout uses known fish"] = function(t)
        for n = 1, 14 do
            for _, s in ipairs(Waves.build(n).slots) do t.ok(Game.ENEMY_TYPES[s.type], "wave " .. n .. ": " .. s.type) end
        end
    end,
}
