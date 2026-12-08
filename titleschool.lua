-- Reef Reaper -- the title's school (W83; the owner, 2026-12-08: "have every
-- creature a player has unlocked swimming around on startup and then swim into
-- place at creature select"). Where each unlocked creature is on the title:
-- wandering the main menu's open water, swimming to its roster well when the
-- creature screen opens, and swimming back out. ui_title.lua draws them.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls. Nothing is made once a swimmer is.
--
-- A swimmer: id, index (its place in the order), x, y (its middle), vx, vy,
-- r (how far its body reaches from its middle, any way it faces), and at:
--   "new"     not placed yet (no water or wells measured)
--   "wander"  roaming the water
--   "in"      swimming to its well
--   "settle"  there, its body coming to rest (flat 0 -> 1)
--   "home"    in its well, as the creature screen draws it
--   "out"     swimming from its well back to the water
-- well (0 in open water .. 1 a well's creature) is the size and light it is
-- drawn at; the chosen creature's stays 0 (full size, lit, as it is there).

local School = {}

-- Each creature's cruising speed (px/s), how far it swings about it, and how
-- often (rad/s): the jellyfish goes in pulses.
School.PACE = { spitfin = 88, harpoon_eel = 112, moray = 72, glass_medusa = 48, deepshell = 56, anglerfish = 52 }
School.SWING = { glass_medusa = 0.35 }
School.BEAT = { glass_medusa = 3.4 }
School.PACE_OTHER, School.SWING_OTHER, School.BEAT_OTHER = 70, 0.2, 0.8
School.TURN = 1.6            -- 1/s: the way it is going eases to the way it wants
School.EDGE = 46             -- px from the water's edge where it starts to turn back
School.FLY = 0.45            -- s: a swim to or from a well, and a little more for the distance
School.FLY_PER_PX = 0.0004
School.FLY_MAX = 0.8
School.APPROACH = 70         -- px: it comes up into its well from below, and drops out of it
School.SETTLE = 0.35         -- s in the well before it is still
School.WELL_SCALE = 2 / 3    -- the size of a well's creature (ui.drawRoster)

function School.new(rnd)
    return { list = {}, by = {}, rnd = rnd or math.random, t = 0 }
end

-- The school is the creatures of order that are open ({ [id] = true }; nil:
-- all of them), in order. A creature locked again leaves it.
function School.sync(sc, order, open)
    local n = 0
    for i = 1, #order do
        local id = order[i]
        local s = sc.by[id]
        if open and not open[id] then
            sc.by[id], s = nil, nil
        elseif not s then
            s = { id = id, index = i, x = 0, y = 0, vx = 0, vy = 0, r = 60, at = "new", t = 0,
                dim = 0, flat = 0, other = 1, well = 0, left = 0, phase = sc.rnd() * 6.2831853 }
            sc.by[id] = s
        end
        if s then
            n = n + 1
            sc.list[n] = s
        end
    end
    for i = #sc.list, n + 1, -1 do sc.list[i] = nil end
end

-- Where its middle may be: the water, inset by its reach.
local function bounds(s, w)
    local x0, x1, y0, y1 = w.x0 + s.r, w.x1 - s.r, w.y0 + s.r, w.y1 - s.r
    if x1 < x0 then x0 = (w.x0 + w.x1) / 2; x1 = x0 end
    if y1 < y0 then y0 = (w.y0 + w.y1) / 2; y1 = y0 end
    return x0, x1, y0, y1
end

-- A new place to make for: well off to one side, so it swims long easy lines.
local function retarget(sc, s, w)
    local x0, x1, y0, y1 = bounds(s, w)
    local x = x0 + sc.rnd() * (x1 - x0)
    if math.abs(x - s.x) < (x1 - x0) * 0.25 then x = x0 + x1 - x end
    s.tx, s.ty = x, y0 + sc.rnd() * (y1 - y0)
    s.left = 3 + sc.rnd() * 5
end

local function pace(sc, s)
    local swing = School.SWING[s.id] or School.SWING_OTHER
    local beat = School.BEAT[s.id] or School.BEAT_OTHER
    return (School.PACE[s.id] or School.PACE_OTHER) * (1 + swing * math.sin(sc.t * beat + s.phase))
end

local function wander(sc, s, dt, w)
    local x0, x1, y0, y1 = bounds(s, w)
    s.left = s.left - dt
    local dx, dy = (s.tx or s.x) - s.x, (s.ty or s.y) - s.y
    local d = math.sqrt(dx * dx + dy * dy)
    if s.left <= 0 or d < 40 then
        retarget(sc, s, w)
        dx, dy = s.tx - s.x, s.ty - s.y
        d = math.sqrt(dx * dx + dy * dy)
    end
    local v = pace(sc, s)
    local wx, wy = 0, 0
    if d > 0.01 then wx, wy = dx / d * v, dy / d * v end
    -- They give each other room.
    local list = sc.list
    for i = 1, #list do
        local o = list[i]
        if o ~= s and o.at == "wander" then
            local ex, ey = s.x - o.x, s.y - o.y
            local q, need = ex * ex + ey * ey, s.r + o.r
            if q < need * need and q > 0.01 then
                local e = math.sqrt(q)
                local push = (1 - e / need) * v * 1.8
                wx, wy = wx + ex / e * push, wy + ey / e * push
            end
        end
    end
    -- They turn back before the water's edge...
    local E = School.EDGE
    if s.x - x0 < E and s.vx < 0 then wx = wx + v * (1 - (s.x - x0) / E) end
    if x1 - s.x < E and s.vx > 0 then wx = wx - v * (1 - (x1 - s.x) / E) end
    if s.y - y0 < E and s.vy < 0 then wy = wy + v * 0.6 * (1 - (s.y - y0) / E) end
    if y1 - s.y < E and s.vy > 0 then wy = wy - v * 0.6 * (1 - (y1 - s.y) / E) end
    local k = math.min(1, dt * School.TURN)
    s.vx, s.vy = s.vx + (wx - s.vx) * k, s.vy + (wy - s.vy) * k
    s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
    -- ...and never cross it.
    if s.x < x0 then s.x = x0; s.vx = math.abs(s.vx) elseif s.x > x1 then s.x = x1; s.vx = -math.abs(s.vx) end
    if s.y < y0 then s.y = y0; s.vy = math.abs(s.vy) elseif s.y > y1 then s.y = y1; s.vy = -math.abs(s.vy) end
end

-- Still menus (reduced motion): each holds a place of its own across the water.
local function anchor(s, rank, n, w)
    local x0, x1, y0, y1 = bounds(s, w)
    local x = w.x0 + (w.x1 - w.x0) * (rank - 0.5) / n
    local y = (w.y0 + w.y1) / 2 + ((n > 1) and ((rank % 2 == 0) and 18 or -18) or 0)
    s.x, s.y = math.max(x0, math.min(x1, x)), math.max(y0, math.min(y1, y))
    s.vx, s.vy = 0, 0
end

-- A swim from where it is, going as it is going, to (x3, y3), easing to rest
-- there: a curve that leaves along its way (or down, out of a well) and comes
-- in by (x2, y2).
local function launch(s, at, x1, y1, x2, y2, x3, y3)
    local dx, dy = x3 - s.x, y3 - s.y
    s.at, s.t, s.flat = at, 0, 0
    s.dur = math.min(School.FLY_MAX, School.FLY + math.sqrt(dx * dx + dy * dy) * School.FLY_PER_PX)
    s.x0, s.y0, s.x1, s.y1, s.x2, s.y2, s.x3, s.y3 = s.x, s.y, x1, y1, x2, y2, x3, y3
    s.dim0 = s.dim
end

local function launchIn(s, slot)
    local dx, dy = slot.cx - s.x, slot.cy - s.y
    local lead = (s.at == "wander" or s.at == "out") and 0.25 or 0
    local lx, ly = s.vx * lead, s.vy * lead
    local l, most = math.sqrt(lx * lx + ly * ly), math.sqrt(dx * dx + dy * dy) / 2
    if l > most and l > 0 then lx, ly = lx / l * most, ly / l * most end
    launch(s, "in", s.x + lx, s.y + ly, slot.cx, slot.cy + School.APPROACH, slot.cx, slot.cy)
end

local function launchOut(sc, s, w)
    local x0, x1, y0, y1 = bounds(s, w)
    local x = math.max(x0, math.min(x1, s.x + (sc.rnd() * 2 - 1) * 220))
    local y = y0 + sc.rnd() * (y1 - y0)
    local side = (x >= s.x) and 1 or -1
    launch(s, "out", s.x, s.y + School.APPROACH, x - side * School.APPROACH, y, x, y)
end

-- Along the swim; true once it is there.
local function fly(s, dt)
    s.t = s.t + dt
    local k = math.min(1, s.t / s.dur)
    local u = k + k * k - k * k * k                    -- (starts at the pace it had, ends at rest)
    local m = 1 - u
    local a, b, c, d = m * m * m, 3 * m * m * u, 3 * m * u * u, u * u * u
    local x = a * s.x0 + b * s.x1 + c * s.x2 + d * s.x3
    local y = a * s.y0 + b * s.y1 + c * s.y2 + d * s.y3
    if dt > 0 then s.vx, s.vy = (x - s.x) / dt, (y - s.y) / dt end
    s.x, s.y = x, y
    local e = k * k * (3 - 2 * k)
    if s.at == "in" then s.dim = s.dim0 + (1 - s.dim0) * e else s.dim = s.dim0 * (1 - e) end
    return k >= 1
end

local function home(s, slot)
    s.at, s.x, s.y, s.vx, s.vy, s.dim, s.flat = "home", slot.cx, slot.cy, 0, 0, 1, 1
end

-- One frame. view: "main" (the open water) or "select" (the wells). water:
-- { x0, y0, x1, y1 }, the box no part of a wandering creature leaves. slots:
-- the wells by order index, { cx, cy } each. chosen: the creature picked.
-- still: reduced motion, so no swimming: each is simply where it belongs.
function School.update(sc, dt, view, water, slots, chosen, still)
    sc.t = sc.t + dt
    local list = sc.list
    local ease = math.min(1, dt * 12)
    for i = 1, #list do
        local s = list[i]
        local mine = (s.id == chosen) and 0 or 1
        if s.at == "new" then s.other = mine end
        s.other = s.other + (mine - s.other) * ease
        if view == "select" then
            local slot = slots and slots[s.index]
            if slot then
                if s.at == "new" or s.at == "home" or (still and s.at ~= "home") then
                    home(s, slot)
                elseif s.at == "wander" or s.at == "out" then
                    launchIn(s, slot)
                elseif s.at == "in" then
                    if fly(s, dt) then s.at, s.t, s.vx, s.vy = "settle", 0, 0, 0 end
                elseif s.at == "settle" then
                    s.t = s.t + dt
                    s.flat = math.min(1, s.t / School.SETTLE)
                    if s.flat >= 1 then home(s, slot) end
                end
            end
        elseif water then
            if still then
                s.at, s.dim, s.flat = "wander", 0, 0
                anchor(s, i, #list, water)
            elseif s.at == "new" then
                local x0, x1, y0, y1 = bounds(s, water)
                -- (Spread across the water to begin with, not in a heap.)
                s.x = x0 + (x1 - x0) * (i - 1 + sc.rnd()) / #list
                s.y = y0 + sc.rnd() * (y1 - y0)
                s.at, s.dim, s.flat = "wander", 0, 0
                retarget(sc, s, water)
                local side = (s.tx >= s.x) and 1 or -1
                s.vx, s.vy = side * pace(sc, s), 0
            elseif s.at == "home" or s.at == "in" or s.at == "settle" then
                launchOut(sc, s, water)
            elseif s.at == "out" then
                if fly(s, dt) then
                    local side = (s.x3 >= s.x2) and 1 or -1
                    s.at, s.vx, s.vy = "wander", side * pace(sc, s), 0
                    retarget(sc, s, water)
                end
            else
                wander(sc, s, dt, water)
            end
        end
        s.well = s.dim * s.other
    end
end

return School
