-- Reef Reaper -- the package check's LOVE configuration (check.ps1). Its own
-- save folder, never the player's (the game's conf.lua is not copied), and a
-- silent window off the screen.

function love.conf(t)
    t.identity = os.getenv("REEF_CHECK_ID") or "reef-reaper-release-check"
    t.version = "11.5"
    t.console = true
    t.window.title = "Reef Reaper: package check"
    t.window.width = 1280
    t.window.height = 720
    t.window.x = -6000
    t.window.y = 40
    t.modules.physics = false
    t.modules.video = false
    t.modules.audio = false
    t.modules.sound = false
    t.modules.joystick = false
end
