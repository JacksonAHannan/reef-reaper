-- Reef Reaper -- the giant jellyfish, the first depth's boss. Pure Lua 5.1 /
-- LuaJIT: no LOVE calls.
--
-- The rework (the owner, 2026-12-01: "still pretty weird and clunky to
-- fight ... its tentacles would be way more segmented and flexible, like the
-- tentacles of the enemies when they're flowing and swimming"; their pick,
-- the drifting net, and the rule: "the tentacles are intangible except at
-- the tips where they're crackling with electricity, and then occasionally
-- after a telegraphed signal every tentacle lights up and is no longer
-- safe"). Only what crackles hurts.
--
-- One part, the bell: the core, its health the fight's. Eight long
-- tentacles hang from its rim, Verlet chains as the small jellies' (main.lua
-- fx.updateTentacles), trailing as it swims. The creature and its shots pass
-- through them, all but their tips, which crackle: a tip hurts. The bell
-- hurts only while it jets (it crackles then).
--   jet         its signature: pulses on the beat while it aims a lane past
--               the creature, a held coil, then it jets to the wall and
--               bounces once, its tentacles sweeping behind it like a net
--               (twice); the recoil leaves the bell open
--   lash        a tentacle draws back, its tip flaring (the tell), then whips
--               its tip at where the creature was: dash through it, or bite
--               the tip (a parry)
--   double      two lashes, one from each side, a beat apart
--   grab        two tentacles reach either side of the creature and close
--   spin        the bell turns, its tentacles flared into a turning pinwheel:
--               a ring of tips to slip inside (phase 3: overcharged, every
--               tentacle a spoke to dash through)
--   curtain     a column of crackling tips wall to wall with one gap (never
--               level with the creature) sweeps to a wall, and back with
--               another gap: on the creature's other side, or (no room
--               there) well away from the first
--   stab        three tentacles stab, 0.5 s apart, each where the creature
--               was half a second before (a shadow grows there first)
--   overcharge  its channel: the bell flares and light runs down every
--               tentacle; then every tentacle hurts, root to tip, fanned out
--               under it as it drifts after the creature. Three dash bites on
--               the bell break it (stunned, open, its armor gone); left
--               alone it discharges and the jellyfish enrages
-- What the bosses share (bosskit.lua; the owner's picks, 2026-12-01: "keeps
-- us moving and dodging, rewarding skill"): the bell is always hit, its
-- armor soaking first; the moves come in strings (T.strings) and each
-- string ends in a recovery, open; between moves it closes to the next
-- move's range (T.range), staying above the creature so its tentacles
-- reach; from phase 2, marks and Comb Jellies. Every move tells first; its
-- last FREEZE s are the dash window.

local Rig = require("rig")
local Kit = require("bosskit")

local Jelly = {}

local R = math.rad

-- Tuning (art px are drawn at the boss's S = 3 x its depth's scale; world px
-- at depth scale 1).
Jelly.T = {
    -- The bell's frame, its pivot, and its body (meta.parts.bell), in art px;
    -- the art's (assets/sprites/manifest.lua boss_jelly_bell), read again at
    -- load by Jelly.useArt.
    bell = { w = 97, h = 73, pivot = { 48, 29 }, box = { 6, 8, 85, 43 } },
    sockets = { core = { 0, -3 } },
    -- The tentacles: count hung along the rim (art px from the pivot, x from
    -- -half to half at y); n links over len px; the last tip of them
    -- crackles; r: the touch radius, px. drag, hang (px/s/s, down) and sway:
    -- the water; keep: how much of a link's pull on the next becomes speed.
    rim = { half = 38, y = 23 },
    tent = { count = 8, n = 40, len = 330, tip = 0.22, r = 7, drag = 0.88, hang = 1400, sway = 4, keep = 0.8 },
    hp = { bell = 450 },                              -- (Jelly.HP_SCALE: set from the scaling lab)
    tell = Kit.T.tell,                                -- (the bosses' own: bosskit.lua)
    -- strike: s the tip takes to whip out; hold: s it stays out, armed; limp:
    -- s the spent tentacle hangs dark; back: px the tip draws back through
    -- the tell; over: px past where the creature was that it stabs.
    lash = { strike = 0.16, hold = 0.2, limp = 0.8, ring = 5, back = 140, over = 25 },
    double = { gap = 0.45 },
    grab = { side = 150, close = 0.4, limp = 0.9 },
    -- The jet, its signature (the owner, 2026-12-01: "large predators
    -- hunting"): pulses on the beat while the lane tracks, then a held coil
    -- (drawn back coil px, still) through the freeze, a committed jet at speed
    -- that overshoots past the creature, and a recoil, open.
    jet = { pulses = 3, lane = 220, speed = 1500, recoil = 1.8, burst = 8, coil = 0.45, back = 50, over = 130, sweep = 0.35,
            bounce = 0.55, margin = 70 },                  -- (the bounce: this share of the first leg, at most)
    -- The curtain: px/s it sweeps, its gap and thickness (px), how far (px)
    -- the gap keeps from the creature's level.
    curtain = { speed = 620, gap = 170, thick = 26, away = 220 },
    -- The stabs: how many, s apart, each one's tell, and how long ago (s) the
    -- place it stabs was the creature's.
    stab = { n = 3, gap = 0.5, tell = 0.55, ago = 0.45 },
    -- time: s it spins; speed: rad/s; lag: how far a spoke's tip trails
    -- (rad); flare: s to flare out; dist: px it hunts above the creature.
    spin = { time = 3.2, speed = 1.6, lag = 0.7, flare = 0.6, dist = 300 },
    -- The overcharge, its channel: its tell, s live, the discharge's ring,
    -- the fan's half-spread, and how fast it drifts after the creature (of
    -- the chase).
    over = { tell = 1.4, live = 2.2, ring = 12, fan = R(55), follow = 0.4 },
    phases = { 0.66, 0.33 },                          -- health fractions where phases 2 and 3 begin
    -- The strings, by phase (bosskit.lua): each string's moves back to back,
    -- then a recovery, open.
    -- (when: the string is wanted only when the creature is so: bosskit.lua
    -- Kit.pick; near ones close in, far ones fill the room.)
    strings = {
        { { "lash", "lash", "jet", when = "near" }, { "curtain", when = "far" }, { "grab", "lash", "lash" },
          { "stab", "double" }, { "double", "jet" }, { "overcharge" } },
        { { "lash", "double", "jet", when = "near" }, { "curtain", "stab", when = "far" }, { "spin" },
          { "stab", "grab", "double" }, { "overcharge" }, { "double", "lash", "jet" } },
        { { "double", "stab", "jet", when = "near" }, { "curtain", "spin", when = "far" }, { "stab", "grab", "spin" },
          { "overcharge" }, { "lash", "double", "jet", "jet" }, { "curtain", "stab", when = "side" } },
    },
    -- Each move's range: px from the bell to the creature (it closes to the
    -- middle, above it, before the move starts).
    range = { lash = { 90, 330 }, double = { 90, 330 }, grab = { 110, 300 }, jet = { 200, 560 },
              stab = { 90, 330 }, curtain = { 0, 9999 },
              spin = { 0, 9999 }, overcharge = { 0, 9999 }, default = { 120, 320 } },
    parry = { mul = 5, open = 1.5, limp = 1.2 },
    dodgeOpen = 1.0,
    alarm = { rings = 2, n = 16, gap = 1.0, speed = 0.6 },
    beatUp = 1.15,                                    -- phase 3: the bell's metronome quickens
}
-- Boss length by health only (the owner, 2026-12-05: a run of about 20
-- minutes, bosses about 100 / 140 / 180 s for a median build; no act gates).
-- Set from the lab's boss step (lab/bossfight.lua, the ladder's builds with
-- their levels' stat buffs, dashing every 1.2 s, two seeds): the median of
-- the six creatures lands near 100 s (it was 26 s at x1).
-- Every part scales alike, so the armour (a share of the core), its regrowth
-- and the openings keep their proportions; Threat's and endless's multipliers apply on top.
Jelly.HP_SCALE = 3.3
Jelly.SUMMON = "diver"                                -- its summons, from phase 2: Comb Jellies (bosskit.lua)
Jelly.LANE_LOOK = "sting"                             -- (its painted lanes: crackling)
function Jelly.summonAt(b) return b.cx, b.cy + 30 * b.S end

-- Building -------------------------------------------------------------------------

-- Where tentacle j hangs: along the rim (it draws in as the bell squeezes).
function Jelly.root(b, j)
    local T = Jelly.T
    local u = (j - 0.5) / T.tent.count * 2 - 1           -- -1 .. 1 across the rim
    local sq = b.squeeze or 0
    local x = u * T.rim.half * (1 - 0.18 * sq)
    local y = T.rim.y - 3 * u * u
    return b.cx + x * b.S, b.cy + y * b.S * (1 + 0.1 * sq)
end

function Jelly.new(kind, def, world)
    local T = Jelly.T
    local k = world.scale or 1
    local S = 3 * k
    local b = { kind = kind, def = def, rig = Jelly, k = k, S = S, t = 0, sway = 0,
        cx = world.w / 2, targetY = world.top + 60 + T.bell.pivot[2] * S,
        entering = 2.0, parts = {}, list = {}, hazards = {}, open = 0, phase = 1, moveIdx = 0,
        seen = {}, move = nil, restT = 1.2, homeX = world.w / 2, spinA = 0, charge = 0, live = false,
        tents = {} }
    b.cy = -T.bell.h * S
    b.homeY = b.targetY
    local hp = T.hp.bell * Jelly.HP_SCALE
    local bell = { id = "bell", hp = hp, max = hp, dead = false, core = true, tell = false, tellT = 0 }
    b.parts.bell, b.parts.core = bell, bell           -- (boss.lua and game.lua read parts.core)
    b.list[1] = bell
    local n = T.tent.n
    local seg = T.tent.len * k / (n - 1)
    for j = 1, T.tent.count do
        local tt = { j = j, n = n, left = j <= T.tent.count / 2, x = {}, y = {}, px = {}, py = {},
            state = "drift", limpT = 0, g = {} }
        local rx, ry = Jelly.root(b, j)
        for i = 1, n do
            tt.x[i], tt.y[i] = rx, ry + (i - 1) * seg
            tt.px[i], tt.py[i] = tt.x[i], tt.y[i]
        end
        b.tents[j] = tt
    end
    return b
end

-- Sockets from the art (art px from the bell's pivot), when the manifest has them.
function Jelly.setSockets(list)
    for key, v in pairs(list or {}) do Jelly.T.sockets[key] = v end
    -- The rim from the old whips' anchors (the outer pair sets its reach).
    local w1, w4 = list and list.whip1, list and list.whip4
    if w1 and w4 then
        Jelly.T.rim.half = math.max(math.abs(w1[1]), math.abs(w4[1])) + 2
        local w2, w3 = list.whip2, list.whip3
        if w2 and w3 then Jelly.T.rim.y = (w2[2] + w3[2]) / 2 end
    end
end

-- The bell's geometry from the art's manifest (main.lua at load): its frame,
-- pivot, body box (meta.parts.bell) and its idle frame's anchors. Missing
-- entries keep the numbers above.
function Jelly.useArt(manifest)
    local e = manifest and manifest.boss_jelly_bell
    if not e then return false end
    local B = Jelly.T.bell
    B.w, B.h = e.frameW or B.w, e.frameH or B.h
    if e.pivot then B.pivot = { e.pivot[1], e.pivot[2] } end
    local meta = e.meta or e                             -- (the art tool writes them on the entry)
    local box = meta.parts and meta.parts.bell
    if box then B.box = { box.x or box[1], box.y or box[2], box.w or box[3], box.h or box[4] } end
    local idle = meta.anchors and meta.anchors.idle and meta.anchors.idle[1]
    if idle then
        local list = {}
        for key, v in pairs(idle) do list[key] = { v[1] - B.pivot[1], v[2] - B.pivot[2] } end
        Jelly.setSockets(list)
    end
    return true
end

function Jelly.socket(b, id)
    local s = Jelly.T.sockets[id] or Jelly.T.sockets.core
    return b.cx + s[1] * b.S, b.cy + s[2] * b.S
end

-- Geometry for boss.lua ----------------------------------------------------------------

local function bellBox(b)
    local T, S = Jelly.T.bell, b.S
    local bx = T.box
    local sq = 1 - 0.15 * (b.squeeze or 0)               -- (a squeezing bell draws in)
    local w, h = bx[3] * S, bx[4] * S * sq
    return b.cx + (bx[1] - T.pivot[1]) * S, b.cy + (bx[2] - T.pivot[2]) * S, w, h
end

function Jelly.box(b, part)
    return bellBox(b)
end

local function boxHitsBell(b, x, y, w, h)
    local bx, by, bw, bh = bellBox(b)
    return x < bx + bw and bx < x + w and y < by + bh and by < y + h
end

-- The first link (from link `from`) of tentacle tt whose capsule touches the
-- box (as a circle round its middle), or nil.
local function touches(b, tt, from, x, y, w, h)
    local T = Jelly.T.tent
    local cx, cy = x + w / 2, y + h / 2
    local r = T.r * b.k + (w + h) / 4
    local X, Y = tt.x, tt.y
    local reach = T.len * b.k + r
    if (X[1] - cx) ^ 2 + (Y[1] - cy) ^ 2 > reach * reach then return nil end
    local r2 = r * r
    for i = from, tt.n - 1 do
        if Rig.segDist2(cx, cy, X[i], Y[i], X[i + 1], Y[i + 1]) <= r2 then return i end
    end
    return nil
end

-- Where a tentacle's crackling tip begins (its link).
function Jelly.tipFrom()
    local T = Jelly.T.tent
    return math.floor(T.n * (1 - T.tip))
end

-- How much of tentacle tt crackles now: from link (nil: none of it). A
-- spent tentacle hangs dark; a coiling one holds its charge in (it glows,
-- building) until it flares at the freeze, so its tip rising past the
-- creature through the tell is fair; overcharged, all of it.
function Jelly.liveFrom(b, tt)
    if b.live then return 1 end
    if tt.state == "limp" or (tt.state == "coil" and not tt.lit) then return nil end
    return Jelly.tipFrom()
end

-- The part a box touches (a shot, a bite), or nil: the bell. A bite (who
-- "bite", game.lua biteBoss) on a lashing or grabbing tip takes it, the bell
-- answering (onBite: a parry).
function Jelly.hitTest(b, x, y, w, h, who)
    if who == "bite" and b.move then
        for _, tt in ipairs(b.tents) do
            if tt.parry and (tt.lit or tt.armed) and touches(b, tt, Jelly.tipFrom(), x, y, w, h) then
                b.biteTip = tt
                return b.parts.bell
            end
        end
    end
    if boxHitsBell(b, x, y, w, h) then return b.parts.bell end
    return nil
end

-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Jelly.DODGEABLE = { lash = true, grab = true, jet = true, spin = true, stab = true, curtain = true }

-- Whether a box touching the jellyfish is hurt, and by what (the cause of
-- death: "sting" a drifting tip, a move's name, or "overcharge"): only what
-- crackles hurts. A strike touching it counts before a drifting tip that
-- touches it too (the close dodge reads it).
function Jelly.hurts(b, x, y, w, h)
    if b.entering > 0 then return false end
    local m = b.move
    if m and m.kind == "jet" and m.stage == "go" and boxHitsBell(b, x, y, w, h) then return true, "jet" end
    local z = m and m.kind == "curtain" and m.wall
    if z then                                             -- the curtain: all but its gap
        local cx, cy, half = x + w / 2, y + h / 2, (w + h) / 4
        if math.abs(cx - z.x) <= z.thick / 2 + half and not (cy - half > z.gapY - z.gap / 2 and cy + half < z.gapY + z.gap / 2) then
            return true, "curtain"
        end
    end
    local tip = Jelly.tipFrom()
    local found
    for _, tt in ipairs(b.tents) do
        local from = Jelly.liveFrom(b, tt)
        local i = from and touches(b, tt, from, x, y, w, h)
        if i then
            if tt.what and not (b.live and i < tip) then return true, tt.what end
            found = found or ((b.live and i < tip) and "overcharge") or (b.sweeping and "jet")
                or (b.live and "overcharge") or "sting"
        end
    end
    if found then return true, found end
    return false
end

function Jelly.shielded(b, part)
    return b.entering > 0
end

function Jelly.isOpen(b)
    return (b.open or 0) > 0
end


-- The tentacles ---------------------------------------------------------------------

-- One step of tentacle tt: Verlet links that drag in the water, hang, sway,
-- and keep their length; its goal (a move's) pulls them:
--   point  the links from `from` toward (x, y), the tip most
--   spoke  every link toward its place on a spoke from (x, y) at angle a,
--          its tip trailing lag rad
--   fan    every link toward its place on a straight line from the root at
--          angle a
-- k: how hard (1/s).
local function stepTent(b, tt, dt)
    local T = Jelly.T.tent
    local n = tt.n
    local seg = T.len * b.k / (n - 1)
    local X, Y, PX, PY = tt.x, tt.y, tt.px, tt.py
    local rx, ry = Jelly.root(b, tt.j)
    X[1], Y[1], PX[1], PY[1] = rx, ry, rx, ry
    local drag = (tt.state == "limp") and 0.94 or T.drag
    local g = T.hang * b.k * dt * dt
    local sw = T.sway * b.k * dt
    local ph = tt.j * 1.7
    local t = b.t
    for i = 2, n do
        local f = (i - 1) / (n - 1)
        local vx, vy = (X[i] - PX[i]) * drag, (Y[i] - PY[i]) * drag
        PX[i], PY[i] = X[i], Y[i]
        X[i] = X[i] + vx + sw * math.sin(t * 1.9 - i * 0.22 + ph) * (0.3 + f)
        Y[i] = Y[i] + vy + g
    end
    local G = tt.goal
    if G then
        local rate = 1 - math.exp(-G.k * dt)
        local kind = G.kind
        if kind == "point" then
            local from = math.max(2, math.floor(n * (G.from or 0.45)))
            for i = from, n do
                local w = ((i - from + 1) / (n - from + 1)) ^ 1.5 * rate
                X[i], Y[i] = X[i] + (G.x - X[i]) * w, Y[i] + (G.y - Y[i]) * w
            end
        else
            for i = 2, n do
                local f = (i - 1) / (n - 1)
                local gx, gy, w
                if kind == "spoke" then
                    local a = G.a - G.lag * f
                    local s = G.r0 + (i - 1) * seg * 0.97
                    gx, gy, w = G.x + math.cos(a) * s, G.y + math.sin(a) * s, rate
                else                                      -- fan
                    local s = (i - 1) * seg * 0.96
                    gx, gy, w = rx + math.cos(G.a) * s, ry + math.sin(G.a) * s, rate
                end
                X[i], Y[i] = X[i] + (gx - X[i]) * w, Y[i] + (gy - Y[i]) * w
            end
        end
    end
    -- Inextensible: each link keeps its length. Most of that pull is kept
    -- out of its speed (KEEP), so a sudden tug on the root (a jet's coil)
    -- drags the tentacle after it instead of whipping its tip over the bell.
    local keep = T.keep
    for i = 2, n do
        local dx, dy = X[i] - X[i - 1], Y[i] - Y[i - 1]
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 1e-6 then
            local nx, ny = X[i - 1] + dx / d * seg, Y[i - 1] + dy / d * seg
            PX[i], PY[i] = PX[i] + (nx - X[i]) * keep, PY[i] + (ny - Y[i]) * keep
            X[i], Y[i] = nx, ny
        end
    end
end

-- A goal of one kind, kept in the tentacle's own table (no garbage a tick).
local function goal(tt, kind, k)
    local G = tt.g
    G.kind, G.k = kind, k
    tt.goal = G
    return G
end

-- Moves ------------------------------------------------------------------------------

local function ready(tt) return not tt.busy and tt.state ~= "limp" end

-- The ready tentacle (on a side: left true, right false, any nil) whose tip
-- is nearest the creature.
local function nearestTent(b, ctx, left)
    local best, bd
    for _, tt in ipairs(b.tents) do
        if ready(tt) and (left == nil or tt.left == left) then
            local d = (tt.x[tt.n] - ctx.px) ^ 2 + (tt.y[tt.n] - ctx.py) ^ 2
            if not bd or d < bd then best, bd = tt, d end
        end
    end
    return best
end

-- Start a move (or skip it when it cannot be done). Returns the move or nil.
local function startMove(b, kind, ctx)
    local m = { kind = kind, t = 0, stage = "tell" }
    if kind == "lash" then
        local tt = nearestTent(b, ctx)
        if not tt then return nil end
        m.tents = { tt }
    elseif kind == "double" or kind == "grab" then
        local a, c = nearestTent(b, ctx, true), nearestTent(b, ctx, false)
        if not (a and c) then return startMove(b, "lash", ctx) end
        if kind == "double" then
            -- the nearer lashes first
            local da = (a.x[a.n] - ctx.px) ^ 2 + (a.y[a.n] - ctx.py) ^ 2
            local dc = (c.x[c.n] - ctx.px) ^ 2 + (c.y[c.n] - ctx.py) ^ 2
            if dc < da then a, c = c, a end
        end
        m.tents = { a, c }
        m.mx, m.my = ctx.px, ctx.py
    elseif kind == "spin" or kind == "overcharge" then
        m.tents = {}
        for _, tt in ipairs(b.tents) do if not tt.busy then m.tents[#m.tents + 1] = tt end end
        m.dir = (ctx.px < b.cx) and 1 or -1
        m.live = kind == "overcharge" or b.phase >= 3       -- (phase 3's spin is overcharged)
    elseif kind == "jet" then
        m.x0, m.y0 = b.cx, b.cy
    elseif kind == "stab" then
        -- three tentacles, the nearest the creature first
        m.tents = {}
        for _ = 1, Jelly.T.stab.n do
            local tt = nearestTent(b, ctx)
            if not tt then break end
            tt.busy = m
            m.tents[#m.tents + 1] = tt
        end
        if #m.tents == 0 then return nil end
    elseif kind == "curtain" then
        local C, W = Jelly.T.curtain, ctx.world
        m.dir = (ctx.px > b.cx) and 1 or -1                -- (toward the creature first)
        m.side = (math.floor(b.t * 3) % 2 == 0) and 1 or -1
        m.x = b.cx
        m.gapY = Jelly.curtainGap(ctx, ctx.py, m.side * C.away * b.k)
    end
    m.tell = Kit.tell(b, kind)
    if m.live then m.tell = math.max(m.tell, Jelly.T.over.tell) end
    if kind == "overcharge" then Kit.channelStart(b) end
    b.seen[kind] = true
    for _, tt in ipairs(m.tents or {}) do tt.busy = m end
    ctx.emit("bosstell", b.cx, b.cy, { part = "bell", move = kind, live = m.live })
    return m
end

-- A curtain's gap: off from the creature's level by off px (the other way
-- when that would leave the water). A returning curtain's (was: the first
-- gap) keeps at least |off| from the first, toward the middle if need be.
function Jelly.curtainGap(ctx, py, off, was)
    local W = ctx.world
    local lo, hi = W.top + 110, (W.zoneBottom or W.h) - 90
    local y = py + off
    if y < lo or y > hi then y = py - off end
    if was and math.abs(y - was) < math.abs(off) then
        y = (was > (lo + hi) / 2) and was - math.abs(off) * 1.3 or was + math.abs(off) * 1.3
    end
    return math.max(lo, math.min(hi, y))
end

local function endMove(b, m)
    for _, tt in ipairs(m.tents or {}) do
        if tt.busy == m then tt.busy = nil end
        tt.fixX, tt.fixY = nil, nil
        tt.lit, tt.armed, tt.parry, tt.goal, tt.what, tt.aimX, tt.charge = false, false, false, nil, nil, nil, nil
        if tt.state ~= "limp" then tt.state = "drift" end
    end
    b.live, b.charge, b.sweeping = false, 0, false
    b.lane, b.marker, b.coiled = nil, nil, false
    b.channel = nil
    b.move = nil
    Kit.moveDone(b, Jelly.T.strings)                  -- (the next in its string, or a recovery)
end

local function alarm(b, x, y)
    b.alarms = b.alarms or {}
    local A = Jelly.T.alarm
    for k = 0, A.rings - 1 do b.alarms[#b.alarms + 1] = { t = -k * A.gap, x = x, y = y } end
end

local function shoot(b, ctx, x, y, ang, speed, pat)
    pat = pat or {}
    pat.tint = b.kind
    ctx.fire(x, y, ang, speed, pat)
end

local function ringShots(b, ctx, x, y, n, speed)
    for k = 0, n - 1 do shoot(b, ctx, x, y, b.t * 0.7 + k / n * 2 * math.pi, speed) end
end

-- A lash of tentacle tt, t s into it (its tell, tell s). Through the tell
-- the tip draws back up and away, tracking the creature, and flares in the
-- freeze, when the aim locks; then it whips round and stabs through where
-- the creature was, held there a moment, armed; then it cracks (a ring of
-- shots) and hangs dark.
local function lashTent(b, tt, t, tell, ctx, what)
    if t < 0 or (tt.state == "limp" and tt.cracked) then return end
    local L, fz = Jelly.T.lash, Jelly.T.tell.freeze
    local rx, ry = tt.x[1], tt.y[1]
    if tt.fixX then tt.aimX, tt.aimY = tt.fixX, tt.fixY               -- (a stab: where the creature was)
    elseif t < tell - fz or not tt.aimX then tt.aimX, tt.aimY = ctx.px, ctx.py end
    local dx, dy = tt.aimX - rx, tt.aimY - ry
    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
    local ux, uy = dx / d, dy / d
    tt.parry = true
    if t < tell then
        tt.state, tt.armed, tt.cracked = "coil", false, false
        tt.lit = t >= tell - fz
        tt.charge = math.min(1, t / tell)
        local G = goal(tt, "point", 5)
        G.from = 0.4
        G.x, G.y = rx - ux * L.back * b.k, ry - math.abs(uy) * L.back * b.k * 0.5 - 40 * b.k
    elseif t < tell + L.strike + L.hold then
        tt.state, tt.lit, tt.armed, tt.what = "lash", true, true, what
        local G = goal(tt, "point", 26)
        G.from = 0.35
        G.x, G.y = tt.aimX + ux * L.over * b.k, tt.aimY + uy * L.over * b.k
    else
        if not tt.cracked then
            tt.cracked = true
            ctx.move = what
            ringShots(b, ctx, tt.x[tt.n], tt.y[tt.n], L.ring, ctx.pelletSpeed * 0.7)
            ctx.emit("jellycrack", tt.x[tt.n], tt.y[tt.n])
        end
        tt.state, tt.lit, tt.armed, tt.parry, tt.goal, tt.what = "limp", false, false, false, nil, nil
        tt.limpT = L.limp
    end
end

-- A grab's tentacle (side -1 left of the creature, 1 right): its tip
-- reaches beside the creature through the tell (tracking, then locked),
-- then both close on where it was, armed.
local function grabTent(b, m, tt, side, t)
    if tt.state == "limp" and tt.cracked then return end
    local Gr, fz = Jelly.T.grab, Jelly.T.tell.freeze
    tt.parry = true
    if t < m.tell then
        tt.state, tt.armed = "coil", false
        tt.lit = t >= m.tell - fz
        tt.charge = math.min(1, t / m.tell)
        local G = goal(tt, "point", 4)
        G.from = 0.35
        G.x, G.y = m.mx + side * Gr.side * b.k, m.my - 20 * b.k
    elseif t < m.tell + Gr.close then
        local u = (t - m.tell) / Gr.close
        tt.state, tt.lit, tt.armed, tt.what = "lash", true, true, "grab"
        local G = goal(tt, "point", 22)
        G.from = 0.35
        G.x, G.y = m.mx + side * Gr.side * b.k * (1 - u * u), m.my
    else
        tt.cracked = true
        tt.state, tt.lit, tt.armed, tt.parry, tt.goal, tt.what = "limp", false, false, false, nil, nil
        tt.limpT = Gr.limp
    end
end

-- The spin: through the tell the bell pulses (phase 3: the overcharge's
-- light runs down); then it turns, its tentacles flared into spokes, their
-- tips trailing.
local function spin(b, m, t, dt)
    local T = Jelly.T
    local Sp, fz = T.spin, T.tell.freeze
    if t < m.tell then
        b.squeeze = 0.5 + 0.5 * math.sin(t / m.tell * math.pi * 4)
        if m.live then b.charge = t / m.tell end
        for _, tt in ipairs(m.tents) do tt.lit = t >= m.tell - fz end
        return false
    end
    local st = t - m.tell
    local ramp = math.min(1, st / Sp.flare)
    b.spinA = b.spinA + m.dir * Sp.speed * dt * ramp
    if m.live then b.live, b.charge = true, 1 end
    local N = T.tent.count
    local px, py = b.cx, b.cy + 10 * b.S
    for _, tt in ipairs(m.tents) do
        tt.state, tt.lit, tt.armed, tt.what = "spin", false, true, "spin"
        local G = goal(tt, "spoke", 7 * ramp + 0.5)
        G.x, G.y = px, py
        G.a = b.spinA + (tt.j - 1) / N * 2 * math.pi
        G.lag = m.dir * Sp.lag
        G.r0 = T.rim.half * b.S * 0.5
    end
    return st >= Sp.time
end

-- The overcharge: through the tell, light runs down every tentacle (b.charge)
-- as they fan out under the bell; then they crackle root to tip while it
-- drifts after the creature; then the discharge (a ring of shots) and it
-- hangs spent, open.
local function overcharge(b, m, t, ctx)
    local O = Jelly.T.over
    local N = Jelly.T.tent.count
    local live = t >= m.tell
    for _, tt in ipairs(m.tents) do
        local u = (tt.j - 0.5) / N * 2 - 1
        local G = goal(tt, "fan", live and 3 or 2)
        G.a = math.pi / 2 - u * O.fan                 -- (the left ones down and to the left)
        tt.state = "charge"
        tt.what = live and "overcharge" or nil
    end
    if not live then
        b.charge = t / m.tell
        b.squeeze = 0.3 + 0.7 * (t / m.tell)
        return false
    end
    if t < m.tell + O.live then
        b.live, b.charge = true, 1
        return false
    end
    ctx.move = "overcharge"
    ringShots(b, ctx, b.cx, b.cy, O.ring, ctx.pelletSpeed * 0.6)
    ctx.emit("jellyzap", b.cx, b.cy)
    ctx.emit("bossslam", b.cx, b.cy)
    Kit.channelDone(b, ctx)                           -- (not broken: it enrages)
    return true
end

local function updateMove(b, m, dt, ctx)
    local T = Jelly.T
    m.t = m.t + dt
    local t = m.t
    local fz = T.tell.freeze
    if m.kind == "lash" then
        lashTent(b, m.tents[1], t, m.tell, ctx, "lash")
        return t >= m.tell + T.lash.strike + T.lash.hold + 0.15
    elseif m.kind == "double" then
        lashTent(b, m.tents[1], t, m.tell, ctx, "lash")
        lashTent(b, m.tents[2], t - T.double.gap, m.tell, ctx, "lash")
        return t >= m.tell + T.double.gap + T.lash.strike + T.lash.hold + 0.15
    elseif m.kind == "grab" then
        if t < m.tell - fz then m.mx, m.my = ctx.px, ctx.py end
        local a, c = m.tents[1], m.tents[2]
        local sa = (a.x[1] <= c.x[1]) and -1 or 1
        grabTent(b, m, a, sa, t)
        grabTent(b, m, c, -sa, t)
        if t < m.tell + T.grab.close then
            local mk = b.mark or {}
            b.mark = mk
            mk.kind, mk.x, mk.y, mk.r, mk.locked = "net", m.mx, m.my, T.grab.side * b.k, t >= m.tell - fz
            b.marker = mk
        else
            if b.marker then ctx.emit("jellycrack", m.mx, m.my) end
            b.marker = nil
        end
        return t >= m.tell + T.grab.close + 0.3
    elseif m.kind == "stab" then
        local St = T.stab
        local tell = math.max(Kit.T.tell.floor, St.tell * Kit.tempo(b))
        local shadows = m.shadows or {}
        m.shadows = shadows
        for k, tt in ipairs(m.tents) do
            local tk = t - (k - 1) * St.gap
            if tk >= 0 and not tt.fixX then tt.fixX, tt.fixY = Kit.past(b, St.ago, ctx) end
            lashTent(b, tt, tk, tell, ctx, "stab")
            local sh = shadows[k] or {}
            shadows[k] = sh
            sh.x, sh.y = tt.fixX, tt.fixY
            sh.u = (tt.fixX and tk < tell) and math.max(0, tk / tell) or nil
        end
        return t >= (#m.tents - 1) * St.gap + tell + T.lash.strike + T.lash.hold + 0.15
    elseif m.kind == "curtain" then
        local C, W = T.curtain, ctx.world
        if t < m.tell then
            -- the tentacles flare to the sides; the gap shown, then locked
            for _, tt in ipairs(b.tents) do
                if not tt.busy then tt.lit = t >= m.tell - fz end
            end
            local mk = b.mark or {}
            b.mark = mk
            mk.kind, mk.x, mk.y, mk.gap, mk.locked = "gap", m.x, m.gapY, C.gap * b.k, t >= m.tell - fz
            b.marker = mk
            return false
        end
        if not m.wall then
            b.marker = nil
            m.wall = { x = m.x, gapY = m.gapY, gap = C.gap * b.k, thick = C.thick * b.k, vx = m.dir * C.speed * b.k }
            ctx.emit("jellycurtain", m.x, m.gapY)
        end
        local z = m.wall
        z.x = z.x + z.vx * dt
        local edge = (z.vx > 0) and (z.x >= W.w - 20) or (z.x <= 20)
        if edge then
            if m.turned then return true end
            -- back across, with another gap
            m.turned = true
            z.vx = -z.vx
            z.gapY = Jelly.curtainGap(ctx, ctx.py, -m.side * C.away * b.k, z.gapY)
            ctx.emit("jellycurtain", z.x, z.gapY)
        end
        return false
    elseif m.kind == "spin" then
        return spin(b, m, t, dt)
    elseif m.kind == "overcharge" then
        return overcharge(b, m, t, ctx)
    elseif m.kind == "jet" then
        local Lg = T.jet
        if m.stage == "tell" then
            -- Three pulses on the beat; the lane tracks, then freezes.
            b.squeeze = 0.5 - 0.5 * math.cos(t / m.tell * Lg.pulses * 2 * math.pi)
            if t < m.tell - fz then
                m.x1 = math.max(b.S * 40, math.min(ctx.world.w - b.S * 40, ctx.px))
                m.y1 = math.max(b.cy, math.min(ctx.py, ctx.world.zoneBottom - T.bell.h * b.S * 0.35))
            end
            -- The held coil: drawn back from the lane, squeezed and still.
            if t >= m.tell - Lg.coil then
                local dx, dy = m.x1 - m.x0, m.y1 - m.y0
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                b.squeeze = 1
                b.cx = b.cx + (m.x0 - dx / d * Lg.back * b.k - b.cx) * math.min(1, dt * 16)
                b.cy = b.cy + (m.y0 - dy / d * Lg.back * b.k - b.cy) * math.min(1, dt * 16)
                b.coiled = true
            end
            local ln = b.laneT or {}
            b.laneT = ln
            ln.x0, ln.y0, ln.x1, ln.y1, ln.w, ln.locked = b.cx, b.cy, m.x1, m.y1, Lg.lane, t >= m.tell - fz
            b.lane = ln
            if t >= m.tell then
                m.stage, m.t = "go", 0
                b.coiled = false
                b.sweeping = true
                -- Committed: on past the creature to the wall (it bounces
                -- off it once: the go's second leg).
                local dx, dy = m.x1 - b.cx, m.y1 - b.cy
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                m.ux, m.uy = dx / d, dy / d
                m.x0, m.y0 = b.cx, b.cy
                local run, wall = Kit.toWall(ctx, b.cx, b.cy, m.ux, m.uy, Lg.margin * b.k)
                m.wall = wall
                m.x1, m.y1 = b.cx + m.ux * run, b.cy + m.uy * run
                m.leg = run
                m.dur = math.max(0.15, run / (Lg.speed * b.k))
                ctx.emit("bosscharge", b.cx, b.cy)
            end
        elseif m.stage == "go" then
            b.squeeze = 1
            local u = math.min(1, t / m.dur)
            b.cx, b.cy = m.x0 + (m.x1 - m.x0) * u * u, m.y0 + (m.y1 - m.y0) * u * u
            if u >= 1 and not m.bounced and m.wall then
                -- Off the wall, once: a shorter second leg.
                b.lane = nil
                m.bounced = true
                if m.wall == "x" then m.ux = -m.ux else m.uy = -m.uy end
                local run, wall = Kit.toWall(ctx, b.cx, b.cy, m.ux, m.uy, Lg.margin * b.k)
                run = math.min(run, m.leg * Lg.bounce)
                m.x0, m.y0 = b.cx, b.cy
                m.x1, m.y1 = b.cx + m.ux * run, b.cy + m.uy * run
                m.dur, m.t = math.max(0.12, run / (Lg.speed * b.k)), 0
                ctx.move = "jet"
                ringShots(b, ctx, b.cx, b.cy, math.floor(Lg.burst / 2), ctx.pelletSpeed * 0.75)
                ctx.emit("bossslam", b.cx, b.cy)
            elseif u >= 1 then
                b.lane = nil
                m.stage, m.t = "recoil", 0
                ctx.move = "jet"
                ringShots(b, ctx, b.cx, b.cy, Lg.burst, ctx.pelletSpeed * 0.75)
                ctx.emit("bossslam", b.cx, b.cy)
                b.open = math.max(b.open, Lg.recoil)
            end
        else
            b.sweeping = t < Lg.sweep                          -- (its tips still sweeping through)
            b.squeeze = -0.6                                     -- deflated, where it ended
            b.cy = math.max(b.targetY, b.cy - 30 * b.k * dt)     -- (drifting up a little)
            b.homeX, b.homeY = b.cx, b.cy
            if t >= Lg.recoil then b.squeeze = 0; return true end
        end
        return false
    end
    return true
end

-- The phase: by the bell's health.
local function phaseOf(b)
    local bell = b.parts.bell
    local f = bell.max > 0 and bell.hp / bell.max or 0
    if f <= Jelly.T.phases[2] then return 3 end
    if f <= Jelly.T.phases[1] then return 2 end
    return 1
end

function Jelly.update(b, dt, ctx)
    b.t = b.t + dt
    b.ctx = ctx                                       -- (onBite's channel bites emit through it)
    local bell = b.parts.bell
    if bell.flash then
        bell.flash = bell.flash - dt
        if bell.flash <= 0 then bell.flash = nil end
    end
    -- The tentacles always move (no frozen effects), even while it enters.
    for _, tt in ipairs(b.tents) do
        if tt.busy and tt.busy ~= b.move then             -- (its move is gone: let it go)
            tt.busy, tt.lit, tt.armed, tt.parry, tt.what, tt.aimX, tt.charge = nil, false, false, false, nil, nil, nil
            if tt.state ~= "limp" then tt.state = "drift" end
        end
        tt.limpT = math.max(0, tt.limpT - dt)
        if tt.state == "limp" and tt.limpT <= 0 and not tt.busy then tt.state, tt.cracked = "drift", false end
        if not tt.busy then tt.goal = nil end
        stepTent(b, tt, dt)
    end
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        local k = 1 - b.entering / 2.0
        local e = 1 - (1 - k) * (1 - k)
        local top = -Jelly.T.bell.h * b.S
        b.cy = top + (b.targetY - top) * e
        return
    end
    b.sway = b.sway + dt
    b.open = math.max(0, b.open - dt)
    local phase = phaseOf(b)
    if phase ~= b.phase then
        b.phase = phase
        Kit.resetStrings(b)
        alarm(b, b.cx, b.cy)
        ctx.emit("bossphase", b.cx, b.cy, { phase = phase })
    end
    -- The alarm rings in their turn.
    if b.alarms then
        local A = Jelly.T.alarm
        for i = #b.alarms, 1, -1 do
            local a = b.alarms[i]
            a.t = a.t + dt
            if a.t >= 0 then
                ctx.move = "alarm"
                ringShots(b, ctx, a.x, a.y, A.n, ctx.pelletSpeed * A.speed)
                table.remove(b.alarms, i)
            end
        end
    end
    -- Its place: the chase (bosskit.lua), above the creature, unless a jet
    -- holds it. Stunned, it sags; recovering, it hangs where it is.
    local T = Jelly.T
    local holding = b.move and b.move.kind == "jet" and b.move.stage ~= "tell"
    b.lookX, b.lookY = ctx.px, ctx.py
    local m = b.move
    if Kit.stunned(b) then
        b.cy = math.min(b.cy + 25 * b.k * dt, ctx.world.zoneBottom - 200 * b.k)
        b.squeeze = -0.5
        for _, tt in ipairs(b.tents) do
            if not tt.busy then tt.state, tt.limpT = "limp", math.max(tt.limpT, 0.2) end
        end
    elseif not holding and not b.coiled then
        b.squeeze = 0.35 * (0.5 - 0.5 * math.cos(b.t * 2.2 * (b.phase >= 3 and T.beatUp or 1)))
        if Kit.recovering(b) and not m then
            b.squeeze = -0.4                              -- spent, open, hanging where it is
        else
            local dist, mul
            if m then
                if m.kind == "spin" then dist, mul = T.spin.dist, 1
                elseif m.kind == "overcharge" then dist, mul = 200, T.over.follow end
            else
                local r = T.range[Kit.peek(b, T.strings, ctx)] or T.range.default
                dist, mul = math.min(r[2], (r[1] + math.min(r[2], 600)) / 2), 1
            end
            if dist then
                local ux, uy = math.sin(b.sway * 0.4) * 0.6, -1          -- (above it, swaying to its sides)
                local d = math.sqrt(ux * ux + uy * uy)
                local wx, wy = Kit.standOff(b, ctx, dist * b.k, ux / d, uy / d)
                Kit.approach(b, dt, ctx, wx, math.max(b.targetY, wy) + math.sin(b.sway * 1.1) * 6 * b.k, mul)
            end
        end
    end
    -- The moves: its strings, one move at a time; each starts once the
    -- creature is in its range (or after the chase's wait).
    if m then
        if updateMove(b, m, dt, ctx) then endMove(b, m) end
    elseif not Kit.stunned(b) then
        b.restT = b.restT - dt
        if b.restT <= 0 then
            local kind = Kit.peek(b, T.strings, ctx)
            local r = T.range[kind] or T.range.default
            b.chaseT = (b.chaseT or 0) + dt
            if Kit.inRange(ctx, b.cx, b.cy, { r[1] * b.k, r[2] * b.k }) or b.chaseT >= Kit.T.chase.wait then
                b.chaseT = 0
                local _, first = Kit.advance(b, T.strings, ctx)
                if first then b.snapNext = false end
                local mv = startMove(b, kind, ctx)
                if mv then b.move = mv else Kit.moveDone(b, T.strings) end   -- (it cannot: on with the string)
            end
        end
    end
end

-- A dash bite (game.lua biteBoss) that took a lashing or grabbing tip
-- (hitTest, who "bite"): a parry. Five times the bite (on the bell), the
-- tentacle dark and limp, the move broken off, the bell open. Returns the
-- bite's multiplier.
function Jelly.onBite(b, part)
    local tt = b.biteTip
    b.biteTip = nil
    -- The overcharge's channel: three dash bites on the bell break it.
    if not tt and b.channel and b.move and b.move.kind == "overcharge" and part and part.core then
        if Kit.channelBite(b, b.ctx) then
            endMove(b, b.move)
            for _, t2 in ipairs(b.tents) do t2.state, t2.limpT, t2.cracked = "limp", Kit.T.channel.stun, true end
        end
        return 1
    end
    local P = Jelly.T.parry
    if tt and tt.parry and (tt.lit or tt.armed) and b.move then
        b.open = math.max(b.open, P.open)
        b.parried = (b.parried or 0) + 1
        b.strPos = 1e9                                    -- (a parry ends its string: it recovers, open)
        endMove(b, b.move)
        tt.state, tt.limpT, tt.cracked = "limp", P.limp, true
        return P.mul
    end
    return 1
end

return Jelly
