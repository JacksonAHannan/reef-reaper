-- Reef Reaper -- the new attackers (the user, 2026-11-30: "We need to
-- drastically increase the variety of enemies as well as their attack
-- patterns and how the player dodges them"; designs in
-- research/encounter-redesign.md 3B). Pure Lua: no LOVE calls.
--
-- Each special attack is telegraphed (a wind-up, a flash in its last half
-- second, a mark where it lands) and each has an answer: step out, dash
-- through, or keep moving. Basic shots fire as they always have (the user:
-- "Basic projectiles should still fire as is. It is a bullet hell.").
--
--   Bombardier   lobs a spore sac at where the creature is; a ring marks
--                where it lands, and it bursts FUSE s after landing. Step
--                out. An adult's burst throws a ring of slow pellets; an
--                elder throws a second sac where the creature is heading.
--   Pulse Jelly  swells, then fires a slow ring of spokes. Its rings take
--                turns: one has a spoke on the creature, the next a gap.
--                An elder fires a second ring, offset, just after.
--   Torchfin     charges a beam, its aim line following the creature until
--                LOCK s before it fires; then the beam sweeps across where
--                the creature was. Dash through it. An elder sweeps back.
--   Shadowfin    swims up out of the water; its shadow grows on the
--                creature, following for TRACK s, then holds; then it
--                strikes up there and lies exposed. Move off the shadow.
--   Flank sweep  a flank column swims straight across at its own height,
--                leaving GAP rows home: be level with the gap, or dash.
--
-- swarm.lua calls Attackers.direct (which attacker goes next) and
-- Attackers.updateEnemy (their swimming states); hazards.lua calls
-- Attackers.update, settle and reset with the rest of the water's hazards.
-- game.lua's spec timers (waves.lua): lob, pulse, beam, ambush, sweep.

