-- Reef Reaper -- what the three rigged bosses share (jelly.lua, eel.lua,
-- squid.lua; boss.lua calls it). Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- The owner, 2026-12-01: "the boss fights are still pretty bad and clunky
-- ... we want something that keeps us moving and dodging, rewarding skill";
-- their picks (the evidence: research/boss-fight-study.md, local):
--   armor     the core is always hit, but armor soaks the hits first and
--             regrows after a second unhit: keep hitting to break through.
--             In an opening (a recovery, a parry, a close dodge, a broken
--             channel) hits pass it by, and it does not regrow.
--   strings   moves come in strings: the first with its full tell, the rest
--             a snap tell GAP s after the one before; the string's end
--             leaves the boss recovering, open, RECOVER s.
--   chase     between moves it closes to the next move's range, at most
--             CHASE x the creature's swim speed; the move starts once in
--             range (or after WAIT s).
--   marks     phase 2 on: salvos of marks on the creature and round it; a
--             0.75 s fuse, then they burst, crackling (what hurts crackles).
--   summons   phase 2 on: a small fish every few seconds, three at most.
--   channels  each boss's channel move breaks after 3 dash bites: the boss
--             stunned and open, its armor gone. Left alone it completes,
--             and the boss enrages a while: quicker tells, shorter rests, a
--             faster chase.

local Kit = {}

Kit.T = {
    armor = { share = 0.3, delay = 1.0, regrow = 0.35 },   -- of the core's health; s unhit; of the armor a second
    tell = { first = 1.0, standard = 0.7, snap = 0.5, floor = 0.45, freeze = 0.25 },
    rest = 0.12,                                           -- s before a new string
    gap = 0.12,                                            -- s between the moves of a string
    recover = 2.2,                                         -- s open after a string
    chase = { speed = 0.75, wait = 1.2 },
    marks = { first = 2.0, every = 7.5, volleys = 3, gap = 1.2, fuse = 0.75, burst = 0.18, r = 60,
              around = 4, spread = 170 },
    summons = { first = 3.0, every = 6.0, cap = 3, crawl = 110 },
    channel = { bites = 3, stun = 2.5, open = 2.5 },
    enrage = { time = 10, tempo = 0.7, chase = 1.3 },
}

-- Setting up ----------------------------------------------------------------------

local function ready(b)
    if b.kit then return end
    local T = Kit.T
    b.kit = true
    b.marks, b.summons = {}, {}
    b.markT, b.summonT = T.marks.first, T.summons.first
    b.enraged, b.stunned, b.recover = 0, 0, 0
    b.kitSeed = 24601
    b.strIdx, b.strPos = 0, 0
end
Kit.ready = ready

local function rnd(b)
    b.kitSeed = (b.kitSeed * 1103515245 + 12345) % 2147483648
    return b.kitSeed / 2147483648
end

-- Armor ------------------------------------------------------------------------------

-- The armor's share of a hit of amount on the core: what is left for its
-- health. (boss.lua Boss.damage.)
function Kit.absorb(b, amount)
    ready(b)
    if not b.armorMax or (b.open or 0) > 0 then return amount end
    b.armorIdle = 0
    if b.armor <= 0 then return amount end
    local soak = math.min(b.armor, amount)
    b.armor = b.armor - soak
    if b.armor <= 1e-9 then b.armor, b.armorBroke = 0, true end
    return amount - soak
end

-- Tells and strings ---------------------------------------------------------------

-- How much quicker an enraged boss is (tells and rests times this).
function Kit.tempo(b)
    return ((b.enraged or 0) > 0) and Kit.T.enrage.tempo or 1
end

-- A move's tell: a snap one inside a string; the first sight of a move, long;
-- then standard. Enraged, quicker; never under the floor.
function Kit.tell(b, kind)
    local T = Kit.T.tell
    local t = b.snapNext and T.snap or (b.seen and b.seen[kind] and T.standard or T.first)
    return math.max(T.floor, t * Kit.tempo(b))
end

