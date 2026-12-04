-- The new attackers (attackers.lua; the user, 2026-11-30: "We need to
-- drastically increase the variety of enemies as well as their attack
-- patterns and how the player dodges them"): each special attack is
-- telegraphed and has an answer, and they arrive wave by wave.
local Game = require("game")
local Waves = require("waves")
local Attackers = require("attackers")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function find(list, kind, test)
    for _, a in ipairs(list) do
        if (not kind or a.type == kind) and (not test or test(a)) then return a end
    end
end

local function center(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

-- A wave settled into formation, the creature open to hits and nothing else
-- attacking; shots cleared.
-- torchfins: their rule alone in force (the Torchfins are a difficulty from
-- Midnight I, threat.lua; the owner, 2026-12-04), the base game's otherwise.
local function settled(wave, torchfins)
    local g
    if torchfins then
        g = H.started(1)
        g.threatRules.torchfin = true
        g.mode, g.wave, g.bullets = "draft", wave - 1, {}
        g.levelsBanked, g.bossPickDue = 0, false
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        H.calmTide(g)
    else
        g = H.startAtWave(wave)
    end
    local formed = H.settle(g)
    g.bullets = {}
    g.player.invulnerable, g.player.dashSafe = 0, 0
    g.lastHit = nil
    return g, formed
end

local function shotsFrom(g, kind)
    local out = {}
    for _, b in ipairs(g.bullets) do if b.owner == "alien" and b.from == kind then out[#out + 1] = b end end
    return out
end

local function moveCreature(g, dx, dy)
    local p = g.player
    p.x, p.y = p.x + dx, p.y + (dy or 0)
end

return {
    ["new attacks arrive wave by wave"] = function(t)
        local function has(n, kind)
            for _, s in ipairs(Waves.build(n).slots) do if s.type == kind then return true end end
            return false
        end
        t.ok(not has(1, "bombardier") and has(2, "bombardier") and Waves.build(2).lob, "sacs from wave 2")
        t.ok(not has(2, "pulsejelly") and has(3, "pulsejelly") and Waves.build(3).pulse, "rings from wave 3")
        t.ok(not Waves.build(3).sweep and Waves.build(4).sweep, "flank sweeps from wave 4")
        t.ok(not has(4, "torchfin") and has(5, "torchfin") and Waves.build(5).beam, "beams from wave 5")
        t.ok(not has(6, "shadowfin") and has(7, "shadowfin") and Waves.build(7).ambush, "ambushes from wave 7")
        for n = 7, 14 do
            local spec = Waves.build(n)
            t.ok(spec.lob and spec.pulse and spec.beam and spec.ambush and spec.sweep, "all of them by wave " .. n)
        end
    end,

    ["a cause of death names each attack"] = function(t)
        t.eq(Game.causeText({ kind = "shot", who = "bombardier", move = "sac" }), "a Bombardier's spore sac")
        t.eq(Game.causeText({ kind = "shot", who = "torchfin", move = "beam" }), "a Torchfin's beam")
        t.eq(Game.causeText({ kind = "ram", who = "shadowfin" }), "a Shadowfin's ambush")
        t.eq(Game.causeText({ kind = "shot", who = "pulsejelly" }), "a Pulse Jelly's shot")
    end,

    ["Bombardier: a sac lands on where the creature was, and bursts after its fuse"] = function(t)
        local L = Attackers.LOB
        local g = settled(2)
        local x, y = center(g)
        g.lobTimer = 0
        g:update(DT, {})
        t.eq(#g.lobs, 1, "a sac thrown")
        local l = g.lobs[1]
        t.ok(math.abs(l.x1 - x) < 2 and math.abs(l.y1 - y) < 2, "aimed where the creature is")
        H.run(g, L.FLIGHT - 0.1, {})
        t.eq(g.lastHit, nil, "nothing yet in flight")
        H.run(g, L.FUSE + 0.2, {})
        t.eq(#g.lobs, 0, "burst")
        t.ok(g.lastHit and g.lastHit.who == "bombardier" and g.lastHit.move == "sac", "standing in its ring hurts")
    end,

    ["Bombardier: stepping out of the ring is safe"] = function(t)
        local L = Attackers.LOB
        local g = settled(2)
        g.lobTimer = 0
        g:update(DT, {})
        moveCreature(g, L.R * 2 + 40)
        H.run(g, L.FLIGHT + L.FUSE + 0.1, {})
        t.eq(#g.lobs, 0, "burst")
        t.eq(g.lastHit, nil, "missed")
    end,

    ["an adult Bombardier's burst throws a ring of slow pellets"] = function(t)
        local L = Attackers.LOB
        local g = settled(5)
        g.player.invulnerable = 99
        g.lobTimer = 0
        g:update(DT, {})
        t.eq(#g.lobs, 1)
        H.run(g, L.FLIGHT + L.FUSE + DT, {})
        t.eq(#shotsFrom(g, "bombardier"), L.RING, "a ring of " .. L.RING)
    end,

    ["Pulse Jelly: it swells, then rings; its rings take turns, a spoke then a gap on the creature"] = function(t)
        local P = Attackers.PULSE
        local g = settled(3)
        g.player.invulnerable = 99
        local x, y = center(g)
        g.pulseTimer = 0
        g:update(DT, {})
        local jelly = find(g.aliens, "pulsejelly", function(a) return a.pulseT end)
        t.ok(jelly, "one swells")
        H.run(g, P.WINDUP, {})
        local ring = shotsFrom(g, "pulsejelly")
        t.eq(#ring, P.SPOKES, "a ring of " .. P.SPOKES)
        local function nearest(list)
            local aim, best = math.atan2(y - jelly.cy, x - jelly.cx), math.huge
            for _, b in ipairs(list) do
                local d = math.abs((math.atan2(b.vy, b.vx) - aim + math.pi) % (2 * math.pi) - math.pi)
                best = math.min(best, d)
            end
            return best
        end
        t.ok(nearest(ring) < 0.05, "a spoke on the creature")
        g.bullets = {}
        jelly.pulseT = DT
        g:update(DT, {})
        t.ok(nearest(shotsFrom(g, "pulsejelly")) > math.pi / P.SPOKES * 0.8, "then a gap on it")
    end,

    ["Torchfin: its aim follows the creature, holds, then the beam sweeps through where it was"] = function(t)
        local Bm = Attackers.BEAM
        local g = settled(5, true)
        g.beamTimer = 0
        g:update(DT, {})
        local fish = find(g.aliens, "torchfin", function(a) return a.beamT end)
        t.ok(fish, "one charges")
        local before = fish.beamAim
        moveCreature(g, 120)
        g:update(DT, {})
        t.ok(math.abs(fish.beamAim - before) > 0.01, "the aim follows while it charges")
        moveCreature(g, -120)                                        -- back where it was
        H.run(g, fish.beamT - Bm.LOCK + DT, {})
        local held = fish.beamAim
        moveCreature(g, 0, -40)
        g:update(DT, {})
        t.near(fish.beamAim, held, 1e-9, "held once locked")
        moveCreature(g, 0, 40)
        H.run(g, fish.beamT + Bm.TIME + DT, {})
        t.ok(g.lastHit and g.lastHit.who == "torchfin" and g.lastHit.move == "beam", "the sweep caught it")
    end,

    ["Torchfin: a dash through the beam is safe"] = function(t)
        local Bm = Attackers.BEAM
        local g = settled(5, true)
        t.ok(find(g.aliens, "torchfin"), "a Torchfin to dash past")
        g.beamTimer = 0
        g:update(DT, {})
        g.player.dashSafe = 99                                       -- dashing through
        H.run(g, Bm.CHARGE + Bm.TIME + 0.1, {})
        t.eq(g.lastHit, nil, "untouched")
    end,

    ["Shadowfin: it leaves, its shadow follows the creature then holds, and it strikes there"] = function(t)
        local A = Attackers.AMBUSH
        local g = settled(7)
        g.ambushTimer = 0
        g:update(DT, {})
        local fish = find(g.aliens, "shadowfin", function(a) return a.state == "rising" end)
        t.ok(fish, "one leaves its slot")
        local ok = false
        for _ = 1, math.ceil(2 / DT) do
            g:update(DT, {})
            if fish.state == "lurking" then ok = true; break end
        end
        t.ok(ok, "under the water")
        t.ok(fish.cy < 0, "out of the water while it lurks")
        moveCreature(g, 90)
        H.run(g, A.TRACK * 0.8, {})
        local x = center(g)
        t.ok(math.abs(fish.spotX - x) < 20, "its shadow follows")
        H.run(g, A.TRACK * 0.3, {})
        local sx, sy = fish.spotX, fish.spotY
        moveCreature(g, 160)                                         -- off the held shadow
        H.run(g, fish.tell + DT, {})
        t.eq(fish.state, "ambushstrike", "it strikes")
        t.ok(math.abs(fish.cx - sx) < 1e-6 and math.abs(fish.cy - sy) < 1e-6, "where its shadow held")
        t.eq(g.lastHit, nil, "missed: the creature moved off")
        H.run(g, A.STRIKE + DT, {})
        t.eq(fish.state, "ambushexposed", "then it lies exposed")
        H.run(g, A.EXPOSED + DT, {})
        t.eq(fish.state, "returning", "then swims home")
    end,

    ["Shadowfin: staying on its shadow is a hit"] = function(t)
        local g = settled(7)
        g.ambushTimer = 0
        g:update(DT, {})
        local fish = find(g.aliens, "shadowfin", function(a) return a.state == "rising" end)
        local hit = false
        for _ = 1, math.ceil(4 / DT) do
            g:update(DT, {})
            if g.lastHit then hit = true; break end
        end
        t.ok(hit and g.lastHit.kind == "ram" and g.lastHit.who == "shadowfin", "struck")
        t.ok(fish, "it was a shadowfin")
    end,

    ["a flank column sweeps across at its height, leaving a gap, then swims back in from its wall"] = function(t)
        local S = Attackers.SWEEP
        local g = settled(4)
        g.player.invulnerable = 99
        g.pulseAt = -99                                              -- the first flank opens now
        local zone
        for _ = 1, math.ceil(8 / DT) do
            g:update(DT, {})
            zone = (g.zoneOpen.left and "left") or (g.zoneOpen.right and "right")
            if zone then
                local all = true
                for _, a in ipairs(g.aliens) do
                    if a.slot and a.slot.zone == zone and a.state ~= "formation" then all = false end
                end
                if all then break end
            end
        end
        local column = {}
        for _, a in ipairs(g.aliens) do if a.slot and a.slot.zone == zone then column[#column + 1] = a end end
        t.ok(#column >= 3, "a flank column in place")
        g.sweepTimer = 0
        g:update(DT, {})
        local going, home, rows = 0, {}, {}
        for _, a in ipairs(column) do
            if a.state == "sweepwind" then going = going + 1 else home[a.slot.row] = true end
        end
        t.ok(going > 0, "it winds up")
        local gapRows = 0
        for _ in pairs(home) do gapRows = gapRows + 1 end
        t.eq(gapRows, S.GAP, "a gap of " .. S.GAP .. " rows left home")
        H.run(g, S.WINDUP + DT, {})
        local dir = (zone == "left") and 1 or -1
        local mover = find(column, nil, function(a) return a.state == "sweeping" end)
        t.ok(mover and mover.vx * dir > 0 and mover.vy == 0, "straight across, away from its wall")
        local back = false
        for _ = 1, math.ceil(6 / DT) do
            g:update(DT, {})
            if mover.state == "returning" then back = true; break end
        end
        t.ok(back, "then home")
    end,
}
