-- The localisation tools (tools/loc): the checker, the translators' TSV and
-- the extractor. Every translation below is test input, never to ship.
local Lang = require("lang")
local Common = require("tools.loc.common")
local Check = require("tools.loc.check")
local Tsv = require("tools.loc.tsv")
local Extract = require("tools.loc.extract")
local Lexer = require("tools.loc.lexer")
local Fonts = require("tools.loc.fonts")

local function root()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

-- A small English table (TEST).
local EN = {
    lang = "en",
    meta = {
        ["a.*"] = { note = "any", max = 20 },
        ["a.name"] = { note = "the name", font = "small" },
        ["a.box"] = { width = 10, lines = 2, max = 100 },
    },
    strings = {
        ["a.name"] = "Reef",
        ["a.box"] = "one two three",
        ["a.hello"] = "Hello {name}",
        ["a.levels"] = { one = "{count} level", other = "{count} levels" },
    },
}

-- Fonts that draw ASCII only, 1 px a character (TEST).
local ASCII = {
    drawnIn = function() return { { "test", false } } end,
    boxFace = function() return "test", false end,
    has = function(_, ch) return #ch == 1 end,
    width = function(_, s) return #s end,
}

local function find(R, kind, key)
    for _, i in ipairs(R.issues) do
        if i.kind == kind and (not key or i.key == key) then return i end
    end
end

local function german(strings, source)
    return { lang = "de", strings = strings, source = source }
end

-- A whole translation of EN that passes (TEST).
local function good()
    return german({ ["a.name"] = "Riff", ["a.box"] = "ein zwei drei", ["a.hello"] = "Hallo {name}",
        ["a.levels"] = { one = "{count} Stufe", other = "{count} Stufen" } })
end

