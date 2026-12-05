-- Reef Reaper -- the build's version: the commit it was built from, and its
-- date. git archive (Package.cmd) fills it in (.gitattributes: export-subst);
-- run straight from the repo, it reads "dev". The crash report names it.
local stamp = "$Format:%h %cs$"
if stamp:find("Format", 1, true) then return "dev" end
return stamp
