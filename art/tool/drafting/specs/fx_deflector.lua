local c = 11
return { w = 23, h = 23, frames = {
  -- pulse loop
  { { "mring", c, c, 10, lit = "e", unlit = "d", dash = 3 } },
  { { "mring", c, c, 10, lit = "7", unlit = "e", dash = 4, offset = 1 } },
  { { "mring", c, c, 10, lit = "d", unlit = "c", dash = 3, offset = 2 } },
  -- break
  { { "mring", c, c, 10, lit = "7", unlit = "7" } },
  { { "mring", c, c, 10, lit = "e", unlit = "e", dash = 3, dashAll = true } },
  { { "mring", c, c, 11, lit = "d", unlit = "d", dash = 2, dashAll = true } },
  { { "mring", c, c, 11, lit = "c", unlit = "b", keep = 5 } },
} }
