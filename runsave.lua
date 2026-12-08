-- Reef Reaper -- the run saved mid-way (2026-12-05, the owner's decision for
-- 1.0: "1.0 should have mid-run saves"). Pure Lua: no LOVE calls.
--
-- The game keeps a checkpoint at the start of every wave and every boss
-- fight (game.lua Game.onCheckpoint, called just before the wave's fish or
-- the boss arrive): the whole run as it stands, its build, its waters, its
-- seeds' places. main.lua writes it to run.sav at once, so a run left by
-- quitting, closing the window or a crash comes back from there: CONTINUE on
-- the title restores it and the wave (or the fight) begins again as it did
-- (Game.resumeCheckpoint). A run that ends (a death, a win), or is abandoned
-- from the pause menu, deletes it. A save the build can't read (an older or
-- newer format, a damaged file) is never deleted: it is moved aside
-- (RunSave.check) and the title says so once.
--
-- WHEN TO BUMP RunSave.VERSION: whenever a run saved by the build before
-- would not play on rightly in this one, though it may parse. Bump it when a
-- change to the run's state
--   * renames, removes or changes the meaning or shape of a field the game
--     reads (the state, a fish, a boss, a shot, a card's own state);
--   * renames or removes an id a save can name (a card, a creature, a boss, a
--     wave theme, a tide, a mode);
--   * adds a field the game reads without a default for a run lacking it;
--   * changes the file's format below.
-- Not for new numbers, new cards, or a new field read as "or" a default. In
-- doubt, bump: the old save is kept aside, not lost. Bump it once between two
-- builds that players get, and note it in the release notes.
--   1  the first saves (v0.11-playtest)
--   2  2026-12-05: the run's state since v0.11-playtest
--
-- The run is the game's state table, copied whole but for what a wave
-- rebuilds anyway (SKIP). It holds no functions and no metatables but the
-- random generators' (rng.lua), and RunSave.snapshot refuses anything else,
-- so a field that would not come back whole is found at once
-- (tests/test_runsave.lua). Shared tables and cycles keep their shape, and a
-- table may be a key (a lure's bites, keyed by the fish: cardfx2.lua), the
-- same table as everywhere else it is held.
--
-- The file is a stream of tokens, parsed, never loaded as Lua, so a save
-- file cannot run code: n<number>; s<len>:<bytes> T F r<id>; and
-- {<id>;[R] key value ... } (R: a random generator).

local RunSave = {}

RunSave.VERSION = 2
RunSave.FILE = "run.sav"
RunSave.ASIDE = "run-unreadable-"           -- (then a stamp, and .sav: a save kept aside)
RunSave.SKIP = { events = true }            -- (top-level keys never kept)

local RNG = require("rng")

-- The run as text, or nil and why (a field that cannot be kept).
-- kind: "wave" or "boss" (what Game.resumeCheckpoint starts); build: the
-- version that wrote it (version.lua).
function RunSave.snapshot(state, kind, build)
    local out, ids, nextId = {}, {}, 0
    local bad
    local function enc(v, path)
        if bad then return end
        local tv = type(v)
        if tv == "number" then
            if v ~= v then out[#out + 1] = "nnan;"
            elseif v == math.huge then out[#out + 1] = "ninf;"
            elseif v == -math.huge then out[#out + 1] = "n-inf;"
            else out[#out + 1] = "n" .. string.format("%.17g", v) .. ";" end
        elseif tv == "string" then
            out[#out + 1] = "s" .. #v .. ":" .. v
        elseif tv == "boolean" then
            out[#out + 1] = v and "T" or "F"
        elseif tv == "table" then
            if ids[v] then out[#out + 1] = "r" .. ids[v] .. ";"; return end
            local mt = getmetatable(v)
            if mt and mt ~= RNG and path ~= "state" then bad = "a table with its own metatable at " .. path; return end   -- (the state's own: the game's)
            nextId = nextId + 1
            ids[v] = nextId
            out[#out + 1] = "{" .. nextId .. ";" .. ((mt == RNG) and "R" or "")
            for k, x in pairs(v) do
                if not (path == "state" and RunSave.SKIP[k]) then
                    local tk = type(k)
                    if tk ~= "string" and tk ~= "number" and tk ~= "boolean" and tk ~= "table" then
                        bad = "a " .. tk .. " key at " .. path; return
                    end
                    local name = (tk == "table") and "[table]" or tostring(k)
                    enc(k, path .. "[key]")
                    enc(x, (path == "") and name or (path .. "." .. name))
                end
            end
            out[#out + 1] = "}"
        else
            bad = "a " .. tv .. " at " .. path
        end
    end
    local root = { version = RunSave.VERSION, kind = kind, build = build or "dev", state = state }
    enc(root, "")
    if bad then return nil, bad end
    return table.concat(out)
end

-- The run back from text: the state (its metatable the game's), its kind
-- and the build that wrote it; or nil and why.
function RunSave.load(text, Game)
    if type(text) ~= "string" or text == "" then return nil, "empty" end
    local pos, tables = 1, {}
    local function upto(ch)
        local e = text:find(ch, pos, true)
        if not e then error("cut short", 0) end
        local s = text:sub(pos, e - 1)
        pos = e + 1
        return s
    end
    local val
    val = function()
        local c = text:sub(pos, pos)
        pos = pos + 1
        if c == "n" then
            local s = upto(";")
            if s == "nan" then return 0 / 0 elseif s == "inf" then return math.huge elseif s == "-inf" then return -math.huge end
            local n = tonumber(s)
            if not n then error("a bad number", 0) end
            return n
        elseif c == "s" then
            local len = tonumber(upto(":"))
            if not len then error("a bad string", 0) end
            local s = text:sub(pos, pos + len - 1)
            if #s ~= len then error("cut short", 0) end
            pos = pos + len
            return s
        elseif c == "T" then return true
        elseif c == "F" then return false
        elseif c == "r" then
            local t = tables[tonumber(upto(";"))]
            if not t then error("a bad reference", 0) end
            return t
        elseif c == "{" then
            local id = tonumber(upto(";"))
            local t = {}
            tables[id] = t
            if text:sub(pos, pos) == "R" then pos = pos + 1; setmetatable(t, RNG) end
            while text:sub(pos, pos) ~= "}" do
                if pos > #text then error("cut short", 0) end
                local k = val()
                t[k] = val()
            end
            pos = pos + 1
            return t
        end
        error("a bad token", 0)
    end
    local ok, root = pcall(val)
    if not ok then return nil, tostring(root) end
    if type(root) ~= "table" or type(root.state) ~= "table" then return nil, "not a run this build can read" end
    if root.version ~= RunSave.VERSION then
        return nil, "not a run this build can read: format " .. tostring(root.version) .. ", this build's " .. RunSave.VERSION
    end
    local state = root.state
    state.events = {}
    -- A playtest build's god mode (F2) is not carried into a store release,
    -- which has no cheats; a plain one reads the same save folder (conf.lua).
    if require("build").release then state.devGod = nil end
    setmetatable(state, { __index = Game })
    return state, root.kind, root.build
end

-- Look at the saved run, and move it aside if this build can't read it. It is
-- never deleted: run.sav goes only once its copy has been read back whole.
-- fs: love.filesystem's getInfo, read, write and remove; stamp: the time, for
-- the copy's name. Returns:
--   "none"                no run is saved
--   "ok"                  a run this build can read
--   "aside", name, why    it could not be read, and is kept as name now
--   "stuck", nil, why     it could not be read or moved: it stays where it is,
--                         and nothing may be written over it
function RunSave.check(fs, Game, stamp)
    if not fs.getInfo(RunSave.FILE) then return "none" end
    local ok, text = pcall(fs.read, RunSave.FILE)
    if not (ok and type(text) == "string") then return "stuck", nil, "it could not be opened" end
    local state, why = RunSave.load(text, Game)
    if state then return "ok" end
    local name, n = RunSave.ASIDE .. stamp .. ".sav", 1
    while fs.getInfo(name) do
        n = n + 1
        name = RunSave.ASIDE .. stamp .. "-" .. n .. ".sav"
    end
    local wrote, done = pcall(fs.write, name, text)
    local read, back = pcall(fs.read, name)
    if not (wrote and done and read and back == text) then return "stuck", nil, why end
    pcall(fs.remove, RunSave.FILE)
    if fs.getInfo(RunSave.FILE) then return "stuck", nil, why end
    return "aside", name, why
end

return RunSave
