-- Reef Reaper -- the settings: applying, loading and saving them and the
-- profile, the settings panel in its tabs with its keys and mouse, erasing
-- progress, and the credits. Split from main.lua (2026-12-05); its
-- functions fill app.ui.

local Say = require("say")
local app = require("app")
local Settings = require("settings")
local Controls = require("controls")
local Sound = require("sound")
local Save = require("save")
local Workshop = require("workshop")
local Creatures = require("creatures")
local Milestones = require("milestones")
local Kit = require("ui_kit")
local Lang = require("lang")
local VIEW_W, VIEW_H, IVORY, MINT, CORAL = app.VIEW_W, app.VIEW_H, app.IVORY, app.MINT, app.CORAL
local AMBER, tint, now, ui, fonts, prompts = app.AMBER, app.tint, app.now, app.ui, app.fonts, app.prompts
local rumble = app.rumble
local drawPanel, drawFocus = Kit.drawPanel, Kit.drawFocus

-- Fullscreen fills the screen's height; windowed, the window is maximized,
-- so it fills the monitor above the taskbar on any screen (the user,
-- 2026-11-29: "scale the window so that it fits the full monitor").
function ui.applyFullscreen()
    pcall(love.window.setFullscreen, app.settings.fullscreen, "desktop")
    if not app.settings.fullscreen then pcall(love.window.maximize) end
end

function ui.loadSettings()
    local ok, text = pcall(love.filesystem.read, Settings.FILE)
    app.settings = Settings.parse(ok and text or nil)
    Controls.applyKeys(Settings.keys(app.settings))
    Controls.setPadMap(Controls.parsePadMap(app.settings.padMap))
    ui.applyFamilyColours()
    if love.keyboard and love.keyboard.getKeyFromScancode then Controls.applyLayout(love.keyboard.getKeyFromScancode) end
    ui.applyFullscreen()
    Sound.setCombatSong(app.settings.music)
    Sound.setVolumes(app.settings.musicVol, app.settings.sfxVol)
end

function ui.saveSettings()
    pcall(love.filesystem.write, Settings.FILE, Settings.serialize(app.settings))
end

-- The game's language at start (after the profile, which starts the
-- platform): the player's choice, else the store's language, else English
-- (settings.lua Settings.firstLanguage; LOVE 11.5 cannot ask the system).
-- A language whose text cannot be drawn (say.lua: a shaped script without
-- its libraries) falls back to English.
function ui.applyLanguage()
    local code = Settings.firstLanguage(app.settings.language, require("platform").language(), require("build").release)
    if not Say.setLanguage(code) then Say.setLanguage(Lang.FALLBACK) end
end

-- A language's name as the LANGUAGE row shows it: in that language.
function ui.languageName(code)
    if code == Lang.PSEUDO then return Lang.t("setting.language.pseudo") end
    local info = Lang.INFO[code]
    return info and Lang.upper(info.native) or tostring(code)
end

-- The profile (save.lua): Cores and records, kept between runs.
function ui.loadProfile()
    local ok, p = pcall(Save.load, love.filesystem)
    ui.profile = ok and p or Save.defaults()
    -- The old shared Workshop carries over to every creature's tree, once.
    local moved = Workshop.migrate(ui.profile, Creatures.ORDER)
    -- Achievements already earned are awarded now and the platform started;
    -- later ones at each save of the profile (achievements.lua).
    local earned = require("achievements").start(ui.profile)
    -- A removed Workshop item's Pearls came back (save.lua): the title says
    -- so (ui.drawSaveNotice), and it is written now, so it says it once.
    local refunded = ui.profile.refunded
    ui.refundNotice = refunded and { key = "notice.refund.acid", n = refunded } or nil
    -- Milestones already reached (before they existed, or since) pay now.
    if #Milestones.claim(ui.profile) > 0 or moved or earned or refunded then pcall(Save.write, love.filesystem, ui.profile) end
end

