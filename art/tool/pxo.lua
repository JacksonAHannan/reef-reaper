-- Pixelorama project (.pxo) writer, so every source can be opened in
-- Pixelorama as an editable, animated project with the game palette.
--
-- Format replicated from a project saved by Pixelorama v1.2.4 (pxo_version
-- 8) through the MCP bridge: a zip holding data.json, mimetype, preview.png
-- and raw RGBA8 cel data at image_data/frames/<f>/layer_<l> (1-based), plus
-- a 1-byte indices placeholder per cel (RGBA mode). Frame "duration" is a
-- multiplier of the project fps; tags are 1-based and inclusive.
--
-- Entries are stored uncompressed. Opening a file in Pixelorama and saving
-- it again rewrites it in Pixelorama's own (deflated) form.

local bit = require("bit")
local Img = require("img")

local Pxo = {}
local FPS = 6

-- CRC-32 (IEEE) for the zip headers.
local crcTable = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if bit.band(c, 1) == 1 then c = bit.bxor(0xEDB88320, bit.rshift(c, 1))
        else c = bit.rshift(c, 1) end
    end
    crcTable[i] = c
end

local function crc32(s)
    local c = 0xFFFFFFFF
    for i = 1, #s do
        c = bit.bxor(crcTable[bit.band(bit.bxor(c, s:byte(i)), 0xFF)], bit.rshift(c, 8))
    end
    c = bit.bxor(c, 0xFFFFFFFF)
    if c < 0 then c = c + 4294967296 end
    return c
end

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

