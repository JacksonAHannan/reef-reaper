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

local Attackers = {}

Attackers.LOB = { FLIGHT = 1.0, FUSE = 0.35, R = 58, LIVE = 3, RING = 6, RING_SPEED = 0.55, LEAD = 140, ARC = 120 }
Attackers.PULSE = { WINDUP = 0.7, SPOKES = 8, ADULT_SPOKES = 10, SPEED = 0.5, SECOND = 0.45 }
Attackers.BEAM = { CHARGE = 1.0, LOCK = 0.3, SWEEP = math.rad(70), ADULT_SWEEP = math.rad(90), TIME = 1.1,
                   WIDTH = 16, LEN = 1600 }
Attackers.AMBUSH = { RISE = 420, TELL = 1.0, ELDER_TELL = 0.8, TRACK = 0.6, STRIKE = 0.3, EXPOSED = 1.0 }
Attackers.SWEEP = { WINDUP = 0.6, SPEED = 400, GAP = 2 }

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

local function playerRadius(state) return state.player.w * 0.35 end

-- Due when its timer runs out, then rewound to about `mean` s.
local function due(state, key, mean, dt)
    if not mean then return false end
    state[key] = (state[key] or mean) - dt
    if state[key] > 0 then return false end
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
        if l.t >= L.FLIGHT + L.FUSE then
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
        if e then throw(state, e) end
    end
    if due(state, "pulseTimer", spec.pulse, dt) then
        local e = pick(state, inFormation, "pulsejelly", function(a) return not a.pulseT and not a.secondRing end)
        if e then
            e.pulseT = Attackers.PULSE.WINDUP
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
            B.emit(state, "beamcharge", e.cx, e.cy)
        end
    end
    if due(state, "ambushTimer", spec.ambush, dt)
       and not any(state, function(a) return a.state == "rising" or a.state == "lurking" or a.state == "ambushstrike" end) then
        local e = pick(state, inFormation, "shadowfin")
        if e then
            e.state, e.vx, e.vy = "rising", 0, -Attackers.AMBUSH.RISE
            B.emit(state, "ambushrise", e.cx, e.cy)
        end
    end
    if due(state, "sweepTimer", spec.sweep, dt) then Attackers.sweep(state, inFormation) end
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
            e.tell = ((e.form or 1) >= 3) and A.ELDER_TELL or A.TELL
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
    end
    return false
end

-- ---------------------------------------------------------------------------
-- Each tick of a wave (hazards.lua): the sacs in flight, and the Pulse
-- Jellies' and Torchfins' attacks from their slots.
-- ---------------------------------------------------------------------------
function Attackers.update(state, dt)
    updateLobs(state, dt, false)
    for _, a in ipairs(state.aliens) do
        if a.type == "pulsejelly" then updatePulse(state, a, dt)
        elseif a.type == "torchfin" then updateBeam(state, a, dt) end
    end
end

-- Between waves: sacs still in flight land and burst, harmless (no frozen
-- effects in the meat collection; tests/test_clear.lua).
function Attackers.settle(state, dt)
    updateLobs(state, dt, true)
end

function Attackers.reset(state)
    state.lobs = {}
    state.lobTimer, state.pulseTimer, state.beamTimer, state.ambushTimer, state.sweepTimer = nil, nil, nil, nil, nil
end

return Attackers
