-- Reef Reaper -- input: the held keys and the move they make, the pads
-- (their sticks and triggers, joining and leaving), the mouse's target,
-- hover, wheel and clicks, and the key and button presses each screen
-- takes. It sets LOVE's input callbacks. Split from main.lua (2026-12-05).

local Controls = require("controls")
local app = require("app")
local Sound = require("sound")
local Creatures = require("creatures")
local Game = require("game")
local CardsUI = require("ui_cards")
local now, ui, SH, useGamepad = app.now, app.ui, app.SH, app.useGamepad
local draftKey = CardsUI.draftKey

-- Input: one slot per physical key, so releasing one of two keys bound to the
-- same direction never cancels the other one, which may still be held.
local KEY_SLOT = {
    left = "leftArrow", a = "leftA",
    right = "rightArrow", d = "rightD",
    up = "upArrow", w = "upW",
    down = "downArrow", s = "downS",
}
local keys = {}
local input = { moveX = 0, moveY = 0, dash = false, bomb = false }
-- Dash and Bomb fire once per key press; a press waits here until a
-- simulation tick consumes it.
local pending = { dash = false, bomb = false }

local triggerHeld = {}          -- [joystick id] = { rt = bool, lt = bool }

local function releaseAllKeys()
    for _, slot in pairs(KEY_SLOT) do keys[slot] = false end
    pending.dash, pending.bomb = false, false
end

local function axis(neg, pos)
    if neg and not pos then return -1 end
    if pos and not neg then return 1 end
    return 0
end

