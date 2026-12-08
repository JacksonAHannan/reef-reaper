-- Reef Reaper -- the one place the game's text is printed, measured and
-- wrapped (localisation, 2026-12-06; lang/README.md "Adopting it", 8).
--
-- Each call stands in for LOVE's own and takes the same arguments:
--   Say.print(text, x, y, ...)          love.graphics.print
--   Say.printf(text, x, y, limit, ...)  love.graphics.printf
--   Say.width(font, text)               font:getWidth(text)
--   Say.wrap(font, text, limit)         font:getWrap(text, limit)
--   Say.height(font)                    font:getHeight()
-- What stands behind them follows the language (Say.setLanguage):
--   "pixel"   the game's pixel fonts (English, and every language they can
--             draw): LOVE's calls, unchanged;
--   "cjk"     Chinese and Japanese: LOVE's calls, but lines break by
--             cjkwrap.lua's rules (between characters, never before a full
--             stop);
--   "shaped"  the scripts the pixel fonts cannot draw (Hindi, Arabic ...):
--             text.lua's calls (HarfBuzz and the Noto fonts).
-- The fonts themselves stay the callers' (fonts.small, fonts.hud ...).
--
-- Chinese, Japanese and Korean characters are in none of them: a text that
-- holds one is drawn in Fusion Pixel 12 px (SIL OFL 1.1; assets/fonts/),
-- whatever the language, and every other text keeps its pixel font. An
-- ImageFont and a TrueType font cannot be LOVE fallbacks of each other, so
-- the choice is by whole text: a CJK sentence's digits and Latin words are
-- Fusion Pixel's too. The caller's font picks the size, a whole multiple of
-- the 12 px design (the 21 px pixel fonts: 24 px; the large one: 48 px).

local Lang = require("lang")
local Text = require("text")
local Wrap = require("cjkwrap")

local Say = {
    mode = "pixel",            -- "pixel", "cjk" or "shaped"
    face = nil,                -- "zh", "ja" or "ko": the language reads in Fusion Pixel
}

-- The Fusion Pixel file of each language: its own region's letter shapes
-- (zh's also draws CJK text met in any other language).
Say.CJK_FONTS = {
    zh = "assets/fonts/fusion-pixel-12px-proportional-zh_hans.otf.woff",
    ja = "assets/fonts/fusion-pixel-12px-proportional-ja.otf.woff",
    ko = "assets/fonts/fusion-pixel-12px-proportional-ko.otf.woff",
}

-- The font made of one file at size px: "mono" and one device pixel a unit
-- keep every pixel of the design whole. (Tests stand in.)
function Say.newFont(path, size)
    local f = love.graphics.newFont(path, size, "mono", 1)
    f:setFilter("nearest", "nearest")
    return f
end

local made = {}                -- Fusion Pixel by file and scale; false: it would not load

function Say.forgetFonts() made = {} end

-- Whether text (a string, or LOVE's coloured { colour, text, ... }) holds a
-- Han, kana, Hangul or full-width character.
function Say.isCJK(text)
    if type(text) == "table" then
        for _, part in ipairs(text) do
            if type(part) == "string" and Say.isCJK(part) then return true end
        end
        return false
    end
    if type(text) ~= "string" or not text:find("[\225-\244]") then return false end
    for ch in text:gmatch(Lang.UTF8) do
        if Wrap.isCJK(ch) then return true end
        local cp = Lang.codepoint(ch)
        if (cp >= 0x1100 and cp <= 0x11FF) or (cp >= 0x3130 and cp <= 0x318F)
            or (cp >= 0xAC00 and cp <= 0xD7FF) then return true end        -- (Hangul)
    end
    return false
end

-- Fusion Pixel standing in for the caller's font, and its scale (screen px a
-- design px), or nil (no graphics, or the file will not load).
local function standIn(font)
    if not (love and love.graphics) then return nil end
    local path = Say.CJK_FONTS[Say.face or "zh"]
    local k = math.max(1, math.floor(font:getHeight() / 12 + 0.5))
    local key = path .. k
    local f = made[key]
    if f == nil then
        local ok, new = pcall(Say.newFont, path, 12 * k)
        -- (Lines 13 design px apart: its own 16 would open the text out.)
        if ok then new:setLineHeight(13 * k / new:getHeight()) end
        f = ok and new or false
        made[key] = f
    end
    if not f then return nil end
    return f, k
end

-- How far up Fusion Pixel is drawn from the caller's y (its ink starts 3
-- design px down; the pixel fonts' at the top).
local function lift(k) return 3 * k - math.floor(k / 2) end

local pinned = false           -- a word drawn letter by letter is CJK

-- Text drawn a letter at a time (ui.heading, ui.rainbowText, the feast tag)
-- picks its font as a whole word, so its digits and spaces match the width
-- measured for it: Say.pin(word) before the letters, Say.pin() after.
function Say.pin(word) pinned = word ~= nil and Say.isCJK(word) end

local function wantsCJK(text) return pinned or Say.isCJK(text) end

-- The mode language code's text needs (Lang.INFO), "pixel" for the
-- pseudo-language.
function Say.modeOf(code)
    local info = Lang.INFO[code]
    if not info then return "pixel" end
    if info.fonts == "shaped" then return "shaped" end
    if info.wrap == "cjk" then return "cjk" end
    return "pixel"
end

-- Which Fusion Pixel language code reads in, or nil.
function Say.faceOf(code)
    local info = Lang.INFO[code]
    return info and info.fonts == "cjk" and code or nil
end

-- Makes code the language of the game's text: lang.lua's strings, and the
-- printing its script needs. Returns true, or false and why (the language
-- then stays as it was).
function Say.setLanguage(code)
    local was = Lang.current
    local ok, why = Lang.setLanguage(code)
    if not ok then return false, why end
    local mode = Say.modeOf(code)
    local face = Say.faceOf(code)
    if face and love and love.graphics and not love.filesystem.getInfo(Say.CJK_FONTS[face]) then
        Lang.setLanguage(was)
        return false, "font_missing: " .. Say.CJK_FONTS[face]
    end
    ok, why = Text.setLanguage(mode == "shaped" and code or nil)
    if not ok then
        Lang.setLanguage(was)
        return false, why
    end
    Say.mode, Say.face = mode, face
    return true
end

-- The game's fonts (app.fonts: main.lua, once they are built): a letter is
-- drawable only if every one of them has it, and the pseudo-language
-- accents no other (lang.lua Lang.canDraw). Any value of fonts with
-- hasGlyphs counts (its flags, as fonts.pixel, do not); each letter is
-- asked once.
function Say.useFonts(fonts)
    local known = {}
    Lang.canDraw = function(ch)
        if known[ch] == nil then
            local all = true
            for _, f in pairs(fonts) do
                if (type(f) == "userdata" or type(f) == "table") and f.hasGlyphs and not f:hasGlyphs(ch) then all = false end
            end
            known[ch] = all
        end
        return known[ch]
    end
end

-- The screen's device pixels a unit (the window's scale), for shaped text's
-- own glyphs.
function Say.setScale(k) Text.scale = k end