return {
    ["lang/en.lua passes the checker with the game's own fonts"] = function(t)
        local en = Common.loadLang(root(), "en")
        local pixel = Fonts.coverage(root()):language("en")
        local R = Check.english(en, pixel)
        local first = R.issues[1]
        t.eq(R.errors, 0, first and (first.key .. ": " .. first.text))
        t.ok(R.total > 40)
    end,

    ["the pixel fonts' characters and widths are read from the strips"] = function(t)
        local pixel = Fonts.coverage(root()):language("de")
        t.ok(pixel.has("font_pixel_small", "a"))
        t.ok(not pixel.has("font_pixel", "a"), "the caps font has no lower case")
        t.ok(not pixel.has("font_pixel_small", "毒"))
        local one, two = pixel.width("font_pixel_small", "A"), pixel.width("font_pixel_small", "AA")
        t.ok(one > 0 and one % 3 == 0, "whole art pixels at 3x")
        t.eq(two, 2 * one)
        local none, why = Fonts.coverage(root(), root() .. "/no-such-folder"):language("zh")
        t.ok(not none and why:find("fusion%-pixel"))
    end,

    ["the most exact meta wins, field by field"] = function(t)
        local m = Common.meta(EN, "a.name")
        t.eq(m.note, "the name")
        t.eq(m.max, 20)
        t.eq(m.font, "small")
        t.eq(Common.meta(EN, "a.hello").note, "any")
        t.eq(Common.meta(EN, "b.name").note, nil)
    end,

    ["a whole, right translation passes"] = function(t)
        local R = Check.language(EN, "de", good(), ASCII)
        t.eq(R.errors, 0, R.issues[1] and R.issues[1].text)
        t.eq(R.done, 4)
    end,

    ["missing and extra keys are errors; partial makes the missing warnings"] = function(t)
        local data = german({ ["a.name"] = "Riff", ["a.gone"] = "x", ["a.box"] = "" })
        local R = Check.language(EN, "de", data, ASCII)
        t.ok(find(R, "missing", "a.hello"))
        t.ok(find(R, "missing", "a.box"), "an empty string is missing")
        t.eq(find(R, "extra").key, "a.gone")
        t.eq(find(R, "missing").level, "error")
        R = Check.language(EN, "de", data, ASCII, { partial = true })
        t.eq(find(R, "missing").level, "warning")
        t.eq(R.errors, 1, "the extra key")
    end,

    ["placeholders must match the English"] = function(t)
        local data = good()
        data.strings["a.hello"] = "Hallo {nme}"
        local R = Check.language(EN, "de", data, ASCII)
        t.eq(R.errors, 2, "one unknown, one missing")
        data = good()
        data.strings["a.levels"] = { one = "eine Stufe", other = "Stufen" }
        R = Check.language(EN, "de", data, ASCII)
        t.eq(R.errors, 1, "German's one is only 1, so it may leave the count out; other may not")
        t.eq(find(R, "placeholder").key, "a.levels#other")
    end,

    ["a plural needs every category of its language"] = function(t)
        local data = { lang = "ru", strings = { ["a.name"] = "R", ["a.box"] = "x", ["a.hello"] = "{name}",
            ["a.levels"] = { one = "x", few = "{count}", other = "{count}", two = "{count}" } } }
        local R = Check.language(EN, "ru", data, ASCII)
        t.ok(find(R, "plural", "a.levels").text:find("many"))
        t.ok(find(R, "placeholder", "a.levels#one"), "Russian's one is also 21 and 31: the count must stay")
        t.eq(R.warnings, 1, "two is no Russian category")
        t.ok(Check.oneNumber("ar", "zero") and Check.oneNumber("ar", "two") and Check.oneNumber("en", "one"))
        t.ok(not Check.oneNumber("fr", "one") and not Check.oneNumber("ar", "few"))
        data = good()
        data.strings["a.levels"] = "Stufen {count}"
        t.ok(find(Check.language(EN, "de", data, ASCII), "shape", "a.levels"))
        data.lang = "ja"
        t.ok(not find(Check.language(EN, "ja", data, ASCII), "shape"), "one string serves a language of one category")
    end,

    ["characters the fonts lack are reported"] = function(t)
        local data = good()
        data.strings["a.name"] = "Rïff"
        local R = Check.language(EN, "de", data, ASCII)
        t.ok(find(R, "glyph", "a.name").text:find("ï"))
        t.ok(R.glyphs.test["ï"])
    end,

    ["lengths keep to their budgets, in characters and in boxes"] = function(t)
        local data = good()
        data.strings["a.name"] = string.rep("x", 21)
        data.strings["a.box"] = "eins zwei drei vier fuenf"
        local R = Check.language(EN, "de", data, ASCII)
        t.ok(find(R, "length", "a.name"))
        t.ok(find(R, "box", "a.box").text:find("3 lines"))
        t.eq(Check.cells("毒ab"), 4)
        t.eq(Check.cells("한글"), 4)
        t.eq(Check.cells("e\204\129"), 1, "a combining mark takes no room")
        t.eq(Check.lines(function(s) return #s end, "aaa bbb\nccccccccc", 7), 3)
    end,

    ["a changed English string is reported stale"] = function(t)
        local data = good()
        data.source = { ["a.name"] = Common.hash("Reef"), ["a.hello"] = Common.hash("Hi {name}") }
        local R = Check.language(EN, "de", data, ASCII)
        t.eq(find(R, "stale").key, "a.hello")
        t.eq(R.errors, 0)
        t.ok(Common.hash({ one = "a", other = "b" }) ~= Common.hash({ one = "a", other = "c" }))
    end,

    ["the pseudo-language rehearses the check without errors"] = function(t)
        Lang.reset()
        local R = Check.language(EN, "qps", Check.pseudoTable(EN), ASCII)
        t.eq(R.errors, 0)
        t.ok(find(R, "glyph"))
        t.ok(not find(R, "placeholder"))
        t.ok(Lang.pseudoAccents)
        t.ok(not find(Check.language(EN, "qps", Check.pseudoTable(EN, true), ASCII), "glyph"))
        t.ok(Lang.pseudoAccents, "left as it was")
    end,

    ["the translator's rows: one a plural category, with context and budget"] = function(t)
        local rows = Tsv.rows(EN, nil, "ru")
        local by = {}
        for _, r in ipairs(rows) do by[r.key] = r end
        t.eq(#rows, 7)
        t.eq(by["a.levels#one"].english, "{count} level")
        t.eq(by["a.levels#few"].english, "{count} levels")
        t.ok(by["a.levels#few"].context:find("2, 3, 4"))
        t.ok(by["a.levels#few"].context:find("Keep {count}", 1, true))
        t.eq(by["a.name"].max, "20")
        t.ok(by["a.box"].context:find("10 px, 2 lines"))
        t.eq(#Tsv.rows(EN, nil, "ja"), 4)
        t.eq(#Tsv.rows(EN, nil, "ar"), 9)
    end,

    ["a TSV round trip keeps every character"] = function(t)
        local rows = { { key = "a.name", english = "+30% MEAT", translation = "=1 \\ a\tb\nc \"d\" {x}", context = "-", max = "" } }
        local text = Tsv.encode(rows)
        t.ok(text:find("\\+30% MEAT", 1, true), "no spreadsheet formula")
        t.eq(select(2, text:gsub("\n", "")), 2, "one line a row")
        local back = Tsv.decode(text:gsub("\n", "\r\n"))
        for _, c in ipairs(Tsv.COLUMNS) do t.eq(back[1][c], rows[1][c], c) end
        t.errors(function() Tsv.decode("key\tenglish\nx\ty\n") end, "translation")
    end,

    ["import writes a language file that loads back the same"] = function(t)
        local rows = Tsv.rows(EN, nil, "de")
        for _, r in ipairs(rows) do r.translation = "T " .. r.english .. " \"q\" \\ \n" end
        local data, notes, taken = Tsv.merge(EN, nil, "de", Tsv.decode(Tsv.encode(rows)))
        t.eq(taken, #rows)
        t.eq(#notes, 0)
        local loaded = assert(loadstring(Tsv.serialize(data)))()
        t.eq(loaded.lang, "de")
        t.eq(loaded.strings["a.hello"], "T Hello {name} \"q\" \\ \n")
        t.eq(loaded.strings["a.levels"].one, "T {count} level \"q\" \\ \n")
        t.eq(loaded.source["a.levels"], Common.hash(EN.strings["a.levels"]))
        local again = Tsv.rows(EN, loaded, "de")
        for i, r in ipairs(again) do t.eq(r.translation, rows[i].translation, r.key) end
    end,

    ["import keeps what a TSV leaves empty, and notes what it cannot take"] = function(t)
        local old = german({ ["a.name"] = "Riff", ["a.gone"] = "x" }, { ["a.name"] = "00000000" })
        local rows = {
            { key = "a.name", english = "Reef", translation = "" },
            { key = "a.hello", english = "Hi {name}", translation = "Hallo {name}" },
            { key = "a.nothing", english = "x", translation = "y" },
            { key = "a.levels", english = "{count} levels", translation = "y" },
        }
        local data, notes, taken = Tsv.merge(EN, old, "de", rows)
        t.eq(taken, 1)
        t.eq(data.strings["a.name"], "Riff")
        t.eq(data.source["a.name"], "00000000", "still stale")
        t.eq(data.source["a.hello"], "stale", "translated from older English")
        t.eq(data.strings["a.gone"], nil)
        t.eq(#notes, 4)
        -- A stale string is exported with its translation set aside, so only
        -- writing it again clears the mark.
        for _, r in ipairs(Tsv.rows(EN, data, "de")) do
            if r.key == "a.name" then
                t.eq(r.translation, "")
                t.ok(r.context:find("Old translation: Riff", 1, true))
            end
        end
        t.errors(function() Tsv.merge(EN, nil, "de", { rows[2], rows[2] }) end, "two rows")
        t.errors(function() Tsv.merge(EN, nil, "en", {}) end, "translation language")
    end,

    ["the extractor keeps player text and leaves the rest"] = function(t)
        local src = [==[
            local A = { label = "HUD SCALE", help = "Size of the HUD.", id = "hud_scale" }
            local s = require("some module")                  -- "A COMMENT HERE"
            --[[ "ANOTHER COMMENT" ]]
            if fam == "VENOM" or t["INK"] then error("broken thing") end
            local shader = "vec4 effect(vec4 c) { return c; }"
            print("debug words here")
            draw("assets/sprites/logo.png", "#FFAA00", "%d", name:upper(), "GROWN " .. n)
            local long = [[Eat
everything.]]
        ]==]
        local rows, uppers = Extract.scan(src, "x.lua")
        local got = {}
        for _, r in ipairs(rows) do got[#got + 1] = r.text end
        t.eq(table.concat(got, "|"), "HUD SCALE|Size of the HUD.|GROWN |Eat\neverything.")
        t.eq(uppers, 1)
        t.ok(rows[3].joined and not rows[1].joined)
        t.eq(rows[4].line, 8)
        local toks = Lexer.tokens([[x = 'a\'b\n\65' .. "c"]])
        t.eq(toks[3].value, "a'b\nA")
        t.eq(toks[4].value, "..")
    end,

    -- (The main.lua split's check: no player text outside lang/. A ratchet
    -- until the screens' text has moved: tools/loc/left.lua.)
    ["no file has more player text outside lang/en.lua than tools/loc/left.lua allows"] = function(t)
        local left = dofile(root() .. "/tools/loc/left.lua")
        local files = Extract.collect(root())
        for _, f in ipairs(files) do
            local allowed = left[f.name] or 0
            local first
            for _, r in ipairs(f.rows) do first = first or r end
            t.ok(#f.rows <= allowed, string.format("%s: %d literals a player reads, %d allowed: move the new text to "
                .. "lang/en.lua (lang/README.md, \"Adopting it\")%s", f.name, #f.rows, allowed,
                first and (" (the first is line " .. first.line .. ": " .. first.text .. ")") or ""))
        end
    end,
}
