-- Reef Reaper -- what the three rigged bosses share (jelly.lua, eel.lua,
-- squid.lua; boss.lua calls it). Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- The owner, 2026-12-01: "the boss fights are still pretty bad and clunky
-- ... we want something that keeps us moving and dodging, rewarding skill";
-- their picks (the evidence: research/boss-fight-study.md, local):
--   armor     the core is always hit, but armor soaks the hits first: break
--             through it. In an opening (a recovery, a parry, a close
--             dodge, a broken channel) hits pass it by. (Since 2026-12-06,
--             below: it no longer regrows unhit.)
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
-- And from the arena bosses' study (research/arena-boss-patterns.md, local;
-- the owner's picks, 2026-12-01):
--   lanes     painted lanes: a line wall to wall brightens WARN s, then is
--             live (crackling) LIVE s; one lies on the creature, the gaps
--             between them hold. From phase 2 the salvos alternate: marks,
--             then lanes. A lane may turn about its middle (a finisher).
--   picks     a string may say when it is wanted (when = "near", "far",
--             "below", "side", "wall"): the next string is the first in turn
--             that fits where the creature is.
--   the path  where the creature was a moment ago (Kit.past): strikes land
--             where it was, so standing still is what gets hit.
--   walls     a ray to the water's edge (Kit.toWall): charges that hit a
--             wall bounce off it.

local Kit = {}

Kit.T = {
    -- The armor (the owner, 2026-12-06: "The boss armor feels way too
    -- strong, change how armor works to make it easier to break"; was 30%
    -- of the core, regrowing 35% a second after 1 s unhit): a share of the
    -- core's health; a dash bite's damage to it times dash (any left over
    -- goes on to the core at its own damage); flash s the bar shows a refill.
    armor = { share = 0.15, dash = 3, flash = 1.5 },
    tell = { first = 1.0, standard = 0.7, snap = 0.5, floor = 0.45, freeze = 0.25 },
    rest = 0.12,                                           -- s before a new string
    gap = 0.12,                                            -- s between the moves of a string
    recover = 2.2,                                         -- s open after a string
    chase = { speed = 0.75, wait = 1.2 },
    marks = { first = 2.0, every = 7.5, volleys = 3, gap = 1.2, fuse = 0.75, burst = 0.18, r = 60,
              around = 4, spread = 170 },
    -- Lanes: px wide, s brightening, s live; a salvo's count and spacing
    -- (one on the creature, the rest either side).
    lanes = { w = 70, warn = 1.0, live = 0.3, n = 5, spacing = 260 },
    path = { step = 0.1, keep = 30 },                      -- the creature's path: a point every step s, keep of them
    summons = { first = 3.0, every = 6.0, cap = 3, crawl = 110 },
    channel = { bites = 3, stun = 2.5, open = 2.5 },
    enrage = { time = 10, tempo = 0.7, chase = 1.3 },
}

-- Setting up ----------------------------------------------------------------------

