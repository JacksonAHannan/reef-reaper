local Game = require("game")
local RNG = require("rng")
local Stats = require("stats")

local DT = 1 / 120

local function started(seed)
    local g = Game.new({ seed = seed or 1 })
    g:keypressed("return")
    return g
end

local function hasEvent(g, kind)
    for _, e in ipairs(g.events) do
        if e.kind == kind then return true end
    end
    return false
end

local function playerBullets(g)
    local n = 0
    for _, b in ipairs(g.bullets) do
        if b.owner == "player" then n = n + 1 end
    end
    return n
end

-- Play a seeded run with scripted input and return a compact trace.
local function replay(seed, seconds)
    local g = started(seed)
    local trace, sawAlienShot = {}, false
    local ticks = math.floor(seconds / DT)
    for tick = 1, ticks do
        local phase = math.floor(tick / 90) % 3
        g:update(DT, { move = phase - 1, fire = true })
        for _, e in ipairs(g.events) do
            trace[#trace + 1] = string.format("%d:%s:%.3f:%.3f", tick, e.kind, e.x, e.y)
        end
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then sawAlienShot = true end
        end
    end
    trace[#trace + 1] = string.format("end:%s:%d:%d:%d:%d",
        g.mode, g.score, g.lives, g.wave, #g.aliens)
    return table.concat(trace, "\n"), sawAlienShot
end

local VALID_MODES = { title = true, playing = true, waveclear = true, paused = true, gameover = true }

return {
    ["new session shows the title over a full drone fleet"] = function(t)
        local g = Game.new({ seed = 1 })
        t.eq(g.mode, "title")
        t.eq(#g.aliens, 50)
        for _, a in ipairs(g.aliens) do
            t.eq(a.type, "drone")
            t.eq(a.hp, 1)
        end
    end,

    ["starting a run uses base stats"] = function(t)
        local g = started(1)
        t.eq(g.mode, "playing")
        t.eq(g.score, 0)
        t.eq(g.wave, 1)
        t.eq(g.lives, Stats.BASE.maxLives)
        for k, v in pairs(Stats.BASE) do t.eq(g.stats[k], v, k) end
    end,

    ["held fire respects the cooldown and carries damage"] = function(t)
        local g = started(1)
        g:update(DT, { fire = true })
        t.eq(playerBullets(g), 1, "first shot")
        local b = g.bullets[1]
        t.eq(b.vy, -Stats.BASE.bulletSpeed)
        t.eq(b.damage, Stats.BASE.damage)
        for _ = 2, 20 do g:update(DT, { fire = true }) end
        t.eq(playerBullets(g), 1, "still cooling down at ~0.17s")
        for _ = 21, 40 do g:update(DT, { fire = true }) end
        t.eq(playerBullets(g), 2, "second shot after 0.26s")
    end,

    ["an alien with 2 HP survives one hit"] = function(t)
        local g = started(1)
        local a = g.aliens[1]
        a.hp = 2
        local function shootAt(alien)
            g.bullets = { { x = alien.x + 2, y = alien.y + 2, w = 4, h = 14,
                owner = "player", vy = 0, damage = 1 } }
        end

        shootAt(a)
        g:update(DT, {})
        t.eq(#g.aliens, 50, "alien survived")
        t.eq(a.hp, 1)
        t.ok(hasEvent(g, "hit"), "hit event")
        t.ok(not hasEvent(g, "kill"), "no kill yet")
        t.eq(#g.bullets, 0, "bullet consumed")

        shootAt(a)
        g:update(DT, {})
        t.eq(#g.aliens, 49, "alien destroyed")
        t.ok(hasEvent(g, "kill"), "kill event")
        t.eq(g.score, 50, "row 0 is worth 50")
    end,

    ["clearing the fleet leads to the next wave"] = function(t)
        local g = started(1)
        g.aliens = {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        t.ok(hasEvent(g, "wave"), "wave event")
        for _ = 1, math.ceil(1.6 / DT) do g:update(DT, {}) end
        t.eq(g.mode, "playing")
        t.eq(g.wave, 2)
        t.eq(#g.aliens, 50)
    end,

    ["the same seed and inputs replay identically"] = function(t)
        local a, sawShot = replay(42, 30)
        local b = replay(42, 30)
        t.ok(sawShot, "the replay never exercised enemy fire")
        t.eq(a, b)
    end,

    ["run seeds are drawn from the session seed"] = function(t)
        local g1, g2 = Game.new({ seed = 5 }), Game.new({ seed = 5 })
        g1:start(); g2:start()
        local first = g1.runSeed
        t.eq(g2.runSeed, first)
        g1:start(); g2:start()
        t.eq(g2.runSeed, g1.runSeed)
        t.ok(g1.runSeed ~= first, "consecutive runs should get new seeds")
        g1:start(777)
        t.eq(g1.runSeed, 777, "explicit seed wins")
    end,

    ["random play keeps the state valid"] = function(t)
        for _, seed in ipairs({ 11, 22, 33 }) do
            local g = started(seed)
            local pilot = RNG.new(seed * 7)
            local input = { move = 0, fire = false }
            for tick = 1, math.floor(90 / DT) do
                if tick % 30 == 0 then
                    input = { move = pilot:random(-1, 1), fire = pilot:random() < 0.7 }
                end
                if tick % 997 == 0 then g:keypressed("p") end      -- pause...
                if tick % 997 == 60 then g:keypressed("p") end     -- ...and resume
                if g.mode == "gameover" then g:keypressed("r") end

                g:update(DT, input)

                t.ok(VALID_MODES[g.mode], "bad mode " .. tostring(g.mode))
                t.ok(g.lives >= 0 and g.lives <= g.stats.maxLives, "lives " .. g.lives)
                local p = g.player
                t.ok(p.x >= 48 - 1e-9 and p.x + p.w <= Game.WIDTH - 48 + 1e-9, "player off arena")
                for _, a in ipairs(g.aliens) do
                    t.ok(a.hp >= 1, "dead alien left in the fleet")
                end
            end
        end
    end,
}
