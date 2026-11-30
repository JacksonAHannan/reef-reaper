-- Hunting divers (the user, 2026-11-30: "divers should be more aggressive
-- about diving AT the player to try and get them. Make it feel like the
-- player is being hunted"): a diving Comb Jelly swims straight at where the
-- creature is going, turning hard, and a miss brings it back for another
-- pass; the other diving fish follow the creature's height too.
local Swarm = require("swarm")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function center(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

-- A wave-2 formation settled, one fish of kind launched on a dive alone.
local function diving(kind, wave)
    local g = H.startAtWave(wave or 2)
    local formed = H.settle(g)
    g.player.invulnerable = 99
    local fish
    for _, a in ipairs(formed) do
        if a.type == kind and not fish and a.slot.zone == "top" then fish = a
        elseif a.state == "formation" then a.state = "cruise"; a.vx = 0 end
    end
    fish.state, fish.windup = "windup", 0
    g:update(DT, {})
    return g, fish
end

return {
    ["a Comb Jelly dives at where the creature is now, not where it was"] = function(t)
        local g, a = diving("diver")
        t.eq(a.state, "diving")
        local p = g.player
        p.x = g.world.left + 40                                  -- the creature swims far left
        local x, y = center(g)
        local closest = math.huge
        for _ = 1, math.ceil(1.6 / DT) do
            g:update(DT, {})
            p.x = g.world.left + 40
            closest = math.min(closest, math.sqrt((a.cx - x) ^ 2 + (a.cy - y) ^ 2))
            if a.state ~= "diving" then break end
        end
        t.ok(closest < 70, "it came at the creature where it went: " .. math.floor(closest) .. " px")
    end,

    ["it leads a swimming creature"] = function(t)
        local g, a = diving("diver")
        local wp
        for _, w in ipairs(a.wps) do if w.hunt then wp = w end end
        t.ok(wp, "a hunt")
        a.wp = 2
        g.preyX, g.preyY = nil, nil
        g.player.x = g.player.x                                   -- held still: no lead
        g:update(DT, {})
        local x = center(g)
        t.ok(math.abs(wp[1] - x) < 2, "still: right on it")
        for _ = 1, 30 do
            g.player.x = g.player.x + 300 * DT                    -- swimming right
            g:update(DT, {})
        end
        x = center(g)
        t.ok(wp[1] > x + 30, "swimming: ahead of it")
    end,

    ["a miss brings it back for another pass, then home"] = function(t)
        local g, a = diving("diver")
        t.eq(a.passes, Swarm.HUNT.PASSES[1], "a juvenile's passes")
        a.wp = #a.wps + 1                                         -- past the creature,
        a.cx, a.cy, a.vx, a.vy = g.world.w / 2, g.world.h + 60, 0, 300   -- out of the water
        g:update(DT, {})
        t.eq(a.state, "diving", "back in")
        t.ok(a.wps[1].hunt, "hunting again")
        t.ok(a.vy < 0, "turned back at once")
        t.eq(a.passes, Swarm.HUNT.PASSES[1] - 1)
        a.wp = #a.wps + 1
        a.cx, a.cy = g.world.w / 2, g.world.h + 60
        g:update(DT, {})
        t.eq(a.state, "returning", "its passes spent: home")
    end,

    ["a pass gives up in time, so no hunt runs forever"] = function(t)
        local g, a = diving("diver")
        a.wp = 2
        a.huntT = Swarm.HUNT.PASS_TIME
        g:update(DT, {})
        t.eq(a.wp, 3, "flies on")
    end,

    ["the other diving fish follow the creature's height too"] = function(t)
        local g, a = diving("drone", 1)
        local track
        for _, w in ipairs(a.wps) do if w.track then track = w end end
        t.ok(track and track.tracky, "both ways")
    end,
}
