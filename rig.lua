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
--                                       along angle; each joint springs toward
--                                       its bend in pose (radians, joint by
--                                       joint, nil for straight) with stiffness
--                                       k, the rest swinging freely (verlet),
--                                       so a sudden change of pose cracks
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

-- (It steps at the game's fixed tick; dt is for the caller's bookkeeping.)
function Rig.swing(c, dt, x, y, angle, pose, k, damp)
    k, damp = k or 0.35, damp or 0.9
    -- Verlet: each free point carries on with its own motion, damped.
    for i = 2, c.n do
        local x0, y0 = c.x[i], c.y[i]
        c.x[i] = x0 + (x0 - c.px[i]) * damp
        c.y[i] = y0 + (y0 - c.py[i]) * damp
        c.px[i], c.py[i] = x0, y0
    end
    c.px[1], c.py[1] = c.x[1], c.y[1]
    c.x[1], c.y[1] = x, y
    -- Root to tip, each segment turns part of the way (k) toward its bend
    -- from the segment before it, and keeps its length: a change of pose
    -- reaches the tip a little later, and the swinging points overshoot.
    local prev = angle
    for i = 2, c.n do
        local cur = math.atan2(c.y[i] - c.y[i - 1], c.x[i] - c.x[i - 1])
        local a = cur + wrap(prev + ((pose and pose[i - 1]) or 0) - cur) * k
        c.x[i], c.y[i] = c.x[i - 1] + math.cos(a) * c.len, c.y[i - 1] + math.sin(a) * c.len
        prev = a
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

function Rig.hits(c, x, y, w, h, radius)
    for i = 1, c.n - 1 do
        local r = (type(radius) == "function") and radius(i) or radius
        -- The box's nearest point to the segment's middle, then the capsule.
        local mx, my = (c.x[i] + c.x[i + 1]) / 2, (c.y[i] + c.y[i + 1]) / 2
        local qx, qy = math.max(x, math.min(x + w, mx)), math.max(y, math.min(y + h, my))
        if segDist2(qx, qy, c.x[i], c.y[i], c.x[i + 1], c.y[i + 1]) <= r * r then return i end
        -- (A box straddling the segment away from its middle.)
        for _, p in ipairs({ { c.x[i], c.y[i] }, { c.x[i + 1], c.y[i + 1] } }) do
            local px, py = math.max(x, math.min(x + w, p[1])), math.max(y, math.min(y + h, p[2]))
            if segDist2(px, py, c.x[i], c.y[i], c.x[i + 1], c.y[i + 1]) <= r * r then return i end
        end
    end
    return nil
end

return Rig
