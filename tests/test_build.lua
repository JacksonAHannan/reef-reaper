-- The build's kind and version (build.lua, version.lua; 2026-12-05, the
-- owner: "no F1 cheats in the release build"), its save folder (conf.lua) and
-- the notices that ship. The cheat keys and save folder of a built package are
-- checked by tools/release/check.ps1, as are the Steam build's libraries and
-- the playtest build's note.
local Game = require("game")
local RunSave = require("runsave")

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function read(path)
    local f = assert(io.open(repoRoot() .. "/" .. path, "rb"), path .. " is missing")
    local text = f:read("*a")
    f:close()
    return text
end

-- fn as a store release would run it: build.release true, version read afresh.
local function asRelease(fn)
    local build, version = package.loaded.build, package.loaded.version
    package.loaded.build, package.loaded.version = { release = true }, nil
    local ok, err = pcall(fn)
    package.loaded.build, package.loaded.version = build, version
    if not ok then error(err, 0) end
end

local SEMVER = "%d+%.%d+%.%d+"

-- The save folder conf.lua asks for when require("build") gives build (nil:
-- there is no build.lua). Its window fitting is left out (no jit here).
local function identityOf(build)
    local env = setmetatable({ love = {}, require = function(name)
        if name == "build" and build ~= nil then return build end
        error("module '" .. name .. "' not found")
    end }, { __index = _G })
    local chunk = assert(loadstring(read("conf.lua"), "=conf.lua"))
    setfenv(chunk, env)()
    local conf = { window = {}, modules = {} }
    env.love.conf(conf)
    return conf.identity
end

-- build.lua as each kind's package carries it (tools/release/common.ps1).
local function packagedBuilds()
    local block = read("tools/release/common.ps1"):match("%$BuildLines = @{(.-)\r?\n}")
    local builds = {}
    for kind, line in (block or ""):gmatch('(%w+)%s*=%s*"([^"]+)"') do
        builds[kind] = assert(loadstring(line))()
    end
    return builds
end

