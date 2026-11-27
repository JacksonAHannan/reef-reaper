-- Headless test runner for the pure-Lua simulation modules.
--
-- Run from anywhere:   runtime\love-11.5-win64\lovec.exe tests   (or Test.cmd)
-- Each tests/test_*.lua returns { ["name"] = function(t) ... end }.
-- Exit code: 0 when every test passes, 1 otherwise.

-- Let require() find the game's modules in the parent folder.
local function addRepoRootToPath()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    local root = src:match("^(.*)[/\\][^/\\]+$") or "."
    package.path = root .. "/?.lua;" .. package.path
end

local function fmt(v)
    if type(v) == "string" then return string.format("%q", v) end
    return tostring(v)
end

-- Assertion helpers handed to every test.
local t = {}
function t.ok(cond, msg)
    if not cond then error(msg or "expected a truthy value", 2) end
end
function t.eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "",
            fmt(expected), fmt(actual)), 2)
    end
end
function t.near(actual, expected, eps, msg)
    eps = eps or 1e-9
    if type(actual) ~= "number" or math.abs(actual - expected) > eps then
        error(string.format("%sexpected %s +/- %s, got %s", msg and (msg .. ": ") or "",
            fmt(expected), fmt(eps), fmt(actual)), 2)
    end
end
function t.errors(fn, pattern, msg)
    local ok, err = pcall(fn)
    if ok then error((msg or "expected an error") .. ", but the call succeeded", 2) end
    if pattern and not tostring(err):find(pattern) then
        error(string.format("%serror %s does not match %s", msg and (msg .. ": ") or "",
            fmt(tostring(err)), fmt(pattern)), 2)
    end
end

function love.load()
    addRepoRootToPath()

    local files = {}
    for _, name in ipairs(love.filesystem.getDirectoryItems("")) do
        if name:match("^test_.+%.lua$") then files[#files + 1] = name end
    end
    table.sort(files)

    local passed, failed = 0, 0
    for _, file in ipairs(files) do
        local okLoad, suite = pcall(function() return love.filesystem.load(file)() end)
        if not okLoad or type(suite) ~= "table" then
            failed = failed + 1
            print(string.format("FAIL  %s (could not load): %s", file, tostring(suite)))
        else
            local names = {}
            for name in pairs(suite) do names[#names + 1] = name end
            table.sort(names)
            for _, name in ipairs(names) do
                local ok, err = xpcall(function() suite[name](t) end, debug.traceback)
                if ok then
                    passed = passed + 1
                    print(string.format("pass  %s :: %s", file, name))
                else
                    failed = failed + 1
                    print(string.format("FAIL  %s :: %s\n      %s", file, name,
                        tostring(err):gsub("\n", "\n      ")))
                end
            end
        end
    end

    print(string.format("\n%d passed, %d failed", passed, failed))
    io.stdout:flush()
    love.event.quit(failed == 0 and 0 or 1)
end
