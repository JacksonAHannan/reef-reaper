-- Which characters the game's fonts can draw, and how wide, for the checker.
-- Needs love.font and love.image (no window).
--
-- The pixel fonts (every Latin language and Russian): the three ImageFont
-- strips assets/sprites/font_pixel.png, font_pixel_small.png and
-- font_pixel_large.png. Their characters are the "glyphs" string of their
-- entry in assets/sprites/manifest.lua (built from art/src/font_pixel*.lua);
-- widths come from LOVE's own image rasterizer on the strip, at the game's 3x.
--
-- Chinese, Japanese and Korean: Fusion Pixel (say.lua draws CJK text in it);
-- the six shaped languages: Noto TrueType files, not in the repo
-- (tools/shaping/build.ps1 fetches them). All are looked for in assets/fonts/
-- (or --fonts folder); coverage is the font's own character map
-- (Rasterizer:hasGlyphs).

local Lang = require("lang")
local Common = require("tools.loc.common")

local Fonts = {}

Fonts.PIXEL = { small = "font_pixel_small", caps = "font_pixel", large = "font_pixel_large" }
Fonts.SCALE = 3                       -- Sprites.SCALE: the strips are drawn at 3x

-- The files and sizes expected: Fusion Pixel 12 px at 2x (the owner's pick,
-- L5), and the Noto files tools/shaping names (the shaping spike, W19).
Fonts.TTF = {
    zh = { "fusion-pixel-12px-proportional-zh_hans.otf.woff", 24, "mono" },
    ja = { "fusion-pixel-12px-proportional-ja.otf.woff", 24, "mono" },
    ko = { "fusion-pixel-12px-proportional-ko.otf.woff", 24, "mono" },
    hi = { "NotoSansDevanagari.ttf", 19 },
    te = { "NotoSansTelugu.ttf", 19 },
    bn = { "NotoSansBengali.ttf", 19 },
    ar = { "NotoNaskhArabic.ttf", 20 },
    fa = { "NotoNaskhArabic.ttf", 20 },
    ur = { "NotoNaskhArabic.ttf", 20 },
}
-- A shaped language's digits, punctuation or names may come from another of
-- these, as the shaping module falls back.
local SHAPED = { "NotoSansDevanagari.ttf", "NotoNaskhArabic.ttf", "NotoSansTelugu.ttf", "NotoSansBengali.ttf" }

-- Characters that take no glyph: joiners and direction marks.
local function ignorable(cp)
    return (cp >= 0x200B and cp <= 0x200F) or (cp >= 0x202A and cp <= 0x202E)
        or (cp >= 0x2060 and cp <= 0x2069) or cp == 0xFEFF
end

local function rasterWidth(raster, s)
    local w = 0
    for ch in s:gmatch(Lang.UTF8) do w = w + raster:getGlyphData(ch):getAdvance() end
    return w
end

local function pixelFonts(root)
    local manifest = assert(loadstring(assert(Common.read(root .. "/assets/sprites/manifest.lua"))))()
    local faces = {}
    for _, name in pairs(Fonts.PIXEL) do
        local e = assert(manifest[name], "no " .. name .. " in the sprite manifest")
        local set, count = {}, 0
        for ch in e.glyphs:gmatch(Lang.UTF8) do set[ch], count = true, count + 1 end
        faces[name] = { set = set, count = count, file = "assets/sprites/" .. e.image, entry = e }
    end
    local function raster(face)
        if not face.raster then
            require("love.image")
            require("love.font")
            local bytes = assert(Common.read(root .. "/" .. face.file), "cannot read " .. face.file)
            local image = love.image.newImageData(love.filesystem.newFileData(bytes, face.entry.image))
            face.raster = love.font.newImageRasterizer(image, face.entry.glyphs, face.entry.extraSpacing or 0, 1)
        end
        return face.raster
    end
    local P = { kind = "pixel", faces = faces }
    -- The faces a string with meta m is drawn in: { face, upper }.
    function P.drawnIn(m)
        local out = {}
        local small, caps, large = Fonts.PIXEL.small, Fonts.PIXEL.caps, Fonts.PIXEL.large
        if m.font == "caps" then out[1] = { caps, true }
        elseif m.font == "large" then out[1] = { large, true }
        elseif m.font == "small" then
            out[1] = { small, m.upper or false }
            if m.upper then out[2] = { caps, true } end
        else                                        -- (not said: either)
            out[1], out[2] = { small, m.upper or false }, { caps, true }
        end
        return out
    end
    function P.boxFace(m)
        local face = Fonts.PIXEL[m.font or "small"]
        return face, m.upper or m.font == "caps" or m.font == "large" or false
    end
    function P.has(face, ch) return faces[face].set[ch] == true end
    -- s's width in screen px (s must be covered).
    function P.width(face, s) return rasterWidth(raster(faces[face]), s) * Fonts.SCALE end
    return P
end

local function trueType(code, dir)
    local spec = Fonts.TTF[code]
    local file, size, hinting = spec[1], spec[2], spec[3]
    local rasters = {}
    local function open(name)
        if rasters[name] == nil then
            local bytes = Common.read(dir .. "/" .. name)
            if not bytes then
                rasters[name] = false
            else
                require("love.font")
                rasters[name] = love.font.newTrueTypeRasterizer(love.filesystem.newFileData(bytes, name), size, hinting or "normal")
            end
        end
        return rasters[name]
    end
    if not open(file) then return nil, dir .. "/" .. file .. " is not there" end
    local shaped = Lang.INFO[code].fonts == "shaped"
    local T = { kind = shaped and "shaped" or "cjk", faces = { [file] = { file = dir .. "/" .. file } } }
    function T.drawnIn(m) return { { file, m.upper or m.font == "caps" or false } } end
    function T.boxFace(m) return file, m.upper or m.font == "caps" or false end
    function T.has(_, ch)
        if ignorable(Lang.codepoint(ch)) then return true end
        if open(file):hasGlyphs(ch) then return true end
        if shaped then
            for _, other in ipairs(SHAPED) do
                local r = open(other)
                if r and r:hasGlyphs(ch) then return true end
            end
        end
        return false
    end
    -- (Shaped scripts' widths need the shaper: only their character budgets
    -- are checked.)
    if not shaped then
        function T.width(_, s) return rasterWidth(open(file), s) end
    end
    return T
end

-- The game's fonts at root. :language(code) gives that language's, or nil and
-- why they cannot be checked.
function Fonts.coverage(root, dir)
    local pixel
    local C = {}
    function C:language(code)
        local info = Lang.INFO[code]
        if not info or info.fonts == "pixel" then
            pixel = pixel or pixelFonts(root)
            return pixel
        end
        return trueType(code, dir or (root .. "/assets/fonts"))
    end
    return C
end

return Fonts
