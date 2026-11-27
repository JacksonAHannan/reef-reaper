-- Exact grid reflections for heading frames (scratch helper, not shipped).
-- usage: lovec mirror <file.lua> <mode>
--   anti    reflect across the anti-diagonal (x + y = n - 1): SSW -> WSW
--   symanti keep cells with x + y <= n - 1, mirror them onto the rest: SW
--   symx    keep the left half (x <= centre), mirror onto the right: S
function love.load(arg)
  local rows = assert(loadfile(arg[1]))()
  local mode = arg[2]
  local n = #rows
  assert(#rows[1] == n, "grid must be square")
  local function at(x, y) return rows[y + 1]:sub(x + 1, x + 1) end
  local out = {}
  for y = 0, n - 1 do
    local line = {}
    for x = 0, n - 1 do
      local ch
      if mode == "anti" then
        ch = at(n - 1 - y, n - 1 - x)
      elseif mode == "symanti" then
        if x + y <= n - 1 then ch = at(x, y) else ch = at(n - 1 - y, n - 1 - x) end
      elseif mode == "symx" then
        if x <= (n - 1) / 2 then ch = at(x, y) else ch = at(n - 1 - x, y) end
      else
        error("unknown mode " .. tostring(mode))
      end
      line[#line + 1] = ch
    end
    out[#out + 1] = '"' .. table.concat(line) .. '",'
  end
  print(table.concat(out, "\n"))
  love.event.quit(0)
end
