local Settings = require("settings")

return {
    ["defaults: normal HUD, full motion, windowed"] = function(t)
        local s = Settings.defaults()
        t.eq(s.hudScale, 1); t.eq(s.reducedMotion, false); t.eq(s.fullscreen, false)
    end,

    ["settings survive a save and load"] = function(t)
        local s = { hudScale = 1.5, reducedMotion = true, fullscreen = true }
        local back = Settings.parse(Settings.serialize(s))
        t.eq(back.hudScale, 1.5); t.eq(back.reducedMotion, true); t.eq(back.fullscreen, true)
    end,

    -- (The photosensitivity notice, 1.0 readiness C12: shown once, remembered;
    -- FLASHES stays off until the player turns it on.)
    ["the flashing-lights notice is unseen by default, remembered once seen, and FLASHES stays off"] = function(t)
        local d = Settings.defaults()
        t.eq(d.flashNoticeSeen, false); t.eq(d.reduceFlash, false)
        t.eq(Settings.parse("").flashNoticeSeen, false, "an older file: shown once")
        local back = Settings.parse(Settings.serialize({ hudScale = 1, flashNoticeSeen = true }))
        t.eq(back.flashNoticeSeen, true); t.eq(back.reduceFlash, false)
        t.eq(Settings.parse(Settings.serialize(Settings.defaults())).flashNoticeSeen, false, "unseen stays unseen")
        local on = Settings.parse(Settings.serialize({ hudScale = 1, flashNoticeSeen = true, reduceFlash = true }))
        t.eq(on.reduceFlash, true, "and the player's choice is kept")
    end,

    ["the notice's words name the setting and where it is"] = function(t)
        local Lang = require("lang")
        local body = Lang.t("notice.flash.body")
        t.ok(body:find("FLASHES", 1, true) and body:find("REDUCED", 1, true) and body:find("ACCESSIBILITY", 1, true), body)
        t.ok(Lang.t("notice.flash.title") ~= "notice.flash.title", "a title")
    end,

    -- (Erasing progress tells the player, with the cheats off: the settings
    -- help line says so for a few seconds, rather than a note only F1 shows.)
    ["erasing progress is confirmed to the player, not by a developer note"] = function(t)
        local Lang = require("lang")
        local S = love.filesystem.load("source.lua")()
        local text = S.read("ui_settings.lua")
        local body = text:sub(text:find("function ui.eraseProgress", 1, true), text:find("-- Credits (the GAME tab", 1, true))
        t.ok(not body:find("devNote", 1, true), "no developer note")
        t.ok(body:find('key = "setting.erase.done"', 1, true) and body:find('key = "setting.erase.failed"', 1, true),
            "both the success and the failure are told")
        t.ok(Lang.t("setting.erase.done"):find("ERASED", 1, true), "the words")
        t.ok(Lang.t("setting.erase.failed") ~= "setting.erase.failed", "the failure's words")
    end,

    ["the enemy shots' contrast: standard by default, kept, and stepped within its three"] = function(t)
        t.eq(Settings.defaults().shotContrast, 1)
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1, shotContrast = 3 })).shotContrast, 3)
        t.eq(Settings.parse("shotContrast = 9").shotContrast, 1, "an unknown step is ignored")
        t.eq(Settings.stepContrast(3, 1), 3); t.eq(Settings.stepContrast(1, -1), 1); t.eq(Settings.stepContrast(1, 1), 2)
        t.eq(#Settings.SHOT_CONTRAST, 3)
    end,

    ["the music and effects volumes: full by default, kept, stepped in tens within 0 and 1"] = function(t)
        local d = Settings.defaults()
        t.eq(d.musicVol, 1); t.eq(d.sfxVol, 1)
        local back = Settings.parse(Settings.serialize({ hudScale = 1, musicVol = 0.3, sfxVol = 0 }))
        t.near(back.musicVol, 0.3, 1e-9); t.eq(back.sfxVol, 0)
        t.eq(Settings.parse("musicVol = 3").musicVol, 1, "out of range: ignored")
        t.near(Settings.stepVolume(0.3, 1), 0.4, 1e-9)
        t.eq(Settings.stepVolume(1, 1), 1); t.eq(Settings.stepVolume(0, -1), 0)
    end,

    ["a damaged or foreign file falls back to defaults"] = function(t)
        local s = Settings.parse("hudScale = 7\nreducedMotion = maybe\ngarbage line\nfullscreen=true\r\n")
        t.eq(s.hudScale, 1, "an unknown scale is ignored")
        t.eq(s.reducedMotion, false, "a non-boolean is ignored")
        t.eq(s.fullscreen, true, "good lines still apply, with any spacing and line ending")
        local empty = Settings.parse(nil)
        t.eq(empty.hudScale, 1)
    end,

    ["the HUD scale steps through its sizes and wraps"] = function(t)
        t.eq(Settings.stepScale(1, 1), 1.25)
        t.eq(Settings.stepScale(1.25, 1), 1.5)
        t.eq(Settings.stepScale(1.5, 1), 1, "wraps to the smallest")
        t.eq(Settings.stepScale(1, -1), 1.5, "and backwards to the largest")
    end,

    -- The combat song (the user compares several, 2026-11-29).
    ["the combat song is saved, cycles through every song, and falls back"] = function(t)
        t.eq(Settings.defaults().music, Settings.MUSIC[1].id, "the first song by default")
        local back = Settings.parse(Settings.serialize({ hudScale = 1, music = "lumen" }))
        t.eq(back.music, "lumen", "survives a save and load")
        t.eq(Settings.parse("music = nosuchsong\n").music, Settings.MUSIC[1].id, "an unknown song is ignored")
        local seen, id = {}, Settings.MUSIC[1].id
        for _ = 1, #Settings.MUSIC do
            seen[id] = true
            id = Settings.stepMusic(id, 1)
        end
        t.eq(id, Settings.MUSIC[1].id, "wraps round")
        for _, m in ipairs(Settings.MUSIC) do t.ok(seen[m.id], "visits " .. m.id) end
        t.eq(Settings.stepMusic(Settings.MUSIC[1].id, -1), Settings.MUSIC[#Settings.MUSIC].id, "and backwards")
        t.ok(#Settings.musicName("neon") > 0 and #Settings.musicStyle("neon") > 0, "each has a name and a style")
    end,

    -- Dash aim assist (the user, 2026-11-29): on by default, saved, and
    -- read back; anything but true or false keeps it on.
    ["dash aim assist is on by default and round-trips"] = function(t)
        t.eq(Settings.defaults().aimAssist, true)
        local back = Settings.parse(Settings.serialize({ hudScale = 1, aimAssist = false }))
        t.eq(back.aimAssist, false)
        t.eq(Settings.parse("aimAssist = maybe\n").aimAssist, true)
        t.eq(Settings.parse("hudScale = 1\n").aimAssist, true, "an older file: on")
    end,

    -- The motion scale and reduced flashes (the visual polish plan F20).
    ["the motion scale steps 0-100% and round-trips; reduced flashes too"] = function(t)
        local d = Settings.defaults()
        t.eq(d.motion, 1); t.eq(d.reduceFlash, false)
        t.eq(Settings.stepMotion(1, -1), 0.75)
        t.eq(Settings.stepMotion(0, -1), 0, "stops at none")
        t.eq(Settings.stepMotion(1, 1), 1, "stops at full")
        local back = Settings.parse(Settings.serialize({ hudScale = 1, motion = 0.25, reduceFlash = true }))
        t.eq(back.motion, 0.25); t.eq(back.reduceFlash, true)
        t.eq(Settings.parse("motion = 0.3\n").motion, 1, "not a step: the default")
        t.eq(Settings.parse("hudScale = 1\n").motion, 1, "an older file: full motion")
    end,

    ["the pad's rumble: on by default, and kept off once turned off"] = function(t)
        t.eq(Settings.defaults().rumble, true)
        local s = Settings.defaults()
        s.rumble = false
        t.eq(Settings.parse(Settings.serialize(s)).rumble, false)
        t.eq(Settings.parse("hudScale = 1\n").rumble, true, "an older file: on")
        t.eq(Settings.parse("rumble = maybe\n").rumble, true, "a bad value: on")
    end,

    ["the game's pace: full by default, slowed in tens to half, kept"] = function(t)
        t.eq(Settings.defaults().gameSpeed, 1)
        t.eq(Settings.stepSpeed(1, -1), 0.9, "slower")
        t.eq(Settings.stepSpeed(1, 1), 1, "never past full")
        t.eq(Settings.stepSpeed(0.5, -1), 0.5, "never past half")
        local s = Settings.defaults()
        s.gameSpeed = 0.7
        t.eq(Settings.parse(Settings.serialize(s)).gameSpeed, 0.7)
        t.eq(Settings.parse("gameSpeed = 0.33" .. string.char(10)).gameSpeed, 1, "not a step: full")
        t.eq(Settings.parse("hudScale = 1" .. string.char(10)).gameSpeed, 1, "an older file: full")
    end,

    ["every key binding and the pad's map are kept; an older file's swap carries over"] = function(t)
        local Controls = require("controls")
        local s = Settings.defaults()
        t.eq(s.keyUp, "@w"); t.eq(s.keyPause, "p"); t.eq(s.padMap, Controls.padMapText(Controls.PAD_DEFAULT))
        s.keyUp, s.keyBody, s.keyPause, s.keyDash = "i", "@w", "k", "j"
        s.padMap = Controls.padMapText({ x = "dash", a = "none" })
        local back = Settings.parse(Settings.serialize(s))
        t.eq(back.keyUp, "i"); t.eq(back.keyBody, "@w"); t.eq(back.keyPause, "k"); t.eq(back.keyDash, "j")
        t.eq(Controls.parsePadMap(back.padMap).x, "dash")
        t.eq(Controls.parsePadMap(back.padMap).a, "none")
        t.eq(Settings.parse("keyUp = escape").keyUp, "@w", "a fixed key: its default")
        t.eq(Settings.parse("keyDash = w").keyDash, "shift", "the dash never takes a moving letter")
        local old = Settings.parse("padSwap = true")
        t.eq(old.padMap, Controls.padMapText(Controls.PAD_SWAPPED), "an older file's swap")
        t.eq(Settings.keys(back).up, "i")
    end,

    ["the colour-blind family colours: off by default, kept"] = function(t)
        t.eq(Settings.defaults().colourblind, false)
        local s = Settings.defaults()
        s.colourblind = true
        t.eq(Settings.parse(Settings.serialize(s)).colourblind, true)
    end,

    -- (The panel and the credits are drawn only in the game: these read
    -- ui_settings.lua for the keys its rows, tabs and credits name.)
    ["every settings row, tab, value and credits line has its words in English"] = function(t)
        local Lang = require("lang")
        local S = love.filesystem.load("source.lua")()
        local text = S.read("ui_settings.lua")
        local rows, n = text:sub(text:find("ui.SETTING = {", 1, true), text:find("ui.SETTINGS_W", 1, true)), 0
        for key in rows:gmatch('key = "([%w_]+)"') do
            n = n + 1
            local label = (key:find("^[a-z]+$") and rows:find('{ key = "' .. key .. '", rows', 1, true))
                and ("settings.tab." .. key) or ("setting." .. key .. ".label")
            t.ok(Lang.has(label), label)
        end
        t.ok(n >= 28, "the rows and tabs: " .. n)
        for key in text:gmatch('Lang%.t%("([%w_.]+)"') do
            if not key:find("%.$") then t.ok(Lang.has(key), key) end          -- (a key built from parts: below)
        end
        for key in text:gmatch('key = "(credits%.[%w_.]+)"') do t.ok(Lang.has(key), key) end
        for _, step in ipairs(Settings.SHOT_CONTRAST) do t.ok(Lang.has("setting.value." .. step), step) end
        for _, m in ipairs(Settings.MUSIC) do
            t.ok(Lang.has("music." .. m.id .. ".name") and Lang.has("music." .. m.id .. ".style"), m.id)
        end
    end,

    -- (The language menu, localisation L3: the settings' LANGUAGE row and its
    -- saved choice.)
    ["the language is kept as chosen, auto until then, and an older file has none"] = function(t)
        local Lang = require("lang")
        t.eq(Settings.defaults().language, nil)
        t.eq(Settings.parse("hudScale = 1\n").language, nil, "an older file")
        t.ok(Settings.serialize(Settings.defaults()):find("\nlanguage = auto\n", 1, true), "auto until chosen")
        t.eq(Settings.parse(Settings.serialize(Settings.defaults())).language, nil)
        for _, code in ipairs({ "en", "de", "zh", Lang.PSEUDO }) do
            local s = Settings.defaults()
            s.language = code
            t.eq(Settings.parse(Settings.serialize(s)).language, code, code)
        end
        t.eq(Settings.parse("language = tlh\n").language, nil, "a code no language has")
        local s = Settings.defaults()
        s.language = "tlh"
        t.ok(Settings.serialize(s):find("\nlanguage = auto\n", 1, true), "never written")
        t.eq(Settings.parse("language = en\nhudScale = 1.5\n").hudScale, 1.5, "the rest still read")
    end,

    ["the LANGUAGE row offers the languages the build has, the pseudo-language only with the cheats on"] = function(t)
        local Lang = require("lang")
        local plain, cheats = Settings.languages(false), Settings.languages(true)
        t.eq(plain[1], "en", "English first")
        for _, code in ipairs(plain) do t.ok(Lang.data(code), code .. " has its file") end
        t.eq(#cheats, #plain + 1)
        t.eq(cheats[#cheats], Lang.PSEUDO)
        for _, code in ipairs(plain) do t.ok(code ~= Lang.PSEUDO) end
        -- Stepping wraps round, and from a language not offered starts at an end.
        local list = { "en", "de", "fr" }
        t.eq(Settings.stepLanguage("en", 1, list), "de")
        t.eq(Settings.stepLanguage("fr", 1, list), "en")
        t.eq(Settings.stepLanguage("en", -1, list), "fr")
        t.eq(Settings.stepLanguage(Lang.PSEUDO, 1, list), "en")
        t.eq(Settings.stepLanguage(Lang.PSEUDO, -1, list), "fr")
        t.eq(Settings.stepLanguage("en", 1, { "en" }), "en", "only one: it stays")
    end,

    ["the first language: the saved choice, else the store's, else English"] = function(t)
        local Lang = require("lang")
        t.eq(Lang.fromSteam("english"), "en")
        t.eq(Lang.fromSteam("latam"), "es", "both of Steam's Spanish")
        t.eq(Lang.fromSteam("spanish"), "es")
        t.eq(Lang.fromSteam("schinese"), "zh")
        t.eq(Lang.fromSteam("klingon"), nil)
        t.eq(Settings.firstLanguage(nil, nil, false), "en", "no choice, no store")
        t.eq(Settings.firstLanguage("en", "german", false), "en", "the choice over the store")
        t.eq(Settings.firstLanguage(Lang.PSEUDO, nil, false), Lang.PSEUDO, "the pseudo-language, in development")
        t.eq(Settings.firstLanguage(Lang.PSEUDO, nil, true), "en", "never in a store release")
        local ok, err = pcall(function()
            t.eq(Settings.firstLanguage("de", nil, false), Lang.data("de") and "de" or "en", "a language the build lacks")
            Lang.register("de", { lang = "de", strings = {} })
            t.eq(Settings.firstLanguage(nil, "german", true), "de", "the store's, when the build has it")
            t.eq(Settings.firstLanguage("de", "english", true), "de")
            t.eq(Settings.firstLanguage(nil, "klingon", true), "en")
        end)
        Lang.reset()
        if not ok then error(err, 0) end
    end,

    ["the LANGUAGE row heads the GAME tab and changes the language through say.lua"] = function(t)
        local S = love.filesystem.load("source.lua")()
        local text = S.read("ui_settings.lua")
        t.ok(text:find('{ key = "game", rows = { "language",', 1, true), "first in GAME")
        local row = text:sub(text:find("    language = { key = \"language\"", 1, true), text:find("    aimAssist = {", 1, true))
        t.ok(row:find("Say.setLanguage(code)", 1, true), "Say.setLanguage, by that name (the release gate)")
        t.ok(row:find("Settings.languages(ui.dev)", 1, true), "the pseudo-language with the F1 cheats")
        t.ok(row:find("app.settings.language = code", 1, true), "saved")
        t.ok(not text:find("Text.setLanguage", 1, true) and not text:find("Lang.setLanguage", 1, true), "only through say.lua")
        local main = S.read("main.lua")
        local profile, lang = main:find("ui.loadProfile()", 1, true), main:find("ui.applyLanguage()", 1, true)
        t.ok(profile and lang and profile < lang, "at start, after the profile starts the platform")
    end,

    -- (W66: the label was kept from the first title drawn until a restart.)
    ["the build label follows a change of language on the LANGUAGE row"] = function(t)
        local Lang, Say, app = require("lang"), require("say"), require("app")
        require("ui_kit"); require("ui_settings")
        local drawFooter = require("ui_hud").drawFooter
        local ui = app.ui
        local graphics, getInfo = love.graphics, love.filesystem.getInfo
        local kept = { small = app.fonts.small, pixel = app.fonts.pixel, menu = ui.menu, collection = ui.collection,
            dev = ui.dev, settingsOpen = ui.settingsOpen, language = app.settings.language }
        local font = { getWidth = function() return 10 end, getHeight = function() return 21 end,
            setLineHeight = function() end }
        local printed = {}
        local nothing = function() end
        love.graphics = { push = nothing, pop = nothing, translate = nothing, scale = nothing, setColor = nothing,
            rectangle = nothing, setFont = nothing, getFont = function() return font end,
            newFont = function() return setmetatable({ setFilter = nothing }, { __index = font }) end,
            print = function(text) printed[#printed + 1] = text end, printf = nothing }
        love.filesystem.getInfo = function() return {} end       -- (the tests' folder has no assets/)
        local ok, err = xpcall(function()
            Lang.reset()
            Lang.register("zh", { lang = "zh", strings = { ["hud.build"] = "版本 {version}" } })
            app.fonts.small, app.fonts.pixel = font, true
            ui.menu, ui.collection, ui.dev, ui.settingsOpen = "main", { open = false }, true, true
            ui.footerKey, ui.buildText = nil, nil
            local state = { mode = "title", creatureId = "spitfin" }
            local function label()
                printed = {}
                drawFooter(state)
                return printed[#printed]
            end
            local version = tostring(require("version")):upper()
            t.eq(label(), "BUILD " .. version)
            local seen = {}
            for _ = 1, #Settings.languages(true) do
                ui.SETTING.language.change(1)
                t.eq(label(), Lang.t("hud.build", { version = version }), "after the change to " .. Lang.current)
                seen[Lang.current] = label()
            end
            t.eq(seen.zh, "版本 " .. version, "Chinese was one of them")
            t.eq(seen.en, "BUILD " .. version, "and back to English")
        end, debug.traceback)
        love.graphics, love.filesystem.getInfo = graphics, getInfo
        app.fonts.small, app.fonts.pixel = kept.small, kept.pixel
        ui.menu, ui.collection, ui.dev, ui.settingsOpen = kept.menu, kept.collection, kept.dev, kept.settingsOpen
        app.settings.language = kept.language
        ui.footerKey, ui.buildText = nil, nil
        Say.forgetFonts()
        Say.setLanguage("en")
        Lang.reset()
        if not ok then error(err, 0) end
    end,
}
