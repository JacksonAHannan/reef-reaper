-- Read a .pxo (as written by pxo.lua or saved by Pixelorama) back into
-- char-grid frames, for bringing hand edits back into art/src.
-- Every pixel must be fully transparent or exactly a palette colour;
-- anything else is reported as an error with its frame and position.

local Pxo = {}

local function le(s, i, n)
    local v = 0
    for k = n - 1, 0, -1 do v = v * 256 + s:byte(i + k) end
    return v
end

-- Returns { [name] = bytes } for every file entry in the zip.
local function unzip(blob)
    local eocd
    for i = #blob - 21, math.max(1, #blob - 65557), -1 do
        if blob:sub(i, i + 3) == "PK\5\6" then eocd = i break end
    end
    assert(eocd, "not a zip archive")
    local count, cdOffset = le(blob, eocd + 10, 2), le(blob, eocd + 16, 4)
    local files, p = {}, cdOffset + 1
    for _ = 1, count do
        assert(blob:sub(p, p + 3) == "PK\1\2", "bad central directory")
        local method, csize = le(blob, p + 10, 2), le(blob, p + 20, 4)
        local nlen, xlen, clen = le(blob, p + 28, 2), le(blob, p + 30, 2), le(blob, p + 32, 2)
        local lho = le(blob, p + 42, 4) + 1
        local name = blob:sub(p + 46, p + 45 + nlen)
        local dataStart = lho + 30 + le(blob, lho + 26, 2) + le(blob, lho + 28, 2)
        local data = blob:sub(dataStart, dataStart + csize - 1)
        if method == 8 then
            -- LOVE 11 guesses the inflated size from the compressed size and
            -- fails on some valid streams Pixelorama writes (seen on one cel of
            -- a 104-frame sheet). Inflate ignores bytes after the final block,
            -- so pad and retry until the size matches the zip's own record.
            local usize = le(blob, p + 24, 4)
            local ok, out = pcall(love.data.decompress, "string", "deflate", data)
            local pad = 0
            while not (ok and #out == usize) and pad < 16 do
                pad = pad + 1
                ok, out = pcall(love.data.decompress, "string", "deflate", data .. string.rep("\0", pad))
            end
            if not (ok and #out == usize) then error("could not inflate " .. name .. ": " .. tostring(out)) end
            data = out
        elseif method ~= 0 then error("unsupported zip method " .. method .. " for " .. name) end
        files[name] = data
        p = p + 46 + nlen + xlen + clen
    end
    return files
end

-- Minimal JSON decoder (objects, arrays, strings, numbers, true/false/null).
local function decodeJson(s)
    local i = 1
    local function ws() i = s:find("[^ \t\r\n]", i) or #s + 1 end
    local value
    local function str()
        local out = {}
        i = i + 1
        while true do
            local c = s:sub(i, i)
            if c == '"' then i = i + 1 break end
            if c == "\\" then
                local e = s:sub(i + 1, i + 1)
                local map = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" }
                if e == "u" then
                    out[#out + 1] = string.char(tonumber(s:sub(i + 2, i + 5), 16) % 256); i = i + 6
                else
                    out[#out + 1] = map[e] or e; i = i + 2
                end
            else
                out[#out + 1] = c; i = i + 1
            end
        end
        return table.concat(out)
    end
    function value()
        ws()
        local c = s:sub(i, i)
        if c == "{" then
            local t = {}
            i = i + 1; ws()
            if s:sub(i, i) == "}" then i = i + 1 return t end
            while true do
                ws(); local k = str(); ws(); i = i + 1 -- ':'
                t[k] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == "}" then return t end
            end
        elseif c == "[" then
            local t = {}
            i = i + 1; ws()
            if s:sub(i, i) == "]" then i = i + 1 return t end
            while true do
                t[#t + 1] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == "]" then return t end
            end
        elseif c == '"' then return str()
        elseif s:sub(i, i + 3) == "true" then i = i + 4 return true
        elseif s:sub(i, i + 4) == "false" then i = i + 5 return false
        elseif s:sub(i, i + 3) == "null" then i = i + 4 return nil
        else
            local n = s:match("^-?[%d%.eE+-]+", i)
            i = i + #n
            return tonumber(n)
        end
    end
    return value()
end

-- Flatten a frame's layers the way Pixelorama shows them: the topmost
-- visible layer's opaque pixel wins. Only exact cases are accepted (normal
-- blend, full layer and cel opacity, no z-index, no groups), so flattening
-- never invents a colour; anything else raises.
local function flattenFrame(data, fi, layerRows, w, h)
    local order = {}
    for li, layer in ipairs(data.layers) do
        local cel = data.frames[fi].cels and data.frames[fi].cels[li] or {}
        local where = string.format("frame %d layer %s", fi, tostring(layer.name))
        if layer.visible ~= false then
            if (layer.type or 0) ~= 0 then error(where .. ": only pixel layers can be flattened", 0) end
            if (layer.blend_mode or 0) ~= 0 then error(where .. ": blend mode is not normal", 0) end
            if (layer.opacity or 1) ~= 1 then error(where .. ": layer opacity is not 1", 0) end
            if (cel.opacity or 1) ~= 1 then error(where .. ": cel opacity is not 1", 0) end
            if (cel.z_index or 0) ~= 0 then error(where .. ": cel z-index is not 0", 0) end
            if layer.parent and layer.parent ~= -1 then error(where .. ": layers inside groups are not flattened", 0) end
            order[#order + 1] = li
        end
    end
    local rows = {}
    for y = 1, h do
        local line = {}
        for x = 1, w do
            local ch = "."
            for k = #order, 1, -1 do
                local c = layerRows[order[k]][y][x]
                if c ~= "." then ch = c break end
            end
            line[x] = ch
        end
        rows[y] = line
    end
    return rows
end

-- Returns a Lua source snippet (anims per tag) or raises with every problem.
-- opts.flatten: one block per tag with the visible layers flattened, instead
-- of one block per layer and tag.
-- opts.skip: { [master frame number] = id }, frames the sheet has retired
-- (the source's masterRetired); they are left out of the import.
function Pxo.toSource(path, pal, baseKey, opts)
    opts = opts or {}
    local f = assert(io.open(path, "rb"), "cannot open " .. path)
    local blob = f:read("*a")
    f:close()
    local files = unzip(blob)
    local data = decodeJson(assert(files["data.json"], "no data.json"))
    local w, h, fps = data.size_x, data.size_y, data.fps or 6
    local charOf = {}
    for ch, name in pairs(baseKey) do
        local c = pal.rgb[name]
        charOf[c[1] * 65536 + c[2] * 256 + c[3]] = charOf[c[1] * 65536 + c[2] * 256 + c[3]] or ch
    end
    local problems = {}
    local frames = {}
    for fi = 1, #data.frames do
        local layers = {}
        for li = 1, #data.layers do
            local bytes = files[string.format("image_data/frames/%d/layer_%d", fi, li)] or ""
            -- A cel may be smaller or larger than the canvas and offset
            -- (Pixelorama 1.2 grows layers with their content).
            local cel = data.frames[fi].cels and data.frames[fi].cels[li] or {}
            local cw, ch = tostring(cel.image_size or ""):match("(%-?%d+),%s*(%-?%d+)")
            cw, ch = tonumber(cw) or w, tonumber(ch) or h
            local ox, oy = tostring(cel.offset or ""):match("(%-?%d+),%s*(%-?%d+)")
            ox, oy = tonumber(ox) or 0, tonumber(oy) or 0
            if #bytes < cw * ch * 4 then
                error(string.format("frame %d layer %d: cel data is %d bytes, expected %d (%dx%d RGBA)",
                    fi, li, #bytes, cw * ch * 4, cw, ch), 0)
            end
            local rows = {}
            for y = 0, h - 1 do
                local line = {}
                for x = 0, w - 1 do
                    local cx, cy = x - ox, y - oy
                    local r, g, b, a = 0, 0, 0, 0
                    if cx >= 0 and cy >= 0 and cx < cw and cy < ch then
                        local o = (cy * cw + cx) * 4 + 1
                        r, g, b, a = bytes:byte(o, o + 3)
                    end
                    if a == 0 then line[#line + 1] = "."
                    else
                        local ch = a == 255 and charOf[r * 65536 + g * 256 + b]
                        if not ch then
                            problems[#problems + 1] = string.format("frame %d layer %s (%d,%d): #%02X%02X%02X alpha %d is not a palette colour",
                                fi, data.layers[li].name, x, y, r, g, b, a)
                            ch = "?"
                        end
                        line[#line + 1] = ch
                    end
                end
                rows[#rows + 1] = line
            end
            layers[li] = rows
        end
        frames[fi] = { layers = layers, ms = math.floor(data.frames[fi].duration / fps * 1000 + 0.5) }
    end
    if #problems > 0 then
        error("pxo has off-palette pixels:\n  " .. table.concat(problems, "\n  ", 1, math.min(#problems, 40)), 0)
    end
    local tags = data.tags or {}
    if #tags == 0 then tags = { { name = "frames", from = 1, to = #frames } } end
    local layers = data.layers
    local skip = opts.skip or {}
    for fi in pairs(skip) do
        if not frames[fi] then error("masterRetired names frame " .. tostring(fi) .. ", which the master does not have", 0) end
    end
    local header = "-- " .. #data.layers .. " layer(s): one block per layer and tag."
    if opts.flatten then
        for fi = 1, #frames do
            frames[fi].layers = { flattenFrame(data, fi, frames[fi].layers, w, h) }
        end
        layers = { { name = "flattened" } }
        header = "-- " .. #data.layers .. " layer(s), visible ones flattened: one block per tag."
    end
    local out = { "-- Imported from " .. path:gsub("\\", "/"), header, "return {", "    frameW = " .. w .. ", frameH = " .. h .. ",", "    anims = {" }
    for li, layer in ipairs(layers) do
        for _, t in ipairs(tags) do
            local kept, durs = {}, {}
            for fi = t.from, t.to do
                if not skip[fi] then
                    kept[#kept + 1] = fi
                    durs[#durs + 1] = frames[fi].ms
                end
            end
            local label = #layers > 1 and (layer.name .. "_" .. t.name) or t.name
            out[#out + 1] = "        { name = \"" .. label .. "\", durations = { " .. table.concat(durs, ", ") .. " }, frames = {"
            for _, fi in ipairs(kept) do
                out[#out + 1] = "            {"
                for _, line in ipairs(frames[fi].layers[li]) do
                    out[#out + 1] = '                "' .. table.concat(line) .. '",'
                end
                out[#out + 1] = "            },"
            end
            out[#out + 1] = "        } },"
        end
    end
    out[#out + 1] = "    },"
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end

return Pxo
