local c = 7.5
local function rays(len, dlen, ramp)
  return {
    { "ray", c, c, c, c - len, ramp = ramp }, { "ray", c, c, c, c + len, ramp = ramp },
    { "ray", c, c, c - len, c, ramp = ramp }, { "ray", c, c, c + len, c, ramp = ramp },
    { "ray", c, c, c - dlen, c - dlen, ramp = ramp }, { "ray", c, c, c + dlen, c - dlen, ramp = ramp },
    { "ray", c, c, c - dlen, c + dlen, ramp = ramp }, { "ray", c, c, c + dlen, c + dlen, ramp = ramp },
  }
end
local f2 = rays(7, 5, "7xxw")
f2[#f2 + 1] = { "disc", c, c, 3.2, ramp = "77x" }
return { w = 16, h = 16, frames = {
  { { "disc", c, c, 3.4, ramp = "777x" } },
  f2,
  { { "disc", c - 2.5, c - 2, 2.8, ramp = "xwsr" }, { "disc", c + 2.5, c - 1.5, 2.6, ramp = "xwsr" },
    { "disc", c + 1.5, c + 2.5, 2.8, ramp = "xwsr" }, { "disc", c - 2, c + 2, 2.4, ramp = "wsr" },
    { "disc", c, c, 2.6, ramp = "77xw" } },
  { { "disc", c - 3.5, c - 3, 2.4, ramp = "wsr" }, { "disc", c + 3.5, c - 2.5, 2.2, ramp = "wsr" },
    { "disc", c + 2.5, c + 3.5, 2.4, ramp = "wsr" }, { "disc", c - 3, c + 3, 2.0, ramp = "srr" },
    { "disc", c, c, 1.8, ramp = "xw" } },
  { { "disc", c - 4.5, c - 4, 2.0, ramp = "rq" }, { "disc", c + 4.5, c - 3.5, 1.8, ramp = "rq" },
    { "disc", c + 3.5, c + 4.5, 2.0, ramp = "rq" }, { "disc", c - 4, c + 4, 1.6, ramp = "rq" },
    { "dot", c, c - 1, "w" }, { "dot", c + 1, c + 1, "v" } },
  { { "disc", c - 5, c - 5, 1.2, ramp = "q" }, { "disc", c + 5, c - 4.5, 1.0, ramp = "q" },
    { "disc", c + 4.5, c + 5, 1.2, ramp = "q" }, { "dot", c - 5, c + 5, "q" } },
} }
