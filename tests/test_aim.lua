-- Dash aim assist (the user, 2026-11-29: "more precision with the dash
-- directions"). A stick aims at any angle; the keyboard and D-pad dash 8
-- ways, so a dash bends up to Game.AIM_ASSIST.CONE toward the fish or open
-- boss part most in line with it. A setting turns it off.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function started(assist)
    local g = Game.new({ seed = 4 })
    g:setCreature("spitfin")
    g:keypressed("return")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    if assist ~= nil then g:setAimAssist(assist) end
    return g
end

local function fishAt(g, deg, dist)
    local p = g.player
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    local r = math.rad(deg)                        -- degrees right of straight up
    local a = { type = "drone", hp = 100, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x + math.sin(r) * dist, cy = y - math.cos(r) * dist, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

-- Dash straight up; the angle (degrees right of up) it went.
local function dashUp(g)
    g:update(DT, { moveY = -1, dash = true })
    local p = g.player
    return math.deg(math.atan2(p.dashAimX, -p.dashAimY))
end

return {
    ["a dash bends onto a fish a little off its line"] = function(t)
        local g = started()
        fishAt(g, 15, 250)
        t.near(dashUp(g), 15, 0.5, "it aims at the fish")
    end,

    ["not onto one far off its line, nor out of reach"] = function(t)
        local g = started()
        fishAt(g, 40, 200)
        t.near(dashUp(g), 0, 1e-6, "40 degrees off: straight up")
        local f = started()
        fishAt(f, 10, f.stats.dashDistance * Game.AIM_ASSIST.RANGE + 60)
        t.near(dashUp(f), 0, 1e-6, "too far: straight up")
    end,

    ["the straightest fish wins over a nearer one further off"] = function(t)
        local g = started()
        fishAt(g, 18, 120)
        fishAt(g, 3, 260)
        t.near(dashUp(g), 3, 0.5)
    end,

    ["with the setting off, a dash goes straight"] = function(t)
        local g = started(false)
        fishAt(g, 15, 250)
        t.near(dashUp(g), 0, 1e-6)
    end,
}