local function ready(b)
    if b.kit then return end
    local T = Kit.T
    b.kit = true
    b.marks, b.summons, b.lanes, b.path = {}, {}, {}, {}
    b.pathT, b.salvoKind = 0, "lanes"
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
-- (The owner's picks, 2026-12-06.) Broken stays broken: armor never regrows
-- on its own, broken or chipped. It comes back whole only at the boss's next
-- phase (Kit.rearm; the owner, 2026-12-06: "phases only"):
--   * a phase change: Kit.resetStrings (the jellyfish's and the gulper's
--     phases at 66% and 33%; the Dread Squid's acts, as each act begins).
-- A channel left alone completes and enrages the boss but gives no armor back
-- (W46 built a refill there too; the owner took phases only). A channel
-- broken by three dash bites strips the armor, and it stays off.
-- A dash bite shreds it: T.armor.dash x its damage (Kit.absorb's shred).

-- The armor's share of a hit of amount on the core: what is left for its
-- health. shred: the hit counts that many times over against the armor (a
-- dash bite: T.armor.dash); what it leaves goes on at its own damage.
-- (boss.lua Boss.damage.)
function Kit.absorb(b, amount, shred)
    ready(b)
    if not b.armorMax or (b.open or 0) > 0 or b.armor <= 0 then return amount end
    local mul = shred or 1
    local soak = math.min(b.armor, amount * mul)
    b.armor = b.armor - soak
    if b.armor <= 1e-9 then b.armor, b.armorBroke = 0, true end
    return math.max(0, amount - soak / mul)
end

-- A Jaw strike cracks the armor off (the owner's pick, 2026-12-01: the
-- Moray's Jaw, its only weapon, lands a hit every few seconds). Broken, it
-- stays off until Kit.rearm. True when there was armor to crack.
function Kit.crack(b)
    ready(b)
    if not b.armorMax or b.armor <= 0 then return false end
    b.armor, b.armorBroke = 0, true
    return true
end

-- The boss's next big move or phase: its armor back whole (the bar flashes
-- and the event "armorregrow" goes out on the next tick: Kit.update). True
-- when there was armor to give back.
function Kit.rearm(b)
    if not b.armorMax or b.armor >= b.armorMax then return false end
    b.armor, b.armorBroke = b.armorMax, false
    b.armorFlash, b.armorBack = Kit.T.armor.flash, true
    return true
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
    return math.max(T.floor, t * Kit.tempo(b)) * (b.tellMul or 1)   -- (Lateral Line, a trophy: game.lua startBoss)
end

local function list(b, strings)
    return strings[b.phase] or strings[#strings]
end

-- Where the creature is from the boss (each a flag): near, far, below it,
-- to a side of it, hugging a side wall.
function Kit.where(b, ctx)
    local dx, dy = ctx.px - b.cx, ctx.py - b.cy
    local d = math.sqrt(dx * dx + dy * dy)
    local k, W = b.k or 1, ctx.world
    return { near = d < 300 * k, far = d > 420 * k,
        below = dy > 0 and math.abs(dx) < dy * 0.75,
        side = math.abs(dx) > math.abs(dy) * 1.2,
        wall = ctx.px < W.w * 0.14 or ctx.px > W.w * 0.86 }
end

-- The next string: the first in turn after the last whose `when` fits
-- where the creature is (or has none); with no ctx, simply the next.
function Kit.pick(b, L, ctx)
    local start = b.strIdx or 0
    local w = ctx and Kit.where(b, ctx)
    for k = 1, #L do
        local si = (start + k - 1) % #L + 1
        local cond = L[si].when
        if not cond or not w or w[cond] then return si end
    end
    return start % #L + 1
end

-- The next move's kind (strings: [phase] = { { kind, kind..., when = ...
-- }, ... }), without taking it. Once a string is done the next is chosen
-- here (by where the creature is: Kit.pick) and held until it is taken.
function Kit.peek(b, strings, ctx)
    ready(b)
    local L = list(b, strings)
    local si, pos = b.strIdx, b.strPos + 1
    if si < 1 or si > #L or pos > #L[si] then
        si, pos = Kit.pick(b, L, ctx), 1
        b.strIdx, b.strPos = si, 0
    end
    return L[si][pos], si, pos
end

-- Take the next move: returns its kind, and whether it opens its string.
function Kit.advance(b, strings, ctx)
    local kind, si, pos = Kit.peek(b, strings, ctx)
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

-- A new phase (each rig calls this as one begins): its strings from the
-- start, and its armor back (Kit.rearm).
function Kit.resetStrings(b)
    b.strIdx, b.strPos, b.snapNext = 0, 0, false
    Kit.rearm(b)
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

-- Where the creature was ago s back (its path, recorded each step), or
-- where it is now.
function Kit.past(b, ago, ctx)
    local P = b.path
    if not P or #P == 0 then return ctx and ctx.px, ctx and ctx.py end
    local i = math.max(1, #P - math.floor(ago / Kit.T.path.step + 0.5) + 1)
    return P[i][1], P[i][2]
end

-- How far a ray from (x, y) along (dx, dy) (a unit vector) runs before the
-- water's margin, and the wall it meets: "x" (a side) or "y" (top or bottom).
function Kit.toWall(ctx, x, y, dx, dy, margin)
    local W = ctx.world
    local m = margin or 40
    local x0, x1, y0, y1 = m, W.w - m, W.top + m, (W.zoneBottom or W.h) - m
    local best, wall = math.huge, nil
    if dx > 1e-6 then best, wall = (x1 - x) / dx, "x" elseif dx < -1e-6 then best, wall = (x0 - x) / dx, "x" end
    local ty
    if dy > 1e-6 then ty = (y1 - y) / dy elseif dy < -1e-6 then ty = (y0 - y) / dy end
    if ty and ty < best then best, wall = ty, "y" end
    return math.max(0, best), wall
end

-- A painted lane: a band w px wide through (x, y) along angle a, half px
-- each way (wall to wall by default). It brightens warn s, then is live
-- live s (spin: rad/s it turns about its middle while live). opts: w, warn,
-- live, half, spin, what (the cause of death), look (how it is drawn).
function Kit.lane(b, ctx, x, y, a, opts)
    ready(b)
    opts = opts or {}
    local T, k = Kit.T.lanes, b.k or 1
    local z = { x = x, y = y, a = a, half = opts.half or (ctx.world.w + ctx.world.h), w = (opts.w or T.w) * k,
        warn = opts.warn or T.warn, live = opts.live or T.live, spin = opts.spin, t = 0, on = false,
        what = opts.what or "lane", look = opts.look }
    b.lanes[#b.lanes + 1] = z
    return z
end

-- A salvo of parallel lanes (vertical: the water is wider than tall), one
-- on the creature, the rest SPACING apart either side.
function Kit.laneSalvo(b, ctx, opts)
    local T, k, W = Kit.T.lanes, b.k or 1, ctx.world
    local n = (opts and opts.n) or T.n
    local sp = ((opts and opts.spacing) or T.spacing) * k
    local first = -math.floor((n - 1) / 2)
    if rnd(b) < 0.5 then first = -math.ceil((n - 1) / 2) end
    for i = 0, n - 1 do
        local x = ctx.px + (first + i) * sp
        if x > 10 and x < W.w - 10 then Kit.lane(b, ctx, x, (W.top + (W.zoneBottom or W.h)) / 2, math.pi / 2, opts) end
    end
end

-- A mark at (x, y): a fuse, then it bursts. opts: r, fuse, what, look.
function Kit.mark(b, x, y, opts, ctx)
    ready(b)
    opts = opts or {}
    local M, k = Kit.T.marks, b.k or 1
    if ctx then
        local W = ctx.world
        x = math.max(20, math.min(W.w - 20, x))
        y = math.max(W.top + 40, math.min((W.zoneBottom or W.h) - 20, y))
    end
    local m = { x = x, y = y, t = 0, r = (opts.r or M.r) * k, fuse = opts.fuse or M.fuse, live = false,
        what = opts.what or "mark", look = opts.look }
    b.marks[#b.marks + 1] = m
    return m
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
    Kit.crack(b)                                       -- (and it stays off: Kit.rearm)
    if ctx and ctx.emit then ctx.emit("channelbreak", b.cx, b.cy) end
    return true
end

-- The channel completed: the boss enrages (its armor comes back only at a
-- phase: Kit.rearm).
function Kit.channelDone(b, ctx)
    b.channel = nil
    b.enraged = Kit.T.enrage.time
    if ctx and ctx.emit then ctx.emit("bossenrage", b.cx, b.cy) end
end

-- Marks -------------------------------------------------------------------------------

local function volley(b, ctx)
    local M = Kit.T.marks
    local k = b.k or 1
    Kit.mark(b, ctx.px, ctx.py, nil, ctx)
    local a0 = rnd(b) * 2 * math.pi
    for i = 1, M.around do
        local a = a0 + i / M.around * 2 * math.pi
        local r = M.spread * k * (0.8 + 0.4 * rnd(b))
        Kit.mark(b, ctx.px + math.cos(a) * r, ctx.py + math.sin(a) * r, nil, ctx)
    end
end

-- Whether a box is hurt by a bursting mark or a live lane, and by what.
function Kit.hurts(b, x, y, w, h)
    if not b.marks then return false end
    local cx, cy, half = x + w / 2, y + h / 2, (w + h) / 4
    for _, m in ipairs(b.marks) do
        if m.live and (cx - m.x) ^ 2 + (cy - m.y) ^ 2 <= (m.r + half) ^ 2 then return true, m.what or "mark" end
    end
    for _, z in ipairs(b.lanes or {}) do
        if z.on then
            local ux, uy = math.cos(z.a), math.sin(z.a)
            local along = (cx - z.x) * ux + (cy - z.y) * uy
            if math.abs(along) <= z.half then
                local across = math.abs(-(cx - z.x) * uy + (cy - z.y) * ux)
                if across <= z.w / 2 + half then return true, z.what end
            end
        end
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
        b.armor = b.armorMax
    end
    -- The armor back (Kit.rearm): said once, and the bar's flash runs down.
    if b.armorBack then
        b.armorBack = nil
        if ctx.emit then ctx.emit("armorregrow", b.cx, b.cy) end
    end
    b.armorFlash = math.max(0, (b.armorFlash or 0) - dt)
    -- The marks and lanes always run (no frozen effects).
    local M = T.marks
    for i = #b.marks, 1, -1 do
        local m = b.marks[i]
        m.t = m.t + dt
        local fuse = m.fuse or M.fuse
        if not m.live and m.t >= fuse then
            m.live = true
            if ctx.emit then ctx.emit("markburst", m.x, m.y, { r = m.r }) end
        end
        if m.t >= fuse + M.burst then table.remove(b.marks, i) end
    end
    for i = #b.lanes, 1, -1 do
        local z = b.lanes[i]
        z.t = z.t + dt
        if not z.on and z.t >= z.warn then
            z.on = true
            if ctx.emit then ctx.emit("laneburst", z.x, z.y, { look = z.look }) end
        end
        if z.on and z.spin then z.a = z.a + z.spin * dt end
        if z.t >= z.warn + z.live then table.remove(b.lanes, i) end
    end
    -- The creature's path.
    b.pathT = b.pathT + dt
    if b.pathT >= T.path.step and ctx.px then
        b.pathT = 0
        local P = b.path
        P[#P + 1] = { ctx.px, ctx.py }
        if #P > T.path.keep then table.remove(P, 1) end
    end
    if b.entering > 0 then return end
    b.enraged = math.max(0, b.enraged - dt)
    b.stunned = math.max(0, b.stunned - dt)
    b.recover = math.max(0, b.recover - dt)
    if (b.phase or 1) < 2 then return end
    -- Phase 2 on: the marks' salvos.
    b.markT = b.markT - dt
    if b.markT <= 0 and not b.salvo then
        b.markT = M.every
        -- (the salvos alternate: lanes, then marks)
        b.salvoKind = (b.salvoKind == "marks") and "lanes" or "marks"
        if b.salvoKind == "lanes" then
            Kit.laneSalvo(b, ctx, { look = b.rig and b.rig.LANE_LOOK })
        else
            b.salvo = { left = M.volleys, t = 0 }
        end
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
