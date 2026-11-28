-- Derive a ship source from a hand-drawn hull (scratch helper, not shipped).
-- usage: lovec shipgen <spec.lua> <out.lua>
-- spec = { header, hull = {rows}, flames = { {rows}, {rows}, {rows} },
--          flameDur = {..}, hitbox = {x,y,w,h} (hull coords) }
local DARK = { e = "d", d = "c", c = "b", b = "b", ["7"] = "e", ["6"] = "5", ["5"] = "5" }
local LITE = { b = "c", c = "d", d = "e", e = "e", ["5"] = "6", ["6"] = "6" }

local function pad(rows, w, h, ox, oy)
  local out = {}
  for y = 1, h do out[y] = {} for x = 1, w do out[y][x] = "." end end
  for y, r in ipairs(rows) do
    for x = 1, #r do
      local c = r:sub(x, x)
      if c ~= "." then
        local px, py = x + ox, y + oy
        if px >= 1 and px <= w and py >= 1 and py <= h then out[py][px] = c end
      end
    end
  end
  local s = {}
  for y = 1, h do s[y] = table.concat(out[y]) end
  return s
end

local function bank(hull, steps, shift)
  local w = #hull[1]
  local mid = math.floor(w / 2) + 1
  local out = {}
  for y, r in ipairs(hull) do
    local t = {}
    for x = 1, w do t[x] = r:sub(x, x) end
    for x = 1, w do
      local c = t[x]
      for _ = 1, steps do
        if x < mid and DARK[c] then c = DARK[c] end
      end
      if x > mid and LITE[c] then c = LITE[c] end
      t[x] = c
    end
    -- compress the dipping (left) wing toward the fuselage
    for _ = 1, shift do
      for x = mid - 2, 2, -1 do t[x] = t[x - 1] end
      t[1] = "."
    end
    out[y] = table.concat(t)
  end
  return out
end

local function dash(hull, dx, trailLen, every, ramp)
  local out = {}
  for y, r in ipairs(hull) do
    local t = {}
    for x = 1, #r do t[x] = r:sub(x, x) end
    out[y] = { t = t, y = y }
  end
  return out, dx, trailLen, every, ramp
end

