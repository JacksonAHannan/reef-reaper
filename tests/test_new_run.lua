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

    ["a run after a continued one gets the profile's Workshop, not the save's"] = function(t)
        local u = S.read("ui_title.lua")
        local a = u:find("function ui.syncUnlocks()", 1, true)
        t.ok(a, "ui.syncUnlocks")
        local body = u:sub(a, u:find("\nend", a, true))
        t.ok(body:find("then app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))", 1, true), "it hands over the trees")
    end,
}