-- Settings: a panel over the title or pause screen, its rows in tabs by
-- purpose (2026-12-05, the owner's list for 1.0; the design library: group
-- by purpose, familiar labels, the current tab always in sight, every input
-- able to reach every part): GAME, VIDEO, AUDIO, CONTROLS, ACCESSIBILITY.
-- Tab and Q/E (PageUp/PageDown; a pad's LB/RB; a click) change the tab, the
-- Collection's own keys for its groups. Each row is ui.SETTING[id]: its key
-- (its label and help line: lang/en.lua "setting.<key>.label" and ".help";
-- or its own label, and help as a function), value() (the text at its
-- right; nil for a button row, drawn centred), and change(dir) (dir 1: right or Enter; -1: left; it
-- returns "nosave" when it saves nothing or plays its own sound).
local function onOff(v) return Lang.t(v and "setting.value.on" or "setting.value.off") end
local function pct(v) return Lang.t("setting.value.percent", { n = math.floor((v or 1) * 100 + 0.5) }) end
ui.SETTING = {
    -- The game's language (lang/README.md): those the build has, each in
    -- its own name, the pseudo-language too while the F1 cheats are on. It
    -- changes at once: every screen looks its text up as it draws.
    language = { key = "language",
        value = function() return ui.languageName(Lang.current) end,
        change = function(dir)
            local code = Settings.stepLanguage(Lang.current, dir, Settings.languages(ui.dev))
            if code == Lang.current then Sound.play("hit", 0.6); return "nosave" end   -- (only one to choose)
            if not Say.setLanguage(code) then Sound.play("hit", 0.6); return "nosave" end
            app.settings.language = code
            ui.footerKey = nil                                     -- (the footer's words, in the new language)
        end },
    aimAssist = { key = "aim_assist",
        value = function() return onOff(app.settings.aimAssist ~= false) end,
        change = function()
            app.settings.aimAssist = (app.settings.aimAssist == false)
            if app.game then app.game:setAimAssist(app.settings.aimAssist) end
        end },
    tips = { key = "tips",
        value = function() return onOff(app.settings.tips ~= false) end,
        change = function()
            app.settings.tips = (app.settings.tips == false)
            if not app.settings.tips then ui.tipNow, ui.tipQueue = nil, {} end
        end },
    credits = { key = "credits",
        change = function(dir) if dir == 1 then ui.openCredits() end; return "nosave" end },
    erase = { key = "erase",
        help = function()
            -- What the erase did, for a few seconds after (the owner's list: a
            -- confirmation a player sees, not only one with the cheats on).
            local n = ui.eraseNote
            if n and now() - n.t0 < ui.ERASE_NOTE_SECONDS then return Lang.t(n.key) end
            if not ui.settingEnabled("erase") then return Lang.t("setting.erase.help_title_only") end
            if ui.eraseArmed and now() - ui.eraseArmed < 3 then return Lang.t("setting.erase.help_armed") end
            return Lang.t("setting.erase.help")
        end,
        label2 = function() return (ui.eraseArmed and now() - ui.eraseArmed < 3) and Lang.t("setting.erase.again") or nil end,
        enabled = function() return app.game ~= nil and app.game.mode == "title" end,
        change = function(dir)
            if dir ~= 1 then return "nosave" end
            if ui.eraseArmed and now() - ui.eraseArmed < 3 then
                ui.eraseArmed = nil
                ui.eraseProgress()
            else
                ui.eraseArmed = now()                        -- (the first press only asks)
                Sound.play("snipercharge")
            end
            return "nosave"
        end },
    fullscreen = { key = "fullscreen",
        help = function()          -- (a pad has no F11)
            return Lang.t(app.lastDevice == "gamepad" and "setting.fullscreen.help_pad" or "setting.fullscreen.help")
        end,
        value = function() return onOff(app.settings.fullscreen) end,
        change = function() app.settings.fullscreen = not app.settings.fullscreen; ui.applyFullscreen() end },
    hudScale = { key = "hud_scale",
        value = function() return pct(app.settings.hudScale) end,
        change = function(dir) app.settings.hudScale = Settings.stepScale(app.settings.hudScale, dir) end },
    motion = { key = "motion",
        value = function() return pct(app.settings.motion) end,
        change = function(dir) app.settings.motion = Settings.stepMotion(app.settings.motion, dir) end },
    -- The damage numbers over the fish (dmgfeed.lua; W78): none, the big
    -- hits only (the default) or all.
    damageNumbers = { key = "damage_numbers",
        value = function() return Lang.t("setting.value." .. Settings.damageNumbers(app.settings.damageNumbers)) end,
        change = function(dir)
            local was = Settings.damageNumbers(app.settings.damageNumbers)
            local list = Settings.DAMAGE_NUMBERS
            local v = Settings.stepDamageNumbers(was, dir)
            if v == was then v = list[(dir > 0) and 1 or #list] end      -- (Enter at the end: round again)
            app.settings.damageNumbers = v
        end },
    -- The health bars over hit elites, elders, heavies and champions
    -- (fx_damage.lua; the owner, 2026-12-08): on by default.
    fishBars = { key = "fish_bars",
        value = function() return onOff(app.settings.fishBars ~= false) end,
        change = function() app.settings.fishBars = (app.settings.fishBars == false) end },
    -- Frame-time smoothing (frametime.lua; W79): off by default (the owner,
    -- 2026-12-08).
    smoothFrames = { key = "smooth_frames",
        value = function() return onOff(app.settings.smoothFrames == true) end,
        change = function() app.settings.smoothFrames = not (app.settings.smoothFrames == true) end },
    -- Drawing between ticks (interp.lua; W85): on by default.
    smoothMotion = { key = "smooth_motion",
        value = function() return onOff(app.settings.smoothMotion ~= false) end,
        change = function() app.settings.smoothMotion = (app.settings.smoothMotion == false) end },
    music = { key = "music",
        help = function()
            return Lang.t(ui.musicPreview and "setting.music.help_playing" or "setting.music.help",
                { style = Settings.musicStyle(app.settings.music) })
        end,
        value = function() return Settings.musicName(app.settings.music) end,
        change = function(dir)
            -- The next combat song, previewed (unmuffled) while the panel is open.
            app.settings.music = Settings.stepMusic(app.settings.music, dir)
            Sound.setCombatSong(app.settings.music)
            Sound.restartMusic()
            ui.musicPreview = true
        end },
    musicVol = { key = "music_volume",
        value = function() return pct(app.settings.musicVol) end,
        change = function(dir)
            app.settings.musicVol = Settings.stepVolume(app.settings.musicVol, dir)
            Sound.setVolumes(app.settings.musicVol, app.settings.sfxVol)
        end },
    sfxVol = { key = "effects_volume",
        value = function() return pct(app.settings.sfxVol) end,
        change = function(dir)
            app.settings.sfxVol = Settings.stepVolume(app.settings.sfxVol, dir)
            Sound.setVolumes(app.settings.musicVol, app.settings.sfxVol)
        end },
    rumble = { key = "rumble",
        value = function() return onOff(app.settings.rumble ~= false) end,
        change = function()
            app.settings.rumble = (app.settings.rumble == false)
            if app.settings.rumble then rumble(0.5, 0.5, 0.18)         -- (a taste of it, on a pad)
            elseif app.lastPad and app.lastPad:isConnected() then pcall(app.lastPad.setVibration, app.lastPad) end
        end },
    reducedMotion = { key = "reduced_motion",
        value = function() return onOff(app.settings.reducedMotion) end,
        change = function() app.settings.reducedMotion = not app.settings.reducedMotion end },
    reduceFlash = { key = "flashes",
        value = function() return Lang.t(app.settings.reduceFlash and "setting.value.reduced" or "setting.value.full") end,
        change = function() app.settings.reduceFlash = not app.settings.reduceFlash end },
    shotContrast = { key = "enemy_shots",
        value = function() return Lang.t("setting.value." .. (Settings.SHOT_CONTRAST[app.settings.shotContrast or 1] or "standard")) end,
        change = function(dir) app.settings.shotContrast = Settings.stepContrast(app.settings.shotContrast, dir) end },
    colourblind = { key = "family_colours",
        value = function() return Lang.t(app.settings.colourblind and "setting.value.colourblind" or "setting.value.standard") end,
        change = function()
            app.settings.colourblind = not app.settings.colourblind
            ui.applyFamilyColours()
        end },
    -- The creature's readability (clarity.lua; 2026-12-05, the owner's
    -- pick), each its own switch, on by default; drawn in code (stand-ins).
    creatureMarker = { key = "creature_marker",
        value = function() return onOff(app.settings.creatureMarker) end,
        change = function() app.settings.creatureMarker = not app.settings.creatureMarker end },
    fadeOwnFx = { key = "your_effects",
        value = function() return Lang.t(app.settings.fadeOwnFx and "setting.value.faded" or "setting.value.full") end,
        change = function() app.settings.fadeOwnFx = not app.settings.fadeOwnFx end },
    chitinPips = { key = "chitin_pips",
        value = function() return onOff(app.settings.chitinPips) end,
        change = function() app.settings.chitinPips = not app.settings.chitinPips end },
    gameSpeed = { key = "game_speed",
        value = function() return pct(app.settings.gameSpeed) end,
        change = function(dir) app.settings.gameSpeed = Settings.stepSpeed(app.settings.gameSpeed, dir) end },
    back = { key = "back", help = "",
        change = function()
            ui.settingsOpen, ui.musicPreview, ui.eraseArmed = false, false, nil
            Sound.play("pickup")
            return "nosave"
        end },
}
-- Full remapping's rows (2026-12-05, the owner's pick for 1.0): KEYBOARD,
-- every play action's key (Enter, then the new key; Esc keeps it; a key
-- another action holds swaps the two: controls.lua Controls.bind), and
-- CONTROLLER, what each play button does (left/right: the dash, the Jaw,
-- YOUR BODY, nothing; the menus keep their own buttons).
function ui.keysToSettings()
    for _, a in ipairs(Controls.KEY_ACTIONS) do app.settings[Settings.KEY_FIELD[a]] = Controls.keys[a] end
