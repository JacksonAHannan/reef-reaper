-- Three-shear (Paeth) rotation of a char grid: every pixel is kept exactly
-- once, so clusters and colors survive. Scratch helper, not shipped.
-- usage: lovec shear <file.lua> <deg> [...]   (clockwise, screen space)
function love.load(arg)
  local rows = assert(loadfile(arg[1]))()
  local h, w = #rows, #rows[1]
  local cx, cy = (w - 1) / 2, (h - 1) / 2
  for i = 2, #arg do
    local th = math.rad(tonumber(arg[i]))
    local a = -math.tan(th / 2)
    local b = math.sin(th)
    local out = {}
    for y = 1, h do out[y] = {} for x = 1, w do out[y][x] = "." end end
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local ch = rows[y + 1]:sub(x + 1, x + 1)
        if ch ~= "." then
          -- clockwise in screen space == counter-clockwise in math coords
          -- with y down; use shears x += a*y, y += b*x, x += a*y
          local dx, dy = x - cx, y - cy
          dx = dx + math.floor(a * dy + 0.5)
          dy = dy + math.floor(b * dx + 0.5)
          dx = dx + math.floor(a * dy + 0.5)
          local nx, ny = math.floor(dx + cx + 0.5), math.floor(dy + cy + 0.5)
          if nx >= 0 and ny >= 0 and nx < w and ny < h then out[ny + 1][nx + 1] = ch end
        end
      end
    end
    print("-- shear-rotated " .. arg[i])
    for y = 1, h do print('"' .. table.concat(out[y]) .. '",') end
  end
  love.event.quit(0)
end
