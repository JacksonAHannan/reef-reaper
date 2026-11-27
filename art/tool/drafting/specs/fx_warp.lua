local c = 7
local function sparks(r, len, col)
  return { { "ray", c, c - r, c, c - r - len, ramp = col }, { "ray", c, c + r, c, c + r + len, ramp = col },
           { "ray", c - r, c, c - r - len, c, ramp = col }, { "ray", c + r, c, c + r + len, c, ramp = col } }
end
local f3 = sparks(5, 1, "t") f3[#f3 + 1] = { "ring", c, c, 5, "r", gaps = 3 } f3[#f3 + 1] = { "disc", c, c, 1, ramp = "t" }
local f4 = sparks(3, 2, "ts") f4[#f4 + 1] = { "ring", c, c, 4, "s", gaps = 2 } f4[#f4 + 1] = { "disc", c, c, 1.6, ramp = "7t" }
return { w = 15, h = 15, frames = {
  { { "ray", c, c - 4, c, c + 4, ramp = "rt7tr" } },
  { { "ray", c, c - 6, c, c + 6, ramp = "rst7tsr" }, { "ray", c - 2, c, c + 2, c, ramp = "t7t" }, { "dot", c - 1, c - 1, "t" }, { "dot", c + 1, c + 1, "t" }, { "dot", c + 1, c - 1, "t" }, { "dot", c - 1, c + 1, "t" } },
  f3, f4,
  { { "ring", c, c, 2.5, "t" }, { "disc", c, c, 1.4, ramp = "7" }, { "dot", c, c - 6, "s" }, { "dot", c, c + 6, "s" }, { "dot", c - 6, c, "s" }, { "dot", c + 6, c, "s" } },
  { { "disc", c, c, 3.2, ramp = "77t" } },
} }
