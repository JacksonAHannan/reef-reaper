-- RotSprite-lite draft generator for char grids (scratch helper, not shipped).
local SA, SB = 2, 5
if os.getenv("ROT_SINGLE") then SA, SB = 4, 4 end
-- usage: lovec rot <file.lua> <deg> [<deg> ...]
-- file returns { rows... }. Angles are clockwise in screen space (S -> W).
local function scale2x(g)
  local h, w = #g, #g[1]
  local function at(x, y)
    if x < 1 then x = 1 elseif x > w then x = w end
    if y < 1 then y = 1 elseif y > h then y = h end
    return g[y][x]
  end
  local out = {}
  for y = 1, h do
    local r1, r2 = {}, {}
    for x = 1, w do
      local P = at(x, y)
      local A, B, C, D = at(x, y - 1), at(x + 1, y), at(x - 1, y), at(x, y + 1)
      local e0, e1, e2, e3 = P, P, P, P
      if C == A and C ~= D and A ~= B then e0 = A end
      if A == B and A ~= C and B ~= D then e1 = B end
      if D == C and D ~= B and C ~= A then e2 = C end
      if B == D and B ~= A and D ~= C then e3 = D end
      r1[#r1 + 1] = e0; r1[#r1 + 1] = e1
      r2[#r2 + 1] = e2; r2[#r2 + 1] = e3
    end
    out[#out + 1] = r1; out[#out + 1] = r2
  end
  return out
end

function love.load(arg)
  local rows = assert(loadfile(arg[1]))()
  local g = {}
  for y, r in ipairs(rows) do g[y] = {}; for x = 1, #r do g[y][x] = r:sub(x, x) end end
  local big = scale2x(scale2x(scale2x(g)))
  local H, W = #big, #big[1]
  local h, w = #rows, #rows[1]
  for i = 2, #arg do
    local deg = tonumber(arg[i])
    local th = math.rad(deg)
    local c, s = math.cos(th), math.sin(th)
    local cx, cy = W / 2, H / 2
    print(string.format("-- rotated %g deg clockwise", deg))
    for oy = 0, h - 1 do
      local line = {}
      for ox = 0, w - 1 do
        local count = {}
        local best, bestN = ".", -1
        for sy = SA, SB do
          for sx = SA, SB do
            local px, py = ox * 8 + sx + 0.5, oy * 8 + sy + 0.5
            local dx, dy = px - cx, py - cy
            local ix = math.floor(cx + c * dx + s * dy) + 1
            local iy = math.floor(cy - s * dx + c * dy) + 1
            local ch = "."
            if ix >= 1 and iy >= 1 and ix <= W and iy <= H then ch = big[iy][ix] end
            count[ch] = (count[ch] or 0) + 1
            if count[ch] > bestN then best, bestN = ch, count[ch] end
          end
        end
        line[#line + 1] = best
      end
      print('"' .. table.concat(line) .. '",')
    end
  end
  love.event.quit(0)
end
