-- Reef Reaper -- what kind of build this is (2026-12-05, the owner: "no F1
-- cheats in the release build"). release is true only in a store release:
-- Package.cmd sets it in the package it builds (tools/release/stage.ps1,
-- which rewrites the return line below). The repo and the playtest builds
-- (Package.cmd playtest) keep it false, so their F1 cheats stay. The Steam
-- build (Package.cmd steam) also gets steam = true: its own save folder
-- (conf.lua).
return { release = false }
