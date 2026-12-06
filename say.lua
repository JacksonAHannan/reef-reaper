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

local Lang = require("lang")
local Text = require("text")
local Wrap = require("cjkwrap")

local Say = {
    mode = "pixel",            -- "pixel", "cjk" or "shaped"
}

-- The mode language code's text needs (Lang.INFO), "pixel" for the
-- pseudo-language.
function Say.modeOf(code)
    local info = Lang.INFO[code]
    if not info then return "pixel" end
    if info.fonts == "shaped" then return "shaped" end
    if info.wrap == "cjk" then return "cjk" end
    return "pixel"
end

-- Makes code the language of the game's text: lang.lua's strings, and the
-- printing its script needs. Returns true, or false and why (the language
-- then stays as it was).
function Say.setLanguage(code)
    local was = Lang.current
    local ok, why = Lang.setLanguage(code)
    if not ok then return false, why end
    local mode = Say.modeOf(code)
    ok, why = Text.setLanguage(mode == "shaped" and code or nil)
    if not ok then
        Lang.setLanguage(was)
        return false, why
    end
    Say.mode = mode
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
    return love.graphics.print(text, x, y, ...)
end

function Say.printf(text, x, y, limit, ...)
    local mode = Say.mode
    if mode == "shaped" then return Text.printf(text, x, y, limit, ...) end
    if mode == "cjk" and type(text) == "string" then return Wrap.printf(text, x, y, limit, ...) end
    return love.graphics.printf(text, x, y, limit, ...)
end

function Say.width(font, text)
    if Say.mode == "shaped" then return Text.getWidth(font, text) end
    return font:getWidth(text)
end

function Say.wrap(font, text, limit)
    local mode = Say.mode
    if mode == "shaped" then return Text.getWrap(font, text, limit) end
    if mode == "cjk" and type(text) == "string" then return Wrap.getWrap(font, text, limit) end
    return font:getWrap(text, limit)
end

function Say.height(font)
    if Say.mode == "shaped" then return Text.getHeight(font) end
    return font:getHeight()
end

return Say
