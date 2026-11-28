-- Menu backdrop generator (scratch helper, not shipped).
-- usage: lovec bggen <title|menu> <out.lua>
--
-- Builds a 320x240 full-screen backdrop (drawn at 3x) as a char-grid source,
-- deterministically: its own xorshift RNG and hash noise, so the same
-- arguments always write the same file. art/src/bg_<variant>.lua is the
-- generated master; edit this script, not the output.
--
-- Layout for the title screen (art px): the logo band (x 60-241, y 13-46)
-- and the menu panel (x 57-263, y 57-227) stay dark, calm water. The gore
-- lives at the edges: two reef walls of flesh and bone, a bone-strewn
-- seabed, hanging growths with blood drips in the top corners, and mutated
-- creatures in the walls (a toothy maw, an angler lure, a cluster of
-- bloodshot eyes, tentacles, a whale-fall ribcage).
-- `menu` is the calmer variant: walls pulled back to the edges, darker, no
-- creatures, one frame.

local W, H = 320, 240

local function xorshift(seed)
    local s = bit.tobit(seed)
    return function()
        s = bit.bxor(s, bit.lshift(s, 13))
        s = bit.bxor(s, bit.rshift(s, 17))
        s = bit.bxor(s, bit.lshift(s, 5))
        return (s % 1000003) / 1000003
    end
end

local function hash(x, y, s)
    local h = bit.tobit(x * 374761393 + y * 668265263 + s * 1274126177)
    h = bit.bxor(h, bit.rshift(h, 13))
    h = bit.tobit(h * 1274126177)
    return (bit.band(bit.bxor(h, bit.rshift(h, 16)), 0xFFFF)) / 65535
end

local function noise(x, y, s)
    local x0, y0 = math.floor(x), math.floor(y)
    local fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    local a, b = hash(x0, y0, s), hash(x0 + 1, y0, s)
    local c, d = hash(x0, y0 + 1, s), hash(x0 + 1, y0 + 1, s)
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy
end

local function fbm(x, y, s)
    return noise(x, y, s) * 0.6 + noise(x * 2.1, y * 2.1, s + 7) * 0.3 + noise(x * 4.3, y * 4.3, s + 13) * 0.1
end

-- ------------------------------------------------------------------ grid
local G
local function newGrid()
    G = {}
    for y = 0, H - 1 do
        G[y] = {}
        for x = 0, W - 1 do G[y][x] = "0" end
    end
end
local function set(x, y, c)
    x, y = math.floor(x), math.floor(y)
    if x >= 0 and x < W and y >= 0 and y < H then G[y][x] = c end
end
local function get(x, y)
    if x >= 0 and x < W and y >= 0 and y < H then return G[y][x] end
end

-- a volume lit from the upper left (as the icons): ramp = { light, mid, dark, rim }
local function shade(L, ramp, rim)
    if rim then return ramp[4] end
    if L > 0.62 then return ramp[1] elseif L > 0.3 then return ramp[2] elseif L > -0.05 then return ramp[3] end
    return ramp[4]
end
local function disc(cx, cy, r, ramp, ry)
    ry = ry or r
    for y = math.floor(cy - ry - 1), math.ceil(cy + ry + 1) do
        for x = math.floor(cx - r - 1), math.ceil(cx + r + 1) do
            local nx, ny = (x + 0.5 - cx) / r, (y + 0.5 - cy) / ry
            local d = math.sqrt(nx * nx + ny * ny)
            if d <= 1 then
                local L = (-nx - ny) * 0.5 + math.sqrt(math.max(0, 1 - d * d)) * 0.5
                set(x, y, shade(L, ramp, d > 1 - 1 / math.max(r, ry) and (nx + ny) > -0.2))
            end
        end
    end
