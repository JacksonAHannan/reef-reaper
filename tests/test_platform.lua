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

-- fn on a clean platform, as a game that has an app ID (any number will do).
local function with(fn)
    local shipped = Platform.APP_ID
    Platform.use(nil)
    Platform.APP_ID = 1000
    local ok, err = pcall(fn)
    Platform.use(nil)
    Platform.APP_ID = shipped
    if not ok then error(err, 0) end
end

return {
    ["the app ID is a whole number, 0 for none yet, on the line the package check reads"] = function(t)
        local id = Platform.APP_ID
        t.ok(type(id) == "number" and id >= 0 and id == math.floor(id), tostring(id))
        local src = love.filesystem.load("source.lua")().read("platform.lua"):gsub("\r", "")
        t.ok(src:find("\nPlatform.APP_ID = " .. id .. "\n", 1, true), "tools/release/check.ps1 reads this line")
    end,

    ["with no app ID nothing is loaded or asked, even with luasteam there"] = function(t)
        with(function()
            local used = {}
            local function load() used[#used + 1] = "load"; return (fakeSteam()) end
            local function restart() used[#used + 1] = "restart"; return true end
            Platform.APP_ID = 0
            t.eq(Platform.init(load, restart), "none", "0")
            Platform.APP_ID = nil
            t.eq(Platform.init(load, restart), "none", "nil")
            t.eq(#used, 0, table.concat(used, ", "))
            t.eq(Platform.unlock("ACH_APEX"), false)
            t.eq(Platform.language(), nil)
            t.eq(Platform.update(0), false)
        end)
    end,

    ["with an app ID but no luasteam, nothing: Steam is not asked to restart"] = function(t)
        with(function()
            local asked = false
            t.eq(Platform.init(nil, function() asked = true; return true end), "none")
            t.eq(asked, false)
        end)
    end,

    ["restart-if-necessary is asked with the ID before Steam starts"] = function(t)
        with(function()
            local steam, log = fakeSteam()
            t.eq(Platform.init(function() return steam end,
                function(id) log[#log + 1] = "Restart " .. id; return false end), "steam")
            t.eq(table.concat(log, "; "), "Restart 1000; Init")
        end)
        with(function()
            local steam = fakeSteam()
            t.eq(Platform.init(function() return steam end, function() error("no library") end), "steam",
                "a question that fails is no restart")
        end)
    end,

    ["when Steam is starting the game again, this copy quits and starts no Steam"] = function(t)
        with(function()
            local quit, real = 0, love.event.quit
            love.event.quit = function() quit = quit + 1 end
            local steam, log = fakeSteam()
            local ok, name = pcall(Platform.init, function() return steam end, function() return true end)
            love.event.quit = real
            t.ok(ok, tostring(name))
            t.eq(name, "none")
            t.eq(quit, 1)
            t.eq(#log, 0, "no Init")
        end)
    end,

    ["run from source, the real restart question never reaches Steam"] = function(t)
        t.eq(Platform.restartViaSteam(1000), false)
    end,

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