local function list(b, strings)
    return strings[b.phase] or strings[#strings]
end

-- The next move's kind (strings: [phase] = { { kind, kind... }, ... }),
-- without taking it.
function Kit.peek(b, strings)
    ready(b)
    local L = list(b, strings)
    local si, pos = b.strIdx, b.strPos + 1
    if si < 1 or si > #L or pos > #L[si] then si, pos = (si % #L) + 1, 1 end
    return L[si][pos], si, pos
end

-- Take the next move: returns its kind, and whether it opens its string.
function Kit.advance(b, strings)
    local kind, si, pos = Kit.peek(b, strings)
    b.strIdx, b.strPos = si, pos
    return kind, pos == 1
end

-- A move ended: the next in its string comes on a snap tell after GAP;
-- after the string's last, the boss recovers, open.
function Kit.moveDone(b, strings)
    local L = list(b, strings)
    local s = L[b.strIdx]
    local T = Kit.T
    if s and b.strPos < #s then
        b.snapNext = true
        b.restT = T.gap * Kit.tempo(b)
    else
        b.snapNext = false
        b.strPos = #(s or {})
        b.recover = T.recover
        b.open = math.max(b.open or 0, T.recover)
        b.restT = T.recover + T.rest * Kit.tempo(b)
    end
end

-- A new phase: its strings from the start.
function Kit.resetStrings(b)
    b.strIdx, b.strPos, b.snapNext = 0, 0, false
end

function Kit.recovering(b) return (b.recover or 0) > 0 end
function Kit.stunned(b) return (b.stunned or 0) > 0 end

-- The chase -------------------------------------------------------------------------

-- The creature's distance from (x, y), and whether it is within range
-- { lo, hi }.
function Kit.inRange(ctx, x, y, range)
    local d = math.sqrt((ctx.px - x) ^ 2 + (ctx.py - y) ^ 2)
    return d >= range[1] and d <= range[2], d
end

-- The boss's place steps toward (wx, wy) at the chase's speed (times mul);
-- returns how far it still is.
function Kit.approach(b, dt, ctx, wx, wy, mul)
    local T = Kit.T
    local sp = T.chase.speed * (ctx.swim or 340) * (((b.enraged or 0) > 0) and T.enrage.chase or 1) * (mul or 1) * dt
    local dx, dy = wx - b.cx, wy - b.cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d > sp and d > 0 then dx, dy = dx / d * sp, dy / d * sp end
    b.cx, b.cy = b.cx + dx, b.cy + dy
    b.homeX, b.homeY = b.cx, b.cy
    return math.max(0, d - sp)
end

-- A point at distance dist from the creature on the side of it the boss is
-- (or the one given: ux, uy, a unit vector from the creature), kept in the
-- water's margin.
function Kit.standOff(b, ctx, dist, ux, uy)
    if not ux then
        local dx, dy = b.cx - ctx.px, b.cy - ctx.py
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        ux, uy = dx / d, dy / d
    end
    local W = ctx.world
    local x = math.max(W.w * 0.08, math.min(W.w * 0.92, ctx.px + ux * dist))
    local y = math.max(W.top + 60 * (b.k or 1), math.min((W.zoneBottom or W.h) - 40, ctx.py + uy * dist))
    return x, y
end

-- Channels and enrage -----------------------------------------------------------------

function Kit.channelStart(b)
    b.channel = { bites = 0 }
end

-- A dash bite on the boss during its channel: true once it breaks (the boss
-- stunned and open, its armor gone). The rig ends the move.
function Kit.channelBite(b, ctx)
    local c = b.channel
    if not c then return false end
    c.bites = c.bites + 1
    local T = Kit.T.channel
    if ctx and ctx.emit then ctx.emit("channelbite", b.cx, b.cy, { bites = c.bites, need = T.bites }) end
    if c.bites < T.bites then return false end
    b.channel = nil
    b.stunned = T.stun
    b.open = math.max(b.open or 0, T.open)
    b.armor = 0
    if ctx and ctx.emit then ctx.emit("channelbreak", b.cx, b.cy) end
    return true
end

-- The channel completed: the boss enrages.
function Kit.channelDone(b, ctx)
    b.channel = nil
    b.enraged = Kit.T.enrage.time
    if ctx and ctx.emit then ctx.emit("bossenrage", b.cx, b.cy) end
end

-- Marks -------------------------------------------------------------------------------

local function volley(b, ctx)
    local M, W = Kit.T.marks, ctx.world
    local k = b.k or 1
    local function mark(x, y)
        x = math.max(20, math.min(W.w - 20, x))
        y = math.max(W.top + 40, math.min((W.zoneBottom or W.h) - 20, y))
        b.marks[#b.marks + 1] = { x = x, y = y, t = 0, r = M.r * k, live = false }
    end
    mark(ctx.px, ctx.py)
    local a0 = rnd(b) * 2 * math.pi
    for i = 1, M.around do
        local a = a0 + i / M.around * 2 * math.pi
        local r = M.spread * k * (0.8 + 0.4 * rnd(b))
        mark(ctx.px + math.cos(a) * r, ctx.py + math.sin(a) * r)
    end
end

-- Whether a box is hurt by a bursting mark.
function Kit.hurts(b, x, y, w, h)
    if not b.marks then return false end
    local cx, cy, half = x + w / 2, y + h / 2, (w + h) / 4
    for _, m in ipairs(b.marks) do
        if m.live and (cx - m.x) ^ 2 + (cy - m.y) ^ 2 <= (m.r + half) ^ 2 then return true, "mark" end
    end
    return false
end

-- The tick --------------------------------------------------------------------------

-- Before the rig's own update (boss.lua Boss.update).
function Kit.update(b, dt, ctx)
    ready(b)
    local T = Kit.T
    local core = b.parts.core
    if not b.armorMax and core then
        b.armorMax = core.max * T.armor.share
        b.armor, b.armorIdle = b.armorMax, 0
    end
    -- The marks always run (no frozen effects).
    local M = T.marks
    for i = #b.marks, 1, -1 do
        local m = b.marks[i]
        m.t = m.t + dt
        if not m.live and m.t >= M.fuse then
            m.live = true
            if ctx.emit then ctx.emit("markburst", m.x, m.y, { r = m.r }) end
        end
        if m.t >= M.fuse + M.burst then table.remove(b.marks, i) end
    end
    if b.entering > 0 then return end
    b.enraged = math.max(0, b.enraged - dt)
    b.stunned = math.max(0, b.stunned - dt)
    b.recover = math.max(0, b.recover - dt)
    b.armorIdle = (b.armorIdle or 0) + dt
    if b.armorMax and (b.open or 0) <= 0 and b.stunned <= 0 and b.armorIdle >= T.armor.delay then
        b.armor = math.min(b.armorMax, b.armor + T.armor.regrow * b.armorMax * dt)
    end
    if (b.phase or 1) < 2 then return end
    -- Phase 2 on: the marks' salvos.
    b.markT = b.markT - dt
    if b.markT <= 0 and not b.salvo then
        b.salvo = { left = M.volleys, t = 0 }
        b.markT = M.every
        if ctx.emit then ctx.emit("bossmarks", ctx.px, ctx.py) end
    end
    if b.salvo then
        b.salvo.t = b.salvo.t - dt
        if b.salvo.t <= 0 then
            volley(b, ctx)
            b.salvo.left = b.salvo.left - 1
            b.salvo.t = M.gap
            if b.salvo.left <= 0 then b.salvo = nil end
        end
    end
    -- and the summons.
    local S = T.summons
    for i = #b.summons, 1, -1 do
        local e = b.summons[i]
        if e.dead or (e.hp or 0) <= 1e-9 then table.remove(b.summons, i) end
    end
    b.summonT = b.summonT - dt
    if b.summonT <= 0 then
        b.summonT = S.every
        local kind = b.rig and b.rig.SUMMON
        if kind and ctx.spawn and #b.summons < S.cap then
            local x, y = b.cx, b.cy
            if b.rig.summonAt then x, y = b.rig.summonAt(b) end
            local e = ctx.spawn(kind, x, y, S.crawl)
            if e then
                b.summons[#b.summons + 1] = e
                if ctx.emit then ctx.emit("bosssummon", x, y, { fish = kind }) end
            end
        end
    end
end

return Kit