function Say.print(text, x, y, ...)
    if Say.mode == "shaped" then return Text.print(text, x, y, ...) end
    local g = love.graphics
    if wantsCJK(text) then
        local base = g.getFont()
        local f, k = standIn(base)
        if f then
            local r, sx, sy, ox, oy, kx, ky = ...
            g.setFont(f)
            g.print(text, x or 0, y or 0, r or 0, sx or 1, sy or sx or 1, ox or 0, (oy or 0) + lift(k), kx or 0, ky or 0)
            g.setFont(base)
            return
        end
    end
    return g.print(text, x, y, ...)
end

function Say.printf(text, x, y, limit, ...)
    local mode = Say.mode
    if mode == "shaped" then return Text.printf(text, x, y, limit, ...) end
    local g = love.graphics
    local wrapped = mode == "cjk" and type(text) == "string"
    if wantsCJK(text) then
        local base = g.getFont()
        local f, k = standIn(base)
        if f then
            local align, r, sx, sy, ox, oy, kx, ky = ...
            g.setFont(f)
            if wrapped then
                Wrap.printf(text, x, y, limit, align, r, sx, sy, ox, (oy or 0) + lift(k))
            else
                g.printf(text, x or 0, y or 0, limit, align or "left", r or 0, sx or 1, sy or sx or 1,
                    ox or 0, (oy or 0) + lift(k), kx or 0, ky or 0)
            end
            g.setFont(base)
            return
        end
    end
    if wrapped then return Wrap.printf(text, x, y, limit, ...) end
    return g.printf(text, x, y, limit, ...)
end

function Say.width(font, text)
    if Say.mode == "shaped" then return Text.getWidth(font, text) end
    if wantsCJK(text) then font = standIn(font) or font end
    return font:getWidth(text)
end

function Say.wrap(font, text, limit)
    local mode = Say.mode
    if mode == "shaped" then return Text.getWrap(font, text, limit) end
    if wantsCJK(text) then font = standIn(font) or font end
    if mode == "cjk" and type(text) == "string" then return Wrap.getWrap(font, text, limit) end
    return font:getWrap(text, limit)
end

-- A line's height: in a CJK language Fusion Pixel's line, so rows and boxes
-- are laid out for it.
function Say.height(font)
    if Say.mode == "shaped" then return Text.getHeight(font) end
    if Say.face then
        local f, k = standIn(font)
        if f then return 13 * k end
    end
    return font:getHeight()
end

return Say
