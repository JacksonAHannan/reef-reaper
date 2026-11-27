-- ImageData helpers: canvases, rectangles, sprite blits, a 3x5 label font,
-- and PNG write with read-back. Colors are {r, g, b} or {r, g, b, a} with
-- 0-255 channels; conversion to LOVE's 0-1 floats happens only here.

local Img = {}

function Img.new(w, h, fill)
    local data = love.image.newImageData(w, h)
    if fill then Img.rect(data, 0, 0, w, h, fill) end
    return data
end

local function set(data, x, y, c)
    data:setPixel(x, y, c[1] / 255, c[2] / 255, c[3] / 255, (c[4] or 255) / 255)
end

-- Blend c over the existing pixel with opacity a (0-1). Previews only.
local function blend(data, x, y, c, a)
    local r, g, b = data:getPixel(x, y)
    data:setPixel(x, y,
        r + (c[1] / 255 - r) * a,
        g + (c[2] / 255 - g) * a,
        b + (c[3] / 255 - b) * a, 1)
end

function Img.rect(data, x, y, w, h, c, alpha)
    local W, H = data:getDimensions()
    local x0, y0 = math.max(0, x), math.max(0, y)
    local x1, y1 = math.min(W, x + w) - 1, math.min(H, y + h) - 1
    for py = y0, y1 do
        for px = x0, x1 do
            if alpha then blend(data, px, py, c, alpha) else set(data, px, py, c) end
        end
    end
end

function Img.frameBox(data, x, y, w, h, c)
    Img.rect(data, x, y, w, 1, c)
    Img.rect(data, x, y + h - 1, w, 1, c)
    Img.rect(data, x, y, 1, h, c)
    Img.rect(data, x + w - 1, y, 1, h, c)
end

-- Rotate a frame (array of row strings) clockwise in screen space by q*90deg.
function Img.rotateGrid(rows, q)
    q = q % 4
    if q == 0 then return rows end
    local h, w = #rows, #rows[1]
    local out = {}
    if q == 1 then
        for y = 1, w do
            local t = {}
            for x = 1, h do t[x] = rows[h - x + 1]:sub(y, y) end
            out[y] = table.concat(t)
        end
    elseif q == 2 then
        for y = 1, h do out[y] = rows[h - y + 1]:reverse() end
    else
        for y = 1, w do
            local t = {}
            for x = 1, h do t[x] = rows[x]:sub(w - y + 1, w - y + 1) end
            out[y] = table.concat(t)
        end
    end
    return out
end

function Img.flipGrid(rows)
    local out = {}
    for i = 1, #rows do out[i] = rows[i]:reverse() end
    return out
end

-- Draw a char grid. lookup maps char -> {r,g,b}; "." is skipped.
-- opts.scale (default 1), opts.ghost (0-1 opacity, blends toward the color),
-- opts.tint (override every pixel color).
function Img.blit(data, rows, lookup, dx, dy, opts)
    opts = opts or {}
    local s = opts.scale or 1
    local W, H = data:getDimensions()
    for y = 1, #rows do
        local row = rows[y]
        for x = 1, #row do
            local ch = row:sub(x, x)
            if ch ~= "." then
                local c = opts.tint or lookup[ch]
                local bx, by = dx + (x - 1) * s, dy + (y - 1) * s
                for py = by, by + s - 1 do
                    if py >= 0 and py < H then
                        for px = bx, bx + s - 1 do
                            if px >= 0 and px < W then
                                if opts.ghost then blend(data, px, py, c, opts.ghost)
                                else set(data, px, py, c) end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- 3x5 label font for previews (not a game asset).
