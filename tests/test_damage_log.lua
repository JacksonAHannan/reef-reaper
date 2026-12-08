-- Damage by source (the design review, 2026-11-30: a damage screen for
-- players): every hit credits what dealt it in run.damage, by the health it
-- took, overkill left out (game.lua credit).
local Game = require("game")
local Shots = require("shots")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function run(items, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function dmg(g, src) return (g.run.damage or {})[src] or 0 end

return {
    ["the spit's hits credit the spit, without overkill"] = function(t)
        local g = run()
        local a = fish(g, 300, 300, 0.5)
        g.bullets[#g.bullets + 1] = { x = a.x + 10, y = a.y + 10, w = 8, h = 8, owner = "player", vx = 0, vy = 0,
            damage = 5 }
        g:update(DT, {})
        t.near(dmg(g, "spit"), 0.5, 1e-9, "only the half point of health it had")
    end,

    ["a glob made by an item credits the item"] = function(t)
        local g = run()
        local a = fish(g, 300, 300, 50)
        g.bullets[#g.bullets + 1] = { x = a.x + 10, y = a.y + 10, w = 8, h = 8, owner = "player", vx = 0, vy = 0,
            damage = 2, src = "remora" }
        g:update(DT, {})
        t.ok(dmg(g, "remora") > 0); t.eq(dmg(g, "spit"), 0)
    end,

    ["a shot type credits itself"] = function(t)
        local g = run({ "acid_jet" })
        local px = g.player.x + g.player.w / 2
        local a = fish(g, px, g.player.y - 250, 50)
        g.fireCooldown = 0
        H.run(g, Shots.JET_TIME[1])
        t.ok(dmg(g, "acid_jet") > 0, "the beam's burn")
        t.near(dmg(g, "acid_jet"), 50 - a.hp, 1e-6, "all of what it took")
    end,

    ["pools credit their item"] = function(t)
        local g = run()
        local a = fish(g, 300, 300, 50)
        g.trait = g.trait or {}
        g.trait.pools = { { x = 300, y = 300, r = 40, t = 2, life = 2, dps = 1, kind = "blood", src = "blood_in_the_water" } }
        H.run(g, 0.5)
        t.ok(dmg(g, "blood_in_the_water") > 0)
        t.near(dmg(g, "blood_in_the_water"), 50 - a.hp, 1e-6)
    end,

    ["poison ticks credit poison"] = function(t)
        local g = run()
        local a = fish(g, 300, 300, 50)
        a.venom, a.venomDps = 2, 3
        H.run(g, 1.0)
        t.near(dmg(g, "poison"), 3, 0.05)
    end,

    ["an item's source does not leak into the next tick's spit"] = function(t)
        local g = run()
        g.dmgSrc = "stale"
        local a = fish(g, 300, 300, 50)
        g.bullets[#g.bullets + 1] = { x = a.x + 10, y = a.y + 10, w = 8, h = 8, owner = "player", vx = 0, vy = 0,
            damage = 2 }
        g:update(DT, {})
        t.eq(dmg(g, "stale"), 0)
        t.ok(dmg(g, "spit") > 0)
    end,

    -- (W75, the owner 2026-12-08: the Tiger's cone is "your bite" on every
    -- card, so its line is JAWS, beside BITE, the dash bite; it was BURST.)
    ["the summary calls the Tiger's snap JAWS"] = function(t)
        local S = love.filesystem.load("source.lua")()
        assert(loadstring(S.read("main.lua"), "=main.lua"))()
        local ui = require("app").ui
        local _, line = ui.damageShares({ items = {}, run = { damage = { burst = 60, bite = 40 } } })
        t.eq(line, "JAWS 60%  /  BITE 40%")
    end,
}
