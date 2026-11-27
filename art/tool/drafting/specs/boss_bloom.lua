local cx, cy = 23, 13
local function petals(r, ramp, skip)
  local t = {}
  for k = 0, 7 do
    if k ~= 2 then
      local a = k * math.pi / 4
      local sz = (k == 0 or k == 4) and 2.9 or ((k == 6) and 2.6 or 2.0)
      t[#t + 1] = { "ball", cx + math.cos(a) * r, cy + math.sin(a) * r * 0.95, sz, sz, ramp = ramp or "tsr" }
    end
  end
  return t
end
local function core(o)
  local t = petals(o.pr, o.pramp)
  t[#t + 1] = { "ellipse", cx, cy, 9.3, 8.8, "r" }
  t[#t + 1] = { "ball", cx, cy, 8.5, 8, ramp = o.bulb or "tsssr" }
  t[#t + 1] = { "ball", cx, cy + 8, 3, 1.6, ramp = "sr" }                  -- lip (front)
  t[#t + 1] = { "disc", cx, cy + 1, o.er or 3.6, ramp = o.eye or "7xwvp" }
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end
local function arm(px, py, o)
  o = o or {}
  local t = {
    { "ray", 16, 14, px + 2, py - 3, ramp = "ssr", w = 3 },
    { "ball", px - 3, py - 2, 2, 1.6, ramp = "tsr" }, { "ball", px + 3, py - 3, 2, 1.6, ramp = "sr" },
    { "ball", px, py, 4.5, 4, ramp = o.pod or "xwwvu" },
    { "disc", px, py + 2, 1.2, ramp = o.mouth or "pu" },
  }
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end
return {
  w = 47, h = 32, pivot = { 23, 13 },
  header = [[
Boss 1 (sector 1): Bloom Matriarch, a giant anemone polyp. 47x32 (odd
width keeps a centre column; the brief suggested about 48x32).
Built from parts that share one frame size, so the engine draws each
part's current animation at the same origin and they move on their own
clocks (overlapping action):
  core_*  bulb, petal crown and the great eye (fires orb volleys)
  arm_*   the LEFT petal-pod turret; draw the same frames mirrored around
          the centre column for the right arm
A destroyed arm switches to arm_stub. Static boss: upper-left light.
Tells: the crown pulls in and the eye heats before a volley; a pod draws
back and glows before its sweep. Generated from shape specs with a
scratch compositor, then kept as literal grids.]],
  meta = {
    parts = { core = { x = 14, y = 4, w = 19, h = 19 }, arm_l = { x = 0, y = 17, w = 11, h = 10 } },
    mirror = { arm_r = "arm_l" },
    layers = {

      { name = "arm_l", anims = { "arm_idle", "arm_tell", "arm_damaged", "arm_stub" } },
      { name = "arm_r", anims = { "arm_idle", "arm_tell", "arm_damaged", "arm_stub" }, flip = true },
      { name = "core", anims = { "core_idle", "core_tell", "core_damaged" } },
    },
  },
  anims = {
    { name = "core_idle", loop = true, durations = { 520, 320 }, frames = {
      core({ pr = 10.5 }),
      core({ pr = 11.2, eye = "x7wvp" }),
    } },
    { name = "core_tell", comment = "orb volley: crown pulls in, eye heats, then flares", durations = { 180, 260, 70 }, frames = {
      core({ pr = 9.6, eye = "77xwp", er = 3.8 }),
      core({ pr = 9.4, eye = "777xp", er = 4.0, pramp = "tts" }),
      core({ pr = 12.0, eye = "7777p", er = 4.0, pramp = "ttsr" }),
    } },
    { name = "core_damaged", loop = true, durations = { 420, 180 }, frames = {
      core({ pr = 10.5, pramp = "srr", bulb = "ssrr", extra = {
        { "ray", 18, 8, 21, 11, ramp = "q" }, { "ray", 27, 16, 29, 19, ramp = "q" }, { "ray", 26, 7, 28, 9, ramp = "q" } } }),
      core({ pr = 10.5, pramp = "srr", bulb = "ssrr", eye = "xwvvp", extra = {
        { "ray", 18, 8, 21, 11, ramp = "q" }, { "ray", 27, 16, 29, 19, ramp = "q" }, { "ray", 26, 7, 28, 9, ramp = "q" } } }),
    } },
    { name = "arm_idle", loop = true, durations = { 440, 300 }, frames = {
      arm(5, 22), arm(5, 23),
    } },
    { name = "arm_tell", comment = "sweep shot: the pod draws back and glows", durations = { 160, 240 }, frames = {
      arm(7, 20, { pod = "7xwvu", mouth = "x7" }),
      arm(7, 19, { pod = "77xwv", mouth = "77" }),
    } },
    { name = "arm_damaged", loop = true, durations = { 440, 300 }, frames = {
      arm(5, 22, { pod = "wvvuu", extra = { { "ray", 3, 20, 6, 23, ramp = "p" } } }),
      arm(5, 23, { pod = "wvvuu", extra = { { "ray", 3, 21, 6, 24, ramp = "p" } } }),
    } },
    { name = "arm_stub", frames = {
      { { "ray", 16, 14, 12, 18, ramp = "sr", w = 3 }, { "dot", 11, 19, "r" }, { "dot", 12, 20, "r" } },
    } },
  },
}
