-- Reef Reaper -- drawing between ticks (W85; the owner, 2026-12-08: late
-- game "feels a little stiff", on a monitor of 144 Hz or more). Pure Lua: no
-- LOVE calls.
--
-- main.lua runs the simulation in fixed ticks of 1/120 s. Drawn as the last
-- tick left it, a frame shows motion in whole ticks: at 144 Hz most frames
-- run one tick and every sixth runs none, so the picture stops and starts
-- whatever the frame pacing does (frametime.lua). So each frame is drawn
-- between the last two ticks instead, by the fraction of a tick the
-- accumulator holds (alpha = acc / step): what moves is drawn at
-- prev + (cur - prev) * alpha, up to one tick behind the simulation.
--
--   Interp.capture(s, state)   before a frame's last tick: where each moving
--                              thing is (main.lua's fixed-step loop)
--   Interp.apply(s, state, a)  just before drawing: each thing captured is
--                              moved to its place between the ticks; the
--                              simulation's own values are kept aside
--   Interp.restore(s)          just after: every value put back, exactly
--   Interp.reset(s)            a mode change: nothing blends until the next
--                              capture (everything is drawn where it is)
--
-- Nothing blends that is new since the capture (a spawn: drawn where it is),
-- nor across a jump of more than SNAP in a tick (a teleport, a warp, a wave
-- placing its school). The simulation never sees a blended value: apply and
-- restore bracket the drawing only, and the run save is taken inside a tick
-- (game.lua Game.onCheckpoint). What was captured lives here, keyed by the
-- thing itself in a weak table, never in the run's state. Tests and the bot
-- drive Game.update directly and never come here.
--
-- What blends (TRACKS, CHAINS): the creature, its Jaw and its Acid Jet; the
-- fish; every shot; the pickups; the allies that swim or orbit (thralls,
-- familiars, lures, companions, orbiters, hatchlings, lice, quills, decoys);
-- the boss and the chains of its body, tentacles and arms. Not: particles
-- and the dying (they move per frame already, effects.lua, fx.dying), the
-- camera (its scale glides per frame, fx.viewScale; its origin moves only at
-- a molt), clouds, pools, marks and telegraphs (they stand still or grow in
-- place).
--
-- No garbage a frame: the captured values and the kept-aside ones sit in
-- arrays reused frame to frame.

local Interp = {}

Interp.SNAP = 80     -- world px in one tick: a bigger move is a jump, drawn where it lands
Interp.PIN = nil     -- an alpha for every frame (the benchmark's pixel check: BENCH_SET=interp.PIN=1)

-- What is drawn from a point: where it is in the state (get: the thing, or
-- a list of them with list = true), its two anchor fields, and two more
-- that move with them by the same amount (a fish's box corner with its
-- centre; the Jet's column with its root).
-- (t[a][b][c], nil where a step is missing)
local function at(t, a, b, c)
    t = t and t[a]
    if b then t = t and t[b] end
    if c then t = t and t[c] end
    return t
end
local TRACKS = {
    { get = function(s) return s.player end, kx = "x", ky = "y" },
    { get = function(s) return s.aliens end, list = true, kx = "cx", ky = "cy", fx = "x", fy = "y" },
    { get = function(s) return s.bullets end, list = true, kx = "x", ky = "y" },
    { get = function(s) return s.pickups end, list = true, kx = "x", ky = "y" },
    { get = function(s) return s.jaw end, kx = "x", ky = "y" },
    { get = function(s) return s.jawsExtra end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "shots", "beam") end, kx = "ox", ky = "oy", fx = "x", fy = "bottom" },
    { get = function(s) return s.lures end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "keystone", "thralls") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "familiars", "remora") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "familiars", "pilot") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "familiars", "bait", "fish") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "lures") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "urchin") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(at(s, "cardfx2", "gills"), "polyps", "list") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "eggs") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "lampreys") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "pearls") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "puffer") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "cucumber") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "firefly") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "hare") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "cardfx2", "gills", "cookie") end, kx = "x", ky = "y" },
    { get = function(s) return at(s, "arsenal", "orbit") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "arsenal", "hatch") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "arsenal", "lice") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "arsenal", "quills") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return at(s, "arsenal", "decoys") end, list = true, kx = "x", ky = "y" },
    { get = function(s) return s.boss end, kx = "cx", ky = "cy" },
}
Interp.TRACKS = TRACKS