end
local function capsule(x1, y1, x2, y2, r, ramp)
    local vx, vy = x2 - x1, y2 - y1
    local L2 = vx * vx + vy * vy + 1e-9
    for y = math.floor(math.min(y1, y2) - r - 1), math.ceil(math.max(y1, y2) + r + 1) do
        for x = math.floor(math.min(x1, x2) - r - 1), math.ceil(math.max(x1, x2) + r + 1) do
            local px, py = x + 0.5, y + 0.5
            local t = math.max(0, math.min(1, ((px - x1) * vx + (py - y1) * vy) / L2))
            local nx, ny = (px - (x1 + t * vx)) / r, (py - (y1 + t * vy)) / r
            local d = math.sqrt(nx * nx + ny * ny)
            if d <= 1 then
                local Lt = (-nx - ny) * 0.5 + math.sqrt(math.max(0, 1 - d * d)) * 0.5
                set(x, y, shade(Lt, ramp, d > 1 - 1 / math.max(r, 1.2) and (nx + ny) > -0.2))
            end
        end
    end
end

local FLESH = { "t", "s", "r", "q" }
local RAW = { "s", "r", "q", "p" }
local DEEP = { "r", "q", "p", "p" }       -- flesh further back
local BONE = { "7", "6", "5", "4" }
local OLD = { "6", "5", "4", "3" }        -- bone further back
local LURE = { "x", "w", "v", "u" }

-- ------------------------------------------------------------------ pieces
local function water(variant)
    for x = 0, W - 1 do
        local e1 = 62 + math.floor(3 * math.sin(x * 0.045) + 0.5)
        local e2 = 150 + math.floor(3 * math.sin(x * 0.037 + 1.7) + 0.5)
        for y = 0, H - 1 do
            local c = (y < e1) and "2" or ((y < e2) and "1" or "0")
            if variant == "menu" then c = (y < e1) and "1" or "0" end
            G[y][x] = c
        end
    end
end

-- how far a wall reaches in from its side at row y (art px)
local function wallReach(side, y, variant)
    local s = side == "L" and 11 or 23
    local t = y / H
    local base = 22 + 46 * t * t                      -- widens toward the seabed
    if y < 50 then base = base + (50 - y) * 0.55 end  -- the top corner growths
    local n = (fbm(y * 0.05, side == "L" and 0 or 9, s) - 0.5) * 26
    local r = base + n
    if variant == "menu" then r = r * 0.55 end
    return math.max(6, r)
end

local function blood(rnd, variant)
    -- diffuse blood hanging in the water near the walls (coral_deep)
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local dl, dr = x - wallReach("L", y, variant), (W - 1 - x) - wallReach("R", y, variant)
            local d = math.min(dl, dr)
            if d > 0 and d < 34 then
                local n = fbm(x * 0.06, y * 0.06, 31)
                if n > 0.47 + d / 70 then G[y][x] = "p" end
            end
        end
    end
end