end
for _, a in ipairs(Controls.KEY_ACTIONS) do
    local moving = (a == "up" or a == "down" or a == "left" or a == "right")
    ui.SETTING["key_" .. a] = { label = function() return Controls.actionName(a) end,
        -- (Binding a key needs a keyboard: on a pad the row says so and is dimmed, the Steam Deck audit.)
        help = function()
            if app.lastDevice == "gamepad" then return Lang.t("setting.key.help_pad") end
            return Lang.t(moving and "setting.key.help_move" or "setting.key.help")
        end,
        enabled = function() return app.lastDevice ~= "gamepad" end,
        value = function(id)
            if ui.settingsCapture == id then return Lang.t("setting.value.press_key") end
            return Controls.keyName(Controls.keys[a])
        end,
        change = function(dir, id)
            if dir == 1 then ui.settingsCapture = id end          -- (Enter: the next key pressed is the new one)
            Sound.play("hit", 1.6)
            return "nosave"
        end,
        capture = function(key, scancode)
            if not Controls.bind(a, key, scancode) then return false end
            Controls.applyKeys(Controls.keys)                     -- (the prompts)
            ui.keysToSettings()
            return true
        end }
end
ui.SETTING.keysReset = { key = "reset_keys",
    change = function(dir)
        if dir ~= 1 then return "nosave" end
        Controls.applyKeys({})
        ui.keysToSettings()
        ui.footerKey = nil
        ui.saveSettings()
        Sound.play("pickup")
        return "nosave"
    end }
