-- Reef Reaper -- procedural swimming: a creature's spine and body wave.
-- Pure Lua (no LOVE calls); main.lua steps a spine per swimmer and draws
-- the creature's sprite bent along it. See research/swim-animation.md.
--
-- The spine is argonautcode's follow-the-leader chain (animal-proc-anim):
-- the head joint is placed and aimed; each following joint sits exactly one
-- link behind its parent, and the bend between neighbouring links is
-- clamped. Turning the head then bends the body into a C that unwinds
-- behind it. On top, at draw time only, a travelling wave
-- off(s) = A(s) * L * sin(2*pi*s/lambda - phase) runs head to tail (s = 0 at
-- the head, 1 at the tail), so a fish swims even when it holds still.
--
-- Angles are standard math angles (atan2(dy, dx)); a creature facing up the
-- screen has angle -pi/2. ang[i] is the direction segment i faces (toward
-- the head).

local Swim = {}

local PI, TWO_PI = math.pi, 2 * math.pi

-- An angle wrapped into (-pi, pi].
function Swim.wrap(a)
    a = (a + PI) % TWO_PI - PI
    if a == -PI then a = PI end
    return a
end

-- cur turned toward target by at most step radians.
function Swim.turnToward(cur, target, step)
    local d = Swim.wrap(target - cur)
    if d > step then d = step elseif d < -step then d = -step end
    return cur + d
end

-- A straight spine of n joints, link apart, its head at (x, y) facing ang.
function Swim.new(n, link, maxBend, x, y, ang)
    local c = { n = n, link = link, maxBend = maxBend, x = {}, y = {}, ang = {}, phase = 0 }
    local fx, fy = math.cos(ang), math.sin(ang)
    for i = 1, n do
        c.x[i] = x - fx * link * (i - 1)
        c.y[i] = y - fy * link * (i - 1)
        c.ang[i] = ang
    end
    return c
end

-- Place the head at (hx, hy) facing ang and drag the body after it. Each
-- link keeps its length and bends at most maxBend from its parent; with
-- straighten > 0 the bends also relax toward straight at that rate (1/s),
-- so a fish at rest settles instead of staying curled.
function Swim.resolve(c, hx, hy, ang, dt, straighten)
    local xs, ys, as = c.x, c.y, c.ang
    xs[1], ys[1], as[1] = hx, hy, ang
    local relax = 1 - math.min(1, (straighten or 0) * (dt or 0))
    local link, lim = c.link, c.maxBend
    for i = 2, c.n do
        local parent = as[i - 1]
        local a = math.atan2(ys[i - 1] - ys[i], xs[i - 1] - xs[i])
        local d = Swim.wrap(a - parent) * relax
        if d > lim then d = lim elseif d < -lim then d = -lim end
        a = parent + d
        as[i] = a
        xs[i] = xs[i - 1] - math.cos(a) * link
        ys[i] = ys[i - 1] - math.sin(a) * link
    end
end

-- Carry the whole spine by (dx, dy), the tail lagging by `lag` of it (0 =
-- rigid, 0.15 = the tail trails a little). Use this for the creature's own
-- movement before resolve(): a creature that strafes (ours must, to keep
-- spitting upward) would otherwise lie down along its sideways path, since
-- follow-the-leader drags every joint along the head's track.
function Swim.translate(c, dx, dy, lag)
    local n = c.n
    for i = 1, n do
        local k = 1 - (lag or 0) * (i - 1) / (n - 1)
        c.x[i] = c.x[i] + dx * k
        c.y[i] = c.y[i] + dy * k
    end
end

-- The wave's amplitude along the body, as a fraction of body length.
-- "fish": the carangiform envelope fitted to Videler's saithe data
-- (0.02 - 0.0825 s + 0.1625 s^2; arXiv 2010.04748), scaled up 1.4x so it
-- reads at pixel-art sizes. "eel": anguilliform, large along the whole body.
function Swim.envelope(kind, s)
    if kind == "eel" then return 0.05 + 0.08 * s end
    return 1.4 * (0.02 - 0.0825 * s + 0.1625 * s * s)
end

Swim.LAMBDA = { fish = 1.0, eel = 0.75 }   -- wavelength / body length

-- Advance the wave by dt at freq beats per second (phase, not time, so a
-- change of speed never makes it jump).
function Swim.advance(c, dt, freq)
    c.phase = (c.phase + TWO_PI * freq * dt) % TWO_PI
end

-- The sideways offset of joint i (screen units): bodyLen times the envelope
-- times the wave, times gain (0..1, how hard it is swimming).
function Swim.offset(c, i, kind, bodyLen, gain)
    local s = (i - 1) / (c.n - 1)
    local lambda = Swim.LAMBDA[kind] or 1
    return gain * bodyLen * Swim.envelope(kind, s) * math.sin(TWO_PI * s / lambda - c.phase)
end

return Swim
