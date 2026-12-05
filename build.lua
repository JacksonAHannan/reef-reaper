-- Reef Reaper -- what kind of build this is (2026-12-05, the owner: "no F1
-- cheats in the release build"). release is true only in a store release:
-- the release packaging sets it when it builds one. The repo and the
-- playtest builds (Package.cmd) keep it false, so their F1 cheats stay.
return { release = false }
