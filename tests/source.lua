-- The presentation's source, for the tests that read it as text (drawing
-- runs only in the game): main.lua and the modules split from it by screen
-- (app.lua, ui_*.lua, fx_*.lua), from the repo's root. Loaded with
-- love.filesystem.load.
local S = {}

function S.root()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

function S.read(name)
    local f = assert(io.open(S.root() .. "/" .. name, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end

-- The files, main.lua first, then the modules by name.
function S.files()
    local dir, list = S.root(), {}
    local p = io.popen('dir /b "' .. dir:gsub("/", "\\") .. '\\*.lua" 2>nul')
    if p then
        for line in p:lines() do list[#list + 1] = line end
        p:close()
    end
    if #list == 0 then
        p = io.popen('ls "' .. dir .. '"/*.lua 2>/dev/null')
        if p then
            for line in p:lines() do list[#list + 1] = line:match("([^/]+)$") end
            p:close()
        end
    end
    local out = {}
    for _, name in ipairs(list) do
        if name == "app.lua" or name:match("^ui_.+%.lua$") or name:match("^fx_.+%.lua$") then out[#out + 1] = name end
    end
    table.sort(out)
    assert(out[1] == "app.lua", "tests/source.lua could not list the repo's files")
    table.insert(out, 1, "main.lua")
    return out
end

-- All of it as one text, each file's code in turn.
function S.all()
    local parts = {}
    for _, name in ipairs(S.files()) do parts[#parts + 1] = S.read(name) end
    return table.concat(parts, "\n")
end

return S
