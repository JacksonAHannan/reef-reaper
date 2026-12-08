-- frametime.lua (W79): the frame's time snapped to the display's refreshes
-- and averaged before main.lua's fixed step sees it.
local FrameTime = require("frametime")

-- How many fixed ticks of 1/120 s each frame runs, as main.lua's accumulator
-- runs them.
local function ticksPerFrame(dts, smooth, refresh)
    local s, acc, out = FrameTime.new(), 0, {}
    for i, dt in ipairs(dts) do
        if smooth then dt = FrameTime.step(s, dt, refresh) end
        acc = acc + dt
        local n = 0
        while acc >= 1 / 120 do acc = acc - 1 / 120; n = n + 1 end
        out[i] = n
    end
    return out
end

return {
    ["a steady frame time comes back exactly"] = function(t)
        local s = FrameTime.new()
        for _ = 1, 10 do t.eq(FrameTime.step(s, 1 / 60, 0), 1 / 60) end
        local s2 = FrameTime.new()
        for _ = 1, 10 do t.eq(FrameTime.step(s2, 1 / 60, 60), 1 / 60) end
    end,
    ["a time near a whole number of refreshes snaps to it"] = function(t)
        local s = FrameTime.new()
        t.eq(FrameTime.step(s, 1 / 60 + 0.00015, 60), 1 / 60)
        local s2 = FrameTime.new()
        t.eq(FrameTime.step(s2, 2 / 60 - 0.00015, 60), 2 / 60)          -- a missed refresh: two of them
        local s3 = FrameTime.new()
        t.near(FrameTime.step(s3, 1 / 60 + 0.001, 60), 1 / 60 + 0.001, 1e-12)   -- too far: as measured
        local s4 = FrameTime.new()
        t.near(FrameTime.step(s4, 1 / 60 + 0.00015, 0), 1 / 60 + 0.00015, 1e-12) -- no rate known: as measured
    end,
    ["no time is lost: the averaged times add up to the measured ones"] = function(t)
        local s, inSum, outSum = FrameTime.new(), 0, 0
        FrameTime.step(s, 1 / 60, 0)                    -- (the first frame: the history's start)
        local dts = { 0.016, 0.017, 0.010, 0.023, 0.0167, 0.05, 0.016, 0.0166 }
        for _, dt in ipairs(dts) do inSum = inSum + dt; outSum = outSum + FrameTime.step(s, dt, 0) end
        -- (the tail, up to AVG frames late; the first frame's three stand-ins
        -- in the window count 1, 2 and 3 frames: (AVG - 1) / 2 frames in all)
        for _ = 1, FrameTime.AVG - 1 do outSum = outSum + FrameTime.step(s, 0, 0) end
        t.near(outSum, inSum + (FrameTime.AVG - 1) / 2 * (1 / 60), 1e-12)
    end,
    ["jittered 60 Hz frames run two ticks each"] = function(t)
        -- A 60 Hz display, the measured time wandering 0.15 ms either way and
        -- a late frame now and then followed by an early one (as the frame
        -- benchmark's BENCH_PACE measured): unsmoothed, some frames run 1 or 3.
        local dts = {}
        for i = 1, 600 do
            local j = ((i * 7919) % 13 - 6) / 6 * 0.00015
            dts[i] = 1 / 60 + j
        end
        for i = 100, 600, 50 do dts[i], dts[i + 1] = 1 / 60 + 0.006, 1 / 60 - 0.006 end
        local raw = ticksPerFrame(dts, false)
        local off = 0
        for i = 1, #raw do if raw[i] ~= 2 then off = off + 1 end end
        t.ok(off > 0, "the test's frames judder unsmoothed")
        local smooth = ticksPerFrame(dts, true, 60)
        local offS = 0
        for i = 2, #smooth do if smooth[i] ~= 2 then offS = offS + 1 end end
        t.ok(offS < off / 3, string.format("smoothed %d frames off two ticks against %d", offS, off))
    end,
}
