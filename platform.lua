-- Reef Reaper -- the platform layer: what a store gives the game
-- (achievements, stats, its overlay), behind one door. With no store it does
-- nothing, and the game runs the same.
--
-- Steam: luasteam (v6.1.0, a compiled module beside the exe, with Steam's
-- own steam_api64.dll) is loaded only when the game has its app ID (APP_ID
-- below) and the module is there. Only the Steam build (Package.cmd steam)
-- ships the two; the repo, the other builds and the tests get the empty
-- backend. No call here can fail the game: every one is caught.
--
-- A backend is a table of any of: name, unlock(apiName), setStat(name, n),
-- storeStats(), isOverlayActive(), language(), update(dt), shutdown().

local Platform = {}

-- ########################################################################
-- THE STEAM APP ID. The number Steamworks gives the game, on this line
-- (tools\release\check.ps1 reads it from the package). 0 until there is one:
-- then no Steam code runs, even with the DLLs beside the exe.
Platform.APP_ID = 0
-- ########################################################################

Platform.NONE = { name = "none" }

local backend, overlayWas = Platform.NONE, false

local function call(name, ...)
    local fn = backend[name]
    if not fn then return false end
    local ok, result = pcall(fn, ...)
    return ok and result or false
end

-- Steam's module, or nil when there is none to load.
function Platform.loadSteam()
    -- A packaged game also looks beside itself (Windows does already).
    local fs = love and love.filesystem
    if fs and fs.isFused and fs.isFused() then
        local ext = (package.config:sub(1, 1) == "\\") and "dll" or "so"
        package.cpath = package.cpath .. ";" .. fs.getSourceBaseDirectory() .. "/?." .. ext
    end
    local ok, lib = pcall(require, "luasteam")
    return ok and lib or nil
end

-- A backend on luasteam's module Steam, or nil when Steam will not start
-- (not running, no app id).
function Platform.steamBackend(Steam)
    local ok, on = pcall(Steam.Init)
    if not (ok and on) then return nil end
    local overlay = false
    pcall(function()
        Steam.Friends.OnGameOverlayActivated = function(data)
            -- (a uint8 in Steam's headers: a number here)
            overlay = data.m_bActive ~= 0 and data.m_bActive ~= false
        end
    end)
    return {
        name = "steam",
        unlock = function(apiName) return Steam.UserStats.SetAchievement(apiName) end,
        -- (a stat is whole or not as Steamworks defines it; the wrong call
        -- only returns false)
        setStat = function(name, n)
            if n == math.floor(n) and Steam.UserStats.SetStatInt32(name, n) then return true end
            return Steam.UserStats.SetStatFloat(name, n)
        end,
        storeStats = function() return Steam.UserStats.StoreStats() end,
        isOverlayActive = function() return overlay end,
        -- (the language the player runs the game in, Steam's API name:
        -- "german", "schinese" ...; ISteamApps::GetCurrentGameLanguage)
        language = function() return Steam.Apps.GetCurrentGameLanguage() end,
        update = function() Steam.RunCallbacks() end,
        shutdown = function() Steam.Shutdown() end,
    }
end

-- Valve's "restart if necessary": true when this copy was started outside
-- Steam (a double-clicked exe), which then starts the game again itself, so
-- this one must quit. It comes before every other Steamworks call. luasteam
-- does not bind it, so it is asked of steam_api64.dll directly. Only a
-- packaged game asks: run from source, Steam would start the installed copy.
function Platform.restartViaSteam(appId)
    local fs = love and love.filesystem
    if not (fs and fs.isFused and fs.isFused()) then return false end
    local ffi = require("ffi")
    pcall(ffi.cdef, "bool SteamAPI_RestartAppIfNecessary(uint32_t unOwnAppID);")
    return ffi.load("steam_api64").SteamAPI_RestartAppIfNecessary(appId)
end

-- Start the platform once: Steam if there is an app ID, its module loads and
-- it starts, else nothing. When Steam is starting the game again, this copy is
-- told to quit and Steam is not started in it. load, restart: how to get the
-- module and how to ask (tests). Returns the backend's name.
function Platform.init(load, restart)
    local id = Platform.APP_ID
    if backend ~= Platform.NONE or not (type(id) == "number" and id > 0) then return backend.name end
    local ok, lib = pcall(load or Platform.loadSteam)
    if not (ok and lib) then return backend.name end
    local asked, again = pcall(restart or Platform.restartViaSteam, id)
    if asked and again == true then
        love.event.quit()
        return backend.name
    end
    backend, overlayWas = Platform.steamBackend(lib) or Platform.NONE, false
    return backend.name
end

-- Use backend b (nil: none). For tests, and a second store's backend.
function Platform.use(b)
    backend, overlayWas = b or Platform.NONE, false
end

function Platform.name() return backend.name end

-- Unlock the achievement the store knows as apiName (unlocking it again
-- changes nothing). Returns whether the store took it.
function Platform.unlock(apiName) return call("unlock", apiName) and true or false end

function Platform.setStat(name, n) return call("setStat", name, n) and true or false end

-- Send the unlocks and stats set since the last time.
function Platform.storeStats() return call("storeStats") and true or false end

function Platform.isOverlayActive() return call("isOverlayActive") and true or false end

-- The store's language for the game (Steam's API name, as Lang.INFO's steam
-- lists them), or nil: no store, or it says none. The game's first language
-- when the player has chosen none (settings.lua Settings.firstLanguage).
function Platform.language()
    local name = call("language")
    return (type(name) == "string" and name ~= "") and name or nil
end

-- Once a frame: the store's callbacks run. Returns true on the frame its
-- overlay opens (the game pauses then).
function Platform.update(dt)
    call("update", dt)
    local on = Platform.isOverlayActive()
    local opened = on and not overlayWas
    overlayWas = on
    return opened
end

function Platform.shutdown()
    call("shutdown")
    Platform.use(nil)
end

return Platform
