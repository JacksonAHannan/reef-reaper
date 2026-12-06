-- The build's kind and version (build.lua, version.lua; 2026-12-05, the
-- owner: "no F1 cheats in the release build").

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
    end,

    ["a playtest build's version names its commit; a release's is the semantic version alone"] = function(t)
        local v = require("version")
        t.ok(v:match("^" .. SEMVER .. "[%-%w%.]* dev$"), "from the repo: " .. v)
        asRelease(function()
            local r = require("version")
            t.ok(r:match("^" .. SEMVER .. "$") or r:match("^" .. SEMVER .. "%-rc%.%d+$"), "a release: " .. r)
            t.eq(v, r .. " dev", "the same version")
        end)
    end,
}
