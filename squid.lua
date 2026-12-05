-- Reef Reaper -- the giant squid, the third depth's boss (the boss rework,
-- 2026-11-30: "a giant squid, and I'll let you get creative with the attack
-- patterns"; research/boss-rework.md section 6, local). Pure Lua: no LOVE
-- calls. A rigged boss (boss.lua dispatches to def.rig).
--
-- It hangs head-down at the top of the water, its mantle up, eight arms
-- (four parts, a pair each) and two long feeding tentacles below it. Its
-- tells run on a clock: the mantle flashes red, faster and faster, and the
-- move fires on the last flash (the dash's cue). Parts:
--   * the eye (the core): always hit, its armor soaking first (bosskit.lua);
--   * the mantle: armour that soaks shots;
--   * two feeding tentacles (the spear), four arm pairs (the sweep, the
--     ball), the funnel (the jet, the ink) and two fins.
-- Breaks take moves away: no funnel, no jet or ink; a lost tentacle leaves
-- the other to spear twice; a lost arm leaves a gap in the sweep.
-- What the bosses share (bosskit.lua; the owner's picks, 2026-12-01: "keeps
-- us moving and dodging, rewarding skill"): its moves come in strings
-- (T.strings), each ending in a recovery, open; between moves it closes to
-- the next move's range (T.range), hanging above the creature; the ink is
-- its channel (it pumps out its decoys: three dash bites break it); from
-- phase 2, marks, ink lanes and Lanternfish. From the arena bosses' study
-- (the owner's picks, 2026-12-01):
--   volley    what it fires is picked by where the creature is: beside it,
--             two half-rings toward that side; below it, a lane either side
--             of the creature and a spread down between them; else an aimed
--             spread of five, then four in the gaps
--   inklanes  ink squirted across the water: three level lanes, the
--             creature's and one either side, landing in turn
--   beams     its phase-3 finisher: two lanes crossing through it, live
--             for seconds, turning; dash through them

local Rig = require("rig")
local Kit = require("bosskit")

local Squid = {}

local R = math.rad

Squid.T = {
    mantle = { w = 48, h = 80, pivot = { 24, 60 } },    -- the pivot: the head, under the mantle
    eye = { -10, -6, 20, 14 }, mantleBox = { -22, -60, 44, 54 }, funnel = { -6, 8, 12, 10 },
    fins = { { -26, -62, 14, 12 }, { 12, -62, 14, 12 } },
    arms = { n = 10, seg = 9, r = 5, at = { { -14, 10 }, { 14, 10 }, { -8, 14 }, { 8, 14 } } },
    tentacles = { n = 16, seg = 10, r = 3.5, club = 7, at = { { -4, 16 }, { 4, 16 } } },
    hp = { eye = 500, mantle = 700, tentacle = 150, arm = 60, funnel = 100, fin = 30 },
    clock = { from = 2, to = 4 },                    -- flashes a second, rising through a tell
    tell = Kit.T.tell,                                -- (the bosses' own: bosskit.lua)
    -- (2026-12-01: sharp strikes after their wind-ups, to dash through or
    -- parry; the jet, its lunge, coiled: drawn back and still before it.)
    spear = { lane = 60, strike = 0.12, clamp = 0.4, retract = 0.8, reach = 1000 },
    sweep = { thick = 70, speed = 1100, gap = 0.45, gapPx = 150 },
    -- (turn: s it holds after the jet; a string's end leaves it stunned,
    -- open: the recovery)
    jet = { tell = 0.9, lane = 240, speed = 1500, ring = 12, turn = 0.2, coil = 0.45, back = 60 },
    ball = { tell = 1.0, r = 260, close = 0.8, pull = 140, snap = 120, open = 2.0 },
    rain = { bands = 4, n = 6, speed = 0.55, turn = 0.6 },
    -- The ink, its channel: it pumps out a decoy every pumpEvery s through
    -- pump s (three dash bites break it); left alone it jets elsewhere and
    -- enrages.
    ink = { n = 3, life = 4, every = 1.2, push = 160, r = 46, speed = 0.7, pump = 2.4, pumpEvery = 0.8 },
    frenzy = { sweeps = 4, gap = 0.55, window = 2.5 },
    -- The volley: shots in a half-ring; the lanes' offset (px) either side
    -- of the creature below it, and the spread down between them; the aimed
    -- spreads (rad apart) and s between them.
    volley = { ring = 7, lane = 130, warn = 0.8, live = 0.4, down = 3, spread = 0.16, second = 0.35, speed = 0.8 },
    -- The ink lanes: three level lanes spacing px apart, landing stagger s
    -- apart after warn s.
    inklanes = { n = 3, spacing = 170, warn = 0.9, stagger = 0.3, live = 0.5, w = 60 },
    -- The beams: two lanes crossing through it; warned, then live live s,
    -- turning spin rad/s.
    beams = { tell = 1.2, warn = 1.0, live = 4.0, spin = 0.6, w = 44 },
    -- The strings, by phase (bosskit.lua): each string's moves back to back,
    -- then a recovery, open.
    -- (when: wanted only when the creature is so, bosskit.lua Kit.pick.)
    strings = {
        { { "volley", "spear", "jet" }, { "sweep", "spear" }, { "inklanes", "spear", when = "far" }, { "rain", "volley" },
          { "ink" } },
        { { "jet", "volley", "spear" }, { "ball", "spear", when = "near" }, { "inklanes", "sweep", "jet" }, { "ink" },
          { "spear", "rain", "volley" } },
        { { "frenzy" }, { "jet", "volley", "jet" }, { "ball", "spear", "spear", when = "near" }, { "ink" },
          { "inklanes", "spear", "beams" }, { "sweep", "volley", "beams" } },
    },
    -- Each move's range: px from its head to the creature (it closes to the
    -- middle, above it, before the move starts).
    range = { spear = { 150, 650 }, jet = { 250, 900 }, ball = { 100, 450 }, volley = { 150, 700 },
              inklanes = { 0, 9999 }, beams = { 0, 9999 }, default = { 220, 420 } },
    -- How it swims (the owner, 2026-12-01: "they need to go in and out
    -- symmetrically to mimic how a real squid moves ... the squid's whole
    -- body should kind of dynamically swim like that in a somewhat realistic
    -- way ... It should swim to orient itself for the attacks"). Its body
    -- turns (b.rot, rad; 0 hangs head down, arms below): toward the creature
    -- through an aimed move, its arms pointing at it (aimMax at most);
    -- else tilted against its travel, mantle first, its arms trailing
    -- (tilt rad per px/s, tiltMax at most); turn: how fast it eases there.
    -- Its mantle pulses like a jet's: a quick squeeze (the first squeeze of
    -- the cycle), a slow refill, rest cycles a second idle, fast moving
    -- (at speedFull px/s); its arms close together as it squeezes and flare
    -- apart as it refills, mirrored pairs alike (close..flare: their splay).
    swim = { turn = 3.0, aimMax = 1.0, tilt = 0.0035, tiltMax = 0.7,
             rest = 0.45, fast = 1.3, speedFull = 300, squeeze = 0.3, close = 0.35, flare = 1.6 },
    -- (the moves it aims its arms for)
    aims = { spear = true, volley = true, ball = true, jet = true },
    -- Where it hangs: high: the lowest it comes, as a share of the water.
    hunt = { high = 0.45 },
    parry = { mul = 5, open = 1.5 },
    dodgeOpen = 1.0,
    phases = { 0.66, 0.33 },
    -- The limbs' flow at rest: a wave's speed (rad/s) and its step joint to
    -- joint, each joint's bend (rad, at the tip; less toward the root), the
    -- springs (stiffness, damping), and the lean against its swimming
    -- (rad a px/s, at most leanMax).
    flow = { speed = 2.0, wave = 0.55, tentacle = 0.12, arm = 0.14, k = 0.16, damp = 0.92, lean = 0.0012, leanMax = 0.6 },
}
-- Boss length by health only (the owner, 2026-12-05: a run of about 20
-- minutes, bosses about 100 / 140 / 180 s for a median build; no act gates).
-- Set from the lab's boss step (lab/bossfight.lua, the ladder's builds with
-- their levels' stat buffs, dashing every 1.2 s, two seeds): the median of
-- the six creatures lands near 180 s (it was 30 s at x1).
-- Every part scales alike, so the armour (a share of the core), its regrowth
-- and the openings keep their proportions; Threat's and endless's multipliers apply on top.
Squid.HP_SCALE = 6.6
Squid.SUMMON = "lanternfish"                          -- its summons, from phase 2 (bosskit.lua)
Squid.LANE_LOOK = "ink"                               -- (its painted lanes: ink)
function Squid.summonAt(b) return Squid.at(b, 0, 20) end

-- Building -------------------------------------------------------------------------

function Squid.new(kind, def, world)
    local T = Squid.T
    local k = world.scale or 1
    local S = 3 * k
    local b = { kind = kind, def = def, rig = Squid, k = k, S = S, t = 0, sway = 0, world = world,
        cx = world.w / 2, targetY = world.top + T.mantle.pivot[2] * S + 20 * k,
        entering = 2.0, parts = {}, list = {}, hazards = {}, open = 0, phase = 1, moveIdx = 0,
        seen = {}, move = nil, restT = 1.2, flash = 0 }
    b.cy = world.top - T.mantle.h * S
    b.homeY = b.targetY
    local function part(id, hp, extra)
        local p = { id = id, hp = hp * Squid.HP_SCALE, max = hp * Squid.HP_SCALE, dead = false, tell = false, tellT = 0 }
        for key, v in pairs(extra or {}) do p[key] = v end
        b.parts[id] = p
        b.list[#b.list + 1] = p
        return p
    end
    part("eye", T.hp.eye, { core = true })
    b.parts.core = b.parts.eye
    part("mantle", T.hp.mantle, { mantle = true })
    for i = 1, 2 do
        local p = part("tentacle" .. i, T.hp.tentacle, { tentacle = i })
        local x, y = Squid.at(b, T.tentacles.at[i][1], T.tentacles.at[i][2])
        p.chain = Rig.chain(T.tentacles.n, T.tentacles.seg * S, x, y, math.pi / 2)
    end
    for i = 1, 4 do
        local p = part("arm" .. i, T.hp.arm, { arm = i })
        local x, y = Squid.at(b, T.arms.at[i][1], T.arms.at[i][2])
        p.chain = Rig.chain(T.arms.n, T.arms.seg * S, x, y, math.pi / 2)
    end
    part("funnel", T.hp.funnel, { funnel = true })
    part("fin1", T.hp.fin, { fin = 1 })
    part("fin2", T.hp.fin, { fin = 2 })
    return b
end

-- A point (art px from the pivot) in the water, turned with the body.
function Squid.at(b, ax, ay)
    local r = b.rot or 0
    local x, y = ax * b.S, ay * b.S
    if r == 0 then return b.cx + x, b.cy + y end
    local c, s = math.cos(r), math.sin(r)
    return b.cx + x * c - y * s, b.cy + x * s + y * c
end

-- A box (art px) about its turned centre, its size kept.
local function rectAt(b, r)
    local w, h = r[3] * b.S, r[4] * b.S
    local x, y = Squid.at(b, r[1] + r[3] / 2, r[2] + r[4] / 2)
    return x - w / 2, y - h / 2, w, h
end
local function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

-- Geometry for boss.lua ----------------------------------------------------------------

function Squid.box(b, part)
    local T = Squid.T
    if part.core then return rectAt(b, T.eye) end
    if part.mantle then return rectAt(b, T.mantleBox) end
    if part.funnel then return rectAt(b, T.funnel) end
    if part.fin then return rectAt(b, T.fins[part.fin]) end
    local c = part.chain
    local i = math.max(1, math.floor(c.n * 0.6))
    local r = 14 * b.k
    return c.x[i] - r, c.y[i] - r, 2 * r, 2 * r
end

local function chainRadius(b, part)
    local T = Squid.T
    return ((part.tentacle and T.tentacles.r) or T.arms.r) * b.S + 3
end

-- The part a box touches: limbs in front, then the eye, the funnel, the
-- fins, the mantle.
function Squid.hitTest(b, x, y, w, h)
    for _, p in ipairs(b.list) do
        if not p.dead and p.chain and Rig.hits(p.chain, x, y, w, h, chainRadius(b, p)) then return p end
    end
    local T, P = Squid.T, b.parts
    if not P.eye.dead and overlap(x, y, w, h, rectAt(b, T.eye)) then return P.eye end
    if not P.funnel.dead and overlap(x, y, w, h, rectAt(b, T.funnel)) then return P.funnel end
    for i = 1, 2 do
        local f = P["fin" .. i]
        if not f.dead and overlap(x, y, w, h, rectAt(b, T.fins[i])) then return f end
    end
    if not P.mantle.dead and overlap(x, y, w, h, rectAt(b, T.mantleBox)) then return P.mantle end
    if overlap(x, y, w, h, rectAt(b, T.mantleBox)) then return P.eye end   -- (a broken mantle: the body still soaks)
    return nil
end

Squid.HAZARD_MOVE = { bar = "sweep", club = "spear", ring = "jet", snap = "ball", ink = "ink" }
-- The strikes a dash through earns a close dodge (boss.lua closeDodge).
Squid.DODGEABLE = { spear = true, sweep = true, jet = true, ball = true }
function Squid.hurts(b, x, y, w, h)
    if b.entering > 0 then return false end
    local T = Squid.T
    local m = b.move
    if overlap(x, y, w, h, rectAt(b, T.mantleBox)) or overlap(x, y, w, h, rectAt(b, T.eye)) then
        return true, (m and m.kind == "jet" and m.stage == "go") and "jet" or "touch"
    end
    -- An arm or tentacle in a strike kills along its length; at rest they
    -- only sway (they block shots).
    for _, p in ipairs(b.list) do
        if not p.dead and p.chain and p.armed and Rig.hits(p.chain, x, y, w, h, chainRadius(b, p)) then
            return true, p.tentacle and "spear" or "ball"
        end
    end
    local cx, cy = x + w / 2, y + h / 2
    local half = math.max(w, h) / 2
    for _, z in ipairs(b.hazards) do
        if z.t < 0 then
            -- (still a warning: not landed yet)
        elseif z.kind == "bar" then
            if cy + half > z.y - z.thick / 2 and cy - half < z.y + z.thick / 2 and math.abs(cx - z.x) <= z.len / 2 + half then
                return true, Squid.HAZARD_MOVE.bar
            end
        elseif z.kind == "club" or z.kind == "snap" then
            if (cx - z.x) ^ 2 + (cy - z.y) ^ 2 <= (z.r + half) ^ 2 then return true, Squid.HAZARD_MOVE[z.kind] end
        end
    end
    return false
end

-- Always hit once arrived: the eye's armor soaks instead (bosskit.lua).
function Squid.shielded(b, part)
    return b.entering > 0
end

function Squid.damageMul(b, part)
    if part.tentacle and b.move and b.move.kind == "spear" and b.move.p == part and b.move.stage ~= "tell" then return 2 end
    return 1
end

-- Moves ------------------------------------------------------------------------------

local function alive(b, prefix, n)
    local out = {}
    for i = 1, n do local p = b.parts[prefix .. i]; if not p.dead then out[#out + 1] = p end end
    return out
end

-- A move's tell (bosskit.lua), never under the move's own least; a lost fin
-- quickens it a little.
local function tellFor(b, kind, least)
    local t = math.max(Kit.tell(b, kind), (least or 0) * Kit.tempo(b))
    if b.parts.fin1.dead or b.parts.fin2.dead then t = t - 0.1 end
    return math.max(Kit.T.tell.floor, t)
end

local function shoot(b, ctx, x, y, ang, speed, pat)
    pat = pat or {}
    pat.tint = b.kind
    ctx.fire(x, y, ang, speed, pat)
end

local function startMove(b, kind, ctx)
    local P = b.parts
    local m = { kind = kind, t = 0, stage = "tell" }
    if kind == "spear" then
        local list = alive(b, "tentacle", 2)
        if #list == 0 then return nil end
        m.p = list[(b.spears or 0) % #list + 1]
        b.spears = (b.spears or 0) + 1
        m.twice = (#list == 1)                            -- (one left: it spears twice)
        m.tell = tellFor(b, kind)
    elseif kind == "sweep" then
        local arms = alive(b, "arm", 4)
        if #arms == 0 then return nil end
        m.tell = tellFor(b, kind)
        m.bars = {}
        local W = b.world
        local slots = { 0.28, 0.5, 0.72, 0.9 }
        for i = 1, 4 do
            if not P["arm" .. i].dead and (b.phase >= 2 or i <= 2) then
                m.bars[#m.bars + 1] = { y = W.top + (W.bottom - W.top) * slots[i], from = (i % 2 == 1) and -1 or 1 }
            end
        end
        if #m.bars == 0 then return nil end
    elseif kind == "jet" then
        if P.funnel.dead then return nil end
        m.tell = tellFor(b, kind, Squid.T.jet.tell)
    elseif kind == "ball" then
        if #alive(b, "arm", 4) == 0 then return nil end
        m.tell = tellFor(b, kind, Squid.T.ball.tell)
    elseif kind == "rain" then
        m.tell = tellFor(b, kind)
    elseif kind == "ink" then
        if P.funnel.dead then return nil end
        m.tell = tellFor(b, kind, 0.8)
        Kit.channelStart(b)
    elseif kind == "frenzy" then
        if #alive(b, "arm", 4) == 0 then return nil end
        m.tell = 1.5
        m.done = 0
    elseif kind == "volley" then
        m.tell = tellFor(b, kind)
    elseif kind == "inklanes" then
        if P.funnel.dead then return nil end
        m.tell = tellFor(b, kind)
    elseif kind == "beams" then
        m.tell = tellFor(b, kind, Squid.T.beams.tell)
    end
    b.seen[kind] = true
    ctx.move = kind
    ctx.emit("bosstell", b.cx, b.cy, { part = "mantle", move = kind, rig = "squid" })   -- (its tell's sound: main.lua)
    return m
end

local function endMove(b, m)
    b.move = nil
    b.lane, b.marker, b.pull, b.blanch = nil, nil, nil, nil
    b.channel, b.lastMove = nil, m.kind
    for _, p in ipairs(b.list) do p.armed = false end
    Kit.moveDone(b, Squid.T.strings)                  -- (the next in its string, or a recovery)
end

-- The flash clock: through a tell the mantle flashes ever faster; the last
-- flash lands on the tell's end (b.flash 1 at each flash, fading).
local function clock(b, m, dt, ctx)
    local C = Squid.T.clock
    local u = math.min(1, m.t / math.max(m.tell, 1e-6))
    local rate = C.from + (C.to - C.from) * u
    m.phaseAcc = (m.phaseAcc or 0) + rate * dt
    if m.phaseAcc >= 1 then
        m.phaseAcc = m.phaseAcc - 1; b.flash = 1
        if ctx then ctx.emit("squidtick", b.cx, b.cy) end            -- (its clock's tick: main.lua)
    end
    if m.t >= m.tell - dt and not m.lastFlash then
        m.lastFlash = true; b.flash = 1
        if ctx then ctx.emit("squidtick", b.cx, b.cy, { last = true }) end
    end
end

local function bar(b, y, from)
    local W = b.world
    local S = Squid.T.sweep
    local len = W.w * 0.55
    local x = (from < 0) and -len / 2 or W.w + len / 2
    b.hazards[#b.hazards + 1] = { kind = "bar", x = x, y = y, len = len, thick = S.thick * b.k,
        vx = -from * S.speed * b.k, t = 0, life = (W.w + len) / (S.speed * b.k) + 0.2 }
end

local function updateMove(b, m, dt, ctx)
    local T, P = Squid.T, b.parts
    m.t = m.t + dt
    local frozen = m.stage == "tell" and m.t >= (m.tell or 0) - T.tell.freeze
    if m.stage == "tell" and m.kind ~= "frenzy" then clock(b, m, dt, ctx) end
    if m.kind == "spear" then
        local Sp = T.spear
        local c = m.p.chain
        if m.stage == "tell" then
            m.p.tell = true
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            local sx, sy = c.x[1], c.y[1]
            local dx, dy = m.tx - sx, m.ty - sy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            b.lane = { x0 = sx, y0 = sy, x1 = sx + dx / d * Sp.reach * b.k, y1 = sy + dy / d * Sp.reach * b.k,
                w = Sp.lane * b.k, locked = frozen }
            m.ux, m.uy = dx / d, dy / d
            if m.t >= m.tell then
                m.p.tell = false
                m.stage, m.t = "strike", 0
                b.lane = nil
                m.p.armed = true
                m.reach = math.min(d + 60 * b.k, Sp.reach * b.k)
            end
        elseif m.stage == "strike" or m.stage == "clamp" or m.stage == "retract" then
            local u
            if m.stage == "strike" then u = math.min(1, m.t / Sp.strike)
            elseif m.stage == "clamp" then u = 1
            else u = 1 - math.min(1, m.t / Sp.retract) end
            local L = m.reach * u
            local sx, sy = c.x[1], c.y[1]
            for i = 2, c.n do
                local f = (i - 1) / (c.n - 1)
                local wob = math.sin(f * math.pi) * 10 * b.k * (1 - u)
                c.x[i] = sx + m.ux * L * f - m.uy * wob
                c.y[i] = sy + m.uy * L * f + m.ux * wob
            end
            m.p.posed = true
            if m.stage == "strike" and m.t >= Sp.strike then
                m.stage, m.t = "clamp", 0
                ctx.emit("bossslam", c.x[c.n], c.y[c.n])
            elseif m.stage == "clamp" and m.t >= Sp.clamp then
                m.stage, m.t = "retract", 0
                m.p.armed = false
            elseif m.stage == "retract" and m.t >= Sp.retract then
                m.p.posed = false
                if m.twice then
                    m.twice = false
                    m.stage, m.t, m.lastFlash, m.phaseAcc = "tell", 0, false, 0
                    m.tell = 1.0
                else
                    return true
                end
            end
        end
    elseif m.kind == "sweep" or (m.kind == "frenzy" and m.stage ~= "tell") then
        local Sw = T.sweep
        if m.kind == "frenzy" and m.stage == "window" then
            if m.t >= T.frenzy.window then return true end
            return false
        end
        if m.stage == "tell" then
            if m.t >= m.tell then m.stage, m.t, m.i = "bars", 0, 0 end
        elseif m.stage == "bars" then
            local due = math.floor(m.t / Sw.gap) + 1
            while (m.i or 0) < math.min(due, #m.bars) do
                m.i = m.i + 1
                bar(b, m.bars[m.i].y, m.bars[m.i].from)
                ctx.emit("bossslam", (m.bars[m.i].from < 0) and 0 or b.world.w, m.bars[m.i].y)
            end
            if m.i >= #m.bars and m.t >= #m.bars * Sw.gap + 0.4 then
                if m.kind == "frenzy" then
                    m.done = m.done + 1
                    if m.done >= T.frenzy.sweeps then
                        m.stage, m.t = "window", 0
                        b.open = T.frenzy.window
                    else
                        m.t, m.i = 0, 0
                        -- (between sweeps, a spear)
                        local list = alive(b, "tentacle", 2)
                        if #list > 0 then
                            local p = list[m.done % #list + 1]
                            local c = p.chain
                            b.hazards[#b.hazards + 1] = { kind = "club", x = ctx.px, y = ctx.py, r = 26 * b.k, t = -0.6, life = 0.3,
                                warnX = ctx.px, warnY = ctx.py }
                        end
                    end
                else
                    return true
                end
            end
        end
    elseif m.kind == "frenzy" then
        b.flash = (math.floor(m.t * 8) % 2 == 0) and 1 or b.flash
        if m.t >= m.tell then
            m.stage, m.t = "bars", 0
            m.i = 0
            local W = b.world
            m.bars = {}
            local ys = { 0.3, 0.55, 0.8, 0.42 }
            for i = 1, 4 do m.bars[i] = { y = W.top + (W.bottom - W.top) * ys[i], from = (i % 2 == 1) and -1 or 1 } end
        end
    elseif m.kind == "jet" then
        local J = T.jet
        if m.stage == "tell" then
            if not frozen then m.tx, m.ty = ctx.px, ctx.py end
            -- The coil: for the last of the tell, drawn back from the lane
            -- and still.
            b.coiled = m.t >= m.tell - J.coil
            if b.coiled then
                local ex, ey = m.tx - b.cx, m.ty - b.cy
                local ed = math.max(1, math.sqrt(ex * ex + ey * ey))
                m.backX = m.backX or (b.cx - ex / ed * J.back * b.k)
                m.backY = m.backY or (b.cy - ey / ed * J.back * b.k)
                b.cx = b.cx + (m.backX - b.cx) * math.min(1, dt * 8)
                b.cy = b.cy + (m.backY - b.cy) * math.min(1, dt * 8)
            end
            local dx, dy = m.tx - b.cx, m.ty - b.cy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            m.ux, m.uy = dx / d, dy / d
            b.lane = { x0 = b.cx, y0 = b.cy, x1 = b.cx + m.ux * 2000, y1 = b.cy + m.uy * 2000, w = J.lane * b.k, locked = frozen }
            if m.t >= m.tell then m.stage, m.t, b.coiled = "go", 0, false; ctx.emit("bosscharge", b.cx, b.cy) end
        elseif m.stage == "go" then
            b.cx, b.cy = b.cx + m.ux * J.speed * b.k * dt, b.cy + m.uy * J.speed * b.k * dt
            local W = b.world
            local margin = 60 * b.k
            if b.cx < margin or b.cx > W.w - margin or b.cy < W.top + margin or b.cy > W.bottom - margin or m.t > 1.4 then
                b.cx = math.max(margin, math.min(W.w - margin, b.cx))
                b.cy = math.max(W.top + margin, math.min(W.bottom - margin, b.cy))
                b.lane = nil
                for k = 0, J.ring - 1 do shoot(b, ctx, b.cx, b.cy, k / J.ring * 2 * math.pi, ctx.pelletSpeed) end
                ctx.emit("bossslam", b.cx, b.cy)
                m.stage, m.t = "turn", 0
            end
        elseif m.stage == "turn" then
            if m.t >= J.turn then return true end
        end
    elseif m.kind == "ball" then
        local Bl = T.ball
        local bx, by = Squid.at(b, 0, 26)
        if m.stage == "tell" then
            b.marker = { kind = "ball", x = bx, y = by, r = Bl.r * b.k, locked = frozen }
            if m.t >= m.tell then
                m.stage, m.t = "close", 0
                for i = 1, 4 do if not P["arm" .. i].dead then P["arm" .. i].armed = true end end
            end
        elseif m.stage == "close" then
            local u = math.min(1, m.t / Bl.close)
            b.marker = { kind = "ball", x = bx, y = by, r = Bl.r * b.k * (1 - 0.6 * u), locked = true }
            b.pull = { x = bx, y = by, speed = Bl.pull * b.k }
            if m.t >= Bl.close + 0.2 then
                b.pull, b.marker = nil, nil
                b.hazards[#b.hazards + 1] = { kind = "snap", x = bx, y = by, r = Bl.snap * b.k, t = 0, life = 0.15 }
                ctx.emit("bossslam", bx, by)
                for i = 1, 4 do P["arm" .. i].armed = false end
                m.stage, m.t = "drawn", 0
                b.open = Bl.open
            end
        elseif m.stage == "drawn" then
            if m.t >= Bl.open then return true end
        end
    elseif m.kind == "volley" then
        -- What it fires, picked at the tell's end by where the creature is.
        local V = T.volley
        if m.stage == "tell" then
            if m.t >= m.tell then
                local w = Kit.where(b, ctx)
                m.form = (w.side and "side") or (w.below and "below") or "aim"
                m.stage, m.t = "fire", 0
                local mx, my = Squid.at(b, 0, 20)
                local toward = math.atan2(ctx.py - my, ctx.px - mx)
                m.mx, m.my, m.aim = mx, my, toward
                if m.form == "side" then
                    -- two half-rings toward its side, the second in the first's gaps
                    for k = 0, V.ring - 1 do
                        local a = toward - math.pi / 2 + k * math.pi / (V.ring - 1)
                        shoot(b, ctx, mx, my, a, ctx.pelletSpeed * V.speed)
                    end
                elseif m.form == "below" then
                    -- a lane either side of the creature; down between them
                    for _, s in ipairs({ -1, 1 }) do
                        Kit.lane(b, ctx, ctx.px + s * V.lane * b.k, (b.world.top + b.world.bottom) / 2, math.pi / 2,
                            { warn = V.warn, live = V.live, look = "ink", what = "volley" })
                    end
                else
                    for k = 1, 5 do
                        shoot(b, ctx, mx, my, toward + (k - 3) * V.spread, ctx.pelletSpeed * V.speed)
                    end
                end
                ctx.move = "volley"
                ctx.emit("bossvolley", mx, my)
            end
        else
            if not m.second and m.t >= ((m.form == "below") and V.warn or V.second) then
                m.second = true
                if m.form == "side" then
                    for k = 0, V.ring - 2 do
                        local a = m.aim - math.pi / 2 + (k + 0.5) * math.pi / (V.ring - 1)
                        shoot(b, ctx, m.mx, m.my, a, ctx.pelletSpeed * V.speed)
                    end
                elseif m.form == "below" then
                    for k = 1, V.down do
                        shoot(b, ctx, m.mx, m.my, math.pi / 2 + (k - (V.down + 1) / 2) * V.spread * 0.4,
                            ctx.pelletSpeed * V.speed * 1.2)
                    end
                else
                    for k = 1, 4 do
                        shoot(b, ctx, m.mx, m.my, m.aim + (k - 2.5) * V.spread, ctx.pelletSpeed * V.speed)
                    end
                end
            end
            if m.second and m.t >= ((m.form == "below") and V.warn + V.live or V.second + 0.2) then return true end
        end
    elseif m.kind == "inklanes" then
        -- Ink squirted across: three level lanes, landing in turn.
        local I = T.inklanes
        if m.stage == "tell" then
            b.blanch = math.min(1, m.t / m.tell)
            if m.t >= m.tell then
                b.blanch = nil
                m.stage, m.t = "lay", 0
                local W = b.world
                local lo, hi = W.top + 60, W.bottom - 40
                local c = math.max(lo + I.spacing * b.k, math.min(hi - I.spacing * b.k, ctx.py))
                local order = (ctx.py < c) and { -1, 0, 1 } or { 1, 0, -1 }  -- (from the creature's nearer side)
                for k, s in ipairs(order) do
                    Kit.lane(b, ctx, W.w / 2, c + s * I.spacing * b.k, 0,
                        { warn = I.warn + (k - 1) * I.stagger, live = I.live, w = I.w, look = "ink", what = "ink" })
                end
                ctx.move = "inklanes"
                ctx.emit("ink", b.cx, b.cy)
            end
        elseif m.t >= I.warn + (I.n - 1) * I.stagger + I.live then
            return true
        end
    elseif m.kind == "beams" then
        -- Two lanes crossing through it, warned, then live and turning.
        local Bm = T.beams
        if m.stage == "tell" then
            b.blanch = math.min(1, m.t / m.tell)
            if m.t >= m.tell then
                b.blanch = nil
                m.stage, m.t = "beams", 0
                local a0 = math.atan2(ctx.py - b.cy, ctx.px - b.cx) + math.pi / 4   -- (the creature between them)
                local dir = (ctx.px < b.cx) and 1 or -1
                m.lanes = {}
                for k = 0, 1 do
                    m.lanes[#m.lanes + 1] = Kit.lane(b, ctx, b.cx, b.cy, a0 + k * math.pi / 2,
                        { warn = Bm.warn, live = Bm.live, spin = dir * Bm.spin, w = Bm.w, what = "beams" })
                end
                ctx.move = "beams"
                ctx.emit("bossbeams", b.cx, b.cy)
            end
        elseif m.t >= Bm.warn + Bm.live then
            return true
        end
    elseif m.kind == "rain" then
        local Ra = T.rain
        if m.stage == "tell" then
            b.bands = math.min(1, m.t / m.tell)
            if m.t >= m.tell then
                b.bands = nil
                local mx, my = Squid.at(b, 0, -30)
                local W = b.world
                for band = 1, Ra.bands do
                    for k = 1, Ra.n do
                        local x = mx + (k - (Ra.n + 1) / 2) * 28 * b.k
                        local y = my + band * 10 * b.k
                        local ang = math.pi / 2 + (k - (Ra.n + 1) / 2) * 0.12
                        shoot(b, ctx, x, y, ang, ctx.pelletSpeed * Ra.speed * (0.8 + band * 0.12),
                            { turn = ((band % 2 == 0) and 1 or -1) * Ra.turn })
                    end
                end
                return true
            end
        end
    elseif m.kind == "ink" then
        local I = T.ink
        local W = b.world
        if m.stage == "tell" then
            b.blanch = math.min(1, m.t / m.tell)
            if m.t >= m.tell then m.stage, m.t, m.dropped = "pump", 0, 0 end
        elseif m.stage == "pump" then
            -- It pumps out its decoys, one a pumpEvery s: three dash bites
            -- break it (onBite).
            b.blanch = 1
            while m.dropped < math.min(I.n, math.floor(m.t / I.pumpEvery) + 1) do
                m.dropped = m.dropped + 1
                local k = m.dropped
                local x = W.w * (0.2 + 0.3 * (k - 1))
                local y = W.top + (W.bottom - W.top) * (0.35 + 0.15 * ((k + 1) % 2))
                b.hazards[#b.hazards + 1] = { kind = "ink", x = x, y = y, r = I.r * b.k, t = 0, life = I.life, fire = I.every * (0.5 + k * 0.3) }
                ctx.emit("ink", x, y)
            end
            if m.t >= I.pump then
                -- not broken: it jets to another place, and enrages
                b.cx = (b.cx < W.w / 2) and W.w * 0.7 or W.w * 0.3
                b.homeX = b.cx
                Kit.channelDone(b, ctx)
                return true
            end
        elseif m.stage == "broken" then                     -- (three bites: bosskit.lua stuns it)
            return true
        end
    end
    return false
end

local function updateHazards(b, dt, ctx)
    local list = b.hazards
    for i = #list, 1, -1 do
        local z = list[i]
        z.t = z.t + dt
        if z.kind == "bar" then z.x = z.x + z.vx * dt end
        if z.kind == "ink" and ctx then
            z.fire = z.fire - dt
            if z.fire <= 0 then
                z.fire = Squid.T.ink.every
                shoot(b, ctx, z.x, z.y, math.atan2(ctx.py - z.y, ctx.px - z.x), ctx.pelletSpeed * Squid.T.ink.speed)
            end
        end
        if z.t >= z.life then table.remove(list, i) end
    end
end

local function phaseOf(b)
    local hp, max = 0, 0
    for _, p in ipairs(b.list) do hp, max = hp + p.hp, max + p.max end
    local f = max > 0 and hp / max or 0
    if f <= Squid.T.phases[2] then return 3 end
    if f <= Squid.T.phases[1] then return 2 end
    return 1
end

-- The limbs at rest: hanging from their sockets, flowing (no frozen
-- effects: always, even while it enters). (The owner, 2026-12-01: "a bit
-- more flowy, not quite as elastic as the jellyfish boss but more bend".)
-- A wave runs down each limb, bending it more toward its tip; the springs
-- are soft, so the tips lag; and the limbs lean back against the squid's own
-- swimming, trailing it. Their links keep their length: they bend, never
-- stretch.
-- Its swimming (T.swim): the body's turn and the mantle's pulse.
local function clampR(v, m) return math.max(-m, math.min(m, v)) end
local function swim(b, dt, ctx)
    local W = Squid.T.swim
    local vx = (b.cx - (b.swimX or b.cx)) / math.max(dt, 1e-6)
    local vy = (b.cy - (b.swimY or b.cy)) / math.max(dt, 1e-6)
    b.swimX, b.swimY = b.cx, b.cy
    local e = math.min(1, dt * 5)
    b.vx = (b.vx or 0) + (vx - (b.vx or 0)) * e
    b.vy = (b.vy or 0) + (vy - (b.vy or 0)) * e
    local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
    local m = b.move
    local target
    if m and Squid.T.aims[m.kind] and ctx and (b.entering or 0) <= 0 and not (m.kind == "jet" and m.stage ~= "tell") then
        -- an aimed move: its arms at the creature
        target = clampR(math.atan2(ctx.py - b.cy, ctx.px - b.cx) - math.pi / 2, W.aimMax)
    else
        -- mantle first, its arms trailing its travel
        target = clampR(b.vx * W.tilt, W.tiltMax)
    end
    b.rot = (b.rot or 0) + (target - (b.rot or 0)) * math.min(1, dt * W.turn)
    -- the mantle's pulse: quick squeeze, slow refill, faster as it swims
    local rate = W.rest + (W.fast - W.rest) * math.min(1, speed / W.speedFull)
    b.pulseT = ((b.pulseT or 0) + rate * dt) % 1
    local u, q = b.pulseT, W.squeeze
    b.squeeze = (u < q) and math.sin(u / q * math.pi / 2) or (1 - (u - q) / (1 - q))
end

local function driveLimbs(b, dt)
    local T, F, W = Squid.T, Squid.T.flow, Squid.T.swim
    local vx = (b.cx - (b.lastCX or b.cx)) / math.max(dt, 1e-6)
    b.lastCX = b.cx
    b.drift = (b.drift or 0) + (vx - (b.drift or 0)) * math.min(1, dt * 4)
    local lean = math.max(-F.leanMax, math.min(F.leanMax, -b.drift * F.lean))
    -- the arms close as the mantle squeezes and open as it refills, both
    -- sides alike (a mirrored pair bends as each other's mirror)
    local open = W.close + (W.flare - W.close) * (1 - (b.squeeze or 0))
    local rot = b.rot or 0
    for _, p in ipairs(b.list) do
        if p.chain and not p.dead and not p.posed then
            local at = p.tentacle and T.tentacles.at[p.tentacle] or T.arms.at[p.arm]
            local x, y = Squid.at(b, at[1], at[2])
            local side = (at[1] < 0) and -1 or 1
            local splay = at[1] / 40 * open
            local pair = p.arm and math.ceil(p.arm / 2) or 3
            local wave = math.sin(b.sway * 1.3 + pair * 1.7) * 0.08
            local n = p.chain.n
            local amp = p.tentacle and F.tentacle or F.arm
            local pose = p.flowPose or {}
            p.flowPose = pose
            for i = 1, n - 1 do
                pose[i] = side * math.sin(b.sway * F.speed - i * F.wave + pair * 1.3) * amp * (0.45 + 0.55 * i / (n - 1))
            end
            -- (each side splays out to its own side: down and left for the
            -- left limbs; they crossed under the body before, 2026-12-01)
            Rig.swing(p.chain, dt, x, y, math.pi / 2 + rot - splay - side * wave + lean, pose, F.k, F.damp)
        elseif p.chain and not p.dead and p.posed then
            local at = p.tentacle and T.tentacles.at[p.tentacle] or T.arms.at[p.arm]
            p.chain.x[1], p.chain.y[1] = Squid.at(b, at[1], at[2])
        end
    end
end

function Squid.update(b, dt, ctx)
    b.t = b.t + dt
    b.ctx = ctx                                       -- (onBite's channel bites emit through it)
    b.world = ctx.world or b.world
    b.sway = b.sway + dt
    b.flash = math.max(0, (b.flash or 0) - dt * 4)
    for _, p in ipairs(b.list) do
        if p.flash then
            p.flash = p.flash - dt
            if p.flash <= 0 then p.flash = nil end
        end
        p.tellT = p.tell and (p.tellT + dt) or 0
    end
    swim(b, dt, ctx)
    driveLimbs(b, dt)
    updateHazards(b, dt, b.entering <= 0 and ctx or nil)
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        local k = 1 - b.entering / 2.0
        local e = 1 - (1 - k) * (1 - k)
        local top = b.world.top - Squid.T.mantle.h * b.S
        b.cy = top + (b.targetY - top) * e
        return
    end
    b.open = math.max(0, b.open - dt)
    local phase = phaseOf(b)
    if phase ~= b.phase then
        b.phase = phase
        Kit.resetStrings(b)
        ctx.emit("bossphase", b.cx, b.cy, { phase = phase })
    end
    -- Its place: the chase (bosskit.lua), hanging above the creature,
    -- unless a jet holds it; stunned, it sinks a little; recovering, it
    -- hangs where it is.
    local T = Squid.T
    local m = b.move
    local holding = m and m.kind == "jet" and m.stage ~= "tell"
    b.lookX, b.lookY = ctx.px, ctx.py
    if Kit.stunned(b) then
        b.cy = math.min(b.cy + 20 * b.k * dt, b.world.bottom - 200 * b.k)
    elseif not holding and not b.coiled and not m and not Kit.recovering(b) then
        local r = T.range[Kit.peek(b, T.strings, ctx)] or T.range.default
        local dist = (r[1] + math.min(r[2], 600)) / 2
        local ux, uy = math.sin(b.sway * 0.3) * 0.5, -1
        local d = math.sqrt(ux * ux + uy * uy)
        local wx, wy = Kit.standOff(b, ctx, dist * b.k, ux / d, uy / d)
        local W = b.world
        wy = math.max(b.targetY, math.min(W.top + (W.bottom - W.top) * T.hunt.high, wy))
        Kit.approach(b, dt, ctx, wx, wy + math.sin(b.sway * 0.9) * 8 * b.k)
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


-- A dash bite on part (game.lua biteBoss): on the striking club (a spear's
-- strike or clamp) or an arm closing in the ball, a parry: five times the
-- bite, the strike broken off, the eye bared. Returns the bite's multiplier.
function Squid.onBite(b, part)
    local m, P = b.move, Squid.T.parry
    -- The ink's channel: three dash bites on it break it.
    if m and m.kind == "ink" and b.channel then
        if Kit.channelBite(b, b.ctx) then m.stage, m.t = "broken", 0 end
        return 1
    end
    if not (m and part.armed) then return 1 end
    if part.tentacle and m.kind == "spear" and m.p == part and (m.stage == "strike" or m.stage == "clamp") then
        part.armed = false
        m.stage, m.t, m.twice = "retract", 0, false
    elseif part.arm and m.kind == "ball" and m.stage == "close" then
        for i = 1, 4 do b.parts["arm" .. i].armed = false end
        b.pull, b.marker = nil, nil
        m.stage, m.t = "drawn", 0
    else
        return 1
    end
    b.open = math.max(b.open, P.open)
    b.parried = (b.parried or 0) + 1
    b.strPos = 1e9                                    -- (a parry ends its string: it recovers, open)
    return P.mul
end
return Squid