-- The boss's chains (rig.lua: { n, x = {}, y = {} }): the eel's and the
-- gulper's body, the jellyfish's tentacles, the squid's arms (each part's
-- chain). each(boss, fn, s) calls fn(s, chain) for each.
local function eachChain(b, fn, s)
    if not b then return end
    if b.body then fn(s, b.body) end
    local tents = b.tents
    if tents then for i = 1, #tents do fn(s, tents[i]) end end
    local list = b.list
    if list then
        for i = 1, #list do
            local c = list[i].chain
            if c then fn(s, c) end
        end
    end
end

function Interp.new()
    return {
        slot = setmetatable({}, { __mode = "k" }),   -- thing -> its index in obj/px/py at the last capture
        obj = {}, px = {}, py = {}, n = 0,
        cslot = setmetatable({}, { __mode = "k" }),  -- chain -> its index in cobj/coff/clen
        cobj = {}, coff = {}, clen = {}, cn = 0, cx = {}, cy = {},
        done = {}, gen = 0,                           -- (a thing in two lists is moved once)
        -- kept aside while drawing: a point's fields and values; a chain's points
        ro = {}, rkx = {}, rky = {}, rx = {}, ry = {}, rfx = {}, rfy = {}, rvx = {}, rvy = {}, r = 0,
        rc = {}, rcoff = {}, rcn = 0, sx = {}, sy = {},
        applied = false,
    }
end

local function isNum(v) return type(v) == "number" end

local function capPoint(s, o, kx, ky)
    if type(o) ~= "table" then return end
    local x, y = o[kx], o[ky]
    if not (isNum(x) and isNum(y)) then return end
    local n = s.n + 1
    s.n = n
    s.obj[n], s.px[n], s.py[n] = o, x, y
    s.slot[o] = n
end

local function capChain(s, c)
    local cx, cy, n = c.x, c.y, c.n
    if not (cx and cy and isNum(n)) then return end
    local m = s.cn + 1
    local off = (m > 1) and (s.coff[m - 1] + s.clen[m - 1]) or 0
    s.cn = m
    s.cobj[m], s.coff[m], s.clen[m] = c, off, n
    local X, Y = s.cx, s.cy
    for i = 1, n do X[off + i], Y[off + i] = cx[i], cy[i] end
    s.cslot[c] = m
end

