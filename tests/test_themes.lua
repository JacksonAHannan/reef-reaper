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
            for a = 5, 8 do for b = a + 1, 8 do t.ok(th[a] ~= th[b], "none twice in the Twilight") end end
            for a = 9, 12 do for b = a + 1, 12 do t.ok(th[a] ~= th[b], "none twice in the Abyss") end end
        end
        local a, b = Waves.drawThemes(RNG.new(7)), Waves.drawThemes(RNG.new(7))
        for n = 1, 12 do t.eq(a[n], b[n], "seeded") end
        t.ok(not Waves.THEMED[1] and not Waves.THEMED[4], "the first wave and the first boss's as they were")
        -- (W55, the owner's pick: from mid-game on, every wave one idea.)
        for n = Waves.STRUCTURED, Waves.LAST_DEFINED do t.ok(Waves.THEMED[n], "wave " .. n .. " themed") end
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
        t.eq(ring.theme, "ring"); t.eq(Waves.themeName(ring.theme), "THE RING"); t.eq(ring.shape, "ring")
        t.near(ring.dive, plain.dive * Waves.THEMES.ring.dive, 1e-9, "its wave's dives, as its theme scales them (the Ring holds)")
        t.near(ring.mine or 0, plain.mine or 0, 1e-9, "the rest of its wave's pace")
        local n = 0
        for _, s in ipairs(ring.slots) do
            if s.support then t.eq(s.zone, "top", "the plain wave's rows join it")
            else t.eq(s.zone, "ring"); n = n + 1 end
        end
        t.eq(n, 24, "two rings, 14 and 10")
        -- (2026-12-05, the owner: themed waves as big as plain ones: Waves.PARITY.)
        t.ok(#ring.slots >= Waves.PARITY.PLACES * #plain.slots, "as many places as a plain wave, nearly")
        t.ok(ring.budget >= plain.budget, "a plain wave's budget at least")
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
        -- (The plain wave's rows share its turns to fire: Waves.PARITY.)
        for _ = 1, math.floor(8 / DT) do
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

    -- (The second batch.)
    ["From Below: its flights rise from under the seabed, warned there longer"] = function(t)
        local g = themed(6, "rise")
        local warned, rose = false, false
        for _ = 1, math.floor(4 / DT) do
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            g.events = {}
            g:update(DT, {})
            for _, ev in ipairs(g.events) do
                if ev.kind == "entrywarn" then
                    t.eq(ev.path, "rise", "every flight rises")
                    t.near(ev.t, Swarm.RISE_WARN, 1e-9, "warned longer")
                    t.ok(ev.y > g.world.h, "from under the seabed")
                    warned = true
                end
            end
            for _, a in ipairs(g.aliens) do
                if a.state == "entering" and a.cy > g.world.h * 0.75 and a.vy < 0 then rose = true end
            end
        end
        t.ok(warned, "its warning")
        t.ok(rose, "fish rising up through the creature's water")
        wait(g, 8)
        t.ok(#settled(g, "top") >= 10, "and formed up at the top: " .. #settled(g, "top"))
    end,

    -- (2026-12-05, the owner: "Conga comes in slow and easy to kill with few
    -- enemies": it brought 20 fish at once at wave 2 against a plain wave's
    -- 48, 42 against 106 at wave 6.)
    ["The Conga: as many fish as a plain wave, and in as soon"] = function(t)
        for _, n in ipairs({ 2, 6 }) do
            local plain = Waves.build(n)
            local conga = Waves.build(n, "conga")
            t.ok(#conga.slots >= 0.9 * #plain.slots, "wave " .. n .. ": " .. #conga.slots .. " places against " .. #plain.slots)
            t.ok(conga.budget >= plain.budget, "wave " .. n .. ": a budget of " .. conga.budget .. " against " .. plain.budget)
            local g = themed(n, "conga")
            wait(g, 3)
            local c = 0
            for _, a in ipairs(g.aliens) do if a.state ~= "queued" then c = c + 1 end end
            t.ok(c >= 0.8 * #conga.slots, "wave " .. n .. ": " .. c .. " in the water at 3 s")
        end
    end,

    ["The Conga: chains on their leaders' trails, split where a link dies"] = function(t)
        local g = themed(6, "conga")
        wait(g, 9)
        local heads, links = {}, {}
        for _, a in ipairs(g.aliens) do
            if a.state == "conga" then
                if a.pred then links[#links + 1] = a else heads[#heads + 1] = a end
            end
        end
        t.eq(#heads, #Waves.THEMES.conga.by[2].chains, "every chain in, each led")
        t.eq(heads[1].type, "plated", "a Bonehelm leads in the Twilight")
        local on = 0
        for _, a in ipairs(links) do
            local d = math.sqrt((a.cx - a.pred.cx) ^ 2 + (a.cy - a.pred.cy) ^ 2)
            -- (Within a frame's swim: a link can be moved before its leader.)
            if d <= Swarm.CONGA.GAP * g.world.scale * 1.15 and d >= Swarm.CONGA.GAP * g.world.scale * 0.6 then on = on + 1 end
        end
        t.ok(on >= #links * 0.8, "links on their leaders' trails: " .. on .. " of " .. #links)
        local W = g.world
        for _, a in ipairs(heads) do
            t.ok(a.cx > W.left - 40 and a.cx < W.right + 40 and a.cy < W.zoneBottom, "a head winds in the water")
        end
        -- Cut a chain in its middle.
        local cut
        for _, a in ipairs(links) do
            local n, b = 0, a
            while b.pred do n = n + 1; b = b.pred end
            if n == 4 then cut = a; break end
        end
        t.ok(cut, "a fifth link")
        local behind
        for _, a in ipairs(links) do if a.pred == cut then behind = a end end
        H.shootDead(g, cut)
        local split = false
        for _ = 1, 3 do                                   -- (each update starts its own events)
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            g:update(DT, {})
            split = split or H.hasEvent(g, "congasplit")
        end
        t.ok(cut.dead, "the link eaten")
        t.eq(behind.pred, nil, "the fish behind it leads now")
        t.ok(split, "the split")
        local x0, y0 = behind.cx, behind.cy
        wait(g, 0.5)
        t.ok(math.abs(behind.cx - x0) + math.abs(behind.cy - y0) > 20, "and swims on")
    end,

    ["a Conga head shoots at the creature"] = function(t)
        local g = themed(2, "conga")
        g.bullets = {}
        for _ = 1, math.floor(12 / DT) do
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do
                if b.owner == "alien" and b.shooter and b.shooter.state == "conga" then
                    t.eq(b.shooter.pred, nil, "a head's")
                    return
                end
            end
        end
        t.ok(false, "no head shot")
    end,

    ["the Convoy: carriers cross with their escorts; one eaten pays its hold, one away is gone"] = function(t)
        local Attackers = require("attackers")
        local C = Attackers.CONVOY
        local g = themed(6, "convoy")
        wait(g, C.FIRST + 0.5)
        local cr, escorts
        for _, a in ipairs(g.aliens) do if a.carrier == true then cr = a end end
        t.ok(cr, "a carrier sets out")
        escorts = 0
        for _, a in ipairs(g.aliens) do if a.state == "escort" and a.escortOf == cr then escorts = escorts + 1 end end
        t.eq(escorts, 4, "its escort: six at Threat 5, 0.70 of them at Threat 0 (waves.lua Waves.thin)")
        local x = cr.cx
        wait(g, 1)
        t.ok((cr.cx - x) * cr.dir > 30, "crossing")
        -- Eaten: its hold.
        local free = g.freeUpgrades or 0
        H.shootDead(g, cr)
        local loot = false
        for _ = 1, 3 do g.player.invulnerable = 999; g.fireCooldown = math.huge; g:update(DT, {}); loot = loot or H.hasEvent(g, "convoyloot") end
        t.ok(cr.dead and loot, "eaten, its hold")
        t.eq(g.freeUpgrades, free + 1, "a free upgrade kept for the shop")
        wait(g, 0.5)
        for _, a in ipairs(g.aliens) do t.ok(a.state ~= "escort" or a.escortOf ~= cr, "its escort hunts") end
        -- The next one, let go: away.
        wait(g, C.EVERY)
        local cr2
        for _, a in ipairs(g.aliens) do if a.carrier == true and a ~= cr then cr2 = a end end
        t.ok(cr2, "the next carrier")
        local escaped = false
        for _ = 1, math.floor(40 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
            escaped = escaped or H.hasEvent(g, "convoyescape")
            if escaped then break end
        end
        t.ok(escaped, "it got away")
    end,

    ["the Vent Field: vents erupt in turn after a rumble; caught hurts, and scalds the fish too"] = function(t)
        local Attackers = require("attackers")
        local V = Attackers.VENT
        local g = themed(6, "vents")
        wait(g, 0.2)
        t.ok(g.vents and #g.vents == 3, "three vents across the seabed")
        -- The next to go: a rumble first.
        local v
        for _ = 1, math.floor(5 / DT) do
            g.player.invulnerable = 999; g.fireCooldown = math.huge
            g:update(DT, {})
            for _, o in ipairs(g.vents) do if o.phase == "rumble" then v = o end end
            if v then break end
        end
        t.ok(v, "a rumble")
        -- Stand in its column as it erupts.
        local p = g.player
        p.x = v.x - p.w / 2
        local life = H.life(g)
        local fish = Swarm.newEnemy(g, "drone", nil)
        fish.state, fish.cx, fish.cy = "crawling", v.x, g.world.top + 120
        fish.crawl, fish.vx, fish.vy = 0, 0, 0
        local hp = fish.hp
        for _ = 1, math.floor((V.RUMBLE + 0.3) / DT) do
            p.invulnerable, p.dashSafe = 0, 0
            p.x = v.x - p.w / 2
            g.fireCooldown = math.huge
            g.bullets = {}
            g:update(DT, {})
            if H.life(g) < life then break end
        end
        t.ok(H.life(g) < life or g.mode ~= "playing", "caught in it: hurt")
        t.ok(fish.hp < hp or fish.dead, "the fish scalded too")
    end,

    ["in the clear the vents finish harmless, and none start"] = function(t)
        local g = themed(6, "vents")
        wait(g, 0.2)
        g.vents[1].phase, g.vents[1].t = "erupt", 0.5
        g.vents[2].phase, g.vents[2].t = "rumble", 0.5
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        local life = H.life(g)
        g.player.x = g.vents[1].x - g.player.w / 2
        for _ = 1, math.floor(1 / DT) do g.player.invulnerable, g.player.dashSafe = 0, 0; g:update(DT, {}) end
        t.eq(H.life(g), life, "harmless")
        for _, v in ipairs(g.vents) do t.eq(v.phase, "idle", "all quiet") end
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

    ["before routes open, the themed wave still comes and the waters name no theme"] = function(t)
        Game.THEMES_ON = true
        local g = H.started(5)
        Game.THEMES_ON = false
        g.run.closed = { routes = true }
        local th = g.run.themes[2]
        g.budgetLeft, g.aliens, g.bullets, g.levelsBanked = 0, {}, {}, 0
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        t.eq(g.mode, "shop")
        t.eq(g.shop.routes, nil, "no routes")
        t.ok(g:shopLeave(2))
        t.eq(g.run.themes[2], th); t.eq(g.spec.theme, th, "wave 2 plays the theme drawn")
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

    -- The biomes (2026-12-05, the owner's pick: each depth its own themed
    -- waves, waves.lua Waves.BIOMES).
    ["each depth draws from its own themes, and endless from every deep one"] = function(t)
        local seen = {}
        for sec = 1, 3 do
            local pool = Waves.pool(sec)
            t.ok(#pool >= 4, "depth " .. sec .. " has enough for two waves and their other routes: " .. #pool)
            for _, id in ipairs(pool) do seen[id] = (seen[id] or 0) + 1 end
        end
        for id, n in pairs(seen) do t.ok(n <= 2, id .. " in at most two depths") end
        for _, id in ipairs(Waves.THEME_ORDER) do t.ok(seen[id], id .. " in some depth") end
        t.ok(Waves.THEMES.whalefall and seen.whalefall, "the Whale Fall in a depth")
        local deep = Waves.poolFor(Waves.LAST_DEFINED + 2)
        t.ok(#deep > #Waves.pool(3), "endless mixes more than the Abyss's own")
        for _, id in ipairs(deep) do t.ok(Waves.THEMES[id].by[3], id .. " has a deep form") end
        local th = Waves.drawThemes(RNG.new(3), Waves.LAST_DEFINED + 12)
        for n = Waves.LAST_DEFINED + 1, Waves.LAST_DEFINED + 12 do
            if th[n] then t.ok(Waves.THEMES[th[n]].by[3], "endless wave " .. n .. ": " .. th[n]) end
        end
    end,

    ["a new depth's first wave names its biome, and no other wave does"] = function(t)
        local g = H.started(1)
        for n = 1, Waves.LAST_DEFINED do
            g.wave, g.events = n, {}
            g.run.themes = {}
            Swarm.spawnWave(g)
            local name
            for _, ev in ipairs(g.events) do if ev.kind == "biome" then name = Waves.biomeName(ev.id) end end
            if n == 1 or n == 5 or n == 9 then
                t.eq(name, Waves.biomeName(Waves.BIOMES[Waves.sector(n)]), "wave " .. n)
            else
                t.eq(name, nil, "wave " .. n)
            end
        end
    end,

    -- The Whale Fall (2026-12-05, the owner: "start on the biomes and Whale
    -- Fall event"; attackers.lua Attackers.WHALE).
    ["the Whale Fall: fish leave their places to feed on the carcass, worth more, then go home"] = function(t)
        local Attackers = require("attackers")
        local Wh = Attackers.WHALE
        local g = themed(10, "whalefall")
        local fed, back
        for _ = 1, math.floor(14 / DT) do
            wait(g, DT)
            t.ok(g.carcass, "a carcass on the seabed")
            local n = 0
            for _, a in ipairs(g.aliens) do
                if a.state == "scavswim" or a.state == "scavenging" then n = n + 1 end
                if a.state == "scavenging" and not fed then
                    fed = a
                    t.ok(math.abs(a.cx - g.carcass.x) <= Wh.W / 2, "on the carcass")
                    t.ok(a.cy > g.carcass.y - Wh.TOP * 1.2, "down at it")
                    t.eq(a.worthMul, Wh.MEAT, "worth more meat")
                end
            end
            t.ok(n <= Wh.FEEDERS, "never more than " .. Wh.FEEDERS .. " feeding")
            if fed and not fed.dead and fed.state ~= "scavenging" and fed.state ~= "scavswim" then back = fed.state end
            if back then break end
        end
        t.ok(fed, "a fish fed")
        t.ok(back == "returning" or back == "formation", "then swam home: " .. tostring(back))
    end,

    ["the Whale Fall: a dash into the carcass tears meat from it, a few times a wave"] = function(t)
        local Wh = require("attackers").WHALE
        local g = themed(10, "whalefall")
        wait(g, 0.1)
        local c, p = g.carcass, g.player
        for i = 1, Wh.BITES + 3 do
            p.x, p.y = c.x - p.w / 2, g.world.zoneBottom - p.h
            g.dashCharges, g.dashRegen, g.dashBuffer = 3, {}, 0
            local had, torn = c.bites, false
            for f = 1, math.floor(0.5 / DT) do
                g.player.invulnerable = 999
                g:update(DT, { dash = f == 1 })
                for _, k in ipairs(g.pickups) do torn = torn or k.src == "whale" end
                for _, ev in ipairs(g.events) do torn = torn or (ev.kind == "pickup" and ev.src == "whale") end
            end
            if c.bites > had then t.ok(torn, "meat torn away, bite " .. i) end
            wait(g, Wh.GAP + 0.2)
        end
        t.eq(c.bites, Wh.BITES, "at most " .. Wh.BITES .. " bites a wave")
    end,

    -- The Sardine Run (2026-12-05, the owner: "Do 5 next"; attackers.lua
    -- Attackers.SARDINE).
    ["the Sardine Run: a bait ball streams in and wheels mid-water, above the creature"] = function(t)
        local Sd = require("attackers").SARDINE
        local g = themed(2, "sardines")
        local n, r = g.spec.sardines.n, g.spec.sardines.r
        wait(g, Sd.AT + Sd.IN * 1.9 + 0.3)
        local ball, fry = g.baitball, 0
        t.ok(ball and ball.spawned, "a ball")
        for _, a in ipairs(g.aliens) do
            if a.state == "baitball" then
                fry = fry + 1
                t.ok(math.abs(a.cx - ball.x) <= r + 1 and math.abs(a.cy - ball.y) <= r * Sd.FLAT + 1, "in the ball")
                t.eq(a.slot, nil, "outside the formation")
            end
        end
        t.eq(fry, n, "the whole ball in")
        t.ok(ball.y + r * Sd.FLAT < g.world.zoneTop, "above the creature's zone")
        local x0 = ball.x
        wait(g, 2)
        t.ok(math.abs(g.baitball.x - x0) > 1, "it drifts")
    end,

    ["the Sardine Run: the wave never waits for the ball"] = function(t)
        local Sd = require("attackers").SARDINE
        local g = themed(2, "sardines")
        wait(g, Sd.AT + Sd.IN * 1.9 + 0.3)
        g.budgetLeft = 0
        for i = #g.aliens, 1, -1 do
            local a = g.aliens[i]
            if a.slot then
                if a.slot.occupant == a then a.slot.occupant = nil end
                table.remove(g.aliens, i)
            end
        end
        t.ok(#g.aliens > 0, "the ball still turning")
        wait(g, DT)
        t.eq(g.mode, "waveclear", "the wave over with the formation")
        t.eq(#g.aliens, 0, "the ball gone with it")
    end,

    ["the Sardine Run: a dash through the ball eats a mouthful, and costs nothing"] = function(t)
        local Sd = require("attackers").SARDINE
        local g = themed(2, "sardines")
        wait(g, Sd.AT + Sd.IN * 1.9 + 0.3)
        local ball, p = g.baitball, g.player
        local before = 0
        for _, a in ipairs(g.aliens) do if a.state == "baitball" then before = before + 1 end end
        local life = H.life(g)
        p.invulnerable = 0
        p.x, p.y = ball.x - g.spec.sardines.r - p.w - 10, ball.y - p.h / 2
        g.dashCharges, g.dashRegen, g.dashBuffer = 3, {}, 0
        for f = 1, math.floor(0.35 / DT) do
            g.fireCooldown = math.huge
            g:update(DT, { moveX = 1, dash = f == 1 })
        end
        local after = 0
        for _, a in ipairs(g.aliens) do if a.state == "baitball" then after = after + 1 end end
        t.ok(before - after >= 4, "a mouthful: " .. (before - after))
        t.eq(H.life(g), life, "no health or chitin lost")
    end,

    -- Cold Seep (2026-12-05, the owner: "Do 5 next"; attackers.lua Attackers.SEEP).
    ["Cold Seep: a dash into a column turns up it and carries further, once"] = function(t)
        local Sp = require("attackers").SEEP
        local g = themed(10, "seeps")
        g.aimAssist = false
        wait(g, 0.2)
        t.eq(#g.seeps, g.spec.seeps.n, "its columns")
        local c, p = g.seeps[1], g.player
        local half = Sp.WIDTH * g.world.scale / 2
        p.x, p.y = c.x - half - 40 - p.w / 2, g.world.zoneBottom - p.h
        local x0, y0 = p.x + p.w / 2, p.y + p.h / 2
        g.dashCharges, g.dashRegen, g.dashBuffer = 3, {}, 0
        local rode = false
        for f = 1, math.floor(0.6 / DT) do
            g.player.invulnerable = 0
            g.fireCooldown = math.huge
            g.events = {}
            g:update(DT, (f == 1) and { moveX = 1, dash = true } or {})
            rode = rode or H.hasEvent(g, "seepride")
        end
        local x1, y1 = p.x + p.w / 2, p.y + p.h / 2
        t.ok(rode, "it rode the column")
        t.ok(y0 - y1 > g.stats.dashDistance * 0.9, "carried up: " .. math.floor(y0 - y1) .. " px")
        t.ok(math.abs(x1 - c.x) < half + 45, "up the column, not across it")
        -- A dash from inside, once more: a new dash rides again.
        g.dashCharges, g.dashRegen, g.dashBuffer = 3, {}, 0
        p.x, p.y = c.x - p.w / 2, g.world.zoneBottom - p.h
        g.events = {}
        g:update(DT, { moveX = 1, dash = true })
        t.ok(H.hasEvent(g, "seepride") or p.seepRode, "every dash its own ride")
    end,

    ["Cold Seep: a fish out of its place slows in a column; the formation does not"] = function(t)
        local g = themed(10, "seeps")
        wait(g, 6)
        local c = g.seeps[1]
        local mover
        for _, a in ipairs(g.aliens) do if a.state == "formation" and a.slot then mover = a; break end end
        t.ok(mover, "a fish to move")
        mover.state, mover.cx = "returning", c.x
        g:update(DT, {})
        t.ok(mover.slowT and mover.slowT > 0, "slowed in the column")
        for _, a in ipairs(g.aliens) do
            if a.state == "formation" then t.eq(a.slowT, nil, "the formation not slowed") end
        end
    end,

    -- (The owner, 2026-12-08: "Remove the Ghost Net": no depth's waves are it.)
    ["the Ghost Net is in no depth's pool"] = function(t)
        for s = 1, 3 do
            for _, id in ipairs(Waves.pool(s)) do t.ok(id ~= "ghostnet", "depth " .. s) end
        end
    end,

    -- Ghost Net (2026-12-05, the owner: "Do 5 next"; attackers.lua Attackers.NET).
    ["Ghost Net: it sinks through the water and catches fish, a few, that ride in it"] = function(t)
        local N = require("attackers").NET
        local g = themed(6, "ghostnet")
        wait(g, N.AT + 0.5)
        t.ok(g.net, "a net")
        local y0 = g.net.y
        wait(g, 8)
        t.ok(g.net.y > y0, "sinking")
        local caught = {}
        for _, a in ipairs(g.aliens) do if a.state == "netted" then caught[#caught + 1] = a end end
        t.ok(#caught >= 3, "fish caught: " .. #caught)
        t.ok(#caught <= N.CATCH, "at most " .. N.CATCH)
        local a = caught[1]
        t.ok(a.slot, "still holding its place")
        wait(g, 1)
        if not a.dead and a.state == "netted" then
            t.near(a.cx - g.net.x, a.netDX, 1e-6, "carried with the net")
            t.near(a.cy - g.net.y, a.netDY, 1e-6)
        end
    end,

    ["Ghost Net: it slows the creature; a dash tears a hole that frees the fish there"] = function(t)
        local N = require("attackers").NET
        local g = themed(6, "ghostnet")
        g.aimAssist = false
        wait(g, N.AT + 0.1)
        local net, p = g.net, g.player
        net.y = g.world.bottom - require("attackers").WHALE.FLOOR * g.world.scale - net.h
        net.x0 = net.x
        p.x, p.y = net.x - p.w / 2, g.world.zoneBottom - p.h
        g:update(DT, {})
        t.eq(g.netSlow, N.SLOW, "slowed inside it")
        -- A fish caught right there.
        local fish
        for _, a in ipairs(g.aliens) do if a.slot and a.state == "formation" then fish = a; break end end
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        fish.state, fish.netDX, fish.netDY = "netted", px - net.x, (net.h / 2)
        g.dashCharges, g.dashRegen, g.dashBuffer = 3, {}, 0
        g.events = {}
        g:update(DT, { moveY = -1, dash = true })
        t.ok(#net.holes == 1, "torn")
        t.ok(fish.state ~= "netted", "the fish there freed: " .. tostring(fish.state))
        for _ = 1, math.floor(0.5 / DT) do g.player.invulnerable = 999; g:update(DT, {}) end
        p.x, p.y = net.holes[1].x - p.w / 2, g.world.zoneBottom - p.h
        net.x0, net.t = net.x, 0
        g:update(DT, {})
        t.eq(g.netSlow, nil, "no slow in the hole")
    end,
}
