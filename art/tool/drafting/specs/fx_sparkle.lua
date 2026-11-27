local c = 4
return { w = 9, h = 9, frames = {
  { { "ray", c, c - 2, c, c + 2, ramp = "x7x" }, { "ray", c - 2, c, c + 2, c, ramp = "x7x" } },
  { { "ray", c, c - 4, c, c + 4, ramp = "wx7xw" }, { "ray", c - 4, c, c + 4, c, ramp = "wx7xw" }, { "dot", c - 1, c - 1, "x" }, { "dot", c + 1, c + 1, "x" }, { "dot", c + 1, c - 1, "x" }, { "dot", c - 1, c + 1, "x" } },
  { { "ray", c - 3, c - 3, c + 3, c + 3, ramp = "w.x.w" }, { "ray", c + 3, c - 3, c - 3, c + 3, ramp = "w.x.w" }, { "dot", c, c, "x" } },
  { { "dot", c - 3, c - 2, "w" }, { "dot", c + 3, c + 2, "v" }, { "dot", c + 2, c - 3, "v" } },
} }