-- entries: array of { name, data }; returns the zip archive as a string.
local function zip(entries)
    local out, central, offset = {}, {}, 0
    local time, date = 0, 1 + 32 * 1 + 512 * 46 -- 2026-01-01 00:00, fixed so builds are reproducible
    for _, e in ipairs(entries) do
        local crc, size = crc32(e.data), #e.data
        local header = "PK\3\4" .. u16(20) .. u16(0) .. u16(0) .. u16(time) .. u16(date)
            .. u32(crc) .. u32(size) .. u32(size) .. u16(#e.name) .. u16(0) .. e.name
        out[#out + 1] = header
        out[#out + 1] = e.data
        central[#central + 1] = "PK\1\2" .. u16(20) .. u16(20) .. u16(0) .. u16(0) .. u16(time) .. u16(date)
            .. u32(crc) .. u32(size) .. u32(size) .. u16(#e.name) .. u16(0) .. u16(0) .. u16(0) .. u16(0)
            .. u32(0) .. u32(offset) .. e.name
        offset = offset + #header + size
    end
    local cd = table.concat(central)
    return table.concat(out) .. cd .. "PK\5\6" .. u16(0) .. u16(0) .. u16(#entries) .. u16(#entries)
        .. u32(#cd) .. u32(offset) .. u16(0)
end

local function jsonString(s)
    return '"' .. s:gsub('[%c"\\]', function(ch)
        if ch == "\n" then return "\\n" end
        if ch == '"' then return '\\"' end
        if ch == "\\" then return "\\\\" end
        return string.format("\\u%04x", ch:byte())
    end) .. '"'
end

local function num(v)
    local s = string.format("%.4f", v):gsub("0+$", ""):gsub("%.$", ".0")
    return s
end

local function paletteJson(pal)
    local parts = {}
    for i, name in ipairs(pal.order) do
        local c = pal.rgb[name]
        parts[#parts + 1] = string.format(' {\n   "color": "(%s, %s, %s, 1.0)",\n   "index": %d\n  }',
            num(c[1] / 255), num(c[2] / 255), num(c[3] / 255), i - 1)
    end
    local rows = math.ceil(#pal.order / 8)
    return '{\n "colors": [\n ' .. table.concat(parts, ",\n ") .. '\n ],\n "comment": "",\n "height": '
        .. rows .. ',\n "width": 8\n}'
end

-- Raw RGBA8 bytes of one grid (nil grid = empty cel).
local function celBytes(rows, lookup, w, h)
    local t = {}
    local clear = string.char(0, 0, 0, 0)
    for y = 1, h do
        local row = rows and rows[y]
        for x = 1, w do
            local ch = row and row:sub(x, x) or "."
            local c = ch ~= "." and lookup[ch]
            t[#t + 1] = c and string.char(c[1], c[2], c[3], 255) or clear
        end
    end
    return table.concat(t)
end

-- layers: array of { name = ..., frames = { rows | false, ... } } (bottom first)
-- frameInfo: array of { ms = number|nil }; tags: array of { name, from, to } (1-based)
function Pxo.build(name, w, h, pal, lookup, layers, frameInfo, tags)
    local frames = {}
    for fi, f in ipairs(frameInfo) do
        local cels = {}
        for _ = 1, #layers do
            cels[#cels + 1] = string.format('{"image_size":"Vector2i(%d, %d)","metadata":{},"offset":"(0, 0)","opacity":1.0,"ui_color":"(0.0, 0.0, 0.0, 0.0)","z_index":0}', w, h)
        end
        local dur = f.ms and (f.ms / 1000 * FPS) or 1.0
        frames[fi] = '{"cels":[' .. table.concat(cels, ",") .. '],"duration":' .. num(dur) .. ',"metadata":{}}'
    end
    local layerJson = {}
    for li, l in ipairs(layers) do
        layerJson[li] = '{"animated_params":' .. jsonString('Dictionary[String, Dictionary]({\n"opacity": {}\n})')
            .. ',"blend_mode":0,"clipping_mask":false,"effects":[],"locked":false,"metadata":{},"name":'
            .. jsonString(l.name) .. ',"new_cels_linked":false,"opacity":1.0,"parent":-1,"type":0,'
            .. '"ui_color":"(0.0, 0.0, 0.0, 0.0)","use_cel_image_for_effects":false,"visible":true}'
    end
    local tagJson = {}
    for ti, t in ipairs(tags) do
        tagJson[ti] = string.format('{"color":"87ceebff","from":%d,"name":%s,"to":%d}', t.from, jsonString(t.name), t.to)
    end
    local data = '{"author_company":"","author_contact":"","author_display_name":"","author_real_name":"",'
        .. '"brushes":[],"color_mode":5,"current_frame":0,"current_layer":0,"export_profile":{},'
        .. '"fps":' .. num(FPS) .. ',"frames":[' .. table.concat(frames, ",") .. '],"guides":[],'
        .. '"include_blended_images":false,"layers":[' .. table.concat(layerJson, ",") .. '],"license":"",'
        .. '"metadata":{},"name":' .. jsonString(name) .. ',"next_keyframe_id":0,'
        .. '"palettes":[{"Orbit Defender":' .. jsonString(paletteJson(pal)) .. '}],'
        .. '"pixelorama_version":"v1.2.4-stable","project_current_palette_name":"Orbit Defender",'
        .. '"pxo_version":8,"reference_images":[],"size_x":' .. w .. ',"size_y":' .. h .. ','
        .. '"symmetry_points":[' .. num(w - 1) .. ',' .. num(h - 1) .. '],"tags":[' .. table.concat(tagJson, ",") .. '],'
        .. '"tile_mode_x_basis_x":' .. w .. ',"tile_mode_x_basis_y":0,"tile_mode_y_basis_x":0,'
        .. '"tile_mode_y_basis_y":' .. h .. ',"tilesets":[],"user_data":"","vanishing_points":[]}'

    -- preview: first frame, all layers
    local prev = Img.new(w, h)
    for _, l in ipairs(layers) do
        if l.frames[1] then Img.blit(prev, l.frames[1], lookup, 0, 0) end
    end
    local entries = {
        { name = "data.json", data = data },
        { name = "mimetype", data = "application/x-pixelorama" },
        { name = "preview.png", data = prev:encode("png"):getString() },
    }
    for fi = 1, #frameInfo do
        entries[#entries + 1] = { name = "image_data/frames/" .. fi .. "/", data = "" }
        for li, l in ipairs(layers) do
            entries[#entries + 1] = { name = string.format("image_data/frames/%d/layer_%d", fi, li),
                data = celBytes(l.frames[fi] or nil, lookup, w, h) }
            entries[#entries + 1] = { name = string.format("image_data/frames/%d/indices_layer_%d", fi, li),
                data = string.char(0) }
        end
    end
    return zip(entries)
end

-- One single-layer project per entity: every animation frame in manifest
-- order, per-frame durations from the source, one tag per animation.
function Pxo.fromEntity(ent, pal)
    -- Multi-part entities: one layer per part, every animation frame shown
    -- in context (see assemble.lua).
    local assembled, parts = require("assemble").frames(ent)
    if assembled then
        local layers, info, tags = {}, {}, {}
        for li, l in ipairs(parts) do layers[li] = { name = l.name, frames = {} } end
        local current, first
        for fi, f in ipairs(assembled) do
            for li = 1, #parts do layers[li].frames[fi] = f.cels[li] end
            info[fi] = { ms = f.ms }
            if f.anim ~= current then
                if current then tags[#tags + 1] = { name = current, from = first, to = fi - 1 } end
                current, first = f.anim, fi
            end
        end
        tags[#tags + 1] = { name = current, from = first, to = #assembled }
        return Pxo.build(ent.name, ent.frameW, ent.frameH, pal, ent.lookup, layers, info, tags)
    end
    local frames, info, tags = {}, {}, {}
    for _, anim in ipairs(ent.anims) do
        local first = #frames + 1
        for fi, rows in ipairs(anim.frames) do
            frames[#frames + 1] = rows
            info[#info + 1] = { ms = anim.durations and anim.durations[fi] or nil }
        end
        tags[#tags + 1] = { name = anim.name, from = first, to = #frames }
    end
    return Pxo.build(ent.name, ent.frameW, ent.frameH, pal, ent.lookup,
        { { name = ent.name, frames = frames } }, info, tags)
end

return Pxo