-- Reads every connected gamepad: returns the strongest movement (D-pad
-- first, then left stick) and turns trigger pulls into Dash/Bomb presses.
local function pollGamepads()
    if not love.joystick then return 0, 0 end
    local bx, by, best = 0, 0, 0
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local x = axis(js:isGamepadDown("dpleft"), js:isGamepadDown("dpright"))
            local y = axis(js:isGamepadDown("dpup"), js:isGamepadDown("dpdown"))
            if x == 0 and y == 0 then
                x, y = Controls.stick(js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty"))
            end
            local m = x * x + y * y
            if m > best then bx, by, best = x, y, m end
            if m > 0 then useGamepad(js) end

            local id = js:getID()
            local held = triggerHeld[id] or {}
            triggerHeld[id] = held
            local rt = js:getGamepadAxis("triggerright") > Controls.TRIGGER_PRESS
            local lt = js:getGamepadAxis("triggerleft") > Controls.TRIGGER_PRESS
            local d, b, body = Controls.triggerActions(rt and not held.rt, lt and not held.lt)   -- (the pad's map)
            if d then pending.dash = true; useGamepad(js) end
            if b then pending.bomb = true; useGamepad(js) end
            if body then pending.body = true; useGamepad(js) end      -- (opened in love.update)
            held.rt, held.lt = rt, lt
        end
    end
    return bx, by
end

-- The summary's buttons take the mouse: hovering focuses, a left click
-- presses (after the same SUMMARY_LOCK as the keys).
-- Hovering focuses, a left click presses: the summary, the main and pause
-- menus, the creature screen's corner buttons and the collection.
function ui.mouseTarget(mx, my)
    if not app.game or ui.settingsOpen or ui.workshopOpen or ui.body.open then return nil end
    if ui.collection.open then
        local what, i = ui.collectionHit(mx, my)
        return what and ("coll" .. what), i
    end
    if app.game.mode == "title" and ui.menu == "main" then
        local i = ui.buttonAt(mx, my, "main", #ui.MAIN_MENU)
        return i and "main", i
    elseif app.game.mode == "title" then
        local i = ui.buttonAt(mx, my, "corner", #ui.CORNER)
        if i then return "corner", i end
        if ui.buttonAt(mx, my, "modify", 1) then return "modify", 1 end
        local scale, offX, offY, scaleY = ui.letterbox()
        local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
        for k, r in pairs(ui.rosterUpRects or {}) do
            if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "rosterup", k end
        end
        i = ui.rosterAt(mx, my)
        return i and "roster", i
    elseif app.game.mode == "paused" then
        local i = ui.buttonAt(mx, my, "pause", #ui.PAUSE_MENU)
        return i and "pause", i
    elseif app.game.mode == "tide" then
        local i = ui.buttonAt(mx, my, "tide", #(app.game.tideOffer or {}))
        return i and "tide", i
    elseif app.game.mode == "descent" then
        local i = ui.buttonAt(mx, my, "descent", #(app.game.descentOffer or {}))
        return i and "descent", i
    elseif app.game.mode == "draft" then
        local i, id = ui.draftHit(mx, my)
        return i and "draft", i, id
    elseif app.game.mode == "shop" then
        return nil                                    -- (the shop's own: ui.shopMouse*)
    end
    local i = ui.summaryHit(mx, my)
    return i and "summary", i
end

-- The wheel scrolls the Collection's grid.
function love.wheelmoved(dx, dy)
    if app.game and ui.collection.open and dy ~= 0 then
        if not ui.collection.held and ui.COLLECTION_TABS[ui.collection.tab] == "records" then
            if ui.recordsPage() == 2 then ui.scrollAchievements(-dy) end
        else
            ui.collection.scroll = (ui.collection.scroll or 0) - dy
        end
    end
end

function love.mousemoved(mx, my)
    do
        local scale, offX, offY, scaleY = ui.letterbox()
        ui.mouseView, ui.mouseAt = { (mx - offX) / scale, (my - offY) / scaleY }, now()
    end
    if ui.creditsOpen then return end
    if ui.settingsOpen then ui.settingsMouseMoved(mx, my); return end
    if ui.workshopOpen then ui.workshopMouseMoved(mx, my); return end
    if ui.body.open then return end                   -- (YOUR BODY reads the pointer as it draws)
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftHover(i, id)
        return
    end
    if app.game and app.game.mode == "shop" then
        ui.shopMouseMoved(mx, my)
        return
    end
    if not what then
        if ui.cornerFocus and app.game and app.game.mode == "title" then ui.cornerFocus = nil end
        ui.modifyFocus = nil
        ui.rosterHover, ui.rosterUpHot = nil, nil
        return
    end
    local changed = false
    if what == "summary" and i ~= ui.summaryFocus then ui.summaryFocus, changed = i, true end
    if what == "main" and i ~= ui.menuFocus then ui.menuFocus, ui.menuArmed, changed = i, nil, true end
    if what == "pause" and i ~= ui.pauseFocus then ui.pauseFocus, ui.pauseArmed, changed = i, nil, true end
    if what == "corner" and i ~= ui.cornerFocus then ui.cornerFocus, changed = i, true end
    if what == "modify" and ui.modifyFocus ~= 1 then ui.modifyFocus, changed = 1, true end
    if what ~= "modify" then ui.modifyFocus = nil end
    -- The roster: the hovered card shows its UPGRADES button.
    local hover = (what == "roster" or what == "rosterup") and i or nil
    if hover ~= ui.rosterHover then ui.rosterHover = hover end
    local hot = (what == "rosterup") and i or nil
    if hot ~= ui.rosterUpHot then ui.rosterUpHot, changed = hot, changed or hot ~= nil end
    if what == "tide" and i ~= ui.tideFocus then ui.tideFocus, changed = i, true end
    if what == "collcell" and i ~= ui.collection.index then ui.collection.index, changed = i, true end
    if changed then Sound.play("hit", 1.6) end
end

function love.mousepressed(mx, my, button)
    if ui.splash then ui.skipSplash(); return end
    if ui.flashNoticeKey() then return end                       -- (the photosensitivity notice takes the click)
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the click)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then ui.settingsMousePressed(mx, my, button); return end
    if ui.workshopOpen then ui.workshopMousePressed(mx, my, button); return end
    -- YOUR BODY covers the screen: nothing under it takes a click (a click
    -- over the pause menu's hidden RESUME had set the run going behind it);
    -- a right-click closes it.
    if ui.body.open then
        if button == 2 then ui.closeBody() end
        return
    end
    if app.game and app.game.mode == "shop" then              -- pick up, put down; a right-click sells
        ui.shopMousePressed(mx, my, button)
        return
    end
    if button == 2 and app.game and ui.collection.open then ui.collectionKey("escape"); return end   -- (as YOUR BODY)
    if button ~= 1 then return end
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftClick(i, id)
    elseif what == "summary" then
        ui.summaryFocus = i
        ui.summaryKey("return")
    elseif what == "main" then
        ui.menuFocus = i
        ui.menuActivate(ui.MAIN_MENU[i].id)
    elseif what == "pause" then
        ui.pauseFocus = i
        ui.pauseActivate(i)
    elseif what == "corner" then
        ui.cornerActivate(i)
    elseif what == "modify" then
        ui.openWorkshop()
    elseif what == "rosterup" then
        ui.openWorkshop(Creatures.ORDER[i])
    elseif what == "roster" then
        -- A click chooses a creature; a click on the chosen one hunts (as Enter).
        local id = Creatures.ORDER[i]
        if id == app.game.creatureId then
            Game.keypressed(app.game, "return")
        elseif ui.chooseCreature(id) then
            Sound.play("pickup")
        end
    elseif what == "tide" then
        ui.tideActivate(i)
    elseif what == "descent" then
        ui.descentActivate(i)
    elseif what == "colltab" then
        ui.collection.tab, ui.collection.index = i, 1
        Sound.play("hit", 1.6)
    elseif what == "collrecpage" then
        ui.collection.recPage = i
        Sound.play("hit", 1.6)
    elseif what == "collrecscroll" then
        local x, y, w, h = ui.collectionRect()
        local _, _, _, rows = ui.achLayout(x, y, w, h)
        ui.scrollAchievements(i * rows)
        Sound.play("hit", 1.6)
    elseif what == "collcell" then
        ui.collection.index = i
    elseif what == "collvariant" then
        ui.collection.variant = i
        Sound.play("hit", 1.6)
    end
end

-- Letting go of a card dragged in the shop puts it down.
function love.mousereleased(mx, my, button)
    if app.game and app.game.mode == "shop" then ui.shopMouseReleased(mx, my, button) end
end

function love.keypressed(key, scancode, isrepeat)
    if isrepeat then return end
    app.lastDevice = "keyboard"
    if ui.splash then ui.skipSplash(); return end
    if ui.flashNoticeKey() then return end                       -- (the photosensitivity notice takes the press)
    -- Rebinding a key takes the press as it is, before the bindings read it.
    if ui.settingsOpen and ui.settingsCapture then ui.captureKey(key, scancode); return end
    key = Controls.translate(key, scancode)            -- (the bindings: controls.lua; WASD by place)
    if not key then return end

    -- Fullscreen: F11 or Alt+Enter, from anywhere (settings panel included).
    if key == "f11" or ((key == "return" or key == "kpenter")
        and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
        app.settings.fullscreen = not app.settings.fullscreen
        ui.applyFullscreen()
        ui.saveSettings()
        return
    end
    -- Developer cheats: F1 toggles them, then F2-F8 (ui.devKey). Never in a
    -- store release (build.lua).
    if key == "f1" and not require("build").release then
        ui.dev = not ui.dev
        if not ui.dev then ui.devSpeed = 1 end
        ui.devNote = { text = ui.dev and "DEV CHEATS ON" or "DEV CHEATS OFF", t0 = now() }
        Sound.play("pickup")
        return
    end
    if ui.dev and app.game and ui.devKey(key) then return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsKey(key)
        return
    end
    if ui.workshopOpen then
        ui.workshopKey(key)
        return
    end
    if ui.collection.open then
        ui.collectionKey(key)
        return
    end
    if key == "o" and app.game and (app.game.mode == "title" or app.game.mode == "paused") then
        ui.openSettings()
        return
    end
    if key == "tab" and app.game and (app.game.mode == "title" or app.game.mode == "gameover" or app.game.mode == "victory") then
        ui.openWorkshop()
        return
    end
    if ui.body.open then
        ui.bodyKey(key)
        return
    end
    if key == "i" and app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "paused") then
        ui.openBody()
        return
    end

    if app.game and (app.game.mode == "gameover" or app.game.mode == "victory") then
        if key == "return" or key == "kpenter" or key == "r" or key == "escape" or key == "backspace"
            or key == "left" or key == "right" or key == "up" or key == "down" or key == "a" or key == "d" then
            ui.summaryKey(key)
            return
        end
    end
    -- The menus. Esc never quits outright: it pauses a run, steps back from
    -- the creature screen, and on the main menu finds QUIT.
    if app.game and app.game.mode == "title" and ui.menu == "main" and ui.MENU_KEYS[key] then
        ui.menuKey(key)
        return
    end
    if key == "f" and app.game and app.game.mode == "title" and ui.cycleAspect() then return end   -- (the aspect)
    if app.game and app.game.mode == "paused" and ui.MENU_KEYS[key] then
        ui.pauseKey(key)
        return
    end
    -- The creature screen: up and down choose the Threat level (once the creature has opened one).
    if app.game and app.game.mode == "title" and (key == "up" or key == "down" or key == "w" or key == "s")
        and ui.stepThreat((key == "up" or key == "w") and 1 or -1) then
        return
    end
    -- A pick, the shop, the tide and the descent pause on Esc or P (the owner,
    -- 2026-12-04), but Esc first does its own job in a pick and the shop:
    -- back to the Den from a pick it opened, or a carried card put back.
    local pausable = app.game and (app.game.mode == "draft" or app.game.mode == "shop"
        or app.game.mode == "tide" or app.game.mode == "descent")
    if pausable and (key == "escape" or key == "backspace" or key == "p") then
        local own = (key ~= "p") and ((app.game.mode == "draft" and app.game.draft and app.game.draft.fromShop)
            or (app.game.mode == "shop" and SH.ui.held))
        if own then
            if app.game.mode == "draft" then draftKey(key) else ui.shopKey(key) end
        else
            Game.keypressed(app.game, "p")
        end
        return
    end
    if key == "escape" or key == "backspace" then
        if app.game and app.game.mode == "title" then
            ui.menu = "main"
            Sound.play("pickup")
        elseif app.game and (app.game.mode == "playing" or app.game.mode == "waveclear") then
            Game.keypressed(app.game, "p")
        end
        return
    end
    if key == "m" then
        Sound.toggleMute()
        return
    end

    local slot = KEY_SLOT[key]
    if slot then keys[slot] = true end
    -- The dash and the Jaw: their keys as bound (settings.lua, controls.lua).
    if Controls.matches(key, Controls.keys.jaw) then pending.bomb = true end
    if Controls.matches(key, Controls.keys.dash) then pending.dash = true end

    if key == "kpenter" then key = "return" end
    if app.game and app.game.mode == "title" and (key == "left" or key == "right" or key == "a" or key == "d") then
        local step = (key == "left" or key == "a") and -1 or 1
        ui.chooseCreature(Creatures.cycle(app.game.creatureId, step))
        Sound.play("pickup")
        return
    end
    if app.game and app.game.mode == "draft" then
        draftKey(key)
    elseif app.game and app.game.mode == "tide" then
        ui.tideKey(key)
    elseif app.game and app.game.mode == "descent" then
        ui.descentKey(key)
    elseif app.game and app.game.mode == "shop" then
        ui.shopKey(key)
    elseif app.game and Game.keypressed then
        Game.keypressed(app.game, key)
    end
end

function love.keyreleased(key, scancode)
    local slot = KEY_SLOT[Controls.translate(key, scancode) or ""]
    if slot then keys[slot] = false end
end

function love.gamepadpressed(joystick, button)
    useGamepad(joystick)
    if ui.splash then ui.skipSplash(); return end
    if ui.flashNoticeKey() then return end                       -- (the photosensitivity notice takes the press)
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if not app.game then return end
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsCapture = nil                        -- (rebinding is the keyboard's: a pad press cancels it)
        local k = ui.PAD_SETTINGS[button]
        if k then ui.settingsKey(k) end
        return
    end
    if ui.workshopOpen then
        local k = ui.PAD_SETTINGS[button]
        if k then ui.workshopKey(k) end
        return
    end
    if ui.body.open then
        local k = ({ dpup = "up", dpdown = "down", dpleft = "left", dpright = "right", b = "escape", y = "i",
            back = "escape", start = "escape" })[button]
        if k then ui.bodyKey(k) end
        return
    end
    if ui.collection.open then
        local k = ui.PAD_SETTINGS[button] or ((button == "rightshoulder") and "tab")
            or ((button == "leftshoulder") and "q") or ((button == "y") and "v")
        if k then ui.collectionKey(k) end
        return
    end
    -- The main and pause menus: D-pad to choose, A to take, B to step back.
    local menuPad = { dpleft = "left", dpright = "right", dpup = "up", dpdown = "down",
        a = "return", b = "escape" }
    if app.game.mode == "title" and ui.menu == "main" and (menuPad[button] or button == "start") then
        ui.menuKey(menuPad[button] or "return")
        return
    end
    if app.game.mode == "paused" and (menuPad[button] or button == "start") then
        ui.pauseKey(menuPad[button] or "escape")
        return
    end
    if app.game.mode == "tide" then
        if button == "start" then Game.keypressed(app.game, "p")                -- (they pause: the Steam Deck audit)
        elseif menuPad[button] then ui.tideKey(menuPad[button]) end
        return
    end
    if app.game.mode == "descent" then
        if button == "start" then Game.keypressed(app.game, "p")
        elseif menuPad[button] then ui.descentKey(menuPad[button]) end
        return
    end
    if app.game.mode == "title" and ui.menu ~= "main" and button == "x" and ui.cycleAspect() then return end   -- (the aspect)
    if app.game.mode == "title" and (button == "dpup" or button == "dpdown")
        and ui.stepThreat(button == "dpup" and 1 or -1) then
        return
    end
    if app.game.mode == "title" and button == "b" then
        ui.menu = "main"
        Sound.play("pickup")
        return
    end
    if app.game.mode == "gameover" or app.game.mode == "victory" then
        -- A (Cross) presses the focused button, B (Circle) is MAIN MENU.
        local k = (button == "dpleft" and "left") or (button == "dpright" and "right")
            or ((button == "start" or button == "a") and "return")
            or ((button == "back" or button == "b") and "escape")
        if k then
            ui.summaryKey(k)
            return
        end
    end
    if (app.game.mode == "draft" or app.game.mode == "shop") and button == "start" then
        Game.keypressed(app.game, "p")                    -- (a pick and the shop pause: the owner, 2026-12-04)
        return
    end
    if app.game.mode == "shop" then
        local k = ({ a = "return", b = "escape", x = "u", y = "i" })[button]
        if k then ui.shopKey(k) end
        return
    end
    local key, dash, bomb = Controls.button(button, app.game.mode)
    if key == "i" then                               -- inspect: a tooltip on the pick, YOUR BODY in play
        if app.game.mode == "draft" then draftKey("i") else ui.openBody() end
        return
    end
    if key == "o" then
        ui.openSettings()
        return
    end
    if key == "tab" then
        ui.openWorkshop()
        return
    end
    if dash then pending.dash = true end
    if bomb then pending.bomb = true end
    if key and app.game.mode == "title" and (key == "left" or key == "right") then
        ui.chooseCreature(Creatures.cycle(app.game.creatureId, (key == "left") and -1 or 1))
        Sound.play("pickup")
    elseif key and app.game.mode == "draft" then
        draftKey(key)
    elseif key then
        Game.keypressed(app.game, key)
    end
end

function love.joystickadded(joystick)
    if joystick:isGamepad() then useGamepad(joystick) end
end

function love.joystickremoved(joystick)
    triggerHeld[joystick:getID()] = nil
    -- The pad being played with came loose: pause, as on losing focus
    -- (2026-12-05, overnight: a 1.0 release basic; the creature swam on).
    if joystick == app.lastPad and app.lastDevice == "gamepad" then
        releaseAllKeys()
        if app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "rescue") then
            app.game:keypressed("p")
        end
    end
end

return {
    releaseAllKeys = releaseAllKeys,
    pending = pending,
    pollGamepads = pollGamepads,
    axis = axis,
    keys = keys,
    input = input,
}
