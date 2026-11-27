local cx = 31
local function core(o)
  o = o or {}
  local t = {
    { "ray", cx, 9, cx + (o.tail or 0), 0, ramp = "rs", w = 2 },
    { "ellipse", cx, 21, 10, 13, "r" },
    { "ball", cx, 20, 9, 12.5, ramp = o.body or "tssssr" },
  }
  for k = -2, 2 do
    local len = (k == 0) and 6 or ((math.abs(k) == 1) and 4 or 3)
    local bx = cx + k * 3
    t[#t + 1] = { "ray", bx, 12, bx + k * (o.crownSpread or 1), 12 - len - (o.crownUp or 0), ramp = o.crown or "wx" }
  end
  t[#t + 1] = { "ball", cx, 13, 4, 2.4, ramp = o.crownBase or "xwv" }
  t[#t + 1] = { "disc", cx, 22, o.er or 2.8, ramp = o.eye or "7xwp" }
  t[#t + 1] = { "disc", cx - 5, 25, 1.3, ramp = o.eye2 or "xp" }
  t[#t + 1] = { "disc", cx + 5, 25, 1.3, ramp = o.eye2 or "xp" }
  t[#t + 1] = { "ball", cx, 31, 3, 1.5, ramp = "sr" }
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end
local function wing(tipY, o)
  o = o or {}
  local t = {}
  local pts = { { 22, 18, 6, 6 }, { 17, 20, 5.5, 5 }, { 12, 22 + (tipY - 30) * 0.3, 4.5, 4.2 },
                { 7, 24 + (tipY - 30) * 0.6, 3.5, 3.2 }, { 3, tipY - 4, 2.4, 2.2 } }
  for _, p in ipairs(pts) do t[#t + 1] = { "ball", p[1], p[2], p[3], p[4], ramp = o.ramp or "tssr" } end
  t[#t + 1] = { "ray", 24, 13, 2, tipY - 6, ramp = o.edge or "tt" }
  t[#t + 1] = { "ray", 3, tipY - 5, 1, tipY - 1, ramp = "s" }
  for _, s in ipairs(o.spots or { { "dot", 16, 20, "x" }, { "dot", 11, 23, "w" }, { "dot", 20, 21, "w" } }) do t[#t + 1] = s end
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end
local function tendril(ex, ey, o)
  o = o or {}
  return {
    { "ray", 25, 30, 22, 36, ramp = "sr", w = 2 },
    { "ray", 22, 36, ex + 1, ey - 2, ramp = "sr", w = 2 },
    { "ball", ex, ey, 2.8, 2.6, ramp = o.pod or "xwvu" },
    { "dot", ex, ey + 2, o.tip or "u" },
  }
end
return {
  w = 63, h = 48, pivot = { 31, 20 },
  header = [[
Boss 3 (sector 3): Tidemother, the manta queen of the reef. 63x48 (odd
width; the brief suggested about 64x48). The most parts and motion:
  core_*     crowned body with a three-eye cluster and a trailing tail
  wing_*     LEFT wing (mirror for the right), destroyable
  tendril_*  LEFT stinger tendril turret (mirror for the right)
The wings beat on a three-frame cycle with an uneven hold, the tendrils
curl on their own clock and the crown flares on the core clock, so nothing
starts or stops together (overlapping action). Tells: the crown rises and
the eyes heat before the beam volley; a wing cups upward before its sweep;
a tendril coils back and its stinger glows before a snipe. Static boss:
upper-left light. Generated from shape specs with a scratch compositor,
then kept as literal grids.]],
  meta = {
    parts = { core = { x = 21, y = 7, w = 21, h = 28 }, wing_l = { x = 0, y = 12, w = 26, h = 22 },
              tendril_l = { x = 15, y = 29, w = 12, h = 16 } },
    mirror = { wing_r = "wing_l", tendril_r = "tendril_l" },
    layers = {
      { name = "wing_l", anims = { "wing_idle", "wing_tell", "wing_damaged", "wing_stub" } },
      { name = "wing_r", anims = { "wing_idle", "wing_tell", "wing_damaged", "wing_stub" }, flip = true },
      { name = "tendril_l", anims = { "tendril_idle", "tendril_tell", "tendril_damaged", "tendril_stub" } },
      { name = "tendril_r", anims = { "tendril_idle", "tendril_tell", "tendril_damaged", "tendril_stub" }, flip = true },
      { name = "core", anims = { "core_idle", "core_tell", "core_damaged" } },
    },
  },
  anims = {
    { name = "core_idle", loop = true, durations = { 460, 260, 340 }, frames = {
      core({}), core({ tail = 1, crownUp = 1 }), core({ tail = -1, eye = "x7wp" }),
    } },
    { name = "core_tell", comment = "beam volley: crown rises and flares, eyes heat", durations = { 220, 300, 70 }, frames = {
      core({ crownUp = 2, crown = "xx", eye = "77xp", eye2 = "7x" }),
      core({ crownUp = 3, crownSpread = 2, crown = "x7", crownBase = "7xw", eye = "777p", er = 3.2, eye2 = "77" }),
      core({ crownUp = 1, crownSpread = 2, crown = "77", crownBase = "77x", eye = "7777", er = 3.4, eye2 = "77" }),
    } },
    { name = "core_damaged", loop = true, durations = { 400, 200 }, frames = {
      core({ body = "sssrrr", crown = "vw", extra = { { "ray", 26, 14, 29, 19, ramp = "q" }, { "ray", 35, 24, 37, 28, ramp = "q" } } }),
      core({ body = "sssrrr", crown = "vw", eye = "xwvp", tail = 1, extra = { { "ray", 26, 14, 29, 19, ramp = "q" }, { "ray", 35, 24, 37, 28, ramp = "q" } } }),
    } },
    { name = "wing_idle", loop = true, durations = { 380, 200, 300 }, frames = {
      wing(30), wing(34), wing(27),
    } },
    { name = "wing_tell", comment = "sweep: the wing cups upward and its spots kindle", durations = { 180, 260 }, frames = {
      wing(24, { spots = { { "dot", 16, 18, "7" }, { "dot", 11, 20, "x" }, { "dot", 20, 20, "x" } } }),
      wing(22, { edge = "77", spots = { { "dot", 16, 17, "7" }, { "dot", 11, 19, "7" }, { "dot", 20, 19, "7" } } }),
    } },
    { name = "wing_damaged", loop = true, durations = { 380, 300 }, frames = {
      wing(31, { ramp = "ssrr", extra = { { "cut", 12, 24, 1.6 }, { "cut", 6, 27, 1.2 } } }),
      wing(33, { ramp = "ssrr", extra = { { "cut", 12, 25, 1.6 }, { "cut", 6, 28, 1.2 } } }),
    } },
    { name = "wing_stub", frames = {
      { { "ball", 21, 18, 4, 4, ramp = "srr" }, { "ray", 18, 21, 15, 23, ramp = "r" } },
    } },
    { name = "tendril_idle", loop = true, durations = { 300, 420 }, frames = {
      tendril(18, 42), tendril(20, 43),
    } },
    { name = "tendril_tell", comment = "snipe: the tendril coils back, the stinger glows", durations = { 170, 250 }, frames = {
      tendril(21, 38, { pod = "7xwv", tip = "x" }),
      tendril(22, 37, { pod = "77xw", tip = "7" }),
    } },
    { name = "tendril_damaged", loop = true, durations = { 300, 200 }, frames = {
      tendril(18, 42, { pod = "wvuu" }), tendril(19, 42, { pod = "vvuu" }),
    } },
    { name = "tendril_stub", frames = {
      { { "ray", 25, 30, 23, 34, ramp = "sr", w = 2 }, { "dot", 22, 35, "r" } },
    } },
  },
}
