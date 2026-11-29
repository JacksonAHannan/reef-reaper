-- Derive a player-creature source from one straight base pose (scratch
-- helper, not shipped). It replaces shipgen for the four creatures.
-- usage: lovec creaturegen <spec.lua> <out.lua>
--
-- The creature swims by bending, so every pose is the base body with each
-- row shifted sideways (and, for the dash lunge, a few rows repeated to
-- stretch it). Sockets ride on the same transform, so mutations follow the
-- body in every frame.
--
-- spec = {
--   header   = { "comment line", ... },
--   frameW, frameH, pivot = {x, y}, hitbox = {x, y, w, h},  -- frame pixels
--   origin   = {x, y},        -- where body (0, 0) lands in the frame
--   body     = { rows },      -- straight base pose, facing up
--   sockets  = { name = {x, y} },  -- body coordinates, all 10 names
--   flex     = "0001...",     -- per body row, 0-9: how far the row swings
--   lean     = "9876...",     -- per body row, 0-9: how far it leans into a turn
--   wave     = 0.5,           -- radians per body row of the idle wave
--   idle     = { durations = {...}, frames = { {amp=, phase=, edits=} } },
--   bank     = { durations = {...}, frames = { {head=, tail=, edits=} } },
--   dash     = { durations = {...}, frames = { {head=, tail=, stretch={rows}, lift=, edits=} } },
--   flame    = { durations = {...}, particles = "why", frames = { {rows} } },  -- optional
--   glow     = { rows },      -- optional emissive base pose, the body's size;
--                             -- bent exactly like the body into <anim>_glow
--   glowParticles = "why",    -- the particles note for the _glow animations
-- }
-- edits = { {x, y, "c"}, ... } in body coordinates, applied before bending.
-- A frame's glowEdits do the same to the glow pose (a travelling light).
-- flame_glow copies the flame frames (the wake is drawn by code in play).
-- Offsets: idle   amp * flex(r) * sin(phase + wave * r)
--          bank   -head * lean(r) + tail * flex(r)   (negative = left)
-- stretch repeats the listed body rows (the rows below move down); lift
-- moves the whole body up by that many rows first (the lunge reaches forward).

local function digit(s, i)
    local c = s:sub(i, i)
    return (c == "" and 0 or tonumber(c)) / 9
end

local function round(v) return math.floor(v + 0.5) end

local function applyEdits(body, edits)
    local g = {}
    for y, r in ipairs(body) do
        g[y] = {}
        for x = 1, #r do g[y][x] = r:sub(x, x) end
    end
    for _, e in ipairs(edits or {}) do
        local x, y, c = e[1] + 1, e[2] + 1, e[3]
        if g[y] and x >= 1 and x <= #g[y] then g[y][x] = c end
    end
    return g
end

-- Place a bent body into a frame. offsets[r] per body row (1-based);
-- rowsOut lists, for each output row in order, the body row it shows.
local function place(spec, grid, offsets, rowsOut, lift)
    local W, H = spec.frameW, spec.frameH
    local out = {}
    for y = 1, H do out[y] = {} for x = 1, W do out[y][x] = "." end end
    local ox, oy = spec.origin[1], spec.origin[2] - (lift or 0)
    for i, r in ipairs(rowsOut) do
        local fy = oy + i
        for x, c in ipairs(grid[r]) do
            if c ~= "." then
                local fx = ox + x + offsets[r]
                assert(fx >= 1 and fx <= W and fy >= 1 and fy <= H,
                    string.format("pixel leaves the frame: body (%d,%d) -> (%d,%d)", x - 1, r - 1, fx - 1, fy - 1))
                out[fy][fx] = c
            end
        end
    end
    local s = {}
    for y = 1, H do s[y] = table.concat(out[y]) end
    return s
end

local function sockets(spec, offsets, rowsOut, lift)
    -- the first output row that shows each body row
    local firstOut = {}
    for i, r in ipairs(rowsOut) do
        if not firstOut[r] then firstOut[r] = i end
    end
    local t = {}
    for name, p in pairs(spec.sockets) do
        local r = p[2] + 1
        local fy = spec.origin[2] - (lift or 0) + firstOut[r] - 1
        local fx = spec.origin[1] + p[1] + offsets[r]
        t[name] = { fx, fy }
    end
    return t
end

