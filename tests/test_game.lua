-- Core run rules: starting, firing, movement, health and chitin, rescue, bomb, dash.
local Game = require("game")
local Waves = require("waves")
local RNG = require("rng")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- Play a seeded run with scripted input and return a compact trace.
local function replay(seed, seconds)
    local g = H.started(seed)
    -- Kept alive (dev.lua's god mode) so the replay covers its whole span of
    -- combat; since fish grew sturdier (2026-11-29) these inputs swam it into
    -- the formation within 5 s, before any fish fired.
    g.devGod = true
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
    trace[#trace + 1] = string.format("end:%s:%d:%d:%d:%d:%.4f:%d",
        g.mode, g.score, math.floor(g.hp * 1000 + 0.5), g.wave, #g.aliens, g.bombCharge, g.meat)
    return table.concat(trace, "\n"), sawAlienShot
end

local VALID_MODES = { title = true, playing = true, waveclear = true, paused = true,
    gameover = true, rescue = true, draft = true, victory = true }
local VALID_STATES = { queued = true, warping = true, entering = true, formation = true,
    windup = true, diving = true, returning = true, cruise = true }

return {
    ["the title shows wave 1's formation in place"] = function(t)
        local g = Game.new({ seed = 1 })
        t.eq(g.mode, "title")
        t.eq(#g.aliens, 24)
        for _, a in ipairs(g.aliens) do
            t.eq(a.type, "drone")
            t.eq(a.state, "formation")
            t.eq(a.hp, Game.ENEMY_TYPES.drone.hp)
        end
    end,

    ["starting a run uses base stats, one chitin layer and no meat"] = function(t)
        local g = H.started(1)
        t.eq(g.mode, "playing")
        t.eq(g.score, 0)
        t.eq(g.wave, 1)
        t.eq(g.meat, 0)
        t.eq(g.level, 1); t.eq(g.levelsBanked, 0)
        t.eq(g.rerolls, Game.REROLLS_PER_RUN)
        t.eq(g.hp, Stats.BASE.hpMax); t.eq(g.chitin, Stats.BASE.chitinMax)
        t.eq(g.bombCharge, 0)
        -- (The base buff, 2026-12-06: the Spitfin's spit is 10% quicker, creatures.lua FIRE_RATE.)
        t.near(g.stats.fireCooldown, Stats.BASE.fireCooldown / require("creatures").FIRE_RATE, 1e-12, "the spit's gap is the base cut by the +10% fire rate")
        for k, v in pairs(Stats.BASE) do if k ~= "fireCooldown" then t.eq(g.stats[k], v, k) end end
        for _, a in ipairs(g.aliens) do t.eq(a.state, "queued", "everyone starts off screen") end
    end,

    ["guns fire on their own at the base rate"] = function(t)
        local g = H.started(1)
        g:update(DT, {})
        t.eq(H.count(g, "player"), 1, "first shot with no input")
        local b = g.bullets[1]
        t.eq(b.vy, -Stats.BASE.bulletSpeed)
        -- The Spitfin's volley hits x its volley (research/damage-scaling.md R1).
        t.near(b.damage, Stats.BASE.damage * require("creatures").DEFS.spitfin.volley, 1e-9)
        local cool = math.ceil(g.stats.fireCooldown / DT)
        for _ = 2, cool - 2 do g:update(DT, {}) end
        t.eq(H.count(g, "player"), 1, "still cooling down")
        for _ = cool - 1, cool + 2 do g:update(DT, {}) end
        t.eq(H.count(g, "player"), 2, "second shot after " .. g.stats.fireCooldown .. " s")
    end,

    ["the creature swims anywhere from under the HUD to its zone's floor"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.aliens = {}                       -- it can reach the school now; keep it out of the way
        local p = g.player
        local y0 = p.y
        H.run(g, 0.25, { moveY = -1 })
        t.ok(p.y < y0, "moved up")
        H.run(g, 5, { moveX = -1, moveY = -1 })
        t.near(p.x, Game.ARENA_LEFT, 1e-9, "left wall")
        t.near(p.y, Game.DASH_CEILING, 1e-9, "no wall halfway: up to just under the HUD")
        H.run(g, 5, { moveX = 1, moveY = 1 })
        t.near(p.x + p.w, Game.ARENA_RIGHT, 1e-9, "right wall")
        t.near(p.y + p.h, Game.ZONE_BOTTOM, 1e-9, "zone bottom")
    end,

    ["diagonal movement is no faster than straight"] = function(t)
        local g1, g2 = H.started(1), H.started(1)
        local x1 = g1.player.x
        local x2, y2 = g2.player.x, g2.player.y
        for _ = 1, 12 do
            g1:update(DT, { moveX = 1 })
            g2:update(DT, { moveX = 1, moveY = -1 })
        end
        local straight = math.abs(g1.player.x - x1)
        local dx, dy = g2.player.x - x2, g2.player.y - y2
        t.near(math.sqrt(dx * dx + dy * dy), straight, 1e-6)
    end,

    ["a plated enemy takes as many hits as its health"] = function(t)
        local g = H.startAtWave(3)
        t.eq(g.wave, 3)
        local formed = H.settle(g)
        local plated
        for _, a in ipairs(formed) do if a.type == "plated" then plated = a; break end end
        t.ok(plated, "wave 3 has a plated enemy")
        local hp = Game.ENEMY_TYPES.plated.hp * Waves.hpScale(3)     -- grown with the wave
        t.near(plated.hp, hp, 1e-9)
        for hit = 1, math.ceil(hp - 1e-9) - 1 do
            H.shootAt(g, plated); g:update(DT, {})
            t.near(plated.hp, hp - hit, 1e-9)
            t.ok(H.hasEvent(g, "hit"), "hit event " .. hit)
        end
        H.shootAt(g, plated); g:update(DT, {})
        t.ok(not H.contains(g.aliens, plated), "destroyed on the last hit")
        t.ok(H.hasEvent(g, "kill"), "kill event")
    end,

    ["a hit cracks the chitin, then the ship is briefly safe"] = function(t)
        local g = H.started(1)
        H.calm(g)
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing")
        t.near(g.chitin, Stats.BASE.chitinMax - 15, 1e-6, "a fish's shot off the chitin (health.lua)")
        t.eq(g.hp, Stats.BASE.hpMax, "the health untouched")
        t.ok(H.hasEvent(g, "shieldbreak"), "shieldbreak event")
        t.ok(g.player.invulnerable > 0.5, "invulnerable after the hit")
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing", "invulnerable ship ignores the second shot")
    end,

    -- The user's idea (2026-11-29): the body breaks apart and the enemies
    -- swarm in to eat it (main.lua draws the chunks and the bites).
    ["when the creature dies, the fish swarm in to feed on it"] = function(t)
        local g = H.started(1)
        local fish = H.settle(g)
        t.ok(#fish > 10, "a school in formation")
        H.lastHit(g); g.molts = 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "gameover", "the run ends at once")
        local c = g.corpse
        t.ok(c, "where the body lies")
        local function mean()
            local sum = 0
            for _, a in ipairs(fish) do sum = sum + math.sqrt((a.cx - c.x) ^ 2 + (a.cy - c.y) ^ 2) end
            return sum / #fish
        end
        local before = mean()
        H.run(g, Game.DEATH_TIME)
        local after = mean()
        t.ok(after < before * 0.35, string.format("they closed in (%.0f px to %.0f px)", before, after))
        local near = 0
        for _, a in ipairs(fish) do
            if math.sqrt((a.cx - c.x) ^ 2 + (a.cy - c.y) ^ 2) < 60 then near = near + 1 end
        end
        t.ok(near >= #fish / 2, "most mill around the corpse (" .. near .. " of " .. #fish .. ")")
        H.run(g, 0.05)                 -- past the end (DEATH_TIME's steps sum to a hair under it)
        local x0 = fish[1].cx
        H.run(g, 0.5)
        t.eq(fish[1].cx, x0, "then the world holds still under the summary")
        t.eq(g.mode, "gameover")
    end,

    ["a hit with no shield and no bomb ends the run"] = function(t)
        local g = H.started(1)
        H.calm(g)
        H.lastHit(g)
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "gameover")
        t.ok(H.hasEvent(g, "gameover"), "gameover event")
    end,

    ["a Jaw charge used in the rescue window saves the run"] = function(t)
        local g = H.started(1)
        H.calm(g)
        H.lastHit(g); g.bombCharges = 1
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        t.ok(H.hasEvent(g, "rescue"), "rescue event")
        for _ = 1, 10 do g:update(DT, {}) end        -- ~0.08s of hesitation
        t.eq(g.mode, "rescue", "window still open")
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing")
        t.ok(H.hasEvent(g, "jaw"), "the Jaw lashes out")
        t.eq(g.bombCharges, 0)
        t.eq(H.count(g, "alien"), 0, "enemy shots around the creature cleared")
        t.ok(g.player.invulnerable >= 0.9, "safe after the rescue")
    end,

    ["missing the rescue window ends the run"] = function(t)
        local g = H.started(1)
        H.calm(g)
        H.lastHit(g); g.bombCharges = 1
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        for _ = 1, math.ceil(Game.RESCUE_WINDOW / DT) + 1 do g:update(DT, {}) end
        t.eq(g.mode, "gameover")
    end,

    ["the world holds still during the rescue window"] = function(t)
        local g = H.started(1)
        H.calm(g)
        H.lastHit(g); g.bombCharges = 1
        g.bullets = { { x = 100, y = 100, w = 9, h = 18, owner = "player", vx = 0, vy = -640, damage = 1 } }
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        local by = g.bullets[1].y
        for _ = 1, 20 do g:update(DT, { moveX = 1 }) end
        t.eq(g.bullets[1].y, by, "shots in flight do not move")
    end,

    ["the Jaw flies up and devours every fish around its first hit"] = function(t)
        local g = H.started(1, "moray")   -- the Jaw is the Moray's
        local formed = H.settle(g)
        local p = g.player
        -- Line up under a front-row fish.
        local target = formed[1]
        for _, a in ipairs(formed) do if a.cy > target.cy then target = a end end
        p.x = target.cx - p.w / 2
        local shot = { x = target.cx - 4, y = p.y - 120, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        g.bullets = { shot }
        g.bombCharges, g.bombCharge = 2, 0                 -- (the timed regrowth's progress aside: one frame must not tip it over)
        g:update(DT, { bomb = true })
        t.ok(H.hasEvent(g, "jaw"), "launched")
        t.eq(g.bombCharges, 1, "one charge spent")
        local strike
        for _ = 1, 60 do
            g:update(DT, {})
            strike = H.hasEvent(g, "jawbite")
            if strike then break end
        end
        t.ok(strike, "the Jaw struck")
        t.ok(not H.contains(g.bullets, shot), "it swallowed the shot in its path")
        t.ok(not H.contains(g.aliens, target), "the first fish it met is devoured")
        local r = g.stats.jawRadius
        local eaten, spared = 0, 0
        for _, a in ipairs(formed) do
            local dx, dy = a.cx - strike.x, a.cy - strike.y
            local inside = dx * dx + dy * dy <= r * r
            if H.contains(g.aliens, a) then
                t.ok(not inside, "a fish inside the bite survived")
                spared = spared + 1
            else
                t.ok(inside, "a fish outside the bite died")
                eaten = eaten + 1
            end
        end
        t.ok(eaten >= 2 and spared > 0, "it took a mouthful, not the whole swarm")
        t.eq(g.run.bites, eaten, "every devoured fish counts as a bite")
    end,

    -- (Pulled home over Game.JAW_MEAT_HOME s, not eaten at the strike: the
    -- owner's pick, 2026-12-02.)
    ["the Jaw takes the meat along its path and around its strike, pulled home"] = function(t)
        local g = H.started(1, "moray")   -- the Jaw is the Moray's
        H.calm(g)
        g.fireCooldown = math.huge
        g.aliens = {}
        local p = g.player
        local cx = p.x + p.w / 2
        local function piece(x, y) return { kind = "meat", cx = x, cy = y, vx = 0, vy = 0, t = 0, phase = 0, src = "drone" } end
        local onPath = piece(cx, p.y - 150)
        local aside = piece(cx + 200, p.y - 150)
        -- Nothing to hit, so it strikes at the end of its reach.
        local strikeY = p.y - Game.JAW_RANGE
        local nearStrike = piece(cx + 60, strikeY + 20)
        g.pickups = { onPath, aside, nearStrike }
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        H.run(g, 0.36)                                     -- (struck at its reach, 0.33 s)
        t.ok(nearStrike.home and H.contains(g.pickups, nearStrike), "the meat around the strike: on its way home")
        t.ok(g.meat <= 1, "the strike's not eaten at once (its path's, nearer, may be home)")
        H.run(g, Game.JAW_MEAT_HOME + 0.1)
        t.ok(not H.contains(g.pickups, onPath), "the meat in its path is eaten")
        t.ok(not H.contains(g.pickups, nearStrike), "and the meat around the strike")
        t.ok(H.contains(g.pickups, aside) and not aside.home, "but not meat elsewhere")
        t.eq(g.meat, 2)
    end,

    ["one Jaw at a time"] = function(t)
        local g = H.started(1, "moray")   -- the Jaw is the Moray's
        H.calm(g)
        g.aliens = {}
        g.bombCharges = 2
        g:update(DT, { bomb = true })
        g:update(DT, { bomb = true })
        t.ok(not H.hasEvent(g, "jaw"), "no second launch while one is out")
        t.eq(g.bombCharges, 1)
        H.run(g, 0.6)
        t.eq(g.jaw, nil, "it struck at the end of its reach and came back")
        g:update(DT, { bomb = true })
        t.ok(H.hasEvent(g, "jaw"), "then the next one")
    end,

    ["without a charge the Jaw does nothing"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.bombCharge = 0.5
        g:update(DT, { bomb = true })
        t.ok(not H.hasEvent(g, "jaw"), "no Jaw")
        t.eq(g.bombCharge, 0.5)
    end,

    -- (A sweep crash, 2026-12-01: a shot added while the shots moved was left
    -- past a hole in the list, and a later walk over it met nil.)
    ["shots added while the shots move are kept, with no hole in the list"] = function(t)
        local g = H.started(1)
        local CardFx = require("cardfx")
        local old = CardFx.globGone
        CardFx.globGone = function(state)                -- (as a spine sticking would)
            state.bullets[#state.bullets + 1] = { x = 300, y = 300, w = 4, h = 4, owner = "player", vx = 0, vy = 0, damage = 1 }
        end
        local function glob(y) return { x = 300, y = y, w = 9, h = 18, owner = "player", vx = 0, vy = 0, damage = 1 } end
        g.bullets = { glob(-200), glob(300), glob(-200) }   -- (two leave the water)
        local ok, err = pcall(Game.advanceShots, g, DT)
        CardFx.globGone = old
        t.ok(ok, tostring(err))
        local n = 0
        for _ in pairs(g.bullets) do n = n + 1 end
        t.eq(#g.bullets, 3, "the one kept and the two added")
        t.eq(n, #g.bullets, "no hole")
    end,

    ["kills grow Jaw charges, which stack up to the maximum"] = function(t)
        local g = H.started(1, "moray")   -- the Jaw is the Moray's
        local formed = H.settle(g)
        g.stats.bombKills = 2
        g.stats.jawRegen = 0                        -- (kills only here: none regrow on their own)
        g.bombCharges, g.bombCharge = 0, 0          -- the Moray starts with one
        local ready = 0
        for i = 1, 8 do
            H.shootDead(g, formed[i]); g:update(DT, {})
            if H.hasEvent(g, "bombready") then ready = ready + 1 end
            if i == 1 then t.eq(g.bombCharges, 0, "not after one kill") end
            H.run(g, Game.CHAIN_WINDOW + 0.1)               -- let the chain lapse
        end
        t.eq(g.bombCharges, g.stats.bombMax, "stacked to the cap")
        t.eq(ready, g.stats.bombMax, "one bombready per charge")
        -- (Past the cap the next charge waits full, ready the moment one is
        -- spent, never a charge more: the owner's pick, 2026-12-02.)
        t.near(g.bombCharge, 1, 1e-9, "the next charge waits full past the cap")
    end,

    ["a dash covers its distance, then waits for the cooldown"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        local x0 = p.x
        g:update(DT, { moveX = -1, dash = true })
        t.ok(H.hasEvent(g, "dash"), "dash event")
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do g:update(DT, {}) end
        t.near(x0 - p.x, Stats.BASE.dashDistance, 1, "dash distance")
        g:update(DT, { moveX = -1, dash = true })
        t.ok(not H.hasEvent(g, "dash"), "second dash blocked by cooldown")
        for _ = 1, math.ceil(Stats.BASE.dashCooldown / DT) do g:update(DT, {}) end
        g:update(DT, { moveX = 1, dash = true })
        t.ok(H.hasEvent(g, "dash"), "dash ready again")
    end,

    ["a dash starts fast and eases out to its exit speed"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        local x0 = p.x
        g:update(DT, { moveX = -1, dash = true })
        -- Speeds per tick; the final tick may cover only part of a step.
        local speeds, last = { (x0 - p.x) / DT }, p.x
        while p.dashTimer > 0 do
            local used = math.min(DT, p.dashTimer)
            g:update(DT, {})
            speeds[#speeds + 1] = (last - p.x) / used
            last = p.x
        end
        t.ok(speeds[1] > 3 * speeds[#speeds], "first tick is much faster than the last")
        for i = 2, #speeds do t.ok(speeds[i] <= speeds[i - 1] + 1e-6, "speed never rises mid-dash") end
        t.near(x0 - p.x, Stats.BASE.dashDistance, 1e-6, "exact distance")
        t.near(speeds[#speeds], Game.DASH_EXIT_SPEED, 10, "ends near the exit speed")
    end,

    ["a partly tilted stick still dashes the full distance"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        local x0 = p.x
        g:update(DT, { moveX = 0.4, dash = true })
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 1 do g:update(DT, {}) end
        t.near(p.x - x0, Stats.BASE.dashDistance, 1e-6)
    end,

    ["after a dash the ship is briefly slowed, then free"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        g:update(DT, { moveX = -1, dash = true })
        while p.dashTimer > 0 do g:update(DT, {}) end
        local x = p.x
        g:update(DT, { moveX = -1 })
        t.near(x - p.x, Stats.BASE.moveSpeed * Game.DASH_RECOVER_MULT * DT, 1e-9, "slowed")
        H.run(g, Game.DASH_RECOVER_TIME + DT, { moveX = -1 })
        x = p.x
        g:update(DT, { moveX = -1 })
        t.near(x - p.x, Stats.BASE.moveSpeed * DT, 1e-9, "full speed again")
    end,

    ["a dash pressed just before the cooldown ends fires when it ends"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g:update(DT, { moveX = -1, dash = true })
        while g.dashCooldown > 0.3 do g:update(DT, {}) end
        g:update(DT, { moveX = 1, dash = true })           -- too early: dropped
        while g.dashCooldown > 0.05 do
            g:update(DT, {})
            t.ok(not H.hasEvent(g, "dash"), "an early press is not kept")
        end
        g:update(DT, { moveX = 1, dash = true })           -- within the buffer
        local fired = false
        for _ = 1, math.ceil(0.1 / DT) do
            g:update(DT, { moveX = 1 })
            if H.hasEvent(g, "dash") then fired = true; break end
        end
        t.ok(fired, "the buffered press dashes as soon as the cooldown ends")
    end,

    ["a dash leaves afterimages at its start, middle and end"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g:update(DT, { moveX = 1, dash = true })
        local ghosts = H.hasEvent(g, "dashghost") and 1 or 0
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do
            g:update(DT, {})
            for _, e in ipairs(g.events) do if e.kind == "dashghost" then ghosts = ghosts + 1 end end
        end
        t.eq(ghosts, 3)
    end,

    ["the creature can swim and dash up into the school"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.aliens = {}
        local p = g.player
        p.y = Game.ZONE_TOP
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, Game.DASH_TIME)
        t.near(p.y, Game.ZONE_TOP - Stats.BASE.dashDistance, 1, "the dash went above the home band")
        local y = p.y
        H.run(g, 0.2, { moveY = -1 })
        t.ok(p.y < y, "and it keeps swimming up: no sinking back")
        H.run(g, 3, { moveY = -1 })
        t.near(p.y, Game.DASH_CEILING, 1e-9, "until just under the HUD")
        H.shootPlayer(g)
        g:update(DT, {})
        t.ok(g.chitin < Stats.BASE.chitinMax, "up there it can be hit like anywhere else")
    end,

    ["a dashing ship cannot be hit"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g:update(DT, { moveX = 1, dash = true })
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.chitin, Stats.BASE.chitinMax, "chitin intact"); t.eq(g.hp, Stats.BASE.hpMax)
        t.eq(g.mode, "playing")
    end,

    ["a diving enemy that rams the ship dies and costs a ram's damage"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local a = formed[1]
        local p = g.player
        a.state, a.wps, a.wp, a.speed = "diving", { { p.x, 900 } }, 1, 100
        a.cx, a.cy = p.x + p.w / 2, p.y + p.h / 2
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g:update(DT, {})
        t.ok(not H.contains(g.aliens, a), "rammer destroyed")
        t.near(g.chitin + g.hp, Stats.BASE.chitinMax + Stats.BASE.hpMax - 25, 1e-6, "a ram: 25 (health.lua)")
        t.eq(g.chitin, 0, "the chitin soaked what it could")
        t.ok(H.hasEvent(g, "shieldbreak"), "shieldbreak event")
    end,

    ["health carries over between waves: the shop heals a share, never all"] = function(t)
        local g = H.started(1)
        g.hp = 20
        g.budgetLeft = 0
        g.aliens = {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        H.run(g, 2.2)
        t.eq(g.mode, "shop", "no levels and no trophy due: the shop (shop.lua)")
        g:shopLeave()
        t.eq(g.mode, "tide", "then the next wave's tide")
        g:chooseTide(2)                  -- a risky tide: Calm Waters would heal (test_tides)
        t.eq(g.mode, "playing", "then the next wave")
        t.eq(g.wave, 2)
        t.near(g.hp, 20 + 15, 1e-6, "the shop's 30%, no free refill")
    end,

    ["space does not restart from game over"] = function(t)
        local g = H.started(1)
        g.mode = "gameover"
        g:keypressed("space")
        t.eq(g.mode, "gameover")
        g:keypressed("r")
        t.eq(g.mode, "playing")
    end,

    ["the same seed and inputs replay identically"] = function(t)
        local a, sawShot = replay(42, 40)
        local b = replay(42, 40)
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
            local g = H.started(seed)
            local pilot = RNG.new(seed * 7)
            local input = {}
            for tick = 1, math.floor(120 / DT) do
                if tick % 30 == 0 then
                    input = { moveX = pilot:random(-1, 1), moveY = pilot:random(-1, 1) }
                end
                input.dash = pilot:random() < 0.01
                input.bomb = pilot:random() < 0.01
                if tick % 997 == 0 then g:keypressed("p") end      -- pause...
                if tick % 997 == 60 then g:keypressed("p") end     -- ...and resume
                if g.mode == "gameover" or g.mode == "victory" then g:keypressed("r") end
                if g.mode == "draft" then
                    -- Shop at random, then take a card (or skip when none).
                    if pilot:random() < 0.3 then g:draftReroll() end
                    if not g:draftPick(pilot:random(1, 3)) then g:draftSkip() end
                end

                g:update(DT, input)

                t.ok(VALID_MODES[g.mode], "bad mode " .. tostring(g.mode))
                t.ok(g.hp >= 0 and g.hp <= g.stats.hpMax, "health " .. g.hp)
                t.ok(g.chitin >= 0 and g.chitin <= g.stats.chitinMax + 1e-9, "chitin " .. g.chitin)
                t.ok(g.bombCharge >= 0 and g.bombCharge <= 1, "jaw progress " .. g.bombCharge)
                t.ok(g.bombCharges >= 0 and g.bombCharges <= g.stats.bombMax, "jaw charges")
                t.ok(g.meat >= 0 and g.chain >= 0 and g.levelsBanked >= 0, "meat/chain/levels")
                local p = g.player
                t.ok(p.x >= Game.ARENA_LEFT - 1e-9 and p.x + p.w <= Game.ARENA_RIGHT + 1e-9, "player off arena")
                t.ok(p.y >= Game.DASH_CEILING - 1e-9 and p.y + p.h <= Game.ZONE_BOTTOM + 1e-9, "player out of bounds")
                t.ok(#g.pickups <= 160, "too many pickups")
                for _, a in ipairs(g.aliens) do
                    -- Damage is fractional with upgrades, so any HP above zero is alive.
                    t.ok(a.hp > 1e-9, "dead enemy left in the swarm")
                    t.ok(VALID_STATES[a.state], "bad enemy state " .. tostring(a.state))
                    if a.slot then t.ok(a.slot.occupant == a, "slot does not point back at its enemy") end
                end
            end
        end
    end,
}
