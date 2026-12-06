-- fit.lua: fitting a translation's longer text into the room a label was
-- drawn for (lang/README.md, "Fit"). Pure measuring: a stand-in font whose
-- every letter is 10 px wide and 20 high, wrapping at spaces.
local Fit = require("fit")
local Say = require("say")

local font = {}
function font:getWidth(s) return #tostring(s) * 10 end
function font:getHeight() return 20 end
function font:getWrap(text, limit)
    local lines, cur = {}, nil
    for word in tostring(text):gmatch("%S+") do
        if cur and (#cur + 1 + #word) * 10 > limit then lines[#lines + 1] = cur; cur = nil end
        cur = cur and (cur .. " " .. word) or word
    end
    if cur then lines[#lines + 1] = cur end
    local widest = 0
    for _, l in ipairs(lines) do widest = math.max(widest, #l * 10) end
    return widest, lines
end

return {
    ["text that fits is not squeezed, and text that does not is, down to the least"] = function(t)
        t.eq(Fit.k(font, "BACK", 100), 1)
        t.eq(Fit.k(font, "", 100), 1)
        t.near(Fit.k(font, "ABCDEFGHIJ", 80), 0.8, 1e-9, "10 letters in 80 px")
        t.eq(Fit.k(font, "ABCDEFGHIJ", 10), Fit.MIN_FIT, "never past the least")
    end,

    ["a cut keeps whole letters and ends in dots"] = function(t)
        t.eq(Fit.cut(font, "SHORT", 100), "SHORT")
        local s = Fit.cut(font, "ABCDEFGHIJ", 60, 1)
        t.eq(s, "ABC...")
        t.ok(font:getWidth(s) <= 60)
        t.eq(Fit.cut(font, "ABCDEFGHIJ", 44, 0.5), "ABCDE...", "a squeezed line holds more")
        -- a letter with an accent is two bytes: never cut in half
        local f2 = { getWidth = function(_, s) local n = 0 for _ in tostring(s):gmatch(require("lang").UTF8) do n = n + 1 end return n * 10 end }
        t.eq(Fit.cut(f2, "ÀÉÎÕÜÀÉÎÕÜ", 60, 1), "ÀÉÎ...")
    end,

    -- (A card's footnote, a family rank's: always one line, W38.)
    ["a one-line note keeps its full text while squeezing holds it, then its short form, then is cut"] = function(t)
        -- 10 px a letter, the least squeeze 0.62: a text holds in w if it is at most w / 6.2 letters.
        local full, short = "ABCDEFGHIJ: KLMNOPQRS", "ABCDEFGHIJ"        -- 21 and 10 letters
        local text, kind = Fit.note(font, full, short, 400)
        t.eq(text, full); t.eq(kind, "full", "room to spare")
        text, kind = Fit.note(font, full, short, 21 * 10 * Fit.MIN_FIT + 1)
        t.eq(text, full); t.eq(kind, "full", "squeezed to the least")
        text, kind = Fit.note(font, full, short, 21 * 10 * Fit.MIN_FIT - 1)
        t.eq(text, short); t.eq(kind, "short", "the full text is too long even squeezed")
        text, kind = Fit.note(font, full, short, 10 * 10 * Fit.MIN_FIT - 1)
        t.eq(text, short); t.eq(kind, "cut", "even the short form is too long: it is cut")
        text, kind = Fit.note(font, full, nil, 21 * 10 * Fit.MIN_FIT - 1)
        t.eq(text, full); t.eq(kind, "cut", "no short form: the text is cut")
    end,

    -- (A footnote that names a card, W39: the name is cut, the verb kept.)
    ["a note that names a card cuts the name, not the verb, when its short form still does not hold"] = function(t)
        -- 10 px a letter, the least squeeze 0.62: w = 150 holds 24 letters.
        local function build(name) return "REPLACES " .. name end
        local full, short, name = "REPLACES VENOM GLANDS III", "REPLACES VENOM GLANDS", "VENOM GLANDS"
        local w = 25 * 10 * Fit.MIN_FIT + 1
        local text, kind = Fit.note(font, full, short, w, build, name)
        t.eq(text, full); t.eq(kind, "full")
        w = 21 * 10 * Fit.MIN_FIT + 1
        text, kind = Fit.note(font, full, short, w, build, name)
        t.eq(text, short); t.eq(kind, "short", "the tier goes first")
        w = 17 * 10 * Fit.MIN_FIT + 1
        text, kind = Fit.note(font, full, short, w, build, name)
        t.eq(kind, "cut"); t.eq(text, "REPLACES VENOM...", "the name is cut to the letters that hold, with the dots")
        w = 10 * 10 * Fit.MIN_FIT + 1
        text, kind = Fit.note(font, full, short, w, build, name)
        t.eq(kind, "cut"); t.eq(text, short, "no cut name holds the verb as well: the plain cut (ui.fitPrintf) is left")
    end,

    ["a block wraps if it can, squeezes when it must, and is cut at a whole line when nothing helps"] = function(t)
        local k, lines, shown = Fit.block(font, "ONE TWO THREE", 100, 40)
        t.eq(k, 1); t.eq(#lines, 2); t.eq(shown, "ONE TWO THREE", "the text untouched when it fits")
        -- 4 lines of 20 px want 80 px: a 60 px box squeezes it
        k, lines = Fit.block(font, "AAAA BBBB CCCC DDDD", 50, 60)
        t.ok(k < 1 and #lines * 20 * k <= 60.5, "squeezed to fit")
        -- a box far too small: the squeeze stops at the least, the lines are cut
        k, lines, shown = Fit.block(font, "AAAA BBBB CCCC DDDD EEEE FFFF", 50, 30)
        t.eq(k, Fit.MIN_FIT)
        t.ok(#lines <= 2 and shown:find("%.%.%.$"), "cut at a whole line with dots: " .. shown)
    end,
}
