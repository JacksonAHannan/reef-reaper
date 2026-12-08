-- The string extractor: which literals in the game's Lua look like text a
-- player reads. It measures what the main.lua split has left to move into
-- lang/en.lua. A heuristic (after research/localisation-feasibility.md's
-- count): it can keep an internal label, and miss single lower-case words and
-- text drawn in art. Pure Lua.

local Common = require("tools.loc.common")
local Lexer = require("tools.loc.lexer")

local Extract = {}

-- Root files with no player text: tools for the developer (dev.lua, and
-- ui_dev.lua, its overlay, drawn only with the dev tools on), the
-- configuration, the pace log (its columns stay English) and the
-- localisation modules.
Extract.SKIP = { ["dev.lua"] = true, ["ui_dev.lua"] = true, ["conf.lua"] = true, ["version.lua"] = true,
    ["build.lua"] = true, ["pacelog.lua"] = true, ["lang.lua"] = true, ["cjkwrap.lua"] = true }

local CODE = { "vec[234]%f[%W]", "%f[%w]uniform%f[%W]", "%f[%w]extern%f[%W]", "gl_", "texture2D", "Texel%(",
    "love_ScreenSize", "typedef ", "uint32_t" }                -- (shaders, C declarations)
local FILE = { "png", "ogg", "wav", "txt", "csv", "lua", "mid", "sav", "bak", "ttf", "glsl", "log", "dll" }
-- Calls whose string argument is never shown.
local QUIET = { error = true, assert = true, print = true, require = true, load = true }

local function words(s)
    local n = 0
    for w in s:gmatch("%S+") do
        if w:match("[%a\128-\255]") then n = n + 1 end
    end
    return n
end
Extract.words = words

-- Whether literal s looks like player text.
function Extract.playerText(s)
    local t = s:match("^%s*(.-)%s*$")
    if not t:match("%a%a") then return false end
    for _, p in ipairs(CODE) do
        if t:find(p) then return false end
    end
    for _, ext in ipairs(FILE) do
        if t:find("%." .. ext .. "%f[%W]") then return false end
    end
    if t:match("^%%[%-%+ 0-9%.]*[sdfi]$") then return false end
    if t:match("^#%x+$") then return false end                                 -- a colour
    if t:find("^%^") or t:find("%s*", 1, true) or t:find("%[", 1, true) then return false end    -- a pattern
    if t:find("%s") then
        if t:match("^[a-z0-9_ ]+$") and t:find("_") then return false end
        return true
    end
    if t:match("^[a-z0-9_%.:/\\%-@#%%%*%+]*$") then return false end           -- an id, a key, a path
    if t:match("^[A-Z][A-Z'%-]+[%.:!%?]?$") then return true end
    if t:match("^[A-Z][a-z']+[%.:!%?]?$") then return true end
    return false
end

-- waves.lua draws its formations in rows of family letters ("VVAAVV"): no
-- vowel beyond A, and not a word it shows.
local function formationRow(file, s)
    return file == "waves.lua" and s:match("^[A-Z]+$") ~= nil and s ~= "MINEFIELD"
end

-- The player strings of file's source: { file, line, text, joined }, and the
-- file's :upper() calls.
function Extract.scan(src, file)
    local toks = Lexer.tokens(src)
    local found, uppers = {}, 0
    local function sym(i) local t = toks[i]; return t and t.kind == "sym" and t.value or nil end
    for i, tk in ipairs(toks) do
        if tk.kind == "name" and tk.value == "upper" and (sym(i - 1) == ":" or sym(i - 1) == ".")
            and sym(i + 1) == "(" then
            uppers = uppers + 1
        end
        if tk.kind == "str" and Extract.playerText(tk.value) and not formationRow(file, tk.value) then
            local before, after = sym(i - 1), sym(i + 1)
            local called = before == "(" and toks[i - 2] and QUIET[toks[i - 2].value]
            -- (Compared or used as an index: an id, such as "VENOM".)
            local id = before == "==" or before == "~=" or after == "==" or after == "~="
                or (before == "[" and after == "]")
            if not called and not id then
                found[#found + 1] = { file = file, line = tk.line, text = tk.value,
                    joined = before == ".." or after == ".." }
            end
        end
    end
    return found, uppers
end

-- The whole report for the game's root files.
function Extract.collect(root)
    local files, all = {}, {}
    for _, name in ipairs(Common.luaFiles(root)) do
        if not Extract.SKIP[name] then
            local rows, uppers = Extract.scan(assert(Common.read(root .. "/" .. name)), name)
            files[#files + 1] = { name = name, rows = rows, uppers = uppers }
            for _, r in ipairs(rows) do all[#all + 1] = r end
        end
    end
    return files, all
end

local function cell(s) return (s:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\t", "\\t"):gsub("\r", "\\r")) end

function Extract.run(root, opts)
    local files, all = Extract.collect(root)
    local en = Common.loadLang(root, "en")
    local known = {}
    for _, entry in pairs(en and en.strings or {}) do
        if type(entry) == "table" then
            for _, s in pairs(entry) do known[s] = true end
        else
            known[entry] = true
        end
    end
    local function tally(rows)
        local t = { n = #rows, unique = 0, words = 0, chars = 0, joined = 0, tabled = 0 }
        local seen = {}
        for _, r in ipairs(rows) do
            if r.joined then t.joined = t.joined + 1 end
            if not seen[r.text] then
                seen[r.text] = true
                t.unique = t.unique + 1
                t.words = t.words + words(r.text)
                t.chars = t.chars + #r.text
                if known[r.text] then t.tabled = t.tabled + 1 end
            end
        end
        return t
    end
    local list = {}
    for _, f in ipairs(files) do
        f.t = tally(f.rows)
        if f.t.n > 0 or f.uppers > 0 then list[#list + 1] = f end
    end
    table.sort(list, function(a, b)
        if a.t.words ~= b.t.words then return a.t.words > b.t.words end
        return a.name < b.name
    end)
    io.write("Player-facing string literals in the root .lua files (a heuristic count)\n\n")
    io.write("| file | literals | unique | words | characters | joined with .. | also in lang/en.lua | upper() calls |\n")
    io.write("|---|---:|---:|---:|---:|---:|---:|---:|\n")
    local uppers = 0
    local function row(name, t, up)
        io.write(string.format("| %s | %d | %d | %d | %d | %d | %d | %d |\n",
            name, t.n, t.unique, t.words, t.chars, t.joined, t.tabled, up))
    end
    for _, f in ipairs(list) do
        row(f.name, f.t, f.uppers)
        uppers = uppers + f.uppers
    end
    row("TOTAL (unique across files)", tally(all), uppers)
    local skipped = Common.keys(Extract.SKIP)
    io.write("\nSkipped: " .. table.concat(skipped, ", ") .. "; lab, bot, tests, tools and art are not scanned.\n")
    if opts.list then
        local out = { "file\tline\tjoined\tin_en\ttext" }
        for _, r in ipairs(all) do
            out[#out + 1] = table.concat({ r.file, r.line, r.joined and "yes" or "",
                known[r.text] and "yes" or "", cell(r.text) }, "\t")
        end
        Common.write(opts.list, table.concat(out, "\n") .. "\n")
        io.write(#all .. " literals listed in " .. opts.list .. "\n")
    end
    return 0
end

return Extract