local function rowsFor(n, stretch)
    local rep = {}
    for _, r in ipairs(stretch or {}) do rep[r + 1] = (rep[r + 1] or 0) + 1 end
    local rows = {}
    for r = 1, n do
        rows[#rows + 1] = r
        for _ = 1, rep[r] or 0 do rows[#rows + 1] = r end
    end
    return rows
end

local function socketLine(t)
    local names = {}
    for k in pairs(t) do names[#names + 1] = k end
    table.sort(names)
    local parts = {}
    for _, k in ipairs(names) do parts[#parts + 1] = string.format("%s = { %d, %d }", k, t[k][1], t[k][2]) end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local function emitFrames(lines, frames)
    for _, f in ipairs(frames) do
        lines[#lines + 1] = "            {"
        for _, r in ipairs(f) do lines[#lines + 1] = '                "' .. r .. '",' end
        lines[#lines + 1] = "            },"
    end
end

local function nums(t)
    local s = {}
    for i, v in ipairs(t) do s[i] = tostring(v) end
    return table.concat(s, ", ")
end

function love.load(arg)
    local spec = assert(loadfile(arg[1]))()
    local n = #spec.body
    local anims, sock = {}, {}

    if spec.glow then assert(#spec.glow == n, "glow must have as many rows as body") end
    local glowAnims = {}

    local idle, idleGlow = {}, {}
    sock.idle = {}
    for _, f in ipairs(spec.idle.frames) do
        local off = {}
        for r = 1, n do
            off[r] = round(f.amp * digit(spec.flex, r) * math.sin(f.phase + spec.wave * (r - 1)))
        end
        local rows = rowsFor(n)
        idle[#idle + 1] = place(spec, applyEdits(spec.body, f.edits), off, rows)
        if spec.glow then idleGlow[#idleGlow + 1] = place(spec, applyEdits(spec.glow, f.glowEdits), off, rows) end
        sock.idle[#sock.idle + 1] = sockets(spec, off, rows)
    end
    anims[#anims + 1] = { name = "idle", loop = true, durations = spec.idle.durations, frames = idle }
    if spec.glow then
        glowAnims[#glowAnims + 1] = { name = "idle_glow", loop = true, durations = spec.idle.durations,
            particles = spec.glowParticles, frames = idleGlow }
    end

    for _, key in ipairs({ "bank", "dash" }) do
        local name = key .. "_left"
        local frames, glows = {}, {}
        sock[name] = {}
        for _, f in ipairs(spec[key].frames) do
            local off = {}
            for r = 1, n do
                off[r] = round(-(f.head or 0) * digit(spec.lean, r) + (f.tail or 0) * digit(spec.flex, r))
            end
            local rows = rowsFor(n, f.stretch)
            frames[#frames + 1] = place(spec, applyEdits(spec.body, f.edits), off, rows, f.lift)
            if spec.glow then glows[#glows + 1] = place(spec, applyEdits(spec.glow, f.glowEdits), off, rows, f.lift) end
            sock[name][#sock[name] + 1] = sockets(spec, off, rows, f.lift)
        end
        anims[#anims + 1] = { name = name, durations = spec[key].durations, frames = frames }
        if spec.glow then
            glowAnims[#glowAnims + 1] = { name = name .. "_glow", durations = spec[key].durations,
                particles = spec.glowParticles, frames = glows }
        end
    end

    if spec.flame then
        anims[#anims + 1] = { name = "flame", loop = true, durations = spec.flame.durations,
            particles = spec.flame.particles, frames = spec.flame.frames }
        if spec.glow then
            glowAnims[#glowAnims + 1] = { name = "flame_glow", loop = true, durations = spec.flame.durations,
                particles = spec.flame.particles, frames = spec.flame.frames }
        end
    end
    for _, a in ipairs(glowAnims) do anims[#anims + 1] = a end

    local L = {}
    for _, h in ipairs(spec.header) do L[#L + 1] = "-- " .. h end
    L[#L + 1] = "-- Generated by art/tool/drafting/creaturegen from " .. arg[1]:gsub("\\", "/"):match("specs/.*$") .. "."
    L[#L + 1] = "return {"
    L[#L + 1] = string.format("    frameW = %d, frameH = %d,", spec.frameW, spec.frameH)
    L[#L + 1] = string.format("    pivot = { %d, %d },", spec.pivot[1], spec.pivot[2])
    local hb = spec.hitbox
    L[#L + 1] = string.format("    hitbox = { x = %d, y = %d, w = %d, h = %d },", hb[1], hb[2], hb[3], hb[4])
    L[#L + 1] = "    meta = { sockets = {"
    for _, a in ipairs(anims) do
        if sock[a.name] then
            L[#L + 1] = "        " .. a.name .. " = {"
            for _, t in ipairs(sock[a.name]) do L[#L + 1] = "                " .. socketLine(t) .. "," end
            L[#L + 1] = "        },"
        end
    end
    L[#L + 1] = "    } },"
    L[#L + 1] = "    anims = {"
    for _, a in ipairs(anims) do
        local head = string.format('        { name = "%s",%s durations = { %s },', a.name,
            a.loop and " loop = true," or "", nums(a.durations))
        if a.particles then head = head .. string.format(' particles = "%s",', a.particles) end
        L[#L + 1] = head .. " frames = {"
        emitFrames(L, a.frames)
        L[#L + 1] = "        } },"
    end
    L[#L + 1] = "    },"
    L[#L + 1] = "}"
    local f = assert(io.open(arg[2], "wb"))
    f:write(table.concat(L, "\n") .. "\n")
    f:close()
    print("wrote " .. arg[2])
    love.event.quit(0)
end
