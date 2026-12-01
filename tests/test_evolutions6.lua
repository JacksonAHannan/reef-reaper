-- Phase 6: the three evolutions left from the design, on partners that
-- exist now. Each is a mutation plus its partner item.
local Game = require("game")
local Upgrades = require("upgrades")
local Arsenal = require("arsenal")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local PAIRS = {
    { "razor_fins", "serrated_tooth", "razor_wake" },
    { "rupture_cysts", "puffer_gland", "cascade_burst" },
    { "plated_hide", "spined_hide", "nacre_bulwark" },
}

local function run(ids, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(ids) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(DT, {})
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fish(g, x, y, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {

}
