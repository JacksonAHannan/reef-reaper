-- Export and import between lang/<code>.lua and the TSV a translator edits:
-- key, english, translation, context, max. A plural string takes one row a
-- category of the language ("shop.levels_to_spend#few"). Cells write a tab,
-- newline or backslash as \t, \n, \\, and a leading = + - @ as \= \+ \- \@
-- (a spreadsheet would read a formula). Pure Lua.

local Lang = require("lang")
local Common = require("tools.loc.common")

local Tsv = {}

Tsv.COLUMNS = { "key", "english", "translation", "context", "max" }
local BOM = "\239\187\191"

function Tsv.escape(s)
    s = s:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\t", "\\t"):gsub("\r", "\\r")
    return (s:gsub("^([=%+%-@])", "\\%1"))
end

local BACK = { n = "\n", t = "\t", r = "\r", ["\\"] = "\\", ["="] = "=", ["+"] = "+", ["-"] = "-", ["@"] = "@" }
function Tsv.unescape(s)
    return (s:gsub("\\(.)", BACK))
end

-- Some counts of language code that take plural form category, for the
-- translator.
function Tsv.countsFor(code, category)
    local out = {}
    local function try(n)
        if #out < 5 and Lang.plural(code, n) == category then out[#out + 1] = tostring(n) end
    end
    for n = 0, 200 do try(n) end
    try(1000000)
    if #out == 0 then
        try("0.5"); try("1.5")
    end
    return table.concat(out, ", ")
end

