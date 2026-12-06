-- Reef Reaper -- the string module (localisation, 2026-12-05): player text by
-- key, in English and the sixteen languages of 1.0. Pure Lua: no LOVE calls.
-- lang/README.md has the key names and the file format.
--
--   Lang.t("tide.blood.name")                    -> "BLOOD TIDE"
--   Lang.t("milestone.grown.text", { family = "Venom", rank = 4 })
--   Lang.t("shop.levels_to_spend", { count = 2 }) -> "2 LEVELS TO SPEND"
--
-- A string names its values ({count}, {name}) and is a whole sentence: never
-- join translated pieces with "..". A plural string is a table of Unicode
-- CLDR categories chosen by {count}. A key the current language lacks is
-- shown in English; a key English lacks is shown as itself (and noted in
-- Lang.missing). The pseudo-language "qps" is English accented, lengthened by
-- about a third and bracketed, so a screen walk shows text that bypasses the
-- table (no brackets) and text that is clipped (no closing bracket).
-- Numbers are written in Western digits in every language (the owner's pick).

local Lang = {}

Lang.FALLBACK = "en"
Lang.PSEUDO = "qps"
Lang.DIR = "lang"                     -- where the language files are (require names)

-- English and the sixteen languages of 1.0, in menu order.
Lang.ORDER = { "en", "zh", "de", "fr", "es", "ru", "pt", "ja", "ko", "id", "ur", "hi", "te", "bn", "sw", "ar", "fa" }

-- name: for tools and logs. native: for a language menu. fonts: "pixel" (the
-- game's own three pixel fonts), "cjk" (a CJK pixel font) or "shaped"
-- (HarfBuzz and a Noto font). wrap: "cjk" breaks between characters
-- (cjkwrap.lua); else at spaces. rtl: lines start at the right (right-aligned;
-- screens are not mirrored). steam: Steam's API names (none: Steam cannot
-- report it to the game).
Lang.INFO = {
    en = { name = "English", native = "English", fonts = "pixel", steam = { "english" } },
    zh = { name = "Chinese (Simplified)", native = "简体中文", fonts = "cjk", wrap = "cjk", steam = { "schinese" } },
    de = { name = "German", native = "Deutsch", fonts = "pixel", steam = { "german" } },
    fr = { name = "French", native = "Français", fonts = "pixel", steam = { "french" } },
    es = { name = "Spanish", native = "Español", fonts = "pixel", steam = { "spanish", "latam" } },
    ru = { name = "Russian", native = "Русский", fonts = "pixel", steam = { "russian" } },
    pt = { name = "Portuguese (Brazil)", native = "Português (Brasil)", fonts = "pixel", steam = { "brazilian" } },
    ja = { name = "Japanese", native = "日本語", fonts = "cjk", wrap = "cjk", steam = { "japanese" } },
    ko = { name = "Korean", native = "한국어", fonts = "cjk", steam = { "koreana" } },
    id = { name = "Indonesian", native = "Bahasa Indonesia", fonts = "pixel", steam = { "indonesian" } },
    ur = { name = "Urdu", native = "اردو", fonts = "shaped", rtl = true },
    hi = { name = "Hindi", native = "हिन्दी", fonts = "shaped" },
    te = { name = "Telugu", native = "తెలుగు", fonts = "shaped" },
    bn = { name = "Bangla", native = "বাংলা", fonts = "shaped" },
    sw = { name = "Swahili", native = "Kiswahili", fonts = "pixel" },
    ar = { name = "Arabic", native = "العربية", fonts = "shaped", rtl = true, steam = { "arabic" } },
    fa = { name = "Farsi", native = "فارسی", fonts = "shaped", rtl = true },
}

---------------------------------------------------------------------------
-- Plurals: Unicode CLDR 49, supplemental/plurals.json, cardinal rules (read
-- 2026-12-05; tests/test_lang.lua holds CLDR's own sample numbers).

Lang.CATEGORY_ORDER = { "zero", "one", "two", "few", "many", "other" }

-- A count (a number, or a string of digits such as "1.50") as CLDR's
-- operands: n its absolute value, i its integer part, v its decimals shown.
-- nil: not a number.
function Lang.operands(count)
    local s = type(count) == "number" and Lang.number(count) or count
    if type(s) ~= "string" then return nil end
    local whole, frac = s:match("^%-?(%d+)%.(%d+)$")
    if not whole then
        whole = s:match("^%-?(%d+)$")
        frac = ""
    end
    if not whole then return nil end
    local n = tonumber(frac == "" and whole or (whole .. "." .. frac))
    return n, tonumber(whole), #frac
end

local function millions(n, i, v) return v == 0 and i ~= 0 and i % 1000000 == 0 end

local function oneInteger(n, i, v) return (i == 1 and v == 0) and "one" or "other" end
local function zeroOrOne(n, i) return (i == 0 or n == 1) and "one" or "other" end
local function onlyOther() return "other" end
local function french(n, i, v)
    if i == 0 or i == 1 then return "one" end
    return millions(n, i, v) and "many" or "other"
end

local RULES = {
    en = oneInteger, de = oneInteger, sw = oneInteger, ur = oneInteger,
    te = function(n) return n == 1 and "one" or "other" end,
    hi = zeroOrOne, bn = zeroOrOne, fa = zeroOrOne,
    zh = onlyOther, ja = onlyOther, ko = onlyOther, id = onlyOther,
    fr = french, pt = french,
    es = function(n, i, v)
        if n == 1 then return "one" end
        return millions(n, i, v) and "many" or "other"
    end,
    ru = function(n, i, v)
        if v ~= 0 then return "other" end
        local d, h = i % 10, i % 100
        if d == 1 and h ~= 11 then return "one" end
        if d >= 2 and d <= 4 and (h < 12 or h > 14) then return "few" end
        return "many"
    end,
    ar = function(n)
        if n == 0 then return "zero" end
        if n == 1 then return "one" end
        if n == 2 then return "two" end
        local h = n % 100
        if h == math.floor(h) then
            if h >= 3 and h <= 10 then return "few" end
            if h >= 11 then return "many" end
        end
        return "other"
    end,
}

-- The categories each language has, in CLDR's order.
Lang.CATEGORIES = {
    en = { "one", "other" }, zh = { "other" }, de = { "one", "other" }, fr = { "one", "many", "other" },
    es = { "one", "many", "other" }, ru = { "one", "few", "many", "other" }, pt = { "one", "many", "other" },
    ja = { "other" }, ko = { "other" }, id = { "other" }, ur = { "one", "other" }, hi = { "one", "other" },
    te = { "one", "other" }, bn = { "one", "other" }, sw = { "one", "other" },
    ar = { "zero", "one", "two", "few", "many", "other" }, fa = { "one", "other" },
}

-- The plural category of count in language code ("other" for a count that is
-- not a number). The pseudo-language counts as English.
function Lang.plural(code, count)
    local n, i, v = Lang.operands(count)
    if not n then return "other" end
    return (RULES[code] or RULES.en)(n, i, v)
end

---------------------------------------------------------------------------
-- Values.

-- A number in Western digits: whole numbers without a point.
function Lang.number(x)
    if x == math.floor(x) and math.abs(x) < 1e15 then return string.format("%.0f", x) end
    return string.format("%.14g", x)
end

Lang.PLACEHOLDER = "{([%a_][%w_]*)}"

-- template with each {name} replaced by params.name. A value not given stays
-- as {name}, to be seen.
function Lang.fill(template, params)
    if not params or not template:find("{", 1, true) then return template end     -- (no hole: nothing to build)
    return (template:gsub(Lang.PLACEHOLDER, function(name)
        local v = params[name]
        if v == nil then return nil end
        if type(v) == "number" then return Lang.number(v) end
        return tostring(v)
    end))
end

---------------------------------------------------------------------------
-- UTF-8 upper case (Lua's :upper() leaves é, ё and the rest as they are):
-- ASCII, Latin-1, Latin Extended-A and Russian. Other scripts have no case.
-- Upper-case a string after it is filled, never a template.

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
Lang.UTF8 = UTF8

local function codepoint(ch)
    local a, b, c, d = ch:byte(1, 4)
    if a < 128 then return a end
    if a < 224 then return (a - 192) * 64 + (b - 128) end
    if a < 240 then return (a - 224) * 4096 + (b - 128) * 64 + (c - 128) end
    return (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + (d - 128)
end
Lang.codepoint = codepoint

local function encode(cp)
    if cp < 128 then return string.char(cp) end
    if cp < 2048 then return string.char(192 + math.floor(cp / 64), 128 + cp % 64) end
    if cp < 65536 then
        return string.char(224 + math.floor(cp / 4096), 128 + math.floor(cp / 64) % 64, 128 + cp % 64)
    end
    return string.char(240 + math.floor(cp / 262144), 128 + math.floor(cp / 4096) % 64,
        128 + math.floor(cp / 64) % 64, 128 + cp % 64)
end
Lang.char = encode

local function upperPoint(cp)
    if cp >= 0xE0 and cp <= 0xFE and cp ~= 0xF7 then return cp - 32 end
    if cp == 0xFF then return 0x178 end
    if cp == 0x131 then return 0x49 end                                     -- dotless i
    if cp == 0x17F then return 0x53 end                                     -- long s
    if (cp >= 0x100 and cp <= 0x137) or (cp >= 0x14A and cp <= 0x177) then return cp - cp % 2 end
    if (cp >= 0x139 and cp <= 0x148) or (cp >= 0x179 and cp <= 0x17E) then
        return cp % 2 == 0 and cp - 1 or cp
    end
    if cp >= 0x430 and cp <= 0x44F then return cp - 32 end
    if cp >= 0x450 and cp <= 0x45F then return cp - 80 end
    return cp
end

function Lang.upper(s)
    if not s:find("[\128-\255]") then return s:upper() end                       -- (plain ASCII: Lua's own, no closure)
    return (s:gsub(UTF8, function(ch)
        if #ch == 1 then return ch:upper() end
        local cp = codepoint(ch)
        if cp == 0xDF then return "SS" end                                  -- German sharp s
        local up = upperPoint(cp)
        if up == cp then return ch end
        return encode(up)
    end))
end

---------------------------------------------------------------------------
-- The pseudo-language.

Lang.PSEUDO_GROWTH = 0.35             -- how much longer than English
Lang.pseudoAccents = true
-- canDraw(ch): set it (main.lua, from the fonts' hasGlyphs) and a letter is
-- accented only where the fonts can draw the accent. The pixel fonts have no
-- accented letters yet: without this, those letters print as nothing.
Lang.canDraw = nil

local ACCENT = {
    a = "á", c = "ç", e = "é", i = "í", n = "ñ", o = "ö", s = "š", u = "ü", y = "ý", z = "ž",
    A = "Á", C = "Ç", E = "É", I = "Í", N = "Ñ", O = "Ö", S = "Š", U = "Ü", Y = "Ý", Z = "Ž",
}
local VOWEL = { a = true, e = true, i = true, o = true, u = true, A = true, E = true, I = true, O = true, U = true }

local function accented(ch)
    local to = Lang.pseudoAccents and ACCENT[ch]
    if to and (not Lang.canDraw or Lang.canDraw(to)) then return to end
    return ch
end

-- A template in the pseudo-language: placeholders kept, letters accented,
-- vowels doubled and filler words added until about PSEUDO_GROWTH longer, and
-- the whole in [brackets].
function Lang.pseudoize(template)
    if template == "" then return "" end
    local parts, pos = {}, 1
    while pos <= #template do
        local a, b = template:find(Lang.PLACEHOLDER, pos)
        if not a then
            parts[#parts + 1] = { text = template:sub(pos) }
            break
        end
        if a > pos then parts[#parts + 1] = { text = template:sub(pos, a - 1) } end
        parts[#parts + 1] = { hole = template:sub(a, b) }
        pos = b + 1
    end
    local length, vowels, lower = 0, 0, false
    for _, p in ipairs(parts) do
        if p.text then
            for ch in p.text:gmatch(UTF8) do
                if ch ~= "\n" then length = length + 1 end
                if VOWEL[ch] then vowels = vowels + 1 end
                if ch:match("^%l$") then lower = true end
            end
        end
    end
    local extra = math.ceil(length * Lang.PSEUDO_GROWTH)
    local double, seen = math.min(extra, vowels), 0
    local out = { "[" }
    for _, p in ipairs(parts) do
        if p.hole then
            out[#out + 1] = p.hole
        else
            out[#out + 1] = p.text:gsub(UTF8, function(ch)
                local to = accented(ch)
                if VOWEL[ch] then
                    seen = seen + 1                          -- (the doubled vowels spread evenly)
                    if math.floor(seen * double / vowels) > math.floor((seen - 1) * double / vowels) then
                        return to .. to
                    end
                end
                return to
            end)
        end
    end
    local rest, filler = extra - double, lower and "o" or "O"
    while rest > 0 do
        if rest == 1 then
            out[#out + 1] = filler
            rest = 0
        else
            local n = math.min(rest - 1, 5)
            out[#out + 1] = " " .. filler:rep(n)
            rest = rest - n - 1
        end
    end
    out[#out + 1] = "]"
    return table.concat(out)
end

---------------------------------------------------------------------------
-- The tables and the current language.

local tables = {}

Lang.current = Lang.FALLBACK
Lang.missing = {}                     -- keys English lacks, as they are asked for
Lang.untranslated = {}                -- keys shown in English in the current language

-- Language code's file (lang/<code>.lua), loaded once, or nil and why.
function Lang.data(code)
    if tables[code] then return tables[code] end
    local ok, data = pcall(require, Lang.DIR .. "." .. code)
    if not ok then return nil, tostring(data) end
    if type(data) ~= "table" or type(data.strings) ~= "table" then
        return nil, Lang.DIR .. "/" .. code .. ".lua returns no strings table"
    end
    tables[code] = data
    return data
end

-- Gives code a table of its own (tests and tools).
function Lang.register(code, data) tables[code] = data end

-- Back to English with nothing loaded or noted (tests and tools).
function Lang.reset()
    for code in pairs(tables) do package.loaded[Lang.DIR .. "." .. code] = nil end
    tables, Lang.current, Lang.missing, Lang.untranslated = {}, Lang.FALLBACK, {}, {}
    Lang.pseudoAccents, Lang.canDraw = true, nil
end

-- Makes code the language of Lang.t: a Lang.ORDER code with a file, or "qps".
-- Returns true, or false and why (the language then stays as it was).
function Lang.setLanguage(code)
    if code ~= Lang.PSEUDO then
        if not Lang.INFO[code] then return false, "unknown language " .. tostring(code) end
        local data, why = Lang.data(code)
        if not data then return false, why end
    end
    Lang.current, Lang.untranslated = code, {}
    return true
end

-- The languages that have a file, in menu order.
function Lang.available()
    local out = {}
    for _, code in ipairs(Lang.ORDER) do
        if Lang.data(code) then out[#out + 1] = code end
    end
    return out
end

-- The language code Steam's API name stands for (Lang.INFO's steam), or nil.
function Lang.fromSteam(apiName)
    for _, code in ipairs(Lang.ORDER) do
        for _, name in ipairs(Lang.INFO[code].steam or {}) do
            if name == apiName then return code end
        end
    end
    return nil
end

-- Whether English has key.
function Lang.has(key)
    local en = Lang.data(Lang.FALLBACK)
    return en ~= nil and en.strings[key] ~= nil
end

-- The template of entry (a string, or plural forms by category) for params in
-- language code, or nil.
local function choose(entry, code, params)
    if type(entry) ~= "table" then return entry end
    local s = entry[Lang.plural(code, params and params.count)]
    if s == nil or s == "" then s = entry.other end
    return s
end

local function template(code, key, params)
    local data = Lang.data(code)
    local entry = data and data.strings[key]
    if entry == nil then return nil end
    local s = choose(entry, code, params)
    if s == "" and code ~= Lang.FALLBACK then return nil end      -- (not yet translated)
    return s
end

-- The text of key in the current language, its {placeholders} filled from
-- params; params.count picks a plural form.
function Lang.t(key, params)
    local code, s = Lang.current, nil
    if code ~= Lang.FALLBACK and code ~= Lang.PSEUDO then
        s = template(code, key, params)
        if not s then Lang.untranslated[key] = true end
    end
    if not s then s = template(Lang.FALLBACK, key, params) end
    if not s then
        Lang.missing[key] = true
        return key
    end
    if code == Lang.PSEUDO then s = Lang.pseudoize(s) end
    return Lang.fill(s, params)
end

-- The English text of key, whatever the language: for the rules that read
-- a card's words (cardfx.lua CardFx.canCause, pool.lua's first-pick
-- guarantee), which must not change with the language.
function Lang.english(key, params)
    local s = template(Lang.FALLBACK, key, params)
    if not s then
        Lang.missing[key] = true
        return key
    end
    return Lang.fill(s, params)
end

-- names, each already in the current language, as one list: "A", "A AND B",
-- "A, B AND C" ("list.comma" and "list.and"). nil for none.
function Lang.list(names)
    local n = #names
    if n == 0 then return nil end
    local head = names[1]
    for i = 2, n - 1 do head = Lang.t("list.comma", { head = head, tail = names[i] }) end
    if n == 1 then return head end
    return Lang.t("list.and", { head = head, last = names[n] })
end

return Lang
