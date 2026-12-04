-- Reef Reaper -- the screen walk's LOVE configuration. Its own save folder:
-- never the player's profile (the game's conf.lua is not copied).

function love.conf(t)
    t.identity = "reef-reaper-walk"
    t.version = "11.5"
    t.console = true
    t.window.title = "Reef Reaper: screen walk"
    t.window.width = 1280
    t.window.height = 720
    t.modules.physics = false
    t.modules.video = false
    t.modules.audio = false                -- (silent: it runs behind the owner's own play)
    t.modules.sound = false
end
