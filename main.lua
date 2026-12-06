-- Reef Reaper -- presentation layer.
--
-- Owns keyboard and gamepad input, the fixed-step driver for the simulation
-- in game.lua, all rendering, and audio. Sprites come from assets/sprites (see
-- sprites.lua); sound effects and music from assets/sfx and assets/music (see
-- audio/AUDIO.md). Missing art falls back to drawn shapes, and a missing sound
-- effect falls back to a synthesised one.

local Game = require("game")
local Sprites = require("sprites")
local Controls = require("controls")
local Waves = require("waves")
local Tips = require("tips")
local Champions = require("champions")
local Descent = require("descent")
local Attackers = require("attackers")
local Families = require("families")
local Inspect = require("inspect")
local Pool = require("pool")
local Cards = require("cards")
local Traits = require("traits")
local Threat = require("threat")
local Creatures = require("creatures")
local Boss = require("boss")
local Save = require("save")
local RunSave = require("runsave")
local Milestones = require("milestones")   -- Phase 6: goals across runs
local Workshop = require("workshop")
local Dev = require("dev")
local Settings = require("settings")
local Swim = require("swim")
local Sound = require("sound")
local Util = require("util")
local Background = require("background")
local Effects = require("effects")
local Clarity = require("clarity")   -- the creature's readability and growth (fx.drawCreatureMarker)

-- The presentation's shared state (app.lua): the palette and the view, the
-- run (app.game), the art (app.sprites), fonts, settings and the namespaces
-- fx, ui and SH.
local app = require("app")
local VIEW_W, VIEW_H, HUD_H, FOOT_H = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H
local BG, VOID, IVORY, MINT, CORAL, AMBER = app.BG, app.VOID, app.IVORY, app.MINT, app.CORAL, app.AMBER
local PANEL, RULE, VIOLET = app.PANEL, app.RULE, app.VIOLET
local tint, now, ROMAN = app.tint, app.now, app.ROMAN
local ART_SCALE, ART_W, ART_H = app.ART_SCALE, app.ART_W, app.ART_H
local fx, ui = app.fx, app.ui
local fonts = app.fonts
local prompts, useGamepad, rumble = app.prompts, app.useGamepad, app.rumble

local FIXED_DT     = 1 / 120   -- simulation tick
local MAX_FRAME_DT = 0.1       -- frame time clamp (seconds)
local MAX_STEPS    = 24        -- steps per frame ceiling (0.1s needs 12)
local RESCUE_FX_SPEED = 0.2    -- effects crawl during the rescue window

-- Module state -------------------------------------------------------------
-- An error saves a report and shows it (crash.lua), in place of LOVE's screen.
love.errorhandler = require("crash").handler(function() return app.game end)
local acc = 0        -- fractional leftover of a fixed step
local prevMode       -- mode observed by the driver, for accumulator resets


local lcg = Util.lcg
local hex = Util.hex


-- Particles, gore, sprite effects and rings live in effects.lua.
local GORE = Effects.GORE


-- The simulation's events as seen and heard (fx_events.lua).
local Events = require("fx_events")
local handleEvent = Events.handleEvent

-- The UI kit: fonts, panels, buttons, bars, layers, icons (ui_kit.lua).
local Kit = require("ui_kit")
local drawHudIcon, hudIconName, drawDim = Kit.drawHudIcon, Kit.hudIconName, Kit.drawDim
local drawPanel, drawItemIcon, formatTime = Kit.drawPanel, Kit.drawItemIcon, Kit.formatTime
local drawIconRow, drawItemIconPlain, drawFocus = Kit.drawIconRow, Kit.drawItemIconPlain, Kit.drawFocus
local buildFonts = Kit.buildFonts

-- The settings, the profile and the credits (ui_settings.lua).
require("ui_settings")

-- The HUD, the footer, the tips, the banners and the fusion (ui_hud.lua).
local Hud = require("ui_hud")
local drawToast, drawHUD, drawFooter = Hud.drawToast, Hud.drawHUD, Hud.drawFooter

