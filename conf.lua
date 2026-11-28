-- Ocean Roguelike -- LOVE configuration.

function love.conf(t)
    t.identity = "ocean-roguelike"
    t.version = "11.5"
    t.console = false

    t.window.title = "Ocean Roguelike"
    t.window.width = 960
    t.window.height = 720
    t.window.resizable = true
    t.window.minwidth = 640
    t.window.minheight = 480

    -- Unused modules. The joystick module stays on for gamepad support.
    t.modules.physics = false
    t.modules.video = false
end
