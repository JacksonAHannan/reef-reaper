-- Reef Reaper -- the gulper, the second depth's boss reworked (the owner,
-- 2026-12-02: "With the jaw, I was thinking more like a hinge that elongates
-- and extends like a snake eating an egg, like how gulper eels behave in real
-- life"; their picks: swallowed, bite out; the moves rebuilt around the
-- mouth; research/gulper-rework.md, local). Pure Lua: no LOVE calls. A rigged
-- boss (boss.lua builds it for the eel's def while Boss.GULPER is on, as it
-- is since it shipped, 2026-12-06; the old eel.lua stays dormant behind the
-- switch's off).
--
-- The real one (Wikipedia, "Pelican eel"): a loosely hinged lower jaw, a
-- quarter of its length, hinged at the base of the head; hunting, the mouth
-- unfolds and then inflates on stretchy skin; it lunge-feeds, swallows prey
-- larger than itself, and its stomach stretches; tiny eyes; a whip tail
-- whose tip organ glows pink and flashes red.
--
-- Its body:
--   * the skull (the plate soaks the shots that reach it) and the snout;
--   * the lower jaw in two bones: the hinge's, and the outer one from a
--     joint, folded up under the snout and short when shut, straight and long
--     when it unfolds (the "elongates and extends");
--   * the pouch between them: it stretches as the jaw drops and bows out as
--     it inflates; the mouth it closes is where the snap swallows;
--   * the throat (the core, armored), the body coils, the tail lure.
-- Its moves, each built around the dash (the owner's rule):
--   lash      the jaw unhinges and scythes shut, then open again; only the
--             outer bone kills; a dash bite on it is a parry
--   engulf    its channel: it unfolds, balloons (pulling you in), snaps;
--             caught in the snap you are swallowed; three dash bites on the
--             pouch break it
--   lungefeed a lane, mouth shut, opening at the lane's end: a scoop there
--   scoops    three quick snaps where you were, the head darting to each
--   lurev     the tail lure's V (kept)
--   coil      the knot: the tail ties a ring closing in, one gap (kept)
-- Swallowed (the owner's pick): the swallow is the hit (game.lua takes the
-- layer); you are the bulge sliding down its throat; three dashes bite you
-- out (it is stunned, open); not out in SWALLOW.digest s, you are digested
-- (another layer) and spat out with the water.

local Rig = require("rig")
local Kit = require("bosskit")

local Gulper = {}

local R = math.rad

Gulper.T = {
    head = { w = 80, h = 40, pivot = { 40, 20 } },     -- (boss_gulper_head's frame; its meta.anchors match the numbers below)
    -- Art px from the head's pivot, facing right, before its tilt: the snout
    -- (the upper jaw's tip), the hinge, the throat (x, y, r), the skull plate
    -- (x, y, r), the gill slits; the skull's touch.
    snout = { 34, -2 }, hinge = { -12, 10 }, throat = { 6, 6, 12 }, plate = { -8, -14, 11 }, gill = { -24, 6 },
    skull = 20,
    -- The lower jaw: its bones (art px), its touch, how far the hinge drops,
    -- how far the outer bone folds up when shut and how short it is then.
    -- lethal: the share of the jaw that kills in a lash (the outer bone).
    jaw = { bone1 = 30, bone2 = 34, r = 8, gape = R(100), fold = R(28), short = 0.7, lethal = 34 / 64 },
    pouch = { bow = 30, sag = 10, n = 7 },              -- art px it bows out full, sags open; its edge's points
    tilt = R(55),                                       -- the head turns at most this to aim its mouth
    body = { n = 22, seg = 14, r = 13 },
    coils = { { 3, 8 }, { 9, 14 }, { 15, 19 } },
    lure = { r = 10 },
    -- (The owner's pick, 2026-12-02: the throat 300 and the coils 50, from
    -- 400 and 80, on the old eel's times. The lab's boss step, two seeds, s
    -- by creature Spitfin / Eel / Moray / Medusa / Deepshell / Anglerfish:
    -- the eel 59 / 24 / 20 / 24 / 72 / 65; this 53 / 22 / 20 / 16 / 57 / 72;
    -- 400 and 80 had been 71 / 30 / 27 / 21 / 88 / 90.)
    hp = { maw = 300, jaw = 200, plate = 60, coil = 50, lure = 100 },
    tell = Kit.T.tell,
    -- The lash: cocked open through its tell, shut in time s, a pause, open
    -- again; then lodged open (its recovery's start).
    lash = { time = 0.26, pause = 0.35, lodged = 0.15 },
    -- The engulf: unfolding through its tell, ballooning (pull px/s), the
    -- snap (s); then the water out through the gills (jets shots, spread rad).
    engulf = { tell = 1.0, balloon = 1.4, pull = 130, snap = 0.12, jets = 7, spread = 0.9, speed = 1.1, after = 0.35 },
    -- The lunge-feed: as the eel's lunge; its mouth opens open px before the
    -- point it locked on, and snaps at the lane's end.
    lungefeed = { tell = 0.9, lane = 220, speed = 1800, turn = 0.25, lureLonger = 0.2, coil = 0.45, back = 70,
                  open = 260, bounce = { aim = 0.3, lock = 0.1 } },
    -- The scoops: n snaps, gap s apart; each shadow grows shadow s where the
    -- creature is, the head darts there in the last dart s and snaps (r px).
    scoop = { n = 3, gap = 0.62, shadow = 0.6, dart = 0.24, r = 70, after = 0.35 },
    -- Swallowed: bites to burst out; s to digest; how far down the body the
    -- bulge slides (a share of it); the burst's stun is the channel's.
    swallow = { bites = 3, digest = 2.5, travel = 0.3 },   -- (travel: kept near the neck, in view)
    lurev = { n = 7, rows = 4, gapAt = 4, speed = 0.75, step = 60 },
    coil = { tell = 1.2, from = 560, to = 320, time = 2.0, thick = 70, gap = R(70), spin = R(60) },
    -- The strings, by phase (bosskit.lua): the jaw's near, the lunges far.
    strings = {
        { { "lash", "lash", when = "near" }, { "lungefeed", when = "far" }, { "scoops" }, { "lurev", "lash" },
          { "engulf" } },
        { { "lungefeed", "scoops", when = "far" }, { "lash", "scoops", "lash", when = "near" }, { "lurev", "lungefeed" },
          { "engulf" } },
        { { "lungefeed", "lungefeed2", when = "far" }, { "lash", "lash", "scoops", when = "near" }, { "coil" },
          { "engulf" }, { "scoops", "lungefeed" } },
    },
    range = { lash = { 90, 330 }, lungefeed = { 300, 900 }, scoops = { 0, 9999 }, engulf = { 110, 360 },
              default = { 160, 360 } },
    hunt = { weave = 70, turn = 80 },
    dodgeOpen = 1.0,
    phases = { 0.66, 0.33 },
    parry = { mul = 5, open = 1.5 },
}
-- Boss length by health only (the owner, 2026-12-05: a run of about 20
-- minutes, bosses about 100 / 140 / 180 s for a median build; no act gates).
-- Set from the lab's boss step (lab/bossfight.lua, the ladder's builds with
-- their levels' stat buffs, dashing every 1.2 s, two seeds): the median of
-- the six creatures lands near 140 s (it was 24 s at x1).
-- Every part scales alike, so the armour (a share of the core), its regrowth
-- and the openings keep their proportions; Threat's and endless's multipliers apply on top.
Gulper.HP_SCALE = 5.7
Gulper.SUMMON = "fry"
-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Gulper.DODGEABLE = { lash = true, lunge = true, scoop = true, engulf = true }
Gulper.HAZARD_MOVE = { ring = "slam", coilring = "knot" }

local function facing(b) return -b.side end

-- An art point (facing right, before the tilt) in the water.
function Gulper.at(b, ax, ay)
    local c, s = math.cos(b.tilt), math.sin(b.tilt)
    local rx, ry = ax * c - ay * s, ax * s + ay * c
    return b.cx + rx * b.S * facing(b), b.cy + ry * b.S
end

-- An art direction (rad, facing right, before the tilt) as a water angle.
local function dirOf(b, a)
    a = a + b.tilt
    return (facing(b) > 0) and a or (math.pi - a)
end

function Gulper.summonAt(b) return Gulper.at(b, Gulper.T.snout[1], Gulper.T.snout[2]) end

-- The back of the head, where the body joins.
function Gulper.neck(b)
    return Gulper.at(b, -Gulper.T.head.w * 0.45, 4)
end

-- The lower jaw in art px: the hinge, the joint, the tip, and the bones'
-- angles (down from ahead).
function Gulper.jawArt(b)
    local T = Gulper.T
    local J = T.jaw
    local hx, hy = T.hinge[1], T.hinge[2]
    local a1 = b.gape
    local jx, jy = hx + math.cos(a1) * J.bone1, hy + math.sin(a1) * J.bone1
    local a2 = a1 - J.fold * (1 - b.unfold)
    local L2 = J.bone2 * (J.short + (1 - J.short) * b.unfold)
    return hx, hy, jx, jy, jx + math.cos(a2) * L2, jy + math.sin(a2) * L2, a1, a2, L2
end

-- The jaw in the water: hinge, joint, tip.
function Gulper.jawPoints(b)
    local hx, hy, jx, jy, tx, ty = Gulper.jawArt(b)
    local Hx, Hy = Gulper.at(b, hx, hy)
    local Jx, Jy = Gulper.at(b, jx, jy)
    local Tx, Ty = Gulper.at(b, tx, ty)
    return Hx, Hy, Jx, Jy, Tx, Ty
end

-- "The jaw" as main.lua reads the eel's: from the hinge (x, y), its angle
-- and length to the tip (its outer share, T.jaw.lethal, kills in a lash).
function Gulper.jaw(b)
    local Hx, Hy, _, _, Tx, Ty = Gulper.jawPoints(b)
    local L = math.sqrt((Tx - Hx) ^ 2 + (Ty - Hy) ^ 2)
    return Hx, Hy, math.atan2(Ty - Hy, Tx - Hx), L, Tx, Ty
end

-- The pouch's outline in the water, hinge first: the hinge, the snout, its
-- edge bowing from the snout to the jaw's tip, the tip, the joint. It is the
-- mouth the snap closes.
function Gulper.pouch(b)
    local T = Gulper.T
    local P = T.pouch
    local hx, hy, jx, jy, tx, ty = Gulper.jawArt(b)
    local sx, sy = T.snout[1], T.snout[2]
    local out = {}
    local function add(ax, ay)
        local x, y = Gulper.at(b, ax, ay)
        out[#out + 1] = x; out[#out + 1] = y
    end
    add(hx, hy)
    add(sx, sy)
    -- The edge: from the snout to the tip, bowed away from the hinge (more
    -- as it inflates, a little as it hangs open).
    local mx, my = (sx + tx) / 2, (sy + ty) / 2
    local nx, ny = mx - hx, my - hy
    local d = math.max(1e-6, math.sqrt(nx * nx + ny * ny))
    nx, ny = nx / d, ny / d
    local open = math.min(1, b.gape / T.jaw.gape)
    local bow = P.bow * b.inflate + P.sag * open
    for k = 1, P.n - 1 do
        local u = k / P.n
        local bx = sx + (tx - sx) * u + nx * bow * 4 * u * (1 - u)
        local by = sy + (ty - sy) * u + ny * bow * 4 * u * (1 - u)
        add(bx, by)
    end
    add(tx, ty)
    add(jx, jy)
    return out
end

-- The pouch's middle (the pull's point, the marker's).
-- The way its mouth faces (rad, in the water).
function Gulper.mouthDir(b) return dirOf(b, 0) end

function Gulper.mouthCentre(b)
    local p = Gulper.pouch(b)
    local x, y, n = 0, 0, #p / 2
    for i = 1, #p, 2 do x, y = x + p[i], y + p[i + 1] end
    return x / n, y / n
end

local function inPoly(poly, x, y)
    local inside = false
    local n = #poly / 2
    local j = n
    for i = 1, n do
        local xi, yi, xj, yj = poly[2 * i - 1], poly[2 * i], poly[2 * j - 1], poly[2 * j]
        if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then inside = not inside end
        j = i
    end
    return inside
end
Gulper.inPoly = inPoly

-- Whether (x, y) is in its mouth (the open pouch).
function Gulper.inMouth(b, x, y)
    if b.gape < Gulper.T.jaw.gape * 0.25 then return false end
    return inPoly(Gulper.pouch(b), x, y)
end

-- The bulge (what it swallowed) in the water, or nil: down the body.
function Gulper.inside(b)
    local s = b.swallow
    if not s then return nil end
    local c = b.body
    local u = math.min(1, s.t / Gulper.T.swallow.digest) * Gulper.T.swallow.travel
    local f = 1 + u * (c.n - 1)
    local i = math.min(c.n - 1, math.floor(f))
    local k = f - i
    return c.x[i] + (c.x[i + 1] - c.x[i]) * k, c.y[i] + (c.y[i + 1] - c.y[i]) * k, f
end

-- Building -------------------------------------------------------------------------

function Gulper.new(kind, def, world)
    local T = Gulper.T
    local k = world.scale or 1
    local S = 3 * k
    local side = -1                                       -- -1: on the left, facing right
    local b = { kind = kind, def = def, rig = Gulper, k = k, S = S, t = 0, side = side,
        world = world, entering = 2.0, parts = {}, list = {}, hazards = {}, open = 0, phase = 1,
        moveIdx = 0, seen = {}, move = nil, restT = 1.2, sway = 0,
        tilt = 0, gape = 0, unfold = 0, inflate = 0, gulper = true,
        jawAngle = 0 }                                     -- (jawAngle: read by old drawing paths; 0)
    b.homeX = Gulper.anchorX(b, side)
    b.cx = b.homeX
    b.targetY = world.top + (world.bottom - world.top) * 0.42
    b.homeY = b.targetY
    b.cy = world.bottom + T.head.h * S                    -- (it rises from the deep at its side)
    local function part(id, hp, extra)
        local p = { id = id, hp = hp * Gulper.HP_SCALE, max = hp * Gulper.HP_SCALE, dead = false, tell = false, tellT = 0 }
        for key, v in pairs(extra or {}) do p[key] = v end
        b.parts[id] = p
        b.list[#b.list + 1] = p
        return p
    end
    part("maw", T.hp.maw, { core = true })
    b.parts.core = b.parts.maw
    part("jaw", T.hp.jaw, { jaw = true })
    part("plate", T.hp.plate, { plate = true })
    for i = 1, 3 do part("coil" .. i, T.hp.coil, { coil = i }) end
    part("lure", T.hp.lure, { lure = true })
    local bx, by = Gulper.neck(b)
    b.body = Rig.chain(T.body.n, T.body.seg * S, bx, by, side > 0 and 0 or math.pi)
    return b
end

function Gulper.anchorX(b, side)
    local w = b.world.w
    return (side < 0) and w * 0.17 or w * 0.83
end

-- Geometry for boss.lua ----------------------------------------------------------------

local function circleAt(b, c)                              -- an art circle { x, y, r } in the water
    local x, y = Gulper.at(b, c[1], c[2])
    return x, y, c[3] * b.S
end

local function boxHitsCircle(x, y, w, h, cx, cy, r)
    local dx = math.max(x - cx, 0, cx - (x + w))
    local dy = math.max(y - cy, 0, cy - (y + h))
    return dx * dx + dy * dy <= r * r
end

local function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

function Gulper.box(b, part)
    local T = Gulper.T
    local function cbox(x, y, r) return x - r, y - r, 2 * r, 2 * r end
    if part.core then return cbox(circleAt(b, T.throat)) end
    if part.plate then return cbox(circleAt(b, T.plate)) end
    if part.jaw then
        local _, _, Jx, Jy, Tx, Ty = Gulper.jawPoints(b)
        return cbox((Jx + Tx) / 2, (Jy + Ty) / 2, T.jaw.r * b.S * 1.5)
    end
    local c = b.body
    if part.coil then
        local span = T.coils[part.coil]
        local i = math.floor((span[1] + span[2]) / 2)
        return cbox(c.x[i], c.y[i], T.body.r * b.S)
    end
    return cbox(c.x[c.n], c.y[c.n], T.lure.r * b.S)
end

-- Whether a box touches the jaw (from: only the outer bone).
local function jawHits(b, x, y, w, h, outerOnly)
    local Hx, Hy, Jx, Jy, Tx, Ty = Gulper.jawPoints(b)
    local r = Gulper.T.jaw.r * b.S
    if Rig.segBoxDist2(Jx, Jy, Tx, Ty, x, y, w, h) <= r * r then return true end
    return not outerOnly and Rig.segBoxDist2(Hx, Hy, Jx, Jy, x, y, w, h) <= r * r
end

local function coilHits(b, part, x, y, w, h)
    local span = Gulper.T.coils[part.coil]
    local c = b.body
    local r = Gulper.T.body.r * b.S
    for i = span[1], span[2] - 1 do
        if Rig.segBoxDist2(c.x[i], c.y[i], c.x[i + 1], c.y[i + 1], x, y, w, h) <= r * r then return true end
    end
    return false
end

-- The part a box touches: the jaw, the plate, the open mouth (its throat),
-- the throat, the coils, the lure, the skull's bulk (the throat's).
function Gulper.hitTest(b, x, y, w, h)
    local P, T = b.parts, Gulper.T
    if not P.jaw.dead and jawHits(b, x, y, w, h) then return P.jaw end
    if not P.plate.dead and boxHitsCircle(x, y, w, h, circleAt(b, T.plate)) then return P.plate end
    if not P.maw.dead then
        if Gulper.inMouth(b, x + w / 2, y + h / 2) then return P.maw end
        if boxHitsCircle(x, y, w, h, circleAt(b, T.throat)) then return P.maw end
    end
    for i = 1, 3 do
        local p = P["coil" .. i]
        if not p.dead and coilHits(b, p, x, y, w, h) then return p end
    end
    if not P.lure.dead then
        local lx, ly, lw, lh = Gulper.box(b, P.lure)
        if overlap(x, y, w, h, lx, ly, lw, lh) then return P.lure end
    end
    -- The head's bulk soaks a shot as the maw would (as the eel's): its
    -- whole drawn frame, turned with it, not only the skull's touch circle
    -- (the lab, 2026-12-02: shots that hit the drawn head passed through).
    if not P.maw.dead then
        local S, f = b.S, facing(b)
        local rx, ry = (x + w / 2 - b.cx) / (S * f), (y + h / 2 - b.cy) / S
        local c, s = math.cos(b.tilt), math.sin(b.tilt)
        local ax, ay = rx * c + ry * s, -rx * s + ry * c
        local pad = math.max(w, h) / 2 / S
        if math.abs(ax) <= T.head.w / 2 + pad and math.abs(ay) <= T.head.h / 2 + pad then return P.maw end
    end
    return nil
end

-- Whether a box touching the gulper is hurt, and by what (the cause of death).
-- (The snap swallows rather than hurts: game.lua's ctx.swallow.)
function Gulper.hurts(b, x, y, w, h)
    if b.entering > 0 or b.swallow then return false end
    local m = b.move
    local T = Gulper.T
    local sx, sy = Gulper.at(b, 0, 0)
    if boxHitsCircle(x, y, w, h, sx, sy, T.skull * b.S) then
        return true, (m and (m.kind == "lungefeed" or m.kind == "lungefeed2") and m.stage == "go") and "lunge" or "touch"
    end
    if b.jawArmed and not b.parts.jaw.dead and jawHits(b, x, y, w, h, true) then return true, "lash" end
    for i = 1, 3 do
        local p = b.parts["coil" .. i]
        if not p.dead and coilHits(b, p, x, y, w, h) then return true, "coil" end
    end
    local cx, cy = x + w / 2, y + h / 2
    local half = math.max(w, h) / 2
    for _, z in ipairs(b.hazards) do
        if z.live ~= false then
            if z.kind == "ring" then
                local d = math.sqrt((cx - z.x) ^ 2 + (cy - z.y) ^ 2)
                if math.abs(d - z.r) <= z.thick / 2 + half then return true, Gulper.HAZARD_MOVE.ring end
            elseif z.kind == "coilring" then
                local dx, dy = cx - z.x, cy - z.y
                local d = math.sqrt(dx * dx + dy * dy)
                if math.abs(d - z.r) <= z.thick / 2 + half then
                    local a = math.atan2(dy, dx)
                    local off = (a - z.gapA + math.pi) % (2 * math.pi) - math.pi
                    if math.abs(off) > z.gap / 2 then return true, Gulper.HAZARD_MOVE.coilring end
                end
            end
        end
    end
    return false
end

function Gulper.shielded(b, part)
    return b.entering > 0
end

-- A lodged jaw takes double.
function Gulper.damageMul(b, part)
    if part.jaw and b.lodged then return 2 end
    return 1
end

-- A dash bite: on the engulf's pouch, a channel bite; on the lashing jaw, a
-- parry. Returns the bite's multiplier.
function Gulper.onBite(b, part)
    local m = b.move
    if m and m.kind == "engulf" and b.channel and (m.stage == "tell" or m.stage == "balloon") then
        if Kit.channelBite(b, b.ctx) then m.stage, m.t, m.broken = "parried", 0, true end
        return 1
    end
    if part.jaw and b.jawArmed and m and m.kind == "lash" and m.stage ~= "tell" then
        m.stage, m.t = "parried", 0
        b.jawArmed = false
        b.open = math.max(b.open, Gulper.T.parry.open)
        b.parried = (b.parried or 0) + 1
        b.strPos = 1e9                                        -- (a parry ends its string: it recovers, open)
        return Gulper.T.parry.mul
    end
    return 1
end

-- Swallowed (game.lua drives it) ----------------------------------------------------------

-- A bite from inside: true (and where the creature bursts out) once it is
-- the last; the gulper is then stunned and open, its armor gone.
function Gulper.biteInside(b, ctx)
    local s = b.swallow
    if not s then return false end
    s.bites = s.bites + 1
    local x, y = Gulper.inside(b)
    local need = Gulper.T.swallow.bites
    if ctx and ctx.emit then ctx.emit("channelbite", x, y, { bites = s.bites, need = need, inside = true }) end
    if s.bites < need then return false end
    -- Out through the throat wall, to the side of the body away from the head.
    local c = b.body
    local _, _, f = Gulper.inside(b)
    local i = math.max(1, math.min(c.n - 1, math.floor(f)))
    local dx, dy = c.x[i + 1] - c.x[i], c.y[i + 1] - c.y[i]
    local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / d, dx / d
    if ny > 0 then nx, ny = -nx, -ny end                     -- (upward: away from the floor)
    local out = (Gulper.T.body.r * 2.2) * b.S
    b.swallow = nil
    local K = Kit.T.channel
    b.stunned = K.stun
    b.open = math.max(b.open or 0, K.open)
    Kit.crack(b)                                             -- (and it stays off: bosskit.lua Kit.rearm)
    if ctx and ctx.emit then ctx.emit("channelbreak", x, y, { swallow = true }) end
    return true, x + nx * out, y + ny * out
end

-- Whether what it swallowed is digested (game.lua then spits it out).
function Gulper.digested(b)
    return b.swallow ~= nil and b.swallow.t >= Gulper.T.swallow.digest
end

-- Spit it out: the water out through the gills with it. Returns where it
-- leaves the mouth and the way it is thrown.
function Gulper.spit(b, ctx)
    b.swallow = nil
    local x, y = Gulper.at(b, Gulper.T.snout[1] + 10, Gulper.T.snout[2])
    local a = dirOf(b, 0)
    if ctx then
        local gx, gy = Gulper.at(b, Gulper.T.gill[1], Gulper.T.gill[2])
        local E = Gulper.T.engulf
        b.jetFx = { at = b.t, x = gx, y = gy, ang = a + math.pi }      -- (its picture: main.lua)
        for k = 0, E.jets - 1 do
            local ang = a + math.pi + (k / (E.jets - 1) - 0.5) * E.spread * 2
            ctx.fire(gx, gy, ang, ctx.pelletSpeed * E.speed, { tint = b.kind })
        end
        ctx.emit("bossslam", x, y)
    end
    Kit.channelDone(b, ctx)                                    -- (it ate: it enrages)
    return x, y, math.cos(a), math.sin(a)
end

-- The snap: swallows the creature if it is in the mouth (ctx.swallow says
-- whether it was: a dash through is untouchable, and a close dodge).
local function snap(b, ctx, what, x, y, r)
    local caught
    if x then
        caught = (ctx.px - x) ^ 2 + (ctx.py - y) ^ 2 <= r * r
    else
        caught = Gulper.inMouth(b, ctx.px, ctx.py)
    end
    local mx, my = Gulper.mouthCentre(b)
    b.hazards[#b.hazards + 1] = { kind = "clap", x = x or mx, y = y or my, r = (r or 60 * b.k), t = 0, life = 0.15,
        live = false }
    ctx.emit("bossslam", x or mx, y or my)
    if caught and ctx.swallow and ctx.swallow(what) then
        b.swallow = { t = 0, bites = 0, what = what }
        return true
    end
    return false
end

-- Moves ------------------------------------------------------------------------------

local function tellFor(b, kind, least)
    return math.max(Kit.tell(b, kind), (least or 0) * Kit.tempo(b))
end

local function shoot(b, ctx, x, y, ang, speed, pat)
    pat = pat or {}
    pat.tint = b.kind
    ctx.fire(x, y, ang, speed, pat)
end

-- Ease a field toward v at rate a second.
local function ease(b, key, v, dt, rate)
    local d = v - b[key]
    local step = rate * dt
    if math.abs(d) <= step then b[key] = v else b[key] = b[key] + (d > 0 and step or -step) end
end

-- Turn the head so the mouth's middle (bias rad below ahead) points at (x, y).
local function aimAt(b, x, y, bias, dt, rate)
    local hx, hy = b.cx, b.cy
    local dx, dy = (x - hx) * facing(b), y - hy
    local want = math.atan2(dy, math.max(1, dx)) - (bias or 0)
    local T = Gulper.T
    want = math.max(-T.tilt, math.min(T.tilt, want))
    ease(b, "tilt", want, dt, rate or 3)
end

local function startMove(b, kind, ctx)
    local P, T = b.parts, Gulper.T
    local m = { kind = kind, t = 0, stage = "tell" }
    if (kind == "lash" or kind == "engulf" or kind == "scoops") and P.jaw.dead then return nil end
    if (kind == "lurev" or kind == "coil") and P.lure.dead then return nil end
    if kind == "lash" then
        m.tell = tellFor(b, kind)
    elseif kind == "engulf" then
        m.tell = tellFor(b, kind, T.engulf.tell)
        Kit.channelStart(b)
    elseif kind == "lungefeed" then
        m.tell = tellFor(b, kind, T.lungefeed.tell) + (P.lure.dead and T.lungefeed.lureLonger or 0)
    elseif kind == "lungefeed2" then
        m.tell = tellFor(b, kind)
    elseif kind == "scoops" then
        m.tell = tellFor(b, kind, T.scoop.shadow)
        m.sh, m.hit, m.from = {}, {}, {}
    elseif kind == "lurev" then
        m.tell = tellFor(b, kind)
    elseif kind == "coil" then
        m.tell = tellFor(b, kind, T.coil.tell)
    end
    b.lodged = false
    b.seen[kind] = true
    ctx.move = kind
    ctx.emit("bosstell", b.cx, b.cy, { part = "head", move = kind, rig = "eel" })   -- (its voice: main.lua)
    return m
end

local function endMove(b, m)
    b.move = nil
    b.jawArmed, b.lodged, b.marker, b.lane, b.pull = false, false, nil, nil, nil
    b.channel, b.lastMove = nil, m.kind
    Kit.moveDone(b, Gulper.T.strings)
    if Kit.recovering(b) and m.kind == "lash" and not b.parts.jaw.dead then b.lodged = true end
end

local function updateMove(b, m, dt, ctx)
    local T, P = Gulper.T, b.parts
    m.t = m.t + dt
    local frozen = m.stage == "tell" and m.t >= (m.tell or 0) - T.tell.freeze
    local J = T.jaw
    if m.kind == "lash" then
        local S = T.lash
        local total = (J.bone1 + J.bone2) * b.S
        if m.stage == "tell" then
            -- Cocked open, unfolded, the swept arc turned onto the creature.
            ease(b, "unfold", 1, dt, 3)
            ease(b, "gape", J.gape, dt, 3)
            if not frozen then aimAt(b, ctx.px, ctx.py, J.gape * 0.5, dt, 3) end
            local hx, hy = Gulper.at(b, T.hinge[1], T.hinge[2])
            b.marker = { kind = "arc", x = hx, y = hy, r = total, from = 1 - J.lethal, face = facing(b),
                a0 = b.tilt, a1 = b.tilt + J.gape, locked = frozen }
            P.jaw.tell = true
            if m.t >= m.tell then m.stage, m.t, b.jawArmed = "out", 0, true; P.jaw.tell = false end
        elseif m.stage == "out" or m.stage == "back" then
            local u = math.min(1, m.t / S.time)
            local e = u * u * (3 - 2 * u)
            b.gape = (m.stage == "out") and J.gape * (1 - e) or J.gape * e
            if u >= 1 then
                if m.stage == "out" then m.stage, m.t, b.jawArmed = "pause", 0, false
                else m.stage, m.t, b.jawArmed, b.lodged = "lodged", 0, false, true; b.open = S.lodged; b.marker = nil end
            end
        elseif m.stage == "pause" then
            if m.t >= S.pause then m.stage, m.t, b.jawArmed = "back", 0, true end
        elseif m.stage == "lodged" then
            if m.t >= S.lodged then return true end
        elseif m.stage == "parried" then
            b.marker = nil
            ease(b, "gape", J.gape * 0.4, dt, 2)
            if m.t >= T.parry.open then return true end
        end
    elseif m.kind == "engulf" then
        local E = T.engulf
        if m.stage == "tell" then
            -- It unfolds: the jaw drops a little and lengthens, the head
            -- turning its mouth onto the creature.
            ease(b, "unfold", 1, dt, 2.5)
            ease(b, "gape", J.gape * 0.35, dt, 2)
            ease(b, "inflate", 0.2, dt, 1)
            aimAt(b, ctx.px, ctx.py, J.gape * 0.5, dt, 3)
            local mx, my = Gulper.mouthCentre(b)
            b.marker = { kind = "gulp", x = mx, y = my, r = 110 * b.k, locked = frozen, pouch = true }
            if m.t >= m.tell then m.stage, m.t = "balloon", 0 end
        elseif m.stage == "balloon" then
            -- It balloons, the water (and the creature) drawn in.
            local u = math.min(1, m.t / E.balloon)
            b.gape = math.max(b.gape, J.gape * (0.35 + 0.65 * math.min(1, u * 1.6)))
            b.inflate = math.max(b.inflate, u)
            local mx, my = Gulper.mouthCentre(b)
            b.pull = { x = mx, y = my, speed = E.pull * b.k }
            b.marker = { kind = "gulp", x = mx, y = my, r = 110 * b.k, locked = true, pouch = true }
            if m.t >= E.balloon then
                b.pull, b.marker = nil, nil
                m.stage, m.t = "snap", 0
                m.caught = snap(b, ctx, "engulf")
            end
        elseif m.stage == "snap" then
            local u = math.min(1, m.t / E.snap)
            b.gape = J.gape * (1 - u)
            b.inflate = 1 - u
            if u >= 1 then
                if m.caught then return true end              -- (swallowed: the throat takes over; its channel stays)
                -- The water out through the gills; the channel done.
                local gx, gy = Gulper.at(b, T.gill[1], T.gill[2])
                local aim = math.atan2(ctx.py - gy, ctx.px - gx)
                b.jetFx = { at = b.t, x = gx, y = gy, ang = aim }       -- (its picture: main.lua)
                for k = 0, E.jets - 1 do
                    shoot(b, ctx, gx, gy, aim + (k / (E.jets - 1) - 0.5) * E.spread, ctx.pelletSpeed * E.speed)
                end
                Kit.channelDone(b, ctx)
                m.stage, m.t = "after", 0
            end
        elseif m.stage == "after" then
            if m.t >= E.after then return true end
        elseif m.stage == "parried" then                     -- (broken: bosskit.lua stunned it)
            b.pull, b.marker = nil, nil
            return true
        end
    elseif m.kind == "lungefeed" or m.kind == "lungefeed2" then
        local L = T.lungefeed
        local second = m.kind == "lungefeed2"
        if m.stage == "tell" then
            if not second and m.t < m.tell - L.coil then
                local bx = ctx.px + b.side * (T.range.lungefeed[1] + L.back) * b.k
                b.cx = b.cx + (bx - b.cx) * math.min(1, dt * 3)
            end
            b.coiled = not second and m.t >= m.tell - L.coil
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            local hx, hy = b.cx, b.cy
            local dx, dy = m.tx - hx, m.ty - hy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local reach = b.world.w
            b.lane = { x0 = hx, y0 = hy, x1 = hx + dx / d * reach, y1 = hy + dy / d * reach, w = L.lane, locked = frozen }
            m.dx, m.dy = dx / d, dy / d
            b.side = (dx > 0) and -1 or 1                     -- (facing along it)
            aimAt(b, m.tx, m.ty, 0, dt, 4)
            ease(b, "gape", 0, dt, 4)
            b.lureFlash = true
            if m.t >= m.tell then m.stage, m.t = "go", 0; b.lureFlash, b.coiled = false, false; ctx.emit("bosscharge", b.cx, b.cy) end
        elseif m.stage == "go" then
            b.cx, b.cy = b.cx + m.dx * L.speed * b.k * dt, b.cy + m.dy * L.speed * b.k * dt
            -- Shut until near the point it locked on, then wide: the scoop.
            local near = (m.tx - b.cx) * m.dx + (m.ty - b.cy) * m.dy <= L.open * b.k
            if near and not P.jaw.dead then
                m.opened = true
                ease(b, "unfold", 1, dt, 8)
                ease(b, "gape", J.gape, dt, 9)
                ease(b, "inflate", 0.6, dt, 4)
            end
            local W = b.world
            local out = b.cx < W.w * 0.1 or b.cx > W.w * 0.9 or b.cy < W.top + 40 or b.cy > W.bottom - 40
            if out or m.t > 1.2 then
                b.cx = math.max(W.w * 0.1, math.min(W.w * 0.9, b.cx))
                b.cy = math.max(W.top + 60, math.min(W.bottom - 80, b.cy))
                b.lane = nil
                b.homeY = b.cy
                if m.opened then
                    m.opened = false
                    if snap(b, ctx, "lunge") then return true end
                    b.gape, b.inflate = 0, 0
                else
                    ctx.emit("bossslam", b.cx, b.cy)
                end
                if out and m.kind == "lungefeed" and not m.bounced then
                    m.stage, m.t, m.bounced = "bounce", 0, true
                else
                    m.stage, m.t = "turn", 0
                    b.side = (b.cx < W.w / 2) and -1 or 1
                end
            end
        elseif m.stage == "bounce" then
            local B = L.bounce
            if m.t < B.aim - B.lock then m.tx, m.ty = ctx.px, ctx.py end
            local dx, dy = m.tx - b.cx, m.ty - b.cy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            m.dx, m.dy = dx / d, dy / d
            b.side = (dx > 0) and -1 or 1
            aimAt(b, m.tx, m.ty, 0, dt, 6)
            local ln = b.laneB or {}
            b.laneB = ln
            ln.x0, ln.y0, ln.x1, ln.y1 = b.cx, b.cy, b.cx + m.dx * b.world.w, b.cy + m.dy * b.world.w
            ln.w, ln.locked = L.lane, m.t >= B.aim - B.lock
            b.lane = ln
            if m.t >= B.aim then
                m.stage, m.t = "go", 0
                ctx.emit("bosscharge", b.cx, b.cy)
            end
        elseif m.stage == "turn" then
            ease(b, "gape", 0, dt, 6)
            if m.t >= L.turn then return true end
        end
    elseif m.kind == "scoops" then
        local C = T.scoop
        ease(b, "unfold", 1, dt, 4)
        local W = b.world
        for k = 1, C.n do
            local at = m.tell + (k - 1) * C.gap
            if not m.sh[k] and m.t >= at - C.shadow then
                m.sh[k] = { x = ctx.px, y = ctx.py }
                b.hazards[#b.hazards + 1] = { kind = "shadow", x = ctx.px, y = ctx.py, r = C.r * b.k, t = 0, life = C.shadow,
                    live = false }
            end
            if m.sh[k] and not m.hit[k] then
                local s = m.sh[k]
                if m.t >= at - C.dart then
                    -- It darts there, mouth wide, its middle onto the shadow.
                    if not m.from[k] then m.from[k] = { x = b.cx, y = b.cy } end
                    b.side = (s.x > m.from[k].x) and -1 or 1
                    ease(b, "gape", J.gape * 0.9, dt, 12)
                    aimAt(b, s.x, s.y, J.gape * 0.45, dt, 10)
                    local mx, my = Gulper.mouthCentre(b)
                    local u = math.min(1, (m.t - (at - C.dart)) / C.dart)
                    local tx, ty = b.cx + (s.x - mx), b.cy + (s.y - my)
                    b.cx = b.cx + (tx - b.cx) * math.min(1, u + dt * 10)
                    b.cy = b.cy + (ty - b.cy) * math.min(1, u + dt * 10)
                    b.cx = math.max(W.w * 0.06, math.min(W.w * 0.94, b.cx))
                    b.cy = math.max(W.top + 50, math.min(W.bottom - 60, b.cy))
                end
                if m.t >= at then
                    m.hit[k] = true
                    ctx.move = "scoop"
                    if snap(b, ctx, "scoop", s.x, s.y, C.r * b.k) then return true end
                    b.gape = J.gape * 0.15
                end
            end
        end
        P.jaw.tell = m.stage == "tell"
        if m.stage == "tell" and m.t >= m.tell then m.stage = "strike" end
        if m.t >= m.tell + (C.n - 1) * C.gap + C.after then
            P.jaw.tell = false
            return true
        end
    elseif m.kind == "lurev" then
        local V = T.lurev
        if m.stage == "tell" then
            b.lureFlash = true
            if m.t >= m.tell then
                b.lureFlash = false
                local W = b.world
                local inward = (b.side < 0) and 1 or -1
                local x0 = (b.side < 0) and 20 * b.k or W.w - 20 * b.k
                local dir = (b.side < 0) and 0 or math.pi
                local cy = (W.top + W.bottom) / 2
                local k = 0
                for row = -V.rows + 1, V.rows - 1 do
                    k = k + 1
                    if k ~= V.gapAt then
                        local y = cy + row * V.step * b.k
                        local x = x0 + inward * (V.rows - 1 - math.abs(row)) * V.step * 0.8 * b.k
                        shoot(b, ctx, x, y, dir, ctx.pelletSpeed * V.speed, { big = true })
                    end
                end
                return true
            end
        end
    elseif m.kind == "coil" then
        local C = T.coil
        local W = b.world
        local cx, cy = W.w / 2, (W.top + W.bottom) / 2
        if m.stage == "tell" then
            m.gapA = m.gapA or math.atan2(ctx.py - cy, ctx.px - cx) + math.pi
            m.gapA = m.gapA + C.spin * 0.5 * dt
            b.marker = { kind = "coil", x = cx, y = cy, r = C.from * b.k, gapA = m.gapA, gap = C.gap, locked = frozen }
            if m.t >= m.tell then
                m.stage, m.t = "close", 0
                b.marker = nil
                m.z = { kind = "coilring", x = cx, y = cy, r = C.from * b.k, thick = C.thick * b.k, gap = C.gap,
                    gapA = m.gapA, t = 0, life = C.time + 0.4 }
                b.hazards[#b.hazards + 1] = m.z
            end
        elseif m.stage == "close" then
            local u = math.min(1, m.t / C.time)
            m.z.r = (C.from + (C.to - C.from) * u) * b.k
            m.z.gapA = m.z.gapA + C.spin * dt
            if m.t >= C.time + 0.4 then return true end
        end
    end
    return false
end

local function updateHazards(b, dt)
    local list = b.hazards
    for i = #list, 1, -1 do
        local z = list[i]
        z.t = z.t + dt
        if z.kind == "ring" then z.r = z.r + z.speed * dt end
        if z.t >= z.life then table.remove(list, i) end
    end
end

local function phaseOf(b)
    local hp, max = 0, 0
    for _, p in ipairs(b.list) do hp, max = hp + p.hp, max + p.max end
    local f = max > 0 and hp / max or 0
    if f <= Gulper.T.phases[2] then return 3 end
    if f <= Gulper.T.phases[1] then return 2 end
    return 1
end

function Gulper.update(b, dt, ctx)
    b.t = b.t + dt
    b.ctx = ctx
    b.world = ctx.world or b.world
    for _, p in ipairs(b.list) do
        if p.flash then
            p.flash = p.flash - dt
            if p.flash <= 0 then p.flash = nil end
        end
        p.tellT = p.tell and (p.tellT + dt) or 0
    end
    -- The body always follows (no frozen effects), even while it enters.
    b.sway = b.sway + dt
    local nx, ny = Gulper.neck(b)
    Rig.follow(b.body, nx, ny + math.sin(b.sway * 2.2) * 4 * b.k)
    local c = b.body
    for i = 2, c.n do
        c.y[i] = c.y[i] + math.sin(b.sway * 1.6 - i * 0.45) * 0.6 * b.k
    end
    updateHazards(b, dt)
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        local k = 1 - b.entering / 2.0
        local e = 1 - (1 - k) * (1 - k)
        local from = b.world.bottom + Gulper.T.head.h * b.S
        b.cy = from + (b.targetY - from) * e
        return
    end
    b.open = math.max(0, b.open - dt)
    local phase = phaseOf(b)
    if phase ~= b.phase then
        b.phase = phase
        Kit.resetStrings(b)
        ctx.emit("bossphase", b.cx, b.cy, { phase = phase })
    end
    local T = Gulper.T
    -- Swallowed: it holds, mouth shut, the bulge sliding down its throat
    -- (game.lua bites from inside, or spits it out digested).
    if b.swallow then
        if b.move then endMove(b, b.move) end
        b.swallow.t = b.swallow.t + dt
        ease(b, "gape", 0, dt, 6)
        ease(b, "inflate", 0, dt, 4)
        ease(b, "unfold", 0.3, dt, 2)
        ease(b, "tilt", 0, dt, 2)
        return
    end
    local m = b.move
    local holding = m and ((m.kind == "lungefeed" or m.kind == "lungefeed2") and m.stage ~= "tell")
        or (m and m.kind == "scoops" and m.stage ~= "tell")
    b.lookX, b.lookY = ctx.px, ctx.py
    if Kit.stunned(b) then
        b.cy = math.min(b.cy + 20 * b.k * dt, b.world.bottom - 120 * b.k)
        ease(b, "gape", T.jaw.gape * 0.4, dt, 2)                 -- slack-jawed
        ease(b, "inflate", 0, dt, 2)
    elseif not holding and not b.coiled then
        local Hn = T.hunt
        if not m and not Kit.recovering(b) then
            if ctx.px < b.cx - Hn.turn * b.k then b.side = 1
            elseif ctx.px > b.cx + Hn.turn * b.k then b.side = -1 end
            local r = T.range[Kit.peek(b, T.strings, ctx)] or T.range.default
            local dist = (r[1] + math.min(r[2], 600)) / 2
            local ux, uy = b.side, -0.12
            local d = math.sqrt(ux * ux + uy * uy)
            local wx, wy = Kit.standOff(b, ctx, dist * b.k, ux / d, uy / d)
            wy = math.max(b.world.top + 90 * b.k, math.min(b.world.bottom - 120 * b.k,
                wy + math.sin(b.sway * 0.5) * Hn.weave * b.k))
            Kit.approach(b, dt, ctx, wx, wy)
        end
    end
    -- At rest: the jaw folds shut, the pouch empties, the head levels.
    if not m or m.kind == "lurev" or m.kind == "coil" then
        if not b.lodged and not Kit.stunned(b) then
            ease(b, "gape", 0, dt, 2)
            ease(b, "unfold", 0, dt, 1.5)
        end
        ease(b, "inflate", 0, dt, 2)
        ease(b, "tilt", 0, dt, 1.5)
    end
    if b.move then
        if updateMove(b, b.move, dt, ctx) then endMove(b, b.move) end
    elseif not Kit.stunned(b) then
        b.restT = b.restT - dt
        if b.restT <= 0 then
            local kind = Kit.peek(b, T.strings, ctx)
            local r = T.range[kind] or { 0, 9999 }
            b.chaseT = (b.chaseT or 0) + dt
            if Kit.inRange(ctx, b.cx, b.cy, { r[1] * b.k, r[2] * b.k }) or b.chaseT >= Kit.T.chase.wait then
                b.chaseT = 0
                local _, first = Kit.advance(b, T.strings, ctx)
                if first then b.snapNext = false end
                local mv = startMove(b, kind, ctx)
                if mv then b.move = mv else Kit.moveDone(b, T.strings) end
            end
        end
    end
end

return Gulper