local function context(en, key, code, category)
    local m, entry, out = Common.meta(en, key), en.strings[key], {}
    if m.note then out[#out + 1] = m.note end
    if category then
        out[#out + 1] = "Plural form '" .. category .. "', for counts such as " .. Tsv.countsFor(code, category) .. "."
    end
    local holes = Common.keys(Common.placeholders(Common.englishForm(entry, category or "other")))
    if #holes > 0 then
        out[#out + 1] = "Keep {" .. table.concat(holes, "}, {") .. "} as written."
    end
    if m.upper or m.font == "caps" or m.font == "large" then out[#out + 1] = "Drawn in capitals." end
    if m.width then
        out[#out + 1] = string.format("Box: %d px, %d line%s.", m.width, m.lines or 1, (m.lines or 1) > 1 and "s" or "")
    end
    return table.concat(out, " "), m.max
end

-- The rows for language code: English, and what data (lang/<code>.lua, or
-- nil) has of it. A translation whose English has changed since is moved to
-- the context, so it is only kept by being written again (the file keeps it
-- until then).
function Tsv.rows(en, data, code)
    local rows = {}
    for _, key in ipairs(Common.keys(en.strings)) do
        local entry = en.strings[key]
        local have = data and data.strings[key]
        local was = data and data.source and data.source[key]
        local stale = have ~= nil and was ~= nil and was ~= Common.hash(entry)
        local categories = type(entry) == "table" and Lang.CATEGORIES[code] or { false }
        for _, category in ipairs(categories) do
            category = category or nil
            local old
            if type(have) == "table" then old = category and have[category]
            elseif category == nil or category == "other" then old = have end
            local note, max = context(en, key, code, category)
            if stale and old then
                note = "ENGLISH CHANGED since this was translated. Old translation: " .. old .. " | " .. note
                old = nil
            end
            rows[#rows + 1] = { key = category and (key .. "#" .. category) or key,
                english = Common.englishForm(entry, category), translation = old or "",
                context = note, max = max and tostring(max) or "" }
        end
    end
    return rows
end

-- Rows as the text of a TSV file (UTF-8 with a byte-order mark, which some
-- spreadsheets need).
function Tsv.encode(rows)
    local out = { table.concat(Tsv.COLUMNS, "\t") }
    for _, r in ipairs(rows) do
        local cells = {}
        for i, c in ipairs(Tsv.COLUMNS) do cells[i] = Tsv.escape(r[c] or "") end
        out[#out + 1] = table.concat(cells, "\t")
    end
    return BOM .. table.concat(out, "\n") .. "\n"
end

local function split(line)
    local out = {}
    for cell in (line .. "\t"):gmatch("([^\t]*)\t") do out[#out + 1] = cell end
    return out
end

-- A TSV file's text as rows (by its header's column names; others ignored).
function Tsv.decode(text)
    if text:sub(1, 3) == BOM then text = text:sub(4) end
    local rows, header = {}, nil
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r$", "")
        if not header then
            header = {}
            for i, name in ipairs(split(line)) do header[name] = i end
            for _, need in ipairs({ "key", "english", "translation" }) do
                assert(header[need], "the first line must name the columns: no \"" .. need .. "\"")
            end
        elseif line ~= "" then
            local cells, row = split(line), {}
            for _, c in ipairs(Tsv.COLUMNS) do
                row[c] = header[c] and Tsv.unescape(cells[header[c]] or "") or ""
            end
            if row.key ~= "" then rows[#rows + 1] = row end
        end
    end
    assert(header, "an empty file")
    return rows
end

-- The new lang/<code>.lua table from a TSV's rows over the old one (or nil):
-- written translations replace, empty cells keep what was there. Returns the
-- table, notes on rows and strings left out, and the count taken.
function Tsv.merge(en, old, code, rows)
    assert(Lang.INFO[code] and code ~= "en", "not a translation language: " .. tostring(code))
    local notes, taken, seen, new, fresh = {}, 0, {}, {}, {}
    for _, r in ipairs(rows) do
        assert(not seen[r.key], "the key " .. r.key .. " is in two rows")
        seen[r.key] = true
        local key, category = r.key:match("^([^#]+)#(%a+)$")
        key = key or r.key
        local entry = en.strings[key]
        if r.translation ~= "" then
            if entry == nil then
                notes[#notes + 1] = r.key .. ": English has no such key; left out"
            elseif (type(entry) == "table") ~= (category ~= nil) then
                notes[#notes + 1] = r.key .. ": a plural string takes key#category, others a plain key; left out"
            else
                local same = r.english == Common.englishForm(entry, category)
                if not same then notes[#notes + 1] = r.key .. ": made from older English; kept, marked stale" end
                if category then
                    new[key] = new[key] or {}
                    new[key][category] = r.translation
                else
                    new[key] = r.translation
                end
                if fresh[key] == nil then fresh[key] = true end
                fresh[key] = fresh[key] and same
                taken = taken + 1
            end
        end
    end
    local out = { lang = code, strings = {}, source = {} }
    for key, v in pairs(old and old.strings or {}) do
        if en.strings[key] == nil then
            notes[#notes + 1] = key .. ": no longer in English; dropped"
        else
            out.strings[key], out.source[key] = v, old.source and old.source[key]
        end
    end
    for key, v in pairs(new) do
        local current, ok = Common.hash(en.strings[key]), fresh[key]
        if type(v) == "table" then
            local before = out.strings[key]
            if type(before) == "table" then
                local kept = false
                for category, s in pairs(before) do
                    if v[category] == nil then v[category], kept = s, true end
                end
                if kept and out.source[key] and out.source[key] ~= current then ok = false end
            end
        end
        out.strings[key] = v
        out.source[key] = ok and current or "stale"
    end
    table.sort(notes)
    return out, notes, taken
end

local function quote(s)
    return '"' .. s:gsub('[%c\\"]', function(c)
        if c == "\\" or c == '"' then return "\\" .. c end
        if c == "\n" then return "\\n" end
        if c == "\t" then return "\\t" end
        return string.format("\\%03d", c:byte())
    end) .. '"'
end

-- The text of lang/<code>.lua for data, keys sorted.
function Tsv.serialize(data)
    local info = Lang.INFO[data.lang]
    local out = { "-- Reef Reaper -- " .. (info and info.name or data.lang) .. ". Written by tools/loc import:",
        "-- edit the TSV, not this file.", "", "return {", "    lang = " .. quote(data.lang) .. ",", "",
        "    strings = {" }
    for _, key in ipairs(Common.keys(data.strings)) do
        local v = data.strings[key]
        if type(v) == "table" then
            local forms = {}
            for _, c in ipairs(Lang.CATEGORY_ORDER) do
                if v[c] then forms[#forms + 1] = c .. " = " .. quote(v[c]) end
            end
            v = "{ " .. table.concat(forms, ", ") .. " }"
        else
            v = quote(v)
        end
        out[#out + 1] = "        [" .. quote(key) .. "] = " .. v .. ","
    end
    out[#out + 1] = "    },"
    out[#out + 1] = ""
    out[#out + 1] = "    -- The English each was made from, hashed: a changed one is reported stale."
    out[#out + 1] = "    source = {"
    for _, key in ipairs(Common.keys(data.source or {})) do
        out[#out + 1] = "        [" .. quote(key) .. "] = " .. quote(data.source[key]) .. ","
    end
    out[#out + 1] = "    },"
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end

function Tsv.runExport(root, words)
    local code, dir = words[1], words[2]
    assert(code and dir, "export needs a language (or all) and a folder")
    local codes = {}
    if code == "all" then
        for _, c in ipairs(Lang.ORDER) do
            if c ~= "en" then codes[#codes + 1] = c end
        end
    else
        assert(Lang.INFO[code] and code ~= "en", "not a translation language: " .. code)
        codes[1] = code
    end
    local en = assert(Common.loadLang(root, "en"), "lang/en.lua is missing")
    if package.config:sub(1, 1) == "\\" then
        local d = dir:gsub("/", "\\")
        os.execute('if not exist "' .. d .. '" mkdir "' .. d .. '"')
    else
        os.execute('mkdir -p "' .. dir .. '"')
    end
    for _, c in ipairs(codes) do
        local rows = Tsv.rows(en, Common.loadLang(root, c), c)
        local done = 0
        for _, r in ipairs(rows) do
            if r.translation ~= "" then done = done + 1 end
        end
        Common.write(dir .. "/" .. c .. ".tsv", Tsv.encode(rows))
        io.write(string.format("%s/%s.tsv: %d rows, %d with a translation\n", dir, c, #rows, done))
    end
    return 0
end

function Tsv.runImport(root, words, opts)
    local code, file = words[1], words[2]
    assert(code and file, "import needs a language and a TSV file")
    local en = assert(Common.loadLang(root, "en"), "lang/en.lua is missing")
    local text = assert(Common.read(file), "cannot read " .. file)
    local data, notes, taken = Tsv.merge(en, Common.loadLang(root, code), code, Tsv.decode(text))
    local out = opts.out or (root .. "/" .. Lang.DIR .. "/" .. code .. ".lua")
    Common.write(out, Tsv.serialize(data))
    for _, n in ipairs(notes) do io.write("note: " .. n .. "\n") end
    io.write(string.format("%s: %d rows taken, %d strings, %d notes\n", out, taken, #Common.keys(data.strings), #notes))
    return 0
end

return Tsv