local GLYPHS = {
    A = { ".#.", "#.#", "###", "#.#", "#.#" }, B = { "##.", "#.#", "##.", "#.#", "##." },
    C = { ".##", "#..", "#..", "#..", ".##" }, D = { "##.", "#.#", "#.#", "#.#", "##." },
    E = { "###", "#..", "##.", "#..", "###" }, F = { "###", "#..", "##.", "#..", "#.." },
    G = { ".##", "#..", "#.#", "#.#", ".##" }, H = { "#.#", "#.#", "###", "#.#", "#.#" },
    I = { "###", ".#.", ".#.", ".#.", "###" }, J = { "..#", "..#", "..#", "#.#", ".#." },
    K = { "#.#", "#.#", "##.", "#.#", "#.#" }, L = { "#..", "#..", "#..", "#..", "###" },
    M = { "#.#", "###", "###", "#.#", "#.#" }, N = { "##.", "#.#", "#.#", "#.#", "#.#" },
    O = { ".#.", "#.#", "#.#", "#.#", ".#." }, P = { "##.", "#.#", "##.", "#..", "#.." },
    Q = { ".#.", "#.#", "#.#", "##.", ".##" }, R = { "##.", "#.#", "##.", "#.#", "#.#" },
    S = { ".##", "#..", ".#.", "..#", "##." }, T = { "###", ".#.", ".#.", ".#.", ".#." },
    U = { "#.#", "#.#", "#.#", "#.#", "###" }, V = { "#.#", "#.#", "#.#", "#.#", ".#." },
    W = { "#.#", "#.#", "###", "###", "#.#" }, X = { "#.#", "#.#", ".#.", "#.#", "#.#" },
    Y = { "#.#", "#.#", ".#.", ".#.", ".#." }, Z = { "###", "..#", ".#.", "#..", "###" },
    ["0"] = { "###", "#.#", "#.#", "#.#", "###" }, ["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
    ["2"] = { "##.", "..#", ".#.", "#..", "###" }, ["3"] = { "##.", "..#", ".#.", "..#", "##." },
    ["4"] = { "#.#", "#.#", "###", "..#", "..#" }, ["5"] = { "###", "#..", "##.", "..#", "##." },
    ["6"] = { ".##", "#..", "###", "#.#", "###" }, ["7"] = { "###", "..#", ".#.", ".#.", ".#." },
    ["8"] = { "###", "#.#", "###", "#.#", "###" }, ["9"] = { "###", "#.#", "###", "..#", "##." },
    [" "] = { "...", "...", "...", "...", "..." }, ["."] = { "...", "...", "...", "...", ".#." },
    [":"] = { "...", ".#.", "...", ".#.", "..." }, ["-"] = { "...", "...", "###", "...", "..." },
    ["_"] = { "...", "...", "...", "...", "###" }, ["/"] = { "..#", "..#", ".#.", "#..", "#.." },
    ["#"] = { "#.#", "###", "#.#", "###", "#.#" }, ["("] = { ".#.", "#..", "#..", "#..", ".#." },
    [")"] = { ".#.", "..#", "..#", "..#", ".#." }, [">"] = { "#..", ".#.", "..#", ".#.", "#.." },
    ["<"] = { "..#", ".#.", "#..", ".#.", "..#" }, ["%"] = { "#.#", "..#", ".#.", "#..", "#.#" },
    ["+"] = { "...", ".#.", "###", ".#.", "..." }, ["="] = { "...", "###", "...", "###", "..." },
    [","] = { "...", "...", "...", ".#.", "#.." }, ["*"] = { "...", "#.#", ".#.", "#.#", "..." },
    ["|"] = { ".#.", ".#.", ".#.", ".#.", ".#." }, ["?"] = { "##.", "..#", ".#.", "...", ".#." },
}

function Img.textWidth(str, scale)
    scale = scale or 1
    return #str * 4 * scale - scale
end

function Img.text(data, x, y, str, c, scale)
    scale = scale or 1
    str = str:upper()
    for i = 1, #str do
        local g = GLYPHS[str:sub(i, i)] or GLYPHS["?"]
        for gy = 1, 5 do
            for gx = 1, 3 do
                if g[gy]:sub(gx, gx) == "#" then
                    Img.rect(data, x + (i - 1) * 4 * scale + (gx - 1) * scale,
                        y + (gy - 1) * scale, scale, scale, c)
                end
            end
        end
    end
end

-- Encode as PNG, write to disk, read it back and return the decoded copy so
-- the caller can verify that what landed on disk is what was intended.
function Img.writePNG(data, path)
    local fd = data:encode("png")
    local bytes = fd:getString()
    local f = assert(io.open(path, "wb"), "cannot write " .. path)
    f:write(bytes)
    f:close()
    local back = love.image.newImageData(love.filesystem.newFileData(bytes, "check.png"))
    return back
end

function Img.readPNG(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local bytes = f:read("*a")
    f:close()
    return love.image.newImageData(love.filesystem.newFileData(bytes, "read.png"))
end

return Img
