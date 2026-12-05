-- Reef Reaper -- the gulping eel, the second depth's boss (the boss rework,
-- 2026-11-30: "a gulping eel that lunges at the attacker and uses its jaw
-- like an oar"; research/boss-rework.md section 5, local). Pure Lua: no LOVE
-- calls. A rigged boss (boss.lua dispatches to def.rig), as the jellyfish is.
--
-- The eel holds one side of the water, its head facing in, its body coiling
-- off behind it (a chain the head leads: rig.lua follow), its glowing tail
-- lure trailing. Its parts:
--   * the maw (the core): always hit, its armor soaking first (bosskit.lua);
--   * the jaw, the oar: hinged at the head, swung through wide arcs; only its
--     outer stretch is lethal, the pocket by the hinge is safe; a dash bite
--     on the swinging jaw is a parry (it takes five times the bite, the
--     sweep breaks off and the maw opens);
--   * the skull plate: it soaks the shots that reach the head while it lasts;
--   * three body coils and the tail lure.
-- Every move tells first: the first sight of it long, then standard, the
-- last part frozen (the dash's cue). Phases by its whole health; breaks
-- change the moves (no jaw: no sweeps or slams; no lure: no V, a longer
-- lunge tell).
-- What the bosses share (bosskit.lua; the owner's picks, 2026-12-01: "keeps
-- us moving and dodging, rewarding skill"): its moves come in strings
-- (T.strings) and each string ends in a recovery, open (lodged, or stunned
-- after a lunge); between moves it closes to the next move's range
-- (T.range) beside the creature; the lunge needs the creature far; the gulp
-- is its channel (three dash bites while it inhales break it); from phase
-- 2, marks and Fry. From the arena bosses' study (the owner's picks,
-- 2026-12-01): the lunge bounces off the wall it reaches, turns on the
-- creature and lunges again; the triple slam strikes where the creature
-- was, three times, shadows growing first; its strings are picked by
-- where the creature is (the jaw's near, the lunges far).

local Rig = require("rig")
local Kit = require("bosskit")

local Eel = {}

local R = math.rad

-- Tuning (art px at the boss's S = 3 x its depth's scale).
Eel.T = {
    head = { w = 72, h = 48, pivot = { 36, 24 } },    -- the head's frame (the art's, when it lands)
    -- From the head's pivot, facing right (mirrored on the right side): the
    -- jaw's hinge, the maw, the skull plate.
    hinge = { 14, 10 }, maw = { 18, -2, 22, 22 }, plate = { -10, -22, 30, 16 },
    jaw = { len = 120, r = 9, lethal = 0.4 },          -- art px; its outer 40% kills
    body = { n = 22, seg = 14, r = 13 },               -- the coil chain behind the head
    coils = { { 3, 8 }, { 9, 14 }, { 15, 19 } },        -- chain links for each coil part
    lure = { r = 10 },
    hp = { maw = 400, jaw = 200, plate = 60, coil = 80, lure = 100 },
    tell = Kit.T.tell,                                     -- (the bosses' own: bosskit.lua)
    -- E1, the oar sweep: 180 degrees out, a pause, back; then lodged open.
    -- (2026-12-01: a sharp strike after its wind-up, to dash through or parry.)
    sweep = { arc = R(180), time = 0.28, pause = 0.35, lodged = 0.15 },   -- (a string's end: its recovery, lodged)
    -- E2, the slam: on a locked point; rings run out (two in phase 3).
    slam = { lift = 0.7, r = 70, ring = { thick = 30, speed = 380, life = 1.6 }, again = 1.0, lodged = 0.35 },
    -- E3, the lunge: a lane tracks, freezes; the head crosses; stunned open.
    -- (its signature: the last coil s of the tell held still, drawn back
    -- back px from the creature, then the strike.)
    -- (turn: s it holds after crossing before the next move; a string's end
    -- leaves it stunned, open, the recovery.)
    lunge = { tell = 0.9, lane = 220, speed = 1800, turn = 0.2, lureLonger = 0.2, coil = 0.45, back = 70,
              bounce = { aim = 0.3, lock = 0.1 } },        -- (off the wall: s turning on the creature, the last lock s locked)
    -- The triple slam: strikes, s apart; each shadow grows shadow s where the
    -- creature is, then the jaw strikes there.
    slam3 = { n = 3, gap = 0.5, shadow = 0.55 },
    -- E4, the gulp: the pull, the clap, a fan; then the throat bulges.
    -- (its channel: three dash bites through the tell and the inhale break it)
    gulp = { tell = 1.0, inhale = 1.6, pull = 120, clap = 160, fan = 9, spread = 0.9, speed = 1.2, swallow = 0.3 },
    -- E5, the second jaw: out of the maw after a window.
    bite2 = { tell = 0.6, reach = 280, r = 30, out = 0.3 },
    -- E7, the lure's V: orbs crossing from the tail's side, one gap.
    lurev = { n = 7, rows = 4, gapAt = 4, speed = 0.75, step = 60 },
    -- E6, the coil: a ring closing in with one turning gap (phase 3).
    coil = { tell = 1.2, from = 560, to = 320, time = 2.0, thick = 70, gap = R(70), spin = R(60) },
    -- The strings, by phase (bosskit.lua): each string's moves back to back,
    -- then a recovery, open. lunge2: a second lunge, tracking, from where the
    -- first ended.
    -- (when: wanted only when the creature is so, bosskit.lua Kit.pick: the
    -- jaw's strings near, the lunges far.)
    strings = {
        { { "sweep", "sweep", "slam", when = "near" }, { "lunge", when = "far" }, { "slam3" }, { "lurev", "sweep" },
          { "gulp" } },
        { { "lunge", "bite2", when = "far" }, { "sweep", "slam", "sweep", when = "near" }, { "slam3", "bite2" },
          { "lurev", "lunge" }, { "gulp" } },
        { { "lunge", "lunge", when = "far" }, { "sweep", "sweep", "slam3", when = "near" }, { "coil" }, { "gulp" },
          { "slam3", "lunge", "bite2" } },
    },
    -- Each move's range: px from the head to the creature; it closes to the
    -- middle, beside it, before the move starts. The lunge needs it far.
    range = { sweep = { 120, 380 }, slam = { 100, 380 }, lunge = { 300, 900 }, bite2 = { 80, 300 }, slam3 = { 0, 9999 },
              default = { 160, 360 } },
    -- Where it hunts: weave px up and down; turn: px the creature must slip
    -- past it before it turns to face it.
    hunt = { weave = 70, turn = 80 },
    dodgeOpen = 1.0,
    phases = { 0.66, 0.33 },
    parry = { mul = 5, open = 1.5 },
}
-- Boss length by health only (the owner, 2026-12-05: a run of about 20
-- minutes, bosses about 100 / 140 / 180 s for a median build; no act gates).
-- Set from the lab's boss step (lab/bossfight.lua, the ladder's builds with
-- their levels' stat buffs, dashing every 1.2 s, two seeds): the median of
-- the six creatures lands near 140 s (it was 25 s at x1).
-- Every part scales alike, so the armour (a share of the core), its regrowth
-- and the openings keep their proportions; Threat's and endless's multipliers apply on top.
Eel.HP_SCALE = 5.2
Eel.SUMMON = "fry"                                       -- its summons, from phase 2: Fry, from its maw (bosskit.lua)
function Eel.summonAt(b) return Eel.at(b, Eel.T.maw[1] + Eel.T.maw[3], Eel.T.maw[2] + Eel.T.maw[4] / 2) end

-- Building -------------------------------------------------------------------------

function Eel.new(kind, def, world)
    local T = Eel.T
    local k = world.scale or 1
    local S = 3 * k
    local side = -1                                       -- -1: on the left, facing right
    local b = { kind = kind, def = def, rig = Eel, k = k, S = S, t = 0, side = side,
        world = world, entering = 2.0, parts = {}, list = {}, hazards = {}, open = 0, phase = 1,
        moveIdx = 0, seen = {}, move = nil, restT = 1.2, sway = 0,
        jawAngle = 0, jawRest = R(25) }
    b.homeX = Eel.anchorX(b, side)
    b.cx = b.homeX
    b.targetY = world.top + (world.bottom - world.top) * 0.42
    b.homeY = b.targetY
    b.cy = world.bottom + Eel.T.head.h * S                -- (it rises from the deep at its side)
    local function part(id, hp, extra)
        local p = { id = id, hp = hp * Eel.HP_SCALE, max = hp * Eel.HP_SCALE, dead = false, tell = false, tellT = 0 }
        for key, v in pairs(extra or {}) do p[key] = v end
        b.parts[id] = p
        b.list[#b.list + 1] = p
        return p
    end
    part("maw", T.hp.maw, { core = true })
    b.parts.core = b.parts.maw                            -- (boss.lua and game.lua read parts.core)
    part("jaw", T.hp.jaw, { jaw = true })
    part("plate", T.hp.plate, { plate = true })
    for i = 1, 3 do part("coil" .. i, T.hp.coil, { coil = i }) end
    part("lure", T.hp.lure, { lure = true })
    -- The body: led by the back of the head, trailing off behind it.
    local bx, by = Eel.neck(b)
    b.body = Rig.chain(T.body.n, T.body.seg * S, bx, by, side > 0 and 0 or math.pi)
    return b
end

-- Where the head holds on side (-1 left, 1 right).
function Eel.anchorX(b, side)
    local w = b.world.w
    return (side < 0) and w * 0.17 or w * 0.83
end

-- The facing: 1 to the right (on the left side), -1 to the left.
local function facing(b) return -b.side end

-- A point (art px from the head's pivot, as drawn facing right) in the water.
function Eel.at(b, ax, ay)
    return b.cx + ax * b.S * facing(b), b.cy + ay * b.S
end

-- The back of the head, where the body joins.
function Eel.neck(b)
    return Eel.at(b, -Eel.T.head.w * 0.45, 4)
end

-- The jaw: from its hinge, its angle in the water and its length (px).
function Eel.jaw(b)
    local hx, hy = Eel.at(b, Eel.T.hinge[1], Eel.T.hinge[2])
    local base = (facing(b) > 0) and 0 or math.pi
    local a = base + facing(b) * b.jawAngle
    local L = Eel.T.jaw.len * b.S
    return hx, hy, a, L, hx + math.cos(a) * L, hy + math.sin(a) * L
end

-- Geometry for boss.lua ----------------------------------------------------------------

local function headBox(b)
    local T, S = Eel.T.head, b.S
    return b.cx - T.w / 2 * S, b.cy - T.h / 2 * S, T.w * S, T.h * S
end

local function rectAt(b, r)                               -- an art rect (x, y, w, h facing right)
    local S = b.S
    local x0 = (facing(b) > 0) and r[1] or -(r[1] + r[3])
    return b.cx + x0 * S, b.cy + r[2] * S, r[3] * S, r[4] * S
end

local function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

-- A part's box (effects, aim).
function Eel.box(b, part)
    local T = Eel.T
    if part.core then return rectAt(b, T.maw) end
    if part.plate then return rectAt(b, T.plate) end
    if part.jaw then
        local hx, hy, a, L = Eel.jaw(b)
        local x, y = hx + math.cos(a) * L * 0.7, hy + math.sin(a) * L * 0.7
        local r = T.jaw.r * b.S
        return x - r, y - r, 2 * r, 2 * r
    end
    local c = b.body
    if part.coil then
        local span = T.coils[part.coil]
        local i = math.floor((span[1] + span[2]) / 2)
        local r = T.body.r * b.S
        return c.x[i] - r, c.y[i] - r, 2 * r, 2 * r
    end
    local r = T.lure.r * b.S                                 -- the lure at the tail's end
    return c.x[c.n] - r, c.y[c.n] - r, 2 * r, 2 * r
end

local function jawHits(b, x, y, w, h, from)
    local hx, hy, a, L = Eel.jaw(b)
    local ax, ay = hx + math.cos(a) * L * (from or 0), hy + math.sin(a) * L * (from or 0)
    local ex, ey = hx + math.cos(a) * L, hy + math.sin(a) * L
    local r = Eel.T.jaw.r * b.S
    return Rig.segBoxDist2(ax, ay, ex, ey, x, y, w, h) <= r * r
end

local function coilHits(b, part, x, y, w, h)
    local span = Eel.T.coils[part.coil]
    local c = b.body
    local r = Eel.T.body.r * b.S
    for i = span[1], span[2] - 1 do
        if Rig.segBoxDist2(c.x[i], c.y[i], c.x[i + 1], c.y[i + 1], x, y, w, h) <= r * r then return true end
    end
    return false
end

-- The part a box touches (a shot, a bite), or nil: the jaw and the plate in
-- front, then the maw, the coils, the lure.
function Eel.hitTest(b, x, y, w, h)
    local P = b.parts
    if not P.jaw.dead and jawHits(b, x, y, w, h) then return P.jaw end
    if not P.plate.dead then
        local px, py, pw, ph = rectAt(b, Eel.T.plate)
        if overlap(x, y, w, h, px, py, pw, ph) then return P.plate end
    end
    local mx, my, mw, mh = rectAt(b, Eel.T.maw)
    if not P.maw.dead and overlap(x, y, w, h, mx, my, mw, mh) then return P.maw end
    for i = 1, 3 do
        local p = P["coil" .. i]
        if not p.dead and coilHits(b, p, x, y, w, h) then return p end
    end
    if not P.lure.dead then
        local lx, ly, lw, lh = Eel.box(b, P.lure)
        if overlap(x, y, w, h, lx, ly, lw, lh) then return P.lure end
    end
    -- (The head's bulk soaks a shot as the maw would: shielded or not.)
    local hx, hy, hw, hh = headBox(b)
    if not P.maw.dead and overlap(x, y, w, h, hx, hy, hw, hh) then return P.maw end
    return nil
end

-- Whether a box touching the eel is hurt, and by what (the cause of death).
Eel.HAZARD_MOVE = { ring = "slam", clap = "gulp", inner = "second jaw", coilring = "coil", impact = "slam" }
-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Eel.DODGEABLE = { sweep = true, slam = true, lunge = true, ["second jaw"] = true }
function Eel.hurts(b, x, y, w, h)
    if b.entering > 0 then return false end
    local m = b.move
    local hx, hy, hw, hh = headBox(b)
    if overlap(x, y, w, h, hx, hy, hw, hh) then return true, (m and m.kind == "lunge" and m.stage == "go") and "lunge" or "touch" end
    if b.jawArmed and not b.parts.jaw.dead and jawHits(b, x, y, w, h, 1 - Eel.T.jaw.lethal) then
        return true, (m and m.kind) or "sweep"
    end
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
                if math.abs(d - z.r) <= z.thick / 2 + half then return true, Eel.HAZARD_MOVE.ring end
            elseif z.kind == "impact" or z.kind == "clap" then
                if (cx - z.x) ^ 2 + (cy - z.y) ^ 2 <= (z.r + half) ^ 2 then return true, Eel.HAZARD_MOVE[z.kind] end
            elseif z.kind == "inner" then
                if Rig.segBoxDist2(z.x0, z.y0, z.x1, z.y1, x, y, w, h) <= z.r * z.r then return true, Eel.HAZARD_MOVE.inner end
            elseif z.kind == "coilring" then
                local dx, dy = cx - z.x, cy - z.y
                local d = math.sqrt(dx * dx + dy * dy)
                if math.abs(d - z.r) <= z.thick / 2 + half then
                    local a = math.atan2(dy, dx)
                    local off = (a - z.gapA + math.pi) % (2 * math.pi) - math.pi
                    if math.abs(off) > z.gap / 2 then return true, Eel.HAZARD_MOVE.coilring end
                end
            end
        end
    end
    return false
end

-- Always hit once arrived: the maw's armor soaks instead (bosskit.lua).
function Eel.shielded(b, part)
    return b.entering > 0
end

-- The damage a part takes from a hit (a lodged jaw takes double).
function Eel.damageMul(b, part)
    if part.jaw and b.lodged then return 2 end
    return 1
end

-- A dash bite on part (game.lua biteBoss): on the swinging jaw, a parry.
-- Returns the bite's multiplier.
function Eel.onBite(b, part)
    local m = b.move
    -- The gulp's channel: three dash bites on its head break it.
    if m and m.kind == "gulp" and b.channel then
        if Kit.channelBite(b, b.ctx) then m.stage, m.t, m.broken = "parried", 0, true end
        return 1
    end
    if part.jaw and b.jawArmed and m and (m.kind == "sweep" or m.kind == "slam") and m.stage ~= "tell" then
        m.stage, m.t = "parried", 0
        b.jawArmed = false
        b.open = math.max(b.open, Eel.T.parry.open)
        b.parried = (b.parried or 0) + 1
        b.strPos = 1e9                                        -- (a parry ends its string: it recovers, open)
        return Eel.T.parry.mul
    end
    return 1
end

-- Moves ------------------------------------------------------------------------------

-- A move's tell (bosskit.lua), never under the move's own least (a slam
-- must lift, a lunge must coil).
local function tellFor(b, kind, least)
    return math.max(Kit.tell(b, kind), (least or 0) * Kit.tempo(b))
end

local function shoot(b, ctx, x, y, ang, speed, pat)
    pat = pat or {}
    pat.tint = b.kind
    ctx.fire(x, y, ang, speed, pat)
end

local function startMove(b, kind, ctx)
    local P = b.parts
    local m = { kind = kind, t = 0, stage = "tell" }
    if (kind == "sweep" or kind == "slam") and P.jaw.dead then return nil end
    if kind == "lurev" and P.lure.dead then return nil end
    if kind == "sweep" then
        m.tell = tellFor(b, kind)
    elseif kind == "slam" then
        m.tell = tellFor(b, kind, Eel.T.slam.lift)
        m.x, m.y = ctx.px, ctx.py
    elseif kind == "lunge" then
        m.tell = tellFor(b, kind, Eel.T.lunge.tell) + (P.lure.dead and Eel.T.lunge.lureLonger or 0)
    elseif kind == "slam3" then
        m.tell = tellFor(b, kind, Eel.T.slam.lift)
        m.sh, m.hit = {}, {}
    elseif kind == "lunge2" then
        m.tell = tellFor(b, kind)                              -- (a snap: it tracks, from where the first ended)
    elseif kind == "gulp" then
        m.tell = tellFor(b, kind, Eel.T.gulp.tell)
        Kit.channelStart(b)
    elseif kind == "lurev" then
        m.tell = tellFor(b, kind)
    elseif kind == "coil" then
        m.tell = tellFor(b, kind, Eel.T.coil.tell)
    elseif kind == "bite2" then
        m.tell = tellFor(b, kind, Eel.T.bite2.tell)
    end
    b.lodged = false
    b.seen[kind] = true
    ctx.move = kind
    ctx.emit("bosstell", b.cx, b.cy, { part = "head", move = kind, rig = "eel" })   -- (its tell's sound: main.lua)
    return m
end

local function endMove(b, m)
    b.move = nil
    b.jawArmed, b.lodged, b.marker, b.lane, b.pull = false, false, nil, nil, nil
    b.channel, b.lastMove = nil, m.kind
    Kit.moveDone(b, Eel.T.strings)                         -- (the next in its string, or a recovery)
    -- (a string ending on the jaw leaves it lodged through the recovery)
    if Kit.recovering(b) and (m.kind == "sweep" or m.kind == "slam" or m.kind == "slam3") and not b.parts.jaw.dead then b.lodged = true end
end

-- The jaw eases toward angle a (rad, from facing straight ahead).
local function jawToward(b, a, dt, rate)
    local d = a - b.jawAngle
    local step = (rate or 6) * dt
    if math.abs(d) <= step then b.jawAngle = a else b.jawAngle = b.jawAngle + (d > 0 and step or -step) end
end

local function updateMove(b, m, dt, ctx)
    local T, P = Eel.T, b.parts
    m.t = m.t + dt
    local frozen = m.stage == "tell" and m.t >= (m.tell or 0) - T.tell.freeze
    if m.kind == "sweep" then
        local S = T.sweep
        local up, down = -S.arc / 2, S.arc / 2              -- (from up-ahead, through ahead, to down-ahead)
        if m.stage == "tell" then
            jawToward(b, up - R(10), dt, 4)                  -- cocked back
            local hx, hy, a, L = Eel.jaw(b)
            b.marker = { kind = "arc", x = hx, y = hy, r = L, from = 1 - T.jaw.lethal, face = facing(b),
                a0 = up, a1 = down, locked = frozen }
            P.jaw.tell = true
            if m.t >= m.tell then m.stage, m.t, b.jawArmed = "out", 0, true; P.jaw.tell = false end
        elseif m.stage == "out" or m.stage == "back" then
            local u = math.min(1, m.t / S.time)
            local e = u * u * (3 - 2 * u)
            if m.stage == "out" then b.jawAngle = up + (down - up) * e else b.jawAngle = down + (up - down) * e end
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
            jawToward(b, b.jawRest, dt, 3)
            if m.t >= T.parry.open then return true end
        end
    elseif m.kind == "slam" then
        local S = T.slam
        if m.stage == "tell" then
            if not frozen then m.x, m.y = ctx.px, ctx.py end
            jawToward(b, -R(100), dt, 5)                     -- lifted over the skull
            b.marker = { kind = "slam", x = m.x, y = m.y, r = S.r, locked = frozen }
            P.jaw.tell = true
            if m.t >= m.tell then
                P.jaw.tell = false
                m.stage, m.t = "strike", 0
                b.hazards[#b.hazards + 1] = { kind = "impact", x = m.x, y = m.y, r = S.r, t = 0, life = 0.12 }
                b.hazards[#b.hazards + 1] = { kind = "ring", x = m.x, y = m.y, r = S.r * 0.5, thick = S.ring.thick,
                    speed = S.ring.speed, t = 0, life = S.ring.life }
                ctx.emit("bossslam", m.x, m.y)
                b.marker = nil
                b.jawArmed = false
                b.lodged = true
                b.open = S.lodged
                m.second = (b.phase >= 3) and S.again or nil
            end
        elseif m.stage == "strike" then
            jawToward(b, R(60), dt, 9)
            if m.second and m.t >= m.second then
                m.second = nil
                b.hazards[#b.hazards + 1] = { kind = "ring", x = m.x, y = m.y, r = S.r * 0.5, thick = S.ring.thick,
                    speed = S.ring.speed, t = 0, life = S.ring.life }
            end
            if m.t >= S.lodged then return true end
        elseif m.stage == "parried" then
            b.marker = nil
            jawToward(b, b.jawRest, dt, 3)
            if m.t >= T.parry.open then return true end
        end
    elseif m.kind == "slam3" then
        local S, S3 = T.slam, T.slam3
        -- the jaw high through the tell, down hard at each strike, up again
        local down = m.last and (m.t - m.last) < 0.18
        jawToward(b, down and R(60) or -R(100), dt, down and 14 or 7)
        P.jaw.tell = m.stage == "tell"
        for k = 1, S3.n do
            local at = m.tell + (k - 1) * S3.gap
            if not m.sh[k] and m.t >= at - S3.shadow then
                -- the shadow: where the creature is now (struck as it was)
                m.sh[k] = { x = ctx.px, y = ctx.py }
                b.hazards[#b.hazards + 1] = { kind = "shadow", x = ctx.px, y = ctx.py, r = S.r, t = 0, life = S3.shadow,
                    live = false }
            end
            if m.sh[k] and not m.hit[k] and m.t >= at then
                m.hit[k], m.last = true, m.t
                local x, y = m.sh[k].x, m.sh[k].y
                b.hazards[#b.hazards + 1] = { kind = "impact", x = x, y = y, r = S.r, t = 0, life = 0.12 }
                if k == S3.n then
                    b.hazards[#b.hazards + 1] = { kind = "ring", x = x, y = y, r = S.r * 0.5, thick = S.ring.thick,
                        speed = S.ring.speed, t = 0, life = S.ring.life }
                end
                ctx.move = "slam"
                ctx.emit("bossslam", x, y)
            end
        end
        if m.stage == "tell" and m.t >= m.tell then m.stage = "strike" end
        return m.t >= m.tell + (S3.n - 1) * S3.gap + S.lodged
    elseif m.kind == "lunge" or m.kind == "lunge2" then
        local L = T.lunge
        local second = m.kind == "lunge2"
        if m.stage == "tell" then
            -- Drawn back from the creature, and for the last of the tell held
            -- still: the coil before the strike. (The second lunge goes from
            -- where the first ended, at once.)
            if not second and m.t < m.tell - L.coil then
                local bx = ctx.px + b.side * (T.range.lunge[1] + L.back) * b.k
                b.cx = b.cx + (bx - b.cx) * math.min(1, dt * 3)
            end
            b.coiled = not second and m.t >= m.tell - L.coil
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            local hx, hy = b.cx, b.cy
            b.lane = { x0 = hx, y0 = hy, x1 = m.tx, y1 = m.ty, w = L.lane, locked = frozen }
            -- extended past the creature to the far edge
            local dx, dy = m.tx - hx, m.ty - hy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local reach = b.world.w
            b.lane.x1, b.lane.y1 = hx + dx / d * reach, hy + dy / d * reach
            m.dx, m.dy = dx / d, dy / d
            b.lureFlash = true
            if m.t >= m.tell then m.stage, m.t = "go", 0; b.lureFlash, b.coiled = false, false; ctx.emit("bosscharge", b.cx, b.cy) end
        elseif m.stage == "go" then
            b.cx, b.cy = b.cx + m.dx * L.speed * b.k * dt, b.cy + m.dy * L.speed * b.k * dt
            local W = b.world
            local out = b.cx < W.w * 0.1 or b.cx > W.w * 0.9 or b.cy < W.top + 40 or b.cy > W.bottom - 40
            if out or m.t > 1.2 then
                b.cx = math.max(W.w * 0.1, math.min(W.w * 0.9, b.cx))
                b.cy = math.max(W.top + 60, math.min(W.bottom - 80, b.cy))
                b.lane = nil
                b.homeY = b.cy
                ctx.emit("bossslam", b.cx, b.cy)
                if out and m.kind == "lunge" and not m.bounced then
                    m.stage, m.t, m.bounced = "bounce", 0, true   -- off the wall: it turns on the creature
                else
                    m.stage, m.t = "turn", 0
                    b.side = (b.cx < W.w / 2) and -1 or 1     -- it holds this side now
                end
            end
        elseif m.stage == "bounce" then
            -- Off the wall it turns on the creature (tracking, then locked)
            -- and lunges again.
            local B = L.bounce
            if m.t < B.aim - B.lock then m.tx, m.ty = ctx.px, ctx.py end
            local dx, dy = m.tx - b.cx, m.ty - b.cy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            m.dx, m.dy = dx / d, dy / d
            b.side = (dx > 0) and -1 or 1                     -- (facing it)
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
            if m.t >= L.turn then return true end
        end
    elseif m.kind == "gulp" then
        local G = T.gulp
        local mx, my = Eel.at(b, T.maw[1] + T.maw[3] / 2, T.maw[2] + T.maw[4] / 2)
        if m.stage == "tell" then
            jawToward(b, R(50), dt, 3)                       -- the gape opens
            b.lureDark = true
            b.marker = { kind = "gulp", x = mx, y = my, r = G.clap, locked = frozen }
            if m.t >= m.tell then m.stage, m.t = "inhale", 0 end
        elseif m.stage == "inhale" then
            b.pull = { x = mx, y = my, speed = G.pull * b.k }
            b.marker = { kind = "gulp", x = mx, y = my, r = G.clap, locked = true }
            if m.t >= G.inhale then
                b.pull, b.marker, b.lureDark = nil, nil, false
                b.hazards[#b.hazards + 1] = { kind = "clap", x = mx, y = my, r = G.clap * b.k, t = 0, life = 0.15 }
                ctx.emit("bossslam", mx, my)
                local aim = math.atan2(ctx.py - my, ctx.px - mx)
                for k = 0, G.fan - 1 do
                    local a = aim + (k / (G.fan - 1) - 0.5) * G.spread
                    shoot(b, ctx, mx, my, a, ctx.pelletSpeed * G.speed)
                end
                jawToward(b, b.jawRest, 1, 99)
                m.stage, m.t = "swallow", 0
                Kit.channelDone(b, ctx)                       -- (not broken: it enrages)
            end
        elseif m.stage == "swallow" then
            if m.t >= G.swallow then return true end
        elseif m.stage == "parried" then                      -- (broken: bosskit.lua stuns it)
            b.pull, b.marker, b.lureDark = nil, nil, false
            return true
        end
    elseif m.kind == "bite2" then
        local B2 = T.bite2
        local mx, my = Eel.at(b, T.maw[1] + T.maw[3], T.maw[2] + T.maw[4] / 2)
        if m.stage == "tell" then
            b.bulge = math.min(1, m.t / m.tell)
            if m.t >= m.tell then
                m.stage, m.t = "out", 0
                b.bulge = 0
                b.hazards[#b.hazards + 1] = { kind = "inner", x0 = mx, y0 = my, x1 = mx + facing(b) * B2.reach * b.k, y1 = my,
                    r = B2.r * b.k, t = 0, life = B2.out }
                ctx.emit("jawbite", mx + facing(b) * B2.reach * b.k * 0.5, my)
            end
        elseif m.t >= B2.out then
            return true
        end
    elseif m.kind == "lurev" then
        local V = T.lurev
        if m.stage == "tell" then
            b.lureFlash = true
            if m.t >= m.tell then
                b.lureFlash = false
                -- The V from the tail's side: rows of orbs, one hole.
                -- (Inside the water from the start, the tip leading: a shot
                -- born past the edge would leave at once.)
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
    if f <= Eel.T.phases[2] then return 3 end
    if f <= Eel.T.phases[1] then return 2 end
    return 1
end

function Eel.update(b, dt, ctx)
    b.t = b.t + dt
    b.ctx = ctx                                              -- (onBite's channel bites emit through it)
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
    local nx, ny = Eel.neck(b)
    Rig.follow(b.body, nx, ny + math.sin(b.sway * 2.2) * 4 * b.k)
    -- the body's tail curls with a slow wave (a little sideways drift a link)
    local c = b.body
    for i = 2, c.n do
        c.y[i] = c.y[i] + math.sin(b.sway * 1.6 - i * 0.45) * 0.6 * b.k
    end
    updateHazards(b, dt)
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        local k = 1 - b.entering / 2.0
        local e = 1 - (1 - k) * (1 - k)
        local from = b.world.bottom + Eel.T.head.h * b.S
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
    -- Its place: the chase (bosskit.lua) beside the creature, facing it,
    -- unless a move holds it; stunned, it sinks a little, its jaw slack;
    -- recovering, it stays where it is.
    local T = Eel.T
    local m = b.move
    local holding = m and ((m.kind == "lunge" or m.kind == "lunge2") and m.stage ~= "tell")
    b.lookX, b.lookY = ctx.px, ctx.py
    if Kit.stunned(b) then
        b.cy = math.min(b.cy + 20 * b.k * dt, b.world.bottom - 120 * b.k)
        jawToward(b, R(40), dt, 2)
    elseif not holding and not b.coiled then
        local Hn = T.hunt
        if not m and not Kit.recovering(b) then
            -- it turns when the creature slips past it
            if ctx.px < b.cx - Hn.turn * b.k then b.side = 1
            elseif ctx.px > b.cx + Hn.turn * b.k then b.side = -1 end
        end
        if not m and not Kit.recovering(b) then
            local r = T.range[Kit.peek(b, T.strings, ctx)] or T.range.default
            local dist = (r[1] + math.min(r[2], 600)) / 2
            local ux, uy = b.side, -0.12
            local d = math.sqrt(ux * ux + uy * uy)
            local wx, wy = Kit.standOff(b, ctx, dist * b.k, ux / d, uy / d)
            wy = math.max(b.world.top + 90 * b.k, math.min(b.world.bottom - 120 * b.k,
                wy + math.sin(b.sway * 0.5) * Hn.weave * b.k))
            Kit.approach(b, dt, ctx, wx, wy)
        end
        if not m or m.kind == "lurev" or m.kind == "coil" or m.kind == "lunge" or m.kind == "lunge2" then
            if not b.lodged then jawToward(b, b.jawRest, dt, 2) end
        end
    end
    -- The moves: its strings, one move at a time; each starts once the
    -- creature is in its range (or after the chase's wait).
    if b.move then
        if updateMove(b, b.move, dt, ctx) then endMove(b, b.move) end
    elseif not Kit.stunned(b) then
        b.restT = b.restT - dt
        if b.restT <= 0 then
            local kind = Kit.peek(b, T.strings, ctx)
            local r = T.range[kind] or { 0, 9999 }
            b.chaseT = (b.chaseT or 0) + dt
            local hx, hy = b.cx, b.cy
            if Kit.inRange(ctx, hx, hy, { r[1] * b.k, r[2] * b.k }) or b.chaseT >= Kit.T.chase.wait then
                b.chaseT = 0
                local _, first = Kit.advance(b, T.strings, ctx)
                if first then b.snapNext = false end
                local mv = startMove(b, kind, ctx)
                if mv then b.move = mv else Kit.moveDone(b, T.strings) end   -- (it cannot: on with the string)
            end
        end
    end
end

return Eel
