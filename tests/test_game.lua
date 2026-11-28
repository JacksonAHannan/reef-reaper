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

local function count(g, owner)
    local n = 0
    for _, b in ipairs(g.bullets) do
        if b.owner == owner then n = n + 1 end
    end
    return n
end

-- Stop the fleet from stepping or shooting so a test controls every threat.
local function freezeFleet(g)
    g.stepTimer = math.huge
    g.alienFireTimer = math.huge
end

-- Drop an enemy shot right on the ship.
local function shootPlayer(g)
    local p = g.player
    g.bullets[#g.bullets + 1] = { x = p.x, y = p.y, w = 9, h = 9, owner = "alien", vy = 0 }
end

local function centerOf(r) return r.x + r.w / 2, r.y + r.h / 2 end

-- Play a seeded run with scripted input and return a compact trace.
local function replay(seed, seconds)
    local g = started(seed)
    local trace, sawAlienShot = {}, false
    for tick = 1, math.floor(seconds / DT) do
        local phase = math.floor(tick / 90) % 3
        g:update(DT, { moveX = phase - 1, moveY = (tick % 240 < 120) and -1 or 1,
            dash = tick % 400 == 0, bomb = tick % 700 == 0 })
        for _, e in ipairs(g.events) do
            trace[#trace + 1] = string.format("%d:%s:%.3f:%.3f", tick, e.kind, e.x, e.y)
        end
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then sawAlienShot = true end
        end
    end
    trace[#trace + 1] = string.format("end:%s:%d:%d:%d:%d:%.4f",
        g.mode, g.score, g.shields, g.wave, #g.aliens, g.bombCharge)
    return table.concat(trace, "\n"), sawAlienShot
end

local VALID_MODES = { title = true, playing = true, waveclear = true, paused = true,
    gameover = true, rescue = true }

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

    ["starting a run uses base stats and one shield"] = function(t)
        local g = started(1)
        t.eq(g.mode, "playing")
        t.eq(g.score, 0)
        t.eq(g.wave, 1)
        t.eq(g.shields, Stats.BASE.shieldMax)
        t.eq(g.bombCharge, 0)
        for k, v in pairs(Stats.BASE) do t.eq(g.stats[k], v, k) end
    end,

    ["guns fire on their own at the base rate"] = function(t)
        local g = started(1)
        g:update(DT, {})
        t.eq(count(g, "player"), 1, "first shot with no input")
        local b = g.bullets[1]
        t.eq(b.vy, -Stats.BASE.bulletSpeed)
        t.eq(b.damage, Stats.BASE.damage)
        for _ = 2, 20 do g:update(DT, {}) end
        t.eq(count(g, "player"), 1, "still cooling down at ~0.17s")
        for _ = 21, 40 do g:update(DT, {}) end
        t.eq(count(g, "player"), 2, "second shot after 0.26s")
    end,

    ["the ship flies in 2D but stays in its zone"] = function(t)
        local g = started(1)
        freezeFleet(g)
        local p = g.player
        local y0 = p.y
        for _ = 1, 30 do g:update(DT, { moveY = -1 }) end
        t.ok(p.y < y0, "moved up")
        for _ = 1, 600 do g:update(DT, { moveX = -1, moveY = -1 }) end
        t.near(p.x, Game.ARENA_LEFT, 1e-9, "left wall")
        t.near(p.y, Game.ZONE_TOP, 1e-9, "zone top")
        for _ = 1, 600 do g:update(DT, { moveX = 1, moveY = 1 }) end
        t.near(p.x + p.w, Game.ARENA_RIGHT, 1e-9, "right wall")
        t.near(p.y + p.h, Game.ZONE_BOTTOM, 1e-9, "zone bottom")
    end,

    ["diagonal movement is no faster than straight"] = function(t)
        local g1, g2 = started(1), started(1)
        freezeFleet(g1); freezeFleet(g2)
        local x1, y1 = g1.player.x, g1.player.y
        local x2, y2 = g2.player.x, g2.player.y
        for _ = 1, 12 do
            g1:update(DT, { moveX = 1 })
            g2:update(DT, { moveX = 1, moveY = -1 })
        end
        local straight = math.abs(g1.player.x - x1)
        local dx, dy = g2.player.x - x2, g2.player.y - y2
        t.near(math.sqrt(dx * dx + dy * dy), straight, 1e-6)
    end,

    ["an alien with 2 HP survives one hit"] = function(t)
        local g = started(1)
        g.fireCooldown = math.huge   -- keep auto-fire out of this test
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

    ["a hit breaks a shield, then the ship is briefly safe"] = function(t)
        local g = started(1)
        freezeFleet(g)
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing")
        t.eq(g.shields, 0)
        t.ok(hasEvent(g, "shieldbreak"), "shieldbreak event")
        t.ok(g.player.invulnerable > 1, "invulnerable after the break")
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing", "invulnerable ship ignores the second shot")
    end,

    ["a hit with no shield and no bomb ends the run"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.shields = 0
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "gameover")
        t.ok(hasEvent(g, "gameover"), "gameover event")
    end,

    ["a charged bomb pressed in the rescue window saves the run"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.shields, g.bombCharge = 0, 1
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        t.ok(hasEvent(g, "rescue"), "rescue event")
        for _ = 1, 10 do g:update(DT, {}) end        -- ~0.08s of hesitation
        t.eq(g.mode, "rescue", "window still open")
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing")
        t.ok(hasEvent(g, "bomb"), "bomb event")
        t.eq(g.bombCharge, 0)
        t.eq(count(g, "alien"), 0, "enemy shots cleared")
        t.ok(g.player.invulnerable >= 0.9, "safe after the rescue")
    end,

    ["missing the rescue window ends the run"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.shields, g.bombCharge = 0, 1
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        for _ = 1, math.ceil(Game.RESCUE_WINDOW / DT) + 1 do g:update(DT, {}) end
        t.eq(g.mode, "gameover")
    end,

    ["the world holds still during the rescue window"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.shields, g.bombCharge = 0, 1
        g.bullets = { { x = 100, y = 100, w = 9, h = 18, owner = "player", vy = -640, damage = 1 } }
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        local by = g.bullets[1].y
        for _ = 1, 20 do g:update(DT, { moveX = 1 }) end
        t.eq(g.bullets[1].y, by, "shots in flight do not move")
    end,

    ["the bomb clears shots and kills only what is in range"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.fireCooldown = math.huge
        g.bombCharge = 1
        local p = g.player
        local px, py = centerOf(p)
        local near, far = g.aliens[1], g.aliens[2]
        near.x, near.y = px - near.w / 2, py - 200      -- 200px away: inside 260
        far.x, far.y = px + 300, py - 300               -- ~424px away: outside
        g.bullets = { { x = 500, y = 200, w = 9, h = 9, owner = "alien", vy = 0 } }
        local before = #g.aliens
        g:update(DT, { bomb = true })
        t.ok(hasEvent(g, "bomb"), "bomb event")
        t.eq(count(g, "alien"), 0, "enemy shots cleared")
        t.eq(#g.aliens, before - 1, "exactly the nearby alien died")
        local farAlive = false
        for _, a in ipairs(g.aliens) do if a == far then farAlive = true end end
        t.ok(farAlive, "far alien untouched")
        t.eq(g.bombCharge, 0)
    end,

    ["an uncharged bomb does nothing"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.bombCharge = 0.5
        g:update(DT, { bomb = true })
        t.ok(not hasEvent(g, "bomb"), "no bomb")
        t.eq(g.bombCharge, 0.5)
    end,

    ["kills charge the bomb"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.fireCooldown = math.huge
        local needed = Stats.BASE.bombKills
        local readyEvents = 0
        for i = 1, needed do
            local a = g.aliens[1]
            g.bullets = { { x = a.x + 2, y = a.y + 2, w = 4, h = 4, owner = "player", vy = 0, damage = 1 } }
            g:update(DT, {})
            if hasEvent(g, "bombready") then readyEvents = readyEvents + 1 end
            if i < needed then t.ok(g.bombCharge < 1, "charged too early at kill " .. i) end
        end
        t.near(g.bombCharge, 1, 1e-9)
        t.eq(readyEvents, 1, "one bombready event")
    end,

    ["a dash covers its distance, then waits for the cooldown"] = function(t)
        local g = started(1)
        freezeFleet(g)
        local p = g.player
        local x0 = p.x
        g:update(DT, { moveX = -1, dash = true })
        t.ok(hasEvent(g, "dash"), "dash event")
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do g:update(DT, {}) end
        local travelled = x0 - p.x
        t.near(travelled, Stats.BASE.dashDistance, 1, "dash distance")
        g:update(DT, { moveX = -1, dash = true })
        t.ok(not hasEvent(g, "dash"), "second dash blocked by cooldown")
        for _ = 1, math.ceil(Stats.BASE.dashCooldown / DT) do g:update(DT, {}) end
        g:update(DT, { moveX = 1, dash = true })
        t.ok(hasEvent(g, "dash"), "dash ready again")
    end,

    ["a dashing ship cannot be hit"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g:update(DT, { moveX = 1, dash = true })
        shootPlayer(g)
        g:update(DT, {})
        t.eq(g.shields, 1, "shield intact")
        t.eq(g.mode, "playing")
    end,

    ["ramming an alien kills it and costs a shield"] = function(t)
        local g = started(1)
        freezeFleet(g)
        g.fireCooldown = math.huge
        local a = g.aliens[50]
        local p = g.player
        p.y = Game.ZONE_TOP + 10          -- above the invasion line
        a.x, a.y = p.x, p.y
        g:update(DT, {})
        t.eq(#g.aliens, 49, "alien destroyed")
        t.eq(g.shields, 0, "shield spent")
        t.ok(hasEvent(g, "kill") and hasEvent(g, "shieldbreak"), "kill + shieldbreak")
    end,

    ["shields carry over between waves"] = function(t)
        local g = started(1)
        g.shields = 0
        g.aliens = {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        for _ = 1, math.ceil(1.6 / DT) do g:update(DT, {}) end
        t.eq(g.mode, "playing")
        t.eq(g.wave, 2)
        t.eq(#g.aliens, 50)
        t.eq(g.shields, 0, "no free refill")
    end,

    ["space does not restart from game over"] = function(t)
        local g = started(1)
        g.mode = "gameover"
        g:keypressed("space")
        t.eq(g.mode, "gameover")
        g:keypressed("r")
        t.eq(g.mode, "playing")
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
            local input = {}
            local runs = 1
            for tick = 1, math.floor(90 / DT) do
                if tick % 30 == 0 then
                    input = { moveX = pilot:random(-1, 1), moveY = pilot:random(-1, 1) }
                end
                input.dash = pilot:random() < 0.01
                input.bomb = pilot:random() < 0.01
                if tick % 997 == 0 then g:keypressed("p") end      -- pause...
                if tick % 997 == 60 then g:keypressed("p") end     -- ...and resume
                if g.mode == "gameover" then g:keypressed("r"); runs = runs + 1 end

                g:update(DT, input)

                t.ok(VALID_MODES[g.mode], "bad mode " .. tostring(g.mode))
                t.ok(g.shields >= 0 and g.shields <= g.stats.shieldMax, "shields " .. g.shields)
                t.ok(g.bombCharge >= 0 and g.bombCharge <= 1, "bomb charge " .. g.bombCharge)
                local p = g.player
                t.ok(p.x >= Game.ARENA_LEFT - 1e-9 and p.x + p.w <= Game.ARENA_RIGHT + 1e-9, "player off arena")
                t.ok(p.y >= Game.ZONE_TOP - 1e-9 and p.y + p.h <= Game.ZONE_BOTTOM + 1e-9, "player out of zone")
                for _, a in ipairs(g.aliens) do
                    t.ok(a.hp >= 1, "dead alien left in the fleet")
                end
            end
            t.ok(runs >= 1)
        end
    end,
}
