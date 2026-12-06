-- Reef Reaper -- the shaping harness's LOVE configuration (tools/shaping).
-- Its own save folder, never the player's; a window off the screen; no sound.

function love.conf(t)
    t.identity = "reef-reaper-w19"
    t.version = "11.5"
    t.console = true
    t.window.title = "Reef Reaper: shaping harness"
    t.window.width = tonumber(os.getenv("W19_WIDTH") or "") or 1280
    t.window.height = tonumber(os.getenv("W19_HEIGHT") or "") or 720
    t.window.x, t.window.y = -30000, -30000
    t.window.vsync = 0
    t.window.borderless = true                             -- (so a window the screen's size is not shrunk)
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
    t.modules.audio = false
    t.modules.sound = false
end
