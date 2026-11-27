-- Shape compositor for effect drafts (scratch helper, not shipped).
-- usage: lovec fx <spec.lua>
-- spec returns { w = , h = , frames = { { shapes... }, ... } }
-- shapes are painted in order:
--   { "disc", x, y, r, ramp = "7xwv" }   ramp from centre to rim
--   { "ring", x, y, r, c, gaps = n }     1 px ring; gaps skips every nth px
--   { "ray", x1, y1, x2, y2, ramp = "7x" } line, ramp from start to end
--   { "dot", x, y, c }
--   { "cut", x, y, r }                   clear a disc (hollow centres)
local function inDisc(px, py, x, y, r)
  local dx, dy = px - x, py - y
  return dx * dx + dy * dy <= r * r + r * 0.6
end

function love.load(arg)
  local spec = assert(loadfile(arg[1]))()
  for fi, f in ipairs(spec.frames) do
    local g = {}
    for y = 0, spec.h - 1 do g[y] = {} for x = 0, spec.w - 1 do g[y][x] = "." end end
    local function put(x, y, c)
      x, y = math.floor(x + 0.5), math.floor(y + 0.5)
      if x >= 0 and y >= 0 and x < spec.w and y < spec.h then g[y][x] = c end
    end
    for _, s in ipairs(f) do
      local t = s[1]
      if t == "disc" or t == "cut" then
        local x, y, r = s[2], s[3], s[4]
        for py = 0, spec.h - 1 do for px = 0, spec.w - 1 do
          if inDisc(px, py, x, y, r) then
            if t == "cut" then g[py][px] = "." else
              local d = math.sqrt((px - x) ^ 2 + (py - y) ^ 2) / math.max(r, 0.01)
              local n = #s.ramp
              local i = math.min(n, math.floor(d * n) + 1)
              g[py][px] = s.ramp:sub(i, i)
            end
          end
        end end
      elseif t == "ring" then
        local x, y, r, c = s[2], s[3], s[4], s[5]
        local steps = math.max(8, math.floor(r * 8))
        local seen = {}
        local k = 0
        for i = 0, steps - 1 do
          local a = i / steps * math.pi * 2
          local px, py = math.floor(x + math.cos(a) * r + 0.5), math.floor(y + math.sin(a) * r + 0.5)
          local key = px .. "," .. py
          if not seen[key] then
            seen[key] = true
            k = k + 1
            if not s.gaps or k % s.gaps ~= 0 then put(px, py, c) end
          end
        end
      elseif t == "ray" then
        local x1, y1, x2, y2 = s[2], s[3], s[4], s[5]
        local n = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
        for i = 0, n do
          local u = n == 0 and 0 or i / n
          local ri = math.min(#s.ramp, math.floor(u * #s.ramp) + 1)
          put(x1 + (x2 - x1) * u, y1 + (y2 - y1) * u, s.ramp:sub(ri, ri))
        end
      elseif t == "mring" then
        -- midpoint circle (integer centre), pixels ordered by angle;
        -- upper-left half gets s.lit, the rest s.unlit; dash skips pixels
        local x0, y0, r = s[2], s[3], s[4]
        local pts, seen = {}, {}
        local function add(px, py)
          local k = px .. "," .. py
          if not seen[k] then seen[k] = true; pts[#pts + 1] = { px, py, math.atan2(py - y0, px - x0) } end
        end
        local x, y, err = r, 0, 1 - r
        while x >= y do
          add(x0 + x, y0 + y); add(x0 + y, y0 + x); add(x0 - y, y0 + x); add(x0 - x, y0 + y)
          add(x0 - x, y0 - y); add(x0 - y, y0 - x); add(x0 + y, y0 - x); add(x0 + x, y0 - y)
          y = y + 1
          if err < 0 then err = err + 2 * y + 1 else x = x - 1; err = err + 2 * (y - x) + 1 end
        end
        table.sort(pts, function(a, b) return a[3] < b[3] end)
        for i, p in ipairs(pts) do
          local lit = (p[1] - x0) + (p[2] - y0) < 0
          local col = lit and s.lit or s.unlit
          local skip = false
          if s.dash and (not lit or s.dashAll) then skip = ((i + (s.offset or 0)) % s.dash == 0) end
          if s.keep and ((i + (s.offset or 0)) % s.keep ~= 0) then skip = true end
          if col and not skip then put(p[1], p[2], col) end
        end
      elseif t == "dot" then
        put(s[2], s[3], s[4])
      end
    end
    print("            {")
    for y = 0, spec.h - 1 do
      local row = {}
      for x = 0, spec.w - 1 do row[#row + 1] = g[y][x] end
      print('                "' .. table.concat(row) .. '",')
    end
    print("            },")
  end
  love.event.quit(0)
end