-- The title: the creature screen, the reef and the splash (ui_title.lua).
local Title = require("ui_title")
local drawTitle = Title.drawTitle

-- The run's end: its log, its bank, the summary and the wave clear (ui_summary.lua).
local Summary = require("ui_summary")
local drawSummary, drawWaveClear = Summary.drawSummary, Summary.drawWaveClear


-- The creature as drawn (fx_player.lua).
local Player = require("fx_player")
local drawPlayer, drawPickups, drawGhosts = Player.drawPlayer, Player.drawPickups, Player.drawGhosts
local drawJaw, updateGhosts = Player.drawJaw, Player.updateGhosts

-- The fish, their tells and the hazards (fx_enemies.lua).
local Enemies = require("fx_enemies")
local drawTelegraphs, drawShadows, drawAliens = Enemies.drawTelegraphs, Enemies.drawShadows, Enemies.drawAliens


-- The creature's shots, bites, arcs and pools, and the fish's fire (fx_shots.lua).
local Shots = require("fx_shots")
local poolHash, drawBullets = Shots.poolHash, Shots.drawBullets

-- The creature's familiars, thralls and arsenal (fx_arsenal.lua).
require("fx_arsenal")

-- The bosses and their hazards and bars (fx_bosses.lua).
require("fx_bosses")


-- Icons: a card's, in icons_items.


-- The menus: main, pause, corners and the saved run (ui_menus.lua).
require("ui_menus")

-- The Collection (ui_collection.lua).
require("ui_collection")


-- The summary's buttons take the mouse: hovering focuses, a left click
-- presses (after the same SUMMARY_LOCK as the keys).
-- Hovering focuses, a left click presses: the summary, the main and pause
-- menus, the creature screen's corner buttons and the collection.
-- The tide before each wave and the descent (ui_tide.lua).
require("ui_tide")

-- The keys, the pads and the mouse (ui_input.lua).
local Input = require("ui_input")
local releaseAllKeys, pending, pollGamepads = Input.releaseAllKeys, Input.pending, Input.pollGamepads
local axis, keys, input = Input.axis, Input.keys, Input.input


-- The cards' faces, the pick screen, the inspect tooltips and the body (ui_cards.lua).
local CardsUI = require("ui_cards")
local drawFrame, drawDraft, DRAFT_SKIP = CardsUI.drawFrame, CardsUI.drawDraft, CardsUI.DRAFT_SKIP
local draftUI, syncDraftUI, updateDraftNav = CardsUI.draftUI, CardsUI.syncDraftUI, CardsUI.updateDraftNav
local draftKey = CardsUI.draftKey

local SH = app.SH

-- The shop and the body it grows (ui_shop.lua).
require("ui_shop")


-- The water, the camera and the world as drawn (fx_world.lua).
local World = require("fx_world")
local renderWorld, drawPlayfield = World.renderWorld, World.drawPlayfield


-- The developer cheats (ui_dev.lua).
require("ui_dev")

-- The workshop (ui_workshop.lua).
require("ui_workshop")

local function drawOverlay(state)
    local mode = state.mode
    if mode == "title" then
        if ui.menu == "main" then
            ui.drawMainMenu(state)
        else
            drawTitle(state)
            ui.drawCorners()
        end
    elseif mode == "playing" and ui.titleOutT0 then
        -- The first moments of a run from the title: the title slides away.
        local k = (now() - ui.titleOutT0) / ui.TITLE_OUT
        if k >= 1 then
            ui.titleOutT0 = nil
        else
            drawTitle(state, 1 - (1 - k) ^ 3)
            drawPlayer(state)                    -- the creature stays in front as the title goes
        end
    elseif mode == "paused" then
        ui.drawPauseMenu(state)
    elseif mode == "gameover" or mode == "victory" then
        drawSummary(state)
    elseif mode == "waveclear" then
        -- After a boss falls the panel waits, so its break-up plays uncovered.
        if now() - (fx.bossFellAt or -9) >= fx.BOSS_PANEL_DELAY then drawWaveClear(state) end
    elseif mode == "draft" then
        drawDraft(state)
    elseif mode == "tide" then
        ui.drawTide(state)
    elseif mode == "descent" then
        ui.drawDescent(state)
    elseif mode == "shop" then
        ui.drawShop(state)
    end
    ui.drawFusion(state)                             -- a fusion's fanfare, over the screen
    if ui.collection.open then ui.drawCollection() end
    if ui.settingsOpen then ui.drawSettings() end
    if ui.creditsOpen then ui.drawCredits() end
    if ui.workshopOpen then ui.drawWorkshop() end