for _, b in ipairs(Controls.PAD_BUTTONS) do
    ui.SETTING["pad_" .. b] = {
        label = Controls.PAD_NAMES.xbox[b] .. " / " .. Controls.PAD_NAMES.playstation[b],
        help = function() return Lang.t("setting.pad.help") end,
        value = function() return Controls.padActionName(Controls.padMap[b]) end,
        change = function(dir)
            Controls.stepPadAction(b, dir)
            app.settings.padMap = Controls.padMapText(Controls.padMap)
            ui.footerKey = nil                                     -- (the prompts read the new map)
        end }
end
ui.SETTING.padReset = { key = "reset_buttons",
    change = function(dir)
        if dir ~= 1 then return "nosave" end
        Controls.setPadMap({})
        app.settings.padMap = Controls.padMapText(Controls.padMap)
        ui.footerKey = nil
        ui.saveSettings()
        Sound.play("pickup")
        return "nosave"
    end }

-- The tabs: each one's words, lang/en.lua "settings.tab.<key>" (ui.settingsTabLabel).
ui.SETTINGS_TABS = {
    { key = "game", rows = { "language", "aimAssist", "tips", "credits", "erase", "back" } },
    { key = "video", rows = { "fullscreen", "hudScale", "motion", "damageNumbers", "fishBars", "smoothFrames", "smoothMotion", "back" } },
    { key = "audio", rows = { "music", "musicVol", "sfxVol", "back" } },
    { key = "keyboard", rows = { "key_up", "key_down", "key_left", "key_right", "key_dash", "key_jaw", "key_pause",
        "key_body", "key_mute", "keysReset", "back" } },
    { key = "controller", rows = { "pad_a", "pad_b", "pad_x", "pad_y", "pad_leftshoulder", "pad_rightshoulder",
        "pad_lefttrigger", "pad_righttrigger", "rumble", "padReset", "back" } },
    { key = "accessibility", rows = { "reducedMotion", "reduceFlash", "shotContrast", "colourblind", "gameSpeed",
        "creatureMarker", "fadeOwnFx", "chitinPips", "back" } },
}
ui.SETTINGS_W, ui.SETTINGS_H = 960, 688
ui.SETTINGS_PITCH = 34                    -- a row and the gap under it
ui.SETTINGS_TABS_Y, ui.SETTINGS_ROWS_Y = 70, 122          -- (from the panel's top)
ui.settingsTab = 1
ui.PAD_SETTINGS = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
    a = "return", b = "escape", back = "escape", start = "escape", leftshoulder = "pageup", rightshoulder = "pagedown" }

