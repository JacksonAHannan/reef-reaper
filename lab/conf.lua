-- The scaling lab: headless (no window, graphics or sound).
function love.conf(t)
    t.identity = "reef-reaper-lab"      -- (its own save: never the player's)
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
