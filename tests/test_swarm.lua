-- Phase 2: the formation swarm, pickups and kill chains.
local Game = require("game")
local Waves = require("waves")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local Beat = require("beat")
local Swarm = require("swarm")

-- The structured waves (W55, beat.lua): the beat on for fn alone.
local function onBeat(fn)
    local was = Beat.ON
    Beat.ON = true
    local ok, err = pcall(fn)
    Beat.ON = was
    if not ok then error(err, 0) end
end

-- A run at wave n (theme id, or its table's wave), its fish settled in
-- their places, nothing attacking (H.calm: the beat held too).
local function structured(n, id, seed)
    local g = H.started(seed or 1)
    g.player.invulnerable = 999
    g.wave = n
    g.run.themes = { [n] = id }
    g.events = {}
    Swarm.spawnWave(g)
    g.mode = "playing"
    H.settle(g, 20)
    return g
end

-- The next volley, told now: its shooters.
local function volley(g)
    g.beat.timer, g.stageUntil = 0, nil
    g.events = {}
    H.run(g, DT)
    local out = {}
    for _, a in ipairs(g.aliens) do if a.volley then out[#out + 1] = a end end
    return out
end

-- The tell runs out: the pellets the shooters fired.
local function release(g, shooters)
    local set = {}
    for _, a in ipairs(shooters) do set[a] = true end
    H.run(g, Beat.TELL + 2 * DT)
    local out = {}
    for _, b in ipairs(g.bullets) do if b.owner == "alien" and set[b.shooter] then out[#out + 1] = b end end
    return out
end

-- Volleys until one of group comes: its shooters (nil after tries).
local function volleyOf(g, group, tries)
    for _ = 1, tries or 6 do
        local sh = volley(g)
        if g.beat.last and g.beat.last.group == group and #sh > 0 then return sh end
        release(g, sh)
    end
    return nil
end

local function colKey(a) return math.floor(a.slot.x0 / require("waves").COL_PITCH + 0.5) end

return {
    -- A softlock the balance bot found (2026-11-29, the Deepshell at Threat
    -- 10): a diver whose last waypoint counted as reached while it still
    -- headed up and away flew on in a straight line (it only came home out
    -- of the bottom), 38,000 px out of the world, and the wave never ended.
    ["a diving fish that leaves by the side or the top comes home"] = function(t)
        local g = H.startAtWave(4)
        local formed = H.settle(g)
        local a = formed[1]
        a.state, a.wps, a.wp = "diving", {}, 1
        a.cx, a.cy = 40, 120
        a.vx, a.vy = -300, -200                -- up and to the left, no waypoints left
        g.player.invulnerable = 999
        H.run(g, 2)
        t.ok(a.state == "returning" or a.state == "formation", "it came home (" .. a.state .. ")")
        t.ok(a.cx > -200 and a.cy > -200, string.format("it is not lost at %.0f, %.0f", a.cx, a.cy))
    end,

    ["wave 1 flies in and settles into formation"] = function(t)
        local g = H.started(1)
        H.calm(g); g.fireCooldown = math.huge
        H.run(g, 1.5)
        local entering = 0
        for _, a in ipairs(g.aliens) do if a.state == "entering" then entering = entering + 1 end end
        t.ok(entering > 0, "flights are in the air after 1.5s")
        local formed = H.settle(g, 15)
        t.eq(#formed, 24, "all 24 in formation")
        for _, a in ipairs(formed) do
            t.ok(a.cy < Game.ZONE_TOP - 40, "formation sits well above the player")
        end
    end,

    ["the formation sways and breathes"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local a = formed[1]
        local xs = {}
        for i = 1, 8 do H.run(g, 0.5); xs[i] = a.cx end
        local lo, hi = math.huge, -math.huge
        for _, x in ipairs(xs) do lo = math.min(lo, x); hi = math.max(hi, x) end
        t.ok(hi - lo > 10, "an enemy in formation drifts sideways (" .. (hi - lo) .. " px)")
    end,

    ["anchors warp in and cannot be shot mid-warp"] = function(t)
        local g = H.startAtWave(3)
        H.calm(g); g.fireCooldown = math.huge
        H.run(g, 0.55)
        local warping
        for _, a in ipairs(g.aliens) do if a.state == "warping" then warping = a; break end end
        t.ok(warping, "a plated enemy is warping in at 0.55s")
        t.eq(warping.type, "plated")
        H.shootAt(g, warping); g:update(DT, {})
        t.near(warping.hp, Game.ENEMY_TYPES.plated.hp * Waves.hpScale(3), 1e-9, "shots pass through a warp")
        H.run(g, Game.WARP_TIME + 0.1)
        t.eq(warping.state, "formation", "solid after the warp")
    end,

    ["dives go out as schools: a leader and its row-mates in a line"] = function(t)
        local g = H.started(1)
        H.settle(g)
        g.diveTimer = 0                                   -- the next tick sends a school
        g:update(DT, {})
        local school, leader = {}, nil
        for _, a in ipairs(g.aliens) do
            if a.school then
                school[#school + 1] = a
                if not a.leader then leader = a end
            end
        end
        t.eq(#school, g.spec.school, "a full school")
        t.ok(leader, "one leader")
        for _, a in ipairs(school) do
            t.eq(a.school, leader.school)
            t.eq(a.slot.row, leader.slot.row, "row-mates")
        end
        H.run(g, 1.0)
        for _, a in ipairs(school) do
            if a.leader and a.wps then
                local mine, his = a.wps[#a.wps], leader.diveWps[#leader.diveWps]
                t.eq(mine[2], his[2], "a follower flies its leader's path out")
            end
        end
        -- Strung out in a line: each launched one gap after the next.
        local launched = 0
        for _, a in ipairs(school) do
            if a.state == "diving" or a.state == "returning" then launched = launched + 1 end
        end
        t.eq(launched, #school, "the whole school is out")
    end,

    ["schools keep coming: no cap on how many hunt at once"] = function(t)
        local g = H.started(1)
        H.settle(g)
        g.diveTimer = 0
        g:update(DT, {})
        g.diveTimer = 0
        g:update(DT, {})
        local ids, n = {}, 0
        for _, a in ipairs(g.aliens) do
            if a.school and not ids[a.school] then ids[a.school] = true; n = n + 1 end
        end
        t.eq(n, 2, "a second school goes out while the first still hunts")
    end,

    ["a dive swoops at the ship, exits and returns to its slot"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local a = formed[5]
        a.state, a.windup = "windup", 0
        local reachedZone, sawReturn = false, false
        for _ = 1, math.floor(12 / DT) do
            g:update(DT, {})
            if a.cy > Game.ZONE_TOP then reachedZone = true end
            if a.state == "returning" then sawReturn = true end
            if sawReturn and a.state == "formation" then break end
            if not H.contains(g.aliens, a) then break end          -- rammed the ship
        end
        t.ok(reachedZone, "the dive reached the player's zone")
        if H.contains(g.aliens, a) then
            t.ok(sawReturn, "it came back from the top")
            t.eq(a.state, "formation", "and settled back into its slot")
        end
    end,

    ["empty slots are refilled while the budget lasts"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        -- (24 slots in wave 1's top formation; the budget as the Threat's fish thin it: waves.lua Waves.thin)
        local spare = math.floor(require("waves").build(1).budget * require("threat").fishFactor(0) + 0.5) - 24
        t.eq(g.budgetLeft, spare)
        -- The flanks' fish are held for their pulses: the top refills from the rest.
        local held = 0
        for _, p in ipairs(g.pulses) do held = held + p.size end
        local sent = math.min(4, spare - held)
        t.ok(sent > 0, "some budget for the top")
        for i = 1, 4 do H.shootDead(g, formed[i]); g:update(DT, {}) end
        H.run(g, 1.5)
        t.eq(g.budgetLeft, spare - sent, "reinforcements dispatched")
        local occupied = 0
        for _, slot in ipairs(g.slots) do if slot.occupant then occupied = occupied + 1 end end
        t.eq(occupied, 20 + sent, "the refilled slots are claimed again")
    end,

    -- A strong build empties a deep formation faster than 4 fish a beat could
    -- refill it (deep waves took 45 s at the least): a beat sends half the gap.
    ["a thinned deep swarm refills half its gap at once, in flights from both sides"] = function(t)
        local g = H.startAtWave(9)
        H.settle(g)
        local before, gone = g.budgetLeft, 0
        for i = #g.aliens, 1, -1 do
            local a = g.aliens[i]
            if gone < 40 and a.slot then a.slot.occupant = nil; table.remove(g.aliens, i); gone = gone + 1 end
        end
        g.reinforceTimer = 0
        local wt = g.waveTime
        g:update(DT, {})
        t.eq(before - g.budgetLeft, 20, "half the 40-slot gap flies in at one beat")
        local sides, flyers = {}, 0
        for _, a in ipairs(g.aliens) do
            if a.launchAt and a.launchAt >= wt and a.entry ~= "warp" then flyers = flyers + 1; sides[a.side] = true end
        end
        t.ok(flyers > 8, "more flyers than one flight holds (" .. flyers .. ")")
        t.ok(sides[1] and sides[-1], "split into flights from both sides")
    end,

    ["the wave ends when the budget is spent and the swarm is gone"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        g.budgetLeft = 0
        for i = 1, #formed - 1 do H.shootDead(g, formed[i]) end
        g:update(DT, {})
        t.eq(g.mode, "playing", "one enemy left")
        H.shootDead(g, formed[#formed]); g:update(DT, {})
        t.eq(g.mode, "waveclear")
        t.ok(H.hasEvent(g, "wave"), "wave event")
    end,

    ["a sniper telegraphs, then fires at where the ship was"] = function(t)
        local g = H.startAtWave(4)
        H.settle(g)
        local p = g.player
        p.x = 200
        g.snipeTimer = 0
        g:update(DT, {})
        local e = H.hasEvent(g, "snipercharge")
        t.ok(e, "a sniper starts charging")
        local aimX, aimY = e.aimX, e.aimY
        local sniper
        for _, a in ipairs(g.aliens) do if a.charge then sniper = a end end
        t.ok(sniper, "the sniper holds its charge")
        p.x = 700                                       -- dodge; the aim stays locked
        local bolt
        for _ = 1, math.ceil(Game.SNIPER_CHARGE / DT) + 2 do
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do if b.kind == "bolt" then bolt = b end end
            if bolt then break end
        end
        t.ok(bolt, "a bolt was fired")
        local dx, dy = aimX - sniper.cx, aimY - sniper.cy
        local len = math.sqrt(dx * dx + dy * dy)
        local speed = math.sqrt(bolt.vx ^ 2 + bolt.vy ^ 2)
        t.near(bolt.vx / speed, dx / len, 0.02, "aimed at the locked point (x)")
        t.near(bolt.vy / speed, dy / len, 0.02, "aimed at the locked point (y)")
    end,

    ["a mothership crosses, and pays out when shot down"] = function(t)
        local g = H.startAtWave(3)
        H.settle(g)
        g.motherAt = g.waveTime
        g:update(DT, {})
        t.ok(H.hasEvent(g, "mothership"), "mothership event")
        local m
        for _, a in ipairs(g.aliens) do if a.type == "mothership" then m = a end end
        t.ok(m and m.state == "cruise", "it cruises")
        H.run(g, 1.0)
        local meatBefore = #g.pickups
        local hits = math.ceil(m.hp)
        for _ = 1, hits do H.shootAt(g, m); g:update(DT, {}) end
        t.ok(not H.contains(g.aliens, m), "destroyed after its health in hits (" .. hits .. ")")
        t.ok(#g.pickups >= meatBefore + 8, "dropped a meat jackpot")
    end,

    ["an untouched mothership leaves without blocking the wave"] = function(t)
        local g = H.startAtWave(3)
        H.settle(g)
        g.motherAt = g.waveTime
        g:update(DT, {})
        local gone = false
        for _ = 1, math.floor(14 / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "mothergone") then gone = true; break end
        end
        t.ok(gone, "it flew off the far side")
    end,

    ["swimming through meat eats it; missed meat sinks away"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        g.pickups = {
            { kind = "meat", cx = px, cy = py, vx = 0, vy = 0, t = 0, phase = 0 },
            { kind = "meat", cx = 60, cy = 700, vx = 0, vy = 60, t = 0, phase = 0 },
        }
        g:update(DT, {})
        t.eq(g.meat, 1, "collected")
        t.ok(H.hasEvent(g, "pickup"), "pickup event")
        H.run(g, 1.0)
        t.eq(#g.pickups, 0, "the far piece sank off screen")
        t.eq(g.meat, 1)
    end,

    ["a chitin shard heals, or is eaten as meat at full health"] = function(t)
        local g = H.started(1)
        H.calm(g)
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        g.hp = g.stats.hpMax - 5
        g.pickups = { { kind = "shield", cx = px, cy = py, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.eq(g.hp, g.stats.hpMax, "healed, never past the most")
        t.ok(H.hasEvent(g, "shieldup"), "shieldup event")
        g.pickups = { { kind = "shield", cx = px, cy = py, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.eq(g.hp, g.stats.hpMax, "never above the most")
        t.eq(g.meat, Game.SPARE_SHARD_MEAT, "a spare shard is eaten as meat")
    end,

    ["the creature can still eat meat between waves"] = function(t)
        local g = H.started(1)
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        local p = g.player
        local x0 = p.x
        g.pickups = { { kind = "meat", cx = x0 - 120, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
        H.run(g, 0.6, { moveX = -1 })
        t.ok(p.x < x0, "the ship moves during the clear")
        t.eq(g.meat, 1, "and eats meat")
    end,

    ["kill chains raise the multiplier and lapse after the window"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local comboAt
        for i = 1, 6 do
            H.shootDead(g, formed[i]); g:update(DT, {})
            if H.hasEvent(g, "combo") then comboAt = i end
        end
        t.eq(g.chain, 6)
        t.eq(comboAt, 5, "the 5th kill reaches x1.5")
        t.eq(g:comboMultiplier(), 1.5)
        H.run(g, Game.CHAIN_WINDOW + 0.1)
        t.eq(g.chain, 0, "the chain lapses")
        t.eq(g:comboMultiplier(), 1)
    end,

    ["losing a shield ends the chain"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        for i = 1, 3 do H.shootDead(g, formed[i]); g:update(DT, {}) end
        t.eq(g.chain, 3)
        H.shootPlayer(g); g:update(DT, {})
        t.eq(g.chain, 0)
    end,

    -- The Moray's Jaw refills a flat share a kill (the owner's pick,
    -- 2026-12-02: the chain had paid 89% of its strikes in a thick school);
    -- the Eel's gorge still refills by the chain's multiple.
    ["chains multiply score and the Eel's charge; the Moray's charge is flat"] = function(t)
        for _, c in ipairs({ "moray", "harpoon_eel" }) do
            local g = H.started(1, c)
            g.stats.jawRegen = 0              -- (the timed regrowth aside: kills alone)
            local formed = H.settle(g)
            for i = 1, 4 do H.shootDead(g, formed[i]); g:update(DT, {}) end
            local score4, charge4 = g.score, g.bombCharge
            H.shootDead(g, formed[5]); g:update(DT, {})       -- 5th kill: x1.5
            t.eq(g.score - score4, 75, c .. ": a 50-point drone scores 75 at x1.5")
            local per = (c == "moray") and 1 or 1.5
            t.near(g.bombCharge - charge4, per / g.stats.bombKills, 1e-9, c .. "'s charge")
        end
    end,
    -- Stragglers (2026-12-04): a lone fish holding its place, the budget
    -- spent, comes for the creature after Swarm.STRAGGLE.WAIT s.
    ["a few fish left holding their places come for the creature"] = function(t)
        local Swarm = require("swarm")
        local g = H.startAtWave(4)
        H.settle(g)
        local keep
        for _, a in ipairs(g.aliens) do
            if a.state == "formation" and a.slot and a.slot.zone == "left" then keep = a; break end
        end
        keep = keep or g.aliens[1]
        g.aliens, g.bullets = { keep }, {}
        g.budgetLeft = 0
        g.fireCooldown = math.huge
        H.run(g, Swarm.STRAGGLE.WAIT - 1)
        t.eq(keep.state, "formation", "it waits a while")
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local d0 = math.sqrt((keep.cx - px) ^ 2 + (keep.cy - py) ^ 2)
        g.player.invulnerable = 999
        H.run(g, 2.5)
        t.eq(keep.state, "crawling", "then comes")
        local d1 = math.sqrt((keep.cx - px) ^ 2 + (keep.cy - py) ^ 2)
        t.ok(d1 < d0, "closer: " .. math.floor(d0) .. " to " .. math.floor(d1))
    end,
    -- The pacing proposal's switches (W5, 2026-12-05): STILL off counts
    -- while another fish is on the move; SHARE raises the count with the
    -- wave's places. The owner's pick (A2): STILL off, WAIT 2, SHARE 0.1, CRAWL 220.
    ["stragglers: STILL off counts while a fish is on the move; SHARE raises the count"] = function(t)
        local Swarm = require("swarm")
        local G = Swarm.STRAGGLE
        t.eq(G.STILL, false, "the owner's pick: the clock counts while fish move")
        t.near(G.SHARE, 0.1, 1e-9, "the owner's pick: up to a tenth of the wave")
        t.eq(G.WAIT, 2); t.eq(G.CRAWL, 220)
        local function scene(n)
            local g = H.startAtWave(4)
            local formed = H.settle(g)
            local keep = {}
            for i = 1, n do keep[i] = formed[i] end
            g.aliens, g.bullets = keep, {}
            g.budgetLeft = 0
            g.fireCooldown = math.huge
            g.player.invulnerable = 999
            return g, keep
        end
        local was = { STILL = G.STILL, SHARE = G.SHARE }
        local ok, err = pcall(function()
            G.STILL, G.SHARE = true, 0                       -- (the rule as first built)
            -- One fish crawling at the creature, one holding its place.
            local g, keep = scene(2)
            keep[2].state, keep[2].crawl = "crawling", 1    -- (slow: still on its way)
            H.run(g, G.WAIT + 1)
            t.eq(keep[1].state, "formation", "as built: a fish on the move restarts the clock")
            G.STILL = false
            g, keep = scene(2)
            keep[2].state, keep[2].crawl = "crawling", 1
            H.run(g, G.WAIT + 1)
            t.eq(keep[1].state, "crawling", "STILL off: the one holding its place comes")
            -- Five left: more than N, so they hold, unless SHARE counts them.
            G.STILL = true
            g, keep = scene(5)
            H.run(g, G.WAIT + 1)
            t.eq(keep[1].state, "formation", "five left, N " .. G.N .. ": they hold")
            G.SHARE = 5 / #g.slots + 1e-6
            g, keep = scene(5)
            H.run(g, G.WAIT + 1)
            t.eq(keep[1].state, "crawling", "SHARE counting five: they come")
        end)
        G.STILL, G.SHARE = was.STILL, was.SHARE
        if not ok then error(err, 0) end
    end,

    -- W55 (the owner, 2026-12-07: "the attack patterns for later waves should
    -- be more structured"; "too much chaos to read"): beat.lua.
    ["on the beat the top fires a curtain, told by aim lines first, every column but its gap"] = function(t)
        onBeat(function()
            local g = structured(9)
            t.ok(g.spec.beat, "wave 9 is on the beat")
            local sh = volley(g)
            t.eq(g.beat.last.group, "top"); t.eq(g.beat.last.pattern, "gap")
            t.ok(#sh >= Beat.MIN, "a volley: " .. #sh .. " shooters")
            local tell = H.hasEvent(g, "snipercharge")
            t.ok(tell and tell.volley == "top", "one cue for the volley")
            local open, cols = {}, {}
            for _, k in ipairs(g.beat.last.open) do open[k] = true end
            t.eq(#g.beat.last.open, Beat.GAP, "a gap of " .. Beat.GAP .. " columns")
            for _, a in ipairs(sh) do
                t.near(a.charge, Beat.TELL, 1e-9, "told TELL s ahead")
                t.near(a.aimX, a.cx, 1e-6); t.ok(a.aimY > a.cy, "its line straight down")
                t.ok(not open[colKey(a)], "none fires in the gap")
                t.ok(not cols[colKey(a)], "one a column")
                cols[colKey(a)] = true
            end
            local pellets = release(g, sh)
            t.eq(#pellets, 2 * #sh, "a pair a column")
            for _, b in ipairs(pellets) do
                t.near(b.vx, 0, 1e-6); t.ok(b.vy > 0, "straight down")
            end
            for _, a in ipairs(sh) do t.eq(a.charge, nil, "spent") end
        end)
    end,

    ["volleys keep their gap: it moves STEP columns a volley, inside the formation; a half the other half next"] = function(t)
        onBeat(function()
            local g = structured(9, nil, 2)
            local lastGap, lastHalf, gaps, halves = nil, nil, 0, 0
            for _ = 1, 16 do
                local sh = volley(g)
                local L = g.beat.last
                if L.group == "top" then
                    local keys, lo, hi = {}, math.huge, -math.huge
                    for _, a in ipairs(g.aliens) do
                        if a.slot and a.slot.zone == "top" and a.state == "formation" then
                            lo, hi = math.min(lo, colKey(a)), math.max(hi, colKey(a))
                        end
                    end
                    local open = L.open
                    table.sort(open)
                    if L.pattern == "gap" then
                        gaps = gaps + 1
                        t.eq(#open, Beat.GAP)
                        t.eq(open[#open] - open[1], Beat.GAP - 1, "side by side")
                        t.ok(open[1] >= lo and open[#open] <= hi, "inside the formation")
                        if lastGap then t.ok(math.abs(open[1] - lastGap) <= Beat.STEP, "it moves at most STEP") end
                        if lastGap then t.ok(open[1] ~= lastGap, "it moves") end
                        lastGap = open[1]
                    else
                        halves = halves + 1
                        local side = (colKey(sh[1]) <= (lo + hi) / 2) and -1 or 1
                        for _, a in ipairs(sh) do t.eq((colKey(a) <= (lo + hi) / 2) and -1 or 1, side, "one half") end
                        if lastHalf then t.eq(side, -lastHalf, "the other half the next time") end
                        lastHalf = side
                    end
                end
                release(g, sh)
            end
            t.ok(gaps >= 2 and halves >= 2, "both patterns in turn: " .. gaps .. " gaps, " .. halves .. " halves")
        end)
    end,

    ["the walls fire across at once, but a gap of rows at the same height on both"] = function(t)
        onBeat(function()
            local g = structured(10, "pack")
            local sh = volleyOf(g, "walls")
            t.ok(sh, "the walls' turn comes")
            local gap0 = g.beat.wallGap
            local zones = {}
            for _, a in ipairs(sh) do
                local z = a.slot.zone
                t.ok(z == "left" or z == "right", "a wall's fish")
                zones[z] = true
                t.ok(a.slot.row < gap0 or a.slot.row >= gap0 + Beat.GAP, "none in the gap's rows")
                t.ok((z == "left") == (a.aimX > a.cx), "its line across, inward")
            end
            t.ok(zones.left and zones.right, "both walls at once")
            local pellets = release(g, sh)
            t.eq(#pellets, 2 * #sh)
            for _, b in ipairs(pellets) do t.near(b.vy, 0, 1e-6, "straight across") end
        end)
    end,

    ["the Ring fires in at its middle, but an arc to swim out through"] = function(t)
        onBeat(function()
            local g = structured(9, "ring")
            local sh = volleyOf(g, "ring")
            t.ok(sh, "the ring's turn comes")
            local f = g.formation
            for _, a in ipairs(sh) do
                local mx, my = f.rx - a.cx, f.ry - a.cy
                local ax, ay = a.aimX - a.cx, a.aimY - a.cy
                local dot = (mx * ax + my * ay) / math.sqrt((mx * mx + my * my) * (ax * ax + ay * ay))
                t.ok(dot > 0.99, "its line at the middle")
                local ang = math.atan2(a.cy - f.ry, a.cx - f.rx)
                local d = (ang - g.beat.arc + math.pi) % (2 * math.pi) - math.pi
                t.ok(math.abs(d) > Beat.ARC / 2, "none in the silent arc")
            end
            t.eq(#release(g, sh), #sh, "a pellet each")
        end)
    end,

    ["a Conga's heads fire together on the beat, at where the creature was"] = function(t)
        onBeat(function()
            local g = structured(6, "conga")
            local px, py = g.player.x + g.player.w / 2, g.player.y + g.player.h / 2
            local sh = volleyOf(g, "conga", 8)
            t.ok(sh and #sh >= 1, "the heads' turn comes")
            px, py = g.player.x + g.player.w / 2, g.player.y + g.player.h / 2
            for _, a in ipairs(sh) do
                t.eq(a.state, "conga"); t.eq(a.pred, nil, "a head")
                t.near(a.volley.aimX, px, 1e-6); t.near(a.volley.aimY, py, 1e-6)
            end
            t.eq(#release(g, sh), #sh)
        end)
    end,

    ["Battle Lines fire a line at a time, the front line first, and the lines slide each the other way"] = function(t)
        onBeat(function()
            local g = structured(6, "lines")
            t.ok(g.spec.volleyRows)
            local order = {}
            for _ = 1, 8 do
                local sh = volley(g)
                if g.beat.last.group == "top" then
                    local line = sh[1].slot.line
                    for _, a in ipairs(sh) do t.eq(a.slot.line, line, "one line") end
                    order[#order + 1] = line
                end
                release(g, sh)
            end
            t.ok(#order >= 3, "three lines' volleys")
            t.eq(order[1], 3, "the front line first"); t.eq(order[2], 2); t.eq(order[3], 1)
            -- The slide: a slot of the first line and one of the second.
            local s1, s2
            for _, s in ipairs(g.slots) do
                if s.line == 1 and not s1 then s1 = s end
                if s.line == 2 and not s2 then s2 = s end
            end
            local f, L = g.formation, Swarm.LINES
            f.t = 0
            local a1, a2 = Swarm.slotPos(g, s1), Swarm.slotPos(g, s2)
            f.t = math.pi / 2 / L.RATE
            local b1, b2 = Swarm.slotPos(g, s1), Swarm.slotPos(g, s2)
            t.ok((b1 - a1) * (b2 - a2) < 0, "the other way")
        end)
    end,

    ["Sweeping Columns cross one at a time, wall to wall, told by a whoosh; level with the gap, it passes"] = function(t)
        local C = Swarm.COLUMNS
        for _, n in ipairs({ 2, 3 }) do
            for tt = 0, 80, 0.05 do
                local crossing = 0
                for c = 1, n do
                    local _, x = Swarm.columnPhase(tt, c, n)
                    if x then crossing = crossing + 1 end
                end
                t.ok(crossing <= 1, "one crossing at a time")
            end
        end
        onBeat(function()
            for _, level in ipairs({ true, false }) do
                local g = structured(6, "columns")
                g.budgetLeft = 0                                 -- (no more flying in)
                local W, f = g.world, g.formation
                f.t, f.warned = 0, nil                           -- (the columns' clock from the start)
                -- Column 1 on its wall till its first turn, then across.
                local col1 = {}
                for _, a in ipairs(g.aliens) do
                    if a.slot and a.slot.zone == "column" and a.slot.col == 1 then col1[#col1 + 1] = a end
                end
                t.ok(#col1 > 4, "column 1 formed")
                -- The creature mid-water, level with column 1's gap, or not.
                local by = require("waves").THEMES.columns.by[2].columns
                local k = g.spec.scale
                local g0 = math.floor(by.gaps[1] * k + 0.5)
                local gapRows = math.max(1, math.floor(by.gap * k + 0.5))
                local row = level and (g0 + (gapRows - 1) / 2) or (g0 + gapRows + 3)
                local _, y = Swarm.columnPos(g, { zone = "column", col = 1, row = row, count = col1[1].slot.count, cols = 2 })
                local p = g.player
                p.x, p.y = (W.left + W.right) / 2 - p.w / 2, y - p.h / 2
                local warned
                while f.t < C.FIRST + 0.2 do
                    H.run(g, DT)
                    p.invulnerable = 999
                    local e = H.hasEvent(g, "sweepwarn")             -- (a tick's events)
                    if e and e.column == 1 then warned = f.t end
                end
                t.ok(warned and warned >= C.FIRST - C.WARN - 1e-6 and warned < C.FIRST, "the whoosh before it crosses")
                local x0 = col1[1].cx
                p.invulnerable, p.dashSafe = 0, 0
                local life = H.life(g)
                while f.t < C.FIRST + C.CROSS + 0.1 do
                    H.run(g, DT)
                    p.x, p.y = (W.left + W.right) / 2 - p.w / 2, y - p.h / 2
                    if H.life(g) < life then break end
                end
                if level then
                    t.eq(H.life(g), life, "level with the gap: it passes")
                    local alive
                    for _, a in ipairs(col1) do if not a.dead then alive = a end end
                    t.ok(alive and math.abs(alive.cx - x0) > (W.right - W.left) * 0.6, "wall to wall")
                else
                    t.ok(H.life(g) < life, "off the gap: it hits")
                end
            end
        end)
    end,

    ["on the beat: schools out at most SCHOOLS, a special waits its turn, none in a volley's tell"] = function(t)
        onBeat(function()
            local g = structured(9, nil, 3)
            for _, k in ipairs({ "diveTimer", "lobTimer", "pulseTimer", "beamTimer", "ambushTimer", "sweepTimer", "rayTimer",
                                 "chainJellyTimer", "coilTimer", "mineTimer", "hookTimer", "snipeTimer" }) do
                g[k] = 0.5
            end
            g.beat = nil
            g.events = {}
            local SPECIAL = { lobthrow = true, pulsecharge = true, beamcharge = true, ambushrise = true, raycharge = true,
                              chaindrift = true, coilrear = true, minedrift = true }
            local seen, starts, tells, most, time = 0, {}, {}, 0, 0
            for _ = 1, math.floor(25 / DT) do
                g.player.invulnerable = 999
                H.run(g, DT)
                time = time + DT
                most = math.max(most, Beat.schoolsOut(g))
                for i = seen + 1, #g.events do
                    local e = g.events[i]
                    if SPECIAL[e.kind] or (e.kind == "snipercharge" and not e.volley) or (e.kind == "sweepwarn" and not e.column) then
                        starts[#starts + 1] = time
                    elseif e.kind == "snipercharge" and e.volley then
                        tells[#tells + 1] = time
                    end
                end
                seen = #g.events
                if g.mode ~= "playing" then break end
            end
            t.ok(most >= 1 and most <= Beat.SCHOOLS, "schools out at most " .. Beat.SCHOOLS .. " (" .. most .. ")")
            t.ok(#starts >= 3, "specials go: " .. #starts)
            t.ok(#tells >= 3, "volleys go: " .. #tells)
            for i = 2, #starts do t.ok(starts[i] - starts[i - 1] >= Beat.STAGE - 1e-6, "one on the stage at a time") end
            for _, v in ipairs(tells) do
                for _, s in ipairs(starts) do t.ok(s < v - 1e-6 or s >= v + Beat.TELL + 0.3 - 1e-6, "none in a volley's tell") end
            end
        end)
    end,

    ["endless waves play on the beat too: a deep wave's volley"] = function(t)
        onBeat(function()
            for _, id in ipairs({ "lines", "columns", "ring" }) do
                local g = structured(14, id)
                t.ok(g.spec.beat and g.spec.theme == id, id .. " at wave 14, on the beat")
                local sh = volley(g)
                t.ok(#sh >= Beat.MIN, id .. ": a volley")
                t.ok(#release(g, sh) >= #sh, id .. ": its pellets")
            end
        end)
    end,
}
