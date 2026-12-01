-- Reef Reaper -- the giant jellyfish, the first depth's boss (the boss rework,
-- 2026-11-30: "a giant jellyfish with the kind of dynamic tentacles that
-- smaller enemies have, except used as the main form of attack, kind of like
-- whips ... modular, highly detailed, and large enough to justify being
-- called bosses"). Pure Lua 5.1 / LuaJIT: no LOVE calls. The design and its
-- timings: research/boss-rework.md 2 and 4 (local).
--
-- A rigged boss (boss.lua hands it its calls): a bell, four whips and two
-- oral arms, each a part with its own health. The whips and arms are chains
-- (rig.lua) hung from the bell's sockets, so they swing, coil and crack.
--   bell    the core: shielded except in a window (b.open), after a committed
--           move (a lunge's recoil, a curtain), or once every whip is gone
--   whip1-4 the weapon, one lead move at a time; only the last LETHAL share
--           of a whip hurts, and only while armed (lit); the root is a safe
--           pocket. A limp whip takes double damage.
--   arm_l/r short oral arms that fire sting volleys
-- Every move tells first (TELL; the first time a move is seen, longer), and
-- its last FREEZE s are the dash window (the aim stops tracking, a flash).
-- Two moves that each force a dash are at least a dash's regrowth apart.
-- Thin fronts (a lash, a shock ring, the curtain) are dashed through; lanes
-- (the bell's lunge) are dashed out of sideways.
--
-- Hazards that are not parts (rings, clouds, the curtain, the reaching
-- columns) live in b.hazards; Jelly.hurts reads them with the armed whips
-- and the bell. Shots go through ctx.fire, as the other bosses'.

local Rig = require("rig")

local Jelly = {}

local R = math.rad

-- Tuning (art px are drawn at the boss's S = Boss.SCALE x its depth's scale).
Jelly.T = {
    -- The bell's frame, its pivot, and its body (the hit box: meta.parts.bell),
    -- in art px; the art's (assets/sprites/manifest.lua boss_jelly_bell), read
    -- again at load by Jelly.useArt.
    bell = { w = 97, h = 73, pivot = { 48, 29 }, box = { 6, 8, 85, 43 } },
    -- Where the chains hang, art px from the bell's pivot: the art's anchors
    -- on its idle frame (meta.anchors).
    sockets = { whip1 = { -36, 20 }, whip2 = { -18, 23 }, whip3 = { 18, 23 }, whip4 = { 37, 20 },
                arm_l = { -4, 27 }, arm_r = { 4, 27 }, core = { 0, -3 } },
    whip = { n = 24, seg = 8, lethal = 0.3, r = { 3.5, 2.5, 1.5, 2.5 } },   -- r: root, mid, thin, tip (art px)
    arm = { n = 8, seg = 9, r = 3 },
    hp = { bell = 180, whip = 45, arm = 45 },        -- (Jelly.HP_SCALE: set from the scaling lab)
    tell = { first = 1.3, standard = 0.9, snap = 0.6, floor = 0.6, freeze = 0.25 },
    -- follow: s the whip stays armed after its root stops, while the trailing
    -- tip carries through (it lags about 40 degrees), then it cracks.
    -- start: the range the sweep may start in (a left whip; the right ones
    -- mirror it); lead: how far before the creature it starts; windup: how far
    -- past that the coil draws it back.
    lash = { sweep = R(160), time = 0.25, follow = 0.2, limp = 1.4, ring = 6,
             start = { R(100), R(215) }, lead = R(15), windup = R(30) },
    drop = { ring = { thick = 28, speed = 400, life = 1.2 }, cloud = { r = 70, life = 2 }, planted = 1.2, hit = 0.12 },
    pincer = { gap = 1.0, limp = 1.0 },
    reach = { cols = { 3, 5 }, lead = 0.7, step = 0.35, height = 190, w = 34, life = 0.4, planted = 0.8 },
    curtain = { thick = 80, speed = 500, gap = 220, bare = 1.5 },
    -- The lunge, its signature (the owner, 2026-12-01: "large predators
    -- hunting"): pulses on the beat while the lane tracks, then a held coil
    -- (drawn back coil px, still) through the freeze, a committed strike at
    -- speed that overshoots past the creature, and a recoil to punish.
    lunge = { pulses = 3, lane = 220, speed = 1500, recoil = 1.8, burst = 10, coil = 0.45, back = 50, over = 130 },
    volley = { n = 5, spread = 0.16, speed = 1.25, rest = 1.0 },
    alarm = { rings = 2, n = 16, gap = 1.0, speed = 0.6 },
    net = { close = 0.5, limp = 1.5, reach = 260 },
    phases = { 0.66, 0.33 },                          -- health fractions where phases 2 and 3 begin
    -- The moves in turn, by phase (each picks the whips it needs; one with
    -- no whip left to use is skipped).
    -- (2026-12-01: quick strikes to dash through or parry, the slow area
    -- patterns rarer.)
    moves = {
        { "lash", "lunge", "drop", "lash", "volley", "lash" },
        { "lash", "curtain", "pincer", "lunge", "lash", "reaching", "drop", "lunge" },
        { "lunge", "curtain", "pincer", "lash", "lunge", "net", "reaching", "lash" },
    },
    rest = 0.45,                                      -- s between moves
    -- Hunting: it drifts toward and round the creature, dist px above it
    -- (follow: how quickly its place follows; circle: its drift to the sides).
    hunt = { dist = 280, follow = 0.7, circle = 140, low = 0.42 },
    parry = { mul = 5, open = 1.5, limp = 1.4 },
    dodgeOpen = 1.0,
    breakMul = 0.85,                                  -- tells after each broken whip (never under the floor)
    breakWindow = 0.4,                                -- s more of a window for each broken whip
    bare = { every = 6 },                             -- no whips left: a lunge every 6 s, the bell open between
    beatUp = 1.15,                                    -- phase 3: the bell's metronome quickens
}
Jelly.HP_SCALE = 1

local OUTER, INNER = { "whip1", "whip4" }, { "whip2", "whip3" }
local LEFT = { whip1 = true, whip2 = true, arm_l = true }

-- Building -------------------------------------------------------------------------

function Jelly.new(kind, def, world)
    local T = Jelly.T
    local k = world.scale or 1
    local S = 3 * k
    local b = { kind = kind, def = def, rig = Jelly, k = k, S = S, t = 0, sway = 0,
        cx = world.w / 2, targetY = world.top + 60 + T.bell.pivot[2] * S,
        entering = 2.0, parts = {}, list = {}, hazards = {}, open = 0, phase = 1, moveIdx = 0,
        seen = {}, move = nil, restT = 1.2, broken = 0, homeX = world.w / 2 }
    b.cy = -T.bell.h * S
    b.homeY = b.targetY
    local function part(id, hp, extra)
        local p = { id = id, hp = hp * Jelly.HP_SCALE, max = hp * Jelly.HP_SCALE, dead = false, tell = false, tellT = 0 }
        for key, v in pairs(extra or {}) do p[key] = v end
        b.parts[id] = p
        b.list[#b.list + 1] = p
        return p
    end
    part("bell", T.hp.bell, { core = true })
    b.parts.core = b.parts.bell                       -- (boss.lua and game.lua read parts.core)
    for i = 1, 4 do
        local id = "whip" .. i
        local p = part(id, T.hp.whip, { whip = true, left = LEFT[id], state = "idle", st = 0 })
        local sx, sy = Jelly.socket(b, id)
        p.chain = Rig.chain(T.whip.n, T.whip.seg * S, sx, sy, Jelly.restAngle(p))
    end
    for _, id in ipairs({ "arm_l", "arm_r" }) do
        local p = part(id, T.hp.arm, { arm = true, left = LEFT[id] })
        local sx, sy = Jelly.socket(b, id)
        p.chain = Rig.chain(T.arm.n, T.arm.seg * S, sx, sy, math.pi / 2)
    end
    return b
end

-- Sockets from the art (art px from the bell's pivot), when the manifest has them.
function Jelly.setSockets(list)
    for key, v in pairs(list or {}) do Jelly.T.sockets[key] = v end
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
    local squeeze = b.squeeze or 0                    -- (a squeezing bell draws its margin in)
    return b.cx + s[1] * b.S * (1 - 0.18 * squeeze), b.cy + s[2] * b.S * (1 + 0.1 * squeeze)
end

-- A whip's hanging angle: down, splayed outward a little.
function Jelly.restAngle(p)
    local out = (p.id == "whip1" or p.id == "whip4") and 0.32 or 0.12
    return math.pi / 2 + (p.left and out or -out)
end

-- Geometry for boss.lua ----------------------------------------------------------------

local function bellBox(b)
    local T, S = Jelly.T.bell, b.S
    local bx = T.box
    local sq = 1 - 0.15 * (b.squeeze or 0)               -- (a squeezing bell draws in)
    local w, h = bx[3] * S, bx[4] * S * sq
    return b.cx + (bx[1] - T.pivot[1]) * S, b.cy + (bx[2] - T.pivot[2]) * S, w, h
end

-- A part's box (effects, aim): the bell's body, or a chain's middle stretch.
function Jelly.box(b, part)
    if part.core then return bellBox(b) end
    local c = part.chain
    local i = math.max(1, math.floor(c.n * (part.whip and 0.6 or 0.5)))
    local x, y = c.x[i], c.y[i]
    local r = 14 * b.k
    return x - r, y - r, 2 * r, 2 * r
end

local function whipRadius(b, i, n)
    local r = Jelly.T.whip.r
    local f = i / (n - 1)
    local v = (f < 0.35) and r[1] or (f < 0.7) and r[2] or (f < 0.95) and r[3] or r[4]
    return v * b.S + 3
end

local function boxHitsBell(b, x, y, w, h)
    local bx, by, bw, bh = bellBox(b)
    return x < bx + bw and bx < x + w and y < by + bh and by < y + h
end

-- The part a box touches (a shot, a bite), the bell last (the limbs hang
-- in front of it), or nil.
function Jelly.hitTest(b, x, y, w, h)
    for _, p in ipairs(b.list) do
        if not p.dead and p.chain then
            local rad = p.whip and function(i) return whipRadius(b, i, p.chain.n) end or (Jelly.T.arm.r * b.S + 3)
            if Rig.hits(p.chain, x, y, w, h, rad) then return p end
        end
    end
    local bell = b.parts.bell
    if not bell.dead and boxHitsBell(b, x, y, w, h) then return bell end
    return nil
end

-- Whether touching this box hurts: the bell's body, an armed whip's lethal
-- stretch, and the hazards. (A whip's root, an arm, or an unarmed whip: no.)
-- Whether a box touching the jellyfish is hurt, and by what (the cause of
-- death: "touch", "lash", or the hazard's move).
Jelly.HAZARD_MOVE = { ring = "shock", cloud = "sting", column = "reach", curtain = "curtain" }
-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Jelly.DODGEABLE = { lash = true, lunge = true, reach = true }
function Jelly.hurts(b, x, y, w, h)
    if b.entering > 0 then return false end
    if not b.parts.bell.dead and boxHitsBell(b, x, y, w, h) then
        local m = b.move
        return true, (m and m.kind == "lunge" and m.stage == "go") and "lunge" or "touch"
    end
    local T = Jelly.T
    for i = 1, 4 do
        local p = b.parts["whip" .. i]
        if not p.dead and p.armed then
            local c = p.chain
            local from = math.floor(c.n * (1 - T.whip.lethal))
            local sub = { n = c.n - from + 1, x = {}, y = {} }
            for j = from, c.n do sub.x[j - from + 1], sub.y[j - from + 1] = c.x[j], c.y[j] end
            if Rig.hits(sub, x, y, w, h, function(j) return whipRadius(b, from + j - 1, c.n) end) then return true, "lash" end
        end
    end
    local cx, cy = x + w / 2, y + h / 2
    local half = math.max(w, h) / 2
    for _, z in ipairs(b.hazards) do
        if z.live then
            if z.kind == "ring" then
                local d = math.sqrt((cx - z.x) ^ 2 + (cy - z.y) ^ 2)
                if math.abs(d - z.r) <= z.thick / 2 + half then return true, Jelly.HAZARD_MOVE.ring end
            elseif z.kind == "cloud" then
                if (cx - z.x) ^ 2 + (cy - z.y) ^ 2 <= (z.r + half) ^ 2 then return true, Jelly.HAZARD_MOVE.cloud end
            elseif z.kind == "column" then
                if cx + half > z.x - z.w / 2 and cx - half < z.x + z.w / 2 and cy + half > z.top and cy - half < z.bottom then
                    return true, Jelly.HAZARD_MOVE.column
                end
            elseif z.kind == "curtain" then
                if cx + half > z.x - z.thick / 2 and cx - half < z.x + z.thick / 2
                   and not (cy - half > z.gapY - z.gap / 2 and cy + half < z.gapY + z.gap / 2) then
                    return true, Jelly.HAZARD_MOVE.curtain
                end
            end
        end
    end
    return false
end

function Jelly.shielded(b, part)
    if b.entering > 0 then return true end
    if not part.core then return false end
    if b.open > 0 then return false end
    -- With every whip and arm broken, nothing guards the bell.
    local limb = false
    for _, p in ipairs(b.list) do
        if not p.core and not p.dead then limb = true; break end
    end
    if not limb then return false end
    if b.bare and not (b.move and b.move.kind == "lunge" and b.move.stage ~= "recoil") then return false end
    return true
end

-- The damage a part takes from a hit of amount (a limp whip, double).
function Jelly.damageMul(b, part)
    if part.whip and part.state == "limp" then return 2 end
    return 1
end

-- Moves ------------------------------------------------------------------------------

-- (A whip limp from a parry sits out the moves until it recovers.)
local function ready(p) return not p.dead and (p.limpT or 0) <= 0 end

local function alive(b, ids)
    local out = {}
    for _, id in ipairs(ids) do if ready(b.parts[id]) then out[#out + 1] = b.parts[id] end end
    return out
end

local function whips(b)
    local out = {}
    for i = 1, 4 do local p = b.parts["whip" .. i]; if ready(p) then out[#out + 1] = p end end
    return out
end

-- A move's tell: the first sight of it is long; then standard; shortened by
-- broken whips (never under the floor); quicker in phase 3.
local function tellFor(b, kind, snap)
    local T = Jelly.T.tell
    local t = snap and T.snap or (b.seen[kind] and T.standard or T.first)
    t = t * (Jelly.T.breakMul ^ b.broken)
    if b.phase >= 3 then t = t / Jelly.T.beatUp end
    return math.max(T.floor, t)
end

local function nearestTo(list, x)
    local best, bd
    for _, p in ipairs(list) do
        local d = math.abs(p.chain.x[1] - x)
        if not bd or d < bd then best, bd = p, d end
    end
    return best
end

-- Start a move (or skip it when it cannot be done). Returns the move or nil.
local function startMove(b, kind, ctx)
    local m = { kind = kind, t = 0, stage = "tell" }
    if kind == "lash" then
        local list = (b.phase == 1) and alive(b, OUTER) or whips(b)
        if #list == 0 then list = whips(b) end
        if #list == 0 then return nil end
        -- The whip on the creature's side, so the sweep crosses it.
        local w = nearestTo(list, ctx.px)
        m.whips = { w }
        m.tell = tellFor(b, kind)
    elseif kind == "pincer" then
        local o, i = alive(b, OUTER), alive(b, INNER)
        if #o == 0 or #i == 0 then return startMove(b, "lash", ctx) end
        local first = nearestTo(o, ctx.px)
        local second
        for _, p in ipairs(i) do if p.left ~= first.left then second = p end end
        second = second or i[1]
        m.whips = { first, second }
        m.tell = tellFor(b, kind)
    elseif kind == "drop" then
        local list = whips(b)
        if #list == 0 then return nil end
        m.whips = { nearestTo(list, ctx.px) }
        m.tell = tellFor(b, kind)
        m.mx, m.my = ctx.px, ctx.py
    elseif kind == "reaching" then
        local list = alive(b, INNER)
        if #list == 0 then list = whips(b) end
        if #list == 0 then return nil end
        m.whips = list
        -- 3, 4, 5 columns in turn (no new randomness: escalation is by density).
        b.reaches = (b.reaches or 0) + 1
        local lo, hi = Jelly.T.reach.cols[1], Jelly.T.reach.cols[2]
        local n = lo + (b.reaches - 1) % (hi - lo + 1)
        local W = ctx.world
        local left = ctx.px < W.w / 2
        m.cols = {}
        for c = 1, n do
            local u = (c - 0.5) / n
            m.cols[c] = { x = W.w * (left and (0.08 + 0.84 * u) or (0.92 - 0.84 * u)), at = (c - 1) * Jelly.T.reach.step }
        end
        m.tell = tellFor(b, kind)
    elseif kind == "curtain" then
        local list = whips(b)
        if #list < 2 then return nil end
        m.whips = list
        m.tell = math.max(tellFor(b, kind), Jelly.T.tell.first * 0.92)
        m.fromLeft = ctx.px >= ctx.world.w / 2
        m.gapY = math.max(ctx.world.top + 160, math.min(ctx.world.zoneBottom - 60, ctx.py))
    elseif kind == "net" then
        local list = whips(b)
        if #list < 3 then return startMove(b, "lunge", ctx) end
        m.whips = list
        m.tell = math.max(tellFor(b, kind), 1.3)
        m.mx, m.my = ctx.px, ctx.py
    elseif kind == "lunge" then
        m.tell = tellFor(b, kind)
        m.x0, m.y0 = b.cx, b.cy
    elseif kind == "volley" then
        local arms = alive(b, { "arm_l", "arm_r" })
        if #arms == 0 then return nil end
        m.arms = arms
        m.tell = tellFor(b, kind, true)
    end
    b.seen[kind] = true
    for _, w in ipairs(m.whips or {}) do w.busy = m end
    for _, a in ipairs(m.arms or {}) do a.tell = true end
    ctx.emit("bosstell", b.cx, b.cy, { part = (m.whips and m.whips[1] and m.whips[1].id) or "bell", move = kind })
    return m
end

local function endMove(b, m)
    for _, w in ipairs(m.whips or {}) do
        if w.busy == m then w.busy = nil end
        w.armed = false
    end
    for _, a in ipairs(m.arms or {}) do a.tell = false end
    b.move = nil
    b.restT = b.bare and Jelly.T.bare.every or Jelly.T.rest
end

local function alarm(b, ctx, x, y)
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

-- A whip's pose: its state's root angle and bends, then the chain swings.
local function driveWhip(b, p, dt)
    local c = p.chain
    local sx, sy = Jelly.socket(b, p.id)
    local rest = Jelly.restAngle(p)
    local ang, pose, k, damp = rest, nil, 0.12, 0.93
    local sway = math.sin(b.t * 1.3 + (p.left and 0 or 1.7) + p.id:byte(-1)) * 0.22
    if p.state == "idle" then
        -- (leaning toward the creature it hunts)
        local lean = 0
        if b.lookX then
            local d = (math.atan2(b.lookY - sy, b.lookX - sx) - rest + math.pi) % (2 * math.pi) - math.pi
            lean = math.max(-0.45, math.min(0.45, d)) * 0.55
        end
        ang = rest + sway + lean
        pose = p.idlePose or {}
        for i = 1, c.n - 1 do pose[i] = math.sin(b.t * 2.1 - i * 0.45 + p.id:byte(-1)) * 0.06 end
        p.idlePose = pose
    elseif p.state == "coil" or p.state == "lash" then
        ang, pose, k, damp = p.ang, p.pose, p.k or 0.35, 0.9
    elseif p.state == "limp" then
        ang, k, damp = rest + (p.left and 0.4 or -0.4), 0.04, 0.95
    elseif p.state == "aim" or p.state == "planted" or p.state == "net" then
        ang, pose, k, damp = p.ang, p.pose, p.k or 0.4, 0.88
    end
    Rig.swing(c, dt, sx, sy, ang, pose, k, damp)
end

local function driveArm(b, p, dt)
    local sx, sy = Jelly.socket(b, p.id)
    local pose = p.pose or {}
    for i = 1, p.chain.n - 1 do pose[i] = math.sin(b.t * 2.6 - i * 0.6 + (p.left and 0 or 1.3)) * 0.12 end
    p.pose = pose
    Rig.swing(p.chain, dt, sx, sy, math.pi / 2 + (p.left and 0.08 or -0.08), pose, 0.2, 0.9)
end

-- The lash. Through the coil the whip tracks the creature (the angle from
-- its root) and draws back past it (the wind-up); at the freeze it locks and
-- its tip flashes; at the release the root sweeps at a steady speed from
-- LEAD before the creature through SWEEP, so the front reaches the creature
-- about 0.1 s after the release: a dash pressed in the freeze or just after
-- carries it through. The tip stays armed through the follow-through, then
-- cracks (a ring of shots) and the whip goes limp.
local function lashWhip(b, p, m, t, ctx, tell)
    local L = Jelly.T.lash
    local freeze = Jelly.T.tell.freeze
    local c = p.chain
    local dir = p.left and 1 or -1                    -- (the left whips' sweep turns the angle down: up-left, down, right)
    if t < tell - freeze or not p.aim then
        p.aim = math.atan2(ctx.py - c.y[1], ctx.px - c.x[1])
    end
    -- Where the sweep starts, kept on its side: the left whips sweep down
    -- from up-left, the right ones mirror them.
    local lo, hi = L.start[1], L.start[2]
    local start = p.aim + dir * L.lead
    if p.left then start = math.max(lo, math.min(hi, start))
    else start = math.max(math.pi - hi, math.min(math.pi - lo, start)) end
    local rest = Jelly.restAngle(p)
    if t < tell then
        p.state = "coil"
        local u = math.min(1, t / math.max(0.2, tell - freeze))
        local back = start + dir * L.windup
        p.ang = rest + (back - rest) * (u * u * (3 - 2 * u))
        p.pose = p.pose or {}
        for i = 1, c.n - 1 do p.pose[i] = math.sin(i * 0.55) * 0.04 * u * dir end   -- a slight S drawn back (it must stay near its full reach)
        p.k = 0.3
        p.lit = t >= tell - freeze                                                   -- the freeze: the tip flashes
        p.armed = false
    elseif t < tell + L.time + L.follow then
        p.state = "lash"
        p.armed, p.lit = true, true
        local s = math.min(L.time, t - tell)
        p.ang = start - dir * L.sweep * (s / L.time)    -- a steady sweep, then held through the follow-through
        p.pose = nil
        p.k = 0.5
        p.cracked = false
    else
        if not p.cracked then
            p.cracked = true
            ctx.move = "lash"
            ringShots(b, ctx, c.x[c.n], c.y[c.n], L.ring, ctx.pelletSpeed * 0.7)
            ctx.emit("jellycrack", c.x[c.n], c.y[c.n])
        end
        p.state, p.armed, p.lit = "limp", false, false
        p.aim = nil
    end
end

local function updateMove(b, m, dt, ctx)
    local T = Jelly.T
    m.t = m.t + dt
    local t = m.t
    if m.kind == "lash" then
        local p = m.whips[1]
        if p.dead then return true end
        lashWhip(b, p, m, t, ctx, m.tell)
        return t >= m.tell + T.lash.time + T.lash.follow + T.lash.limp
    elseif m.kind == "pincer" then
        local a, c = m.whips[1], m.whips[2]
        local gap = T.pincer.gap
        if not a.dead then lashWhip(b, a, m, t, ctx, m.tell) end
        if not c.dead then lashWhip(b, c, m, t, ctx, m.tell + gap) end
        return t >= m.tell + gap + T.lash.time + T.lash.follow + T.pincer.limp
    elseif m.kind == "drop" then
        local p = m.whips[1]
        if p.dead then return true end
        local D = T.drop
        if t < m.tell then
            -- Lift overhead; the marker tracks the creature, then freezes.
            p.state, p.k = "aim", 0.25
            p.ang = R(-90) + (p.left and -0.25 or 0.25)
            p.pose = nil
            if t < m.tell - T.tell.freeze then
                local reach = T.whip.n * T.whip.seg * b.S * 0.92
                local sx, sy = p.chain.x[1], p.chain.y[1]
                local dx, dy = ctx.px - sx, ctx.py - sy
                local d = math.sqrt(dx * dx + dy * dy)
                if d > reach then dx, dy = dx / d * reach, dy / d * reach end
                m.mx, m.my = sx + dx, sy + dy
            end
            p.lit = t >= m.tell - T.tell.freeze
            b.marker = { x = m.mx, y = m.my, locked = p.lit, kind = "drop" }
        elseif t < m.tell + D.hit then
            p.state, p.armed, p.lit = "lash", true, true
            p.ang = math.atan2(m.my - p.chain.y[1], m.mx - p.chain.x[1])
            p.k = 0.65
        else
            if not m.landed then
                m.landed = true
                b.marker = nil
                ctx.emit("jellyslam", m.mx, m.my)
                b.hazards[#b.hazards + 1] = { kind = "ring", x = m.mx, y = m.my, r = 10, thick = D.ring.thick,
                    speed = D.ring.speed, life = D.ring.life, t = 0, live = true }
                b.hazards[#b.hazards + 1] = { kind = "cloud", x = m.mx, y = m.my, r = D.cloud.r, life = D.cloud.life, t = 0, live = true }
            end
            p.state, p.armed, p.lit = "planted", false, false
            p.k = 0.2
        end
        return t >= m.tell + D.hit + D.planted
    elseif m.kind == "reaching" then
        local Rc = T.reach
        local W = ctx.world
        for _, w in ipairs(m.whips) do
            w.state, w.ang, w.pose, w.k = "aim", R(90), nil, 0.2        -- down into the seabed
        end
        for _, col in ipairs(m.cols) do
            local tc = t - m.tell - col.at
            if not col.warned and t >= m.tell - Rc.lead + col.at and t < m.tell + col.at then
                col.warned = true
                b.hazards[#b.hazards + 1] = { kind = "warn", x = col.x, y = W.zoneBottom, life = Rc.lead, t = 0 }
            end
            if tc >= 0 and not col.up then
                col.up = true
                b.hazards[#b.hazards + 1] = { kind = "column", x = col.x, w = Rc.w, bottom = W.zoneBottom + 20,
                    top = W.zoneBottom - Rc.height, life = Rc.life + Rc.planted, armedFor = Rc.life, t = 0, live = true }
                ctx.emit("jellyreach", col.x, W.zoneBottom)
            end
        end
        local last = m.cols[#m.cols].at
        return t >= m.tell + last + Rc.life + Rc.planted
    elseif m.kind == "curtain" then
        local C = T.curtain
        local W = ctx.world
        b.squeeze = (t < m.tell) and (0.5 + 0.5 * math.sin(t / m.tell * math.pi * 4)) or 0
        for _, w in ipairs(m.whips) do
            w.state, w.pose, w.k = "aim", nil, 0.25
            w.ang = m.fromLeft and R(180) or R(0)
        end
        if t >= m.tell and not m.wall then
            m.wall = { kind = "curtain", x = m.fromLeft and -C.thick or W.w + C.thick, thick = C.thick,
                gapY = m.gapY, gap = C.gap, life = 99, t = 0, live = true, vx = m.fromLeft and C.speed or -C.speed }
            b.hazards[#b.hazards + 1] = m.wall
            ctx.emit("jellycurtain", m.wall.x, m.gapY)
            b.open = math.max(b.open, C.bare + T.breakWindow * b.broken)
        end
        if t < m.tell then b.marker = { x = m.fromLeft and 40 or W.w - 40, y = m.gapY, kind = "gap", gap = C.gap } else b.marker = nil end
        if m.wall and (m.wall.x < -2 * C.thick or m.wall.x > W.w + 2 * C.thick) then
            m.wall.live, m.wall.life = false, 0
            return true
        end
        return false
    elseif m.kind == "net" then
        local N = T.net
        local n = #m.whips
        if t < m.tell then
            b.homeY = b.targetY - 30 * b.k
            local spread = R(150)
            for i, w in ipairs(m.whips) do
                w.state, w.pose, w.k = "net", nil, 0.3
                local u = (n > 1) and (i - 1) / (n - 1) or 0.5
                w.ang = R(90) + (u - 0.5) * spread * 2
            end
            b.marker = { x = m.mx, y = m.my, kind = "net", locked = t >= m.tell - T.tell.freeze }
        elseif t < m.tell + N.close then
            b.marker = nil
            local u = (t - m.tell) / N.close
            for i, w in ipairs(m.whips) do
                w.armed, w.lit = true, true
                local start = R(90) + (((n > 1) and (i - 1) / (n - 1) or 0.5) - 0.5) * R(150) * 2
                local aim = math.atan2(m.my - w.chain.y[1], m.mx - w.chain.x[1])
                w.ang = start + (aim - start) * (u * u)
                w.k = 0.45
            end
        else
            for _, w in ipairs(m.whips) do w.state, w.armed, w.lit = "limp", false, false end
            b.homeY = b.targetY
        end
        return t >= m.tell + N.close + N.limp
    elseif m.kind == "lunge" then
        local Lg = T.lunge
        if m.stage == "tell" then
            -- Three pulses on the beat; the lane tracks, then freezes.
            b.squeeze = 0.5 - 0.5 * math.cos(t / m.tell * Lg.pulses * 2 * math.pi)
            if t < m.tell - T.tell.freeze then
                m.x1 = math.max(b.S * 40, math.min(ctx.world.w - b.S * 40, ctx.px))
                m.y1 = math.max(b.cy, math.min(ctx.py, ctx.world.zoneBottom - Jelly.T.bell.h * b.S * 0.35))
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
            b.lane = { x0 = b.cx, y0 = b.cy, x1 = m.x1, y1 = m.y1, w = Lg.lane, locked = t >= m.tell - T.tell.freeze }
            if t >= m.tell then
                m.stage, m.t = "go", 0
                b.coiled = false
                -- Committed: past the creature by over px, kept in the water.
                local dx, dy = m.x1 - b.cx, m.y1 - b.cy
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                local W = ctx.world
                m.x0, m.y0 = b.cx, b.cy
                m.x1 = math.max(b.S * 40, math.min(W.w - b.S * 40, m.x1 + dx / d * Lg.over * b.k))
                m.y1 = math.max(W.top + 40, math.min(W.zoneBottom - Jelly.T.bell.h * b.S * 0.35, m.y1 + dy / d * Lg.over * b.k))
                m.dur = math.max(0.15, math.sqrt((m.x1 - m.x0) ^ 2 + (m.y1 - m.y0) ^ 2) / (Lg.speed * b.k))
                ctx.emit("bosscharge", b.cx, b.cy)
            end
        elseif m.stage == "go" then
            b.squeeze = 1
            local u = math.min(1, t / m.dur)
            b.cx, b.cy = m.x0 + (m.x1 - m.x0) * u * u, m.y0 + (m.y1 - m.y0) * u * u
            if u >= 1 then
                b.lane = nil
                m.stage, m.t = "recoil", 0
                ctx.move = "lunge"
                ringShots(b, ctx, b.cx, b.cy, Lg.burst, ctx.pelletSpeed * 0.75)
                ctx.emit("bossslam", b.cx, b.cy)
                b.open = math.max(b.open, Lg.recoil + T.breakWindow * b.broken)
            end
        else
            b.squeeze = -0.6                                     -- deflated
            local u = math.min(1, t / Lg.recoil)
            local e = u * u * (3 - 2 * u)
            b.cx, b.cy = m.x1 + (b.homeX - m.x1) * e, m.y1 + (b.homeY - m.y1) * e
            if t >= Lg.recoil then b.squeeze = 0; return true end
        end
        return false
    elseif m.kind == "volley" then
        local V = T.volley
        for _, a in ipairs(m.arms) do a.lit = t < m.tell end
        if t >= m.tell and not m.fired then
            m.fired = true
            ctx.move = "volley"
            for _, a in ipairs(m.arms) do
                if not a.dead then
                    local c = a.chain
                    local x, y = c.x[c.n], c.y[c.n]
                    local base = math.atan2(ctx.py - y, ctx.px - x)
                    for k = 1, V.n do shoot(b, ctx, x, y, base + (k - (V.n + 1) / 2) * V.spread, ctx.pelletSpeed * V.speed) end
                end
            end
        end
        return t >= m.tell + V.rest
    end
    return true
end

-- The hazards' lives.
local function updateHazards(b, dt)
    local list = b.hazards
    for i = #list, 1, -1 do
        local z = list[i]
        z.t = z.t + dt
        if z.kind == "ring" then z.r = z.r + z.speed * dt end
        if z.kind == "curtain" then z.x = z.x + z.vx * dt end
        if z.kind == "column" then z.live = z.t < z.armedFor end
        if z.t >= z.life then table.remove(list, i) end
    end
end

-- The phase: by the whole boss's health (every part counts).
local function phaseOf(b)
    local hp, max = 0, 0
    for _, p in ipairs(b.list) do hp, max = hp + p.hp, max + p.max end
    local f = max > 0 and hp / max or 0
    if f <= Jelly.T.phases[2] then return 3 end
    if f <= Jelly.T.phases[1] then return 2 end
    return 1
end

function Jelly.update(b, dt, ctx)
    b.t = b.t + dt
    for _, p in ipairs(b.list) do
        if p.flash then
            p.flash = p.flash - dt
            if p.flash <= 0 then p.flash = nil end
        end
        p.tellT = p.tell and (p.tellT + dt) or 0
    end
    -- The chains always move (no frozen effects), even while it enters.
    for _, p in ipairs(b.list) do
        if not p.dead and p.whip then
            p.limpT = math.max(0, (p.limpT or 0) - dt)
            if not p.busy and p.state ~= "idle" and p.limpT <= 0 then p.state, p.armed, p.lit = "idle", false, false end
            driveWhip(b, p, dt)
        elseif not p.dead and p.arm then
            driveArm(b, p, dt)
        end
    end
    updateHazards(b, dt)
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
    -- Breaks: a whip gone fires the alarm and quickens the rest.
    local broken = 0
    for i = 1, 4 do if b.parts["whip" .. i].dead then broken = broken + 1 end end
    if broken > b.broken then
        for i = 1, 4 do
            local p = b.parts["whip" .. i]
            if p.dead and not p.stumped then
                p.stumped = true
                local c = p.chain
                alarm(b, ctx, c.x[1], c.y[1])
                ctx.emit("jellystump", c.x[1], c.y[1])
            end
        end
        b.broken = broken
    end
    b.bare = broken >= 4
    local phase = phaseOf(b)
    if phase ~= b.phase then
        b.phase, b.moveIdx = phase, 0
        alarm(b, ctx, b.cx, b.cy)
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
    -- Its place: hovering and swaying at the top, unless a move holds it.
    local holding = b.move and b.move.kind == "lunge" and b.move.stage ~= "tell"
    b.lookX, b.lookY = ctx.px, ctx.py
    if not holding and not b.coiled then
        -- Hunting: drifting toward and round the creature, a little above it.
        local W, Hn = ctx.world, Jelly.T.hunt
        local wantX = math.max(W.w * 0.15, math.min(W.w * 0.85, ctx.px + math.sin(b.sway * 0.35) * Hn.circle * b.k))
        local wantY = math.max(b.targetY, math.min(W.top + (W.zoneBottom - W.top) * Hn.low, ctx.py - Hn.dist * b.k))
        local f = math.min(1, dt * Hn.follow)
        b.homeX = b.homeX + (wantX - b.homeX) * f
        b.homeY = b.homeY + (wantY - b.homeY) * f
        b.cx = b.cx + (b.homeX - b.cx) * math.min(1, dt * 1.5)
        b.cy = b.cy + (b.homeY + math.sin(b.sway * 1.1) * 6 * b.k - b.cy) * math.min(1, dt * 2)
        if not (b.move and (b.move.kind == "curtain" or b.move.kind == "lunge")) then
            b.squeeze = 0.5 - 0.5 * math.cos(b.t * 2.2 * (b.phase >= 3 and Jelly.T.beatUp or 1))
            b.squeeze = b.squeeze * 0.35
        end
    end
    -- The moves, one at a time.
    if b.move then
        if updateMove(b, b.move, dt, ctx) then endMove(b, b.move) end
    else
        b.restT = b.restT - dt
        if b.restT <= 0 then
            local list
            if b.bare then
                list = { "lunge" }
                b.restT = Jelly.T.bare.every
            else
                list = Jelly.T.moves[b.phase]
            end
            for _ = 1, #list do
                b.moveIdx = b.moveIdx % #list + 1
                local m = startMove(b, list[b.moveIdx], ctx)
                if m then b.move = m; break end
            end
        end
    end
end


-- A dash bite on part (game.lua biteBoss): on a whip mid-lash (lit or armed),
-- a parry: five times the bite, the whip limp, the move broken off, the bell
-- open. Returns the bite's multiplier.
function Jelly.onBite(b, part)
    local P = Jelly.T.parry
    if part.whip and (part.armed or part.lit) and b.move then
        part.armed, part.lit = false, false
        part.state, part.limpT = "limp", P.limp
        b.open = math.max(b.open, P.open)
        b.parried = (b.parried or 0) + 1
        endMove(b, b.move)
        part.busy = nil
        return P.mul
    end
    return 1
end
return Jelly
