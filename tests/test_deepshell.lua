-- The Deepshell: dashing into enemy shots or fish stores charges; each turns
-- the next volley into one huge piercing shell.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function started(creature)
    local g = Game.new({ seed = 9 })
    g:setCreature(creature or "deepshell")
    g:keypressed("return")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.fireCooldown = math.huge                  -- no spitting unless a test asks
    return g
end

-- An enemy pellet sitting on the creature.
local function pelletOnPlayer(g)
    local p = g.player
    local b = { x = p.x + p.w / 2 - 6, y = p.y + p.h / 2 - 6, w = 12, h = 12, owner = "alien",
        kind = "pellet", vx = 0, vy = 0 }
    g.bullets[#g.bullets + 1] = b
    return b
end

local function dash(g)
    g:update(DT, { moveX = 0, moveY = -1, dash = true })
end

return {
    ["dashing through an enemy shot swallows it and stores a charge"] = function(t)
        local g = started()
        local b = pelletOnPlayer(g)
        dash(g)
        t.eq(g.shellCharges, 1, "one charge stored")
        for _, x in ipairs(g.bullets) do t.ok(x ~= b, "the shot is gone") end
        t.eq(H.life(g), g.stats.hpMax + g.stats.chitinMax, "and it did not hurt")
    end,

    ["charges stop at three"] = function(t)
        local g = started()
        for _ = 1, 5 do
            pelletOnPlayer(g)
            dash(g)
            H.run(g, g.stats.dashCooldown + 0.3)           -- let the dash regrow
        end
        t.eq(g.shellCharges, Game.SHELL_MAX)
    end,

    ["a dash bite stores a charge too"] = function(t)
        local g = started()
        local p = g.player
        local a = { type = "drone", hp = 1, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = p.x + p.w / 2, cy = p.y - 30, form = 1 }
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g.aliens[1] = a
        dash(g)
        H.run(g, 0.1, { moveY = -1 })
        t.ok(a.dead, "bitten")
        t.eq(g.shellCharges, 1)
    end,

    -- The owner (2026-11-30): "a charge for dash-kills in addition to dashing
    -- through the projectiles"; their pick: every fish the dash touches.
    -- (W65: a bite kills any fish but a champion; one only wounded, a
    -- champion, stores one too.)
    ["a dash bite stores a charge, killed or only wounded, one a fish a dash"] = function(t)
        local g = started()
        local p = g.player
        local function fish(dx)
            local a = { type = "drone", hp = 1000, maxHp = 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = p.x + p.w / 2 + dx, cy = p.y - 30, form = 1 }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[#g.aliens + 1] = a
            return a
        end
        local a, b = fish(-12), fish(12)
        a.champion = "tyrant"
        dash(g)
        H.run(g, 0.1, { moveY = -1 })
        t.ok(not a.dead and a.hp < 1000, "the champion wounded")
        t.ok(b.dead, "the fish eaten")
        t.eq(g.shellCharges, 2, "a charge each, once")
    end,

    ["a stored charge turns the next volley into one shell"] = function(t)
        local g = started()
        g.shellCharges = 2
        g.fireCooldown = 0
        g:update(DT, {})
        local shells = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" then
                t.ok(b.shell, "the volley is a shell")
                t.near(b.damage, g.stats.damage * Game.SHELL_DAMAGE, 1e-9, "six times as hard")
                t.eq(b.pierce, math.huge, "piercing everything")
                shells = shells + 1
            end
        end
        t.eq(shells, 1, "one shell, not a volley")
        t.eq(g.shellCharges, 1, "and it spends one charge")
    end,

    -- (The owner's pick, 2026-12-02: a borrowed shell hits 3 fish at most.)
    ["a borrowed shell (Pearl Gullet on another creature) hits three fish, then is spent"] = function(t)
        local g = started("spitfin")
        g.shellCharges = 1
        g.fireCooldown = 0
        g:update(DT, {})
        local shell
        for _, b in ipairs(g.bullets) do if b.owner == "player" and b.shell then shell = b end end
        t.ok(shell, "a shell")
        t.eq(shell.pierce, Game.SHELL_BORROWED_HITS - 1, "through two, spent on the third")
        -- a column of five tough fish straight above it
        local cx = shell.x + shell.w / 2
        local fish = {}
        for k = 1, 5 do
            local a = { type = "drone", hp = 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = cx, cy = shell.y - 40 * k, form = 1 }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[#g.aliens + 1] = a
            fish[k] = a
        end
        for _ = 1, 60 do g:update(DT, {}) end
        local hit = 0
        for _, a in ipairs(fish) do if a.hp < 1000 then hit = hit + 1 end end
        t.eq(hit, 3, "three fish hit")
    end,

    ["with no charge it spits as usual"] = function(t)
        local g = started()
        g.fireCooldown = 0
        g:update(DT, {})
        local n = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" then n = n + 1; t.ok(not b.shell) end
        end
        t.ok(n >= 1)
    end,

    ["a shell tears through a whole column of fish"] = function(t)
        local g = started()
        local col = {}
        for i = 1, 4 do
            local a = { type = "plated", hp = 3, w = 39, h = 33, state = "cruise", vx = 0, vy = 0,
                cx = 300, cy = 100 + i * 50, form = 1 }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[#g.aliens + 1] = a
            col[i] = a
        end
        g.bullets = { { x = 288, y = 380, w = 24, h = 36, owner = "player", look = "shell", shell = true,
            vx = 0, vy = -700, damage = 6, pierce = math.huge, hits = {} } }
        H.run(g, 0.6)
        for i = 1, 4 do t.ok(col[i].dead, "fish " .. i .. " is dead") end
    end,

    ["other creatures do not swallow shots"] = function(t)
        local g = started("spitfin")
        local b = pelletOnPlayer(g)
        dash(g)
        local still = false
        for _, x in ipairs(g.bullets) do if x == b then still = true end end
        t.ok(still, "the shot passes through a dashing spitfin")
        t.eq(g.shellCharges or 0, 0)
    end,
}
