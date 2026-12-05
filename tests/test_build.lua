-- The build's kind (build.lua; 2026-12-05, the owner: "no F1 cheats in the
-- release build").
return {
    ["the repo is never a release build: only the release packaging sets it"] = function(t)
        t.eq(require("build").release, false, "a release flag committed would take the cheats from every playtest build")
    end,
}
