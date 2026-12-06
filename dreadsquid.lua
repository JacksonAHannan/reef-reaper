-- Reef Reaper -- the Dread Squid reworked: the final boss in three acts (the
-- owner, 2026-12-02: "Its the final boss, so it should be the most difficult
-- boss to fight and be pretty unique and powerful ... a boss fight sequence
-- that feels appropriately epic"; their picks: all three acts, the dark acts,
-- about two minutes, the Embrace; research/squid-rework.md, local). Pure Lua:
-- no LOVE calls. A rigged boss: boss.lua builds it for the squid's def while
-- Boss.DREAD is on, as it is since it shipped (2026-12-06; the old squid.lua
-- stays dormant behind the switch's off).
--
-- The real one: the largest eyes of any animal, eight arms and two long
-- feeding tentacles with clubs, the beak in the ring of arms, jet
-- propulsion, ink, skin that flashes patterns; it hunts in the dark.
--
-- The sequence (its acts by the eye's health: T.acts):
--   prelude   the water goes black; the eye opens (its entrance, untouchable)
--   act 1     the Watcher: hidden in the dark, the eye at the top. The Gaze:
--             its light sweeps to you, freezes, and two arms slam where it
--             rests (a dash bite on a landed arm parries it; three sever it).
--             The Club Spear down a tracking lane. Ink Bloom, its channel:
--             decoy eyes, three bites on the real one.
--   rise      it hauls into view; the two arms grip the walls (b.arena)
--   act 2     the Grapple: the gripping arms narrow the arena and fire
--             sucker rings (sever one: its side opens); the Beak's pull and
--             chomp (a dash bite on it as it closes parries); the Clubs, two
--             slams, the second where you were; the sweeps, told by its
--             skin's pattern (b.code)
--   abyss     it lets go, jets off, inks the whole water
--   act 3     Last Light: in the deepest dark (b.dark), seen by its
--             photophores; the Lunge from the dark (it hangs open after);
--             arms in the dark (sweeps); the Flare, a ring of shots and a
--             beat of light
--   embrace   from T.acts[3]: eight arms spiral in (a closing ring, its gaps
--             turning); three bites on the eye before it closes. Done: the
--             finale (ctx.finish beats it); closed: a heavy hit, the eye
--             heals a little, again.
-- The game reads b.arena (the walls the creature is kept within) and b.dark
-- (the fight's darkness, main.lua's light map).

local Rig = require("rig")
local Kit = require("bosskit")

local Dread = {}

local R = math.rad

Dread.T = {
    -- Art px at the boss's S (3 x its depth's scale), from the eye.
    eye = { r = 22 }, beak = { 0, 36, 13 }, mantle = { 0, -74, 42 },
    -- (the eye 1900: the lab's boss step, 2026-12-02, at 1250 put the middle
    -- of the six creatures at about 80 s; the owner's target is about two
    -- minutes for a good build, and the acts' 11 s or so do not scale)
    hp = { eye = 1900, beak = 300, arm = 220, club = 200, mantle = 800 },
    acts = { 0.70, 0.35, 0.10 },                        -- the eye's share left: act 2, act 3, the Embrace
    prelude = 4.0, rise = 3.0, abyss = 2.5, finale = 1.6,
    dark = { prelude = 1.0, [1] = 1.0, rise = 0.5, [2] = 0.4, abyss = 1.3, [3] = 1.3, embrace = 1.0, finale = 0 },
    tell = Kit.T.tell,
    -- The Gaze: its light tracks track s, freezes, then two arms slam its
    -- spot (r px), lying there lodged s (a dash bite on one: a parry).
    gaze = { track = 1.1, r = 95, cone = R(16), lodged = 0.55, open = 1.3, parries = 3 },
    -- The Club Spear: a lane that tracks, freezes, then the club lances
    -- down it at speed px/s; it lies there retract s.
    spear = { tell = 0.9, lane = 70, retract = 0.55, r = 34 },
    -- Ink Bloom, its channel: decoy eyes, each gazing every every s; left
    -- alone time s, all their gazes strike at once.
    ink = { decoys = 3, time = 6.0, every = 1.8, r = 80, spread = 380 },
    -- The walls: each gripping arm keeps inset of the water's width.
    walls = { inset = 0.13, r = 26, every = 2.6, ring = 9, speed = 0.55 },
    -- The Beak: its pull (px/s) through tell s, the chomp (r px, live s);
    -- a dash bite on it in the last parry s is a parry, stunning it open.
    beak2 = { tell = 1.5, pull = 240, r = 85, live = 0.16, parry = 0.4, open = 2.0 },
    -- The Clubs: two slams, the second where the creature was.
    clubs = { shadow = 0.65, gap = 0.6, r = 85, after = 0.4 },
    -- The sweeps: an arm sweeps the water side to side (w px thick), its
    -- side told by its skin's pattern through code s.
    sweep = { code = 1.0, speed = 950, w = 80 },
    -- Act 3: it circles at the edges; the Lunge (a lit lane, then through it,
    -- then open s still); the Flare (a ring of shots, the water lit lit s).
    circle = { rx = 0.40, ry = 0.30, speed = 0.35 },
    lunge = { tell = 0.85, lane = 210, speed = 1700, open = 1.6 },
    flare = { tell = 0.7, ring = 14, speed = 0.6, lit = 0.6 },
    -- The Embrace: the ring closes from from px to to px around the eye in
    -- time s; gaps gaps of gap rad, turning spin rad/s; closed, the eye
    -- heals setback of its health and it starts again.
    embrace = { from = 640, to = 70, time = 6.5, gaps = 3, gap = R(36), spin = R(45), thick = 80, setback = 0.04 },
    strings = {
        { { "gaze", "gaze" }, { "spear", when = "far" }, { "gaze", "spear" }, { "ink" } },
        { { "beak", when = "near" }, { "clubs", "sweep" }, { "sweep", "clubs" }, { "beak", "clubs" } },
        { { "lunge", "flare" }, { "darkarms", "lunge" }, { "flare", "darkarms", "lunge" } },
    },
    range = { gaze = { 0, 9999 }, spear = { 200, 9999 }, ink = { 0, 9999 }, beak = { 0, 520 }, clubs = { 0, 9999 },
              sweep = { 0, 9999 }, lunge = { 0, 9999 }, flare = { 0, 9999 }, darkarms = { 0, 9999 },
              default = { 0, 9999 } },
    dodgeOpen = 1.0,
    parry = { mul = 5, open = 1.5 },
}
-- Boss length by health only (the owner, 2026-12-05: a run of about 20
-- minutes, bosses about 100 / 140 / 180 s for a median build; no act gates).
-- Set from the lab's boss step (lab/bossfight.lua, the ladder's builds with
-- their levels' stat buffs, dashing every 1.2 s, two seeds): the median of
-- the six creatures lands near 180 s (it was 92 s at x1).
-- Every part scales alike, so the armour (a share of the core), its regrowth
-- and the openings keep their proportions; Threat's and endless's multipliers apply on top.
-- (Its x1 eye of 1900 was tuned to about two minutes for a good build on
-- 2026-12-02; the new depth-3 target replaces it.)
Dread.HP_SCALE = 2.1
Dread.SUMMON = "lanternfish"
-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Dread.DODGEABLE = { gaze = true, spear = true, beak = true, sweep = true, lunge = true, clubs = true }

local function W(b) return b.world end

-- An art point (from the eye) in the water.
function Dread.at(b, ax, ay)
    return b.cx + ax * b.S, b.cy + ay * b.S
end
function Dread.summonAt(b) return Dread.at(b, 0, 40) end

-- Building -------------------------------------------------------------------------

function Dread.new(kind, def, world)
    local T = Dread.T
    local k = world.scale or 1
    local b = { kind = kind, def = def, rig = Dread, dread = true, k = k, S = 3 * k, t = 0, world = world,
        entering = T.prelude, parts = {}, list = {}, hazards = {}, open = 0, phase = 1, act = 1,
        moveIdx = 0, seen = {}, move = nil, restT = 1.4, eyeOpen = 0, dark = T.dark.prelude, sway = 0,
        side = -1 }
    b.cx = world.w / 2
    b.cy = world.top + 120 * k
    b.targetY = b.cy
    local function part(id, hp, extra)
        local p = { id = id, hp = hp * Dread.HP_SCALE, max = hp * Dread.HP_SCALE, dead = false, tell = false, tellT = 0 }
        for key, v in pairs(extra or {}) do p[key] = v end
        b.parts[id] = p
        b.list[#b.list + 1] = p
        return p
    end
    part("eye", T.hp.eye, { core = true })
    b.parts.core = b.parts.eye
    part("beak", T.hp.beak, { beak = true })
    part("mantle", T.hp.mantle, { mantle = true })
    part("arm1", T.hp.arm, { arm = 1, parries = 0 })
    part("arm2", T.hp.arm, { arm = 2, parries = 0 })
    part("club1", T.hp.club, { club = 1 })
    part("club2", T.hp.club, { club = 2 })
    -- Its arms in the water: each a reach (from, to) when out; nil when not.
    b.arms = {}
    return b
end

-- Geometry -------------------------------------------------------------------------

local function circle(b, c) return b.cx + c[1] * b.S, b.cy + c[2] * b.S, c[3] * b.S end
local function boxHitsCircle(x, y, w, h, cx, cy, r)
    local dx = math.max(x - cx, 0, cx - (x + w))
    local dy = math.max(y - cy, 0, cy - (y + h))
    return dx * dx + dy * dy <= r * r
end
local function cbox(x, y, r) return x - r, y - r, 2 * r, 2 * r end

-- The walls' x (the gripping arms), or nil.
local function wallX(b, i)
    if not b.arena then return nil end
    return (i == 1) and b.arena.left or b.arena.right
end

function Dread.box(b, part)
    local T = Dread.T
    if part.core then return cbox(b.cx, b.cy, T.eye.r * b.S) end
    if part.beak then return cbox(circle(b, T.beak)) end
    if part.mantle then return cbox(circle(b, T.mantle)) end
    if part.arm then
        local a = b.arms[part.arm]
        local x = wallX(b, part.arm)
        if x then return cbox(x, (W(b).top + W(b).bottom) / 2, T.walls.r * b.S) end
        if a then return cbox(a.x1, a.y1, 30 * b.k) end
        return cbox(part.arm == 1 and 0 or W(b).w, b.cy, 30 * b.k)
    end
    local c = b.clubs and b.clubs[part.club]
    if c then return cbox(c.x, c.y, T.spear.r * b.k) end
    return cbox(b.cx + (part.club == 1 and -60 or 60) * b.k, b.cy + 80 * b.k, 20 * b.k)
end

-- Whether a box touches a reach (an arm or a club out in the water).
local function reachHits(seg, x, y, w, h, r)
    return seg and Rig.segBoxDist2(seg.x0, seg.y0, seg.x1, seg.y1, x, y, w, h) <= r * r
end

-- The part a box touches.
function Dread.hitTest(b, x, y, w, h)
    local T, P = Dread.T, b.parts
    if not P.eye.dead and boxHitsCircle(x, y, w, h, b.cx, b.cy, T.eye.r * b.S) then return P.eye end
    if b.act >= 2 or b.embrace then
        if not P.beak.dead and boxHitsCircle(x, y, w, h, circle(b, T.beak)) then return P.beak end
        if not P.mantle.dead and boxHitsCircle(x, y, w, h, circle(b, T.mantle)) then return P.mantle end
    end
    for i = 1, 2 do
        local p = P["arm" .. i]
        if not p.dead then
            local wx = wallX(b, i)
            if wx and x < wx + T.walls.r * b.S and x + w > wx - T.walls.r * b.S then return p end
            if reachHits(b.arms[i], x, y, w, h, 16 * b.k) then return p end
        end
        local c = P["club" .. i]
        if not c.dead and b.clubs and b.clubs[i] and boxHitsCircle(x, y, w, h, b.clubs[i].x, b.clubs[i].y, T.spear.r * b.k) then
            return c
        end
    end
    return nil
end

-- Whether a box touching it is hurt, and by what.
function Dread.hurts(b, x, y, w, h)
    if b.entering > 0 or b.trans or b.finale then return false end
    local T = Dread.T
    if boxHitsCircle(x, y, w, h, b.cx, b.cy, T.eye.r * b.S * 1.2) then
        return true, (b.move and b.move.kind == "lunge" and b.move.stage == "go") and "lunge" or "touch"
    end
    for i = 1, 2 do                                         -- the gripping arms' bodies
        local wx = wallX(b, i)
        if wx and not b.parts["arm" .. i].dead and x < wx + T.walls.r * b.S * 0.7 and x + w > wx - T.walls.r * b.S * 0.7 then
            return true, "arm"
        end
    end
    local cx, cy = x + w / 2, y + h / 2
    local half = math.max(w, h) / 2
    for _, z in ipairs(b.hazards) do
        if z.live ~= false then
            if z.kind == "slam" or z.kind == "chomp" then
                if (cx - z.x) ^ 2 + (cy - z.y) ^ 2 <= (z.r + half) ^ 2 then return true, z.move end
            elseif z.kind == "spear" then
                if Rig.segBoxDist2(z.x0, z.y0, z.x1, z.y1, x, y, w, h) <= z.r * z.r then return true, "spear" end
            elseif z.kind == "sweep" then
                if cx + half > z.x - z.w / 2 and cx - half < z.x + z.w / 2 then return true, z.move or "sweep" end
            elseif z.kind == "ring" then
                local dx, dy = cx - z.x, cy - z.y
                local d = math.sqrt(dx * dx + dy * dy)
                if math.abs(d - z.r) <= z.thick / 2 + half then
                    local a = math.atan2(dy, dx)
                    local inGap = false
                    for g = 0, z.gaps - 1 do
                        local ga = z.gapA + g * 2 * math.pi / z.gaps
                        local off = (a - ga + math.pi) % (2 * math.pi) - math.pi
                        if math.abs(off) <= z.gap / 2 then inGap = true end
                    end
                    if not inGap then return true, "embrace" end
                end
            end
        end
    end
    return false
end

-- Untouchable through its entrance, its transitions and its finale; the eye
-- through the Embrace too (only the three bites end it).
function Dread.shielded(b, part)
    if b.entering > 0 or b.trans or b.finale then return true end
    if b.embrace and part.core then return true end
    return false
end

function Dread.damageMul(b, part)
    if part.arm and b.arms[part.arm] and b.arms[part.arm].lodged then return 2 end   -- (a landed arm, double)
    return 1
end

-- A dash bite: the eye in its channel (Ink Bloom, the Embrace); a landed
-- arm (a parry; three sever it); the club as it retracts; the beak as it
-- closes (a parry, stunning it).
function Dread.onBite(b, part)
    local m = b.move
    if part.core and b.channel and (b.embrace or (m and m.kind == "ink")) then
        if Kit.channelBite(b, b.ctx) then
            if b.embrace then
                b.finale = { t = 0 }
                b.embrace = nil
                b.channel = nil
            elseif m then m.stage, m.t = "broken", 0 end
        end
        return 1
    end
    local T = Dread.T
    if part.arm and b.arms[part.arm] and b.arms[part.arm].lodged then
        part.parries = (part.parries or 0) + 1
        b.arms[part.arm].lodged = false
        b.open = math.max(b.open, T.parry.open)
        b.parried = (b.parried or 0) + 1
        if part.parries >= T.gaze.parries then
            part.hp, part.dead = 0, true                          -- severed
            if b.ctx and b.ctx.emit then b.ctx.emit("bosspart", b.arms[part.arm].x1, b.arms[part.arm].y1, { part = part.id, boss = b }) end
        end
        return T.parry.mul
    end
    if part.club and b.clubs and b.clubs[part.club] and b.clubs[part.club].retracting then
        b.clubs[part.club].retracting = false
        b.open = math.max(b.open, T.parry.open)
        b.parried = (b.parried or 0) + 1
        return T.parry.mul
    end
    if part.beak and m and m.kind == "beak" and m.stage == "tell" and m.t >= m.tell - T.beak2.parry then
        m.stage, m.t = "parried", 0
        b.pull = nil
        b.stunned = Kit.T.channel.stun
        b.open = math.max(b.open, T.beak2.open)
        b.parried = (b.parried or 0) + 1
        return T.parry.mul
    end
    return 1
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

local function ring(b, ctx, x, y, n, speed, a0)
    for i = 0, n - 1 do shoot(b, ctx, x, y, (a0 or 0) + i / n * 2 * math.pi, ctx.pelletSpeed * speed) end
end

local function hazard(b, z)
    z.t = 0
    b.hazards[#b.hazards + 1] = z
    return z
end

-- An arm reaching from its wall or edge to (x, y), landing: a slam there.
local function slamArm(b, i, x, y, ctx, move)
    local T = Dread.T
    local w = W(b)
    local x0 = (i == 1) and 0 or w.w
    b.arms[i] = { x0 = x0, y0 = y, x1 = x, y1 = y, lodged = true, life = T.gaze.lodged }
    hazard(b, { kind = "slam", x = x, y = y, r = T.gaze.r * b.k, life = 0.14, move = move })
    ctx.emit("bossslam", x, y)
end

local function startMove(b, kind, ctx)
    local T, P = Dread.T, b.parts
    local m = { kind = kind, t = 0, stage = "tell" }
    if kind == "gaze" and P.arm1.dead and P.arm2.dead then kind, m.kind = "spear", "spear" end
    if (kind == "spear" or kind == "clubs") and P.club1.dead and P.club2.dead then return nil end
    if kind == "beak" and P.beak.dead then return nil end
    if kind == "gaze" then
        m.tell = tellFor(b, kind, T.gaze.track)
    elseif kind == "spear" then
        m.tell = tellFor(b, kind, T.spear.tell)
        m.club = (not P.club1.dead) and 1 or 2
        m.from = { x = (b.cx < ctx.px) and 0 or W(b).w, y = W(b).top + 40 * b.k }
    elseif kind == "ink" then
        m.tell = tellFor(b, kind)
        Kit.channelStart(b)
        m.decoys = {}
        for i = 1, T.ink.decoys do
            local a = (i - 1) / T.ink.decoys * 2 * math.pi + 0.5
            m.decoys[i] = { x = b.cx + math.cos(a) * T.ink.spread * b.k, y = b.cy + 140 * b.k + math.sin(a) * 120 * b.k,
                at = T.ink.every * (i / T.ink.decoys) }
        end
        b.decoys = m.decoys
    elseif kind == "beak" then
        m.tell = tellFor(b, kind, T.beak2.tell)
    elseif kind == "clubs" then
        m.tell = tellFor(b, kind, T.clubs.shadow)
        m.sh, m.hit = {}, {}
    elseif kind == "sweep" or kind == "darkarms" then
        m.tell = tellFor(b, kind, T.sweep.code)
        m.dir = (ctx.px < W(b).w / 2) and 1 or -1                 -- from the far side, toward it
        b.code = { dir = m.dir }
    elseif kind == "lunge" then
        m.tell = tellFor(b, kind, T.lunge.tell)
    elseif kind == "flare" then
        m.tell = tellFor(b, kind, T.flare.tell)
    end
    b.seen[kind] = true
    ctx.move = kind
    ctx.emit("bosstell", b.cx, b.cy, { part = "eye", move = kind, rig = "squid" })
    return m
end

local function endMove(b, m)
    b.move = nil
    b.marker, b.lane, b.pull, b.code, b.decoys, b.gaze = nil, nil, nil, nil, nil, nil
    b.channel, b.lastMove = nil, m.kind
    Kit.moveDone(b, Dread.T.strings)
end

local function updateMove(b, m, dt, ctx)
    local T, P = Dread.T, b.parts
    m.t = m.t + dt
    local frozen = m.stage == "tell" and m.t >= (m.tell or 0) - T.tell.freeze
    local w = W(b)
    if m.kind == "gaze" then
        if m.stage == "tell" then
            if not frozen then m.x, m.y = ctx.px, ctx.py end
            b.gaze = { x = m.x, y = m.y, r = T.gaze.r * b.k, locked = frozen }
            if m.t >= m.tell then
                m.stage, m.t = "strike", 0
                b.gaze = nil
                for i = 1, 2 do
                    if not P["arm" .. i].dead then slamArm(b, i, m.x + (i == 1 and -12 or 12) * b.k, m.y, ctx, "gaze") end
                end
                b.open = math.max(b.open, T.gaze.open)                -- the eye blinks open
            end
        elseif m.t >= T.gaze.lodged then
            return true
        end
    elseif m.kind == "spear" then
        local S = T.spear
        if m.stage == "tell" then
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            local dx, dy = m.tx - m.from.x, m.ty - m.from.y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local reach = w.w * 1.4
            b.lane = { x0 = m.from.x, y0 = m.from.y, x1 = m.from.x + dx / d * reach, y1 = m.from.y + dy / d * reach,
                w = S.lane, locked = frozen }
            if m.t >= m.tell then
                m.stage, m.t = "strike", 0
                local L = b.lane
                b.lane = nil
                hazard(b, { kind = "spear", x0 = L.x0, y0 = L.y0, x1 = L.x1, y1 = L.y1, r = S.r * b.k, life = 0.14 })
                b.clubs = b.clubs or {}
                b.clubs[m.club] = { x = m.tx, y = m.ty, retracting = true, x0 = L.x0, y0 = L.y0 }
                ctx.emit("bosscharge", m.tx, m.ty)
            end
        elseif m.t >= S.retract then
            if b.clubs then b.clubs[m.club] = nil end
            return true
        end
    elseif m.kind == "ink" then
        local I = T.ink
        b.dark = math.max(b.dark, T.dark[1] + 0.2)
        if m.stage == "tell" then
            if m.t >= m.tell then m.stage, m.t = "pump", 0 end
        elseif m.stage == "pump" then
            for _, d in ipairs(m.decoys) do                      -- each decoy's small gaze
                d.at = d.at - dt
                if d.at <= 0 then
                    d.at = I.every
                    hazard(b, { kind = "shadow", x = ctx.px, y = ctx.py, r = I.r * b.k, life = 0.6, live = false })
                    d.strike = { x = ctx.px, y = ctx.py, t = 0.6 }
                end
                if d.strike then
                    d.strike.t = d.strike.t - dt
                    if d.strike.t <= 0 then
                        hazard(b, { kind = "slam", x = d.strike.x, y = d.strike.y, r = I.r * b.k, life = 0.12, move = "ink" })
                        d.strike = nil
                    end
                end
            end
            if m.t >= I.time then                                -- left alone: every gaze at once, and it enrages
                for _, d in ipairs(m.decoys) do
                    hazard(b, { kind = "slam", x = ctx.px + (d.x - b.cx) * 0.25, y = ctx.py, r = I.r * 1.6 * b.k, life = 0.15, move = "ink" })
                end
                Kit.channelDone(b, ctx)
                return true
            end
        elseif m.stage == "broken" then
            return true
        end
    elseif m.kind == "beak" then
        local B = T.beak2
        local bx, by = circle(b, T.beak)
        if m.stage == "tell" then
            b.pull = { x = bx, y = by, speed = B.pull * b.k }
            b.marker = { kind = "beak", x = bx, y = by, r = B.r * b.k, locked = frozen }
            if m.t >= m.tell then
                b.pull, b.marker = nil, nil
                m.stage, m.t = "chomp", 0
                hazard(b, { kind = "chomp", x = bx, y = by, r = B.r * b.k, life = B.live, move = "beak" })
                ctx.emit("bossslam", bx, by)
            end
        elseif m.stage == "chomp" then
            if m.t >= 0.35 then return true end
        elseif m.stage == "parried" then
            if m.t >= 0.2 then return true end
        end
    elseif m.kind == "clubs" then
        local C = T.clubs
        for k = 1, 2 do
            local at = m.tell + (k - 1) * C.gap
            if not m.sh[k] and m.t >= at - C.shadow then
                m.sh[k] = { x = ctx.px, y = ctx.py }
                hazard(b, { kind = "shadow", x = ctx.px, y = ctx.py, r = C.r * b.k, life = C.shadow, live = false })
            end
            if m.sh[k] and not m.hit[k] and m.t >= at then
                m.hit[k] = true
                hazard(b, { kind = "slam", x = m.sh[k].x, y = m.sh[k].y, r = C.r * b.k, life = 0.13, move = "clubs" })
                b.clubs = b.clubs or {}
                local ci = (not P["club" .. k].dead) and k or (3 - k)
                b.clubs[ci] = { x = m.sh[k].x, y = m.sh[k].y, retracting = true, x0 = b.cx, y0 = b.cy }
                ctx.emit("bossslam", m.sh[k].x, m.sh[k].y)
            end
        end
        if m.t >= m.tell + C.gap + C.after then
            b.clubs = nil
            return true
        end
    elseif m.kind == "sweep" or m.kind == "darkarms" then
        local S = T.sweep
        if m.stage == "tell" then
            b.code = { dir = m.dir, k = m.t / m.tell }              -- its skin's pattern runs the way it comes
            if m.t >= m.tell then
                b.code = nil
                m.stage, m.t = "go", 0
                local x0 = (m.dir > 0) and -S.w or w.w + S.w
                m.z = hazard(b, { kind = "sweep", x = x0, w = S.w * b.k, vx = m.dir * S.speed * b.k, life = 99,
                    move = (m.kind == "darkarms") and "arms" or "sweep", dark = m.kind == "darkarms" })
            end
        elseif m.stage == "go" then
            m.z.x = m.z.x + m.z.vx * dt
            if m.z.x < -S.w * 2 or m.z.x > w.w + S.w * 2 then
                m.z.life = 0
                return true
            end
        end
    elseif m.kind == "lunge" then
        local L = T.lunge
        if m.stage == "tell" then
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            local dx, dy = m.tx - b.cx, m.ty - b.cy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            m.dx, m.dy = dx / d, dy / d
            b.lane = { x0 = b.cx, y0 = b.cy, x1 = b.cx + m.dx * w.w, y1 = b.cy + m.dy * w.w, w = L.lane, locked = frozen, lights = true }
            if m.t >= m.tell then m.stage, m.t = "go", 0; b.lane = nil; ctx.emit("bosscharge", b.cx, b.cy) end
        elseif m.stage == "go" then
            b.cx, b.cy = b.cx + m.dx * L.speed * b.k * dt, b.cy + m.dy * L.speed * b.k * dt
            local out = b.cx < w.w * 0.08 or b.cx > w.w * 0.92 or b.cy < w.top + 50 or b.cy > (w.zoneBottom or w.bottom) - 50
            if out or m.t > 1.2 then
                b.cx = math.max(w.w * 0.08, math.min(w.w * 0.92, b.cx))
                b.cy = math.max(w.top + 50, math.min((w.zoneBottom or w.bottom) - 50, b.cy))
                ctx.emit("bossslam", b.cx, b.cy)
                m.stage, m.t = "still", 0
                b.open = math.max(b.open, L.open)                    -- it hangs still, eye open
            end
        elseif m.stage == "still" then
            if m.t >= L.open then
                b.orbit = math.atan2((b.cy - (w.top + w.bottom) / 2) / (w.bottom - w.top),
                    (b.cx - w.w / 2) / w.w)
                return true
            end
        end
    elseif m.kind == "flare" then
        local F = T.flare
        b.flareTell = (m.stage == "tell") and m.t / m.tell or nil
        if m.stage == "tell" and m.t >= m.tell then
            m.stage, m.t = "go", 0
            ring(b, ctx, b.cx, b.cy, F.ring, F.speed, b.t)
            b.flare = F.lit
            ctx.emit("bossslam", b.cx, b.cy)
        elseif m.stage == "go" and m.t >= 0.3 then
            b.flareTell = nil
            return true
        end
    end
    return false
end

local function updateHazards(b, dt)
    for i = #b.hazards, 1, -1 do
        local z = b.hazards[i]
        z.t = z.t + dt
        if z.t >= z.life then table.remove(b.hazards, i) end
    end
    for i = 1, 2 do
        local a = b.arms[i]
        if a and a.life then
            a.life = a.life - dt
            if a.life <= 0 then b.arms[i] = nil end
        end
    end
end

-- The acts -----------------------------------------------------------------------------

local function eyeLeft(b) local e = b.parts.eye; return e.hp / e.max end

local function beginTrans(b, kind, ctx)
    if b.move then endMove(b, b.move) end
    b.hazards, b.arms, b.clubs, b.lane, b.marker, b.gaze, b.code = {}, {}, nil, nil, nil, nil, nil
    b.trans = { kind = kind, t = 0, x0 = b.cx, y0 = b.cy }
    ctx.emit("bossphase", b.cx, b.cy, { phase = b.act + 1, act = kind })
end

local function endTrans(b, ctx)
    local kind = b.trans.kind
    b.trans = nil
    b.act = b.act + 1
    b.phase = b.act
    Kit.resetStrings(b)
    b.restT = 0.8
    if kind == "abyss" then b.arena = nil end
end

-- Begin the Embrace: the eye in the middle, the ring far out, three bites.
local function beginEmbrace(b, ctx)
    if b.move then endMove(b, b.move) end
    b.hazards = {}
    local E = Dread.T.embrace
    b.embrace = { t = 0 }
    b.embraceRing = hazard(b, { kind = "ring", x = b.cx, y = b.cy, r = E.from * b.k, thick = E.thick * b.k, gaps = E.gaps,
        gap = E.gap, gapA = b.t, life = 1e9 })
    Kit.channelStart(b)
    ctx.emit("bossphase", b.cx, b.cy, { phase = 4, act = "embrace" })
end

function Dread.update(b, dt, ctx)
    local T = Dread.T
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
    b.sway = b.sway + dt
    updateHazards(b, dt)
    if b.flare then b.flare = math.max(0, b.flare - dt); if b.flare <= 0 then b.flare = nil end end
    local w = W(b)
    -- The prelude: the eye opens in the dark.
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        b.eyeOpen = math.min(1, math.max(0, 1 - (b.entering - 0.6) / (T.prelude - 1.4)))
        b.dark = T.dark.prelude
        return
    end
    b.eyeOpen = 1
    b.open = math.max(0, b.open - dt)
    -- The finale: the eye bursts in light; then the game beats it.
    if b.finale then
        b.finale.t = b.finale.t + dt
        b.dark = math.max(0, T.dark.embrace * (1 - b.finale.t / T.finale))
        b.hazards = {}
        if b.finale.t >= 0.35 and not b.finale.done then
            b.finale.done = true
            b.open = 1
            if ctx.finish then ctx.finish() end
        end
        return
    end
    -- A transition between acts.
    if b.trans then
        local tr = b.trans
        tr.t = tr.t + dt
        local dur = (tr.kind == "rise") and T.rise or T.abyss
        local u = math.min(1, tr.t / dur)
        local e = u * u * (3 - 2 * u)
        if tr.kind == "rise" then
            -- It hauls into view (the eye drops to the upper middle) and its
            -- two arms grip the walls, the arena narrowing as they close.
            b.cx = tr.x0 + (w.w / 2 - tr.x0) * e
            b.cy = tr.y0 + (w.top + 190 * b.k - tr.y0) * e
            b.dark = T.dark[1] + (T.dark.rise - T.dark[1]) * e
            local inset = T.walls.inset * w.w * e
            b.arena = { left = (not b.parts.arm1.dead) and inset or 0, right = (not b.parts.arm2.dead) and (w.w - inset) or w.w }
        else
            -- It lets go, jets back up into the dark and inks the water.
            b.arena = nil
            b.cy = tr.y0 + (w.top + 60 * b.k - tr.y0) * e
            b.dark = T.dark[2] + (T.dark.abyss - T.dark[2]) * e
            b.pull = (u < 0.4) and { x = b.cx, y = w.bottom + 400, speed = 180 * b.k } or nil
        end
        if tr.t >= dur then b.pull = nil; endTrans(b, ctx) end
        return
    end
    -- The acts' thresholds (the eye's health).
    local left = eyeLeft(b)
    if b.act == 1 and left <= T.acts[1] then return beginTrans(b, "rise", ctx) end
    if b.act == 2 and left <= T.acts[2] then return beginTrans(b, "abyss", ctx) end
    if b.act == 3 and left <= T.acts[3] and not b.embrace then return beginEmbrace(b, ctx) end
    -- The Embrace: the ring closes; three bites end it (Dread.onBite).
    if b.embrace then
        local E = T.embrace
        local z = b.embraceRing
        b.dark = T.dark.embrace
        b.cx = b.cx + (w.w / 2 - b.cx) * math.min(1, dt * 2)
        b.cy = b.cy + ((w.top + w.bottom) / 2 - b.cy) * math.min(1, dt * 2)
        z.x, z.y = b.cx, b.cy
        b.embrace.t = b.embrace.t + dt
        local u = math.min(1, b.embrace.t / E.time)
        z.r = (E.from + (E.to - E.from) * u) * b.k
        z.gapA = z.gapA + E.spin * dt
        if u >= 1 then
            -- Closed on it: a heavy hit, the eye heals a little, again.
            hazard(b, { kind = "slam", x = b.cx, y = b.cy, r = (E.to + E.thick * 2) * b.k * 4, life = 0.15, move = "embrace" })
            local e = b.parts.eye
            e.hp = math.min(e.max * T.acts[3], e.hp + e.max * E.setback)
            b.embrace.t = 0
            z.r = E.from * b.k
            Kit.channelStart(b)
            ctx.emit("bossslam", b.cx, b.cy)
        end
        return
    end
    -- The gripping arms fire sucker rings (act 2).
    if b.arena then
        b.suckerT = (b.suckerT or T.walls.every) - dt
        if b.suckerT <= 0 then
            b.suckerT = T.walls.every * Kit.tempo(b)
            for i = 1, 2 do
                local x = wallX(b, i)
                if x and not b.parts["arm" .. i].dead then
                    ring(b, ctx, x, w.top + (w.bottom - w.top) * (0.5 + 0.2 * math.sin(b.t * 1.7 + i * 2)), T.walls.ring, T.walls.speed, b.t)
                end
            end
        end
        -- A severed gripping arm lets its side of the water go.
        if b.parts.arm1.dead then b.arena.left = 0 end
        if b.parts.arm2.dead then b.arena.right = w.w end
    end
    b.dark = T.dark[b.act] or 1
    if b.flare then b.dark = 0.3 end
    -- Its place, between moves.
    local m = b.move
    if Kit.stunned(b) then
        b.cy = math.min(b.cy + 15 * b.k * dt, w.bottom - 140 * b.k)
    elseif not (m and (m.kind == "lunge" and m.stage ~= "tell")) then
        if b.act == 1 then
            -- watching from the top, drifting over the creature
            local tx = math.max(w.w * 0.25, math.min(w.w * 0.75, ctx.px))
            b.cx = b.cx + (tx - b.cx) * math.min(1, dt * 0.6)
            b.cy = b.cy + (w.top + 120 * b.k + math.sin(b.sway * 0.7) * 14 * b.k - b.cy) * math.min(1, dt)
        elseif b.act == 2 then
            local L, Rr = (b.arena and b.arena.left or 0) + 160 * b.k, (b.arena and b.arena.right or w.w) - 160 * b.k
            local tx = math.max(L, math.min(Rr, ctx.px))
            b.cx = b.cx + (tx - b.cx) * math.min(1, dt * 0.9)
            b.cy = b.cy + (w.top + 190 * b.k + math.sin(b.sway * 0.9) * 10 * b.k - b.cy) * math.min(1, dt)
        else
            -- circling at the edges of the dark
            local C = T.circle
            b.orbit = (b.orbit or -math.pi / 2) + C.speed * dt
            local tx = w.w / 2 + math.cos(b.orbit) * w.w * C.rx
            local ty = (w.top + w.bottom) / 2 + math.sin(b.orbit) * (w.bottom - w.top) * C.ry
            b.cx = b.cx + (tx - b.cx) * math.min(1, dt * 1.5)
            b.cy = b.cy + (ty - b.cy) * math.min(1, dt * 1.5)
        end
    end
    -- The moves.
    if b.move then
        if updateMove(b, b.move, dt, ctx) then endMove(b, b.move) end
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
                if mv then b.move = mv else Kit.moveDone(b, T.strings) end
            end
        end
    end
end

return Dread