local function wall(side, rnd, variant)
    local sgn = side == "L" and 1 or -1
    local x0 = side == "L" and 0 or W - 1
    -- dark tissue behind everything
    for y = 0, H - 1 do
        local r = wallReach(side, y, variant)
        for k = 0, math.floor(r) do
            local n = fbm((x0 + sgn * k) * 0.08, y * 0.08, side == "L" and 41 or 43)
            set(x0 + sgn * k, y, n > 0.55 and "q" or "p")
        end
    end
    -- lumps of flesh and bone, bigger and brighter toward the front (the water side)
    local n = variant == "menu" and 70 or 150
    for i = 1, n do
        local y = rnd() * H
        local r = wallReach(side, y, variant)
        local depth = rnd()                        -- 0 = deep in the wall, 1 = at its face
        local x = x0 + sgn * (r * (0.15 + 0.8 * depth))
        local size = 1.6 + rnd() * (2.4 + 3 * (y / H))
        local kind = rnd()
        local ramp
        if variant == "menu" then
            ramp = kind < 0.6 and DEEP or OLD
        elseif kind < 0.62 then ramp = DEEP
        elseif kind < 0.82 then ramp = RAW
        elseif kind < 0.9 then ramp = (depth > 0.7) and FLESH or RAW
        else ramp = (depth > 0.5) and BONE or OLD end
        disc(x, y, size * (0.8 + 0.6 * rnd()), ramp, size * (0.5 + 0.6 * rnd()))
    end
    if variant ~= "menu" then
        -- toothed tube worms poking out of the wall face
        for i = 1, 10 do
            local y = 40 + rnd() * (H - 70)
            local r = wallReach(side, y, variant)
            local bx = x0 + sgn * (r - 3)
            local ex, ey = bx + sgn * (4 + rnd() * 5), y - 2 - rnd() * 4
            capsule(bx, y, ex, ey, 1.6, DEEP)
            set(ex, ey, "p"); set(ex - 1, ey, "7"); set(ex + 1, ey, "7"); set(ex, ey - 1, "7")
        end
        -- blood running down the wall face
        for i = 1, 14 do
            local y = rnd() * (H - 40)
            local r = wallReach(side, y, variant)
            local x = x0 + sgn * (r * (0.5 + 0.45 * rnd()))
            local len = 4 + math.floor(rnd() * 10)
            for k = 0, len - 1 do set(x, y + k, (k == len - 1) and "q" or "r") end
        end
    end
    -- branching coral reaching up and into the water: flesh-coral and bone
    local function branch(x, y, ang, len, r, depthLeft, ramp)
        local ex, ey = x + sgn * math.cos(ang) * len, y - math.sin(ang) * len
        capsule(x, y, ex, ey, r, ramp)
        if depthLeft > 0 then
            branch(ex, ey, ang + 0.45 + rnd() * 0.3, len * 0.7, math.max(0.6, r * 0.7), depthLeft - 1, ramp)
            branch(ex, ey, ang - 0.35 - rnd() * 0.3, len * 0.65, math.max(0.6, r * 0.7), depthLeft - 1, ramp)
        else
            set(ex, ey - 1, ramp[1])
        end
    end
    local nb = variant == "menu" and 3 or 7
    for i = 1, nb do
        local y = 40 + rnd() * (H - 70)
        local r = wallReach(side, y, variant)
        local ramp = (variant == "menu") and OLD or ((rnd() < 0.5) and BONE or RAW)
        branch(x0 + sgn * (r - 3), y, 0.5 + rnd() * 0.6, 6 + rnd() * 5, 1.6, 2, ramp)
    end
end

local function seabed(rnd, variant)
    for x = 0, W - 1 do
        local top = 230 + math.floor(3 * fbm(x * 0.07, 3, 51) + 0.5)
        for y = top, H - 1 do
            G[y][x] = (fbm(x * 0.2, y * 0.2, 53) > 0.55) and "3" or "1"
        end
        if variant ~= "menu" and fbm(x * 0.05, 9, 57) > 0.62 then set(x, top, "q") end  -- pooled blood
    end
    if variant == "menu" then return end
    -- a fish skeleton on the seabed below the panel: spine, ribs, skull
    local sx, sy = 120, 234
    capsule(sx, sy, sx + 70, sy, 0.6, OLD)
    for k = 0, 9 do
        local x = sx + 6 + k * 6
        capsule(x, sy, x - 2, sy - 3, 0.5, OLD)
        capsule(x, sy, x - 2, sy + 3, 0.5, OLD)
    end
    disc(sx + 76, sy, 3.2, OLD, 2.6)
    set(sx + 77, sy - 1, "0"); set(sx + 79, sy + 1, "6")
end

local function maw(cx, cy, r, facing)
    -- a toothy maw in the reef: thick flesh lips around a black gullet, with
    -- two-pixel ivory fangs on both jaws pointing into it
    disc(cx, cy, r, FLESH, r * 0.8)
    local gr, gry = r - 3.0, (r - 3.0) * 0.6
    disc(cx + facing, cy, gr, { "0", "0", "0", "0" }, gry)
    for k = -3, 3 do
        local x = cx + facing + k * gr / 3.6
        local top = cy - gry * math.sqrt(math.max(0, 1 - (k / 3.6) ^ 2))
        local bot = cy + gry * math.sqrt(math.max(0, 1 - (k / 3.6) ^ 2))
        if k % 2 == 0 then set(x, top, "7"); set(x, top + 1, "6") else set(x, bot, "7"); set(x, bot - 1, "6") end
    end
    set(cx + facing * (gr + 1), cy, "q")
end