-- Where everything is now (call it before a frame's last tick).
function Interp.capture(s, state)
    local old, oldC = s.n, s.cn
    s.n, s.cn = 0, 0
    for t = 1, #TRACKS do
        local T = TRACKS[t]
        local v = T.get(state)
        if v then
            if T.list then
                for i = 1, #v do capPoint(s, v[i], T.kx, T.ky) end
            else
                capPoint(s, v, T.kx, T.ky)
            end
        end
    end
    eachChain(state.boss, capChain, s)
    -- (what is no longer captured is let go; false, not nil, keeps the array)
    for i = s.n + 1, old do s.obj[i] = false end
    for i = s.cn + 1, oldC do s.cobj[i] = false end
end

-- Nothing blends until the next capture.
function Interp.reset(s)
    Interp.restore(s)
    for i = 1, s.n do s.obj[i] = false end
    for i = 1, s.cn do s.cobj[i] = false end
    s.n, s.cn = 0, 0
end

local SNAP
local function far(dx, dy) return dx > SNAP or dx < -SNAP or dy > SNAP or dy < -SNAP end

local function applyPoint(s, o, kx, ky, fx, fy, a)
    if type(o) ~= "table" then return end
    local i = s.slot[o]
    if not i or i > s.n or s.obj[i] ~= o or s.done[i] == s.gen then return end
    s.done[i] = s.gen
    local x, y = o[kx], o[ky]
    if not (isNum(x) and isNum(y)) then return end
    local px, py = s.px[i], s.py[i]
    local dx, dy = x - px, y - py
    if (dx == 0 and dy == 0) or far(dx, dy) then return end
    local r = s.r + 1
    s.r = r
    s.ro[r], s.rkx[r], s.rky[r], s.rx[r], s.ry[r] = o, kx, ky, x, y
    local ix, iy = x, y
    if a < 1 then ix, iy = px + dx * a, py + dy * a end
    o[kx], o[ky] = ix, iy
    -- (every slot written, false when unused: the arrays stay arrays, not
    -- hashes rebuilt as their holes move frame to frame)
    local vx, vy = fx and o[fx], fy and o[fy]
    if isNum(vx) and isNum(vy) then
        s.rfx[r], s.rfy[r], s.rvx[r], s.rvy[r] = fx, fy, vx, vy
        o[fx], o[fy] = vx + (ix - x), vy + (iy - y)
    else
        s.rfx[r], s.rfy[r], s.rvx[r], s.rvy[r] = false, false, 0, 0
    end
end

local function applyChain(s, c, a)
    local m = s.cslot[c]
    if not m or m > s.cn or s.cobj[m] ~= c then return end
    local n = c.n
    if s.clen[m] ~= n then return end
    local X, Y, off = c.x, c.y, s.coff[m]
    local PX, PY = s.cx, s.cy
    local moved = false
    for i = 1, n do
        local dx, dy = X[i] - PX[off + i], Y[i] - PY[off + i]
        if far(dx, dy) then return end                 -- (a jump anywhere along it: drawn where it is)
        if dx ~= 0 or dy ~= 0 then moved = true end
    end
    if not moved then return end
    local k = s.rcn + 1
    local soff = (k > 1) and (s.rcoff[k - 1] + s.rc[k - 1].n) or 0
    s.rcn = k
    s.rc[k], s.rcoff[k] = c, soff
    local SX, SY = s.sx, s.sy
    for i = 1, n do
        local x, y = X[i], Y[i]
        SX[soff + i], SY[soff + i] = x, y
        if a < 1 then X[i], Y[i] = PX[off + i] + (x - PX[off + i]) * a, PY[off + i] + (y - PY[off + i]) * a end
    end
end

-- Move everything captured to its place a of the way from the capture to
-- now (a in 0..1; 1: where it is). Returns whether anything is kept aside
-- (restore puts it back).
function Interp.apply(s, state, a)
    if s.applied then Interp.restore(s) end
    a = Interp.PIN or a
    if a > 1 then a = 1 elseif a < 0 then a = 0 end
    SNAP = Interp.SNAP
    s.gen = s.gen + 1
    s.r, s.rcn = 0, 0
    if s.n > 0 then
        for t = 1, #TRACKS do
            local T = TRACKS[t]
            local v = T.get(state)
            if v then
                if T.list then
                    for i = 1, #v do applyPoint(s, v[i], T.kx, T.ky, T.fx, T.fy, a) end
                else
                    applyPoint(s, v, T.kx, T.ky, T.fx, T.fy, a)
                end
            end
        end
    end
    if s.cn > 0 then
        local b = state.boss
        if b then
            if b.body then applyChain(s, b.body, a) end
            local tents = b.tents
            if tents then for i = 1, #tents do applyChain(s, tents[i], a) end end
            local list = b.list
            if list then
                for i = 1, #list do
                    local c = list[i].chain
                    if c then applyChain(s, c, a) end
                end
            end
        end
    end
    s.applied = s.r > 0 or s.rcn > 0
    return s.applied
end

-- Every value apply moved, put back exactly as the simulation left it.
function Interp.restore(s)
    if not s.applied then return end
    for r = s.r, 1, -1 do
        local o = s.ro[r]
        o[s.rkx[r]], o[s.rky[r]] = s.rx[r], s.ry[r]
        local fx = s.rfx[r]
        if fx then o[fx], o[s.rfy[r]] = s.rvx[r], s.rvy[r] end
        s.ro[r] = false
    end
    for k = s.rcn, 1, -1 do
        local c, off = s.rc[k], s.rcoff[k]
        local X, Y, SX, SY = c.x, c.y, s.sx, s.sy
        for i = 1, c.n do X[i], Y[i] = SX[off + i], SY[off + i] end
        s.rc[k] = false
    end
    s.r, s.rcn = 0, 0
    s.applied = false
end

return Interp
