-- The Glass Medusa's opening (the owner's picks, 2026-12-02): a fish's first
-- sting bites at once, one second of its poison; her aim passes over the
-- fish her poison has already doomed.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function medusa()
    local g = H.started(1, "glass_medusa")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.slots = {}
    return g
end
local function fish(g, x, y, hp)
    local a = { type = "drone", hp = hp, maxHp = hp, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["a fish's first sting bites at once: one second of its poison; the next does not"] = function(t)
        local g = medusa()
        local a = fish(g, 400, 200, 100)
        Game.stingFish(g, a)
        local bite = a.venomDps * g.stats.venomRate * Game.STING_BITE
        t.ok(bite > 0, "a bite")
        t.near(a.hp, 100 - bite, 1e-9, "one second of its poison, at once")
        local hp = a.hp
        Game.stingFish(g, a)
        t.near(a.hp, hp, 1e-9, "the second sting adds a stack, no bite")
    end,

    ["a wave-1 fish dies on the sting that lands on it"] = function(t)
        local g = medusa()
        local p = g.player
        local a = fish(g, p.x + p.w / 2, p.y - 200, 2)                 -- (a wave-1 drone: 2 HP)
        local died = false
        for _ = 1, math.floor(1.0 / DT) do
            g:update(DT, {})
            if a.dead or not H.contains(g.aliens, a) then died = true; break end
            if a.venom then                                           -- stung: it must be dead within the frame
                g:update(DT, {})
                died = a.dead or not H.contains(g.aliens, a)
                break
            end
        end
        t.ok(died, "it died on the sting")
    end,

    ["her aim passes over a fish her poison has doomed, while another is in the water"] = function(t)
        local g = medusa()
        local p = g.player
        local cx, cy = p.x + p.w / 2, p.y + p.h / 2
        local near = fish(g, cx, cy - 150, 5)
        local far = fish(g, cx + 300, cy - 300, 5)
        near.venom, near.venomStacks, near.venomDps = 4, 3, 1          -- (12 to come: doomed)
        t.ok(Game.doomed(g, near), "the near one is doomed")
        local ax, ay = Game.autoAim(g)
        local dx, dy = far.cx - cx, far.cy - cy
        local d = math.sqrt(dx * dx + dy * dy)
        t.near(ax, dx / d, 1e-6, "aimed at the far one")
        t.near(ay, dy / d, 1e-6)
        g.aliens = { near }
        ax, ay = Game.autoAim(g)
        t.near(ax, 0, 1e-6, "with only the doomed one left, at it")
        t.near(ay, -1, 1e-6)
        -- Another creature still aims at the nearest.
        local s = H.started(1, "spitfin")
        s.aliens = { near, far }
        local sx, sy = s.player.x + s.player.w / 2, s.player.y + s.player.h / 2
        near.cx, near.cy, far.cx, far.cy = sx, sy - 150, sx + 300, sy - 300
        ax, ay = Game.autoAim(s)
        t.near(ax, 0, 1e-6, "the Spitfin: the nearest")
    end,
}