-- The current tab's rows (ids), and the focused row's id.
function ui.settingsRows() return ui.SETTINGS_TABS[ui.settingsTab].rows end
function ui.settingsFocusId() return ui.settingsRows()[ui.settingsFocus] end
function ui.settingEnabled(id)
    local S = ui.SETTING[id]
    return not (S and S.enabled) or S.enabled()
end

-- A row's label: its key's words, or its own (the keys' and buttons' rows).
function ui.settingLabel(id)
    local S = ui.SETTING[id]
    if S.key then return Lang.t("setting." .. S.key .. ".label") end
    if type(S.label) == "function" then return S.label() end
    return S.label
end
function ui.settingsTabLabel(tb) return Lang.t("settings.tab." .. tb.key) end

-- The help line under the rows.
function ui.settingHelp(id)
    local S = ui.SETTING[id]
    if not S then return "" end
    if type(S.help) == "function" then return S.help() end
    if S.help then return S.help end                                  -- (BACK's: none)
    return S.key and Lang.t("setting." .. S.key .. ".help") or ""
end

function ui.openSettings()
    ui.settingsOpen, ui.settingsFocus, ui.musicPreview, ui.eraseArmed = true, 1, false, nil
    ui.settingsT0 = now()
    Sound.play("pickup")
end

-- Another tab (dir 1: the next), the focus at its top.
function ui.settingsTabStep(dir)
    ui.settingsTab = (ui.settingsTab - 1 + dir) % #ui.SETTINGS_TABS + 1
    ui.settingsFocus, ui.settingsCapture, ui.eraseArmed = 1, nil, nil
    Sound.play("hit", 1.6)
end

function ui.settingValue(id)
    local S = ui.SETTING[id]
    return S and S.value and S.value(id) or nil
end

function ui.changeSetting(id, dir)
    local S = ui.SETTING[id]
    if not S or not ui.settingEnabled(id) then Sound.play("hit", 0.6); return end
    if not S.value and dir ~= 1 then return end             -- (a button row: Enter or a click only)
    if S.change(dir, id) == "nosave" then return end
    ui.saveSettings()
    Sound.play("hit", 1.6)
end

-- Rebinding a key row: the next key pressed becomes it, if it may be bound
-- and is not another action's; Esc keeps the old one.
function ui.captureKey(key, scancode)
    local id = ui.settingsCapture
    ui.settingsCapture = nil
    if key == "escape" then Sound.play("hit", 1.6); return end
    local S = ui.SETTING[id]
    if not (S and S.capture and S.capture(key, scancode)) then
        Sound.play("hit", 0.6)                               -- (refused: a low tick)
        return
    end
    ui.footerKey = nil                                         -- (the prompts read the new keys)
    ui.saveSettings()
    Sound.play("pickup")
end

function ui.settingsKey(key)
    local rows = ui.settingsRows()
    local n = #rows
    if key == "up" or key == "w" then
        ui.settingsFocus, ui.eraseArmed = (ui.settingsFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "down" or key == "s" then
        ui.settingsFocus, ui.eraseArmed = ui.settingsFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "tab" or key == "e" or key == "pagedown" then
        ui.settingsTabStep(1)
    elseif key == "q" or key == "pageup" then
        ui.settingsTabStep(-1)
    elseif key == "left" or key == "a" then
        ui.changeSetting(rows[ui.settingsFocus], -1)
    elseif key == "right" or key == "d" then
        ui.changeSetting(rows[ui.settingsFocus], 1)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.changeSetting(rows[ui.settingsFocus], 1)
    elseif key == "escape" or key == "o" or key == "backspace" then
        ui.settingsOpen, ui.musicPreview, ui.eraseArmed = false, false, nil
        Sound.play("pickup")
    end
end

function ui.drawSettings()
    ui.backdrop("pause", 0.93)
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("settings", x, y, w, h, ui.drawSettingsBody, x, y, nil, 0, ui.pop(ui.settingsT0), 0, 0.6)
end

-- The tabs' boxes (panel-relative to x, y): { x, y, w, h, k } each, centred
-- in a row. A translation's longer labels first take the padding and gap in
-- (the strip never runs past the panel), then every label is squeezed by the
-- same k (r[5]) until the row fits.
function ui.settingsTabRects(x, y)
    local avail = ui.SETTINGS_W - 40
    local pad, gap = 9, 6
    local n, text = #ui.SETTINGS_TABS, 0
    local widths = {}
    for i, tb in ipairs(ui.SETTINGS_TABS) do
        widths[i] = Say.width(fonts.hud, ui.settingsTabLabel(tb))
        text = text + widths[i]
    end
    local function total(p, g, k) return text * k + 2 * p * n + g * (n - 1) end
    local k = 1
    if total(pad, gap, 1) > avail then pad, gap = 5, 3 end
    if total(pad, gap, 1) > avail then k = math.max(ui.MIN_FIT, (avail - 2 * pad * n - gap * (n - 1)) / text) end
    local cx, out = x + (ui.SETTINGS_W - total(pad, gap, k)) / 2, {}
    local th = Say.height(fonts.hud) + 12
    for i = 1, n do
        local tw = widths[i] * k + 2 * pad
        out[i] = { cx, y + ui.SETTINGS_TABS_Y, tw, th, k }
        cx = cx + tw + gap
    end
    return out
end

function ui.drawSettingsBody(x, y)
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("settings.title"), x, y + 34, w, AMBER, CORAL, 3)

    -- The tabs: the current one lit, the rest dim.
    love.graphics.setFont(fonts.hud)
    for i, r in ipairs(ui.settingsTabRects(x, y)) do
        local on = i == ui.settingsTab
        ui.button(on and "focus" or "normal", r[1], r[2], r[3], r[4])
        love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.6))
        local label, ly = ui.settingsTabLabel(ui.SETTINGS_TABS[i]), r[2] + math.floor((r[4] - Say.height(fonts.hud)) / 2)
        if r[5] < 1 then
            love.graphics.push()
            love.graphics.translate(r[1] + r[3] / 2, ly + Say.height(fonts.hud) / 2)
            love.graphics.scale(r[5], r[5])
            Say.printf(label, -r[3] / (2 * r[5]), -Say.height(fonts.hud) / 2, r[3] / r[5], "center")
            love.graphics.pop()
        else
            Say.printf(label, r[1], ly, r[3], "center")
        end
    end

    local rowW, rowH = w - 120, ui.SETTINGS_PITCH - 4
    local rx = x + 60
    for i, id in ipairs(ui.settingsRows()) do
        local S = ui.SETTING[id]
        local ry = y + ui.SETTINGS_ROWS_Y + (i - 1) * ui.SETTINGS_PITCH
        local focused = ui.settingsFocus == i
        local enabled = ui.settingEnabled(id)
        ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - Say.height(fonts.hud)) / 2)
        love.graphics.setFont(fonts.hud)
        local value = ui.settingValue(id)
        if not value then
            local label = (S.label2 and S.label2()) or ui.settingLabel(id)
            love.graphics.setColor(tint((S.label2 and S.label2()) and CORAL or IVORY, enabled and 1 or 0.5))
            Say.printf(label, rx, ty, rowW, "center")
        else
            love.graphics.setColor(tint(IVORY, 1))
            Say.print(ui.settingLabel(id), rx + 18, ty)
            Say.printf(value, rx, ty, rowW - 46, "right")
            love.graphics.setColor(tint(AMBER, focused and 1 or 0.6))
            Say.print("<", rx + rowW - 46 - Say.width(fonts.hud, value) - 28, ty)
            Say.print(">", rx + rowW - 36, ty)
        end
    end

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.75))
    Say.printf(ui.settingHelp(ui.settingsFocusId()), x + 20, y + h - 112, w - 40, "center")   -- (room for two lines)
    -- (the device's own controls: a pad's D-pad and shoulders, by its family)
    local p = prompts()
    local kb = app.lastDevice ~= "gamepad"
    local names = Controls.padNamesOf(p)
    local back = kb and Controls.key("esc") or p.back
    local tabs = kb and "Q/E" or names.shoulders
    local choose = kb and Controls.key("up_down") or names.dpad_up_down
    local change = kb and Controls.key("left_right") or names.dpad_left_right
    love.graphics.setColor(tint(IVORY, 0.6))
    ui.fitLines(Lang.t("settings.footer", { choose = choose, change = change, tabs = tabs, back = back }),
        x + 20, y + h - 56, w - 40, 2, "center")
