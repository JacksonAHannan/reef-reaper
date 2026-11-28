local cx = 31

-- Core: manta body with a flat head, cephalic lobes at the front (S), a
-- short crest of spines at the back, and a whip tail trailing behind.
local function core(o)
  o = o or {}
  local t = {
    { "ray", cx, 13, cx + (o.tail or 0), 1, ramp = "rrs", w = 1 },
    { "ellipse", cx, 24, 9, 12, "r" },
    { "ball", cx, 23, 8.5, 11.5, ramp = o.body or "tssssr" },
  }
  for k = -2, 2 do
    local len = (k == 0) and 4 or ((math.abs(k) == 1) and 3 or 2)
    local bx = cx + k * 2.5
    t[#t + 1] = { "ray", bx, 13, bx + k * 0.5 * (o.crownSpread or 1), 13 - len - (o.crownUp or 0), ramp = o.crown or "wx" }
  end
  t[#t + 1] = { "ball", cx, 14, 3.5, 2, ramp = o.crownBase or "xwv" }
  -- broad flat head: a wide plate with two short rounded cephalic paddles
  -- at its corners (thin hanging lobes read as legs, so the paddles hug
  -- the head instead), and a mouth slit between them
  local lobe = o.lobe or 0
  t[#t + 1] = { "ball", cx - 5 - lobe, 35, 2.4, 1.8, ramp = "tsr" }
  t[#t + 1] = { "ball", cx + 5 + lobe, 35, 2.4, 1.8, ramp = "ssr" }
  t[#t + 1] = { "ball", cx, 34, 6, 2.2, ramp = "ssr" }
  t[#t + 1] = { "ray", cx - 2, 35, cx + 2, 35, ramp = "q" }
  t[#t + 1] = { "disc", cx, 28, o.er or 2.8, ramp = o.eye or "7xwp" }
  t[#t + 1] = { "disc", cx - 4.5, 31, 1.3, ramp = o.eye2 or "xp" }
  t[#t + 1] = { "disc", cx + 4.5, 31, 1.3, ramp = o.eye2 or "xp" }
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end

-- Left pectoral wing: a broad triangle merged into the body along its whole
-- length (manta), tip swept back and out. tipX/tipY move the tip.
local function wing(tipX, tipY, o)
  o = o or {}
  local dy = tipY - 14
  local t = {
    { "poly", { { 25, 15 }, { 15, 13 + dy * 0.4 }, { tipX, tipY }, { tipX + 2, tipY + 4 },
                { 10, 25 + dy * 0.3 }, { 17, 31 }, { 25, 36 } }, o.base or "s" },
    -- light band along the trailing (upper) edge
    { "poly", { { 25, 16 }, { 15, 14 + dy * 0.4 }, { tipX + 1, tipY + 1 }, { tipX + 3, tipY + 3 },
                { 15, 17 + dy * 0.4 }, { 25, 20 } }, o.band or "t" },
    -- darker rim along the leading (front) edge
    { "ray", tipX + 2, tipY + 4, 10, 25 + dy * 0.3, ramp = o.rim or "r" },
    { "ray", 10, 25 + dy * 0.3, 17, 31, ramp = o.rim or "r" },
    { "ray", 17, 31, 24, 36, ramp = o.rim or "r" },
  }
  for _, s in ipairs(o.spots or { { "dot", 15, 21, "x" }, { "dot", 11, 20, "w" }, { "dot", 19, 25, "w" } }) do
    t[#t + 1] = s
  end
  for _, s in ipairs(o.extra or {}) do t[#t + 1] = s end
  return t
end

-- Left tendril turret: a fringe of three wavy, tapering strands rooted along
-- the wing's trailing edge and streaming back (up and out), like the Drone's
-- trailing fringe. No end bulbs (two thin clubbed lines read as insect
-- antennae); the stinger is the strand tips, lit only when it matters.
-- ph shifts the wave; len scales the strands (coiling shortens them).
local function tendril(ph, o)
  o = o or {}
  local t = {}
  local roots = { { 24, 15, 13 }, { 20, 14, 11 }, { 16, 13, 9 } }
  local dx, dy = -0.55, -0.83          -- streaming direction (up and out)
  local px, py = 0.83, -0.55           -- perpendicular, for the wave
  for si, r in ipairs(roots) do
    local len = r[3] * (o.len or 1)
    local prevx, prevy = r[1], r[2]
    local steps = math.floor(len / 2)
    for k = 1, steps do
      local s = k * 2
      local wave = math.sin(s * 0.55 + ph * 1.6 + si) * (o.amp or 1.2)
      local x = r[1] + dx * s + px * wave
      local y = r[2] + dy * s + py * wave
      local last = (k == steps)
      local c = (k <= 2) and (o.root or "s") or (last and (o.tip or "r") or (o.mid or "r"))
      t[#t + 1] = { "ray", prevx, prevy, x, y, ramp = c, w = (k == 1) and 2 or 1 }
      prevx, prevy = x, y
    end
  end
  return t
end

return {
  w = 63, h = 48, pivot = { 31, 20 },
  header = [[
Boss 3 (sector 3): Tidemother, the manta queen of the reef. 63x48 (odd
width; the brief suggested about 64x48). The most parts and motion:
  core_*     manta body: flat head with cephalic lobes at the front, a
             three-eye cluster, a crest of spines and a whip tail behind
  wing_*     LEFT pectoral wing (mirror for the right), destroyable; a broad
             triangle merged into the body, tip swept back like a ray
  tendril_*  LEFT stinger tendril turret (mirror for the right): a fringe
             of three wavy strands trailing off the wing, like the Drone fringe
The wings beat on a three-frame cycle with an uneven hold, the tendrils
wave on their own clock and the crest flares on the core clock, so nothing
starts or stops together (overlapping action). Tells: the crest rises and
the eyes heat before the beam volley; a wing cups upward before its sweep;
the tendrils coil and their tips glow before a snipe. Static boss:
upper-left light. Generated from shape specs with a scratch compositor,
then kept as literal grids.]],
  meta = {
    parts = { core = { x = 22, y = 8, w = 19, h = 30 }, wing_l = { x = 2, y = 9, w = 23, h = 28 },
              tendril_l = { x = 13, y = 5, w = 13, h = 12 } },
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
      core({}), core({ tail = 1, crownUp = 1, lobe = 1 }), core({ tail = -1, eye = "x7wp" }),
    } },
    { name = "core_tell", comment = "beam volley: crest rises and flares, eyes heat", durations = { 220, 300, 70 }, frames = {
      core({ crownUp = 1, crown = "xx", eye = "77xp", eye2 = "7x", lobe = 1 }),
      core({ crownUp = 2, crownSpread = 2, crown = "x7", crownBase = "7xw", eye = "777p", er = 3.2, eye2 = "77", lobe = 1 }),
      core({ crownUp = 1, crownSpread = 2, crown = "77", crownBase = "77x", eye = "7777", er = 3.4, eye2 = "77" }),
    } },
    { name = "core_damaged", loop = true, durations = { 400, 200 }, frames = {
      core({ body = "sssrrr", crown = "vw", extra = { { "ray", 27, 18, 29, 22, ramp = "q" }, { "ray", 34, 24, 36, 28, ramp = "q" } } }),
      core({ body = "sssrrr", crown = "vw", eye = "xwvp", tail = 1, extra = { { "ray", 27, 18, 29, 22, ramp = "q" }, { "ray", 34, 24, 36, 28, ramp = "q" } } }),
    } },
    { name = "wing_idle", loop = true, durations = { 380, 200, 300 }, frames = {
      wing(2, 14), wing(2, 18), wing(3, 10),
    } },
    { name = "wing_tell", comment = "sweep: the wing cups upward (tip in and up) and its spots kindle", durations = { 180, 260 }, frames = {
      wing(6, 10, { spots = { { "dot", 15, 21, "7" }, { "dot", 11, 20, "x" }, { "dot", 19, 25, "x" } } }),
      wing(9, 8, { band = "7", spots = { { "dot", 15, 21, "7" }, { "dot", 12, 19, "7" }, { "dot", 19, 25, "7" } } }),
    } },
    { name = "wing_damaged", loop = true, durations = { 380, 300 }, frames = {
      wing(2, 15, { base = "r", band = "s", extra = { { "cut", 12, 21, 1.6 }, { "cut", 18, 27, 1.2 } } }),
      wing(2, 17, { base = "r", band = "s", extra = { { "cut", 12, 22, 1.6 }, { "cut", 18, 28, 1.2 } } }),
    } },
    { name = "wing_stub", frames = {
      { { "poly", { { 25, 16 }, { 21, 18 }, { 19, 23 }, { 21, 29 }, { 25, 33 } }, "r" },
        { "dot", 20, 21, "s" }, { "dot", 20, 26, "s" } },
    } },
    { name = "tendril_idle", loop = true, durations = { 300, 420 }, frames = {
      tendril(0), tendril(1.2),
    } },
    { name = "tendril_tell", comment = "snipe: the tendril coils back, the stinger glows", durations = { 170, 250 }, frames = {
      tendril(0.6, { len = 0.75, amp = 2.0, tip = "x" }),
      tendril(1.0, { len = 0.6, amp = 2.4, tip = "7", mid = "s" }),
    } },
    { name = "tendril_damaged", loop = true, durations = { 300, 200 }, frames = {
      tendril(0, { len = 0.8, root = "r", tip = "u" }), tendril(1.2, { len = 0.75, root = "r", tip = "u" }),
    } },
    { name = "tendril_stub", frames = {
      tendril(0, { len = 0.35, root = "r" }),
    } },
  },
}