function love.load(arg)
  local spec = assert(loadfile(arg[1]))()
  local hull = spec.hull
  local hw, hh = #hull[1], #hull
  local fw, fh = hw + 8, hh + 5
  local ox = 4
  local function frame(rows, flame, shiftX)
    local f = pad(rows, fw, fh, ox + (shiftX or 0), 0)
    if flame then
      local fl = pad(flame, fw, fh, ox, hh)
      for y = 1, fh do
        local a, b = {}, fl[y]
        for x = 1, fw do
          local c = b:sub(x, x)
          a[x] = (c ~= ".") and c or f[y]:sub(x, x)
        end
        f[y] = table.concat(a)
      end
    end
    return f
  end
  local function trail(rows, len, every, ramp, shiftX)
    local f = frame(rows, nil, shiftX)
    for y = 1, #f do
      if y % every == 0 then
        local r = f[y]
        local last = nil
        for x = #r, 1, -1 do if r:sub(x, x) ~= "." then last = x break end end
        if last then
          local t = {}
          for x = 1, #r do t[x] = r:sub(x, x) end
          for k = 1, len do
            local x = last + k
            if x <= #r then
              local ri = math.min(#ramp, math.floor((k - 1) / len * #ramp) + 1)
              t[x] = ramp:sub(ri, ri)
            end
          end
          f[y] = table.concat(t)
        end
      end
    end
    return f
  end
  -- "stretch" smear: EVERY row is smeared behind its trailing (right) edge,
  -- where the ship came from, over `dist` pixels, fading darker with
  -- distance. No row is skipped, so the smear is one contiguous wedge whose
  -- outline follows the ship's outline (an elongated in-between, not tines).
  -- Interior gaps stay open so the hull's structure still reads, and the
  -- smear starts a ramp step darker than the hull (darker colours fade).
  local function stretch(rows, dist, ramp, shiftX)
    local f = frame(rows, nil, shiftX)
    for y = 1, #f do
      local r = f[y]
      local last = nil
      for x = #r, 1, -1 do if r:sub(x, x) ~= "." then last = x break end end
      if last then
        local t = {}
        for x = 1, #r do t[x] = r:sub(x, x) end
        for k = 1, dist do
          if last + k <= #r then
            local ri = math.min(#ramp, math.floor((k - 1) / dist * #ramp) + 1)
            t[last + k] = ramp:sub(ri, ri)
          end
        end
        f[y] = table.concat(t)
      end
    end
    return f
  end
  local dashFrames
  if spec.smear == "stretch" then
    dashFrames = { stretch(hull, 6, "ccbb", -2), stretch(hull, 3, "cb", -1) }
  else
    dashFrames = { trail(hull, 6, 2, "dcb", -2), trail(hull, 3, 3, "cb", -1) }
  end
  local anims = {
    { name = "idle", loop = true, dur = spec.flameDur, frames = {
      frame(hull, spec.flames[1]), frame(hull, spec.flames[2]), frame(hull, spec.flames[3]) } },
    { name = "bank_left", dur = { 70, 90 }, frames = { frame(bank(hull, 1, 1)), frame(bank(hull, 2, 2)) } },
    { name = "dash_left", dur = { 67, 103 }, frames = dashFrames },   -- spans DASH_TIME (0.17 s); launch frame held longer (research/dash-feel.md)
    { name = "flame", loop = true, dur = spec.flameDur, particles = spec.flameParticles, frames = {
      frame({}, spec.flames[1]), frame({}, spec.flames[2]), frame({}, spec.flames[3]) } },
  }
  local out = {}
  for line in spec.header:gmatch("[^\n]+") do out[#out + 1] = "-- " .. line end
  out[#out + 1] = "return {"
  out[#out + 1] = string.format("    frameW = %d, frameH = %d,", fw, fh)
  out[#out + 1] = string.format("    pivot = { %d, %d },", ox + math.floor(hw / 2), math.floor(hh / 2))
  local hb = spec.hitbox
  out[#out + 1] = string.format("    hitbox = { x = %d, y = %d, w = %d, h = %d },", hb[1] + ox, hb[2], hb[3], hb[4])
  if spec.sockets then
    -- Sockets are given in hull coordinates; follow each derived frame:
    -- bank compression moves the outer left part (hull x <= mid-4) right by
    -- one per step, dash frames shift everything with the hull.
    local names = {}
    for n in pairs(spec.sockets) do names[#names + 1] = n end
    table.sort(names)
    local mid0 = math.floor(hw / 2)          -- 0-based centre column
    local function bankX(x, steps)
      for _ = 1, steps do if x <= mid0 - 3 then x = x + 1 end end
      return x
    end
    local function frameTable(fx)
      local parts = {}
      for _, n in ipairs(names) do
        local p = spec.sockets[n]
        local x = fx(p[1])
        parts[#parts + 1] = string.format("%s = { %d, %d }", n, x + ox, p[2])
      end
      return "{ " .. table.concat(parts, ", ") .. " }"
    end
    local function list(fxs)
      local t = {}
      for i, f in ipairs(fxs) do t[i] = "                " .. frameTable(f) .. "," end
      return table.concat(t, "\n")
    end
    local id = function(x) return x end
    out[#out + 1] = "    meta = { sockets = {"
    out[#out + 1] = "        idle = {\n" .. list({ id, id, id }) .. "\n        },"
    out[#out + 1] = "        bank_left = {\n" .. list({ function(x) return bankX(x, 1) end, function(x) return bankX(x, 2) end }) .. "\n        },"
    out[#out + 1] = "        dash_left = {\n" .. list({ function(x) return x - 2 end, function(x) return x - 1 end }) .. "\n        },"
    out[#out + 1] = "    } },"
  end
  out[#out + 1] = "    anims = {"
  for _, a in ipairs(anims) do
    out[#out + 1] = string.format('        { name = "%s",%s durations = { %s },%s frames = {', a.name,
      a.loop and " loop = true," or "", table.concat(a.dur, ", "),
      a.particles and string.format(" particles = %q,", a.particles) or "")
    for _, f in ipairs(a.frames) do
      out[#out + 1] = "            {"
      for _, r in ipairs(f) do out[#out + 1] = '                "' .. r .. '",' end
      out[#out + 1] = "            },"
    end
    out[#out + 1] = "        } },"
  end
  out[#out + 1] = "    },"
  out[#out + 1] = "}"
  local fo = assert(io.open(arg[2], "wb"))
  fo:write(table.concat(out, "\n") .. "\n")
  fo:close()
  print("wrote " .. arg[2])
  love.event.quit(0)
end
