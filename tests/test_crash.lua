-- The crash report (crash.lua; 2026-12-05, overnight on the owner's
-- standing approval: a 1.0 release basic).
local Crash = require("crash")
local Lang = require("lang")
local Say = require("say")

-- The crash handler run headless in language code, LOVE stood in for.
-- load(path, size) is Say.newFont (nil: it works); draws(text, font) may
-- throw as printf. fn(frame): frame() runs one turn of the screen's loop and
-- returns what it printed, { text, font } (font: "love 18", "fusion 24").
-- The strings are test input, never to ship.
local WORDS = { zh = "错误报告", ja = "エラー報告", ko = "오류 보고" }
local function onScreen(code, load, draws, fn)
    Lang.reset()
    if code ~= "en" then
        Lang.register(code, { lang = code, strings = { ["crash.title"] = WORDS[code], ["crash.quit"] = WORDS[code] } })
    end
    assert(Lang.setLanguage(code))
    local kept = {}
    for _, k in ipairs({ "graphics", "window", "event", "filesystem", "mouse", "joystick", "audio", "timer" }) do kept[k] = love[k] end
    local newFont, say = Say.newFont, print
    local current, log, files = nil, {}, {}
    local function font(kind, size)
        local f = { name = kind .. " " .. size, cjk = kind == "fusion" }
        function f:getHeight() return size end
        function f:getWrap(text, w) return w, { text } end
        function f:hasGlyphs(text) return self.cjk or not Say.isCJK(text) end
        return f
    end
    local nothing = function() end
    love.graphics = {
        isCreated = function() return true end, isActive = function() return true end,
        getDimensions = function() return 1280, 720 end,
        newFont = function(size) return font("love", size) end,
        setFont = function(f) current = f end,
        printf = function(text)
            if draws then draws(text, current) end
            log[#log + 1] = { text = text, font = current.name }
        end,
        reset = nothing, origin = nothing, clear = nothing, setColor = nothing, present = nothing,
    }
    love.window = { isOpen = function() return true end }
    love.event = { pump = nothing, poll = function() return nothing end }
    love.filesystem = { write = function() return true end, getSaveDirectory = function() return "save" end }
    love.mouse, love.joystick, love.audio, love.timer = nil, nil, nil, nil
    Say.newFont = function(path, size)
        files[path] = true
        if load then load(path, size) end
        return font("fusion", size)
    end
    print = nothing                                          -- (the handler prints its trace)
    local ok, err = xpcall(function()
        local loop = Crash.handler(function() return nil end)("boom")
        fn(function()
            log = {}
            loop()
            return log
        end, files)
    end, debug.traceback)
    for _, k in ipairs({ "graphics", "window", "event", "filesystem", "mouse", "joystick", "audio", "timer" }) do love[k] = kept[k] end
    Say.newFont, print = newFont, say
    Lang.reset()
    if not ok then error(err, 0) end
end

-- Every line in LOVE's own fonts, the title in English.
local function plain(t, log, why)
    t.ok(#log > 0, why .. ": the screen is drawn")
    t.eq(log[1].text, "REEF REAPER HIT AN ERROR", why)
    for _, line in ipairs(log) do t.ok(line.font:find("^love "), why .. ": " .. line.font) end
end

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

    -- (W66: it showed English there, and boxes for any CJK in the report.)
    ["in Chinese, Japanese and Korean the crash screen is drawn in the CJK font"] = function(t)
        for code, words in pairs(WORDS) do
            onScreen(code, nil, nil, function(frame, files)
                local log = frame()
                t.eq(log[1].text, words, code .. ": the title in the language")
                t.eq(log[1].font, "fusion 36", code .. ": 30 px to the nearest multiple of 12")
                t.eq(log[2].font, "fusion 24", code)
                t.eq(log[#log].font, "fusion 12", code .. ": the trace too")
                t.ok(log[#log].text:find("boom", 1, true), code .. ": the error is on screen")
                for _, line in ipairs(log) do t.ok(line.font:find("^fusion "), code .. ": " .. line.font) end
                t.ok(files[Say.CJK_FONTS[code]], code .. ": its own file")
            end)
        end
        onScreen("en", nil, nil, function(frame, files)
            plain(t, frame(), "English")
            t.eq(next(files), nil, "no CJK font loaded")
        end)
    end,

    ["a CJK font that fails leaves the crash screen in LOVE's own, in English"] = function(t)
        onScreen("zh", function() error("no such file") end, nil, function(frame)
            plain(t, frame(), "the file will not load")
        end)
        onScreen("zh", function(_, size) if size == 12 then error("half way") end end, nil, function(frame)
            plain(t, frame(), "one size of three fails")
        end)
        local loaded = package.loaded["say"]
        onScreen("zh", nil, nil, function(frame)
            package.loaded["say"] = setmetatable({}, { __index = function() error("say.lua failed to load") end })
            plain(t, frame(), "say.lua is broken")
        end)
        package.loaded["say"] = loaded
        -- loaded, but it throws in use: the frame after is in LOVE's own
        onScreen("zh", nil, function(_, font) if font.cjk then error("bad glyph") end end, function(frame)
            t.eq(#frame(), 0, "the failed frame prints nothing, and the screen goes on")
            plain(t, frame(), "printing fails")
        end)
    end,

    ["the version reads dev, or the build's stamp once archived"] = function(t)
        local v = require("version")
        t.ok(type(v) == "string" and v ~= "", "a version")
        t.ok(not v:find("%$"), "never the raw placeholder")
    end,
}
