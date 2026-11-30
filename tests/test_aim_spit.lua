-- The aimed spit (the user, 2026-11-30: "Lets change the game so that you
-- have to aim your spit to fire it"): it fires only while aimed
-- (input.fire), along the aim; the maws sit across it and the fan spreads
-- round it; shells, the shot types and the Moray's Jaw follow it; a pad's
-- stick gets a gentle assist. (input.fire == nil is the old auto-fire
-- straight up, for the other tests and headless tools.)
local Game = require("game")
local Items = require("items")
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

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

return {
    ["no aim, no spit"] = function(t)
        local g = run()
        g.fireCooldown = 0
        H.run(g, 0.5, { fire = false, aimX = 0, aimY = -1 })
        t.eq(#globs(g), 0)
    end,

    ["the spit flies where it is aimed"] = function(t)
        local g = run()
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = 1, aimY = 0 })
        local b = globs(g)[1]
        t.ok(b, "a glob")
        t.ok(b.vx > 0 and math.abs(b.vy) < 1e-6, "flying right")
        local d = run()
        d.fireCooldown = 0
        d:update(DT, { fire = true, aimX = -3, aimY = 4 })            -- any length: it is normalised
        local c = globs(d)[1]
        t.near(c.vx / math.sqrt(c.vx ^ 2 + c.vy ^ 2), -0.6, 1e-6, "down-left")
    end,

    ["it fires at the spit's own rate while held"] = function(t)
        local g = run()
        g.fireCooldown = 0
        local n = 0                                   -- volleys fired (globs leave the screen)
        for _ = 1, math.floor(1.0 / DT) do
            g:update(DT, { fire = true, aimX = 1, aimY = 0 })
            for _, e in ipairs(g.events) do if e.kind == "shoot" and e.owner == "player" then n = n + 1 end end
        end
        t.ok(n >= 3 and n <= 5, "about one every " .. g.stats.fireCooldown .. " s: " .. n)
    end,

    ["the maws sit across the aim, and the fan spreads round it"] = function(t)
        local g = run({ "twin_cannons", "spread" })
        g.aliens, g.bullets = {}, {}
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = 1, aimY = 0 })
        local ys, angles = {}, {}
        for _, b in ipairs(globs(g)) do
            if math.abs(b.vy) < 1e-6 then ys[#ys + 1] = b.y end
            angles[#angles + 1] = math.atan2(b.vy, b.vx)
        end
        t.eq(#ys, 2, "two maws firing right")
        t.ok(math.abs(ys[1] - ys[2]) > 5, "one above the other")
        local spread = 0
        for _, a in ipairs(angles) do spread = math.max(spread, math.abs(a)) end
        t.ok(spread > 0.1 and spread < 1, "the fan fans round the right")
    end,

    ["a shell flies along the aim"] = function(t)
        local g = run(nil, "deepshell")
        g.shellCharges = 1
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = -1, aimY = 0 })
        local shell
        for _, b in ipairs(g.bullets) do if b.shell then shell = b end end
        t.ok(shell and shell.vx < 0 and math.abs(shell.vy) < 1e-6, "left")
    end,

    ["the Moray's Jaw strikes where you aim, even when not spitting"] = function(t)
        local g = run(nil, "moray")
        g.bombCharges = 1
        g:update(DT, { fire = false, aimX = 1, aimY = 0 })            -- aimed right, not spitting
        g:update(DT, { fire = false, aimX = 1, aimY = 0, bomb = true })
        t.ok(g.jaw, "launched")
        local x0 = g.jaw.x
        g:update(DT, { fire = false, aimX = 1, aimY = 0 })
        t.ok(g.jaw and g.jaw.x > x0, "flying right")
    end,

    ["Acid Jet pours along the aim"] = function(t)
        local g = run({ "acid_jet" })
        g.aliens, g.bullets = {}, {}
        local x, y = center(g)
        local right, above = fish(g, x + 200, y, 50), fish(g, x, y - 250, 50)
        g.fireCooldown = 0
        H.run(g, Items.JET_TIME[1], { fire = true, aimX = 1, aimY = 0 })
        t.ok(right.hp < 50, "the fish it points at burns")
        t.eq(above.hp, 50, "the one it doesn't, doesn't")
    end,

    ["Tongue Lash sweeps round the aim"] = function(t)
        local g = run({ "tongue_lash" })
        g.aliens, g.bullets = {}, {}
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = 0, aimY = 1 })              -- aimed down
        t.ok(g.shots.tongue and math.abs(g.shots.tongue.base - math.pi) < 1e-6, "its arc centres on the aim")
    end,

    ["a pad's aim bends gently toward a fish near it"] = function(t)
        local g = run()
        local x, y = center(g)
        local a = fish(g, x + 300, y - 30, 50)                       -- about 6 degrees off straight right
        g.fireCooldown = 0
        g:update(DT, { fire = true, aimX = 1, aimY = 0, aimAssist = true })
        local b = globs(g)[1]
        local want = math.atan2(a.cy - y, a.cx - x)
        t.near(math.atan2(b.vy, b.vx), want, 0.02, "bent onto the fish")
        local m = run()
        fish(m, x + 300, y - 30, 50)
        m.fireCooldown = 0
        m:update(DT, { fire = true, aimX = 1, aimY = 0 })              -- the mouse: exact
        local c = globs(m)[1]
        t.near(math.atan2(c.vy, c.vx), 0, 1e-6, "the mouse aims exactly")
        local far = run()
        local fx, fy = center(far)
        fish(far, fx + 300, fy - 200, 50)                             -- 34 degrees off: too far to bend
        far.fireCooldown = 0
        far:update(DT, { fire = true, aimX = 1, aimY = 0, aimAssist = true })
        local d = globs(far)[1]
        t.near(math.atan2(d.vy, d.vx), 0, 1e-6, "no bend beyond its cone")
    end,
}