end


-- LOVE callbacks -----------------------------------------------------------

function love.load()
    love.graphics.setBackgroundColor(VOID[1], VOID[2], VOID[3], 1)
    love.graphics.setDefaultFilter("nearest", "nearest")
    -- The window's and taskbar's icon, once drawn (art job 30); till then LOVE's.
    if love.filesystem.getInfo("assets/sprites/app_icon.png") then
        local ok, icon = pcall(love.image.newImageData, "assets/sprites/app_icon.png")
        if ok then pcall(love.window.setIcon, icon) end
    end

    app.background = Background.new(ART_W, ART_H, ART_SCALE)
    fx.buildMotes()
    Effects.clear()
    releaseAllKeys()
    Sound.init()

    local err
    app.sprites, err = Sprites.load()
    Effects.sprites = app.sprites
    -- The jellyfish boss's geometry from its art (jelly.lua useArt).
    pcall(function() require("jelly").useArt(love.filesystem.load("assets/sprites/manifest.lua")()) end)
    if not app.sprites then
        print("Sprites unavailable, drawing shapes instead: " .. tostring(err))
    end
    buildFonts()
    ui.loadSettings()
    ui.loadProfile()

    -- A controller already plugged in sets the prompts from the start.
    if love.joystick then
        for _, js in ipairs(love.joystick.getJoysticks()) do
            if js:isGamepad() then useGamepad(js) end
        end
    end

    app.game = Game.new()
    app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
    ui.syncUnlocks()
    prevMode = app.game.mode
    acc = 0
    ui.splash = { t0 = now() }                         -- (the studio's splash: ui.drawSplash)
    ui.checkSavedRun()                                 -- (CONTINUE on the title)
end

local function updateBank(dt)
    local b = 0
    local v = app.game and app.game.player and app.game.player.bank or 0
    if v < -0.2 then b = -1 elseif v > 0.2 then b = 1 end
    if b ~= app.bankDir then
        app.bankDir, app.bankTime = b, 0
    else
        app.bankTime = app.bankTime + dt
    end
end

-- The real time each screen takes (pacelog.lua observe): the one place the
-- screens are watched, once a frame; wall-clock, not the game's time.
function ui.paceScreen()
    ui.paceWatch = ui.paceWatch or {}
    require("pacelog").observe(ui.paceWatch, app.game, ui.body.open, love.timer.getTime())
    -- (the F1 cheats, and what they leave on: the run's row says so)
    if ui.dev or ui.devAllCreatures or ui.devReworks or (app.game and app.game.devGod) then require("pacelog").cheat(app.game) end
end

function love.update(dt)
    -- A store's overlay opening pauses play, as losing focus does (platform.lua).
    if require("platform").update(dt) then love.focus(false) end
    ui.paceScreen()
    if dt > MAX_FRAME_DT then dt = MAX_FRAME_DT end
    if app.game and app.game.mode ~= ui.lastMode then
        if ui.lastMode == "title" and app.game.mode == "playing" then ui.titleToRun() end
        ui.lastMode, ui.modeT0 = app.game.mode, now()
        -- Every summary opens on HUNT AGAIN (a MAIN MENU picked last time
        -- must not stay focused).
        if app.game.mode == "gameover" or app.game.mode == "victory" then ui.summaryFocus = 1 end
        if app.game.mode == "paused" then ui.openPause() end
        if app.game.mode == "tide" then ui.tideFocus = 1 end           -- Calm Waters, the safe default
        if app.game.mode == "descent" then ui.descentFocus = 1 end
        ui.tipsForScreen(app.game)
    end
    ui.updateTips(dt)
    ui.spin = ui.spin + (0.4 - ui.spin) * math.min(1, dt * 1.5)
    if app.game then
        -- The HUD score rolls up to the real one.
        local target = math.max(0, math.floor(app.game.score or 0))
        if app.settings.reducedMotion or target < fx.scoreShown then
            fx.scoreShown = target
        else
            fx.scoreShown = fx.scoreShown + math.max(1, (target - fx.scoreShown) * math.min(1, dt * 10))
            if fx.scoreShown > target then fx.scoreShown = target end
        end
    end

    local fxDt = (app.game and app.game.mode == "rescue") and dt * RESCUE_FX_SPEED or dt
    Effects.update(fxDt)
    if app.sprites then Effects.updateSprites(fxDt) end
    fx.updateChunks(fxDt)
    app.flash = math.max(0, app.flash - dt * 2.0)
    if app.background then app.background:update(dt, fxDt) end
    updateGhosts(fxDt)
    ui.updateTitleSwim(dt)
    ui.updateWin(dt)                                   -- the creature window's openness (every screen's)
    ui.updateMenus(dt)
    fx.updateSwim(dt)
    fx.updateMotes(dt)
    fx.updateDashBar(dt)
    Effects.update(dt, Effects.ui)
    fx.trauma = math.max(0, fx.trauma - dt * 1.5)
    fx.hitstopCool = math.max(0, fx.hitstopCool - dt)
    fx.barPop = math.max(0, fx.barPop - dt * 3)
    fx.lvPop = math.max(0, fx.lvPop - dt * 2.5)
    fx.levelGlow = math.max(0, fx.levelGlow - dt / 1.1)
    for i = #fx.levelTexts, 1, -1 do
        if now() - fx.levelTexts[i].t0 > fx.LEVEL_TEXT_TIME then table.remove(fx.levelTexts, i) end
    end
    for a, f in pairs(fx.hitFlash) do
        f = f - dt
        fx.hitFlash[a] = (f > 0) and f or nil
    end
    for i = #fx.morsels, 1, -1 do
        local mo = fx.morsels[i]
        mo.t = mo.t + dt
        if mo.t >= fx.MORSEL_TIME then
            table.remove(fx.morsels, i)
            fx.barPop = math.min(1, fx.barPop + 0.35)
        end
    end
    for i = 1, DRAFT_SKIP do
        local target = (draftUI.focus == i) and 1 or 0
        draftUI.lift[i] = draftUI.lift[i] + (target - draftUI.lift[i]) * math.min(1, dt * 14)
        draftUI.pulse[i] = math.max(0, draftUI.pulse[i] - dt * 3.5)
    end

    if not app.game then return end

    -- The camera glides toward the world's scale (a molt pulls it back).
    local targetScale = (app.game.mode == "title") and 1 or ((app.game.world and app.game.world.scale) or 1)
    fx.viewScale = fx.viewScale + (targetScale - fx.viewScale) * math.min(1, dt * 1.6)
    if app.settings.reducedMotion then fx.viewScale = targetScale end
    if math.abs(fx.viewScale - targetScale) < 0.0005 then fx.viewScale = targetScale end
    -- CHITIN AT YOUR CREATURE's flash and light count down in every mode
    -- (never frozen in the meat collection: tests/test_clear.lua).
    Clarity.stepPips(fx.pips, dt, app.game.shields or 0, (app.game.stats and app.game.stats.shieldMax) or 0)

    -- The water descends with the run (the title stays in the shallows).
    local depth = (app.game.mode == "title") and 1 or Waves.sector(app.game.wave)
    if app.background then app.background:glide(dt, depth) end

    -- A mode change (start, pause, wave clear, game over) invalidates any time
    -- carried over from the previous mode, so the new mode never inherits it.
    if app.game.mode ~= prevMode then
        acc = 0
        if app.game.mode == "playing" and (prevMode == "title" or prevMode == "gameover") then
            if not ui.resuming then ui.discardSavedRun() end          -- (a new run: no older run to continue)
            ui.resuming = nil
            Effects.clear()
            app.flash, app.dashFx, fx.ghosts, fx.chunks = 0, nil, {}, {}
            -- A new run starts at its own size, water and light, not gliding
            -- back from the last run's depth (the owner's report, 2026-12-03:
            -- HUNT AGAIN after a deep run drew the arena shrunk, the camera
            -- easing back over 2-3 s and the water's colour over about 6).
            fx.viewScale = (app.game.world and app.game.world.scale) or 1
            fx.pips = Clarity.newPips()                               -- (a new run's chitin: no crack carried over)
            if app.background then app.background:snap(Waves.sector(app.game.wave)) end
            fx.ambient = nil
            Sound.restartMusic()
        end
        prevMode = app.game.mode
    end
    -- The settings panel previews a combat song just chosen there.
    -- The run's depth darkens the music (0 on the title and its previews).
    local depth = (app.game and app.game.mode ~= "title" and app.game.wave and not (ui.settingsOpen and ui.musicPreview))
        and (Waves.sector(app.game.wave) - 1) or 0
    Sound.loop("crackle", fx.crackleLevel(app.game))
    Sound.loop("heartbeat", fx.heartLevel(app.game))
    Sound.update(dt, (ui.settingsOpen and ui.musicPreview) and "preview" or (app.game and app.game.mode), depth,
        app.game and app.game.boss and app.game.boss.kind)
    fx.updateLight()
    fx.updateTide(dt)
    app.comboPop = math.max(0, app.comboPop - dt * 3)
    ui.updateSplash()

    -- A trigger the pad's map gives YOUR BODY (pollGamepads).
    if pending.body then
        pending.body = false
        if (app.game.mode == "playing" or app.game.mode == "waveclear") and not ui.body.open then ui.openBody() end
    end
    if app.game.mode == "paused" then
        pending.dash, pending.bomb = false, false
        return
    end


    -- A freeze frame: the world holds still for a heartbeat after a big hit.
    if fx.hitstop > 0 then
        fx.hitstop = fx.hitstop - dt
        acc = 0
        updateBank(dt)
        return
    end

    acc = acc + dt * ((ui.dev and ui.devSpeed) or 1)     -- the dev speed cheat
        * (app.settings.gameSpeed or 1)                       -- (GAME SPEED, accessibility: settings.lua)
    -- Keyboard wins when both are in use; otherwise the gamepad steers.
    local padX, padY = pollGamepads()
    if app.game.mode == "draft" then
        -- The keyboard moves the draft focus by key presses; the stick and
        -- D-pad move it here.
        syncDraftUI()
        draftUI.age = draftUI.age + dt
        updateDraftNav(dt, padX, padY)
    end
    if app.game.mode == "shop" then
        ui.shopUpdate(dt, padX, padY)
        ui.inShop = true
    elseif ui.inShop then
        ui.inShop, app.toast = false, nil                  -- the shop's last line stays in the shop
        fx.inPlace = nil
    end
    local kx = axis(keys.leftArrow or keys.leftA, keys.rightArrow or keys.rightD)
    local ky = axis(keys.upArrow or keys.upW, keys.downArrow or keys.downS)
    if kx ~= 0 or ky ~= 0 then
        input.moveX, input.moveY = kx, ky
    else
        input.moveX, input.moveY = padX, padY
    end
    input.dash, input.bomb = pending.dash, pending.bomb
    local steps = 0
    while acc >= FIXED_DT and steps < MAX_STEPS do
        acc = acc - FIXED_DT
        steps = steps + 1

        ui.steerHandoff(input)
        -- Events raised between ticks (a choice on a screen: the tide, the
        -- shop's leaving) are handled now, before the tick clears the list;
        -- they were lost (the risky tide's toast never showed).
        local early = app.game.events
        if early then
            for i = 1, #early do handleEvent(early[i]) end
        end
        Game.update(app.game, FIXED_DT, input)
        -- Presses are consumed by the first tick that sees them.
        input.dash, input.bomb = false, false
        pending.dash, pending.bomb = false, false

        local events = app.game.events
        if events then
            for i = 1, #events do
                handleEvent(events[i])
            end
            for i = #events, 1, -1 do events[i] = nil end   -- (handled: never twice)
        end

        if app.game.mode ~= prevMode then
            acc = 0
            prevMode = app.game.mode
            break
        end
    end

    -- Nothing to press Dash or Bomb on outside of play.
    local m = app.game.mode
    if m ~= "playing" and m ~= "rescue" then
        pending.dash, pending.bomb = false, false
    end

    -- Small bubbles stream off the creature while it dashes.
    local pl = app.game.player
    if pl and (pl.dashTimer or 0) > 0 and m ~= "rescue" then
        fx.trailTimer = fx.trailTimer - dt
        if fx.trailTimer <= 0 then
            fx.trailTimer = 0.02
            Effects.spawn(pl.x + pl.w / 2, pl.y + pl.h / 2, 1, IVORY, 30, 2, -70)
        end
    else
        fx.trailTimer = 0
    end

    updateBank(dt)
end

function love.draw()
    fx.frameNo = (fx.frameNo or 0) + 1
    if app.background then app.background:render() end
    if app.game then renderWorld(app.game) end
    local scale, offX, offY, scaleY = ui.letterbox()
    ui.screenScale = math.max(scale, scaleY)
    SH.Text.scale = ui.screenScale

    love.graphics.setScissor(offX, offY, math.floor(VIEW_W * scale), math.floor(VIEW_H * scaleY))
    love.graphics.push()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scaleY)

    if app.game then
        local filtered = fx.screenBegin()
        drawPlayfield(app.game)
        ui.drawWinCreature(app.game)                          -- (swimming home from its window)
        if filtered then fx.screenEnd(app.game.mode ~= "title") end
        fx.drawLevelTexts(app.game)
        drawHUD(app.game)
        fx.drawBossBar(app.game)
        fx.drawChampionBar(app.game)
        fx.drawMorsels(app.game)
        -- The footer's prompts stay on top of menu backdrops (the title's
        -- panel covers that strip, so there it goes underneath).
        -- (On the main menu nothing covers the strip, so it goes on top.)
        -- (The credits close on any key and say so themselves: under them too.)
        local footerUnder = (app.game.mode == "title" and ui.menu ~= "main") or ui.creditsOpen
        -- (While the swarm feeds on a dead creature, the summary's keys are not live yet.)
        local feeding = app.game.mode == "gameover" and now() < ui.summaryT0()
        if footerUnder then drawFooter(app.game) end
        drawOverlay(app.game)
        if not footerUnder and not feeding then drawFooter(app.game) end
        ui.drawTip(app.game)
        Effects.draw(Effects.ui)
        ui.drawDev()
        if ui.body.open then ui.drawBody(app.game) end
        ui.drawInspect()
    end
    ui.insp.items, ui.insp.anchor = {}, nil           -- registered afresh each frame
    if not ui.body.open and not (app.game and (app.game.mode == "draft" or app.game.mode == "shop") and ui.insp.padOn) then ui.insp.padKey = nil end

    love.graphics.pop()
    love.graphics.setScissor()
    if ui.splash then ui.drawSplash() end
end


-- Closing the window or QUIT GAME mid-run keeps what the run discovered,
-- as leaving to the main menu does (2026-12-05, overnight: they lost it).
function love.quit()
    pcall(ui.keepDiscoveries)
    require("platform").shutdown()
    return false
end


function love.focus(focused)
    if not focused then
        releaseAllKeys()
        acc = 0
        if app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "rescue") then
            app.game:keypressed("p")
        end
    end
end
