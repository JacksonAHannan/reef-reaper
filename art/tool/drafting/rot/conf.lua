-- Headless LOVE configuration for the Orbit Defender art build tool.
-- No window or graphics: images are built with love.image and written with io.
function love.conf(t)
    t.identity = "orbit-defender-artbuild"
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