return {
    ["the repo is never a release build: only the release packaging sets it"] = function(t)
        t.eq(require("build").release, false, "a release flag committed would take the cheats from every playtest build")
        -- (The line tools/release/stage.ps1 rewrites.)
        t.ok(read("build.lua"):find("\nreturn { release = false }", 1, true), "build.lua's return line as the packaging expects it")
    end,

    ["a playtest build's version names its commit; a release's is the semantic version alone"] = function(t)
        -- ("+dev" run from the repo; "+<commit>" from a git archive of it, which
        -- is how the tests run on a scratch copy.)
        local v = require("version")
        local base, commit = v:match("^(" .. SEMVER .. "[%-%w%.]-)%+(%w+)$")
        t.ok(base and (commit == "dev" or commit:match("^%x+$")), "a playtest build or the repo: " .. v)
        asRelease(function()
            local r = require("version")
            t.ok(r:match("^" .. SEMVER .. "$") or r:match("^" .. SEMVER .. "%-rc%.%d+$"), "a release: " .. r)
            t.eq(base, r, "the same version")
        end)
    end,

    ["a store release drops a saved run's god mode; a playtest build keeps it"] = function(t)
        local snap = assert(RunSave.snapshot({ wave = 3, devGod = true }, "wave", "test"))
        t.eq(assert(RunSave.load(snap, Game)).devGod, true, "playtest")
        asRelease(function()
            local back = assert(RunSave.load(snap, Game))
            t.eq(rawget(back, "devGod"), nil, "release")
            t.eq(back.wave, 3, "the run itself kept")
        end)
    end,

    ["the shipped notices name every sound pack and every LMMS sample in use"] = function(t)
        local notices = read("THIRD-PARTY-NOTICES.txt"):gsub("%s+", " ")
        local packs = 0
        for pack in read("audio/AUDIO.md"):gmatch("%| %[([%a%- ]+)%]%(https://kenney%.nl/assets/") do
            packs = packs + 1
            t.ok(notices:find(pack, 1, true), "Kenney's " .. pack)
        end
        t.ok(packs >= 5, "the packs listed in audio/AUDIO.md were read (" .. packs .. ")")
        local samples = 0
        for _, song in ipairs({ "shallows", "frenzy", "neon", "lumen", "tidal" }) do
            for _, boss in ipairs({ "jelly", "eel", "squid" }) do
                for sample in read("audio/music/boss/" .. song .. "_" .. boss .. ".mmp"):gmatch('src="([%w_/]+%.ogg)"') do
                    samples = samples + 1
                    t.ok(notices:find(sample, 1, true), "the LMMS sample " .. sample)
                end
            end
        end
        t.ok(samples > 0, "the boss layers' projects were read")
    end,

    ["the packaging puts the notices into both downloads"] = function(t)
        local cmd = read("Package.cmd")
        -- (Whatever else the archive line packs.)
        local archive = cmd:match("git archive %-%-format=zip[^\r\n]*") or ""
        t.ok(archive:find(" THIRD-PARTY-NOTICES.txt", 1, true), "into the .love: " .. archive)
        t.ok(cmd:find("-Notices dist\\ReefReaper\\THIRD-PARTY-NOTICES.txt", 1, true), "and beside the exe")
    end,

    -- tools/release/shaping.ps1 and check.ps1 read text.lua's Text.LANGS and the
    -- notices as text: these keep that reading honest.
    ["the release gate reads text.lua's languages and fonts as they are"] = function(t)
        local Text = require("text")
        local block = read("text.lua"):match("\nText%.LANGS = {\r?\n(.-)\r?\n}")
        t.ok(block, "text.lua's Text.LANGS table, as the gate finds it")
        local found, fonts = 0, {}
        for code, font in ("\n" .. block):gmatch("\n%s*(%w+)%s*=%s*{[^}]-font%s*=%s*\"(%w+)\"") do
            found = found + 1
            t.eq(Text.LANGS[code].font, font, code)
            fonts[font] = true
        end
        local n = 0
        for _ in pairs(Text.LANGS) do n = n + 1 end
        t.eq(found, n, "every language read")
        local listed = {}
        for _, f in ipairs(Text.FONTS) do listed[f] = true; t.ok(fonts[f], "Text.FONTS names a font no language uses: " .. f) end
        for f in pairs(fonts) do t.ok(listed[f], "a language's font missing from Text.FONTS: " .. f) end
        t.eq(#Text.FONTS, 4, "the four Noto fonts")
    end,

    ["the notices have section 1.3 and name a licence file for each library and font shaping ships"] = function(t)
        local notices = read("THIRD-PARTY-NOTICES.txt"):gsub("\r", "")
        t.ok(notices:find("\n1.3 Text shaping", 1, true), "section 1.3")
        local named = {}
        for name in notices:gmatch("licenses\\([%w%._%-]+%.txt)") do named[name] = true end
        for _, name in ipairs({ "HarfBuzz-COPYING.txt", "HarfBuzz-ms-use-COPYING.txt", "SheenBidi-LICENSE.txt" }) do
            t.ok(named[name], "the notices name licenses\\" .. name)
        end
        for _, font in ipairs(require("text").FONTS) do
            t.ok(named["OFL-" .. font .. ".txt"], "the notices name the licence of " .. font)
        end
    end,

    ["the notices give luasteam its own section, 1.4, with its MIT text"] = function(t)
        local notices = read("THIRD-PARTY-NOTICES.txt"):gsub("\r", "")
        local from = notices:find("\n1.4 Steam", 1, true)
        t.ok(from, "section 1.4")
        local section = notices:sub(from, notices:find("\n2. FONTS", from, true)):gsub("%s+", " ")
        for _, words in ipairs({ "luasteam 6.1.0", "MIT License", "Copyright (c) 2018 USPGameDev",
            "The above copyright notice and this permission notice shall be included",
            "steam_api64.dll", "Valve Corporation", "MinGW-w64-license.txt" }) do
            t.ok(section:find(words, 1, true), words)
        end
        local mingw = read("tools/release/MinGW-w64-license.txt")
        t.ok(mingw:find("by the mingw-w64 project", 1, true), "the runtime's notice")
        t.ok(mingw:find("Lockless Inc", 1, true), "winpthreads'")
    end,

    ["Package.cmd's steam kind is gated on its libraries, which git never takes"] = function(t)
        local cmd = read("Package.cmd")
        local gate = cmd:find("tools\\release\\steam.ps1", 1, true)
        t.ok(gate, "the gate is called")
        t.ok(cmd:find("goto :refused", gate, true), "and a refusal ends the build")
        t.ok(gate < cmd:find("tools\\release\\stage.ps1", 1, true), "before the stage step")
        for _, dll in ipairs({ "luasteam.dll", "steam_api64.dll" }) do
            t.ok(cmd:find("copy vendor\\steam\\" .. dll, 1, true), dll)
        end
        t.ok(not cmd:find("copy[^\r\n]*steam_appid"), "steam_appid.txt is never copied")
        local ignored = "\n" .. read(".gitignore"):gsub("\r", "")
        t.ok(ignored:find("\nvendor/steam/\n", 1, true), "vendor/steam/ is ignored")
        t.ok(ignored:find("\nsteam_appid.txt\n", 1, true), "steam_appid.txt is ignored")
        -- (the steam kind is a release build)
        t.ok(read("tools/release/stage.ps1"):find('if ($Kind -ne "playtest")', 1, true), "the release flag")
    end,

    ["the Steam build has a save folder of its own; every other build keeps reef-reaper"] = function(t)
        local builds = packagedBuilds()
        t.eq(builds.playtest.release, false, "playtest: the cheats")
        t.eq(builds.release.release, true, "release")
        t.eq(builds.steam.release, true, "steam is a release")
        t.eq(identityOf(builds.steam), "reef-reaper-steam", "steam")
        t.eq(identityOf(builds.release), "reef-reaper", "release")
        t.eq(identityOf(builds.playtest), "reef-reaper", "playtest")
        t.eq(identityOf(require("build")), "reef-reaper", "run from the repo")
    end,

    ["with no build.lua, or an unreadable one, the save folder is reef-reaper"] = function(t)
        t.eq(identityOf(nil), "reef-reaper", "missing")
        t.eq(identityOf(true), "reef-reaper", "a build.lua that returns nothing")
    end,

    ["the packaging writes each kind's line, and the package check holds it to it and to its save folder"] = function(t)
        local stage, check = read("tools/release/stage.ps1"), read("tools/release/check.ps1")
        t.ok(stage:find("$BuildLines[$Kind]", 1, true), "stage.ps1 writes the kind's line")
        t.ok(check:find("$line = $BuildLines[$Kind]", 1, true), "check.ps1 expects it")
        t.ok(check:find('[regex]::Escape($line) + "\\r?$"', 1, true), "the whole line: a release's must not carry steam")
        -- (the packaged conf.lua is asked, so it must be kept beside the harness)
        t.ok(check:find('-Destination (Join-Path $work "gameconf.lua")', 1, true), "kept as gameconf.lua")
        local harness = read("tools/release/check/main.lua")
        t.ok(harness:find('love.filesystem.load("gameconf.lua")', 1, true), "and asked")
        t.ok(harness:find('== "steam") and "reef-reaper-steam" or "reef-reaper"', 1, true), "for the kind's folder")
    end,

    ["the testers' note is the playtest build's, and says where the logs are"] = function(t)
        local note = read("tools/release/PLAYTEST-README.txt")
        local PaceLog = require("pacelog")
        t.eq(PaceLog.RUNS_FILE:match("^(.-)/"), "playtest", "the folder the note names")
        for _, words in ipairs({ "{VERSION}", "playtest", "lastrun.txt", "crash-", "F1",
            "%APPDATA%\\reef-reaper", "%APPDATA%\\LOVE\\reef-reaper",
            "~/Library/Application Support/LOVE/reef-reaper", "~/.local/share/love/reef-reaper",
            "the person who gave you this build", "Ulysses Bloom Studios" }) do
            t.ok(note:find(words, 1, true), words)
        end
        t.eq(identityOf(packagedBuilds().playtest), "reef-reaper", "the save folder's name")
        local stage = read("tools/release/stage.ps1")
        local only = stage:find('if ($Kind -eq "playtest") {', 1, true)
        t.ok(only and stage:find("$TesterNote", only, true), "written for the playtest kind")
        t.ok(not stage:sub(1, only):find("$TesterNote", 1, true), "and nowhere else")
    end,

    ["Package.cmd runs the shaping gate on the .love before anything is built"] = function(t)
        local cmd = read("Package.cmd")
        local gate = cmd:find("tools\\release\\shaping.ps1", 1, true)
        t.ok(gate, "the gate is called")
        t.ok(cmd:find("goto :refused", gate, true), "and a refusal ends the build")
        t.ok(gate < cmd:find("tools\\release\\stage.ps1", 1, true), "before the stage step")
    end,
}
