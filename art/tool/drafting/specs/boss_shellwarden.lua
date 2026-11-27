local cx = 27
local function seams(sc)
  local t = {}
  for k = 0, 5 do
    local a = -math.pi / 2 + k * math.pi / 3 + 0.3
    t[#t + 1] = { "ray", 30 + math.cos(a) * 3.5, 13 + math.sin(a) * 3.5, 30 + math.cos(a) * 11, 14 + math.sin(a) * 9.5, ramp = sc }
  end
  t[#t + 1] = { "ring", 30, 13, 3, sc }
  t[#t + 1] = { "disc", 30, 13, 2, ramp = "xw" }
  return t
end
local function tentacles(spread, sway)
  local t = {}
  for i = -3, 3 do
    if i ~= 0 then
      local x0 = cx + i * 2
      t[#t + 1] = { "ray", x0, 28, x0 + i * spread + sway * ((i % 2 == 0) and 1 or -1), 35 + math.abs(i) % 2 * 2 - math.abs(i) * 0.4, ramp = "ssr" }
    end
  end
  return t
end
local function core(o)
  local t = {}
  for _, s in ipairs(tentacles(o.spread or 0.6, o.sway or 0)) do t[#t + 1] = s end
  t[#t + 1] = { "ellipse", cx, 16, 14, 12, "u" }
  t[#t + 1] = { "ball", cx, 15, 13, 11, ramp = o.shell or "xxwwvu" }
  for _, s in ipairs(seams(o.seam or "v")) do t[#t + 1] = s end
  for _, s in ipairs(o.cracks or {}) do t[#t + 1] = s end
  t[#t + 1] = { "ball", cx, 26, 7, 4.5, ramp = o.face or "tssr" }
  t[#t + 1] = { "disc", cx, 26, o.er or 2.5, ramp = o.eye or "7xwp" }
  t[#t + 1] = { "dot", cx - 4, 26, "p" }
  t[#t + 1] = { "dot", cx + 4, 26, "p" }
  return t
end
local function turret(by, o)
  o = o or {}
  return {
    { "ray", 11, 17, 11, by, ramp = o.barrel or "665", w = 3 },
    { "dot", 11, by + 1, o.muzzle or "5" },
    { "ball", 11, 16, 4.2, 4, ramp = o.mount or "76655" },
    { "disc", 11, 16, 1.4, ramp = o.core or "w" },
  }
end
local function plate(o)
  o = o or {}
  local t = {
    { "ball", 16, 8, 4.5, 5.5, ramp = o.ramp or "766555" },
    { "ray", 13, 5, 19, 5, ramp = "7" },
  }
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end
return {
  w = 55, h = 40, pivot = { 27, 17 },
  header = [[
Boss 2 (sector 2): Shellwarden, an armoured nautilus. 55x40 (odd width;
the brief suggested about 56x40). More parts than the Bloom Matriarch:
  core_*    spiral amber shell, coral face, great eye and tentacle fringe
  turret_*  LEFT steel cannon (mirror for the right one)
  plate_*   LEFT steel armour plate on the shell shoulder (mirror for the
            right); plates must break before the core takes full damage
Each part has its own idle clock. Tells: the tentacles spread and the eye
heats before a tentacle-orb burst; a turret barrel draws back and its core
glows before an aimed shot. Static boss: upper-left light. Generated from
shape specs with a scratch compositor, then kept as literal grids.]],
  meta = {
    parts = { core = { x = 14, y = 4, w = 27, h = 26 }, turret_l = { x = 7, y = 12, w = 9, h = 16 },
              plate_l = { x = 11, y = 2, w = 10, h = 12 } },
    mirror = { turret_r = "turret_l", plate_r = "plate_l" },
    layers = {
      { name = "turret_l", anims = { "turret_idle", "turret_tell", "turret_damaged", "turret_stub" } },
      { name = "turret_r", anims = { "turret_idle", "turret_tell", "turret_damaged", "turret_stub" }, flip = true },
      { name = "core", anims = { "core_idle", "core_tell", "core_damaged" } },
      { name = "plate_l", anims = { "plate_idle", "plate_damaged", "plate_stub" } },
      { name = "plate_r", anims = { "plate_idle", "plate_damaged", "plate_stub" }, flip = true },
    },
  },
  anims = {
    { name = "core_idle", loop = true, durations = { 480, 300, 420 }, frames = {
      core({ sway = 0 }), core({ sway = 1 }), core({ sway = -1, eye = "x7wp" }),
    } },
    { name = "core_tell", comment = "tentacle-orb burst: tentacles fan out, eye heats", durations = { 200, 280, 70 }, frames = {
      core({ spread = 1.2, eye = "77xp", er = 2.8 }),
      core({ spread = 1.6, eye = "777p", er = 3.0, face = "ttsr" }),
      core({ spread = 0.3, eye = "7777", er = 3.0, face = "ttsr" }),
    } },
    { name = "core_damaged", loop = true, durations = { 420, 200 }, frames = {
      core({ seam = "u", shell = "wwvvuu", cracks = { { "ray", 19, 9, 23, 14, ramp = "p" }, { "ray", 35, 17, 38, 21, ramp = "p" } } }),
      core({ seam = "u", shell = "wwvvuu", sway = 1, eye = "xwvp", cracks = { { "ray", 19, 9, 23, 14, ramp = "p" }, { "ray", 35, 17, 38, 21, ramp = "p" } } }),
    } },
    { name = "turret_idle", loop = true, durations = { 360, 360 }, frames = {
      turret(26), turret(26, { core = "x" }),
    } },
    { name = "turret_tell", comment = "aimed shot: barrel draws back, core and muzzle glow", durations = { 150, 230 }, frames = {
      turret(24, { core = "7x", muzzle = "x" }),
      turret(23, { core = "77", muzzle = "7", barrel = "776" }),
    } },
    { name = "turret_damaged", loop = true, durations = { 360, 180 }, frames = {
      turret(25, { mount = "6555", core = "u", barrel = "55" }),
      turret(25, { mount = "6555", core = "v", barrel = "55" }),
    } },
    { name = "turret_stub", frames = {
      { { "ball", 11, 16, 3.2, 2.6, ramp = "655" }, { "dot", 11, 16, "u" }, { "dot", 10, 19, "5" }, { "dot", 12, 19, "5" } },
    } },
    { name = "plate_idle", frames = { plate() } },
    { name = "plate_damaged", frames = { plate({ ramp = "665555", extra = { { "ray", 14, 6, 17, 10, ramp = "4" }, { "ray", 17, 10, 16, 12, ramp = "4" } } }) } },
    { name = "plate_stub", frames = {
      { { "ball", 15, 10, 2.2, 2, ramp = "55" }, { "dot", 18, 12, "5" } },
    } },
  },
}
