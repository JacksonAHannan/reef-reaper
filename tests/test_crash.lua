-- The crash report (crash.lua; 2026-12-05, overnight on the owner's
-- standing approval: a 1.0 release basic).
local Crash = require("crash")

return {
    ["the report names the build, the run and the error"] = function(t)
        local game = { mode = "playing", wave = 7, creatureId = "moray", threat = 3, runSeed = 4242,
            boss = { kind = "eel" }, aliens = {} }
        local info = Crash.about(game)
        info.version, info.date, info.os = "abc1234 2026-12-05", "2026-12-05 01:30:00", "Windows"
        local r = Crash.report("game.lua:10: attempt to index a nil value",
            "stack traceback:\n\t[C]: in function 'error'\n\tgame.lua:10: in function 'step'\n\t[string \"boot.lua\"]:612: in function <boot.lua:594>", info)
        for _, want in ipairs({ "Version: abc1234 2026-12-05", "Screen: playing", "Wave: 7", "Creature: moray",
            "Difficulty: 3", "Seed: 4242", "Boss: eel", "Error: game.lua:10: attempt to index a nil value",
            "game.lua:10: in function 'step'" }) do
            t.ok(r:find(want, 1, true), "the report has " .. want)
        end
        t.ok(not r:find("boot.lua", 1, true), "LOVE's own frames left out")
        local r2 = Crash.report("x", "stack traceback:\n\tmain.lua:5: in function 'update'\n\t[love \"callbacks.lua\"]:162: in function <[love \"callbacks.lua\"]:144>", {})
        t.ok(r2:find("main.lua:5", 1, true) and not r2:find("callbacks.lua", 1, true), "and LOVE 11.5's [love ...] frames")
        t.ok(not r:find("\t", 1, true), "no tabs")
    end,

    ["a broken game still gives a report"] = function(t)
        t.eq(next(Crash.about(nil)), nil, "no game: nothing about it")
        local broken = setmetatable({}, { __index = function() error("broken") end })
        t.eq(next(Crash.about(broken)), nil, "fields that throw are left out")
        local odd = { mode = {}, wave = function() end, creatureId = "spitfin" }
        local info = Crash.about(odd)
        t.eq(info.mode, nil); t.eq(info.wave, nil); t.eq(info.creatureId, "spitfin")
        local r = Crash.report("boom", nil, info)
        t.ok(r:find("Error: boom", 1, true))
    end,

    ["the version reads dev, or the build's stamp once archived"] = function(t)
        local v = require("version")
        t.ok(type(v) == "string" and v ~= "", "a version")
        t.ok(not v:find("%$"), "never the raw placeholder")
    end,
}