end

-- The mouse in the settings (2026-12-05: the panel was keys and pad only,
-- though a click opens it): a click on a tab opens it; the row under the
-- pointer takes the focus; a click changes it as Enter does, a click on its
-- "<" (or a right-click) steps it back. A click while a key is being bound
-- keeps the old key, as Esc does. Returns "tab", i or "row", i, dir.
function ui.settingsHit(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    for i, r in ipairs(ui.settingsTabRects(x, y)) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "tab", i end
    end
    local rowW, rowH, rx = w - 120, ui.SETTINGS_PITCH - 4, x + 60
    if vx < rx or vx > rx + rowW then return nil end
    local rows = ui.settingsRows()
    local i = math.floor((vy - (y + ui.SETTINGS_ROWS_Y)) / ui.SETTINGS_PITCH) + 1
    if i < 1 or i > #rows then return nil end
    if vy > y + ui.SETTINGS_ROWS_Y + (i - 1) * ui.SETTINGS_PITCH + rowH then return nil end      -- (the gap under a row)
    local dir = 1
    local value = ui.settingValue(rows[i])
    if value then
        local lx = rx + rowW - 46 - Say.width(fonts.hud, value) - 28    -- (the "<", as drawn)
        if vx >= lx - 10 and vx <= lx + Say.width(fonts.hud, "<") + 10 then dir = -1 end
    end
    return "row", i, dir
end

function ui.settingsMouseMoved(mx, my)
    local what, i = ui.settingsHit(mx, my)
    if what == "row" and i ~= ui.settingsFocus and not ui.settingsCapture then
        ui.settingsFocus, ui.eraseArmed = i, nil
        Sound.play("hit", 1.6)
    end
end

function ui.settingsMousePressed(mx, my, button)
    if ui.settingsCapture then
        ui.settingsCapture = nil
        Sound.play("hit", 1.6)
        return
    end
    local what, i, dir = ui.settingsHit(mx, my)
    if not what or (button ~= 1 and button ~= 2) then return end
    if what == "tab" then
        if i ~= ui.settingsTab then ui.settingsTabStep(i - ui.settingsTab) end
        return
    end
    if i ~= ui.settingsFocus then ui.eraseArmed = nil end
    ui.settingsFocus = i
    ui.changeSetting(ui.settingsRows()[i], (button == 2) and -1 or dir)
end

-- Erase progress (the GAME tab's ERASE PROGRESS, asked twice, from the title
-- only; save.lua Save.erase keeps the old profile aside): a fresh profile,
-- and the title set back to its first creature and depth.
ui.ERASE_NOTE_SECONDS = 6
function ui.eraseProgress()
    local ok, p = pcall(Save.erase, love.filesystem, os.date("%Y%m%d-%H%M%S"))
    if not ok or not p then
        Sound.play("hit", 0.6)
        ui.eraseNote = { key = "setting.erase.failed", t0 = now() }
        return
    end
    ui.discardSavedRun()
    ui.profile = p
    ui.refundNotice = nil
    ui.bankedRun, ui.payout = nil, nil
    ui.threatChoices = nil
    ui.tipNow, ui.tipQueue = nil, {}
    if app.game then
        app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
        ui.syncUnlocks()
        if not Creatures.unlocked(ui.profile)[app.game.creatureId] then ui.chooseCreature(Creatures.ORDER[1]) end
    end
    app.flash = math.max(app.flash, 0.3)
    Sound.play("shieldbreak")
    ui.eraseNote = { key = "setting.erase.done", t0 = now() }
end

-- Credits (the GAME tab's CREDITS; the owner, 2026-12-05: credited as
-- Ulysses Bloom, the studio Ulysses Bloom Studios): a panel over the
-- settings; any key, button or click closes it. Each line: its words (key:
-- lang/en.lua; text: the game's and the studio's names, as they are) and
-- its kind.
ui.CREDITS = {
    { text = "REEF REAPER", kind = "big" },
    { key = "credits.by", kind = "head" },
    { text = "ULYSSES BLOOM STUDIOS", kind = "studio" },
    { text = "" },
    { key = "credits.made_with.label", kind = "label" }, { key = "credits.made_with.text" },
    { key = "credits.sound.label", kind = "label" }, { key = "credits.sound.text" },
    { key = "credits.music.label", kind = "label" }, { key = "credits.music.text" },
    { key = "credits.reference.label", kind = "label" }, { key = "credits.reference.text" },
    { text = "" },
    { key = "credits.thanks", kind = "head" },
}
function ui.openCredits()
    ui.creditsOpen, ui.creditsT0 = true, now()
    Sound.play("pickup")
end
function ui.closeCredits()
    ui.creditsOpen = false
    Sound.play("hit", 1.6)
end

function ui.drawCredits()
    ui.backdrop("pause", 0.96)
    local w, h = 760, 690
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("credits", x, y, w, h, function()
        drawPanel(x, y, w, h)
        local cy = y + 28
        local logo = app.sprites and app.sprites:has("studio_logo") and "studio_logo"
        -- (A line's height: its font's, times the lines it wraps to.)
        local function tall(font, text, width)
            local _, lines = Say.wrap(font, text, width)
            return Say.height(font) * math.max(1, #lines)
        end
        for _, line in ipairs(ui.CREDITS) do
            local text, kind = line.key and Lang.t(line.key) or line.text, line.kind
            if kind == "big" then
                love.graphics.setFont(fonts.big)
                local bh = Say.height(fonts.big)
                ui.heading(text, x, cy + math.floor(bh / 2), w, AMBER, CORAL, 3)
                cy = cy + bh + 34
            elseif kind == "studio" then
                if logo then                                   -- (art job 32: 64 art px, shown 1.5x here)
                    app.sprites:drawScaled(logo, "idle", 1, x + w / 2, cy + 48, 0, 0.5, 1)
                    cy = cy + 104
                end
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(MINT, 1))
                Say.printf(text, x, cy, w, "center")
                cy = cy + Say.height(fonts.hud) + 8
            elseif kind == "head" then
                love.graphics.setFont(fonts.mid)
                love.graphics.setColor(tint(IVORY, 1))
                Say.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.mid, text, w) + 6
            elseif kind == "label" then
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(AMBER, 0.9))
                Say.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.hud, text, w) + 5      -- (clear of the line under it)
            elseif text == "" then
                cy = cy + 12
            else
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(IVORY, 0.8))
                Say.printf(text, x + 40, cy, w - 80, "center")
                cy = cy + tall(fonts.small, text, w - 80) + 12
            end
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        local p = prompts()
        Say.printf(Lang.t("prompt.back", { key = (app.lastDevice ~= "gamepad") and Lang.t("prompt.any_key") or p.back }),
            x, y + h - 40, w, "center")
    end, nil, nil, nil, 0, ui.pop(ui.creditsT0), 0, 0.6)
end

return {}
