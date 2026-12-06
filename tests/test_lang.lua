-- The string module (lang.lua): placeholders, plurals, fallback, the
-- pseudo-language. Every string below that is not English is test input,
-- never to ship.
local Lang = require("lang")

-- Sample numbers by category, from Unicode CLDR 49's plurals.json (cardinal;
-- its @integer and @decimal samples, read 2026-12-05; the compact "1c6" forms
-- left out: the game never writes a count that way).
local CLDR = {
    en = { one = "1", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    zh = { other = "0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    de = { one = "1", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    fr = { one = "0 1 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5", many = "1000000", other = "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 100 1000 10000 100000 2.0 2.1 2.2 2.3 2.4 2.5 2.6 2.7 2.8 2.9 3.0 3.1 3.2 3.3 3.4 3.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    es = { one = "1 1.0 1.00 1.000 1.0000", many = "1000000", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.1 1.2 1.3 1.4 1.5 1.6 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    ru = { one = "1 21 31 41 51 61 71 81 101 1001", few = "2 3 4 22 23 24 32 33 34 42 43 44 52 53 54 62 102 1002", many = "0 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 100 1000 10000 100000 1000000", other = "0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    pt = { one = "0 1 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5", many = "1000000", other = "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 100 1000 10000 100000 2.0 2.1 2.2 2.3 2.4 2.5 2.6 2.7 2.8 2.9 3.0 3.1 3.2 3.3 3.4 3.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    ja = { other = "0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    ko = { other = "0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    id = { other = "0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    ur = { one = "1", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    hi = { one = "0 1 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 0.00 0.01 0.02 0.03 0.04", other = "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 100 1000 10000 100000 1000000 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 2.1 2.2 2.3 2.4 2.5 2.6 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    te = { one = "1 1.0 1.00 1.000 1.0000", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.1 1.2 1.3 1.4 1.5 1.6 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    bn = { one = "0 1 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 0.00 0.01 0.02 0.03 0.04", other = "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 100 1000 10000 100000 1000000 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 2.1 2.2 2.3 2.4 2.5 2.6 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    sw = { one = "1", other = "0 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 100 1000 10000 100000 1000000 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
    ar = { zero = "0 0.0 0.00 0.000 0.0000", one = "1 1.0 1.00 1.000 1.0000", two = "2 2.0 2.00 2.000 2.0000", few = "3 4 5 6 7 8 9 10 103 104 105 106 107 108 109 110 1003 3.0 4.0 5.0 6.0 7.0 8.0 9.0 10.0 103.0 1003.0", many = "11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 111 1011 11.0 12.0 13.0 14.0 15.0 16.0 17.0 18.0 111.0 1011.0", other = "100 101 102 200 201 202 300 301 302 400 401 402 500 501 502 600 1000 10000 100000 1000000 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.1 1.2 1.3 1.4 1.5 1.6 1.7 10.1 100.0 1000.0 10000.0 100000.0 1000000.0" },
    fa = { one = "0 1 0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 0.00 0.01 0.02 0.03 0.04", other = "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 100 1000 10000 100000 1000000 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 2.1 2.2 2.3 2.4 2.5 2.6 10.0 100.0 1000.0 10000.0 100000.0 1000000.0" },
}

local function fresh()
    Lang.reset()
end

-- A TEST table for code: a plural whose forms name their own category.
local function categoryTable(code)
    local forms = {}
    for _, c in ipairs(Lang.CATEGORIES[code]) do forms[c] = c .. " {count}" end
    return { lang = code, strings = { ["shop.levels_to_spend"] = forms } }
end

return {
    ["every plural category follows CLDR's own samples, in all seventeen languages"] = function(t)
        t.eq(#Lang.ORDER, 17)
        for _, code in ipairs(Lang.ORDER) do
            local samples = CLDR[code]
            t.ok(samples, "samples for " .. code)
            local have = {}
            for _, c in ipairs(Lang.CATEGORIES[code]) do
                have[c] = true
                t.ok(samples[c], code .. " has samples for " .. c)
            end
            for category, list in pairs(samples) do
                t.ok(have[category], code .. " lists the category " .. category)
                for n in list:gmatch("%S+") do
                    t.eq(Lang.plural(code, n), category, code .. " " .. n)
                    if not n:find("%.") then t.eq(Lang.plural(code, tonumber(n)), category, code .. " number " .. n) end
                end
            end
        end
    end,

    ["a count that is no number, or negative, still takes a form"] = function(t)
        t.eq(Lang.plural("en", nil), "other")
        t.eq(Lang.plural("ru", "many"), "other")
        t.eq(Lang.plural("en", -1), "one")
        t.eq(Lang.plural("en", 1.5), "other")
        t.eq(Lang.plural("qps", 1), "one")
    end,

    ["each language picks its own form of a plural string"] = function(t)
        fresh()
        for _, code in ipairs(Lang.ORDER) do
            if code ~= "en" then
                Lang.register(code, categoryTable(code))
                t.ok(Lang.setLanguage(code))
                for _, n in ipairs({ 0, 1, 2, 3, 5, 11, 21, 100, 1000000 }) do
                    t.eq(Lang.t("shop.levels_to_spend", { count = n }),
                        Lang.plural(code, n) .. " " .. Lang.number(n), code .. " " .. n)
                end
            end
        end
        fresh()
        t.eq(Lang.t("shop.levels_to_spend", { count = 1 }), "1 LEVEL TO SPEND")
        t.eq(Lang.t("shop.levels_to_spend", { count = 3 }), "3 LEVELS TO SPEND")
        t.eq(Lang.t("shop.levels_to_spend"), "{count} LEVELS TO SPEND")
    end,

    ["named placeholders are filled, in any order, with Western digits"] = function(t)
        fresh()
        t.eq(Lang.t("milestone.grown.text", { family = "Venom", rank = 4 }), "Grow Venom to rank 4 in a run.")
        t.eq(Lang.t("list.and", { last = "FUSIONS", head = "BANISH" }), "BANISH AND FUSIONS")
        t.eq(Lang.fill("{a}{a} {b}", { a = "x", b = "100% {a}" }), "xx 100% {a}", "a value is not filled again")
        t.eq(Lang.fill("{name} stays", {}), "{name} stays", "a value not given is left to be seen")
        t.eq(Lang.fill("{ not one } {1}", { ["1"] = "x" }), "{ not one } {1}")
        t.eq(Lang.number(2500), "2500")
        t.eq(Lang.number(0.1 + 0.2), "0.3")
        t.eq(Lang.number(-3), "-3")
    end,

    ["a key the language lacks falls back to English, with English's plurals"] = function(t)
        fresh()
        Lang.register("ru", { lang = "ru", strings = { ["tide.calm.name"] = "TEST RU", ["tide.blood.name"] = "" } })
        t.ok(Lang.setLanguage("ru"))
        t.eq(Lang.t("tide.calm.name"), "TEST RU")
        t.eq(Lang.t("tide.dark.name"), "DEEP DARK")
        t.eq(Lang.t("tide.blood.name"), "BLOOD TIDE", "an empty translation is not one")
        t.eq(Lang.t("shop.levels_to_spend", { count = 21 }), "21 LEVELS TO SPEND", "English counts 21 as many")
        t.ok(Lang.untranslated["tide.dark.name"])
        t.ok(not Lang.untranslated["tide.calm.name"])
        fresh()
    end,

    ["a translated plural without the form needed takes its other, else English"] = function(t)
        fresh()
        Lang.register("ru", { lang = "ru", strings = { ["shop.levels_to_spend"] = { other = "TEST {count}" },
            ["shop.parts_grow"] = { few = "TEST {parts}" } } })
        t.ok(Lang.setLanguage("ru"))
        t.eq(Lang.t("shop.levels_to_spend", { count = 2 }), "TEST 2")
        t.eq(Lang.t("shop.parts_grow", { count = 1, parts = "MAW" }), "MAW GROWS")
        fresh()
    end,

    ["a list of names is joined by list.comma and list.and"] = function(t)
        fresh()
        t.eq(Lang.list({}), nil)
        t.eq(Lang.list({ "THE TRAY" }), "THE TRAY")
        t.eq(Lang.list({ "THE TRAY", "BANISH" }), "THE TRAY AND BANISH")
        t.eq(Lang.list({ "THE TRAY", "BANISH", "FUSIONS", "THE DESCENT" }), "THE TRAY, BANISH, FUSIONS AND THE DESCENT")
        fresh()
    end,

    ["a key English lacks shows as itself and is noted"] = function(t)
        fresh()
        t.eq(Lang.t("no.such.key", { count = 1 }), "no.such.key")
        t.ok(Lang.missing["no.such.key"])
        t.ok(not Lang.has("no.such.key"))
        t.ok(Lang.has("tide.calm.name"))
        fresh()
    end,

    ["an unknown language, or one without a file, changes nothing"] = function(t)
        fresh()
        local ok, why = Lang.setLanguage("tlh")
        t.ok(not ok and why:find("unknown"))
        Lang.DIR = "lang_nowhere"
        ok = Lang.setLanguage("de")
        Lang.DIR = "lang"
        t.ok(not ok)
        t.eq(Lang.current, "en")
        fresh()
        t.eq(Lang.available()[1], "en")
    end,

    ["the pseudo-language brackets, accents and lengthens by about a third"] = function(t)
        fresh()
        t.ok(Lang.setLanguage("qps"))
        -- (Its letters: a newline is layout, and lang.lua neither counts nor grows it.)
        local function length(s) local n = 0; for ch in s:gmatch(Lang.UTF8) do if ch ~= "\n" then n = n + 1 end end; return n end
        local en = Lang.data("en").strings
        local seen = 0
        for key, entry in pairs(en) do
            if type(entry) == "string" then
                local s = Lang.t(key)
                seen = seen + 1
                t.eq(s:sub(1, 1), "[", key)
                t.eq(s:sub(-1), "]", key)
                local plain, holes = entry:gsub(Lang.PLACEHOLDER, "")
                local mine, mineHoles = s:sub(2, -2):gsub(Lang.PLACEHOLDER, "")
                t.eq(mineHoles, holes, key .. " keeps its placeholders")
                t.eq(length(mine), length(plain) + math.ceil(length(plain) * 0.35), key)
            end
        end
        t.ok(seen > 40, "a few dozen English strings")
        t.eq(Lang.t("tide.calm.danger_short"), "[ÑÖÖÑÉÉ]")
        local one = Lang.t("shop.levels_to_spend", { count = 1 })
        t.ok(one:find("^%[1 ") and not one:find("SPEND", 1, true), one)
        t.ok(Lang.t("milestone.grown.text", { family = "Venom", rank = 4 }):find("Venom", 1, true),
            "a value that bypassed the table stays plain, to be seen")
        t.eq(Lang.pseudoize(""), "")
        fresh()
    end,

    ["the pseudo-language only accents what the fonts can draw"] = function(t)
        fresh()
        t.eq(Lang.pseudoize("NONE"), "[ÑÖÖÑÉÉ]")
        Lang.canDraw = function(ch) return ch == "É" end
        t.eq(Lang.pseudoize("NONE"), "[NOONÉÉ]")
        Lang.canDraw = nil
        Lang.pseudoAccents = false
        t.eq(Lang.pseudoize("{count} wins"), "[{count} wiinso]")
        t.eq(Lang.pseudoize("Beat a boss."), "[Beeaat aa booss.o]")
        fresh()
    end,

    ["upper case covers accented Latin and Cyrillic, and leaves other scripts"] = function(t)
        t.eq(Lang.upper("Größe é à ç œ ÿ ž ő ł ñ"), "GRÖSSE É À Ç Œ Ÿ Ž Ő Ł Ñ")
        t.eq(Lang.upper("щука ёж, Рыба"), "ЩУКА ЁЖ, РЫБА")
        t.eq(Lang.upper("毒 ひれ 물고기 ÷ 10%"), "毒 ひれ 물고기 ÷ 10%")
    end,
}
