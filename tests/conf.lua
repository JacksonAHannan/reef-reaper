-- Headless test runner configuration: no window, graphics or audio.

function love.conf(t)
    t.identity = "ocean-roguelike-tests"
    t.version = "11.5"
    t.console = true
    t.window = nil

    t.modules.window = false
    t.modules.graphics = false
    t.modules.audio = false
    t.modules.sound = false
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
end
