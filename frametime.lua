-- Reef Reaper -- the frame's time as the fixed step sees it (W79, the
-- owner's report, 2026-12-08: late game "feels a little stiff"). Pure Lua:
-- no LOVE calls.
--
-- main.lua runs the simulation in fixed ticks of 1/120 s and draws each frame
-- as the last tick left it (no blending between ticks), so a frame shows as
-- many ticks of motion as its measured time pays for. With vsync every frame
-- is on screen for a whole number of refreshes, but the time LOVE measures
-- for it wanders around that by a fraction of a millisecond, and a late
-- frame is often followed by an early one. At 60 Hz the accumulator then
-- flips between 1 and 3 ticks a frame where 2 is right: the frame benchmark
-- (tools/bench, BENCH_PACE=1) counted 16% of frames off by a tick in a light
-- wave-12 scene, and 38% in a late one, where slow frames also miss vsync.
--
-- So, before the accumulator (the method of Tyler Glaiel's "How to make your
-- game run at 60fps", 2018):
--   1. snap: a measured time within SNAP of a whole number of refreshes is
--      taken as exactly that (it was on screen that long);
--   2. average: the last AVG frames' times are averaged, so a late frame and
--      the early one after it advance the same, and one hitch is spread over
--      a few frames instead of landing as one jump. No time is lost: every
--      frame's time is counted once, AVG frames later at the latest.
-- Only the number of ticks a frame runs changes, never a tick, so the
-- simulation is the same for the same input (tests and the bot drive
-- Game.update directly and never come here).

local FrameTime = {}

FrameTime.SNAP = 0.0002    -- seconds: how far from a whole number of refreshes still snaps
FrameTime.AVG = 4          -- frames averaged

function FrameTime.new()
    return { hist = {}, n = 0 }
end

-- dt (seconds, already clamped by the caller) as the fixed step should see it.
-- refresh: the display's rate in Hz (0 or nil when unknown: no snapping).
function FrameTime.step(s, dt, refresh)
    if refresh and refresh > 0 then
        local period = 1 / refresh
        local k = math.floor(dt / period + 0.5)
        if k >= 1 and math.abs(dt - k * period) < FrameTime.SNAP then dt = k * period end
    end
    -- (The history starts as if every frame before had taken the first one's
    -- time: steady frames run as they would unsmoothed from the first on.)
    local h, n, A = s.hist, s.n + 1, FrameTime.AVG
    if n == 1 then for i = 1, A do h[i] = dt end end
    h[(n - 1) % A + 1] = dt
    s.n = n
    local sum, same = 0, true
    for i = 1, A do
        local v = h[i] or 0
        sum = sum + v
        if v ~= dt then same = false end
    end
    -- (steady frames come back exactly as they were: an average of equal
    -- times can round a hair below them, and 1/60 just under 1/60 runs one
    -- tick where it ran two)
    if same then return dt end
    return sum / A
end

return FrameTime
