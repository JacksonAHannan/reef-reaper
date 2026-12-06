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

    -- (The Steam Deck audit: the screen led with the keyboard's keys on a pad.)
    ["the crash screen leads with the device in use, in the pad's own button names"] = function(t)
        local lead, other = Crash.prompts("keyboard", "xbox")
        t.ok(lead:find("ESC  QUIT", 1, true) and other:find("A  COPY", 1, true), "keys first on a keyboard")
        lead, other = Crash.prompts("pad", "xbox")
        t.ok(lead:find("A  COPY THE REPORT", 1, true) and lead:find("Y  OPEN", 1, true) and lead:find("B  QUIT", 1, true), "an Xbox pad first")
        t.ok(other:find("ESC  QUIT", 1, true), "the keys after")
        lead = Crash.prompts("pad", "playstation")
        t.ok(lead:find("CROSS  COPY", 1, true) and lead:find("TRIANGLE  OPEN", 1, true) and lead:find("CIRCLE  QUIT", 1, true),
            "a PlayStation pad's own names")
    end,

    -- (Localisation: the screen's words are in lang/en.lua, with English written
    -- in crash.lua for when lang.lua cannot be read.)
    ["the crash screen's words follow the language, and stay English when lang.lua is gone"] = function(t)
        local Lang = require("lang")
        local was = Lang.current
        t.eq(Crash.words("title"), "REEF REAPER HIT AN ERROR")
        t.eq(Crash.words("not_saved", { key = "C" }), "The report could not be saved. Copy it with C.")
        Lang.setLanguage("qps")
        local pseudo = Crash.words("saved")
        t.ok(pseudo ~= "A report was saved to:" and pseudo:sub(1, 1) == "[", "the pseudo-language reaches the crash screen")
        t.ok(Crash.prompts("keyboard", "xbox"):find("ESC  ", 1, true) and not Crash.prompts("keyboard", "xbox"):find("COPY THE REPORT", 1, true),
            "the prompts' words too, the keys' names as written")
        -- a font that cannot draw the translation: English
        local blind = { hasGlyphs = function() return false end }
        t.eq(Crash.words("saved", nil, blind), "A report was saved to:", "a letter the font lacks: English")
        Lang.setLanguage(was)
        -- lang.lua unreadable: English, whatever the state
        local loaded = package.loaded["lang"]
        package.loaded["lang"] = setmetatable({}, { __index = function() error("lang.lua failed to load") end })
        local ok, text = pcall(Crash.words, "send")
        package.loaded["lang"] = loaded
        t.ok(ok and text == "Sending it, with a word on what you were doing, helps get it fixed.", "English literals when lang is broken")
    end,

    ["the version reads dev, or the build's stamp once archived"] = function(t)
        local v = require("version")
        t.ok(type(v) == "string" and v ~= "", "a version")
        t.ok(not v:find("%$"), "never the raw placeholder")
    end,
}
