-- Headless audio build tool: no window, graphics or playback.

function love.conf(t)
    t.identity = "ocean-roguelike-audio-tool"
    t.version = "11.5"
    t.console = true
    t.window = nil

    t.modules.window = false
    t.modules.graphics = false
    t.modules.audio = false
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
end
