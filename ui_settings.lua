-- Reef Reaper -- the settings: applying, loading and saving them and the
-- profile, the settings panel in its tabs with its keys and mouse, erasing
-- progress, and the credits. Split from main.lua (2026-12-05); its
-- functions fill app.ui.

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

-- The profile (save.lua): Cores and records, kept between runs.
function ui.loadProfile()
    local ok, p = pcall(Save.load, love.filesystem)
    ui.profile = ok and p or Save.defaults()
    -- The old shared Workshop carries over to every creature's tree, once.
    local moved = Workshop.migrate(ui.profile, Creatures.ORDER)
    -- Achievements already earned are awarded now and the platform started;
    -- later ones at each save of the profile (achievements.lua).
    local earned = require("achievements").start(ui.profile)
    -- Milestones already reached (before they existed, or since) pay now.
    if #Milestones.claim(ui.profile) > 0 or moved or earned then pcall(Save.write, love.filesystem, ui.profile) end
end

-- Settings: a panel over the title or pause screen, its rows in tabs by
-- purpose (2026-12-05, the owner's list for 1.0; the design library: group
-- by purpose, familiar labels, the current tab always in sight, every input
-- able to reach every part): GAME, VIDEO, AUDIO, CONTROLS, ACCESSIBILITY.
-- Tab and Q/E (PageUp/PageDown; a pad's LB/RB; a click) change the tab, the
-- Collection's own keys for its groups. Each row is ui.SETTING[id]: its
-- label, its help line, value() (the text at its right; nil for a button
-- row, drawn centred), and change(dir) (dir 1: right or Enter; -1: left; it
-- returns "nosave" when it saves nothing or plays its own sound).
local function onOff(v) return v and "ON" or "OFF" end
local function pct(v) return string.format("%d%%", math.floor((v or 1) * 100 + 0.5)) end
ui.SETTING = {
    aimAssist = { label = "DASH AIM ASSIST", help = "Your dash bends a little toward the fish most in line with it.",
        value = function() return onOff(app.settings.aimAssist ~= false) end,
        change = function()
            app.settings.aimAssist = (app.settings.aimAssist == false)
            if app.game then app.game:setAimAssist(app.settings.aimAssist) end
        end },
    tips = { label = "TIPS", help = "A short note the first time each part of the game appears.",
        value = function() return onOff(app.settings.tips ~= false) end,
        change = function()
            app.settings.tips = (app.settings.tips == false)
            if not app.settings.tips then ui.tipNow, ui.tipQueue = nil, {} end
        end },
    credits = { label = "CREDITS", help = "Who made the game, and with what.",
        change = function(dir) if dir == 1 then ui.openCredits() end; return "nosave" end },
    erase = { label = "ERASE PROGRESS",
        help = function()
            -- What the erase did, for a few seconds after (the owner's list: a
            -- confirmation a player sees, not only one with the cheats on).
            local n = ui.eraseNote
            if n and now() - n.t0 < ui.ERASE_NOTE_SECONDS then return Lang.t(n.key) end
            if not ui.settingEnabled("erase") then return "Only from the title screen, between runs." end
            if ui.eraseArmed and now() - ui.eraseArmed < 3 then
                return "All Pearls, unlocks, records and cards found go. Press again."
            end
            return "Start afresh: every Pearl, unlock, record and card found. Asks twice."
        end,
        label2 = function() return (ui.eraseArmed and now() - ui.eraseArmed < 3) and "PRESS AGAIN TO ERASE" or nil end,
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
    fullscreen = { label = "FULLSCREEN",
        help = function()          -- (a pad has no F11)
            return Lang.t(app.lastDevice == "gamepad" and "setting.fullscreen.help_pad" or "setting.fullscreen.help")
        end,
        value = function() return onOff(app.settings.fullscreen) end,
        change = function() app.settings.fullscreen = not app.settings.fullscreen; ui.applyFullscreen() end },
    hudScale = { label = "HUD SCALE", help = "Size of the HUD, footer and in-play messages.",
        value = function() return pct(app.settings.hudScale) end,
        change = function(dir) app.settings.hudScale = Settings.stepScale(app.settings.hudScale, dir) end },
    motion = { label = "MOTION", help = "How much the screen shakes and the cards spring and sway.",
        value = function() return pct(app.settings.motion) end,
        change = function(dir) app.settings.motion = Settings.stepMotion(app.settings.motion, dir) end },
    music = { label = "MUSIC",
        help = function()
            return Settings.musicStyle(app.settings.music) .. (ui.musicPreview and "  (playing now)" or "  (left/right to hear each)")
        end,
        value = function() return Settings.musicName(app.settings.music) end,
        change = function(dir)
            -- The next combat song, previewed (unmuffled) while the panel is open.
            app.settings.music = Settings.stepMusic(app.settings.music, dir)
            Sound.setCombatSong(app.settings.music)
            Sound.restartMusic()
            ui.musicPreview = true
        end },
    musicVol = { label = "MUSIC VOLUME", help = "How loud the music plays.",
        value = function() return pct(app.settings.musicVol) end,
        change = function(dir)
            app.settings.musicVol = Settings.stepVolume(app.settings.musicVol, dir)
            Sound.setVolumes(app.settings.musicVol, app.settings.sfxVol)
        end },
    sfxVol = { label = "EFFECTS VOLUME", help = "How loud every sound effect plays.",
        value = function() return pct(app.settings.sfxVol) end,
        change = function(dir)
            app.settings.sfxVol = Settings.stepVolume(app.settings.sfxVol, dir)
            Sound.setVolumes(app.settings.musicVol, app.settings.sfxVol)
        end },
    rumble = { label = "RUMBLE", help = "Controller: the pad shakes when you are hit, at the Jaw and at big moments.",
        value = function() return onOff(app.settings.rumble ~= false) end,
        change = function()
            app.settings.rumble = (app.settings.rumble == false)
            if app.settings.rumble then rumble(0.5, 0.5, 0.18)         -- (a taste of it, on a pad)
            elseif app.lastPad and app.lastPad:isConnected() then pcall(app.lastPad.setVibration, app.lastPad) end
        end },
    reducedMotion = { label = "REDUCED MOTION", help = "No shake, flashes or camera glide; still menus.",
        value = function() return onOff(app.settings.reducedMotion) end,
        change = function() app.settings.reducedMotion = not app.settings.reducedMotion end },
    reduceFlash = { label = "FLASHES", help = "Reduced: softer screen flashes and slower colour changes.",
        value = function() return app.settings.reduceFlash and "REDUCED" or "FULL" end,
        change = function() app.settings.reduceFlash = not app.settings.reduceFlash end },
    shotContrast = { label = "ENEMY SHOTS", help = "How hard enemy shots stand out: darker rings round them, quieter shots of yours.",
        value = function() return Settings.SHOT_CONTRAST[app.settings.shotContrast or 1] or "STANDARD" end,
        change = function(dir) app.settings.shotContrast = Settings.stepContrast(app.settings.shotContrast, dir) end },
    colourblind = { label = "FAMILY COLOURS",
        help = "COLOURBLIND: the seven families in colours chosen to stay apart with every common colour blindness.",
        value = function() return app.settings.colourblind and "COLOURBLIND" or "STANDARD" end,
        change = function()
            app.settings.colourblind = not app.settings.colourblind
            ui.applyFamilyColours()
        end },
    -- The creature's readability (clarity.lua; 2026-12-05, the owner's
    -- pick), each its own switch, on by default; drawn in code (stand-ins).
    creatureMarker = { label = "CREATURE MARKER", help = "A mint outline on your creature over every effect, and a core over shots too. (A trial look.)",
        value = function() return onOff(app.settings.creatureMarker) end,
        change = function() app.settings.creatureMarker = not app.settings.creatureMarker end },
    fadeOwnFx = { label = "YOUR EFFECTS NEAR YOU", help = "Your own pools, bursts, rings and spores thin out close to your creature. Enemy shots never fade. (A trial look.)",
        value = function() return app.settings.fadeOwnFx and "FADED" or "FULL" end,
        change = function() app.settings.fadeOwnFx = not app.settings.fadeOwnFx end },
    chitinPips = { label = "CHITIN AT YOUR CREATURE", help = "Your chitin layers as pips over your creature: faint, lit by a hit or low chitin. (A trial look.)",
        value = function() return onOff(app.settings.chitinPips) end,
        change = function() app.settings.chitinPips = not app.settings.chitinPips end },
    gameSpeed = { label = "GAME SPEED", help = "The whole game slowed, the swarm and you alike: more time to see and react.",
        value = function() return pct(app.settings.gameSpeed) end,
        change = function(dir) app.settings.gameSpeed = Settings.stepSpeed(app.settings.gameSpeed, dir) end },
    back = { label = "BACK", help = "",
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
    ui.SETTING["key_" .. a] = { label = Controls.KEY_LABELS[a],
        -- (Binding a key needs a keyboard: on a pad the row says so and is dimmed, the Steam Deck audit.)
        help = function()
            if app.lastDevice == "gamepad" then return Lang.t("setting.key.help_pad") end
            return Lang.t(moving and "setting.key.help_move" or "setting.key.help")
        end,
        enabled = function() return app.lastDevice ~= "gamepad" end,
        value = function(id)
            if ui.settingsCapture == id then return "PRESS A KEY" end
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
ui.SETTING.keysReset = { label = "RESET KEYS", help = "Every key back to its first: WASD, Shift, Space, P, I, M.",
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
        help = "What this button does in play (the menus keep their own).",
        value = function() return Controls.PAD_ACTION_NAMES[Controls.padMap[b]] end,
        change = function(dir)
            Controls.stepPadAction(b, dir)
            app.settings.padMap = Controls.padMapText(Controls.padMap)
            ui.footerKey = nil                                     -- (the prompts read the new map)
        end }
end
ui.SETTING.padReset = { label = "RESET BUTTONS", help = "Every button back to its first: A and RB dash, B and LB the Jaw, Y YOUR BODY.",
    change = function(dir)
        if dir ~= 1 then return "nosave" end
        Controls.setPadMap({})
        app.settings.padMap = Controls.padMapText(Controls.padMap)
        ui.footerKey = nil
        ui.saveSettings()
        Sound.play("pickup")
        return "nosave"
    end }

ui.SETTINGS_TABS = {
    { label = "GAME", rows = { "aimAssist", "tips", "credits", "erase", "back" } },
    { label = "VIDEO", rows = { "fullscreen", "hudScale", "motion", "back" } },
    { label = "AUDIO", rows = { "music", "musicVol", "sfxVol", "back" } },
    { label = "KEYBOARD", rows = { "key_up", "key_down", "key_left", "key_right", "key_dash", "key_jaw", "key_pause",
        "key_body", "key_mute", "keysReset", "back" } },
    { label = "CONTROLLER", rows = { "pad_a", "pad_b", "pad_x", "pad_y", "pad_leftshoulder", "pad_rightshoulder",
        "pad_lefttrigger", "pad_righttrigger", "rumble", "padReset", "back" } },
    { label = "ACCESSIBILITY", rows = { "reducedMotion", "reduceFlash", "shotContrast", "colourblind", "gameSpeed",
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

-- The help line under the rows.
function ui.settingHelp(id)
    local S = ui.SETTING[id]
    if not S then return "" end
    if type(S.help) == "function" then return S.help() end
    return S.help or ""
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

-- The tabs' boxes (panel-relative to x, y): { x, y, w, h } each, centred
-- in a row.
function ui.settingsTabRects(x, y)
    local pad, gap = 9, 6
    local total = 0
    for _, tb in ipairs(ui.SETTINGS_TABS) do total = total + fonts.hud:getWidth(tb.label) + 2 * pad end
    total = total + gap * (#ui.SETTINGS_TABS - 1)
    local cx, out = x + (ui.SETTINGS_W - total) / 2, {}
    local th = fonts.hud:getHeight() + 12
    for i, tb in ipairs(ui.SETTINGS_TABS) do
        local tw = fonts.hud:getWidth(tb.label) + 2 * pad
        out[i] = { cx, y + ui.SETTINGS_TABS_Y, tw, th }
        cx = cx + tw + gap
    end
    return out
end

function ui.drawSettingsBody(x, y)
    local w, h = ui.SETTINGS_W, ui.SETTINGS_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading("SETTINGS", x, y + 34, w, AMBER, CORAL, 3)

    -- The tabs: the current one lit, the rest dim.
    love.graphics.setFont(fonts.hud)
    for i, r in ipairs(ui.settingsTabRects(x, y)) do
        local on = i == ui.settingsTab
        ui.button(on and "focus" or "normal", r[1], r[2], r[3], r[4])
        love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.6))
        love.graphics.printf(ui.SETTINGS_TABS[i].label, r[1], r[2] + math.floor((r[4] - fonts.hud:getHeight()) / 2), r[3], "center")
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
        local ty = ry + math.floor((rowH - fonts.hud:getHeight()) / 2)
        love.graphics.setFont(fonts.hud)
        local value = ui.settingValue(id)
        if not value then
            local label = (S.label2 and S.label2()) or S.label
            love.graphics.setColor(tint((S.label2 and S.label2()) and CORAL or IVORY, enabled and 1 or 0.5))
            love.graphics.printf(label, rx, ty, rowW, "center")
        else
            love.graphics.setColor(tint(IVORY, 1))
            love.graphics.print(S.label, rx + 18, ty)
            love.graphics.printf(value, rx, ty, rowW - 46, "right")
            love.graphics.setColor(tint(AMBER, focused and 1 or 0.6))
            love.graphics.print("<", rx + rowW - 46 - fonts.hud:getWidth(value) - 28, ty)
            love.graphics.print(">", rx + rowW - 36, ty)
        end
    end

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.75))
    love.graphics.printf(ui.settingHelp(ui.settingsFocusId()), x + 20, y + h - 112, w - 40, "center")   -- (room for two lines)
    local p = prompts()
    local kb = app.lastDevice ~= "gamepad"
    local back = kb and "ESC" or p.back
    local tabs = kb and "Q/E" or ((p == Controls.PROMPTS.playstation) and "L1/R1" or "LB/RB")
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf("UP/DOWN  CHOOSE   LEFT/RIGHT  CHANGE   " .. tabs .. "  TAB   " .. back .. "  BACK",
        x + 20, y + h - 56, w - 40, "center")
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
        local lx = rx + rowW - 46 - fonts.hud:getWidth(value) - 28    -- (the "<", as drawn)
        if vx >= lx - 10 and vx <= lx + fonts.hud:getWidth("<") + 10 then dir = -1 end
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
    ui.bankedRun, ui.payout = nil, nil
    ui.tipNow, ui.tipQueue = nil, {}
    if app.game then
        app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
        ui.syncUnlocks()
        if not Creatures.unlocked(ui.profile)[app.game.creatureId] then app.game:setCreature(Creatures.ORDER[1]) end
    end
    app.flash = math.max(app.flash, 0.3)
    Sound.play("shieldbreak")
    ui.eraseNote = { key = "setting.erase.done", t0 = now() }
end

-- Credits (the GAME tab's CREDITS; the owner, 2026-12-05: credited as
-- Ulysses Bloom, the studio Ulysses Bloom Studios): a panel over the
-- settings; any key, button or click closes it.
ui.CREDITS = {
    { "REEF REAPER", "big" },
    { "A GAME BY ULYSSES BLOOM", "head" },
    { "ULYSSES BLOOM STUDIOS", "studio" },
    { "" },
    { "MADE WITH", "label" }, { "LOVE, the free 2D game framework (love2d.org), under the zlib licence" },
    { "SOUND EFFECTS", "label" }, { "Kenney's CC0 packs (kenney.nl), processed, and synthesised for the game" },
    { "MUSIC", "label" }, { "Written for the game in Strudel (strudel.cc); the bosses' layers in LMMS (lmms.io)" },
    { "REFERENCE", "label" }, { "Deep-sea photographs in the public domain and under Creative Commons" },
    { "" },
    { "THANK YOU FOR PLAYING", "head" },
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
            local _, lines = font:getWrap(text, width)
            return font:getHeight() * math.max(1, #lines)
        end
        for _, line in ipairs(ui.CREDITS) do
            local text, kind = line[1], line[2]
            if kind == "big" then
                love.graphics.setFont(fonts.big)
                local bh = fonts.big:getHeight()
                ui.heading(text, x, cy + math.floor(bh / 2), w, AMBER, CORAL, 3)
                cy = cy + bh + 34
            elseif kind == "studio" then
                if logo then                                   -- (art job 32: 64 art px, shown 1.5x here)
                    app.sprites:drawScaled(logo, "idle", 1, x + w / 2, cy + 48, 0, 0.5, 1)
                    cy = cy + 104
                end
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(MINT, 1))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + fonts.hud:getHeight() + 8
            elseif kind == "head" then
                love.graphics.setFont(fonts.mid)
                love.graphics.setColor(tint(IVORY, 1))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.mid, text, w) + 6
            elseif kind == "label" then
                love.graphics.setFont(fonts.hud)
                love.graphics.setColor(tint(AMBER, 0.9))
                love.graphics.printf(text, x, cy, w, "center")
                cy = cy + tall(fonts.hud, text, w) + 5      -- (clear of the line under it)
            elseif text == "" then
                cy = cy + 12
            else
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(IVORY, 0.8))
                love.graphics.printf(text, x + 40, cy, w - 80, "center")
                cy = cy + tall(fonts.small, text, w - 80) + 12
            end
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        local p = prompts()
        love.graphics.printf(((app.lastDevice ~= "gamepad") and Lang.t("prompt.any_key") or p.back) .. "  BACK", x, y + h - 40, w, "center")
    end, nil, nil, nil, 0, ui.pop(ui.creditsT0), 0, 0.6)
end

return {}
