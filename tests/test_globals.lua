-- No game file reads a global that nothing defines (LuaJIT's bytecode, read
-- with jit.util). A local used above its declaration reads a nil global and
-- only fails when that line runs: the owner's playtest, 2026-12-01, crashed
-- in the Deep Dark tide's drawing on a variable the card cleanup had
-- removed ("attempt to compare number with nil").
local util = require("jit.util")
local bit = require("bit")

local function root()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function gameFiles(dir)
    local list = {}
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
    return list
end

-- The opcodes, from two samples (they differ between LuaJIT versions).
local function opsFor(f, name)
    local pc = 1
    while true do
        local ins = util.funcbc(f, pc)
        if not ins then return nil end
        local ok, k = pcall(util.funck, f, -bit.rshift(ins, 16) - 1)
        if ok and k == name then return bit.band(ins, 0xff) end
        pc = pc + 1
    end
end

local function walk(f, fn)
    fn(f)
    local i = -1
    while true do
        local ok, k = pcall(util.funck, f, i)
        if not ok or k == nil then break end
        if type(k) == "proto" then walk(k, fn) end
        i = i - 1
    end
end

return {
    ["no game file reads a global that nothing defines"] = function(t)
        local GGET = opsFor(loadstring("return xyzzy_probe"), "xyzzy_probe")
        local GSET = opsFor(loadstring("xyzzy_set = 1"), "xyzzy_set")
        t.ok(GGET and GSET, "the probe found the opcodes")
        local dir = root()
        local files = gameFiles(dir)
        t.ok(#files > 30, "the game's files (" .. #files .. ")")
        local reads, sets = {}, {}
        for _, name in ipairs(files) do
            local f = loadfile(dir .. "/" .. name)
            if f then
                walk(f, function(p)
                    local pc = 1
                    while true do
                        local ins = util.funcbc(p, pc)
                        if not ins then break end
                        local op = bit.band(ins, 0xff)
                        if op == GGET or op == GSET then
                            local ok, k = pcall(util.funck, p, -bit.rshift(ins, 16) - 1)
                            if ok and type(k) == "string" then
                                local into = (op == GGET) and reads or sets
                                into[k] = into[k] or (name .. ":" .. tostring(util.funcinfo(p, pc).currentline))
                            end
                        end
                        pc = pc + 1
                    end
                end)
            end
        end
        local builtin = { love = true, jit = true, bit = true, arg = true, unpack = true, loadstring = true,
            setfenv = true, getfenv = true, module = true }
        for k, where in pairs(reads) do
            if not sets[k] and _G[k] == nil and not builtin[k] then
                t.ok(false, "'" .. k .. "' is read at " .. where .. " but never defined")
            end
        end
    end,
}
