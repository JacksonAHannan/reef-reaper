-- Orbit Defender -- LOVE configuration.

function love.conf(t)
    t.identity = "orbit-defender"
    t.version = "11.5"
    t.console = false

    t.window.title = "Orbit Defender"
    t.window.width = 960
    t.window.height = 720
    t.window.resizable = true
    t.window.minwidth = 640
    t.window.minheight = 480

    -- Unused modules: this game is 2D, keyboard-driven and asset-free.
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
end
