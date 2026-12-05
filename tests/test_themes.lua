-- Themed waves (the owner, 2026-12-04: "more wave patterns and themed waves
-- that feel distinct and unique"; their picks: in each depth two waves drawn
-- from its pool, the first wave and the waves before a boss as they were).
-- waves.lua THEMES; the shapes in swarm.lua (slotPos, updateFormation).
local Game = require("game")
local Waves = require("waves")
local Swarm = require("swarm")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n playing theme id (the themes on for it alone).
local function themed(n, id)
    local g = H.started(1)
    g.player.invulnerable = 999
    g.wave = n
    g.run.themes = { [n] = id }
    g.events = {}
    Swarm.spawnWave(g)
    g.mode = "playing"
    return g
end

local function centre(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- Run s seconds with the creature still and holding its fire (its kills
-- would bring reinforcements flying in).
local function wait(g, s)
    for _ = 1, math.floor(s / DT) do
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g:update(DT, {})
    end
end

local function settled(g, zone)
    local out = {}
    for _, a in ipairs(g.aliens) do
        if a.state == "formation" and a.slot and a.slot.zone == zone then out[#out + 1] = a end
    end
    return out
end

return {
    ["each depth's themed waves come from its pool, never one twice in a depth"] = function(t)
        for seed = 1, 20 do
            local th = Waves.drawThemes(RNG.new(seed))
            for n = 1, Waves.LAST_DEFINED do
                if Waves.THEMED[n] then
                    t.ok(th[n], "wave " .. n .. " themed")
                    local ok = false
                    for _, id in ipairs(Waves.pool(Waves.sector(n))) do ok = ok or id == th[n] end
                    t.ok(ok, th[n] .. " in wave " .. n .. "'s depth")
                else
                    t.eq(th[n], nil, "wave " .. n .. " as it was")
                end
            end
            t.ok(th[2] ~= th[3] and th[6] ~= th[7] and th[10] ~= th[11], "none twice in a depth")
        end
        local a, b = Waves.drawThemes(RNG.new(7)), Waves.drawThemes(RNG.new(7))
        for n = 1, 12 do t.eq(a[n], b[n], "seeded") end
        t.ok(not Waves.THEMED[1] and not Waves.THEMED[4] and not Waves.THEMED[8] and not Waves.THEMED[12],
            "the first wave and the waves before a boss as they were")
    end,

    ["a run draws its themes (on in the game)"] = function(t)
        Game.THEMES_ON = true
        local g = H.started(3)
        Game.THEMES_ON = false
        t.ok(g.run.themes[2] and g.run.themes[6] and g.run.themes[10], "its themed waves drawn")
        t.eq(g.run.themes[1], nil)
    end,

    ["a theme keeps its wave's pace and takes its own shape and fish"] = function(t)
        local plain, ring = Waves.build(2), Waves.build(2, "ring")
        t.eq(ring.themeName, "THE RING"); t.eq(ring.shape, "ring")
        t.near(ring.dive, plain.dive * Waves.THEMES.ring.dive, 1e-9, "its wave's dives, as its theme scales them (the Ring holds)")
        t.near(ring.mine or 0, plain.mine or 0, 1e-9, "the rest of its wave's pace")
        local n = 0
        for _, s in ipairs(ring.slots) do t.eq(s.zone, "ring"); n = n + 1 end
        t.eq(n, 24, "two rings, 14 and 10")
        t.ok(ring.budget >= #ring.slots and ring.budget < plain.budget, "a smaller budget")
        local bloom = Waves.build(6, "bloom")
        for _, s in ipairs(bloom.slots) do
            t.ok(s.type == "drone" or s.type == "diver" or s.type == "pulsejelly" or s.type == "bellshell", "jellies only: " .. s.type)
        end
        local pack = Waves.build(6, "pack")
        t.ok(pack.flanksOpen, "a pincer's walls open at once")
    end,

    ["the Ring forms round the creature and closes in"] = function(t)
        local g = themed(2, "ring")
        t.ok(H.hasEvent(g, "theme"), "its banner")
        wait(g, 9)
        local f = g.formation
        local px, py = centre(g)
        t.ok(math.abs(f.rx - px) < 200 and math.abs(f.ry - py) < 260, "its middle near the creature")
        local ring = settled(g, "ring")
        t.ok(#ring >= 10, "the ring formed: " .. #ring)
        local k = f.ringK
        for _, a in ipairs(ring) do
            local d = math.sqrt((a.cx - f.rx) ^ 2 + ((a.cy - f.ry) / Swarm.RING.FLAT) ^ 2)
            t.near(d, a.slot.r0 * k, 2, "on its ring")
        end
        local k9 = f.ringK
        wait(g, 12)
        t.ok(g.formation.ringK < k9, "closing in")
    end,

    ["the Ring's fish shoot at the creature"] = function(t)
        local g = themed(2, "ring")
        wait(g, 8)
        g.bullets = {}
        g.fireTimer = 0
        for _ = 1, 20 do
            g.player.invulnerable = 999
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do
                if b.owner == "alien" and b.shooter and b.shooter.slot and b.shooter.slot.zone == "ring" then
                    local px, py = centre(g)
                    local bx, by = b.x + b.w / 2, b.y + b.h / 2
                    local dx, dy = px - bx, py - by
                    local d, v = math.sqrt(dx * dx + dy * dy), math.sqrt(b.vx * b.vx + b.vy * b.vy)
                    t.ok((dx * b.vx + dy * b.vy) / (d * v) > 0.9, "aimed at it")
                    return
                end
            end
        end
        t.ok(false, "no ring shot")
    end,

    ["Jelly Bloom spins at the middle of the water"] = function(t)
        local g = themed(6, "bloom")
        wait(g, 9)
        local ball = settled(g, "ball")
        t.ok(#ball >= 10, "the bloom formed: " .. #ball)
        local W = g.world
        local by = W.top + (W.zoneBottom - W.top) * Swarm.BALL.AT
        for _, a in ipairs(ball) do
            t.ok(math.abs(a.cy - by) <= a.slot.r0 * 1.1 + 2, "round its middle")
        end
        local a = ball[1]
        local x0, y0 = a.cx, a.cy
        wait(g, 0.5)
        if a.state == "formation" then t.ok(math.abs(a.cx - x0) + math.abs(a.cy - y0) > 1, "spinning") end
    end,

    ["Predator Pack: both walls come at once"] = function(t)
        local g = themed(6, "pack")
        t.ok(g.zoneOpen.left and g.zoneOpen.right, "both walls open")
        t.eq(#g.pulses, 0, "no pulse to wait for")
        wait(g, 6)
        t.ok(#settled(g, "left") > 0 and #settled(g, "right") > 0, "fish on both walls")
    end,

    -- (The owner's pick, 2026-12-04: each route a theme and a water.)
    ["before a themed wave each water is a route with its theme; the one taken sets the wave"] = function(t)
        Game.THEMES_ON = true
        local g = H.started(5)
        Game.THEMES_ON = false
        local th, alt = g.run.themes[2], g.run.themeAlts[2]
        t.ok(th and alt and th ~= alt, "two themes for wave 2")
        g.budgetLeft, g.aliens, g.bullets, g.levelsBanked = 0, {}, {}, 0
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        t.eq(g.mode, "shop")
        t.eq(g.shop.routes[1], th, "Calm's route: its theme")
        t.eq(g.shop.routes[2], alt, "the risky water's: the other")
        t.ok(g:shopLeave(2))
        t.eq(g.run.themes[2], alt, "the route taken")
        t.eq(g.spec.theme, alt, "wave 2 plays it")
        t.ok(g.run.themes[3] ~= alt, "wave 3 never repeats it")
    end,

    ["a route taken swaps the depth's later theme, never twice"] = function(t)
        local run = { themes = { [6] = "ring", [7] = "bloom" }, themeAlts = { [6] = "bloom", [7] = "pack" } }
        Waves.takeRoute(run, 6, "bloom")
        t.eq(run.themes[6], "bloom"); t.eq(run.themes[7], "ring", "the later wave takes the one left")
        t.ok(run.themeAlts[7] ~= run.themes[7] and run.themeAlts[7] ~= "bloom", "its other route is neither")
        t.eq(Waves.routes(run, 5), nil, "a wave not themed: no routes")
    end,

    ["a themed wave runs to its end"] = function(t)
        for _, id in ipairs(Waves.THEME_ORDER) do
            local n = (Waves.THEMES[id].sectors[1] == 1) and 2 or ((Waves.THEMES[id].sectors[1] == 2) and 6 or 10)
            local g = themed(n, id)
            g.budgetLeft = 0
            wait(g, 1)
            g.aliens = {}
            wait(g, 0.1)
            t.eq(g.mode, "waveclear", id .. " clears")
        end
    end,
}
