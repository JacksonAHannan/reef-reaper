-- Reef Reaper -- the screen walk's harness (Walk.cmd copies the last commit's
-- game beside it, its main.lua as gamemain.lua). It loads the game as the
-- game runs (fonts, sprites, sounds, every screen's handlers), then hands it
-- to uiwalk.lua, which plays whole runs through the screens. The exit code is
-- 1 when any run fails.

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
    local failed = love.filesystem.load("uiwalk.lua")()(H, gameUpdate, gameDraw, frames)
    love.event.quit((failed or 0) > 0 and 1 or 0)
end
