-- Reef Reaper -- LOVE configuration.

-- On Windows the window used to open at 960x720 logical pixels, which a
-- 150%-scaled display stretched to 1440x1080: taller than the work area (the
-- footer hid behind the taskbar) and blurred by a non-integer 1.5x stretch.
-- So: declare the process DPI-aware (LOVE 11.5's highdpi flag does not on
-- Windows), then open the largest 4:3 window that fits the work area under
-- the title bar, placed just inside it. main.lua then maximizes it (the
-- user: "fits the full monitor"), so this is the size it restores to. On a
-- 1920x1080 display at 150% that is 1284x963. Anywhere this cannot run
-- (another OS, an old Windows) the window starts at 960x720.
local function fitWindow()
    local okJit, jit = pcall(require, "jit")
    if not (okJit and jit and jit.os == "Windows") then return nil end
    local ok, res = pcall(function()
        local ffi = require("ffi")
        ffi.cdef[[
            typedef struct { long left, top, right, bottom; } ReefRect;
            int SetProcessDpiAwarenessContext(void *value);
            int SetProcessDPIAware(void);
            int SystemParametersInfoW(unsigned int action, unsigned int param, void *pv, unsigned int winini);
            int GetSystemMetrics(int index);
        ]]
        local user32 = ffi.load("user32")
        -- Per-monitor aware v2 (-4), else the older system-wide call.
        local okCtx, set = pcall(function() return user32.SetProcessDpiAwarenessContext(ffi.cast("void *", -4)) end)
        if not (okCtx and set ~= 0) then user32.SetProcessDPIAware() end
        local work = ffi.new("ReefRect")
        if user32.SystemParametersInfoW(0x0030, 0, work, 0) == 0 then return nil end   -- SPI_GETWORKAREA
        -- The title bar: caption + sizing frame + padded border.
        local title = user32.GetSystemMetrics(4) + user32.GetSystemMetrics(33) + user32.GetSystemMetrics(92)
        local w, h = tonumber(work.right - work.left), tonumber(work.bottom - work.top)
        local k = math.max(2 / 3, math.min((h - title) / 720, w / 1280))      -- (16:9: 1280 x 720)
        local ww, wh = math.floor(1280 * k), math.floor(720 * k)
        return { w = ww, h = wh, x = tonumber(work.left) + math.floor((w - ww) / 2), y = tonumber(work.top) + title }
    end)
    return ok and res or nil
end

-- The save folder. The Steam build has its own (2026-12-07, the owner's pick):
-- playtest and release builds share "reef-reaper", where a tester's F1 cheats
-- may have changed the profile, and Steam would be sent those achievements on
-- its first launch. Nothing is carried over. build.lua says which build this
-- is; LOVE reads it from the fused exe or the .love, as it does this file.
local function saveIdentity()
    local ok, build = pcall(require, "build")
    if ok and type(build) == "table" and build.steam then return "reef-reaper-steam" end
    return "reef-reaper"
end

function love.conf(t)
    t.identity = saveIdentity()
    t.version = "11.5"
    t.console = false

    t.window.title = "Reef Reaper"
    t.window.width = 1280
    t.window.height = 720
    t.window.resizable = true
    t.window.minwidth = 854
    t.window.minheight = 480
    local fit = fitWindow()
    if fit then
        t.window.width, t.window.height = fit.w, fit.h
        t.window.x, t.window.y = fit.x, fit.y
    end

    -- Unused modules. The joystick module stays on for gamepad support.
    t.modules.physics = false
    t.modules.video = false
end
