local c = 11.5
local function shards(r1, r2, ramp)
  local t = {}
  for i = 0, 7 do
    local a = i * math.pi / 4 + math.pi / 8
    t[#t + 1] = { "ray", c + math.cos(a) * r1, c + math.sin(a) * r1, c + math.cos(a) * r2, c + math.sin(a) * r2, ramp = ramp }
  end
  return t
end
local f2 = shards(5, 8, "7e")
f2[#f2 + 1] = { "ring", c, c, 4, "e" }
f2[#f2 + 1] = { "disc", c, c, 1.5, ramp = "7" }
local f3 = shards(7, 10, "ed")
f3[#f3 + 1] = { "ring", c, c, 7, "d", gaps = 2 }
local f4 = shards(9, 11, "dc")
return { w = 24, h = 24, frames = {
  { { "disc", c, c, 3.4, ramp = "77e" }, { "ring", c, c, 5.5, "e" } },
  f2, f3, f4,
  { { "dot", c + 10, c - 4, "c" }, { "dot", c - 10, c + 4, "c" }, { "dot", c - 4, c - 10, "b" },
    { "dot", c + 4, c + 10, "b" }, { "dot", c + 8, c + 8, "c" }, { "dot", c - 8, c - 8, "b" } },
} }
