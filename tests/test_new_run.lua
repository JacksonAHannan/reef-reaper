-- A new run's reset (main.lua's driver) runs however the last run ended:
-- drawing runs only in the game, so this reads the source for the wiring.
local S = love.filesystem.load("source.lua")()

return {
    ["HUNT AGAIN after a win resets the view, the water and the sound like after a loss"] = function(t)
        local m = S.read("main.lua")
        local at = m:find('app.game.mode == "playing" and (prevMode', 1, true)
        t.ok(at, "the new-run check")
        local line = m:sub(at, m:find("\n", at, true))
        for _, mode in ipairs({ "title", "gameover", "victory" }) do
            t.ok(line:find('prevMode == "' .. mode .. '"', 1, true), "from " .. mode)
        end
        t.ok(not line:find('or "', 1, true), "each a comparison, not a bare string (always true)")
    end,
}
