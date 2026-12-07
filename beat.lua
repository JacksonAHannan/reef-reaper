-- Reef Reaper -- the beat: volleys and turns in the structured waves (W55;
-- the owner, 2026-12-07, after playtests: "the attack patterns for later
-- waves should be more structured"; the later waves "feel arbitrary, like
-- you're just dashing around waiting for enemies to die"; what most causes
-- it, their pick: "too much chaos to read"). Pure Lua: no LOVE calls.
--
-- From Waves.STRUCTURED (wave 5) on, and through endless, a wave's spec
-- carries a beat (waves.lua: spec.beat). On it:
--   * Volleys on a beat. The formation no longer shoots fish by fish on a
--     random timer: every spec.beat.every s one group of it fires together,
--     the groups taking turns (the top, the walls, a ring or a ball, a
--     Conga's heads). Each volley is told TELL s ahead by an aim line from
--     every fish that will fire (the sniper's telegraph: fx_enemies.lua
--     draws any fish's a.charge and a.aimX) and leaves a gap to swim
--     through:
--       top    straight down, a pair of pellets a column, in one of two
--              patterns in turn: "gap", every column but GAP side by side,
--              the gap moving STEP columns a volley and turning at the
--              edges (a lane that sweeps the water); "half", one half of
--              the columns, the other half the next time (lanes in turn).
--              Battle Lines (spec.volleyRows) fire a line at a time, the
--              front row first.
--       walls  straight across from both walls at once, a pair a row, but
--              GAP rows side by side (the same height on both): be level
--              with the gap, or dash.
--       ring   in at the ring's middle, but an arc of ARC (the next one a
--              quarter turn and more round): swim out through it.
--       ball   out from the ball, but an arc of ARC.
--       conga  every chain's head at the creature, aimed as its line is
--              drawn: move off the lines.
--   * Turns. One special attack on the stage at a time (a sac, a ring, a
--     beam, an ambush, a sweep, a ray, a chain, a coil, a mine, a hook, a
--     sniper's charge): another waits until STAGE s after it began, and
--     none begins in the LEAD s before a volley or while one is told. At
--     most SCHOOLS diving schools out at once, each from the other half of
--     the formation than the last; a diving fish no longer shoots on its
--     own (the volleys are the formation's fire; an elder lancer's wake, a trail
-- where it swam, stays).
-- Before wave 5 (spec.beat nil) every fish shoots as it always has.

local Beat = {}

Beat.ON = true                  -- (the tests of a wave's own fish play it off the beat: tests/helpers.lua)

Beat.TELL = 0.9                 -- s of aim lines before a volley
Beat.SPEED = 1.0                -- a volley's pellets, x a pellet's speed
Beat.EVERY = 2.4                -- s between volleys at wave 5 ...
Beat.FASTER = 0.97              -- ... x this a wave after ...
Beat.FLOOR = 1.6                -- ... never under this
Beat.GAP = 2                    -- columns (the top) or rows (the walls) left silent
Beat.STEP = 3                   -- columns the top's gap moves a volley
Beat.ARC = math.rad(80)         -- a ring's or a ball's silent arc
Beat.PAIR = 27                  -- px between a pair's two pellets: half a column, so a curtain has no slot to slip through
Beat.MIN = 3                    -- shooters a group needs to fire
Beat.STAGE = 1.2                -- s a special attack holds the stage
Beat.LEAD = 0.5                 -- s before a volley no special begins
Beat.SCHOOLS = 5                -- diving schools out at once (3: waves ~15% longer, the auto-aim starved; lab chaos, W55)
Beat.GROUPS = { "top", "walls", "ring", "ball", "conga" }
Beat.PATTERNS = { "gap", "half" }

-- From swarm.lua (Beat.bind): fireAlien, emit, countAlienBullets,
-- maxAlienBullets, playerCenter, ENEMY_TYPES, PELLET_SPEED.
local B = {}
function Beat.bind(t)
    for k, v in pairs(t) do B[k] = v end
end

-- The volleys' clock at wave n: s between volleys.
function Beat.every(n)
    return math.max(Beat.FLOOR, Beat.EVERY * Beat.FASTER ^ math.max(0, (n or 5) - 5))
end

-- Whether the wave plays on the beat.
function Beat.on(state)
    return state.spec ~= nil and state.spec.beat ~= nil
end

-- The stage: whether a special attack must wait its turn now.
function Beat.busy(state)
    if not Beat.on(state) then return false end
    local now = state.waveTime or 0
    if (state.stageUntil or -1) > now then return true end
    local b = state.beat
    return b ~= nil and b.timer ~= nil and b.timer <= Beat.LEAD
end

-- A special attack takes the stage (s, STAGE by default).
function Beat.claim(state, s)
    if not Beat.on(state) then return end
    state.stageUntil = math.max(state.stageUntil or -1, (state.waveTime or 0) + (s or Beat.STAGE))
end

-- Whether a dive may go out now (at most SCHOOLS schools diving), and the
-- side of the formation the next one leaves from (-1 left, 1 right; nil:
-- either).
function Beat.schoolsOut(state)
    local seen, n = {}, 0
    for _, a in ipairs(state.aliens) do
        if (a.state == "windup" or a.state == "diving") and a.school and not seen[a.school] then
            seen[a.school], n = true, n + 1
        end
    end
    return n
end
function Beat.mayDive(state)
    if not Beat.on(state) then return true end
    return Beat.schoolsOut(state) < Beat.SCHOOLS
end
function Beat.nextSide(state)
    return state.beat and state.beat.lastSide and -state.beat.lastSide or nil
end
function Beat.dived(state, leader)
    if not Beat.on(state) then return end
    state.beat = state.beat or {}
    state.beat.lastSide = (leader.cx < (state.formation and state.formation.cx or leader.cx)) and -1 or 1
end

-- A fish that can fire in a volley now.
local BUSY = { "charge", "pulseT", "secondRing", "beamT", "sweep", "rayT", "rayAgain", "swellT", "recoil" }
local function ready(a)
    if a.dead or a.para or a.champion or a.volley then return false end
    for _, k in ipairs(BUSY) do if a[k] then return false end end
    return true
end
local function shoots(a) return ((B.ENEMY_TYPES[a.type] or {}).fireWeight or 0) > 0 end

-- The groups now: each a list of its shooters.
local function colKey(slot)
    local pitch = require("waves").COL_PITCH
    return math.floor(slot.x0 / pitch + 0.5)
end

local function topVolley(state, list, b)
    -- Its columns (by place), each a shooter: the front-most one that fires,
    -- or (Battle Lines) the row whose turn it is.
    local spec = state.spec
    -- A Battle Lines line is its slots' line; the rows that only make up its
    -- numbers (Waves.parity's support, no line) fire together as line 0, last.
    local cols, keys, rows = {}, {}, {}
    local function lineOf(s) return spec.volleyRows and (s.line or 0) or s.row end
    for _, a in ipairs(list) do
        if a.slot.zone == "top" and shoots(a) then
            local r = lineOf(a.slot)
            rows[r] = rows[r] or {}
            rows[r][colKey(a.slot)] = true
        end
    end
    local row
    if spec.volleyRows then
        local order = {}
        for r, ks in pairs(rows) do
            local n = 0
            for _ in pairs(ks) do n = n + 1 end
            if n >= Beat.MIN then order[#order + 1] = r end            -- (a line too thin to fire is passed over)
        end
        table.sort(order, function(x, y) return x > y end)            -- (the front row first)
        if #order == 0 then return nil end
        b.row = ((b.row or 0) % #order) + 1
        row = order[b.row]
    end
    for _, a in ipairs(list) do
        local s = a.slot
        if s.zone == "top" and shoots(a) and (not row or lineOf(s) == row) then
            local k = colKey(s)
            if not cols[k] or s.y0 > cols[k].slot.y0 then
                if not cols[k] then keys[#keys + 1] = k end
                cols[k] = a
            end
        end
    end
    if #keys < Beat.MIN then return nil end
    table.sort(keys)
    local lo, hi = keys[1], keys[#keys]
    b.pattern = ((b.pattern or 0) % #(spec.beat.patterns or Beat.PATTERNS)) + 1
    local pattern = (spec.beat.patterns or Beat.PATTERNS)[b.pattern]
    local out, open = {}, {}
    if pattern == "half" then
        b.half = -(b.half or (state.rng:random(2) == 1 and 1 or -1))
        local mid = (lo + hi) / 2
        for _, k in ipairs(keys) do
            if (b.half < 0 and k <= mid) or (b.half > 0 and k > mid) then out[#out + 1] = cols[k] else open[#open + 1] = k end
        end
        b.open = open
    else
        -- The gap: GAP columns side by side, STEP further each volley, turning at the edges.
        local span = hi - lo - Beat.GAP + 1
        if not b.gap then
            b.gap, b.dir = math.floor(state.rng:random() * math.max(1, span + 1)), (state.rng:random(2) == 1) and 1 or -1
        else
            b.gap = b.gap + b.dir * Beat.STEP
            if b.gap > span then b.gap, b.dir = math.max(0, 2 * span - b.gap), -1 end
            if b.gap < 0 then b.gap, b.dir = math.min(span, -b.gap), 1 end
        end
        local g0 = lo + b.gap
        for _, k in ipairs(keys) do
            if k >= g0 and k < g0 + Beat.GAP then open[#open + 1] = k else out[#out + 1] = cols[k] end
        end
        b.open = open
    end
    for _, a in ipairs(out) do a.volley = { dx = 0, dy = 1, pair = true } end
    return out, pattern
end

local function wallVolley(state, list, b)
    -- Each wall's rows, the inmost fish of each that fires; both walls'
    -- rows but the gap's.
    local rows, most = {}, 0
    for _, a in ipairs(list) do
        local s = a.slot
        if (s.zone == "left" or s.zone == "right") and shoots(a) then
            rows[s.zone] = rows[s.zone] or {}
            local cur = rows[s.zone][s.row]
            if not cur or s.col > cur.slot.col then rows[s.zone][s.row] = a end
            most = math.max(most, s.rows or s.row)
        end
    end
    if most < Beat.GAP + 1 then return nil end
    local span = most - Beat.GAP + 1
    if not b.wallGap then
        b.wallGap, b.wallDir = state.rng:random(span), 1
    else
        b.wallGap = b.wallGap + b.wallDir * Beat.GAP
        if b.wallGap > span then b.wallGap, b.wallDir = math.max(1, 2 * span - b.wallGap), -1 end
        if b.wallGap < 1 then b.wallGap, b.wallDir = math.min(span, 2 - b.wallGap), 1 end
    end
    local out = {}
    for zone, byRow in pairs(rows) do
        local dir = (zone == "left") and 1 or -1
        for r, a in pairs(byRow) do
            if r < b.wallGap or r >= b.wallGap + Beat.GAP then
                a.volley = { dx = dir, dy = 0, pair = true }
                out[#out + 1] = a
            end
        end
    end
    if #out < Beat.MIN then
        for _, a in ipairs(out) do a.volley = nil end
        return nil
    end
    return out
end

-- A ring's or a ball's: every fish of the shape but the silent arc; in at
-- its middle (a ring) or out from it (a ball).
local function roundVolley(state, list, b, zone)
    local f, W = state.formation, state.world
    local mx, my
    if zone == "ring" then
        mx, my = f.rx or f.cx, f.ry or W.formationTop
    else
        mx, my = f.cx, W.top + (W.zoneBottom - W.top) * require("swarm").BALL.AT
    end
    b.arc = ((b.arc or state.rng:random() * 2 * math.pi) + math.pi / 2 + Beat.ARC) % (2 * math.pi)
    local out = {}
    for _, a in ipairs(list) do
        if a.slot.zone == zone and shoots(a) then
            local ang = math.atan2(a.cy - my, a.cx - mx)
            local d = (ang - b.arc + math.pi) % (2 * math.pi) - math.pi
            if math.abs(d) > Beat.ARC / 2 then
                a.volley = { at = zone, out = zone == "ball" }
                out[#out + 1] = a
            end
        end
    end
    if #out < Beat.MIN then
        for _, a in ipairs(out) do a.volley = nil end
        return nil
    end
    return out
end

-- A Conga's heads: each at the creature, its aim held from the tell.
local function congaVolley(state)
    local px, py = B.playerCenter(state)
    local out = {}
    for _, a in ipairs(state.aliens) do
        if a.state == "conga" and not a.pred and ready(a) then
            local W = state.world
            if a.cx > W.left and a.cx < W.right and a.cy > W.top then
                a.volley = { aimX = px, aimY = py }
                out[#out + 1] = a
            end
        end
    end
    if #out == 0 then return nil end
    return out
end

-- Where a volley fish fires: its direction now (a unit vector).
local function aimOf(state, a)
    local v = a.volley
    if v.aimX then
        local dx, dy = v.aimX - a.cx, v.aimY - a.cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 1e-6 then return 0, 1 end
        return dx / d, dy / d
    end
    if v.at then
        local f, W = state.formation, state.world
        local mx, my
        if v.at == "ring" then mx, my = f.rx or f.cx, f.ry or W.formationTop
        else mx, my = f.cx, W.top + (W.zoneBottom - W.top) * require("swarm").BALL.AT end
        local dx, dy = mx - a.cx, my - a.cy
        if v.out then dx, dy = -dx, -dy end
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 1e-6 then return 0, 1 end
        return dx / d, dy / d
    end
    return v.dx, v.dy
end

-- The beat (swarm.lua directSwarm, in place of the formation's own fire):
-- when it comes, the next group in turn that has shooters is told.
function Beat.update(state, dt, inFormation)
    local spec = state.spec
    local b = state.beat
    if not b or b.wave ~= state.wave then
        b = { wave = state.wave, timer = spec.beat.every * 0.6 + 1.0, group = 0 }
        state.beat = b
    end
    b.timer = b.timer - dt
    if b.timer > 0 then return end
    if (state.stageUntil or -1) > (state.waveTime or 0) then return end      -- (a special's turn: the volley waits)
    local list = {}
    for _, a in ipairs(inFormation) do
        if a.slot and ready(a) then list[#list + 1] = a end
    end
    local shooters, pattern, group
    for i = 1, #Beat.GROUPS do
        local g = Beat.GROUPS[(b.group + i - 1) % #Beat.GROUPS + 1]
        if g == "top" then shooters, pattern = topVolley(state, list, b)
        elseif g == "walls" then shooters = wallVolley(state, list, b)
        elseif g == "ring" or g == "ball" then shooters = roundVolley(state, list, b, g)
        else shooters = congaVolley(state) end
        if shooters then
            b.group = (b.group + i - 1) % #Beat.GROUPS + 1
            group = g
            break
        end
    end
    b.timer = spec.beat.every
    if not shooters then return end
    local mx, my = 0, 0
    for _, a in ipairs(shooters) do
        local dx, dy = aimOf(state, a)
        a.volley.state = a.state
        a.charge, a.chargeTotal = Beat.TELL, Beat.TELL
        a.aimX, a.aimY = a.cx + dx * 100, a.cy + dy * 100
        mx, my = mx + a.cx / #shooters, my + a.cy / #shooters
    end
    b.last = { group = group, pattern = pattern, n = #shooters, open = b.open, at = state.waveTime }
    Beat.claim(state, Beat.TELL + 0.3)
    B.emit(state, "snipercharge", mx, my, { volley = group, n = #shooters })   -- (one cue a volley: the sniper's)
end

-- A volley fish each tick (swarm.lua updateEnemy): its aim line follows
-- where it will fire; when the tell is out, it fires. One that left its
-- place (or its chain's head) meanwhile fires nothing.
function Beat.tick(state, a, dt)
    local v = a.volley
    if a.state ~= v.state or a.para then
        a.volley, a.charge, a.chargeTotal = nil, nil, nil
        return
    end
    local dx, dy = aimOf(state, a)
    a.aimX, a.aimY = a.cx + dx * 100, a.cy + dy * 100
    a.charge = (a.charge or 0) - dt
    if a.charge > 0 then return end
    a.volley, a.charge, a.chargeTotal = nil, nil, nil
    if B.countAlienBullets(state) >= 2 * B.maxAlienBullets(state) then return end    -- (only a ceiling)
    local speed = B.PELLET_SPEED * Beat.SPEED
    local x, y = a.cx + dx * a.w / 2, a.cy + dy * a.h / 2
    if v.pair then
        local ox, oy = -dy * Beat.PAIR / 2, dx * Beat.PAIR / 2      -- (side by side, across its way)
        for _, s in ipairs({ -1, 1 }) do
            local sx, sy = x + ox * s, y + oy * s
            B.fireAlien(state, sx, sy, sx + dx * 100, sy + dy * 100, speed, nil, a.type, a)
        end
    else
        B.fireAlien(state, x, y, x + dx * 100, y + dy * 100, speed, nil, a.type, a)
    end
end

-- A new wave: the beat starts over.
function Beat.reset(state)
    state.beat, state.stageUntil = nil, nil
end

return Beat
