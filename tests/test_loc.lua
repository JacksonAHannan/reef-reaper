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

    -- (Localisation L5, the owner's L6: taller cards, a short text on the
    -- four-card pick, the inspect pane for the rest. tools/loc fit measures
    -- every card text in the rooms the drawing code sets; these hold what
    -- the 2026-12-06 layout reached, as a ratchet.)
    ["the fit report reads its rooms from the drawing code"] = function(t)
        local Fit = require("tools.loc.fit")
        local G = Fit.geometry(root())
        t.eq(G.cardW, 252); t.ok(G.cardH >= 372, "the cards two lines taller: " .. G.cardH)
        t.ok(G.narrowW < G.pickW and G.pickW < G.cardW)
        t.eq(G.paneW, 324, "the shop's pane")
        t.ok(#G.tipWider >= 1, "the inspect pane widens")
    end,

    ["every card text fits the roomiest card and the inspect pane, in English and 30% longer"] = function(t)
        local Fit = require("tools.loc.fit")
        local G = Fit.geometry(root())
        local cards, grafts, stats = Fit.texts()
        t.ok(#cards > 800, "every card text: " .. #cards)
        local sets = { cards = cards, grafts = grafts, stats = stats }
        local en, long = Fit.measure(root(), G, sets, 0), Fit.measure(root(), G, sets, 0.3)
        local function none(r, what) t.eq(r.over, 0, what .. ": " .. (r.list[1] or "")) end
        none(long["collection"], "the roomiest card at +30%")
        none(long["collection, with a variant"], "the roomiest card with a variant at +30%")
        none(long["tooltip"], "the pick's inspect pane at +30%")
        -- On the four-card pick a card shows its short text (a creature's own
        -- text its own short, "card.<id>.short.<creature>.<tier>"): no English
        -- text is cut on any pick, with a variant's pill or without.
        for _, name in ipairs({ "collection", "collection, with a variant", "pick", "pick, with a variant",
            "pick4", "pick4, with a variant", "graft", "stat4", "tooltip", "pane" }) do
            none(en[name], name .. " in English")
        end
        t.eq(Lang.current, "en", "the language left as it was")
    end,

    -- (W36: the cut English texts of the four-card pick got their short texts.
    -- Fit.texts() lists a text once however many creatures read it; here every
    -- creature's text at every tier is measured on its own, so a creature
    -- left without a short cannot hide behind another's.)
    ["no English card text is cut on any pick, for any creature"] = function(t)
        local Fit = require("tools.loc.fit")
        local Pool, Creatures = require("pool"), require("creatures")
        local G = Fit.geometry(root())
        local was = Lang.current
        Lang.setLanguage("en")
        local cards = {}
        for _, id in ipairs(Pool.ORDER) do
            for tier = 1, Pool.MAX_TIER do
                cards[#cards + 1] = { id = id, tier = tier, en = Pool.text(id, nil, tier) }
                for _, c in ipairs(Creatures.ORDER) do
                    cards[#cards + 1] = { id = id, creature = c, tier = tier, en = Pool.text(id, c, tier) }
                end
            end
        end
        Lang.setLanguage(was)
        local en = Fit.measure(root(), G, { cards = cards, grafts = {}, stats = {} }, 0)
        t.ok(#cards > 4000, "every card, tier and creature: " .. #cards)
        for _, name in ipairs({ "collection", "collection, with a variant", "pick", "pick, with a variant", "pick4", "pick4, with a variant" }) do
            t.eq(en[name].over, 0, name .. ": " .. table.concat(en[name].list, "; "))
        end
    end,

    -- (W38: a family rank's footnote, "BLOOD 2: BLOOD FRENZY", took two lines on
    -- a narrow card while the fit counted one, so a variant's 8-line text was
    -- still cut by a line. It is one line now on every pick card: squeezed to
    -- its least, else its short form "BLOOD 2" (card.note.rank_short), else
    -- cut; the whole is in the card's inspect pane.)
    ["every family rank's footnote is one line on a pick card, in English and 30% longer"] = function(t)
        local Fit = require("tools.loc.fit")
        local G = Fit.geometry(root())
        local sets = { cards = {}, grafts = {}, stats = {} }
        local en, long = Fit.measure(root(), G, sets, 0), Fit.measure(root(), G, sets, 0.3)
        for _, name in ipairs({ "rank note, pick", "rank note, pick4" }) do
            t.ok(en[name].total >= 18, name .. ": every family's ranks: " .. en[name].total)
            t.eq(en[name].over, 0, name .. " in English: " .. table.concat(en[name].list, "; "))
            t.eq(long[name].over, 0, name .. " at +30%: " .. table.concat(long[name].list, "; "))
        end
        -- The narrow card keeps the whole of the shorter ones and gives up the
        -- rank's name on the rest (the words: "BLOOD 2").
        local how = en["rank note, pick4"].how
        t.ok(how.short > 0 and how.short + how.squeezed + how.as_is == en["rank note, pick4"].total, "pick4 splits all three ways")
        t.eq(how.cut, 0)
        Lang.setLanguage("en")
        for _, n in ipairs(Fit.rankNotes()) do
            t.ok(#n.short < #n.text, n.text .. " has a shorter form: " .. n.short)
            t.ok(n.text:sub(1, #n.short) == n.short, n.short .. " is the start of " .. n.text)
        end
    end,

    ["a family rank's footnote reaches the card as one line, through the fit"] = function(t)
        local S = love.filesystem.load("source.lua")()
        local cards = S.read("ui_cards.lua")
        t.ok(cards:find('noteShort = Lang.t("card.note.rank_short", words)', 1, true), "the pick builds the short form")
        t.ok(cards:find("if oneLine then note = ui.fitNote(fonts.small, note, noteShort, w - 36, noteBuild, noteName) end", 1, true),
            "and the face fits it")
        t.ok(cards:find("if note and not oneLine then", 1, true), "the text's room counts one line for it")
        t.ok(cards:find('ui.fitPrintf(text, x + 18, y + foot - Say.height(fonts.small), w - 36, "center")', 1, true),
            "and the footnote draws it on its line, squeezed")
        t.ok(Lang.has("card.note.rank_short"), "the short form is in lang/en.lua")
    end,

    -- (W39: the footnotes that name a card, "REPLACES {card} {tier}", "SHAPES
    -- YOUR {card}" and "SHAPED BY {card}", wrapped to two lines on a narrow
    -- card for nearly every name while the fit counted one. They take the rank
    -- note's rule: squeezed, else a short form (the tier gone), else the card's
    -- name cut with "...", the verb kept.)
    ["the footnotes that name a card are one line on a pick card, in English and 30% longer"] = function(t)
        local Fit = require("tools.loc.fit")
        local G = Fit.geometry(root())
        local sets = { cards = {}, grafts = {}, stats = {} }
        local en, long = Fit.measure(root(), G, sets, 0), Fit.measure(root(), G, sets, 0.3)
        local Body = require("body")
        local slotCards = 0
        for _, list in pairs(Body.MEMBERS) do slotCards = slotCards + #list end
        for _, row in ipairs(Fit.NOTE_ROWS) do
            for _, r in ipairs({ en[row], long[row] }) do
                local how = r.how
                t.eq(how.as_is + how.squeezed + how.short + how.cut, r.total, row .. ": every note is drawn one of four ways")
                t.eq(r.over, how.cut, row .. ": a cut note is the one that loses a name's end")
            end
        end
        t.eq(en["replaces note, pick4"].total, slotCards * 3, "a replaces note for every slot card at every tier")
        t.eq(en["shapes note, pick"].total, 2); t.eq(en["shaped-by note, pick"].total, 1)
        -- The wider pick keeps the full footnote for most names; the narrow
        -- one takes the short form or cuts the name, as said.
        local wide, narrow = en["replaces note, pick"].how, en["replaces note, pick4"].how
        t.ok(wide.as_is + wide.squeezed > narrow.as_is + narrow.squeezed, "the three-card pick keeps more of the whole")
        t.ok(narrow.short > 0, "the narrow pick drops the tier from some")
        -- The rank note's own rule stays: no English rank note is cut.
        t.eq(en["rank note, pick4"].over, 0); t.eq(long["rank note, pick4"].over, 0)
    end,

    ["a footnote that names a card keeps its verb when the name is cut, and the short forms are shorter"] = function(t)
        local Fit = require("tools.loc.fit")
        Lang.setLanguage("en")
        local replaces, shapes, shapedBy = Fit.cardNotes(require("fit"))
        for _, list in ipairs({ replaces, shapes, shapedBy }) do
            for _, n in ipairs(list) do
                t.ok(#n.short <= #n.text, n.text .. " is not shorter than " .. n.short)
                t.eq(n.build(n.name), n.short, "build(name) is the short form")
            end
        end
        for _, n in ipairs(replaces) do t.eq(n.short, "REPLACES " .. n.name, "REPLACES's short form is the verb and the name: no tier") end
        t.eq(shapes[1].short:sub(1, 7), "SHAPES ", "SHAPES's short form says SHAPES")
    end,

    ["a footnote that names a card reaches the card as one line, through the fit"] = function(t)
        local S = love.filesystem.load("source.lua")()
        local cards = S.read("ui_cards.lua")
        for _, pair in ipairs({ { "card.note.replaces", "card.note.replaces_short" },
            { "card.note.shapes", "card.note.shapes_short" }, { "card.note.shaped_by", "card.note.shaped_by_short" } }) do
            t.ok(cards:find('named("' .. pair[1] .. '", "' .. pair[2] .. '"', 1, true), pair[1] .. " is built with its short form")
            t.ok(Lang.has(pair[2]), pair[2] .. " is in lang/en.lua")
        end
        t.ok(cards:find("noteShort, noteBuild, noteName)", 1, true), "the pick hands its forms to the face")
    end,

    ["a card's short text is its own at that tier, for the narrow pick only"] = function(t)
        -- The numbers in a text as a set ("1.5", "40"; a full stop ending a
        -- sentence is not part of one).
        local function numbers(s)
            local set = {}
            for num in s:gmatch("%d[%d%.]*") do set[(num:gsub("%.+$", ""))] = true end
            return set
        end
        local Pool, Creatures = require("pool"), require("creatures")
        local en = Common.loadLang(root(), "en")
        local n = 0
        for key in pairs(en.strings) do
            local id, tier = key:match("^card%.([%w_]+)%.short%.(%d)$")
            if id then
                n = n + 1
                tier = tonumber(tier)
                t.ok(Pool.def(id) and Lang.has("card." .. id .. ".text." .. tier), key .. " shortens a text that exists")
                t.eq(Pool.short(id, nil, tier), Lang.t(key))
                -- Every number the short gives is one its full text gives.
                local full = numbers(Lang.t("card." .. id .. ".text." .. tier))
                for num in pairs(numbers(Lang.t(key))) do t.ok(full[num], key .. ": " .. num .. " is not in its text") end
            end
        end
        t.ok(n >= 10, "shorts: " .. n)
        -- A creature's own short ("card.<id>.short.<creature>.<tier>"): for a
        -- creature whose words for the card differ, its numbers the card's own.
        local own = 0
        for key in pairs(en.strings) do
            local id, creature, tier = key:match("^card%.([%w_]+)%.short%.([%w_]+)%.(%d)$")
            if id then
                own = own + 1
                tier = tonumber(tier)
                t.ok(Pool.def(id) and Creatures.DEFS[creature], key .. " names a card and a creature")
                local text = Pool.text(id, creature, tier, true)
                t.ok(text ~= Pool.text(id, nil, tier, true), key .. ": the creature reads its own text for it")
                local short = Pool.short(id, creature, tier)
                t.ok(short and not short:find("{", 1, true), key .. " is filled")
                local full = numbers(Pool.text(id, creature, tier))
                for num in pairs(numbers(short)) do t.ok(full[num], key .. ": " .. num .. " is not in its text") end
            end
        end
        t.ok(own >= 10, "creatures' own shorts: " .. own)
        t.eq(Pool.short("clam_heart", nil, 1), Lang.t("card.clam_heart.short.1"))
        t.eq(Pool.short("venom_glands", nil, 1), nil, "a card that fits has none")
        local S = love.filesystem.load("source.lua")()
        local cards = S.read("ui_cards.lua")
        t.ok(cards:find("(w <= ui.DRAFT_NARROW_W and Pool.short(id, creature, tier)) or Pool.text(id, creature, tier)", 1, true),
            "the narrow card shows it")
        t.ok(cards:find("if cut then text = ui.cutText(lines, fit, w - 36, fonts.body) end", 1, true), "and every card face cuts what does not fit")
    end,

    -- (W35's QA sweep: the shop made 134 KB of garbage a frame, 172 Lang.fill
    -- calls among it, 30 Lang.upper; most of them had nothing to fill or to
    -- change.)
    ["Lang.fill and Lang.upper make no garbage for text with nothing to fill or no accents"] = function(t)
        local function garbage(f)
            collectgarbage("collect"); collectgarbage("stop")
            local before = collectgarbage("count")
            f()
            local used = collectgarbage("count") - before
            collectgarbage("restart")
            return used
        end
        t.eq(Lang.fill("SPIT", { n = 3 }), "SPIT", "no hole: as it was")
        t.eq(Lang.fill("{n} SPITS", { n = 3 }), "3 SPITS", "a hole: filled")
        t.eq(Lang.fill("{n} SPITS", {}), "{n} SPITS", "a hole not given: kept")
        t.eq(Lang.upper("spit ({1})"), "SPIT ({1})", "plain letters")
        t.eq(Lang.upper("caf" .. string.char(195, 169)), "CAF" .. string.char(195, 137), "an accent still goes the long way")
        local params = { n = 3 }
        local fillKB = garbage(function() for _ = 1, 2000 do Lang.fill("Spit it out", params) end end)
        t.ok(fillKB < 8, "2000 fills of a template with no hole made " .. fillKB .. " KB")
        local upperKB = garbage(function() for _ = 1, 2000 do Lang.upper("Spit it out") end end)
        t.ok(upperKB < 8, "2000 upper-cases of plain text made " .. upperKB .. " KB")
    end,
}
