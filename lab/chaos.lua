-- Reef Reaper -- the lab's chaos step (`lovec lab chaos`; W55, the owner,
-- 2026-12-07, after playtests: the later waves "feel arbitrary, like you're
-- just dashing around waiting for enemies to die"; what most causes it, their
-- pick: "too much chaos to read"). How much is going on in a wave, and what it
-- costs a player:
--   * each wave from FROM to TO, its theme as a run draws it (the run's own
--     stream, game.lua: Waves.drawThemes from seed * 17 + 3), with the
--     ladder's mid build there (its cards and levels: ladder.json; without it,
--     the levels' stat buffs alone), at Threat threat;
--   * played whole by lab/beginner.lua's player model at skill (practised by
--     default), its health and chitin topped up every tick so every wave
--     plays out (what it lost is counted, not kept).
-- Measured a wave: its length; the enemy shots on screen each tick (the
-- mean, the peak and the share of time with more than MANY); the shots fired
-- a second; the fish swimming free (out of their places: diving, rushing,
-- crawling; the mean and the peak); the hits it took and the health and
-- chitin they cost, a minute; what touched it while a dash kept it
-- untouchable (game.lua's run log: "untouchable: dashing"), a minute; its
-- dashes a second; the kills a second.
-- Deterministic: a fixed seed per run. A yardstick to compare the game with
-- itself before and after a change, not a person.

local C = {}

C.FROM, C.TO = 5, 12
C.CAP = 240                                      -- s of game time before a wave is called stuck
C.MANY = 20                                      -- the "more than N shots on screen" line

local HELD = { formation = true, queued = true, warping = true, windup = true, conga = false }

-- One wave. Returns its row.
function C.wave(creature, w, build, seed, skill, threat)
    local P, Bg, Waves, RNG = require("pace"), require("beginner"), require("waves"), require("rng")
    local themes = Waves.drawThemes(RNG.new(seed * 17 + 3), Waves.LAST_DEFINED + 40)
    local g = P.start(creature, w, build, seed, threat, themes)
    local p = g.player
    local play = Bg.player(g, skill, seed)
    local row = { creature = creature, seed = seed, wave = w, theme = (g.spec and g.spec.theme) or "plain",
        shotTicks = 0, shotSum = 0, shotPeak = 0, many = 0, fired = 0, freeSum = 0, freePeak = 0,
        hits = 0, lost = 0, dashes = 0, ticks = 0 }
    local t, last, wasDash = 0, g.lastHit, false
    local kills0 = g.run.kills or 0
    local dodged0 = (g.run.hits and g.run.hits.counts["untouchable: dashing"]) or 0
    local W = g.world
    while g.mode == "playing" and not g.boss and t < C.CAP do
        local before = (g.hp or 0) + (g.chitin or 0)
        play()
        t = t + Bg.DT
        if g.lastHit ~= last then
            last = g.lastHit
            row.hits = row.hits + 1
            row.lost = row.lost + math.max(0, before - (g.hp or 0) - (g.chitin or 0))
        end
        g.hp, g.chitin = g.stats.hpMax, g.stats.chitinMax
        if g.mode == "rescue" then break end
        local dashing = (p.dashTimer or 0) > 0
        if dashing and not wasDash then row.dashes = row.dashes + 1 end
        wasDash = dashing
        local n = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then
                if not b.labSeen then b.labSeen = true; row.fired = row.fired + 1 end
                if b.x + b.w > 0 and b.x < W.w and b.y + b.h > 0 and b.y < W.h then n = n + 1 end
            end
        end
        local free = 0
        for _, a in ipairs(g.aliens) do
            if not a.dead and a.slot and not HELD[a.state] then free = free + 1 end
        end
        row.ticks = row.ticks + 1
        row.shotSum, row.shotPeak = row.shotSum + n, math.max(row.shotPeak, n)
        if n > C.MANY then row.many = row.many + 1 end
        row.freeSum, row.freePeak = row.freeSum + free, math.max(row.freePeak, free)
    end
    row.time, row.cleared = t, g.mode == "waveclear"
    row.kills = (g.run.kills or 0) - kills0
    row.dodged = ((g.run.hits and g.run.hits.counts["untouchable: dashing"]) or 0) - dodged0
    return row
end

local function median(xs)
    local t = {}
    for i, x in ipairs(xs) do t[i] = x end
    table.sort(t)
    local n = #t
    if n == 0 then return 0 end
    return (n % 2 == 1) and t[(n + 1) / 2] or (t[n / 2] + t[n / 2 + 1]) / 2
end
local function mean(xs)
    local s = 0
    for _, x in ipairs(xs) do s = s + x end
    return s / math.max(1, #xs)
end
C.median, C.mean = median, mean

-- The rows' summary: one line a wave and one for them all.
function C.print(rows)
    print("wave  runs  length(med)  shots on screen mean/peak  >" .. C.MANY .. "  fired/s  free fish mean/peak  hits/min  lost/min  dash-dodged/min  dashes/s  kills/s  themes")
    local function line(label, rs)
        local len, sm, sp, many, fired, fm, fp, hits, lost, dodged, dashes, kps, th = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
        for _, r in ipairs(rs) do
            local mins = math.max(1e-6, r.time / 60)
            len[#len + 1] = r.time
            sm[#sm + 1] = r.shotSum / math.max(1, r.ticks)
            sp[#sp + 1] = r.shotPeak
            many[#many + 1] = r.many / math.max(1, r.ticks)
            fired[#fired + 1] = r.fired / math.max(1e-6, r.time)
            fm[#fm + 1] = r.freeSum / math.max(1, r.ticks)
            fp[#fp + 1] = r.freePeak
            hits[#hits + 1], lost[#lost + 1], dodged[#dodged + 1] = r.hits / mins, r.lost / mins, r.dodged / mins
            dashes[#dashes + 1] = r.dashes / math.max(1e-6, r.time)
            kps[#kps + 1] = r.kills / math.max(1e-6, r.time)
            th[r.theme] = (th[r.theme] or 0) + 1
        end
        local names = {}
        for k, v in pairs(th) do names[#names + 1] = k .. " " .. v end
        table.sort(names)
        print(string.format("%-5s %4d  %6.1f s     %5.1f / %5.1f             %4.0f%%  %6.1f   %5.1f / %5.1f         %6.2f   %6.1f    %6.1f           %5.2f    %5.1f   %s",
            label, #rs, median(len), mean(sm), mean(sp), 100 * mean(many), mean(fired), mean(fm), mean(fp),
            mean(hits), mean(lost), mean(dodged), mean(dashes), mean(kps), table.concat(names, ", ")))
    end
    local byWave = {}
    for _, r in ipairs(rows) do
        byWave[r.wave] = byWave[r.wave] or {}
        table.insert(byWave[r.wave], r)
    end
    for w = C.FROM, C.TO do
        if byWave[w] then line(tostring(w), byWave[w]) end
    end
    line("all", rows)
end

return C
