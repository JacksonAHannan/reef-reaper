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
-- mean, the peak and the share of time with more than MANY; and what fired
-- them); the shots fired a second; the fish on the attack (out of their
-- places: diving, rushing, crawling, sweeping; the mean and the peak; fish
-- flying in to their places or home are counted apart, "arriving"); the
-- hits it took and the health and
-- chitin they cost, a minute; what touched it while a dash kept it
-- untouchable (game.lua's run log: "untouchable: dashing"), a minute; its
-- dashes a second; the kills a second.
-- Deterministic: a fixed seed per run. A yardstick to compare the game with
-- itself before and after a change, not a person.
-- LAB_KEEP=1 (W60, for the boss trophies that heal, soak or save): no top-up.
-- Each wave starts whole and what it loses stays lost; a wave ends at the
-- creature's death too (died). Added a wave: the health at its end, what was
-- healed, and each trophy's procs.

local C = {}

C.FROM, C.TO = 5, 12
C.CAP = 240                                      -- s of game time before a wave is called stuck
C.MANY = 20                                      -- the "more than N shots on screen" line

local HELD = { formation = true, queued = true, warping = true, windup = true }
local ARRIVING = { entering = true, returning = true }

-- One wave. Returns its row.
function C.wave(creature, w, build, seed, skill, threat)
    local P, Bg, Waves, RNG = require("pace"), require("beginner"), require("waves"), require("rng")
    local themes = Waves.drawThemes(RNG.new(seed * 17 + 3), Waves.LAST_DEFINED + 40)
    local g = P.start(creature, w, build, seed, threat, themes)
    local p = g.player
    local play = Bg.player(g, skill, seed)
    local row = { creature = creature, seed = seed, wave = w, theme = (g.spec and g.spec.theme) or "plain",
        shotTicks = 0, shotSum = 0, shotPeak = 0, many = 0, fired = 0, freeSum = 0, freePeak = 0,
        hits = 0, lost = 0, dashes = 0, ticks = 0, by = {}, freeBy = {}, shotBy = {}, arriveSum = 0 }
    local t, last, wasDash = 0, g.lastHit, false
    local kills0 = g.run.kills or 0
    local keep = os.getenv("LAB_KEEP") ~= nil
    local procs0 = {}
    for k, n in pairs(g.run.trophyProcs or {}) do procs0[k] = n end
    row.healed = 0
    local dodged0 = (g.run.hits and g.run.hits.counts["untouchable: dashing"]) or 0
    local W = g.world
    while (g.mode == "playing" or (keep and g.mode == "rescue")) and not g.boss and t < C.CAP do
        local before = (g.hp or 0) + (g.chitin or 0)
        local hp0 = g.hp or 0
        play()
        t = t + Bg.DT
        if keep and (g.hp or 0) > hp0 and g.lastHit == last then row.healed = row.healed + (g.hp - hp0) end
        if g.lastHit ~= last then
            last = g.lastHit
            row.hits = row.hits + 1
            local lost = math.max(0, before - (g.hp or 0) - (g.chitin or 0))
            row.lost = row.lost + lost
            local key = tostring(last and last.kind) .. ":" .. tostring(last and last.who)
            row.by[key] = (row.by[key] or 0) + lost
        end
        if not keep then g.hp, g.chitin = g.stats.hpMax, g.stats.chitinMax end
        if g.mode == "gameover" or (g.mode == "rescue" and not keep) then row.died = keep or nil; break end
        local dashing = (p.dashTimer or 0) > 0
        if dashing and not wasDash then row.dashes = row.dashes + 1 end
        wasDash = dashing
        local n = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then
                if not b.labSeen then b.labSeen = true; row.fired = row.fired + 1 end
                if b.x + b.w > 0 and b.x < W.w and b.y + b.h > 0 and b.y < W.h then
                    n = n + 1
                    local k = tostring(b.from)
                    row.shotBy[k] = (row.shotBy[k] or 0) + 1
                end
            end
        end
        local free = 0
        for _, a in ipairs(g.aliens) do
            if not a.dead and a.slot and not HELD[a.state] then
                if ARRIVING[a.state] then
                    row.arriveSum = row.arriveSum + 1
                else
                    free = free + 1
                end
                row.freeBy[a.state] = (row.freeBy[a.state] or 0) + 1
            end
        end
        row.ticks = row.ticks + 1
        row.shotSum, row.shotPeak = row.shotSum + n, math.max(row.shotPeak, n)
        if n > C.MANY then row.many = row.many + 1 end
        row.freeSum, row.freePeak = row.freeSum + free, math.max(row.freePeak, free)
    end
    row.hpEnd = row.died and 0 or (g.hp or 0)
    row.procs = {}
    for k, n in pairs(g.run.trophyProcs or {}) do row.procs[k] = n - (procs0[k] or 0) end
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
    print("wave  runs  length(med)  shots on screen mean/peak  >" .. C.MANY .. "  fired/s  attacking fish mean/peak (arriving)  hits/min  lost/min  dash-dodged/min  dashes/s  kills/s  themes")
    local function line(label, rs)
        local len, sm, sp, many, fired, fm, fp, hits, lost, dodged, dashes, kps, th, arr = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
        for _, r in ipairs(rs) do
            local mins = math.max(1e-6, r.time / 60)
            len[#len + 1] = r.time
            sm[#sm + 1] = r.shotSum / math.max(1, r.ticks)
            sp[#sp + 1] = r.shotPeak
            many[#many + 1] = r.many / math.max(1, r.ticks)
            fired[#fired + 1] = r.fired / math.max(1e-6, r.time)
            fm[#fm + 1] = r.freeSum / math.max(1, r.ticks)
            fp[#fp + 1] = r.freePeak
            arr[#arr + 1] = (r.arriveSum or 0) / math.max(1, r.ticks)
            hits[#hits + 1], lost[#lost + 1], dodged[#dodged + 1] = r.hits / mins, r.lost / mins, r.dodged / mins
            dashes[#dashes + 1] = r.dashes / math.max(1e-6, r.time)
            kps[#kps + 1] = r.kills / math.max(1e-6, r.time)
            th[r.theme] = (th[r.theme] or 0) + 1
        end
        local names = {}
        for k, v in pairs(th) do names[#names + 1] = k .. " " .. v end
        table.sort(names)
        print(string.format("%-5s %4d  %6.1f s     %5.1f / %5.1f             %4.0f%%  %6.1f   %5.1f / %5.1f (%5.1f)              %6.2f   %6.1f    %6.1f           %5.2f    %5.1f   %s",
            label, #rs, median(len), mean(sm), mean(sp), 100 * mean(many), mean(fired), mean(fm), mean(fp), mean(arr),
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
    -- What the health and chitin went to (a minute of play), and what the
    -- free fish were doing (fish on average), over every row.
    local mins, by, freeBy, shotBy, ticks = 0, {}, {}, {}, 0
    for _, r in ipairs(rows) do
        mins, ticks = mins + r.time / 60, ticks + r.ticks
        for k, v in pairs(r.by or {}) do by[k] = (by[k] or 0) + v end
        for k, v in pairs(r.freeBy or {}) do freeBy[k] = (freeBy[k] or 0) + v end
        for k, v in pairs(r.shotBy or {}) do shotBy[k] = (shotBy[k] or 0) + v end
    end
    local function top(t, div, n)
        local list = {}
        for k, v in pairs(t) do list[#list + 1] = { k, v / math.max(1e-6, div) } end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        local out = {}
        for i = 1, math.min(n, #list) do out[i] = string.format("%s %.1f", list[i][1], list[i][2]) end
        return table.concat(out, ", ")
    end
    print("lost a minute, by what hit: " .. top(by, mins, 14))
    -- (LAB_KEEP, W60: the waves played without a top-up.)
    local died, hpEnd, healed, lost, procs = 0, {}, {}, {}, {}
    for _, r in ipairs(rows) do
        if r.died then died = died + 1 end
        hpEnd[#hpEnd + 1], healed[#healed + 1], lost[#lost + 1] = r.hpEnd or 0, r.healed or 0, r.lost
        for k, n in pairs(r.procs or {}) do procs[k] = (procs[k] or 0) + n end
    end
    local pl = {}
    for k, n in pairs(procs) do pl[#pl + 1] = string.format("%s %.1f", k, n / math.max(1, #rows)) end
    table.sort(pl)
    print(string.format("a wave: lost %.1f, healed %.1f, health at its end %.1f, died %d of %d; trophy procs a wave: %s",
        mean(lost), mean(healed), mean(hpEnd), died, #rows, #pl > 0 and table.concat(pl, ", ") or "none"))
    print("fish out of their places, by what they were doing (on average): " .. top(freeBy, ticks, 10))
    print("shots on screen, by what fired them (on average): " .. top(shotBy, ticks, 10))
end

return C
