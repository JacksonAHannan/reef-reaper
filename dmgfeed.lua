-- Reef Reaper -- damage you can feel (W78, the owner, 2026-12-08: "make
-- damage increases and differences in damage feel more important"). Pure
-- Lua (no LOVE calls): game.lua reports each hit here (DmgFeed.hit) and the
-- damage each wave dealt by source (DmgFeed.credit); fx_enemies.lua draws the
-- numbers and the fish bars from it (fx.drawDamage), fx_events.lua turns a
-- big hit into a bigger flash, sparks, a lower hit sound and a hit-stop; the
-- shop shows the last wave's damage (DmgFeed.lastWave). Nothing here touches
-- the simulation: no state but the run's wave records, no random numbers.
--
-- Damage numbers: a hit's damage pops in the pixel font above the fish,
-- drifts up and fades. Its size and colour step with the hit against your
-- normal damage (state.stats.damage, the damage law's sum; STEP_BIG,
-- STEP_HUGE): small and ivory, larger and amber, larger still and ember.
-- The DAMAGE NUMBERS setting (settings.lua) shows none, the big hits only (the
-- default), or all.
--
-- Built not to cost (the owner: "afraid we'll start to struggle with
-- performance"): one preallocated pool of CAP numbers in parallel arrays (no
-- table a hit), hits on one fish within MERGE s merged into one number that
-- ticks up (for MERGE_MAX s at most: then it rises, and a new one starts),
-- poison's and the like's ticks merged per fish over TICK_MERGE s
-- and shown only with ALL, a full pool dropping its smallest; the strings
-- cached by value (DmgFeed.text). Shown at SHOW times the game's damage
-- units (a plain hit is 10), as the shop's DAMAGE row is.
--
-- Fish bars: a thin health bar over a hit elite, elder, heavy (a fish
-- HEAVY_HP or more at its base) or champion (not one the HUD's bar shows),
-- lit by a hit and gone BAR_HOLD + BAR_FADE s after its last; a big hit's
-- chunk trails behind as it falls (BAR_LAG).

local DmgFeed = {}

DmgFeed.SHOW = 10                 -- shown numbers: game damage times this
DmgFeed.CAP = 48                  -- numbers alive at most
DmgFeed.MERGE = 0.2               -- s: hits on one fish this close together are one number...
DmgFeed.MERGE_MAX = 0.45          -- ...gathering at most this long, then it rises and fades
DmgFeed.TICK_MERGE = 0.6          -- s: a fish's poison ticks (and the like) gather this long
DmgFeed.STEP_BIG, DmgFeed.STEP_HUGE = 2, 4   -- a hit this many times your normal damage is big, huge
DmgFeed.LIFE = { 0.65, 0.85, 1.0 }           -- s a number lasts, by step
DmgFeed.MODES = { "off", "big", "all" }      -- the setting's values, in its order (settings.lua)
DmgFeed.DEFAULT = "big"

-- The setting (main.lua applies it): "off", "big" or "all". Until the game
-- sets it, none are kept (the tests, the lab and the bot keep none).
DmgFeed.mode = "off"

-- The pool: slot i's fields in parallel arrays, 1..n alive.
-- age: s since it popped in (its rise, fade and end); last: its age at the
-- last hit merged into it (it pops again).
local tgt, px, py, val, peak, age, tick, side, last = {}, {}, {}, {}, {}, {}, {}, {}, {}
local n = 0
DmgFeed.tgt, DmgFeed.x, DmgFeed.y, DmgFeed.val, DmgFeed.peak = tgt, px, py, val, peak
DmgFeed.age, DmgFeed.tick, DmgFeed.side, DmgFeed.last = age, tick, side, last
for i = 1, DmgFeed.CAP do
    tgt[i], px[i], py[i], val[i], peak[i], age[i], tick[i], side[i], last[i] = false, 0, 0, 0, 0, 0, false, 0, 0
end
local sideNext = 1

function DmgFeed.count() return n end

-- A hit's step against your normal damage: 1 plain, 2 big, 3 huge.
function DmgFeed.step(dealt, normal)
    local r = dealt / math.max(1e-9, normal or 1)
    if r >= DmgFeed.STEP_HUGE then return 3 end
    if r >= DmgFeed.STEP_BIG then return 2 end
    return 1
end

-- The number shown for an amount of damage (0 for a sliver).
function DmgFeed.shown(dealt)
    return math.floor(dealt * DmgFeed.SHOW + 0.5)
end

-- A shown number as text, made once per value and kept.
local texts = {}
function DmgFeed.text(v)
    local s = texts[v]
    if not s then
        s = tostring(v)
        if v >= 0 and v < 100000 then texts[v] = s end
    end
    return s
end

local function drop(i)
    local j = n
    tgt[i], px[i], py[i], val[i], peak[i], age[i], tick[i], side[i], last[i] =
        tgt[j], px[j], py[j], val[j], peak[j], age[j], tick[j], side[j], last[j]
    tgt[j] = false
    n = j - 1
end

-- The slot a new number takes: a free one, else (a hit, never a tick) the
-- pool's least: a tick first, then the smallest step, then the oldest.
local function slotFor(isTick)
    if n < DmgFeed.CAP then n = n + 1; return n end
    if isTick then return nil end
    local best, bestTick, bestStep, bestAge = nil, false, 9, -1
    for i = 1, n do
        local tk, st, ag = tick[i], peak[i], age[i]
        if (tk and not bestTick) or (tk == bestTick and (st < bestStep or (st == bestStep and ag > bestAge))) then
            best, bestTick, bestStep, bestAge = i, tk, st, ag
        end
    end
    return best
end

-- A hit of dealt damage on target (a fish or a boss part: kept only to merge
-- by) at x, y (world px, above it). isTick: poison and the like, a little
-- each moment. Returns the hit's step.
function DmgFeed.hit(state, target, x, y, dealt, isTick)
    if not (dealt and dealt > 0) then return 0 end
    local normal = state and state.stats and state.stats.damage or 1
    local st = isTick and 1 or DmgFeed.step(dealt, normal)
    if not isTick then DmgFeed.bar(target, dealt) end
    if st >= 2 and not isTick then DmgFeed.big(target, x, y, st) end
    local mode = DmgFeed.mode
    if mode == "off" or (isTick and mode ~= "all") then return st end
    -- Merged into this fish's number while it gathers: a hit within MERGE s
    -- of the last, MERGE_MAX s at most; a tick within TICK_MERGE s of the first.
    isTick = isTick or false
    for i = 1, n do
        if tgt[i] == target and tick[i] == isTick then
            local a = age[i]
            if (isTick and a < DmgFeed.TICK_MERGE) or (not isTick and a - last[i] < DmgFeed.MERGE and a < DmgFeed.MERGE_MAX) then
                val[i] = val[i] + dealt
                if st > peak[i] then peak[i] = st end
                last[i] = a                                      -- (it pops again)
                return st
            end
        end
    end
    if mode == "big" and st < 2 then return st end
    local i = slotFor(isTick)
    if not i then return st end
    tgt[i], px[i], py[i], val[i], peak[i], age[i], tick[i], last[i] = target, x, y, dealt, st, 0, isTick, 0
    sideNext = -sideNext
    side[i] = sideNext
    return st
end

-- Whether the number in slot i is drawn now: big enough to read, and in the
-- big-hits mode one with a big hit in it.
function DmgFeed.visible(i)
    if DmgFeed.shown(val[i]) < 1 then return false end
    return DmgFeed.mode == "all" or peak[i] >= 2
end

-- How long slot i lives.
function DmgFeed.life(i) return DmgFeed.LIFE[peak[i]] or DmgFeed.LIFE[1] end

-- Time passes for the numbers and the bars (real seconds, not in a pause).
DmgFeed.clock = 0
function DmgFeed.update(dt)
    DmgFeed.clock = DmgFeed.clock + dt
    local i = 1
    while i <= n do
        local a = age[i] + dt
        age[i] = a
        if a >= DmgFeed.life(i) then drop(i) else i = i + 1 end
    end
    DmgFeed.updateBars(dt)
end

-- Every number and bar gone (a new run).
function DmgFeed.clear()
    while n > 0 do drop(n) end
    for k in pairs(DmgFeed.barAt) do DmgFeed.barAt[k] = nil end
    for k in pairs(DmgFeed.barLag) do DmgFeed.barLag[k] = nil end
    DmgFeed.bigN, DmgFeed.bigRead = 0, 0
end

-- Big hits, for the flash, sparks and hit-stop (fx_events.lua drains them):
-- a ring of BIG_RING, the oldest written over.
DmgFeed.BIG_RING = 16
local bigT, bigX, bigY, bigS = {}, {}, {}, {}
for i = 1, DmgFeed.BIG_RING do bigT[i], bigX[i], bigY[i], bigS[i] = false, 0, 0, 0 end
DmgFeed.bigN, DmgFeed.bigRead = 0, 0
function DmgFeed.big(target, x, y, st)
    local k = DmgFeed.bigN % DmgFeed.BIG_RING + 1
    bigT[k], bigX[k], bigY[k], bigS[k] = target, x, y, st
    DmgFeed.bigN = DmgFeed.bigN + 1
end
-- The next big hit not yet seen: target, x, y, step; nil when none.
function DmgFeed.nextBig()
    if DmgFeed.bigRead >= DmgFeed.bigN then return nil end
    if DmgFeed.bigN - DmgFeed.bigRead > DmgFeed.BIG_RING then DmgFeed.bigRead = DmgFeed.bigN - DmgFeed.BIG_RING end
    local k = DmgFeed.bigRead % DmgFeed.BIG_RING + 1
    DmgFeed.bigRead = DmgFeed.bigRead + 1
    local t = bigT[k]
    bigT[k] = false
    return t, bigX[k], bigY[k], bigS[k]
end

-- The hit-stop for a huge hit (s; 0 for none): STOP s, at most one each
-- STOP_GAP s so a chain of them never stutters, scaled by the MOTION setting
-- and none with REDUCED MOTION.
DmgFeed.STOP, DmgFeed.STOP_GAP = 0.03, 0.5
DmgFeed.stopAt = -math.huge
function DmgFeed.stopFor(st, clock, settings)
    if st < 3 then return 0 end
    if settings and (settings.reducedMotion or (settings.motion or 1) <= 0) then return 0 end
    if clock - DmgFeed.stopAt < DmgFeed.STOP_GAP then return 0 end
    DmgFeed.stopAt = clock
    return DmgFeed.STOP * ((settings and settings.motion) or 1)
end

-- The hit sound's pitch by step: a big hit lower and heavier (the volume as
-- it was).
DmgFeed.PITCH = { 1, 0.82, 0.66 }

-- Fish bars --------------------------------------------------------------
DmgFeed.HEAVY_HP = 5
DmgFeed.BAR_HOLD, DmgFeed.BAR_FADE, DmgFeed.BAR_LAG = 2.5, 0.6, 1.6
DmgFeed.barAt = setmetatable({}, { __mode = "k" })   -- [fish] = clock at its last hit
DmgFeed.barLag = setmetatable({}, { __mode = "k" })  -- [fish] = the health share the chunk trails at
local types = {}
-- The fish's kinds (game.lua ENEMY_TYPES), for their base health.
function DmgFeed.setTypes(t) types = t or {} end

-- Whether fish a wears a bar when hit: an elite, an elder, a heavy or a
-- champion; never a school fish, and never a boss part (the HUD's bar).
function DmgFeed.barred(a)
    if type(a) ~= "table" or a.bossPart or a.boss then return false end
    if a.elite or a.champion or (a.form or 1) >= 3 then return true end
    local t = types[a.type]
    return (t and t.hp or 0) >= DmgFeed.HEAVY_HP
end

-- Fish a was hit for dealt (its health already less): its bar lit, the
-- chunk the hit took kept to trail behind.
function DmgFeed.bar(a, dealt)
    if not DmgFeed.barred(a) then return end
    local before = DmgFeed.share(a) + (dealt or 0) / math.max(1e-9, a.maxHp or a.hp or 1)
    local lag = DmgFeed.barLag[a]
    if not (DmgFeed.barAt[a] and lag) or lag < before then
        DmgFeed.barLag[a] = math.min(1, math.max(lag or 0, before))
    end
    DmgFeed.barAt[a] = DmgFeed.clock
end

-- How lit fish a's bar is now (0 gone .. 1).
function DmgFeed.barAlpha(a)
    local t = DmgFeed.barAt[a]
    if not t then return 0 end
    local since = DmgFeed.clock - t
    if since <= DmgFeed.BAR_HOLD then return 1 end
    return math.max(0, 1 - (since - DmgFeed.BAR_HOLD) / DmgFeed.BAR_FADE)
end

-- Fish a's health share (0..1).
function DmgFeed.share(a)
    return math.max(0, math.min(1, (a.hp or 0) / math.max(1e-9, a.maxHp or a.hp or 1)))
end

function DmgFeed.updateBars(dt)
    local at, lag = DmgFeed.barAt, DmgFeed.barLag
    for a, t in pairs(at) do
        if a.dead or DmgFeed.clock - t > DmgFeed.BAR_HOLD + DmgFeed.BAR_FADE then
            at[a], lag[a] = nil, nil
        else
            local s = DmgFeed.share(a)
            local l = lag[a] or s
            if l > s then
                -- (the chunk holds a moment, then runs down to the health)
                l = math.max(s, l - dt * DmgFeed.BAR_LAG * math.max(0.25, l - s + 0.15))
            else
                l = s
            end
            lag[a] = l
        end
    end
end

-- The wave's damage by source ----------------------------------------------

-- What a hit dealt, for the wave's record by source (game.lua credit): the
-- wave being played (pacelog.lua run.paceCur) keeps bySrc[src].
function DmgFeed.credit(state, src, dealt)
    local run = state.run
    local w = run and run.paceCur
    if not w then return end
    local b = w.bySrc
    if not b then b = {}; w.bySrc = b end
    b[src] = (b[src] or 0) + dealt
end

-- The last wave's damage by source: up to most of { src, pct } (percent,
-- whole numbers; "<1" for a sliver), the most first, ties by name; nil when
-- the run has no wave with damage on record. The wave being played counts
-- only when no other has.
function DmgFeed.lastWave(run, most)
    local list = run and run.waves
    if not list then return nil end
    local rec
    for i = #list, 1, -1 do
        local w = list[i]
        if w.bySrc and next(w.bySrc) then rec = w; break end
    end
    if not rec then return nil end
    local total = 0
    for _, v in pairs(rec.bySrc) do total = total + v end
    if total <= 0 then return nil end
    local out = {}
    for src, v in pairs(rec.bySrc) do
        if v > 0 then out[#out + 1] = { src = src, v = v } end
    end
    table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.src < b.src end)
    for i = #out, (most or 3) + 1, -1 do out[i] = nil end
    for _, e in ipairs(out) do
        local p = math.floor(e.v / total * 100 + 0.5)
        e.pct = (p < 1) and "<1" or p
    end
    out.wave = rec.wave
    return out
end

-- Your normal hit as the shop shows it ("DAMAGE 10/HIT"): the damage law's
-- sum, shown in the numbers' units.
function DmgFeed.perHit(stats)
    return DmgFeed.shown((stats and stats.damage) or 1)
end

return DmgFeed
