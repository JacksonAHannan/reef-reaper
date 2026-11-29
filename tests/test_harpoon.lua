-- The Harpoon Eel's harpoon (the balance pass, 2026-11-29): every dash ends
-- by throwing it straight on along the dash. It pierces fish, so the Eel
-- has reach; no other creature throws one.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function started(creature)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "harpoon_eel")
    g:keypressed("return")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
end

local function harpoons(g)
    local out = {}
    for _, b in ipairs(g.bullets) do
        if b.harpoon then out[#out + 1] = b end
    end
    return out
end

-- A column of big fish straight above the creature, well past its burst.
local function column(g, n, gap, from)
    local p = g.player
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    local out = {}
    for k = 1, n do
        local a = { type = "drone", hp = 100, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = x, cy = y - from - (k - 1) * gap, form = 1 }
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g.aliens[#g.aliens + 1] = a
        out[k] = a
    end
    return out
end

return {
    ["each dash ends by throwing the harpoon the way the dash was aimed"] = function(t)
        local g = started()
        g:update(DT, { moveX = 1, dash = true })
        t.eq(#harpoons(g), 0, "not while the dash runs")
        H.run(g, 0.25, {})
        local list = harpoons(g)
        t.eq(#list, 1, "one harpoon as it ends")
        t.ok(list[1].vx > 0 and math.abs(list[1].vy) < 1e-9, "straight on to the right")
        t.near(math.sqrt(list[1].vx ^ 2 + list[1].vy ^ 2), Game.HARPOON.SPEED, 1e-6)
    end,

    ["it hits for HARPOON.DAMAGE and runs on through PIERCE more fish"] = function(t)
        local g = started()
        -- The dash runs up dashDistance; the fish start well beyond its end
        -- and its burst.
        local fish = column(g, Game.HARPOON.PIERCE + 2, 40, g.stats.dashDistance + 160)
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 1.0, {})
        local d = g.stats.damage * Game.HARPOON.DAMAGE
        for k = 1, Game.HARPOON.PIERCE + 1 do
            t.near(100 - fish[k].hp, d, 1e-6, "fish " .. k .. " is hit")
        end
        t.eq(fish[Game.HARPOON.PIERCE + 2].hp, 100, "the next is not")
    end,

    ["a cut-short dash still throws, and other creatures throw none"] = function(t)
        local g = started()
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.06, {})
        g:update(DT, { moveX = 1, dash = true })        -- cut in with the second charge
        t.eq(#harpoons(g), 1, "the cut dash threw its harpoon")
        t.ok(harpoons(g)[1].vy < 0, "the way that dash was aimed")
        local s = started("spitfin")
        H.give(s, "burst_bladder")                      -- a burst, but no harpoon
        s.fireCooldown = math.huge
        s:update(DT, { moveY = -1, dash = true })
        H.run(s, 0.4, {})
        t.eq(#harpoons(s), 0)
    end,
}
