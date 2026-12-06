-- The platform layer (platform.lua): nothing without a store, and Steam's
-- module wrapped so that none of it can fail the game. The module here is a
-- stand-in with luasteam v6.1.0's names.
local Platform = require("platform")

local function fakeSteam(opts)
    opts = opts or {}
    local log = {}
    local function note(...) log[#log + 1] = table.concat({ ... }, " ") end
    local s = {
        Init = function() note("Init"); return opts.starts ~= false end,
        Shutdown = function() note("Shutdown") end,
        Friends = {},
        Apps = { GetCurrentGameLanguage = function() if opts.broken then error("steam is gone") end return opts.language or "english" end },
        UserStats = {
            SetAchievement = function(api)
                if opts.broken then error("steam is gone") end
                note("SetAchievement", api); return true
            end,
            SetStatInt32 = function(name, n) if name:match("^f_") then return false end note("Int32", name, n); return true end,
            SetStatFloat = function(name, n) note("Float", name, n); return true end,
            StoreStats = function() note("StoreStats"); return true end,
        },
    }
    s.RunCallbacks = function()
        if s.overlay ~= nil then s.Friends.OnGameOverlayActivated({ m_bActive = s.overlay }); s.overlay = nil end
    end
    return s, log
end

local function with(fn)
    Platform.use(nil)
    local ok, err = pcall(fn)
    Platform.use(nil)
    if not ok then error(err, 0) end
end

return {
    ["with no store every call does nothing"] = function(t)
        with(function()
            t.eq(Platform.name(), "none")
            t.eq(Platform.unlock("ACH_APEX"), false)
            t.eq(Platform.setStat("fish", 10), false)
            t.eq(Platform.storeStats(), false)
            t.eq(Platform.isOverlayActive(), false)
            t.eq(Platform.update(1 / 60), false)
            Platform.shutdown()
        end)
    end,

    ["luasteam is not shipped here: the real loader finds nothing, and init stays empty"] = function(t)
        with(function()
            t.eq(Platform.loadSteam(), nil)
            t.eq(Platform.init(), "none")
            t.eq(Platform.init(function() return nil end), "none")
            t.eq(Platform.init(function() error("no module") end), "none")
            t.eq(Platform.init(function() return (fakeSteam({ starts = false })) end), "none", "Steam not running")
            t.eq(Platform.init(function() return {} end), "none", "a module that is not Steam's")
        end)
    end,

    ["on Steam: unlocks, stats and stores go through; init once; shut down"] = function(t)
        with(function()
            local steam, log = fakeSteam()
            t.eq(Platform.init(function() return steam end), "steam")
            t.eq(Platform.init(function() return steam end), "steam")
            t.ok(Platform.unlock("ACH_APEX"))
            t.ok(Platform.setStat("fish", 12))
            t.ok(Platform.setStat("f_best", 12), "a float stat holding a whole number")
            t.ok(Platform.setStat("time", 1.5))
            t.ok(Platform.storeStats())
            Platform.shutdown()
            t.eq(table.concat(log, "; "),
                "Init; SetAchievement ACH_APEX; Int32 fish 12; Float f_best 12; Float time 1.5; StoreStats; Shutdown")
            t.eq(Platform.name(), "none")
        end)
    end,

    ["the overlay opening is told once; closing it, nothing"] = function(t)
        with(function()
            local steam = fakeSteam()
            Platform.init(function() return steam end)
            t.eq(Platform.update(0), false)
            steam.overlay = 1                             -- (a uint8: a number here)
            t.eq(Platform.update(0), true, "opened")
            t.eq(Platform.isOverlayActive(), true)
            t.eq(Platform.update(0), false, "still open")
            steam.overlay = 0
            t.eq(Platform.update(0), false)
            t.eq(Platform.isOverlayActive(), false)
            steam.overlay = 1
            t.eq(Platform.update(0), true, "and again")
        end)
    end,

    ["a failing store call is caught"] = function(t)
        with(function()
            local steam = fakeSteam({ broken = true })
            Platform.init(function() return steam end)
            t.eq(Platform.unlock("ACH_APEX"), false)
        end)
    end,

    ["the store's language: Steam's name on Steam, nil without a store or when it fails"] = function(t)
        with(function()
            t.eq(Platform.language(), nil, "no store")
            Platform.init(function() return (fakeSteam({ language = "german" })) end)
            t.eq(Platform.language(), "german")
        end)
        with(function()
            Platform.init(function() return (fakeSteam({ language = "" })) end)
            t.eq(Platform.language(), nil, "none given")
        end)
        with(function()
            Platform.init(function() return (fakeSteam({ broken = true })) end)
            t.eq(Platform.language(), nil, "caught")
        end)
    end,
}