local function eye(cx, cy, r, blink)
    disc(cx, cy, r, BONE)
    if blink then
        for y = math.floor(cy - r), math.ceil(cy + r) do
            for x = math.floor(cx - r), math.ceil(cx + r) do
                local nx, ny = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
                if nx * nx + ny * ny <= 1 then set(x, y, (math.abs(ny) < 0.18) and "q" or "r") end
            end
        end
        return
    end
    disc(cx + 0.4, cy + 0.3, r * 0.5, { "g", "g", "f", "f" })
    disc(cx + 0.5, cy + 0.4, r * 0.22, { "0", "0", "0", "0" })
    set(cx - r * 0.35, cy - r * 0.4, "7")
    for k = 1, 4 do  -- blood vessels
        local a = k * 1.7
        for t = 0.55, 0.95, 0.2 do set(cx + math.cos(a) * r * t, cy + math.sin(a) * r * t, "r") end
    end
end

local function tentacle(pts, r0, ramp, suckers)
    for i = 1, #pts - 1 do
        local t = (i - 1) / (#pts - 1)
        local a, b = pts[i], pts[i + 1]
        capsule(a[1], a[2], b[1], b[2], math.max(0.6, r0 * (1 - 0.75 * t)), ramp)
        if suckers and i % 2 == 0 then set(a[1], a[2] + 1, "t") end
    end
end

local function wave(x0, y0, dx, dy, n, amp, ph)
    local pts = {}
    for i = 0, n do
        local t = i / n
        local px, py = -dy, dx
        local l = math.sqrt(px * px + py * py)
        local w = amp * math.sin(t * 5 + ph) * t
        pts[#pts + 1] = { x0 + dx * t + px / l * w, y0 + dy * t + py / l * w }
    end
    return pts
end

local function drip(x, y, len)
    for k = 0, len - 1 do set(x, y + k, "r") end
    set(x, y + len, "q")
end

local function snow(rnd, frame, variant)
    local n = variant == "menu" and 90 or 220
    for i = 1, n do
        local x, y = rnd() * W, rnd() * H
        local cx = math.abs(x - 160) / 160          -- 0 in the centre, 1 at the edges
        local keep = rnd() < (0.25 + 0.75 * cx)
        if keep then
            local c = (rnd() < 0.5) and "3" or ((rnd() < 0.6) and "p" or "q")
            set(x, (y + frame * 2) % H, c)
        end
    end
end

-- ------------------------------------------------------------------ compose
local function compose(variant, frame)
    newGrid()
    local rnd = xorshift(20261128)
    water(variant)
    blood(rnd, variant)
    -- far silhouettes: dark fish shapes in the side water
    if variant ~= "menu" then
        for _, f in ipairs({ { 66, 76, 1 }, { 252, 98, -1 }, { 72, 198, 1 }, { 262, 58, -1 } }) do
            local x, y, d = f[1], f[2], f[3]
            disc(x, y, 5.0, { "3", "3", "3", "3" }, 2.2)
            for k = 0, 3 do  -- a forked tail
                set(x - d * (5 + k), y - k * 0.7 - 0.5, "3"); set(x - d * (5 + k), y + k * 0.7 + 0.5, "3")
            end
            set(x + d * 3, y - 1, "p")  -- an eye catching the light
        end
    end
    wall("L", rnd, variant)
    wall("R", rnd, variant)
    seabed(rnd, variant)
    if variant ~= "menu" then
        -- left wall: a gaping maw, and an angler's lure glowing in the dark above it
        maw(30, 166, 14, 1)
        local glow = ({ LURE, { "7", "x", "w", "v" }, LURE })[frame]
        tentacle({ { 26, 112 }, { 38, 104 }, { 48, 104 }, { 52, 110 } }, 1.4, DEEP, false)
        disc(53, 113, 2.6, glow)
        set(52, 112, "7")
        -- right wall: a cluster of bloodshot eyes; one blinks on the second frame
        eye(292, 120, 6.5, frame == 2)
        eye(280, 132, 4.2, false)
        eye(298, 138, 3.6, frame == 3)
        -- tentacles reaching out of the lower right wall into the corner
        local ph = ({ 0, 0.9, 1.8 })[frame]
        tentacle(wave(304, 200, -46, -8, 14, 3.5, ph), 3.0, FLESH, true)
        tentacle(wave(310, 216, -36, 6, 12, 2.5, ph + 1.3), 2.2, RAW, true)
        -- a whale-fall ribcage in the bottom-left corner
        capsule(2, 237, 54, 230, 1.5, BONE)
        for k = 0, 5 do
            local bx, by = 6 + k * 8, 236.5 - k * 1.1
            local pts = {}
            for i = 0, 6 do
                local t = i / 6
                pts[#pts + 1] = { bx + 9 * t, by - 22 * math.sin(t * 1.9) + 4 * t * t }
            end
            tentacle(pts, 1.2, BONE, false)
        end
        -- top corners: hanging growths dripping blood
        disc(22, 8, 14, FLESH, 9)
        maw(24, 13, 6, 1)
        disc(300, 6, 15, RAW, 8)
        tentacle(wave(292, 10, -6, 34, 10, 2, ph), 2.0, FLESH, true)
        local dl = ({ 4, 7, 10 })[frame]
        drip(14, 17, dl); drip(33, 18, dl - 2); drip(306, 14, dl + 1); drip(286, 15, math.max(1, dl - 3))
        drip(60, 104 + frame, 3)
    else
        disc(18, 6, 10, DEEP, 6)
        disc(302, 5, 11, DEEP, 6)
    end
    snow(xorshift(77 + 0 * frame), frame, variant)
    local rows = {}
    for y = 0, H - 1 do rows[y + 1] = table.concat(G[y], "", 0, W - 1) end
    return rows
end

function love.load(arg)
    local variant, out = arg[1], arg[2]
    assert(variant == "title" or variant == "menu", "variant must be title or menu")
    local frames, durations = {}, {}
    local n = variant == "title" and 3 or 1
    for f = 1, n do frames[f] = compose(variant, f) end
    local L = {}
    if variant == "title" then
        L[#L + 1] = "-- Title backdrop (320x240 art px, drawn at 3x to fill 960x720): a blood-covered"
        L[#L + 1] = "-- reef with mutated creatures. The logo band (x 60-241, y 13-46) and the menu"
        L[#L + 1] = "-- panel (x 57-263, y 57-227) stay dark, calm water; the gore lives at the edges:"
        L[#L + 1] = "-- reef walls of flesh and bone, a seabed with a fish skeleton, a whale-fall"
        L[#L + 1] = "-- ribcage, growths dripping blood in the top corners, a toothy maw and an angler"
        L[#L + 1] = "-- lure in the left wall, bloodshot eyes and tentacles in the right. `drift`"
        L[#L + 1] = "-- loops slowly: the drips lengthen, the tentacles sway, an eye blinks, the lure"
        L[#L + 1] = "-- pulses, and blood motes sink."
    else
        L[#L + 1] = "-- Menu backdrop (320x240 art px at 3x): the calm variant for the draft, pause and"
        L[#L + 1] = "-- summary screens. Darker water, the reef walls pulled back to the edges, no"
        L[#L + 1] = "-- creatures, one frame."
    end
    L[#L + 1] = "-- Generated by art/tool/drafting/bggen (" .. variant .. "); edit the generator, not this file."
    L[#L + 1] = "return {"
    L[#L + 1] = string.format("    frameW = %d, frameH = %d,", W, H)
    L[#L + 1] = "    pivot = { 0, 0 },"
    L[#L + 1] = "    anims = {"
    local name = variant == "title" and "drift" or "still"
    local head = string.format('        { name = "%s",', name)
    if n > 1 then head = head .. " loop = true, durations = { 900, 700, 800 }," end
    head = head .. ' darkEdges = "a full-screen backdrop: its border is the screen edge, not a silhouette",'
    head = head .. ' particles = "marine snow and blood motes", frames = {'
    L[#L + 1] = head
    for _, rows in ipairs(frames) do
        L[#L + 1] = "            {"
        for _, r in ipairs(rows) do L[#L + 1] = '                "' .. r .. '",' end
        L[#L + 1] = "            },"
    end
    L[#L + 1] = "        } },"
    L[#L + 1] = "    },"
    L[#L + 1] = "}"
    local f = assert(io.open(out, "wb"))
    f:write(table.concat(L, "\n") .. "\n")
    f:close()
    print("wrote " .. out)
    love.event.quit(0)
end
