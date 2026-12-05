-- The pace log (pacelog.lua; 2026-12-05, the owner: pacing and balance
-- measurement tools): each wave's time and where it went, written for the
-- playtests' report.
local PaceLog = require("pacelog")
local Game = require("game")
local Swarm = require("swarm")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fakeState(wave)
    return { wave = wave or 3, run = {}, spec = { theme = "" } }
end

return {
    ["a wave's record: its time, the tail after its last fish, the waiting on spawns, the longest stretch without a kill"] = function(t)
        local s = fakeState(3)
        PaceLog.startWave(s)
        local w = s.run.paceCur
        t.ok(w and s.run.waves[1] == w, "begun")
        for _ = 1, 10 do PaceLog.tick(s, 0.5, { budgetLeft = 4, thin = true }) end     -- 5 s, thin, fish to come
        PaceLog.kill(s, {})
        for _ = 1, 6 do PaceLog.tick(s, 0.5, { budgetLeft = 0 }) end                   -- 3 s of tail
        PaceLog.kill(s, {})
        t.near(w.time, 8, 1e-9)
        t.near(w.wait, 5, 1e-9, "waiting on spawns")
        t.near(w.tail, 3, 1e-9, "the tail")
        t.near(w.maxGap, 5, 1e-9, "the longest without a kill")
        t.eq(w.kills, 2)
        PaceLog.endWave(s, "cleared")
        t.eq(w.result, "cleared")
        t.eq(s.run.paceCur, nil)
        -- A boss fight is its own record; its time is no tail.
        PaceLog.startBoss(s, "jelly")
        PaceLog.tick(s, 1, { budgetLeft = 0, boss = true })
        t.eq(s.run.waves[2].theme, "boss")
        t.eq(s.run.waves[2].boss, "jelly")
        t.near(s.run.waves[2].tail, 0, 1e-9)
    end,

    ["what cost a layer, what met it untouchable, and the rest it counts"] = function(t)
        local s = fakeState()
        PaceLog.startWave(s)
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.hit(s, "fatal", { kind = "shot", who = "sniper" })
        PaceLog.hit(s, "untouchable: dashing", { kind = "shot", who = "drone" })
        PaceLog.hit(s, "the graft's bell", { kind = "shot", who = "drone" })
        local w = s.run.paceCur
        t.eq(w.layers, 3)
        t.eq(w.passes, 1)
        t.eq(w.hits["ram:diver"], 2)
        t.eq(w.hits["shot:sniper"], 1)
        PaceLog.dash(s); PaceLog.dash(s)
        PaceLog.dealt(s, 12.5); PaceLog.mended(s, 4); PaceLog.blocked(s); PaceLog.warded(s, 2)
        t.eq(w.dashes, 2); t.near(w.dealt, 12.5, 1e-9); t.near(w.mended, 4, 1e-9); t.eq(w.blocked, 1); t.near(w.warded, 2, 1e-9)
        -- A champion's fight, from its arrival.
        PaceLog.tick(s, 2, { budgetLeft = 3 })
        local champ = { champion = "bellwether", paceT0 = PaceLog.now(s) }
        PaceLog.tick(s, 7, { budgetLeft = 3 })
        PaceLog.kill(s, champ)
        t.near(w.champ, 7, 1e-9)
        -- Nothing is kept between waves, or without a run.
        PaceLog.endWave(s, "cleared")
        PaceLog.dash(s)
        t.eq(w.dashes, 2)
        PaceLog.dash({})
    end,

    ["written as CSV and read back, and summed up in the report"] = function(t)
        local s = fakeState(2)
        PaceLog.startWave(s)
        PaceLog.tick(s, 30, { budgetLeft = 0 })
        PaceLog.kill(s, {})
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.endWave(s, "cleared")
        s.wave = 3
        s.spec.theme = "ring"
        PaceLog.startWave(s)
        PaceLog.tick(s, 40, { budgetLeft = 2 })
        PaceLog.endWave(s, "died")
        local meta = { date = "2026-12-05 10:00", build = "dev", seed = 7, creature = "spitfin", threat = 2 }
        local rows = PaceLog.waveRows(s.run, meta)
        t.eq(#rows, 2)
        t.eq(#PaceLog.waveRows(s.run, meta, 2), 1, "from a record on: no wave twice")
        local back = PaceLog.parse(PaceLog.header() .. "\n" .. table.concat(rows, "\n"))
        t.eq(#back, 2)
        t.eq(back[1].wave, 2); t.near(back[1].time, 30, 1e-9); t.eq(back[1].hits, "ram:diver=1"); t.eq(back[1].creature, "spitfin")
        t.eq(back[2].theme, "ring"); t.eq(back[2].result, "died")
        meta.result, meta.wave, meta.time, meta.kills, meta.cause, meta.cards, meta.endless = "dead", 3, 70, 1, "ram:diver", 4, ""
        local runs = PaceLog.parse(PaceLog.runHeader() .. "\n" .. PaceLog.runRow(s.run, meta))
        t.eq(runs[1].layers, 1)
        local report = table.concat(PaceLog.report(back, runs), "\n")
        t.ok(report:find("1 runs, 2 waves", 1, true), "the counts")
        t.ok(report:find("| 2 | 1 | 30 s |", 1, true), "wave 2's row")
        t.ok(report:find("ring: 1 waves", 1, true), "the theme")
        t.ok(report:find("ram:diver: 1", 1, true), "what cost layers")
        t.ok(#PaceLog.table(s.run) == 4, "lastrun.txt's table: a header, columns and a line a wave")
        t.ok(PaceLog.report({}, {}), "an empty log reports")
    end,

    ["a real run keeps a record a wave: begun with its fish, kills counted, ended on the clear"] = function(t)
        local g = H.started(1)
        local w = g.run.paceCur
        t.ok(w and w.wave == 1, "wave 1 begun")
        H.run(g, 2)
        t.ok(w.time > 1.5, "its time runs while it plays")
        H.run(g, 4)
        local before = w.kills
        local shot = false
        for _, a in ipairs(g.aliens) do
            if a.state ~= "queued" and a.state ~= "warping" and not a.dead then H.shootDead(g, a); shot = true; break end
        end
        t.ok(shot, "a fish to shoot")
        g.player.invulnerable = 999
        g:update(DT, {})
        t.ok(w.kills > before, "a kill counted")
        -- The wave cleared.
        g.budgetLeft, g.aliens = 0, {}
        g.player.invulnerable = 999
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        t.eq(w.result, "cleared")
        t.eq(g.run.paceCur, nil)
    end,

    ["a glob glancing off a Shieldback's shell is counted"] = function(t)
        local g = H.started(1)
        g.wave = 6
        g.run.themes = { [6] = "shieldwall" }
        Swarm.spawnWave(g)
        g.mode = "playing"
        H.run(g, 6)
        local a
        for _, x in ipairs(g.aliens) do if x.type == "shieldback" and x.state == "formation" then a = x; break end end
        t.ok(a, "a Shieldback formed up")
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local x, y = a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2
        local dx, dy = a.cx - x, a.cy - y
        local d = math.sqrt(dx * dx + dy * dy)
        g.bullets = { { x = a.cx - dx / d * 6 - 3, y = a.cy - dy / d * 6 - 3, w = 6, h = 6, owner = "player",
            vx = dx / d * 600, vy = dy / d * 600, damage = 1 } }
        local blocked = g.run.paceCur.blocked
        g.player.invulnerable = 999; g.fireCooldown = math.huge
        g:update(DT, {})
        t.eq(g.run.paceCur.blocked, blocked + 1)
    end,

    ["a death ends the wave's record as died"] = function(t)
        local g = H.started(1)
        local w = g.run.paceCur
        for _ = 1, 600 do
            g.player.invulnerable, g.player.dashSafe = 0, 0
            H.shootPlayer(g)
            g:update(DT, {})
            if g.mode ~= "playing" then break end
        end
        t.eq(g.mode, "gameover", "shot until it died")
        t.eq(w.result, "died")
        t.ok(w.layers >= 1, "the layers counted")
    end,
}
