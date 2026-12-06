-- The checker: English's own form, then each language against it: missing and
-- extra keys, plural categories, placeholders, stale translations, characters
-- the fonts cannot draw, and length against the budgets in en.meta. The
-- pseudo-language "qps" is checked too, as a rehearsal (its findings are
-- warnings). Pure Lua; the fonts are handed in (tools/loc/fonts.lua).

local Lang = require("lang")
local Wrap = require("cjkwrap")
local Common = require("tools.loc.common")

local Check = {}

-- What measures a placeholder where en.meta gives no sample.
Check.SAMPLES = { count = "100", n = "100", rank = "4", tier = "III" }
Check.SAMPLE = "MMMMMM"

-- Combining marks that sit on the letter before (an approximation, by the
-- marks of the scripts shipped), and joiners: no width of their own.
local ZERO = {
    { 0x0300, 0x036F }, { 0x064B, 0x065F }, { 0x0670, 0x0670 }, { 0x06D6, 0x06ED },
    { 0x0900, 0x0902 }, { 0x093A, 0x093A }, { 0x093C, 0x093C }, { 0x0941, 0x0948 }, { 0x094D, 0x094D },
    { 0x0951, 0x0957 }, { 0x0962, 0x0963 }, { 0x0981, 0x0981 }, { 0x09BC, 0x09BC }, { 0x09C1, 0x09C4 },
    { 0x09CD, 0x09CD }, { 0x09E2, 0x09E3 }, { 0x0C00, 0x0C00 }, { 0x0C04, 0x0C04 }, { 0x0C3E, 0x0C40 },
    { 0x0C46, 0x0C48 }, { 0x0C4A, 0x0C4D }, { 0x0C55, 0x0C56 }, { 0x0C62, 0x0C63 },
    { 0x200B, 0x200F }, { 0x202A, 0x202E }, { 0x2060, 0x2069 },
}

-- s's length in character cells: a Chinese, Japanese or Korean character is
-- two, a combining mark none.
function Check.cells(s)
    local n = 0
    for ch in s:gmatch(Lang.UTF8) do
        local cp, zero = Lang.codepoint(ch), false
        for _, r in ipairs(ZERO) do
            if cp >= r[1] and cp <= r[2] then zero = true; break end
        end
        if ch ~= "\n" and not zero then
            local wide = Wrap.isCJK(ch) and not (cp >= 0xFF61 and cp <= 0xFFDC)
            wide = wide or (cp >= 0xAC00 and cp <= 0xD7A3) or (cp >= 0x1100 and cp <= 0x115F)
            n = n + (wide and 2 or 1)
        end
    end
    return n
end

-- How many lines text takes in a box width px wide, broken at spaces (a word
-- wider than the box, between its characters), or by the CJK rules.
function Check.lines(measure, text, width, cjk)
    if cjk then return #select(2, Wrap.getWrap(measure, text, width)) end
    local count = 0
    for hard in (text .. "\n"):gmatch("([^\n]*)\n") do
        count = count + 1
        local line = ""
        for word in hard:gmatch("%S+") do
            local try = line == "" and word or (line .. " " .. word)
            if measure(try) <= width then
                line = try
            else
                if line ~= "" then count = count + 1 end
                line = ""
                for ch in word:gmatch(Lang.UTF8) do
                    if line ~= "" and measure(line .. ch) > width then
                        count, line = count + 1, ""
                    end
                    line = line .. ch
                end
            end
        end
    end
    return count
end

