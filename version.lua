-- Reef Reaper -- the build's version. VERSION is the game's semantic version:
-- MAJOR.MINOR.PATCH, with "-rc.N" while it is a release candidate (raise N
-- for each candidate handed out, drop it for the release itself; a fix after
-- that raises PATCH). A store release reads just VERSION. Any other build adds
-- the commit it was built from and its date, which git archive (Package.cmd)
-- fills in (.gitattributes: export-subst); run straight from the repo, "dev".
-- The title's footer, the crash report, saved runs and the pace log name it,
-- and the release packaging reads VERSION for the exe's file properties
-- (tools/release/stage.ps1).
local VERSION = "1.0.0-rc.1"
local stamp = "$Format:%h %cs$"
if require("build").release then return VERSION end
if stamp:find("Format", 1, true) then stamp = "dev" end
return VERSION .. " " .. stamp
