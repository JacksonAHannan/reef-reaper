-- What the localisation tools share: files, language tables, the English
-- meta and placeholders. Pure Lua.

local Lang = require("lang")

local Common = {}

function Common.read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

function Common.write(path, text)
    local f = assert(io.open(path, "wb"), "cannot write " .. path)
    f:write(text)
    f:close()
end

-- The names of the .lua files directly in dir, sorted.
function Common.luaFiles(dir)
    local list = {}
    local function from(cmd)
        local p = io.popen(cmd)
        if not p then return end
        for line in p:lines() do
            local name = line:gsub("%s+$", ""):match("([^/\\]+%.lua)$")
            if name then list[#list + 1] = name end
        end
        p:close()
    end
    if package.config:sub(1, 1) == "\\" then
        from('dir /b "' .. dir:gsub("/", "\\") .. '\\*.lua" 2>nul')
    else
        from('ls "' .. dir .. '"/*.lua 2>/dev/null')
    end
    table.sort(list)
    return list
end

-- The table lang/<code>.lua returns, or nil (no such file). A file that does
-- not load is an error.
function Common.loadLang(root, code)
    local path = root .. "/" .. Lang.DIR .. "/" .. code .. ".lua"
    local text = Common.read(path)
    if not text then return nil end
    local chunk = assert(loadstring(text, "@" .. path))
    local data = chunk()
    assert(type(data) == "table" and type(data.strings) == "table", path .. " returns no strings table")
    return data
end

function Common.keys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function parts(key)
    local out = {}
    for p in key:gmatch("[^.]+") do out[#out + 1] = p end
    return out
end

-- What en.meta says of key: every pattern that matches it, the most exact
-- (the most literal parts) winning field by field.
function Common.meta(en, key)
    local k = parts(key)
    local found = {}
    for pattern, m in pairs(en.meta or {}) do
        local p = parts(pattern)
        if #p == #k then
            local literal, ok = 0, true
            for i = 1, #p do
                if p[i] == k[i] then literal = literal + 1
                elseif p[i] ~= "*" then ok = false; break end
            end
            if ok then found[#found + 1] = { literal, pattern, m } end
        end
    end
    table.sort(found, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    local out = {}
    for _, f in ipairs(found) do
        for field, v in pairs(f[3]) do out[field] = v end
    end
    return out
end

-- The placeholders of s: { name = true }.
function Common.placeholders(s)
    local out = {}
    for name in s:gmatch(Lang.PLACEHOLDER) do out[name] = true end
    return out
end

-- The English template a translation's plural category is made from.
function Common.englishForm(entry, category)
    if type(entry) ~= "table" then return entry end
    if category == "one" then return entry.one or entry.other end
    return entry.other
end

-- A short stable hash of an English entry (a string, or plural forms): the
-- translations keep it, so a changed English string is seen.
function Common.hash(entry)
    local text = entry
    if type(entry) == "table" then
        local forms = {}
        for _, c in ipairs(Lang.CATEGORY_ORDER) do
            if entry[c] then forms[#forms + 1] = c .. "=" .. entry[c] end
        end
        text = table.concat(forms, "\1")
    end
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

return Common
