-- The build's kind and version (build.lua, version.lua; 2026-12-05, the
-- owner: "no F1 cheats in the release build") and the notices that ship. The
-- cheat keys of a built package are checked by tools/release/check.ps1.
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
}
