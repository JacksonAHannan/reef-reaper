-- Reef Reaper -- chains for the big bosses' moving parts (the boss rework,
-- 2026-11-30: a jellyfish whose tentacles whip, a gulping eel, a giant
-- squid). Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A chain is n points, len px apart, from a root (point 1) to a tip:
--   Rig.chain(n, len, x, y, angle)     a straight chain from (x, y) along angle
--   Rig.follow(c, x, y)                the root goes to (x, y); each point
--                                       trails the one before (an eel's body)
--   Rig.swing(c, dt, x, y, angle, pose, k, damp)
--                                       the root is pinned at (x, y) pointing
--                                       along angle; each joint turns on a
--                                       damped spring toward its bend in pose
--                                       (radians, joint by joint, nil for
--                                       straight), stiffness k (0 to 1),
--                                       damp near 1 floppier; the tip's
--                                       spring is softer, so it lags and then
--                                       catches up: a sudden turn cracks
--                                       through the chain like a whip
--   Rig.tipSpeed(c, dt)                px/s the tip moved this step
--   Rig.hits(c, x, y, w, h, radius)    whether a box touches the chain, each
--                                       segment a capsule radius px thick
--                                       (radius a number, or a function of
--                                       the segment's index)
-- Angles are radians, 0 along +x, turning toward +y (the screen's down).

local Rig = {}

function Rig.chain(n, len, x, y, angle)
    local c = { n = n, len = len, x = {}, y = {}, px = {}, py = {} }
    local dx, dy = math.cos(angle or 0) * len, math.sin(angle or 0) * len
    for i = 1, n do
        c.x[i], c.y[i] = x + dx * (i - 1), y + dy * (i - 1)
        c.px[i], c.py[i] = c.x[i], c.y[i]
    end
    return c
end

-- Keep point i at len from point i - 1, moving only point i.
local function pull(c, i)
    local dx, dy = c.x[i] - c.x[i - 1], c.y[i] - c.y[i - 1]
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1e-9 then dx, dy, d = 0, 1, 1 end
    c.x[i], c.y[i] = c.x[i - 1] + dx / d * c.len, c.y[i - 1] + dy / d * c.len
end

function Rig.follow(c, x, y)
    for i = 1, c.n do c.px[i], c.py[i] = c.x[i], c.y[i] end
    c.x[1], c.y[1] = x, y
    for i = 2, c.n do pull(c, i) end
end

local function wrap(a)
    return (a + math.pi) % (2 * math.pi) - math.pi
end

Rig.STIFF = 900        -- k = 1: a joint's spring, rad/s^2 per rad of error at the root
Rig.TIP_SOFT = 0.6     -- the tip's spring is this much softer than the root's (it lags: a whip)

-- Each segment i has an angle a[i] and a turning speed w[i], and aims at the
-- root's angle plus the bends up to it (pose[1] .. pose[i]) on its own damped
-- spring (semi-implicit Euler: stable at the game's tick). The springs soften
-- toward the tip, so when the root sweeps the tip trails, and when the root
-- stops the tip carries on past and snaps back: the crack. (Aiming each at
-- the one before's current angle instead piles the lag up joint by joint:
-- a 23-joint whip trailed its root by over a second and never straightened.)
-- The points are then laid from the root at exactly len apart.
function Rig.swing(c, dt, x, y, angle, pose, k, damp)
    k, damp = k or 0.35, damp or 0.9
    local n = c.n
    if not c.a then
        c.a, c.w = {}, {}
        for i = 1, n - 1 do
            c.a[i] = math.atan2(c.y[i + 1] - c.y[i], c.x[i + 1] - c.x[i])
            c.w[i] = 0
        end
    end
    local zeta = math.max(0.05, (1 - damp) * 4)       -- damp 0.9: 0.4, a little overshoot
    local target = angle
    for i = 1, n - 1 do
        target = target + ((pose and pose[i]) or 0)
        local stiff = Rig.STIFF * k * (1 - Rig.TIP_SOFT * (i - 1) / math.max(1, n - 2))
        local err = (target - c.a[i] + math.pi) % (2 * math.pi) - math.pi
        local acc = stiff * err - 2 * zeta * math.sqrt(stiff) * c.w[i]
        c.w[i] = c.w[i] + acc * dt
        c.a[i] = c.a[i] + c.w[i] * dt
    end
    for i = 1, n do c.px[i], c.py[i] = c.x[i], c.y[i] end
    c.x[1], c.y[1] = x, y
    for i = 1, n - 1 do
        c.x[i + 1] = c.x[i] + math.cos(c.a[i]) * c.len
        c.y[i + 1] = c.y[i] + math.sin(c.a[i]) * c.len
    end
end

function Rig.tipSpeed(c, dt)
    local n = c.n
    local dx, dy = c.x[n] - c.px[n], c.y[n] - c.py[n]
    return math.sqrt(dx * dx + dy * dy) / math.max(dt, 1e-9)
end

-- Squared distance from (qx, qy) to the segment (ax, ay)-(bx, by).
local function segDist2(qx, qy, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local u = len2 > 0 and math.max(0, math.min(1, ((qx - ax) * dx + (qy - ay) * dy) / len2)) or 0
    local ex, ey = ax + dx * u - qx, ay + dy * u - qy
    return ex * ex + ey * ey
end
Rig.segDist2 = segDist2

-- Whether segments (ax, ay)-(bx, by) and (cx, cy)-(dx, dy) cross.
local function cross(ax, ay, bx, by, cx, cy, dx, dy)
    local function side(px, py, qx, qy, rx, ry) return (qx - px) * (ry - py) - (qy - py) * (rx - px) end
    local d1, d2 = side(cx, cy, dx, dy, ax, ay), side(cx, cy, dx, dy, bx, by)
    local d3, d4 = side(ax, ay, bx, by, cx, cy), side(ax, ay, bx, by, dx, dy)
    return ((d1 > 0) ~= (d2 > 0)) and ((d3 > 0) ~= (d4 > 0))
end

-- Squared distance from segment (ax, ay)-(bx, by) to the box (0 if they touch).
local function segBoxDist2(ax, ay, bx, by, x, y, w, h)
    local function inside(px, py) return px >= x and px <= x + w and py >= y and py <= y + h end
    if inside(ax, ay) or inside(bx, by) then return 0 end
    local X, Y = { x, x + w, x + w, x }, { y, y, y + h, y + h }
    for k = 1, 4 do
        local k2 = k % 4 + 1
        if cross(ax, ay, bx, by, X[k], Y[k], X[k2], Y[k2]) then return 0 end
    end
    local best = math.huge
    for k = 1, 4 do best = math.min(best, segDist2(X[k], Y[k], ax, ay, bx, by)) end
    for _, p in ipairs({ { ax, ay }, { bx, by } }) do
        local qx, qy = math.max(x, math.min(x + w, p[1])), math.max(y, math.min(y + h, p[2]))
        best = math.min(best, (qx - p[1]) ^ 2 + (qy - p[2]) ^ 2)
    end
    return best
end
Rig.segBoxDist2 = segBoxDist2

-- The first segment (its index) whose capsule touches the box, or nil.
function Rig.hits(c, x, y, w, h, radius)
    for i = 1, c.n - 1 do
        local r = (type(radius) == "function") and radius(i) or radius
        if segBoxDist2(c.x[i], c.y[i], c.x[i + 1], c.y[i + 1], x, y, w, h) <= r * r then return i end
    end
    return nil
end

return Rig
