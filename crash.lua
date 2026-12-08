-- Reef Reaper -- the crash screen and its report (2026-12-05, overnight on
-- the owner's standing approval: a 1.0 release basic; until now an error
-- showed LOVE's own blue screen and kept nothing).
--
-- When the game hits an error it writes a report to the save folder
-- (crash-<date>-<time>.txt: the build, the date, the system, what the run was
-- doing, the error and where) and shows it, in the game's colours, with the
-- keys to copy it, open its folder, or quit. main.lua installs it:
--   love.errorhandler = Crash.handler(function() return game end)
-- (The screen walk and the benchmark put their own handler back after
-- loading the game.) Crash.report and Crash.about are pure; tests/test_crash.lua.

local Crash = {}

-- What a run was doing, as the report's lines, in order.
Crash.FIELDS = {
    { "mode", "Screen" }, { "wave", "Wave" }, { "creatureId", "Creature" }, { "threat", "Difficulty" },
    { "runSeed", "Seed" }, { "endless", "Endless" },
}

-- What game (game.lua state) was doing, read with care: the error may have
-- left any of it broken. Missing or odd fields are left out.
function Crash.about(game)
    local out = {}
    if type(game) ~= "table" then return out end
    for _, f in ipairs(Crash.FIELDS) do
        local ok, v = pcall(function() return game[f[1]] end)
        local t = type(v)
        if ok and (t == "string" or t == "number" or t == "boolean") then out[f[1]] = v end
    end
    local ok, id = pcall(function() return game.boss and (game.boss.id or game.boss.kind) end)
    if ok and type(id) == "string" then out.boss = id end
    return out
end

-- The traceback, without LOVE's own frames and tabs.
function Crash.cleanTrace(trace)
    local out = {}
    for line in (tostring(trace or "") .. "\n"):gmatch("(.-)\n") do
        if line ~= "" and not line:match("boot%.lua") and not line:match('^%s*%[love "')
            and not line:match("^%s*%[C%]: in function 'xpcall'") then
            out[#out + 1] = (line:gsub("\t", "  "):gsub("%[string \"(.-)\"%]", "%1"))
        end
    end
    return table.concat(out, "\n")
end

-- The report's text. info: version, date, os, and Crash.about's fields.
function Crash.report(msg, trace, info)
    info = info or {}
    local lines = { "REEF REAPER CRASH REPORT", "" }
    local function add(label, v) if v ~= nil and v ~= "" then lines[#lines + 1] = label .. ": " .. tostring(v) end end
    add("Version", info.version)
    add("Date", info.date)
    add("System", info.os)
    for _, f in ipairs(Crash.FIELDS) do add(f[2], info[f[1]]) end
    add("Boss", info.boss)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Error: " .. tostring(msg)
    lines[#lines + 1] = ""
    lines[#lines + 1] = Crash.cleanTrace(trace)
    return table.concat(lines, "\n") .. "\n"
end

-- The screen's own words (lang/en.lua "crash.*"), in the game's language when
-- lang.lua can be read and the screen's font (Crash.fonts) can draw every
-- letter of the translation; otherwise the English written here. The screen
-- must work even when lang/ failed to load, so nothing here may depend on it.
-- The report itself (Crash.report) stays English: it goes to the developer.
local ENGLISH = {
    title = "REEF REAPER HIT AN ERROR",
    saved = "A report was saved to:",
    send = "Sending it, with a word on what you were doing, helps get it fixed.",
    not_saved = "The report could not be saved. Copy it with {key}.",
    copied = "The report is copied.",
    copy = "COPY THE REPORT",
    open = "OPEN ITS FOLDER",
    quit = "QUIT",
}
local function fill(text, vars)
    return (text:gsub("{(%w+)}", function(k) return vars and vars[k] ~= nil and tostring(vars[k]) or nil end))
end
-- font: the font the words will be drawn in (nil: not checked).
function Crash.words(id, vars, font)
    local ok, text = pcall(function()
        local Lang = require("lang")
        local t = Lang.t("crash." .. id, vars)
        if type(t) ~= "string" or t == "" or t == "crash." .. id then return nil end
        if font and font.hasGlyphs and not font:hasGlyphs(t) then return nil end
        return t
    end)
    if ok and text then return text end
    return fill(ENGLISH[id] or id, vars)
end

-- The screen's three fonts, their sizes on a 1280x720 window. Chinese,
-- Japanese and Korean are in none of LOVE's own: in those languages they are
-- Fusion Pixel, by say.lua's files and loader (W66, the owner's pick). say.lua
-- is read only here and only under pcall, and any failure means LOVE's fonts,
-- with which Crash.words shows English.
local SIZES = { big = 30, body = 18, small = 13 }

-- Fusion Pixel's file for the language in use, or nil: the language needs no
-- CJK letters, or lang.lua or say.lua cannot be read.
function Crash.cjkFile()
    local ok, file = pcall(function() return require("say").CJK_FONTS[require("lang").current] end)
    return ok and type(file) == "string" and file or nil
end

-- The fonts at scale k: Fusion Pixel from file, each at the whole multiple of
-- its 12 px nearest the size; LOVE's own when file is nil or any one of the
-- three will not load.
function Crash.fonts(k, file)
    if file then
        local ok, fonts = pcall(function()
            local Say, out = require("say"), {}
            for name, size in pairs(SIZES) do
                out[name] = Say.newFont(file, 12 * math.max(1, math.floor(size * k / 12 + 0.5)))
            end
            return out
        end)
        if ok then return fonts end
    end
    local out = {}
    for name, size in pairs(SIZES) do out[name] = love.graphics.newFont(math.floor(size * k)) end
    return out
end

-- Text a font can draw: invalid UTF-8 dropped (LOVE's printf would throw).
local function sanitize(s)
    local ok, utf8 = pcall(require, "utf8")
    if not ok then return (s:gsub("[\128-\255]", "?")) end
    local out = {}
    for ch in s:gmatch(utf8.charpattern) do out[#out + 1] = ch end
    return table.concat(out)
end

-- The two lines of keys the screen shows, the device in use first (the Steam
-- Deck audit: it led with the keyboard's on a pad). device: "keyboard" or
-- "pad"; family: "xbox" or "playstation" (the pad's own button names; the
-- keys' and buttons' names stay as written). Returns the lead line and the
-- other. The words come from Crash.words: English when lang.lua cannot be read.
function Crash.prompts(device, family, font)
    local copy, open, quit = Crash.words("copy", nil, font), Crash.words("open", nil, font), Crash.words("quit", nil, font)
    local kb = "C  " .. copy .. "      O  " .. open .. "      ESC  " .. quit
    local n = (family == "playstation") and { "CROSS", "TRIANGLE", "CIRCLE" } or { "A", "Y", "B" }
    local pad = n[1] .. "  " .. copy .. "      " .. n[2] .. "  " .. open .. "      " .. n[3] .. "  " .. quit
    if device == "pad" then return pad, kb end
    return kb, pad
end

-- A pad's button names by its own name (controls.lua Controls.family, when it
-- can be read; else Xbox's).
local function padFamily(joystick)
    local ok, family = pcall(function() return require("controls").family(joystick:getName()) end)
    return ok and family or "xbox"
end

-- The handler for love.errorhandler; getGame returns the game (or nil).
function Crash.handler(getGame)
    return function(msg)
        msg = tostring(msg)
        local trace = debug.traceback("Error: " .. msg, 2)
        print(trace)
        if not (love.window and love.graphics and love.event) then return end

        -- Gather and save the report before touching anything else.
        local info = {}
        pcall(function() info = Crash.about(getGame and getGame() or nil) end)
        pcall(function() info.version = require("version") end)
        info.date = os.date("%Y-%m-%d %H:%M:%S")
        pcall(function() info.os = love.system.getOS() end)
        local report = Crash.report(msg, debug.traceback("", 2), info)
        local name = "crash-" .. os.date("%Y%m%d-%H%M%S") .. ".txt"
        local saved = false
        pcall(function() saved = love.filesystem.write(name, report) and true or false end)
        local folder = ""
        pcall(function() folder = love.filesystem.getSaveDirectory() end)

        -- Back to a plain state: the mouse free, the rumble and the sound off.
        if not love.graphics.isCreated() or not love.window.isOpen() then
            local ok, open = pcall(love.window.setMode, 1280, 720)
            if not ok or not open then return end
        end
        if love.mouse then
            pcall(function()
                love.mouse.setVisible(true); love.mouse.setGrabbed(false); love.mouse.setRelativeMode(false)
                if love.mouse.isCursorSupported() then love.mouse.setCursor() end
            end)
        end
        if love.joystick then
            pcall(function() for _, j in ipairs(love.joystick.getJoysticks()) do j:setVibration() end end)
        end
        if love.audio then pcall(love.audio.stop) end
        love.graphics.reset()

        local NAVY, IVORY = { 0.02, 0.05, 0.10 }, { 0.929, 0.941, 0.875 }
        local MINT, CORAL, DIM = { 0.502, 0.878, 0.635 }, { 1.0, 0.518, 0.486 }, { 0.6, 0.64, 0.7 }
        local fontsAt, fonts = nil, nil
        local cjk = Crash.cjkFile()                          -- (nil: LOVE's own fonts)
        -- The device in use: a pad if one is connected (the Deck's always is), then
        -- whichever was pressed last.
        local device, family = "keyboard", "xbox"
        if love.joystick then
            pcall(function()
                for _, j in ipairs(love.joystick.getJoysticks()) do
                    if j:isGamepad() then device, family = "pad", padFamily(j); break end
                end
            end)
        end
        local note = nil                                    -- "COPIED", after a copy
        local where = saved and (folder .. "/" .. name) or nil
        local detail = sanitize(Crash.cleanTrace(trace))     -- (it opens with "Error: " and the message)

        local function copy()
            if love.system then pcall(love.system.setClipboardText, report); note = Crash.words("copied", nil, fonts and fonts.body) end
        end
        local function openFolder()
            if love.system and folder ~= "" then pcall(love.system.openURL, "file:///" .. folder) end
        end

        local function paint()
            local W, H = love.graphics.getDimensions()
            local k = math.max(0.6, math.min(W / 1280, H / 720))
            if fontsAt ~= k then
                fontsAt = k
                fonts = Crash.fonts(k, cjk)
            end
            local x, w = math.floor(70 * k), W - math.floor(140 * k)
            love.graphics.origin()                         -- (an error mid-draw can leave a scale or offset)
            love.graphics.clear(NAVY)
            local y = math.floor(56 * k)
            local function line(font, col, text)
                love.graphics.setFont(font); love.graphics.setColor(col)
                love.graphics.printf(text, x, y, w)
                local _, wrapped = font:getWrap(text, w)
                y = y + font:getHeight() * math.max(1, #wrapped) + math.floor(10 * k)
            end
            line(fonts.big, CORAL, Crash.words("title", nil, fonts.big))
            if where then
                line(fonts.body, IVORY, Crash.words("saved", nil, fonts.body))
                line(fonts.body, MINT, sanitize(where))
                line(fonts.body, DIM, Crash.words("send", nil, fonts.body))
            else
                line(fonts.body, IVORY, Crash.words("not_saved", { key = "C" }, fonts.body))
            end
            local lead, other = Crash.prompts(device, family, fonts.small)
            line(fonts.body, IVORY, lead)
            line(fonts.small, DIM, other)
            if note then line(fonts.body, MINT, note) end
            y = y + math.floor(8 * k)
            love.graphics.setFont(fonts.small); love.graphics.setColor(DIM)
            love.graphics.printf(detail, x, y, w)
            love.graphics.present()
        end

        local function draw()
            if not love.graphics.isActive() then return end
            -- A failure here would end the screen with it. If Fusion Pixel
            -- loaded but cannot be used, the next frame is in LOVE's own fonts.
            local ok, why = pcall(paint)
            if not ok then
                print("crash screen: " .. tostring(why))
                cjk, fontsAt = nil, nil
            end
        end

        return function()
            love.event.pump()
            for e, a, b in love.event.poll() do
                if e == "quit" then return 1
                elseif e == "keypressed" then
                    device = "keyboard"
                    if a == "escape" then return 1
                    elseif a == "c" then copy()
                    elseif a == "o" then openFolder() end
                elseif e == "gamepadpressed" then
                    device, family = "pad", padFamily(a)
                    if b == "b" or b == "back" then return 1
                    elseif b == "a" then copy()
                    elseif b == "y" then openFolder() end
                end
            end
            draw()
            if love.timer then love.timer.sleep(0.1) end
        end
    end
end

return Crash
