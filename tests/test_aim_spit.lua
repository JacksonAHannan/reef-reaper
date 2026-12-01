-- The spit aims itself (the user, 2026-11-30: "Change it so that the spit
-- auto-aims for the nearest enemy instead of having to control it, but make
-- the rate of fire start slower. On a controller, it is impossible to fire
-- and dash at the same time"): every volley flies at the nearest fish in the
-- water, or open boss part, and straight up when there is none; the maws sit
-- across the aim and the fan spreads round it; shells, the shot types and
-- the Moray's Jaw follow it. (input.aimX, aimY override the aim, here only,
-- to test the shapes along a known direction.)
local Game = require("game")
local Items = require("items")
local Stats = require("stats")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function run(items, creature)
    local g = Game.new({ seed = 7 })
    g.unlocked = nil
    g:setCreature(creature or "spitfin")
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
end

local function globs(g)
    local out = {}
    for _, b in ipairs(g.bullets) do if b.owner == "player" then out[#out + 1] = b end end
    return out
end

local function fish(g, cx, cy, hp, state)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = state or "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

local function heading(b) return math.atan2(b.vy, b.vx) end

return {
    ["the spit aims itself at the nearest fish"] = function(t)
        local g = run()
        local x, y = center(g)
        local near = fish(g, x + 160, y - 40)
        fish(g, x, y - 320)                                      -- farther, straight up
        g.fireCooldown = 0
        g:update(DT, {})
        local b = globs(g)[1]
        t.ok(b, "a glob")
        t.near(heading(b), math.atan2(near.cy - y, near.cx - x), 0.02, "at the nearer fish")
    end,

    ["it turns to whichever fish is nearest now"] = function(t)
        local g = run()
        local x, y = center(g)
        local a = fish(g, x + 160, y - 40)
        local b = fish(g, x - 300, y - 200)
        g.fireCooldown = 0
        g:update(DT, {})
        a.cx, a.cy = x + 600, y - 400                            -- the near one swims off
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g.bullets, g.fireCooldown = {}, 0
        g:update(DT, {})
        t.near(heading(globs(g)[1]), math.atan2(b.cy - y, b.cx - x), 0.03, "now at the other")
    end,

    ["with nothing in the water it spits straight up"] = function(t)
        local g = run()
        local x, y = center(g)
        fish(g, x + 60, y - 60, 50, "queued").launchAt = math.huge   -- not swum in yet
        fish(g, x + 40, -40, 50)                                 -- out of the water, above it
        g.fireCooldown = 0
        g:update(DT, {})
        local b = globs(g)[1]
        t.ok(b and math.abs(b.vx) < 1e-6 and b.vy < 0, "straight up")
    end,

    ["it aims at a boss's open part"] = function(t)
        local g = H.startAtWave(4)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})                                         -- the wave ends
        g.waveTimer = 0
        g:update(DT, {})                                         -- the boss arrives
        g.player.invulnerable = 999
        t.ok(g.boss, "a boss")
        g.boss.entering, g.boss.cy = 0, g.boss.targetY
        g.aliens, g.bullets = {}, {}
        local x, y = center(g)
        local best, bx, by = math.huge
        for _, part in ipairs(g.boss.list) do
            if not part.dead and not Boss.shielded(g.boss, part) then
                local px, py, w, h = Boss.box(g.boss, part)
                local d = (px + w / 2 - x) ^ 2 + (py + h / 2 - y) ^ 2
                if d < best then best, bx, by = d, px + w / 2, py + h / 2 end
            end
        end
        t.ok(bx, "an open part")
        local ax, ay = Game.autoAim(g)
        t.near(math.atan2(ay, ax), math.atan2(by - y, bx - x), 1e-6, "at the nearest open part")
    end,

    ["it fires at the spit's own rate, slower than it was"] = function(t)
        t.ok(Stats.BASE.fireCooldown > 0.26, "slower than the old 0.26 s")
        local g = run()
        local x, y = center(g)
        fish(g, x + 200, y - 100, 1e9)
        g.fireCooldown = 0
        local n = 0                                              -- volleys fired (globs leave the screen)
        for _ = 1, math.floor(2.0 / DT) do
            g:update(DT, {})
            for _, e in ipairs(g.events) do if e.kind == "shoot" and e.owner == "player" then n = n + 1 end end
        end
        local want = 2.0 / g.stats.fireCooldown
        t.ok(math.abs(n - want) <= 1.5, "about one every " .. g.stats.fireCooldown .. " s: " .. n)
    end,

    ["the maws sit across the aim, and the fan spreads round it"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "twin_cannons", "spread" })
        g.aliens, g.bullets = {}, {}
        g.fireCooldown = 0
        g:update(DT, { aimX = 1, aimY = 0 })
        local ys, angles = {}, {}
        for _, b in ipairs(globs(g)) do
            if math.abs(b.vy) < 1e-6 then ys[#ys + 1] = b.y end
            angles[#angles + 1] = heading(b)
        end
        t.eq(#ys, 2, "two maws firing right")
        t.ok(math.abs(ys[1] - ys[2]) > 5, "one above the other")
        local spread = 0
        for _, a in ipairs(angles) do spread = math.max(spread, math.abs(a)) end
        t.ok(spread > 0.1 and spread < 1, "the fan fans round the right")
        end)
    end,

    ["a shell flies at the nearest fish"] = function(t)
        local g = run(nil, "deepshell")
        local x, y = center(g)
        fish(g, x - 200, y)
        g.shellCharges = 1
        g.fireCooldown = 0
        g:update(DT, {})
        local shell
        for _, b in ipairs(g.bullets) do if b.shell then shell = b end end
        t.ok(shell and shell.vx < 0 and math.abs(shell.vy) < 1e-6, "left, at it")
    end,

    ["the Moray's Jaw strikes toward the nearest fish"] = function(t)
        local g = run(nil, "moray")
        local x, y = center(g)
        fish(g, x + 300, y)
        g.bombCharges = 1
        g:update(DT, {})
        g:update(DT, { bomb = true })
        t.ok(g.jaw, "launched")
        local x0 = g.jaw.x
        g:update(DT, {})
        t.ok(g.jaw and g.jaw.x > x0, "toward it")
    end,

    ["Acid Jet pours at the nearest fish"] = function(t)
        local g = run({ "acid_jet" })
        g.aliens, g.bullets = {}, {}
        local x, y = center(g)
        local right, above = fish(g, x + 200, y), fish(g, x, y - 350)
        g.fireCooldown = 0
        H.run(g, Items.JET_TIME[1], {})
        t.ok(right.hp < 50, "the fish it points at burns")
        t.eq(above.hp, 50, "the one it doesn't, doesn't")
    end,

    ["Tongue Lash sweeps round the aim"] = function(t)
        local g = run({ "tongue_lash" })
        g.aliens, g.bullets = {}, {}
        g.fireCooldown = 0
        g:update(DT, { aimX = 0, aimY = 1 })                     -- aimed down
        t.ok(g.shots.tongue and math.abs(g.shots.tongue.base - math.pi) < 1e-6, "its arc centres on the aim")
    end,
}
