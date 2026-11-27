local c = 11.5
local function rays(len, dlen, ramp)
  return {
    { "ray", c, c, c, c - len, ramp = ramp }, { "ray", c, c, c, c + len, ramp = ramp },
    { "ray", c, c, c - len, c, ramp = ramp }, { "ray", c, c, c + len, c, ramp = ramp },
    { "ray", c, c, c - dlen, c - dlen, ramp = ramp }, { "ray", c, c, c + dlen, c - dlen, ramp = ramp },
    { "ray", c, c, c - dlen, c + dlen, ramp = ramp }, { "ray", c, c, c + dlen, c + dlen, ramp = ramp },
  }
end
local f2 = rays(11, 8, "77xxw")
f2[#f2 + 1] = { "disc", c, c, 4.6, ramp = "777x" }
return { w = 24, h = 24, frames = {
  { { "disc", c, c, 5.2, ramp = "7777x" } },
  f2,
  { { "disc", c - 3.5, c - 3, 4.2, ramp = "xxwsr" }, { "disc", c + 4, c - 2, 3.8, ramp = "xwwsr" },
    { "disc", c + 2, c + 4, 4.0, ramp = "xwwsr" }, { "disc", c - 3.5, c + 3, 3.6, ramp = "xwsr" },
    { "disc", c, c, 4.0, ramp = "777xw" } },
  { { "disc", c - 5, c - 4, 3.6, ramp = "wwsr" }, { "disc", c + 5, c - 3, 3.2, ramp = "wwsr" },
    { "disc", c + 3, c + 5, 3.6, ramp = "wwsr" }, { "disc", c - 4.5, c + 4.5, 3.0, ramp = "wsr" },
    { "disc", c, c - 6, 2.4, ramp = "wsr" }, { "disc", c, c, 3.0, ramp = "7xw" } },
  { { "disc", c - 6, c - 5, 3.2, ramp = "ssr" }, { "disc", c + 6, c - 4, 2.8, ramp = "ssr" },
    { "disc", c + 4, c + 6, 3.2, ramp = "ssr" }, { "disc", c - 5.5, c + 5.5, 2.6, ramp = "srr" },
    { "disc", c + 1, c - 8, 2.0, ramp = "sr" }, { "disc", c, c, 1.6, ramp = "xw" } },
  { { "disc", c - 7, c - 6, 2.8, ramp = "rq" }, { "disc", c + 7, c - 5, 2.4, ramp = "rq" },
    { "disc", c + 5, c + 7, 2.8, ramp = "rq" }, { "disc", c - 6.5, c + 6.5, 2.2, ramp = "rq" },
    { "disc", c + 1, c - 9, 1.6, ramp = "rq" }, { "dot", c, c, "w" }, { "dot", c - 1, c + 2, "v" } },
  { { "disc", c - 8, c - 7, 2.0, ramp = "q" }, { "disc", c + 8, c - 6, 1.6, ramp = "q" },
    { "disc", c + 6, c + 8, 2.0, ramp = "q" }, { "disc", c - 7, c + 7.5, 1.4, ramp = "q" },
    { "dot", c + 1, c - 10, "q" } },
} }