local Clarity = require("clarity")          -- the creature's hurt box
local Beat = require("beat")                -- (the structured waves' turns: one special on the stage at a time)

local Attackers = {}

Attackers.LOB = { FLIGHT = 1.0, FUSE = 0.35, R = 58, LIVE = 3, RING = 6, RING_SPEED = 0.55, LEAD = 140, ARC = 120 }
Attackers.PULSE = { WINDUP = 0.7, SPOKES = 8, ADULT_SPOKES = 10, SPEED = 0.5, SECOND = 0.45 }
Attackers.BEAM = { CHARGE = 1.0, LOCK = 0.3, SWEEP = math.rad(70), ADULT_SWEEP = math.rad(90), TIME = 1.1,
                   WIDTH = 16, LEN = 1600 }
Attackers.AMBUSH = { RISE = 420, TELL = 1.0, ELDER_TELL = 0.8, TRACK = 0.6, STRIKE = 0.3, EXPOSED = 1.0 }
Attackers.SWEEP = { WINDUP = 0.6, SPEED = 400, GAP = 2 }
-- The support fish (research/review-combat.md I7; the owner: Bellshell from
-- wave 6, Pilferer from 4, Brooder from 8):
--   Bellshell  every fish within RADIUS px of it takes TAKEN of the damage
--              while it lives (a ring shows the ward): kill the bell first.
--   Pilferer   when MIN_MEAT pieces lie in the water, one at a time swims in
--              at SPEED to the thickest meat, grabs up to LOOT pieces within
--              GRAB px and swims off at FLEE: kill it and the meat comes
--              back doubled (and its own); let it go and the meat is lost.
--   Brooder    every EVERY s each one swells SWELL s, then lays N fry, while
--              fewer than CAP fry swim.
Attackers.WARD = { RADIUS = 90, TAKEN = 0.5 }
Attackers.PILFER = { SPEED = 380, GRAB = 70, LOOT = 6, MIN_MEAT = 4, FLEE = 200 }
Attackers.BROOD = { EVERY = 4, SWELL = 0.6, N = 2, CAP = 12 }
-- The Cleaner Wrasse (2026-12-04, the content-depth plan's Phase 3): every
-- LOOK s one in its slot looks for the most wounded fish (under WOUND of
-- its health) within RANGE px that no other wrasse tends, swims to it at
-- SPEED and, within NEAR px, mends RATE of its health a second until it is
-- whole; then the next, or home.
Attackers.MEND = { RANGE = 340, SPEED = 300, NEAR = 34, RATE = 0.3, WOUND = 0.85, LOOK = 0.5 }
-- The Coiler (2026-12-04, Phase 3; built around the dash): it rears in its
-- slot REAR s (its tell), swims at SPEED to R0 px of the creature, then
-- rings it: round at SPIN rad/s, the ring closing to nothing over CLOSE s,
-- its middle chasing the creature at CHASE x its swim speed (so swimming
-- never gets out). A creature outside the ring (a dash, as it tightens)
-- breaks it: the Coiler hangs dazed DAZE s, then swims home. Left alone,
-- its head meets the creature: a ram (game.lua).
Attackers.COIL = { REAR = 0.7, SPEED = 460, R0 = 170, SPIN = 3.2, CLOSE = 2.6, CHASE = 1.2, MARGIN = 14, DAZE = 1.4,
                   ADULT_CLOSE = 0.8 }
-- Chain Jellies (2026-12-04, Phase 3): a pair leaves its slots together and
-- drifts down at DRIFT px/s, spreading to GAP px apart; the current between
-- them is dim for WARN s, then live ON s and dim OFF s by turns, WIDTH px
-- wide. Off the bottom, each swims home from the top. One eaten: no current.
Attackers.CHAIN = { DRIFT = 80, GAP = 240, SPREAD = 260, WARN = 0.9, ON = 1.2, OFF = 0.9, WIDTH = 14,
                    ADULT_ON = 1.5, ELDER_GAP = 1.6 }
-- The Latcher (2026-12-04, Phase 3): touching the creature, it clings
-- (game.lua's ram check), each one slowing it by SLOW (to MIN at most);
-- left on BITE s, it bites a layer and is gone. A dash flings it off at
-- FLING px/s, bitten, dazed DAZE s.
Attackers.LATCH = { SLOW = 0.22, MIN = 0.4, BITE = 3.0, FLING = 520, DAZE = 0.6, ADULT_SLOW = 0.3, ELDER_BITE = 2.0 }
-- The Convoy (waves.lua THEMES.convoy; 2026-12-04, the content-depth plan's
-- second batch): carriers (a Brooder grown K x, HP x its health, WORTH x its
-- meat) cross the water at SPEED px/s, AT down it, from FIRST s into the
-- wave and every EVERY s, each ringed by its escort RING px out, turning,
-- each escort shooting at the creature every FIRE s or so. A carrier eaten
-- pays its hold (a free upgrade, kept for the shop); one that reaches the
-- far side is gone with it. Carriers and escorts hold no place, so the wave
-- does not wait for them; with its carrier gone an escort hunts the creature.
-- W x H: its box, the hitbox of its art (the `carrier` sheet, job 28).
Attackers.CONVOY = { K = 1.8, HP = 6, WORTH = 10, SPEED = 70, AT = 0.42, FIRST = 3, EVERY = 11, RING = 74,
                     SPIN = 0.8, FIRE = 3.2, CRAWL = 150, W = 60, H = 57 }
-- The Electric Ray (2026-12-04, Phase 3; built around the dash): it charges
-- CHARGE s in its slot (crackling: its tell), then a line of current runs
-- down the whole width of the water from it at SPEED px/s, WIDTH px thick.
-- Touching it costs a layer; a dash through it (untouchable) is the answer.
-- One line at a time. In the clear a line runs on out of the water, harmless.
Attackers.RAY = { CHARGE = 1.0, SPEED = 230, WIDTH = 16, ADULT = 1.25, SECOND = 0.7 }
-- The Vent Field (waves.lua THEMES.vents; 2026-12-04, the content-depth
-- plan's second batch): n vents across the seabed erupt in turn, one every
-- spec.vents.every s: RUMBLE s of rumble (bubbles rising up its column: the
-- tell), then ERUPT s of scalding water up the whole water, WIDTH px wide.
-- Caught in it costs a layer (a dash through is untouched); fish caught in
-- it lose SCALD of their health a second (a champion or a carrier a fifth of
-- that), so a dive can be led through it. In the clear a column finishes,
-- harmless, and no more erupt.
Attackers.VENT = { RUMBLE = 1.2, ERUPT = 1.1, WIDTH = 46, SCALD = 0.35 }
-- The Whale Fall (waves.lua THEMES.whalefall; 2026-12-05, the owner's pick:
-- the biomes and the Whale Fall): a carcass in the middle of the seabed, W
-- wide and TOP high above it (the art's 90 px and the 33 over its pivot, at
-- 3x), resting FLOOR x the world's scale above the world's bottom (on the
-- control bar, main.lua FOOT_H; the art is drawn its mound higher,
-- fx.drawCarcass, so it is seen whole). Every spec.whalefall.every s a small fish in its place (FEED_TYPES)
-- swims down at SPEED to feed on its top for spec.whalefall.feed s, up to
-- FEEDERS at once, worth MEAT x its meat from the moment it feeds, then
-- swims home. A dash taken low over it (the creature's underside within
-- REACH of its top: the swim zone ends above the seabed) bites into it and
-- tears a chunk away: CHUNK pieces of meat, at most BITES a wave, GAP s apart.
-- The Sardine Run (waves.lua THEMES.sardines; 2026-12-05, the owner: "Do 5
-- next", the events brainstorm): a bait ball of spec.sardines.n fry, as wide
-- as spec.sardines.r, AT s after the wave opens. They stream in from a wall
-- (IN s each, one after another) and wheel round its middle at SPIN rad/s;
-- the ball drifts across DRIFT of the water above the creature's zone.
-- Outside the formation, the wave never waits for them (the rest swim off
-- with it).
-- Ghost Net (waves.lua THEMES.ghostnet; 2026-12-05, the owner: "Do 5 next",
-- the events brainstorm): AT s into the wave a net WIDE of the water across
-- and H high (x the world's scale) sinks from above the top at SINK px/s,
-- swaying SWAY px, to rest on the seabed as seen (WHALE.FLOOR). Each fish
-- out of the queue whose middle it sweeps over is caught, up to CATCH: stuck
-- in it, moving with it, never firing, still holding its place. Inside it
-- the creature swims at SLOW of its speed. A dash through it tears a HOLE
-- (once a dash): no slow there, and the fish caught in it go free.
Attackers.NET = { AT = 2.0, WIDE = 0.36, H = 120, SINK = 42, SWAY = 30, MESH = 15, CATCH = 14, HOLE = 66, SLOW = 0.4 }
Attackers.NET_FREE = { queued = true, warping = true, lurking = true, burst = true, rifttell = true, netted = true,
    sweepwind = true, sweeping = true }
-- Cold Seep (waves.lua THEMES.seeps; 2026-12-05, the owner: "Do 5 next",
-- the events brainstorm): spec.seeps.n columns of bubbles, WIDTH wide (x the
-- world's scale), from the seabed to the top. A dash that reaches one turns
-- straight up it, RIDE x as far, untouchable SAFE s longer: once a dash. A
-- fish out of its place in one swims at half speed (the swarm's slowT).
Attackers.SEEP = { WIDTH = 58, RIDE = 1.6, SAFE = 0.25 }
Attackers.SARDINE = { AT = 1.5, IN = 1.8, SPIN = 1.1, DRIFT = 0.3, FLAT = 0.6 }
Attackers.WHALE = { W = 270, TOP = 99, REACH = 12, FLOOR = 34, SPEED = 260, FEEDERS = 6, MEAT = 2, CHUNK = 5, BITES = 6, GAP = 0.8,
    FEED_TYPES = { drone = true, diver = true, lanternfish = true } }

-- Their forms (2026-12-05, the owner's pick; game.lua: "adult and then
-- elder forms: tougher, with one new trick each", which these fish had
-- lacked). An elder keeps its adult trick.
--   Latcher        adult: each one clinging slows by ADULT_SLOW; elder: it
--                  bites after ELDER_BITE s.
--   Coiler         adult: the ring closes in ADULT_CLOSE x the time; elder:
--                  a ring broken, it rears where it is and coils once more.
--   Chain Jellies  adult: the current is live ADULT_ON s a turn; elder:
--                  three in a chain, ELDER_GAP x as wide, two currents.
--   Electric Ray   adult: its line runs ADULT x as fast; elder: a second
--                  line SECOND s behind the first.
--   (The Shieldback's: game.lua Game.SHIELD. The Wrasse has none yet: its
--   mending is the first suspect for the long waves.)
-- Every one's tempo also follows the difficulty, as the older fish's do: a
-- Ray's line is a shot (threat.lua shotSpeed), a Coiler's ring its body
-- (spec.speed: the wave's pace and Swift Predators).
local function form(e) return e.form or 1 end
function Attackers.latchSlowOf(e) return (form(e) >= 2) and Attackers.LATCH.ADULT_SLOW or Attackers.LATCH.SLOW end
function Attackers.latchBiteOf(e) return (form(e) >= 3) and Attackers.LATCH.ELDER_BITE or Attackers.LATCH.BITE end

-- How many of a new fish's attacks may run at once (Rays' volleys, Chains,
-- Coilers out): half the wave's diving schools (spec.divers), at least one,
-- so they grow as the dives do, wave by wave and on into endless (1 at wave
-- 8, 2 from wave 9, 3 by wave 14). They had been one at a time throughout.
function Attackers.liveCap(state)
    return math.max(1, math.floor(((state.spec and state.spec.divers) or 1) / 2))
end
local function count(state, test)
    local n = 0
    for _, a in ipairs(state.aliens) do if test(a) then n = n + 1 end end
    return n
end

-- Whether a Chain's current is live now.
function Attackers.chainLive(D)
    local C = Attackers.CHAIN
    if not D or D.broken or D.t < C.WARN then return false end
    local on = D.on or C.ON
    return (D.t - C.WARN) % (on + C.OFF) < on
end
-- A Chain's currents: each pair of neighbours still drifting together (a
-- pair has one; an elder's three, two; an end eaten takes its own).
function Attackers.chainSegments(D)
    local out, nodes = {}, D.nodes or { D.a, D.b }
    for i = 1, #nodes - 1 do
        local p, q = nodes[i], nodes[i + 1]
        if not p.dead and not q.dead and p.state == "chaindrift" and q.state == "chaindrift" then
            out[#out + 1] = { p, q }
        end
    end
    return out
end
-- Whether e carries a live current now (its glow).
function Attackers.chainLiveAt(D, e)
    if not Attackers.chainLive(D) then return false end
    for _, sg in ipairs(Attackers.chainSegments(D)) do
        if sg[1] == e or sg[2] == e then return true end
    end
    return false
end
-- The Chain's first jelly not eaten (it draws the currents).
function Attackers.chainLead(D)
    for _, e in ipairs(D.nodes or { D.a, D.b }) do
        if not e.dead then return e end
    end
end

-- Bound helpers (swarm.lua and hazards.lua: Attackers.bind).
local B = {}
function Attackers.bind(t)
    for k, v in pairs(t) do B[k] = v end
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- The creature can be hurt now (not mid-dash grace, nor just hit).
local function vulnerable(state)
    local p = state.player
    return p.invulnerable <= 0 and (p.dashSafe or 0) <= 0
end

local function playerRadius(state) return Clarity.hurtRadius(state) end   -- (grown at each molt)

-- Due when its timer runs out, then rewound to about `mean` s. On the beat
-- (beat.lua, from wave 5) one that runs out while another attack holds the
-- stage, or a volley is near, waits its turn.
local function due(state, key, mean, dt)
    if not mean then return false end
    state[key] = (state[key] or mean) - dt
    if state[key] > 0 then return false end
    if Beat.busy(state) then return false end
    state[key] = mean * (0.7 + 0.6 * state.rng:random())
    return true
end

local function pick(state, list, kind, ok)
    local out = {}
    for _, a in ipairs(list) do
        if a.type == kind and not a.para and (not ok or ok(a)) then out[#out + 1] = a end
    end
    if #out == 0 then return nil end
    return out[state.rng:random(#out)]
end

local function any(state, test)
    for _, a in ipairs(state.aliens) do
        if test(a) then return true end
    end
    return false
end

-- ---------------------------------------------------------------------------
-- Bombardier
-- ---------------------------------------------------------------------------
local function throw(state, e)
    local L = Attackers.LOB
    local W = state.world
    local px, py = B.playerCenter(state)
    local p = state.player
    local targets = { { px, py } }
    if (e.form or 1) >= 3 then
        targets[2] = { px + (p.lastDirX or 0) * L.LEAD, py + (p.lastDirY or 0) * L.LEAD }
    end
    for _, t in ipairs(targets) do
        local x = clamp(t[1], W.left + 20, W.right - 20)
        local y = clamp(t[2], W.top + 40, W.zoneBottom)
        state.lobs[#state.lobs + 1] = { x0 = e.cx, y0 = e.cy, x1 = x, y1 = y, t = 0, r = L.R, form = e.form or 1 }
    end
    e.recoil = 0.5
    B.emit(state, "lobthrow", e.cx, e.cy, { x1 = targets[1][1], y1 = targets[1][2] })
end

local function updateLobs(state, dt, harmless)
    local L = Attackers.LOB
    local lobs = state.lobs
    if not lobs then return end
    local px, py = B.playerCenter(state)
    for i = #lobs, 1, -1 do
        local l = lobs[i]
        l.t = l.t + dt
        if not l.landed and l.t >= L.FLIGHT then
            l.landed = true
            B.emit(state, "lobland", l.x1, l.y1)
        end
        if l.t >= L.FLIGHT + L.FUSE * require("trophyfx").tellMul(state) then   -- (its fuse: Lateral Line, longer)
            if not harmless then
                local d = math.sqrt((px - l.x1) ^ 2 + (py - l.y1) ^ 2)
                if d < l.r + playerRadius(state) and vulnerable(state) then
                    B.hurtPlayer(state, { kind = "shot", who = "bombardier", move = "sac" })
                end
                if l.form >= 2 then
                    local phase = state.rng:random() * 2 * math.pi
                    for k = 0, L.RING - 1 do
                        local a = phase + k / L.RING * 2 * math.pi
                        B.fireAlien(state, l.x1, l.y1, l.x1 + math.cos(a) * 100, l.y1 + math.sin(a) * 100,
                            B.PELLET_SPEED * L.RING_SPEED, nil, "bombardier")
                    end
                end
            end
            B.emit(state, "lobburst", l.x1, l.y1, { r = l.r, harmless = harmless })
            table.remove(lobs, i)
        end
    end
end

-- Where a sac is in its flight (for drawing): x, y and its height above
-- the water's floor of the arc, 0 once landed.
function Attackers.lobPos(l)
    local k = math.min(1, l.t / Attackers.LOB.FLIGHT)
    local x = l.x0 + (l.x1 - l.x0) * k
    local y = l.y0 + (l.y1 - l.y0) * k
    return x, y, math.sin(k * math.pi) * Attackers.LOB.ARC
end

-- ---------------------------------------------------------------------------
-- Pulse Jelly
-- ---------------------------------------------------------------------------
local function ring(state, e, offset)
    local P = Attackers.PULSE
    local n = ((e.form or 1) >= 2) and P.ADULT_SPOKES or P.SPOKES
    local px, py = B.playerCenter(state)
    local aim = math.atan2(py - e.cy, px - e.cx)
    local phase = aim + (offset and math.pi / n or 0)
    for k = 0, n - 1 do
        local a = phase + k / n * 2 * math.pi
        B.fireAlien(state, e.cx, e.cy, e.cx + math.cos(a) * 100, e.cy + math.sin(a) * 100,
            B.PELLET_SPEED * P.SPEED, nil, "pulsejelly")
    end
    B.emit(state, "pulsering", e.cx, e.cy, { n = n })
end

local function updatePulse(state, e, dt)
    if e.state ~= "formation" or e.para then
        e.pulseT, e.secondRing = nil, nil
        return
    end
    if e.pulseT then
        e.pulseT = e.pulseT - dt
        if e.pulseT <= 0 then
            e.pulseT = nil
            ring(state, e, e.ringGap)
            if (e.form or 1) >= 3 then e.secondRing = Attackers.PULSE.SECOND end
            e.ringGap = not e.ringGap                    -- the next ring's turn: a gap on the creature
        end
    end
    if e.secondRing then
        e.secondRing = e.secondRing - dt
        if e.secondRing <= 0 then
            e.secondRing = nil
            ring(state, e, not e.ringGap)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Torchfin
-- ---------------------------------------------------------------------------
local function updateBeam(state, e, dt)
    if e.state ~= "formation" or e.para then
        e.beamT, e.sweep = nil, nil
        return
    end
    local Bm = Attackers.BEAM
    if e.beamT then
        e.beamT = e.beamT - dt
        if e.beamT > Bm.LOCK then                        -- it follows the creature, then holds
            local px, py = B.playerCenter(state)
            e.beamAim = math.atan2(py - e.cy, px - e.cx)
        end
        if e.beamT <= 0 then
            e.beamT = nil
            local half = (((e.form or 1) >= 2) and Bm.ADULT_SWEEP or Bm.SWEEP) / 2
            local dir = e.beamDir or 1
            e.sweep = { t = 0, a0 = e.beamAim - dir * half, a1 = e.beamAim + dir * half, hit = false }
            e.beamAng = e.sweep.a0
            B.emit(state, "beamfire", e.cx, e.cy)
        end
        return
    end
    local sw = e.sweep
    if not sw then return end
    sw.t = sw.t + dt
    local k = math.min(1, sw.t / Bm.TIME)
    e.beamAng = sw.a0 + (sw.a1 - sw.a0) * k
    if not sw.hit then
        local px, py = B.playerCenter(state)
        local cx, cy = math.cos(e.beamAng), math.sin(e.beamAng)
        local dx, dy = px - e.cx, py - e.cy
        local along = dx * cx + dy * cy
        local across = math.abs(dx * cy - dy * cx)
        if along > 0 and along < Bm.LEN and across < Bm.WIDTH / 2 + playerRadius(state) and vulnerable(state) then
            sw.hit = true
            B.hurtPlayer(state, { kind = "shot", who = "torchfin", move = "beam" })
        end
    end
    if k >= 1 then
        if (e.form or 1) >= 3 and not sw.back then       -- an elder sweeps back
            e.sweep = { t = 0, a0 = sw.a1, a1 = sw.a0, hit = sw.hit, back = true }
        else
            e.sweep, e.beamAng = nil, nil
        end
    end
end

-- ---------------------------------------------------------------------------
-- The director: which special attack goes next (from swarm.lua directSwarm,
-- with the fish now in formation).
-- ---------------------------------------------------------------------------
function Attackers.direct(state, dt, inFormation)
    local spec = state.spec
    if not spec then return end
    state.lobs = state.lobs or {}
    if due(state, "lobTimer", spec.lob, dt) and #state.lobs < Attackers.LOB.LIVE then
        local e = pick(state, inFormation, "bombardier", function(a) return not a.recoil end)
        if e then throw(state, e); Beat.claim(state) end
    end
    if due(state, "pulseTimer", spec.pulse, dt) then
        local e = pick(state, inFormation, "pulsejelly", function(a) return not a.pulseT and not a.secondRing end)
        if e then
            e.pulseT = Attackers.PULSE.WINDUP
            Beat.claim(state)
            B.emit(state, "pulsecharge", e.cx, e.cy)
        end
    end
    if due(state, "beamTimer", spec.beam, dt)
       and not any(state, function(a) return a.beamT or a.sweep end) then
        local e = pick(state, inFormation, "torchfin")
        if e then
            local px, py = B.playerCenter(state)
            e.beamT, e.beamAim = Attackers.BEAM.CHARGE, math.atan2(py - e.cy, px - e.cx)
            e.beamDir = (state.rng:random(2) == 1) and 1 or -1
            Beat.claim(state, Attackers.BEAM.CHARGE + Attackers.BEAM.TIME)
            B.emit(state, "beamcharge", e.cx, e.cy)
        end
    end
    if due(state, "ambushTimer", spec.ambush, dt)
       and not any(state, function(a) return a.state == "rising" or a.state == "lurking" or a.state == "ambushstrike" end) then
        local e = pick(state, inFormation, "shadowfin")
        if e then
            e.state, e.vx, e.vy = "rising", 0, -Attackers.AMBUSH.RISE
            Beat.claim(state)
            B.emit(state, "ambushrise", e.cx, e.cy)
        end
    end
    if due(state, "sweepTimer", spec.sweep, dt) and Attackers.sweep(state, inFormation) then Beat.claim(state) end
    -- (Rays: one charging at a time, volleys in the water under the cap; an
    -- elder's second line is the same volley. A new one waits until every
    -- line has passed the creature: each line wants a dash, and a third dash
    -- in a row locks the dash, so volleys must never pile up on it.)
    local volleys, ahead = 0, false
    local _, pyRay = B.playerCenter(state)
    for _, L in ipairs(state.rayLines or {}) do
        if not L.second then volleys = volleys + 1 end
        if L.y < pyRay + playerRadius(state) + Attackers.RAY.WIDTH then ahead = true end
    end
    if due(state, "rayTimer", spec.ray, dt) and volleys < Attackers.liveCap(state) and not ahead
       and not any(state, function(a) return a.rayT or a.rayAgain end) then
        local e = pick(state, inFormation, "eray")
        if e then
            e.rayT = Attackers.RAY.CHARGE
            Beat.claim(state)
            B.emit(state, "raycharge", e.cx, e.cy)
        end
    end
    local chains = {}
    for _, a in ipairs(state.aliens) do if a.state == "chaindrift" and a.drift then chains[a.drift] = true end end
    local nChains = 0
    for _ in pairs(chains) do nChains = nChains + 1 end
    if due(state, "chainJellyTimer", spec.chain, dt) and nChains < Attackers.liveCap(state) then
        -- A pair: a Chain Jelly in its slot and its nearest neighbour in its
        -- row (an elder: its nearest two, three in a chain).
        local C = Attackers.CHAIN
        for _, e in ipairs(inFormation) do
            if e.type == "chainjelly" and not e.para and e.slot then
                local others = {}
                for _, a in ipairs(inFormation) do
                    if a ~= e and a.type == "chainjelly" and not a.para and a.slot and a.slot.row == e.slot.row then
                        others[#others + 1] = a
                    end
                end
                if #others > 0 then
                    table.sort(others, function(p, q) return math.abs(p.cx - e.cx) < math.abs(q.cx - e.cx) end)
                    local n = (form(e) >= 3 and #others >= 2) and 3 or 2
                    local nodes = { e }
                    for i = 1, n - 1 do nodes[#nodes + 1] = others[i] end
                    table.sort(nodes, function(p, q) return p.cx < q.cx end)
                    local W, y = state.world, 0
                    for _, a in ipairs(nodes) do y = y + a.cy / n end
                    local gap = (n == 3) and C.GAP * C.ELDER_GAP or C.GAP
                    local D = { t = 0, y = y, mid = (nodes[1].cx + nodes[n].cx) / 2, spread = nodes[n].cx - nodes[1].cx,
                        gap = gap, nodes = nodes, a = nodes[1], b = nodes[n], on = (form(e) >= 2) and C.ADULT_ON or nil }
                    D.mid = math.max(W.left + gap / 2 + 20, math.min(W.right - gap / 2 - 20, D.mid))
                    for i, a in ipairs(nodes) do
                        a.state, a.drift = "chaindrift", D
                        a.side = (n == 2) and ((i == 1) and -1 or 1) or (i - 2)      -- (-1 and 1; or -1, 0, 1)
                    end
                    Beat.claim(state)
                    B.emit(state, "chaindrift", D.mid, D.y)
                    break
                end
            end
        end
    end
    if due(state, "coilTimer", spec.coil, dt)
       and count(state, function(a) return a.type == "coiler" and a.state ~= "formation" and a.state ~= "queued" and a.state ~= "warping" end)
           < Attackers.liveCap(state) then
        local e = pick(state, inFormation, "coiler")
        if e then
            e.state, e.rearT, e.recoiled, e.rearHere = "coilrear", Attackers.COIL.REAR, nil, nil
            Beat.claim(state)
            B.emit(state, "coilrear", e.cx, e.cy)
        end
    end
    if due(state, "pilferTimer", spec.pilfer, dt)
       and not any(state, function(a) return a.type == "pilferer" end) then
        Attackers.pilfer(state)
    end
    if due(state, "broodTimer", spec.brood and Attackers.BROOD.EVERY, dt) then
        for _, a in ipairs(inFormation) do
            if a.type == "brooder" and not a.para and not a.swellT then
                a.swellT = Attackers.BROOD.SWELL
                B.emit(state, "broodswell", a.cx, a.cy)
            end
        end
    end
end

-- The meat in the water, and the piece with the most others within GRAB px
-- of it (where a Pilferer goes).
local function meatPieces(state)
    local out = {}
    for _, k in ipairs(state.pickups or {}) do if k.kind == "meat" then out[#out + 1] = k end end
    return out
end
local function thickestMeat(pieces)
    local best, bestN, r2 = nil, -1, Attackers.PILFER.GRAB ^ 2
    for _, k in ipairs(pieces) do
        local n = 0
        for _, o in ipairs(pieces) do
            if (o.cx - k.cx) ^ 2 + (o.cy - k.cy) ^ 2 <= r2 then n = n + 1 end
        end
        if n > bestN then best, bestN = k, n end
    end
    return best
end

-- A Pilferer swims in from the top or a side, when there is meat to take.
-- Returns it, or nil.
function Attackers.pilfer(state)
    local pieces = meatPieces(state)
    if #pieces < Attackers.PILFER.MIN_MEAT then return nil end
    local W = state.world
    local e = B.newEnemy(state, "pilferer", nil)
    local edge = state.rng:random(3)
    if edge == 1 then e.cx, e.cy = W.left + state.rng:random() * (W.right - W.left), -30
    elseif edge == 2 then e.cx, e.cy = -30, W.top + state.rng:random() * (W.zoneBottom - W.top) * 0.6
    else e.cx, e.cy = W.w + 30, W.top + state.rng:random() * (W.zoneBottom - W.top) * 0.6 end
    e.state, e.vx, e.vy, e.loot = "pilfering", 0, 0, 0
    B.place(e)
    B.emit(state, "pilferin", e.cx, e.cy)
    return e
end

-- A flank column sweeps across: every fish in formation there but a gap of
-- GAP rows, picked at random.
function Attackers.sweep(state, inFormation)
    local zones = {}
    for _, z in ipairs({ "left", "right" }) do
        if state.zoneOpen and state.zoneOpen[z] then zones[#zones + 1] = z end
    end
    if #zones == 0 then return false end
    local zone = zones[state.rng:random(#zones)]
    local fish, rows = {}, 0
    for _, a in ipairs(inFormation) do
        if a.slot and a.slot.zone == zone and not a.para then
            fish[#fish + 1] = a
            rows = math.max(rows, a.slot.rows or 1)
        end
    end
    if #fish < 3 or rows < 3 then return false end
    local gap = state.rng:random(rows - Attackers.SWEEP.GAP + 1)    -- the first row left home
    local n = 0
    for _, a in ipairs(fish) do
        local r = a.slot.row
        if r < gap or r >= gap + Attackers.SWEEP.GAP then
            a.state, a.sweepT = "sweepwind", Attackers.SWEEP.WINDUP
            n = n + 1
        end
    end
    if n == 0 then return false end
    local W = state.world
    B.emit(state, "sweepwarn", (zone == "left") and W.left or W.right, (W.top + W.zoneBottom) / 2, { zone = zone, n = n })
    return true
end

-- ---------------------------------------------------------------------------
-- Swimming states (from swarm.lua updateEnemy). Returns true when handled.
-- ---------------------------------------------------------------------------
local function backFromWall(state, e)
    local W = state.world
    local x, y = B.slotPos(state, e.slot)
    local dir = (e.slot.zone == "left") and 1 or -1
    e.state = "returning"
    e.cx, e.cy = (dir == 1) and -40 or (W.w + 40), y
    e.vx, e.vy = dir * 260, 0
end

function Attackers.updateEnemy(state, e, dt)
    local s = e.state
    local A = Attackers.AMBUSH
    if s == "sweepwind" then
        e.cx, e.cy = B.slotPos(state, e.slot)
        e.sweepT = e.sweepT - dt
        if e.sweepT <= 0 then
            local dir = (e.slot.zone == "left") and 1 or -1
            e.state, e.vx, e.vy = "sweeping", dir * Attackers.SWEEP.SPEED * state.spec.speed, 0
        end
        return true
    elseif s == "sweeping" then
        e.cx = e.cx + e.vx * dt
        if e.cx < -60 or e.cx > state.world.w + 60 then backFromWall(state, e) end
        return true
    elseif s == "rising" then
        e.cy = e.cy + e.vy * dt
        if e.cy < -60 then
            local px, py = B.playerCenter(state)
            e.state = "lurking"
            e.tell = (((e.form or 1) >= 3) and A.ELDER_TELL or A.TELL) * require("trophyfx").tellMul(state)   -- (Lateral Line)
            e.tellTotal = e.tell
            e.spotX, e.spotY = px, py
            B.emit(state, "ambushtell", px, py)
        end
        return true
    elseif s == "lurking" then
        -- Unseen and untouchable: only its shadow, on the creature.
        e.tell = e.tell - dt
        if e.tellTotal - e.tell < A.TRACK then
            local px, py = B.playerCenter(state)
            local k = math.min(1, dt * 10)
            e.spotX, e.spotY = e.spotX + (px - e.spotX) * k, e.spotY + (py - e.spotY) * k
        end
        e.cx, e.cy = e.spotX, -80
        if e.tell <= 0 then
            e.state, e.strikeT = "ambushstrike", A.STRIKE
            e.cx, e.cy, e.vx, e.vy = e.spotX, e.spotY, 0, 0
            B.emit(state, "ambushstrike", e.cx, e.cy)
        end
        return true
    elseif s == "ambushstrike" then
        e.strikeT = e.strikeT - dt
        if e.strikeT <= 0 then e.state, e.exposedT = "ambushexposed", A.EXPOSED end
        return true
    elseif s == "ambushexposed" then
        e.exposedT = e.exposedT - dt
        if e.exposedT <= 0 then e.state = "returning" end
        return true
    elseif s == "carrier" then
        local W, C = state.world, Attackers.CONVOY
        e.cx = e.cx + e.dir * C.SPEED * state.spec.speed * dt
        e.vx, e.vy = e.dir * C.SPEED, 0
        e.ringA = (e.ringA or 0) + C.SPIN * dt
        if (e.dir == 1 and e.cx > W.right + 80) or (e.dir == -1 and e.cx < W.left - 80) then
            e.gone = true                                            -- (away with its hold)
            B.emit(state, "convoyescape", math.max(W.left, math.min(W.right, e.cx)), e.cy)
        end
        return true
    elseif s == "escort" then
        local C, cr = Attackers.CONVOY, e.escortOf
        if not cr or cr.dead or cr.gone or cr.state ~= "carrier" then
            e.state, e.escortOf, e.crawl = "crawling", nil, C.CRAWL     -- (its carrier gone: it hunts you)
            return true
        end
        local a = (cr.ringA or 0) + e.ringSlot
        local x0, y0 = e.cx, e.cy
        e.cx, e.cy = cr.cx + math.cos(a) * C.RING, cr.cy + math.sin(a) * C.RING * 0.8
        if dt > 0 then e.vx, e.vy = (e.cx - x0) / dt, (e.cy - y0) / dt end
        e.fireAt = (e.fireAt or C.FIRE) - dt
        if e.fireAt <= 0 then
            e.fireAt = C.FIRE * (0.7 + 0.6 * state.rng:random())
            local W = state.world
            if e.cx > W.left and e.cx < W.right and B.countAlienBullets(state) < B.maxAlienBullets(state) then
                local px, py = B.playerCenter(state)
                B.fireAlien(state, e.cx, e.cy, px, py, B.PELLET_SPEED, nil, e.type, e)
            end
        end
        return true
    elseif s == "latched" then
        local L = Attackers.LATCH
        local px, py = B.playerCenter(state)
        local hw, hh = Clarity.hurtSize(state)
        local r = math.max(hw, hh) * 0.5 + 9                      -- (its disc on the creature's edge: art job 26)
        e.cx, e.cy = px + math.cos(e.latchA) * r, py + math.sin(e.latchA) * r
        e.vx, e.vy = -math.cos(e.latchA), -math.sin(e.latchA)          -- (facing in, for its heading)
        e.latchT = e.latchT + dt
        if e.latchT >= Attackers.latchBiteOf(e) and vulnerable(state) then
            B.hurtPlayer(state, { kind = "ram", who = "latcher", move = "bite" })
            e.gone = true                                            -- (it fed: gone)
        end
        return true
    elseif s == "flung" then
        e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
        e.vx, e.vy = e.vx * (1 - math.min(1, 4 * dt)), e.vy * (1 - math.min(1, 4 * dt))
        e.dazeT = e.dazeT - dt
        if e.dazeT <= 0 then                                              -- (one with no place crawls at you)
            e.state = e.slot and "returning" or "crawling"
            if not e.slot then e.crawl = e.crawl or 150 end
        end
        return true
    elseif s == "chaindrift" then
        local C, W = Attackers.CHAIN, state.world
        local D = e.drift
        -- (The pair's drift advances once a frame, whichever moves first.)
        if D.stamp ~= state.waveTime then
            D.stamp = state.waveTime
            local wasLive = Attackers.chainLive(D)
            D.t = D.t + dt
            D.y = D.y + C.DRIFT * state.spec.speed * dt
            D.spread = math.min(D.gap or C.GAP, D.spread + C.SPREAD * dt)
            local segments = Attackers.chainSegments(D)
            D.broken = D.broken or #segments == 0
            local live = Attackers.chainLive(D)
            if live and not wasLive then B.emit(state, "chainlive", D.mid, D.y) end
            -- The current: a hit when the creature touches one.
            if live and vulnerable(state) then
                local px, py = B.playerCenter(state)
                for _, sg in ipairs(segments) do
                    local ax, ay, bx, by = sg[1].cx, sg[1].cy, sg[2].cx, sg[2].cy
                    local vx, vy = bx - ax, by - ay
                    local len2 = vx * vx + vy * vy
                    local u = (len2 > 0) and math.max(0, math.min(1, ((px - ax) * vx + (py - ay) * vy) / len2)) or 0
                    local qx, qy = ax + vx * u - px, ay + vy * u - py
                    if qx * qx + qy * qy < (C.WIDTH / 2 + playerRadius(state)) ^ 2 then
                        B.hurtPlayer(state, { kind = "shot", who = "chainjelly", move = "current" })
                        break
                    end
                end
            end
        end
        e.cx = D.mid + e.side * D.spread / 2
        e.cy = D.y
        e.vx, e.vy = 0, C.DRIFT
        if e.cy > W.bottom + 40 then
            -- Off the bottom: home from above its slot.
            local sx = B.slotPos(state, e.slot)
            e.cx, e.cy, e.drift = sx, W.top - 40, nil
            e.state = "returning"
        end
        return true
    elseif s == "coilrear" then
        if e.rearHere then e.vx, e.vy = 0, 0 else e.cx, e.cy = B.slotPos(state, e.slot) end   -- (an elder's second: where it is)
        e.rearT = e.rearT - dt
        if e.rearT <= 0 then e.state, e.rearHere = "coilswim", nil end
        return true
    elseif s == "coilswim" then
        local C = Attackers.COIL
        local px, py = B.playerCenter(state)
        local dx, dy = px - e.cx, py - e.cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= (e.coilR0 or C.R0) then                 -- (a champion's ring is wider: champions.lua)
            e.state, e.coilT = "coiling", 0
            -- Its close: an adult's sooner; every one's at the swarm's pace.
            e.closeT = (e.coilClose or C.CLOSE) * ((form(e) >= 2 and not e.champion) and C.ADULT_CLOSE or 1)
                / (state.spec.speed or 1)
            e.ringX, e.ringY, e.ringR0 = px, py, math.max(d, 60)
            e.ringR = e.ringR0
            e.coilA = math.atan2(e.cy - py, e.cx - px)
            e.coilDir = (state.rng:random(2) == 1) and 1 or -1
            B.emit(state, "coilstart", px, py, { r = e.ringR0 })
        else
            local sp = C.SPEED * state.spec.speed
            e.vx, e.vy = dx / d * sp, dy / d * sp
            e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
        end
        return true
    elseif s == "coiling" then
        local C = Attackers.COIL
        local px, py = B.playerCenter(state)
        -- Its middle chases the creature, faster than it swims.
        local dx, dy = px - e.ringX, py - e.ringY
        local d = math.sqrt(dx * dx + dy * dy)
        local chase = C.CHASE * (state.stats.moveSpeed or 340) * dt
        if d > 0 then
            local step = math.min(d, chase)
            e.ringX, e.ringY = e.ringX + dx / d * step, e.ringY + dy / d * step
        end
        e.coilT = e.coilT + dt
        local close = e.closeT or e.coilClose or C.CLOSE
        e.ringR = e.ringR0 * math.max(0, 1 - e.coilT / close)
        -- Out of the ring: broken.
        local ox, oy = px - e.ringX, py - e.ringY
        if math.sqrt(ox * ox + oy * oy) > e.ringR + C.MARGIN then
            e.state, e.dazeT = "coildazed", C.DAZE
            e.vx, e.vy = e.vx * 0.2, e.vy * 0.2
            B.emit(state, "coilbreak", e.cx, e.cy)
            return true
        end
        local x0, y0 = e.cx, e.cy
        e.coilA = e.coilA + e.coilDir * C.SPIN * (state.spec.speed or 1) * dt
        e.cx = e.ringX + math.cos(e.coilA) * e.ringR
        e.cy = e.ringY + math.sin(e.coilA) * e.ringR
        if dt > 0 then e.vx, e.vy = (e.cx - x0) / dt, (e.cy - y0) / dt end
        if e.coilT >= close then e.state = "returning" end      -- (closed on nothing: home)
        return true
    elseif s == "coildazed" then
        e.dazeT = e.dazeT - dt
        e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
        if e.dazeT <= 0 then
            if form(e) >= 3 and not e.champion and not e.recoiled then
                -- An elder rears where it is and coils once more.
                e.state, e.rearT, e.rearHere, e.recoiled = "coilrear", Attackers.COIL.REAR, true, true
                B.emit(state, "coilrear", e.cx, e.cy)
            else
                e.state = "returning"
            end
        end
        return true
    elseif s == "netted" then
        -- Caught in a Ghost Net: carried with it.
        local net = state.net
        if not net then e.state = e.slot and "returning" or "crawling"; e.crawl = e.crawl or 100; return true end
        e.cx, e.cy, e.vx, e.vy = net.x + e.netDX, net.y + e.netDY, 0, 0
        return true
    elseif s == "baitball" then
        -- A fry of the Sardine Run's ball: in from its wall, then wheeling.
        local ball, Sd = state.baitball, Attackers.SARDINE
        if not ball then e.state, e.crawl = "crawling", 115; return true end
        e.ballA = e.ballA + Sd.SPIN * dt
        e.ballIn = e.ballIn + dt / Sd.IN
        local tx = ball.x + math.cos(e.ballA) * e.ballR
        local ty = ball.y + math.sin(e.ballA) * e.ballR * Sd.FLAT
        local k = math.max(0, math.min(1, e.ballIn))
        k = k * k * (3 - 2 * k)
        local nx, ny = e.fromX + (tx - e.fromX) * k, e.fromY + (ty - e.fromY) * k
        if dt > 0 then e.vx, e.vy = (nx - e.cx) / dt, (ny - e.cy) / dt end
        e.cx, e.cy = nx, ny
        return true
    elseif s == "scavswim" or s == "scavenging" then
        -- A Whale Fall's scavenger: down to the carcass, then feeding there.
        local Wh = Attackers.WHALE
        if not state.carcass then e.state = "returning"; return true end
        local dx, dy = e.feedX - e.cx, e.feedY - e.cy
        local d = math.sqrt(dx * dx + dy * dy)
        if s == "scavswim" then
            local sp = Wh.SPEED * (state.spec and state.spec.speed or 1)
            if d <= sp * dt then
                e.cx, e.cy, e.vx, e.vy = e.feedX, e.feedY, 0, 0
                e.state = "scavenging"
                if not e.fedMeat then e.fedMeat, e.worthMul = true, (e.worthMul or 1) * Wh.MEAT end
                B.emit(state, "scavenge", e.cx, e.cy)
            else
                e.vx, e.vy = dx / d * sp, dy / d * sp
                e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
            end
        else
            e.vx, e.vy = 0, 0
            e.feedT = e.feedT - dt
            if e.feedT <= 0 then e.state = "returning" end
        end
        return true
    elseif s == "mending" then
        local M = Attackers.MEND
        local a = e.patient
        if not a or a.dead or a.hp >= a.maxHp - 1e-9 or not B.isSolid(a) then
            if a and a.mender == e then a.mender = nil end
            e.patient = Attackers.patientFor(state, e)
            if e.patient then
                e.patient.mender = e
            else
                e.state = "returning"
            end
            return true
        end
        -- Beside it, on the side it came from.
        local side = (e.cx < a.cx) and -1 or 1
        local tx, ty = a.cx + side * (a.w / 2 + e.w / 2 - 4), a.cy - 4
        local dx, dy = tx - e.cx, ty - e.cy
        local d = math.sqrt(dx * dx + dy * dy)
        local sp = M.SPEED * state.spec.speed
        if d > 2 then
            local step = math.min(d, sp * dt)
            e.vx, e.vy = dx / d * sp, dy / d * sp
            e.cx, e.cy = e.cx + dx / d * step, e.cy + dy / d * step
        else
            e.vx, e.vy = 0, 0
        end
        if d <= M.NEAR then
            local before = a.hp
            a.hp = math.min(a.maxHp, a.hp + M.RATE * a.maxHp * dt)
            require("pacelog").mended(state, a.hp - before)      -- (the wave's mending: pacelog.lua)
            e.mendT = (e.mendT or 0) - dt
            if e.mendT <= 0 then
                e.mendT = 0.3
                B.emit(state, "mend", a.cx, a.cy, { from = e })
            end
        end
        return true
    elseif s == "pilfering" then
        -- To the thickest meat; there, it grabs what lies within GRAB px.
        local P = Attackers.PILFER
        local pieces = meatPieces(state)
        local k = thickestMeat(pieces)
        if not k then
            e.state = "fleeing"                         -- nothing left to take
            return true
        end
        local dx, dy = k.cx - e.cx, k.cy - e.cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= P.GRAB / 2 then
            local taken = 0
            for i = #state.pickups, 1, -1 do
                local o = state.pickups[i]
                if taken < P.LOOT and o.kind == "meat" and (o.cx - e.cx) ^ 2 + (o.cy - e.cy) ^ 2 <= P.GRAB ^ 2 then
                    table.remove(state.pickups, i)
                    taken = taken + 1
                end
            end
            e.loot = (e.loot or 0) + taken
            e.worthMul = 1 + 2 * e.loot                 -- its meat, and the loot doubled, if it is caught
            e.state = "fleeing"
            B.emit(state, "pilfer", e.cx, e.cy, { loot = taken })
        else
            local sp = P.SPEED * state.spec.speed
            e.vx, e.vy = dx / d * sp, dy / d * sp
            e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
        end
        return true
    elseif s == "fleeing" then
        -- Up and out of the water with the loot.
        local sp = Attackers.PILFER.FLEE * state.spec.speed
        e.vx, e.vy = 0, -sp
        e.cy = e.cy + e.vy * dt
        if e.cy < -40 then
            e.gone = true                               -- away with it: the meat is lost
            B.emit(state, "pilferescape", e.cx, 0, { loot = e.loot or 0 })
        end
        return true
    end
    return false
end

-- ---------------------------------------------------------------------------
-- Each tick of a wave (hazards.lua): the sacs in flight, and the Pulse
-- Jellies' and Torchfins' attacks from their slots.
-- ---------------------------------------------------------------------------
-- The fish a wrasse should mend next: the most wounded (by share of its
-- health) within RANGE, under WOUND, not a wrasse, not tended by another.
function Attackers.patientFor(state, e)
    local M = Attackers.MEND
    local best, bestK
    for _, a in ipairs(state.aliens) do
        if a ~= e and a.type ~= "wrasse" and not a.dead and B.isSolid(a) and a.maxHp and a.maxHp > 0
           and (not a.mender or a.mender == e or a.mender.dead or a.mender.patient ~= a)
           and (a.cx - e.cx) ^ 2 + (a.cy - e.cy) ^ 2 <= M.RANGE * M.RANGE then
            local k = a.hp / a.maxHp
            if k < M.WOUND and (not bestK or k < bestK) then best, bestK = a, k end
        end
    end
    return best
end

function Attackers.update(state, dt)
    updateLobs(state, dt, false)
    -- The Electric Rays: a charge in the slot, then a line of current down.
    Attackers.updateRays(state, dt, false)
    -- The Vent Field's vents.
    Attackers.updateVents(state, dt, false)
    -- The Whale Fall's carcass and its scavengers.
    Attackers.updateWhale(state, dt)
    -- The Sardine Run's bait ball.
    Attackers.updateSardines(state, dt)
    -- The Cold Seep's columns.
    Attackers.updateSeeps(state, dt)
    -- The Ghost Net.
    Attackers.updateNet(state, dt)
    -- The Convoy's carriers set out on their clock.
    local cv = state.spec and state.spec.convoy
    if cv and (state.convoySent or 0) < cv.n then
        local C = Attackers.CONVOY
        if (state.waveTime or 0) >= C.FIRST + (state.convoySent or 0) * C.EVERY * (cv.pace or 1) then
            state.convoySent = (state.convoySent or 0) + 1
            local W = state.world
            local dir = (state.convoySent % 2 == 1) and 1 or -1
            local cr = B.newEnemy(state, "brooder", nil)
            cr.hp = cr.hp * C.HP
            cr.maxHp, cr.worthMul, cr.drawK, cr.carrier, cr.dir = cr.hp, C.WORTH, C.K, true, dir
            -- Its own art (art job 28, 2026-12-05): drawn at its size (drawK
            -- is the fallback without it), its box the art's hitbox.
            cr.ownArt = "carrier"
            cr.w, cr.h = C.W, C.H
            cr.state = "carrier"
            cr.cx, cr.cy = (dir == 1) and (W.left - 70) or (W.right + 70), W.top + (W.zoneBottom - W.top) * C.AT
            for i = 1, #cv.escort do
                local kind = ({ D = "drone", V = "diver", P = "plated", L = "lanternfish" })[cv.escort:sub(i, i)] or "drone"
                local es = B.newEnemy(state, kind, nil)
                es.state, es.escortOf, es.ringSlot = "escort", cr, (i - 1) * 2 * math.pi / #cv.escort
                es.cx, es.cy = cr.cx, cr.cy
                es.fireAt = C.FIRE * (0.4 + 0.8 * state.rng:random())
            end
            B.emit(state, "convoy", (dir == 1) and W.left or W.right, cr.cy, { dir = dir })
        end
    end
    -- Latchers clinging slow the creature.
    local slow = 0
    for _, e in ipairs(state.aliens) do if e.state == "latched" then slow = slow + Attackers.latchSlowOf(e) end end
    state.latchSlow = (slow > 0) and math.max(Attackers.LATCH.MIN, 1 - slow) or nil
    -- The wrasses in their slots look for the wounded, every LOOK s (one
    -- clock for them all: no draw on the swarm's rng).
    state.mendTimer = (state.mendTimer or Attackers.MEND.LOOK) - dt
    if state.mendTimer <= 0 then
        state.mendTimer = Attackers.MEND.LOOK
        for _, e in ipairs(state.aliens) do
            if e.type == "wrasse" and e.state == "formation" and not e.para then
                local a = Attackers.patientFor(state, e)
                if a then
                    e.state, e.patient, a.mender = "mending", a, e
                    B.emit(state, "mendstart", e.cx, e.cy, {})
                end
            end
        end
    end
    local bells = {}
    for _, a in ipairs(state.aliens) do
        a.warded = nil
        if a.type == "pulsejelly" then updatePulse(state, a, dt)
        elseif a.type == "torchfin" then updateBeam(state, a, dt)
        elseif a.type == "bellshell" and not a.dead and a.state ~= "queued" and a.state ~= "warping" then
            bells[#bells + 1] = a
        elseif a.type == "brooder" and a.swellT then
            -- It swells, then lays its fry (while the brood is small).
            a.swellT = a.swellT - dt
            if a.state ~= "formation" or a.para then
                a.swellT = nil
            elseif a.swellT <= 0 then
                a.swellT = nil
                local fry = 0
                for _, f in ipairs(state.aliens) do if f.type == "fry" then fry = fry + 1 end end
                if fry < Attackers.BROOD.CAP then
                    B.spawnBrood(state, a, { kind = "fry", n = math.min(Attackers.BROOD.N, Attackers.BROOD.CAP - fry) })
                end
            end
        end
    end
    -- A Bellshell's ward: the fish around it take half.
    local r2 = Attackers.WARD.RADIUS ^ 2
    for _, b in ipairs(bells) do
        for _, a in ipairs(state.aliens) do
            if a ~= b and a.type ~= "bellshell" and (a.cx - b.cx) ^ 2 + (a.cy - b.cy) ^ 2 <= r2 then a.warded = true end
        end
    end
end

-- The Ghost Net: sinking, catching, slowing the creature, torn by dashes.
local function inHole(net, x)
    for _, h in ipairs(net.holes) do
        if math.abs(x - h.x) <= h.half then return true end
    end
    return false
end
Attackers.netHole = inHole
-- A fish the net never catches (not yet in the water, already caught, a
-- champion, a crossing colony).
function Attackers.netSkip(a)
    return Attackers.NET_FREE[a.state] or a.champion or a.type == "mothership" or a.dead
end
-- harmless (the clear): it sinks and sways on, and catches, slows and tears
-- nothing (no frozen effects: tests/test_clear.lua).
function Attackers.updateNet(state, dt, harmless)
    state.netSlow = nil
    if not (state.spec and state.spec.net) then return end
    if harmless and not state.net then return end
    local N, W = Attackers.NET, state.world
    local k = W.scale or 1
    state.netClock = (state.netClock or 0) + dt
    local net = state.net
    if not net then
        if state.netClock < N.AT then return end
        local w, h = (W.right - W.left) * N.WIDE, N.H * k
        local x0 = W.left + w / 2 + state.rng:random() * ((W.right - W.left) - w)
        net = { x0 = x0, x = x0, y = W.top - h, w = w, h = h, t = 0, holes = {}, caught = 0 }
        state.net = net
        B.emit(state, "netdrop", x0, W.top)
    end
    net.t = net.t + dt
    local rest = W.bottom - Attackers.WHALE.FLOOR * k - net.h
    if net.y < rest then net.y = math.min(rest, net.y + N.SINK * k * dt) end
    net.x = math.max(W.left + net.w / 2, math.min(W.right - net.w / 2, net.x0 + math.sin(net.t * 0.4) * N.SWAY * k))
    local x0, x1, y0, y1 = net.x - net.w / 2, net.x + net.w / 2, net.y, net.y + net.h
    for _, a in ipairs(state.aliens) do                 -- (the caught where the net is now, not a frame behind)
        if a.state == "netted" then a.cx, a.cy = net.x + a.netDX, net.y + a.netDY; B.place(a) end
    end
    if harmless then return end
    -- Fish swept up.
    if net.caught < N.CATCH then
        for _, a in ipairs(state.aliens) do
            if not Attackers.netSkip(a) and a.cx > x0 and a.cx < x1 and a.cy > y0 and a.cy < y1 and not inHole(net, a.cx) then
                a.state, a.netDX, a.netDY, a.vx, a.vy = "netted", a.cx - net.x, a.cy - net.y, 0, 0
                net.caught = net.caught + 1
                B.emit(state, "netcatch", a.cx, a.cy)
                if net.caught >= N.CATCH then break end
            end
        end
    end
    -- The creature: slowed inside, unless in a hole; a dash tears one.
    local p = state.player
    local px, py = B.playerCenter(state)
    local inside = px > x0 and px < x1 and py > y0 and py < y1
    if inside and (p.dashTimer or 0) > 0 and not p.netTore then
        p.netTore = true
        local hole = { x = px, half = N.HOLE * k / 2 }
        net.holes[#net.holes + 1] = hole
        for _, a in ipairs(state.aliens) do
            if a.state == "netted" and math.abs(a.cx - hole.x) <= hole.half then
                a.state = a.slot and "returning" or "crawling"
                a.crawl = a.crawl or 100
            end
        end
        B.emit(state, "nettear", px, py)
    elseif inside and (p.dashTimer or 0) <= 0 and not inHole(net, px) then
        state.netSlow = N.SLOW
    end
end
-- The Cold Seep: its columns placed, a dash in one carried up it, and the
-- fish swimming through one slowed.
function Attackers.inSeep(state, x)
    local Sp, W = Attackers.SEEP, state.world
    for _, c in ipairs(state.seeps or {}) do
        if math.abs(x - c.x) <= Sp.WIDTH * (W.scale or 1) / 2 then return c end
    end
    return nil
end
function Attackers.updateSeeps(state, dt)
    local cfg = state.spec and state.spec.seeps
    if not cfg then return end
    local Sp, W = Attackers.SEEP, state.world
    if not state.seeps then
        state.seeps = {}
        for i = 1, cfg.n do
            local u = (i - 0.5) / cfg.n + (state.rng:random() - 0.5) * 0.1
            state.seeps[i] = { x = W.left + (W.right - W.left) * u, phase = state.rng:random() * 10 }
        end
        B.emit(state, "seeps", (W.left + W.right) / 2, W.bottom, { n = cfg.n })
    end
    local p = state.player
    if (p.dashTimer or 0) > 0 and not p.seepRode then
        local px = B.playerCenter(state)
        local c = Attackers.inSeep(state, px)
        if c then
            p.seepRode = true
            p.dashDirX, p.dashDirY = 0, -1
            p.dashDist = p.dashDist * Sp.RIDE
            p.dashSafe = math.max(p.dashSafe or 0, p.dashTimer + Sp.SAFE)
            local _, py = B.playerCenter(state)
            B.emit(state, "seepride", c.x, py)
        end
    end
    for _, a in ipairs(state.aliens) do
        if a.state ~= "formation" and a.state ~= "queued" and Attackers.inSeep(state, a.cx) then
            a.slowT = math.max(a.slowT or 0, 0.1)
        end
    end
end

-- The Sardine Run: the ball's middle drifting, and its fry let in.
function Attackers.updateSardines(state, dt)
    local cfg = state.spec and state.spec.sardines
    if not cfg then return end
    local Sd, W = Attackers.SARDINE, state.world
    local ball = state.baitball
    if not ball then
        ball = { t = 0, phase = state.rng:random() * 6.2831853 }
        state.baitball = ball
    end
    ball.t = ball.t + dt
    local k = W.scale or 1
    ball.x = (W.left + W.right) / 2 + math.sin(ball.phase + ball.t * 0.3) * (W.right - W.left) * Sd.DRIFT
    ball.y = W.zoneTop - cfg.r * Sd.FLAT - 30 * k + math.sin(ball.t * 0.5) * 18 * k
    if not ball.spawned and ball.t >= Sd.AT then
        ball.spawned = true
        local fromX = (state.rng:random() < 0.5) and (W.left - 60) or (W.right + 60)
        for i = 1, cfg.n do
            local e = B.newEnemy(state, "fry", nil)
            e.state = "baitball"
            e.ballA = state.rng:random() * 6.2831853
            e.ballR = cfg.r * math.sqrt(0.12 + 0.88 * state.rng:random())
            e.ballIn = -(i / cfg.n) * 0.9                      -- (one after another)
            e.fromX, e.fromY = fromX, ball.y + (state.rng:random() - 0.5) * cfg.r
            e.cx, e.cy = e.fromX, e.fromY
            B.place(e)
        end
        B.emit(state, "baitball", ball.x, ball.y, { n = cfg.n })
    end
end

-- The Whale Fall: its carcass, its scavengers sent down on its clock, and
-- the creature's bites into it.
function Attackers.updateWhale(state, dt)
    local cfg = state.spec and state.spec.whalefall
    if not cfg then return end
    local Wh, W = Attackers.WHALE, state.world
    if not state.carcass then
        state.carcass = { x = (W.left + W.right) / 2, y = W.bottom - Wh.FLOOR * (W.scale or 1), bites = 0, biteAt = -99, flip = state.rng:random() < 0.5 }
        state.whaleClock = 2.0
    end
    local c = state.carcass
    state.whaleClock = state.whaleClock - dt
    if state.whaleClock <= 0 then
        state.whaleClock = cfg.every * (0.8 + 0.4 * state.rng:random())
        local feeding, ready = 0, {}
        for _, a in ipairs(state.aliens) do
            if a.state == "scavswim" or a.state == "scavenging" then feeding = feeding + 1
            elseif a.state == "formation" and a.slot and not a.para and not a.champion and Wh.FEED_TYPES[a.type] then
                ready[#ready + 1] = a
            end
        end
        if feeding < Wh.FEEDERS and #ready > 0 then
            local e = ready[state.rng:random(#ready)]
            e.state = "scavswim"
            e.feedX = c.x + (state.rng:random() - 0.5) * Wh.W * 0.8
            e.feedY = c.y - Wh.TOP * (0.8 + 0.3 * state.rng:random())
            e.feedT = cfg.feed
        end
    end
    -- The creature's bite: a dash low over the carcass.
    local p = state.player
    if (p.dashTimer or 0) > 0 and c.bites < Wh.BITES and ((state.waveTime or 0) - c.biteAt) >= Wh.GAP then
        local px, py = B.playerCenter(state)
        if math.abs(px - c.x) < Wh.W / 2 and p.y + p.h >= c.y - Wh.TOP - Wh.REACH then
            c.bites, c.biteAt = c.bites + 1, state.waveTime or 0
            if B.spawnPickup then
                for _ = 1, Wh.CHUNK do
                    B.spawnPickup(state, "meat", px + (state.rng:random() - 0.5) * 80, c.y - Wh.TOP)
                end
            end
            B.emit(state, "carcassbite", px, py)
        end
    end
end

-- Between waves: sacs still in flight land and burst, harmless (no frozen
-- effects in the meat collection; tests/test_clear.lua).
-- The Vent Field's vents: their places across the seabed (made on the
-- wave's first tick), the next to go every spec.vents.every s, its rumble,
-- then its eruption (harmless: in the clear, and none start).
function Attackers.updateVents(state, dt, harmless)
    local cfg = state.spec and state.spec.vents
    if not cfg and not state.vents then return end
    local V, W = Attackers.VENT, state.world
    if not state.vents and cfg then
        state.vents = {}
        for i = 1, cfg.n do
            local u = (i - 0.5) / cfg.n + (state.rng:random() - 0.5) * 0.08
            state.vents[i] = { x = W.left + (W.right - W.left) * u, phase = "idle", t = 0 }
        end
        state.ventClock = 1.5
    end
    if not harmless and cfg then
        state.ventClock = (state.ventClock or cfg.every) - dt
        if state.ventClock <= 0 then
            state.ventClock = cfg.every * (0.85 + 0.3 * state.rng:random())
            local idle = {}
            for _, v in ipairs(state.vents) do if v.phase == "idle" then idle[#idle + 1] = v end end
            if #idle > 0 then
                local v = idle[state.rng:random(#idle)]
                v.phase, v.t, v.hit = "rumble", V.RUMBLE, false
                B.emit(state, "ventrumble", v.x, W.bottom)
            end
        end
    end
    for _, v in ipairs(state.vents) do
        if v.phase ~= "idle" then v.t = v.t - dt end
        if v.phase == "rumble" and v.t <= 0 then
            v.phase, v.t = "erupt", V.ERUPT
            B.emit(state, "venterupt", v.x, W.bottom)
        elseif v.phase == "erupt" then
            if not harmless then
                local half = V.WIDTH / 2
                if not v.hit and vulnerable(state) then
                    local px = B.playerCenter(state)
                    if math.abs(px - v.x) < half + playerRadius(state) then
                        v.hit = true
                        B.hurtPlayer(state, { kind = "shot", who = "vent", move = "eruption" })
                    end
                end
                for i = #state.aliens, 1, -1 do
                    local a = state.aliens[i]
                    if a and not a.dead and B.isSolid(a) and math.abs(a.cx - v.x) < half + a.w / 2 and a.maxHp then
                        local k = (a.champion or a.carrier) and V.SCALD / 5 or V.SCALD
                        if B.hurtFish then B.hurtFish(state, a, a.maxHp * k * dt / (a.taken or 1)) end
                    end
                end
            end
            if v.t <= 0 then v.phase, v.t = "idle", 0 end
        elseif v.phase == "rumble" and harmless then
            v.phase, v.t = "idle", 0                               -- (in the clear: none start)
        end
    end
end

-- The rays' charges and their lines of current (harmless: in the clear).
function Attackers.updateRays(state, dt, harmless)
    local R = Attackers.RAY
    state.rayLines = state.rayLines or {}
    if not harmless then
        -- A line: an adult's faster, every one's at the difficulty's shot speed.
        local function fire(e, second)
            local speed = R.SPEED * ((form(e) >= 2) and R.ADULT or 1) * (state.threatRules and state.threatRules.shotSpeed or 1)
            state.rayLines[#state.rayLines + 1] = { y = e.cy + e.h / 2, hit = false, t0 = state.waveTime, speed = speed,
                second = second }
            B.emit(state, "rayfire", e.cx, e.cy)
        end
        for _, e in ipairs(state.aliens) do
            if e.rayT or e.rayAgain then
                if e.state ~= "formation" or e.para or e.dead then
                    e.rayT, e.rayAgain = nil, nil
                elseif e.rayT then
                    e.rayT = e.rayT - dt
                    if e.rayT <= 0 then
                        e.rayT = nil
                        fire(e)
                        if form(e) >= 3 then e.rayAgain = R.SECOND end      -- (an elder: a second line behind)
                    end
                else
                    e.rayAgain = e.rayAgain - dt
                    if e.rayAgain <= 0 then
                        e.rayAgain = nil
                        fire(e, true)
                    end
                end
            end
        end
    end
    local W = state.world
    for i = #state.rayLines, 1, -1 do
        local L = state.rayLines[i]
        L.y = L.y + (L.speed or R.SPEED) * dt
        if not harmless and not L.hit and vulnerable(state) then
            local _, py = B.playerCenter(state)
            if math.abs(py - L.y) < R.WIDTH / 2 + playerRadius(state) then
                L.hit = true
                B.hurtPlayer(state, { kind = "shot", who = "eray", move = "current" })
            end
        end
        if L.y > W.bottom + 40 then table.remove(state.rayLines, i) end
    end
end

function Attackers.settle(state, dt)
    updateLobs(state, dt, true)
    Attackers.updateRays(state, dt, true)                -- (a line runs on out, harmless)
    Attackers.updateVents(state, dt, true)               -- (a column finishes, harmless)
    Attackers.updateNet(state, dt, true)                 -- (a Ghost Net sinks on, harmless)
    state.latchSlow = nil                  -- (the wave's fish are gone: nothing clings)
end

-- The clear's end (hazards.lua dismiss; W67): no sac, line of current or
-- column stands behind the picks. The net, carcass, seeps and vents stay, as
-- the place they are.
function Attackers.dismiss(state)
    state.lobs, state.rayLines = {}, nil
    for _, v in ipairs(state.vents or {}) do v.phase, v.t = "idle", 0 end
end

function Attackers.reset(state)
    state.lobs = {}
    state.lobTimer, state.pulseTimer, state.beamTimer, state.ambushTimer, state.sweepTimer = nil, nil, nil, nil, nil
    state.pilferTimer, state.broodTimer = nil, nil
    state.coilTimer, state.chainJellyTimer, state.mendTimer = nil, nil, nil   -- (the fish built round the dash)
    state.championAt, state.championFor = nil, nil                          -- (champions.lua)
    state.latchSlow = nil
    state.convoySent = nil
    state.rayTimer, state.rayLines = nil, nil
    state.vents, state.ventClock = nil, nil
    state.carcass, state.whaleClock = nil, nil
    state.baitball = nil
    state.seeps = nil
    state.net, state.netClock, state.netSlow = nil, nil, nil
    state.straggleT = nil                              -- (swarm.lua's stragglers)
end

return Attackers