-- Whether category takes one whole number alone in code: only then may a form
-- leave {count} out ("one level"; Russian's "one" is 1, 21, 31 ...).
function Check.oneNumber(code, category)
    local n = 0
    for k = 0, 200 do
        if Lang.plural(code, k) == category then n = n + 1 end
    end
    if Lang.plural(code, 1000000) == category then n = n + 1 end
    return n == 1
end

local function sample(template, m)
    return Lang.fill(template, setmetatable({}, { __index = function(_, name)
        return (m.sample and m.sample[name]) or Check.SAMPLES[name] or Check.SAMPLE
    end }))
end

-- A report: issues { level, kind, key, text }.
local function report()
    local R = { issues = {}, errors = 0, warnings = 0, glyphs = {}, notes = {} }
    function R:add(level, kind, key, text)
        self.issues[#self.issues + 1] = { level = level, kind = kind, key = key, text = text }
        if level == "error" then self.errors = self.errors + 1 else self.warnings = self.warnings + 1 end
    end
    return R
end

-- Fonts and length for one string (a plural form is named by its key).
local function checkText(R, level, name, s, m, fonts, code)
    local bare = s:gsub(Lang.PLACEHOLDER, "")
    local covered = {}
    if fonts then
        for _, f in ipairs(fonts.drawnIn(m)) do
            local face, upper = f[1], f[2]
            local drawn = upper and Lang.upper(bare) or bare
            local gone, seen = {}, {}
            for ch in drawn:gmatch(Lang.UTF8) do
                if ch ~= "\n" and not seen[ch] and not fonts.has(face, ch) then
                    seen[ch] = true
                    gone[#gone + 1] = ch
                    R.glyphs[face] = R.glyphs[face] or {}
                    R.glyphs[face][ch] = true
                end
            end
            covered[face] = #gone == 0
            if #gone > 0 then
                R:add(level, "glyph", name, face .. " cannot draw: " .. table.concat(gone, " "))
            end
        end
    end
    local filled = sample(s, m)
    if m.max then
        local n = Check.cells(filled)
        if n > m.max then R:add(level, "length", name, string.format("%d characters, %d allowed", n, m.max)) end
    end
    if m.width and fonts and fonts.width then
        local face, upper = fonts.boxFace(m)
        if upper then filled = Lang.upper(filled) end
        local fits = covered[face] ~= false
        for ch in filled:gmatch(Lang.UTF8) do
            if ch ~= "\n" and not fonts.has(face, ch) then fits = false; break end
        end
        if not fits then
            R.unmeasured = (R.unmeasured or 0) + 1
        else
            local info = Lang.INFO[code]
            local lines = Check.lines(function(t) return fonts.width(face, t) end, filled, m.width,
                info and info.wrap == "cjk")
            local allowed = m.lines or 1
            if lines > allowed then
                R:add(level, "box", name, string.format("%d lines in a %d px box of %d (%s)", lines, m.width,
                    allowed, face))
            end
        end
    end
end

-- English against itself.
function Check.english(en, fonts)
    local R = report()
    R.total = #Common.keys(en.strings)
    for _, key in ipairs(Common.keys(en.strings)) do
        local entry, m = en.strings[key], Common.meta(en, key)
        local bad = key:sub(1, 1) == "." or key:sub(-1) == "." or key:find("..", 1, true) or key:find("[^a-z0-9_%.]")
        if bad then R:add("error", "key", key, "keys are lower-case words, digits and _ joined by .") end
        if type(entry) == "string" then
            checkText(R, "error", key, entry, m, fonts, "en")
        elseif type(entry) ~= "table" or type(entry.one) ~= "string" or type(entry.other) ~= "string" then
            R:add("error", "shape", key, "a string, or plural forms with one and other")
        else
            local all = Common.placeholders(entry.other)
            for category, s in pairs(entry) do
                local mine = Common.placeholders(s)
                for p in pairs(mine) do
                    if not all[p] then R:add("error", "placeholder", key .. "#" .. category, "{" .. p .. "} is not in other") end
                end
                for p in pairs(all) do
                    if not mine[p] and not (p == "count" and category == "one") then
                        R:add("error", "placeholder", key .. "#" .. category, "{" .. p .. "} is missing")
                    end
                end
                checkText(R, "error", key .. "#" .. category, s, m, fonts, "en")
            end
        end
    end
    for _, pattern in ipairs(Common.keys(en.meta or {})) do
        local used = false
        local lua = "^" .. pattern:gsub("%.", "%%."):gsub("%*", "[^.]+") .. "$"
        for key in pairs(en.strings) do
            if key:find(lua) then used = true; break end
        end
        if not used then R:add("warning", "meta", pattern, "matches no key") end
    end
    return R
end

-- Language code's table data against English. opts.partial: missing strings
-- are warnings.
function Check.language(en, code, data, fonts, opts)
    opts = opts or {}
    local pseudo = code == Lang.PSEUDO
    local level = pseudo and "warning" or "error"
    local R = report()
    R.total, R.done = #Common.keys(en.strings), 0
    for _, key in ipairs(Common.keys(en.strings)) do
        local entry, have, m = en.strings[key], data.strings[key], Common.meta(en, key)
        local plural = type(entry) == "table"
        if have == nil or have == "" and entry ~= "" then
            R:add(opts.partial and "warning" or level, "missing", key, "not translated")
        elseif plural ~= (type(have) == "table") and not (plural and #Lang.CATEGORIES[code] == 1) then
            R:add(level, "shape", key, plural and "needs plural forms" or "is not a plural string")
        else
            R.done = R.done + 1
            local was = data.source and data.source[key]
            if was and was ~= Common.hash(entry) then
                R:add("warning", "stale", key, "the English changed since it was translated")
            end
            local forms = {}
            if type(have) ~= "table" then
                forms[1] = { key, "other", have }
            else
                local need = {}
                for _, c in ipairs(Lang.CATEGORIES[code] or Lang.CATEGORIES.en) do
                    need[c] = true
                    if not have[c] or have[c] == "" then
                        R:add(level, "plural", key, "no '" .. c .. "' form")
                    end
                end
                for _, c in ipairs(Common.keys(have)) do
                    if not need[c] and not pseudo then
                        R:add("warning", "plural", key, "'" .. c .. "' is not a form of this language")
                    end
                    if have[c] ~= "" then forms[#forms + 1] = { key .. "#" .. c, c, have[c] } end
                end
            end
            local base = Common.placeholders(Common.englishForm(entry, "other"))
            for _, f in ipairs(forms) do
                local name, category, s = f[1], f[2], f[3]
                local mine = Common.placeholders(s)
                for _, p in ipairs(Common.keys(mine)) do
                    if not base[p] then R:add(level, "placeholder", name, "{" .. p .. "} is not in the English") end
                end
                for _, p in ipairs(Common.keys(base)) do
                    local spared = p == "count" and plural and type(have) == "table"
                        and Check.oneNumber(pseudo and "en" or code, category)
                    if not mine[p] and not spared then R:add(level, "placeholder", name, "{" .. p .. "} is missing") end
                end
                local english = Common.englishForm(entry, category)
                if s:match('^".*"$') and not english:match('^".*"$') then
                    R:add("warning", "quotes", name, "wrapped in quotes, the English is not (a spreadsheet's doing?)")
                end
                checkText(R, level, name, s, m, fonts, code)       -- (without fonts: max only)
            end
        end
    end
    for _, key in ipairs(Common.keys(data.strings)) do
        if en.strings[key] == nil then R:add(level, "extra", key, "English has no such key") end
    end
    return R
end

-- English in the pseudo-language, as a table to check. plain: without its
-- accents.
function Check.pseudoTable(en, plain)
    local was = Lang.pseudoAccents
    Lang.pseudoAccents = not plain
    local out = { lang = Lang.PSEUDO, strings = {} }
    for key, entry in pairs(en.strings) do
        if type(entry) == "table" then
            local forms = {}
            for c, s in pairs(entry) do forms[c] = Lang.pseudoize(s) end
            out.strings[key] = forms
        else
            out.strings[key] = Lang.pseudoize(entry)
        end
    end
    Lang.pseudoAccents = was
    return out
end

-- English strings that no .lua file of the game spells out (while the data
-- files keep their own copies: a copy that has drifted). Templated and plural
-- strings are not compared.
function Check.drift(root, en)
    local Lexer = require("tools.loc.lexer")
    local spelt = {}
    for _, name in ipairs(Common.luaFiles(root)) do
        if name ~= "lang.lua" then
            for _, tk in ipairs(Lexer.tokens(assert(Common.read(root .. "/" .. name)))) do
                if tk.kind == "str" then spelt[tk.value] = true end
            end
        end
    end
    local out, compared = {}, 0
    for _, key in ipairs(Common.keys(en.strings)) do
        local s = en.strings[key]
        if type(s) == "string" and not s:find(Lang.PLACEHOLDER) then
            compared = compared + 1
            if not spelt[s] then out[#out + 1] = key end
        end
    end
    return out, compared
end

local SHOWN = 8

local function show(title, R, all)
    io.write(string.format("\n== %s: %d errors, %d warnings%s\n", title, R.errors, R.warnings,
        R.done and string.format(", %d of %d strings translated", R.done, R.total)
        or string.format(", %d strings", R.total)))
    local kinds, order = {}, {}
    for _, i in ipairs(R.issues) do
        local k = i.level .. " " .. i.kind
        if not kinds[k] then
            kinds[k] = {}
            order[#order + 1] = k
        end
        table.insert(kinds[k], i)
    end
    table.sort(order)
    for _, k in ipairs(order) do
        local list = kinds[k]
        io.write(string.format("  %s: %d\n", k, #list))
        for n, i in ipairs(list) do
            if n > SHOWN and not all then
                io.write(string.format("    ... %d more (--all lists them)\n", #list - SHOWN))
                break
            end
            io.write("    " .. i.key .. ": " .. i.text .. "\n")
        end
    end
    for _, face in ipairs(Common.keys(R.glyphs)) do
        local chars = Common.keys(R.glyphs[face])
        io.write(string.format("  %s lacks %d characters: %s\n", face, #chars, table.concat(chars, " ")))
    end
    if R.unmeasured then
        io.write(string.format("  %d boxes not measured (their fonts lack characters)\n", R.unmeasured))
    end
end

function Check.run(root, words, opts)
    local Fonts = require("tools.loc.fonts")
    local coverage = Fonts.coverage(root, opts.fonts)
    local en = assert(Common.loadLang(root, "en"), "lang/en.lua is missing")
    local codes = words
    if #codes == 0 then
        codes = { "en" }
        for _, c in ipairs(Lang.ORDER) do
            if c ~= "en" and Common.read(root .. "/" .. Lang.DIR .. "/" .. c .. ".lua") then codes[#codes + 1] = c end
        end
        codes[#codes + 1] = Lang.PSEUDO
    end
    local pixel = coverage:language("en")
    io.write("Fonts read:\n")
    for _, role in ipairs({ "caps", "small", "large" }) do
        local f = pixel.faces[Fonts.PIXEL[role]]
        io.write(string.format("  %s (%s): %d characters, from assets/sprites/manifest.lua\n", f.file, role, f.count))
    end
    local errors = 0
    for _, code in ipairs(codes) do
        local R, title
        if code == "en" then
            R, title = Check.english(en, pixel), "en (English)"
        elseif code == Lang.PSEUDO then
            show("qps (pseudo-language, a rehearsal)",
                Check.language(en, code, Check.pseudoTable(en), pixel, opts), opts.all)
            -- (Again without accents: the pixel fonts have none yet, so only
            -- these boxes can all be measured.)
            R, title = Check.language(en, code, Check.pseudoTable(en, true), pixel, opts),
                "qps without accents (length only, to rehearse the boxes)"
        else
            assert(Lang.INFO[code], "unknown language " .. code)
            local data = Common.loadLang(root, code) or { lang = code, strings = {} }
            local fonts, why = coverage:language(code)
            R, title = Check.language(en, code, data, fonts, opts), code .. " (" .. Lang.INFO[code].name .. ")"
            if not fonts then R:add("warning", "font", code, "glyphs and boxes not checked: " .. why) end
        end
        show(title, R, opts.all)
        errors = errors + R.errors
    end
    if opts.drift then
        local list, compared = Check.drift(root, en)
        io.write(string.format("\n== drift: %d of %d plain English strings are spelt nowhere in the game's files\n",
            #list, compared))
        for _, key in ipairs(list) do io.write("    " .. key .. "\n") end
    end
    io.write(string.format("\n%d errors\n", errors))
    return errors == 0 and 0 or 1
end

return Check
