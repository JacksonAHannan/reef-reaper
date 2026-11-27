local c = 15.5
local function rays(len, dlen, ramp)
  return {
    { "ray", c, c, c, c - len, ramp = ramp }, { "ray", c, c, c, c + len, ramp = ramp },
    { "ray", c, c, c - len, c, ramp = ramp }, { "ray", c, c, c + len, c, ramp = ramp },
    { "ray", c, c, c - dlen, c - dlen, ramp = ramp }, { "ray", c, c, c + dlen, c - dlen, ramp = ramp },
    { "ray", c, c, c - dlen, c + dlen, ramp = ramp }, { "ray", c, c, c + dlen, c + dlen, ramp = ramp },
  }
end
local f2 = rays(15, 11, "77xxww")
f2[#f2 + 1] = { "disc", c, c, 6.2, ramp = "7777x" }
local function bubbles(d, r, ramp, centre, cr)
  return {
    { "disc", c - d, c - d * 0.8, r, ramp = ramp }, { "disc", c + d * 1.1, c - d * 0.6, r * 0.9, ramp = ramp },
    { "disc", c + d * 0.6, c + d * 1.1, r, ramp = ramp }, { "disc", c - d * 1.0, c + d * 0.9, r * 0.85, ramp = ramp },
    { "disc", c + 0.5, c - d * 1.4, r * 0.7, ramp = ramp }, { "disc", c - d * 1.5, c + 0.5, r * 0.65, ramp = ramp },
    { "disc", c, c, cr, ramp = centre },
  }
end
return { w = 32, h = 32, frames = {
  { { "disc", c, c, 7, ramp = "77777x" } },
  f2,
  bubbles(4.5, 5.5, "xxwwsr", "7777xw", 5.5),
  bubbles(6.5, 4.8, "xwwsr", "77xw", 4.0),
  bubbles(8.5, 4.2, "wwssr", "xw", 2.6),
  bubbles(10, 3.6, "ssrr", "w", 1.2),
  bubbles(11.5, 3.0, "rrq", "v", 0.6),
  { { "disc", c - 12, c - 10, 2.2, ramp = "q" }, { "disc", c + 13, c - 7, 1.8, ramp = "q" },
    { "disc", c + 7, c + 13, 2.2, ramp = "q" }, { "disc", c - 11, c + 11, 1.6, ramp = "q" }, { "dot", c, c - 14, "q" } },
} }
