-- Reef Reaper -- the localisation tools (tools/loc/README.md). From the
-- repo's root:
--   lovec tools/loc extract [--list out.tsv]
--   lovec tools/loc export <code|all> <folder>
--   lovec tools/loc import <code> <file.tsv> [--out lang.lua]
--   lovec tools/loc check [codes...] [--partial] [--drift] [--all] [--fonts folder]
--   lovec tools/loc fit [--growth 0,0.15,0.3] [--list layout]
-- Exit code 1 when the check finds errors or a command fails.

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+[/\\][^/\\]+$") or "."
end

local USAGE = [[
usage (from the repo's root):
  lovec tools/loc extract [--list out.tsv]
  lovec tools/loc export <code|all> <folder>
  lovec tools/loc import <code> <file.tsv> [--out lang.lua]
  lovec tools/loc check [codes...] [--partial] [--drift] [--all] [--fonts folder]
  lovec tools/loc fit [--growth 0,0.15,0.3] [--list layout]
]]

-- Arguments as plain words, --flags and --name value pairs.
local function parse(args)
    local words, opts = {}, {}
    local VALUED = { list = true, out = true, fonts = true, growth = true }
    local i = 1
    while i <= #args do
        local a = args[i]
        local name = a:match("^%-%-(.+)$")
        if name and VALUED[name] then
            opts[name] = assert(args[i + 1], "--" .. name .. " needs a value")
            i = i + 1
        elseif name then
            opts[name] = true
        else
            words[#words + 1] = a
        end
        i = i + 1
    end
    return words, opts
end

function love.load(args)
    local root = repoRoot()
    package.path = root .. "/?.lua;" .. package.path
    local ok, code = pcall(function()
        local words, opts = parse(args)
        local command = table.remove(words, 1)
        if command == "extract" then return require("tools.loc.extract").run(root, opts) end
        if command == "export" then return require("tools.loc.tsv").runExport(root, words, opts) end
        if command == "import" then return require("tools.loc.tsv").runImport(root, words, opts) end
        if command == "check" then return require("tools.loc.check").run(root, words, opts) end
        if command == "fit" then return require("tools.loc.fit").run(root, words, opts) end
        io.write(USAGE)
        return 1
    end)
    if not ok then
        io.write("error: " .. tostring(code) .. "\n")
        code = 1
    end
    io.stdout:flush()
    love.event.quit(code or 0)
end
