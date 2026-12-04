-- Reef Reaper -- the frame benchmark's LOVE configuration: its own save folder
-- (never the player's profile; the game's conf.lua is not copied).
function love.conf(t)
  t.identity = "reef-reaper-bench"
  t.window.width, t.window.height = 1920, 1080
  t.window.title = "reef bench"
  t.window.vsync = 0
  t.modules.physics, t.modules.video = false, false
  t.modules.joystick = false
end
