-- Reef Reaper -- the playtest pace report (2026-12-05, the owner: pacing and
-- balance measurement tools). Every run the game ends (a death, a win, or
-- left part way) appends its waves to the save folder's
-- playtest/waves-v1.csv and the run to runs-v1.csv (pacelog.lua). This
-- reads them, from the save folders this machine's game uses (the repo's,
-- under %APPDATA%\LOVE\reef-reaper, and a packaged build's, under
-- %APPDATA%\reef-reaper) and from any folders named (a friend's playtest
-- folder, sent over), and writes research/playtest-report.md (local) and
-- the same to the console:
--   PaceReport.cmd                      this machine's playtests
--   PaceReport.cmd D:\from-a-friend     theirs too (the folder holding the CSVs)
-- Information for tuning by hand: each wave's time and where it went (the
-- tail after its last fish set out, the waiting on spawns), kills a
-- second, what cost layers, the Wrasses' mending against the damage dealt,
-- the bosses' and champions' fights; the real time in menus after each wave,
-- by screen, and each run's combat against menus.

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return (src:match("^(.*)[/\\]tools[/\\][^/\\]+$")) or "."
end

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

function love.load(args)
    package.path = repoRoot() .. "/?.lua;" .. package.path
    local PaceLog = require("pacelog")
    local folders = {}
    local appdata = os.getenv("APPDATA")
    if appdata then
        folders[#folders + 1] = appdata .. "/LOVE/reef-reaper/playtest"
        folders[#folders + 1] = appdata .. "/reef-reaper/playtest"
    end
    for _, a in ipairs(args or {}) do folders[#folders + 1] = a end
    local waves, runs, used = {}, {}, {}
    local wname, rname = PaceLog.WAVES_FILE:match("[^/]+$"), PaceLog.RUNS_FILE:match("[^/]+$")
    for _, dir in ipairs(folders) do
        local w = readFile(dir .. "/" .. wname)
        local r = readFile(dir .. "/" .. rname)
        if w or r then
            used[#used + 1] = dir
            for _, row in ipairs(PaceLog.parse(w)) do waves[#waves + 1] = row end
            for _, row in ipairs(PaceLog.parse(r)) do runs[#runs + 1] = row end
        end
    end
    local L = PaceLog.report(waves, runs)
    table.insert(L, 2, "")
    table.insert(L, 3, "From: " .. ((#used > 0) and table.concat(used, "; ") or "no playtest logs found yet") ..
        ". Written " .. os.date("%Y-%m-%d %H:%M") .. " by tools/playtest.")
    local text = table.concat(L, "\n") .. "\n"
    print(text)
    local out = repoRoot() .. "/research/playtest-report.md"
    local f = io.open(out, "wb")
    if f then f:write(text); f:close(); print("Written to " .. out) end
    love.event.quit(0)
end
