-- Reef Reaper -- the screen walk's harness (Walk.cmd copies the last commit's
-- game beside it, its main.lua as gamemain.lua). It loads the game as the
-- game runs (fonts, sprites, sounds, every screen's handlers), then hands it
-- to uiwalk.lua, which plays whole runs through the screens. The exit code is
-- 1 when any run fails.
-- WALK_LANG=qps walks in the pseudo-language (lang/README.md): every string
-- looked up comes out accented, longer and in brackets, and the walk fails if
-- any key the game asked for is missing from lang/en.lua.

-- The game's main.lua, run; its handles (its game, ui and shop) from app.lua.
local src = assert(love.filesystem.read("gamemain.lua"), "Walk.cmd puts the game's main.lua here as gamemain.lua")
assert(loadstring(src, "=gamemain.lua"))()
local app = require("app")
local H = { game = function() return app.game end, ui = app.ui, SH = app.SH }
local gameLoad, gameUpdate, gameDraw = love.load, love.update, love.draw

-- An error anywhere outside a run's own guard: printed, and the walk fails.
function love.errorhandler(msg)
    print("ERROR: " .. tostring(msg))
    print(debug.traceback())
    return nil
end

-- n frames of the game: updated and drawn (the drawing is half of what it checks).
local function frames(n)
    for _ = 1, n do
        gameUpdate(1 / 60)
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
        gameDraw()
        love.graphics.present()
    end
end

function love.load()
    love.window.maximize = function() end           -- (the game maximizes its window; the walk keeps it small)
    gameLoad()
    H.ui.splash = nil                               -- (no studio splash: the walk starts at the title)
    H.ui.flashNotice = nil                          -- (nor the first-run flashing-lights notice)
    love.window.minimize()                          -- (out of the way; it still draws)
    local lang = os.getenv("WALK_LANG")
    local Lang = require("lang")
    if lang and lang ~= "" then
        -- (Accents only where every font of the game can draw them.)
        Lang.canDraw = function(ch)
            for _, f in pairs(app.fonts) do
                if type(f) == "userdata" and not f:hasGlyphs(ch) then return false end
            end
            return true
        end
        local ok, why = require("say").setLanguage(lang)
        assert(ok, "WALK_LANG=" .. lang .. ": " .. tostring(why))
        print("walking in " .. lang)
    end
    local failed = love.filesystem.load("uiwalk.lua")()(H, gameUpdate, gameDraw, frames)
    local missing = {}
    for key in pairs(Lang.missing) do missing[#missing + 1] = key end
    table.sort(missing)
    for _, key in ipairs(missing) do print("MISSING KEY: " .. key) end
    if #missing > 0 then
        print(#missing .. " keys the game asked for are not in lang/en.lua")
        failed = (failed or 0) + 1
    end
    love.event.quit((failed or 0) > 0 and 1 or 0)
end
