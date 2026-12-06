-- The localisation tools: no window, graphics or audio. (The font module
-- still reads the game's fonts.) Nothing is written to a save folder.

function love.conf(t)
    t.identity = "reef-reaper-loc"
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
