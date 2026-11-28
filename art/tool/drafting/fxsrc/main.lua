-- Shape compositor that emits a complete art/src source file (scratch
-- helper, not shipped). usage: lovec fxsrc <spec.lua> <out.lua>
-- spec = { w, h, header = "...", pivot = {x,y}, hitbox = {...}, meta = {...},
--          anims = { { name, durations, loop, darkEdges, particles,
--                      frames = { { shapes... }, ... } } } }
-- shapes (painted in order):
--   { "ball", x, y, rx, ry, ramp = "tsrq" }  lit from the upper left, light->dark
--   { "disc", x, y, r, ramp = "7xw" }        radial ramp centre->rim
--   { "ellipse", x, y, rx, ry, c }           flat fill
--   { "ring", x, y, r, c, gaps = n }
--   { "ray", x1, y1, x2, y2, ramp = "..", w = 1 }  (w = thickness)
--   { "dot", x, y, c } | { "cut", x, y, r } | { "grid", x, y, rows = {...} }
--   { "mirror" }  mirror everything painted so far onto the right half
local function render(w, h, shapes)
  local g = {}
  for y = 0, h - 1 do g[y] = {} for x = 0, w - 1 do g[y][x] = "." end end
  local function put(x, y, c)
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    if c ~= nil and x >= 0 and y >= 0 and x < w and y < h then g[y][x] = c end
  end
  local L = { -0.55, -0.65, 0.52 }
  local ll = math.sqrt(L[1] ^ 2 + L[2] ^ 2 + L[3] ^ 2)
  L = { L[1] / ll, L[2] / ll, L[3] / ll }
  for _, s in ipairs(shapes) do
    local t = s[1]
    if t == "ball" or t == "ellipse" then
      local x0, y0, rx, ry = s[2], s[3], s[4], s[5]
      for py = 0, h - 1 do for px = 0, w - 1 do
        local dx, dy = (px - x0) / (rx + 0.35), (py - y0) / (ry + 0.35)
        local d2 = dx * dx + dy * dy
        if d2 <= 1 then
          if t == "ellipse" then g[py][px] = s[6] else
            local z = math.sqrt(math.max(0, 1 - d2))
            local i = dx * L[1] + dy * L[2] + z * L[3]     -- -1..1
            local n = #s.ramp
            local k = math.floor((1 - (i + 1) / 2) * n * 1.15) + 1
            if d2 > 0.8 then k = k + 1 end                  -- darker rim
            k = math.max(1, math.min(n, k))
            g[py][px] = s.ramp:sub(k, k)
          end
        end
      end end
    elseif t == "disc" or t == "cut" then
      local x0, y0, r = s[2], s[3], s[4]
      for py = 0, h - 1 do for px = 0, w - 1 do
        local d = math.sqrt((px - x0) ^ 2 + (py - y0) ^ 2)
        if d * d <= r * r + r * 0.6 then
          if t == "cut" then g[py][px] = "." else
            local n = #s.ramp
            local k = math.min(n, math.floor(d / math.max(r, 0.01) * n) + 1)
            g[py][px] = s.ramp:sub(k, k)
          end
        end
      end end
    elseif t == "ring" then
      local x0, y0, r, c = s[2], s[3], s[4], s[5]
      local steps, seen, k = math.max(8, math.floor(r * 8)), {}, 0
      for i = 0, steps - 1 do
        local a = i / steps * math.pi * 2
        local px, py = math.floor(x0 + math.cos(a) * r + 0.5), math.floor(y0 + math.sin(a) * r + 0.5)
        local key = px .. "," .. py
        if not seen[key] then
          seen[key] = true; k = k + 1
          if not s.gaps or k % s.gaps ~= 0 then put(px, py, c) end
        end
      end
    elseif t == "ray" then
      local x1, y1, x2, y2 = s[2], s[3], s[4], s[5]
      local n = math.max(math.abs(x2 - x1), math.abs(y2 - y1), 1)
      local th = s.w or 1
      for i = 0, n do
        local u = i / n
        local ri = math.min(#s.ramp, math.floor(u * #s.ramp) + 1)
        local c = s.ramp:sub(ri, ri)
        local x, y = x1 + (x2 - x1) * u, y1 + (y2 - y1) * u
        for ox = 0, th - 1 do for oy = 0, th - 1 do put(x + ox - (th - 1) / 2, y + oy - (th - 1) / 2, c) end end
      end
    elseif t == "poly" then
      -- { "poly", { {x,y}, ... }, c }: flat fill, even-odd rule at pixel centres
      local pts, c = s[2], s[3]
      for py = 0, h - 1 do for px = 0, w - 1 do
        local inside, j = false, #pts
        for i = 1, #pts do
          local xi, yi, xj, yj = pts[i][1], pts[i][2], pts[j][1], pts[j][2]
          if (yi > py) ~= (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi then inside = not inside end
          j = i
        end
        if inside then g[py][px] = c end
      end end
    elseif t == "dot" then put(s[2], s[3], s[4])
    elseif t == "grid" then
      for yy, row in ipairs(s.rows) do
        for xx = 1, #row do
          local c = row:sub(xx, xx)
          if c ~= " " and c ~= "." then put(s[2] + xx - 1, s[3] + yy - 1, c) end
          if c == "." and s.clear then put(s[2] + xx - 1, s[3] + yy - 1, ".") end
        end
      end
    elseif t == "mirror" then
      for py = 0, h - 1 do for px = 0, math.floor(w / 2) - 1 do g[py][w - 1 - px] = g[py][px] end end
    end
  end
  local rows = {}
  for y = 0, h - 1 do
    local r = {}
    for x = 0, w - 1 do r[#r + 1] = g[y][x] end
    rows[#rows + 1] = table.concat(r)
  end
  return rows
end

local function ser(v)
  if type(v) == "string" then return string.format("%q", v) end
  if type(v) ~= "table" then return tostring(v) end
  local parts, isArr = {}, #v > 0
  if isArr then for _, x in ipairs(v) do parts[#parts + 1] = ser(x) end
  else
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do parts[#parts + 1] = k .. " = " .. ser(v[k]) end
  end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

function love.load(arg)
  local spec = assert(loadfile(arg[1]))()
  if arg[3] then spec = assert(spec[arg[3]], "no sub-spec " .. arg[3]) end
  local out = {}
  for line in (spec.header or ""):gmatch("[^\n]+") do out[#out + 1] = "-- " .. line end
  out[#out + 1] = "return {"
  out[#out + 1] = "    frameW = " .. spec.w .. ", frameH = " .. spec.h .. ","
  if spec.pivot then out[#out + 1] = "    pivot = " .. ser(spec.pivot) .. "," end
  if spec.hitbox then out[#out + 1] = "    hitbox = " .. ser(spec.hitbox) .. "," end
  if spec.meta then out[#out + 1] = "    meta = " .. ser(spec.meta) .. "," end
  out[#out + 1] = "    anims = {"
  for _, a in ipairs(spec.anims) do
    if a.comment then out[#out + 1] = "        -- " .. a.comment end
    local head = "        { name = " .. string.format("%q", a.name)
    if a.loop then head = head .. ", loop = true" end
    if a.durations then head = head .. ", durations = " .. ser(a.durations) end
    if a.headings then head = head .. ", headings = " .. ser(a.headings) end
    if a.darkEdges then head = head .. ", darkEdges = " .. string.format("%q", a.darkEdges) end
    if a.particles then head = head .. ", particles = " .. string.format("%q", a.particles) end
    out[#out + 1] = head .. ", frames = {"
    for _, f in ipairs(a.frames) do
      local rows = f.rows or render(spec.w, spec.h, f)
      out[#out + 1] = "            {"
      for _, r in ipairs(rows) do out[#out + 1] = '                "' .. r .. '",' end
      out[#out + 1] = "            },"
    end
    out[#out + 1] = "        } },"
  end
  out[#out + 1] = "    },"
  out[#out + 1] = "}"
  local f = assert(io.open(arg[2], "wb"))
  f:write(table.concat(out, "\n") .. "\n")
  f:close()
  print("wrote " .. arg[2])
  love.event.quit(0)
end
