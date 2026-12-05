-- Reef Reaper -- the playtest pace report's LOVE configuration: headless (no
-- window), its own save folder.
function love.conf(t)
    t.identity = "reef-reaper-playtest"
    t.version = "11.5"
    t.console = true
    t.window = nil
    t.modules.window, t.modules.graphics, t.modules.audio, t.modules.sound = false, false, false, false
    t.modules.joystick, t.modules.physics, t.modules.video = false, false, false
end
