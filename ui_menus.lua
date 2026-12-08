-- Reef Reaper -- the menus: the bone-and-lumen buttons, the main menu with
-- CONTINUE and the saved run, the creature screen's corner buttons and the
-- pause menu, with their keys. Split from main.lua (2026-12-05); its
-- functions fill app.ui.

local Lang = require("lang")
local Say = require("say")
local app = require("app")
local Sprites = require("sprites")
local RunSave = require("runsave")
local Game = require("game")
local Sound = require("sound")
local Creatures = require("creatures")
local Threat = require("threat")
local Util = require("util")
local Kit = require("ui_kit")
local VIEW_W, VOID, IVORY, MINT, AMBER, tint = app.VIEW_W, app.VOID, app.IVORY, app.MINT, app.AMBER, app.tint
local now, fx, ui, fonts = app.now, app.fx, app.ui, app.fonts
local hex = Util.hex
local drawDim = Kit.drawDim

-- Menus (the user's request, 2026-11-29: a proper start screen and pause
-- screen with settings to select from, the start screen with big stylized
-- PLAY, OPTIONS, QUIT and COLLECTION buttons). Big buttons that bob and lean (ui.layer) and swell when
-- focused, in the button theme below. Keys, pad and mouse all work; Esc
-- steps back.
--
-- The button theme, "bone and lumen" (the user: "the buttons need to be in
-- the colors and visual language of the rest of the game", and "the
-- highlights around the selected button should be more like the
-- bioluminescent lights of the jellyfish"):
--   body       the UI kit's own button (ui_button, art/STYLE.md "UI
--              standard"): a bone rim over gristle and flesh; focus lights
--              the bone and bloods the lining.
--   photophore a pixel light organ beside the label, in one of the palette's
--              bioluminescence ramps, naming the action (ui.LUMEN): glow for
--              going on, amber for options, mint for the player's own
--              collection, violet for Cores and leaving, ember (the only red
--              light, danger) for quitting. Its halo breathes with the music.
--   label      ivory caps over a VOID shadow, as all UI text.
--   focus      a jellyfish's lights round the button (ui.lumenRim).
ui.LUMEN = {                       -- dark rim, body, core (art/palette.lua)
    glow   = { hex("#0F5A99"), hex("#4FD8FF"), hex("#A8E6FF") },
    amber  = { hex("#94453B"), hex("#F1C66A"), hex("#FDF0A6") },
    mint   = { hex("#1E6A71"), hex("#80E0A2"), hex("#CFF5A6") },
    violet = { hex("#5A3FB0"), hex("#9D7FF2"), hex("#E9CCFA") },
    ember  = { hex("#7A0F22"), hex("#FF2E3F"), hex("#FFC4CC") },
}
ui.MAIN_MENU = {
    { id = "play",       key = "menu.play",       lamp = "glow" },
    { id = "options",    key = "menu.options",    lamp = "amber" },
    { id = "quit",       key = "menu.quit",       lamp = "ember" },
    { id = "collection", key = "menu.collection", lamp = "mint" },
}
ui.PAUSE_MENU = {
    { id = "resume",  key = "pause.resume",    lamp = "glow" },
    { id = "items",   key = "pause.your_body", lamp = "mint" },
    { id = "options", key = "menu.options",    lamp = "amber" },
    { id = "menu",    key = "pause.main_menu", lamp = "violet", confirm = "confirm.abandon_run" },
    { id = "quit",    key = "pause.quit_game", lamp = "ember", confirm = "confirm.quit_run_ends" },
}

-- The photophore: a 5x5 art-px orb (dark rim, lit body, bright core) drawn
-- at 3x with its top-left at x, y.
ui.ORB = { ".ddd.", "dmmmd", "dmcmd", "dmmmd", ".ddd." }
function ui.drawOrb(ramp, x, y)
    for r = 1, 5 do
        local row = ui.ORB[r]
        for c = 1, 5 do
            local ch = row:sub(c, c)
            if ch ~= "." then
                local col = (ch == "d") and ramp[1] or ((ch == "m") and ramp[2] or ramp[3])
                love.graphics.setColor(col[1], col[2], col[3], 1)
                love.graphics.rectangle("fill", x + (c - 1) * 3, y + (r - 1) * 3, 3, 3)
            end
        end
    end
end

-- The focus: a jellyfish's lights round a button (centre cx, cy; size w, h).
-- A ring of photophores 3 art px outside its rim, in the enemies' glow blue,
-- with two lights chasing round it like an Atolla's pinwheel, each shifting
-- through the prism like a comb jelly's row; a soft halo under them; the
-- whole ring flares on the music's beat. Additive on screen, plain alpha in a
-- layer canvas (ui.splitBlend). power 0..1 dims it (a disabled button).
function ui.lumenRim(cx, cy, w, h, power)
    power = power or 1
    local L = fx.light
    local calm = app.settings.reducedMotion
    local t = calm and 0 or now()
    local tex = fx.glowTex()
    local g = ui.LUMEN.glow
    love.graphics.setBlendMode(ui.splitBlend())
    love.graphics.setColor(g[2][1], g[2][2], g[2][3], (0.16 + 0.12 * L.beat) * power)
    love.graphics.draw(tex, cx, cy, 0, (w + 70) / 32 * 1.1, (h + 70) / 32 * 1.25, 16, 16)
    -- The ring: dots every 9 px round a rounded rectangle 9 px outside.
    local hw, hh, r = w / 2 + 9, h / 2 + 9, 12
    local sx, sy = 2 * (hw - r), 2 * (hh - r)
    local per = 2 * sx + 2 * sy + 2 * math.pi * r
    local n = math.max(8, math.floor(per / 9))
    local head = (t * 0.42) % 1
    -- The perimeter clockwise from the top-left: each edge is { length,
    -- start x, start y, dx, dy }; each corner arc { length, centre x,
    -- centre y, start angle }.
    local q = math.pi * r / 2
    local segs = {
        { sx, cx - hw + r, cy - hh, 1, 0 }, { q, cx + hw - r, cy - hh + r, -math.pi / 2 },
        { sy, cx + hw, cy - hh + r, 0, 1 }, { q, cx + hw - r, cy + hh - r, 0 },
        { sx, cx + hw - r, cy + hh, -1, 0 }, { q, cx - hw + r, cy + hh - r, math.pi / 2 },
        { sy, cx - hw, cy + hh - r, 0, -1 }, { q, cx - hw + r, cy - hh + r, math.pi },
    }
    for i = 0, n - 1 do
        local s = i / n * per
        local px, py
        for _, sg in ipairs(segs) do
            if s <= sg[1] then
                if sg[5] then
                    px, py = sg[2] + sg[4] * s, sg[3] + sg[5] * s
                else
                    local a = sg[4] + s / r
                    px, py = sg[2] + math.cos(a) * r, sg[3] + math.sin(a) * r
                end
                break
            end
            s = s - sg[1]
        end
        px, py = px or cx, py or cy - hh
        local u = i / n
        local d = math.min((head - u) % 1, (head + 0.5 - u) % 1)     -- behind the nearer chase light
        local chase = calm and 0.3 or math.exp(-d * 16)
        local a = (0.38 + 0.62 * chase + (calm and 0 or 0.35 * L.beat)) * power
        local cr, cg, cb = g[2][1], g[2][2], g[2][3]
        if chase > 0.35 then                                 -- the chase lights run the prism
            local pr, pg, pb = fx.rainbow(u * 2 + t * 0.15)
            local k = (chase - 0.35) / 0.65
            cr, cg, cb = cr + (pr - cr) * k, cg + (pg - cg) * k, cb + (pb - cb) * k
        end
        -- Each photophore: a bloom, then a lit pixel (two art px where the
        -- chase light is, like a jelly's brightest rim lights).
        local bloom = 18 + 16 * chase
        love.graphics.setColor(cr, cg, cb, a * 0.55)
        love.graphics.draw(tex, px, py, 0, bloom / 32, bloom / 32, 16, 16)
        local core = g[3]
        love.graphics.setColor(core[1] + (cr - core[1]) * 0.4, core[2] + (cg - core[2]) * 0.4,
            core[3] + (cb - core[3]) * 0.4, a)
        local dot = (chase > 0.5) and 6 or 3
        love.graphics.rectangle("fill", math.floor(px - dot / 2), math.floor(py - dot / 2), dot, dot)
    end
    love.graphics.setBlendMode("alpha")
end
-- On the title: "main" (the four buttons) or "play" (choose a creature).
ui.menu, ui.menuFocus, ui.pauseFocus = "main", 1, 1
ui.menuLift = {}          -- [key] = 0..1, eased toward focused
ui.menuRects = {}         -- [key] = { cx, cy, hw, hh } on screen, for the mouse

-- A button's width for its label (and its confirm question): the lamp,
-- the label and margins. (b.key and b.confirm name their words in
-- lang/en.lua.)
function ui.bigButtonW(b, min)
    local w = Say.width(fonts.mid, Lang.t(b.key))
    if b.confirm then w = math.max(w, Say.width(fonts.mid, Lang.t(b.confirm))) end
    return math.max(min or 0, w + 62)
end

-- One button in its layer (unscaled, at x, y, w, h), in the theme above.
-- armed: a confirm is waiting (the question, shaking, its lamp turned ember).
function ui.drawBigButton(b, x, y, w, h, focused, armed)
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ui.LUMEN[armed and "ember" or b.lamp], x + 15, math.floor(y + h / 2 - 7.5))
    local label = Lang.t(armed and b.confirm or b.key)
    love.graphics.setFont(fonts.mid)
    local lx, lw = x + 34, w - 46
    local ty = math.floor(y + (h - Say.height(fonts.mid)) / 2) + (fonts.pixel and 3 or 0)
    local shake = (armed and not app.settings.reducedMotion) and math.floor(2 * math.sin(now() * 40) + 0.5) or 0
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
    Say.printf(label, lx + shake + 3, ty + 3, lw, "center")
    love.graphics.setColor(tint(IVORY, 1))
    Say.printf(label, lx + shake, ty, lw, "center")
end

-- A button drawn at its centre: its lamp's halo (breathing with the music,
-- brighter when focused), its layer (leaning and bobbing unless focused),
-- and, focused, the jellyfish lights round it. key names its focus easing
-- and its rect for the mouse.
function ui.placeButton(key, b, cx, cy, w, h, focused, base, armed, seed)
    local L = fx.light
    local f = ui.menuLift[key] or 0
    local motion = not app.settings.reducedMotion
    local t = now()
    local sc = base * (1 + 0.12 * f)
    local rot = motion and (0.022 * math.sin(t * 1.1 + seed * 1.7) * (1 - f)) or 0
    local dy = (motion and 3 * math.sin(t * 1.6 + seed * 0.9) or 0) - 5 * f
    local ramp = ui.LUMEN[armed and "ember" or b.lamp]
    local lampX = cx + (15 + 7.5 - w / 2) * sc               -- the orb's centre, scaled about the button's
    love.graphics.setBlendMode(ui.splitBlend())
    local tex = fx.glowTex()
    love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3],
        0.22 + 0.3 * f + (motion and 0.3 or 0.08) * L.beat)
    love.graphics.draw(tex, lampX, cy + dy, 0, 62 * sc / 32, 62 * sc / 32, 16, 16)
    love.graphics.setBlendMode("alpha")
    local x, y = cx - w / 2, cy - h / 2
    ui.layer(key, x, y, w, h, function() ui.drawBigButton(b, x, y, w, h, focused, armed) end, nil, nil, nil,
        rot, sc, dy, 0.35 + 0.35 * f)
    if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
    ui.menuRects[key] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
end

-- Per frame: each button eases toward focused (1) or not (0).
function ui.updateMenus(dt)
    local function ease(key, on)
        local v = ui.menuLift[key] or 0
        ui.menuLift[key] = v + ((on and 1 or 0) - v) * math.min(1, dt * 12)
    end
    for i = 1, #ui.MAIN_MENU do ease("main" .. i, ui.menuFocus == i) end
    for i = 1, #ui.PAUSE_MENU do ease("pause" .. i, ui.pauseFocus == i) end
    for i = 1, 2 do ease("corner" .. i, ui.cornerFocus == i) end
    ease("modify1", ui.modifyFocus == 1)
    for i = 1, 2 do ease("tide" .. i, ui.tideFocus == i) end
end

-- The button (key prefix and index) under a window point, if any.
function ui.buttonAt(mx, my, prefix, n)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i = 1, n do
        local r = ui.menuRects[prefix .. i]
        if r and math.abs(vx - r.cx) <= r.hw and math.abs(vy - r.cy) <= r.hh then return i end
    end
    return nil
end

-- The keys the main and pause menus take (the rest keep their usual jobs).
ui.MENU_KEYS = { left = true, right = true, up = true, down = true, a = true, d = true, w = true, s = true,
    ["return"] = true, kpenter = true, space = true, escape = true, backspace = true, p = true }

-- The main menu ---------------------------------------------------------------
-- The logo over open water, where the unlocked creatures swim (titleschool.lua),
-- over the buttons. (No line under the logo: the owner, 2026-12-08. The logo
-- sits lower and the buttons a little higher than when it had one.)
ui.MENU_TOP, ui.MENU_ROW_Y = 62, 598
ui.WATER_X = 170                                 -- the open water's sides: clear of the reef walls
function ui.drawMainMenu(state)
    if not ui.drawTitleReef(1) then drawDim(0.68) end
    local top, rowY = ui.MENU_TOP, ui.MENU_ROW_Y
    local logo = ui.has("logo", "drip")
    local logoH = logo and math.floor(app.sprites.entities.logo.h * Sprites.SCALE * ui.LOGO_MENU)
        or Say.height(fonts.big)
    -- The water: under the logo (its bob and lean allowed for) and over the
    -- buttons (their lights too). Drawn first, so even a creature on its way
    -- back out of its well passes behind the logo.
    local water = ui.titleWater or {}
    ui.titleWater = water
    water.x0, water.x1 = ui.WATER_X, VIEW_W - ui.WATER_X
    water.y0, water.y1 = top + logoH - 4, rowY - 56
    if app.sprites then ui.drawSchool(state) end
    if logo then
        local e = app.sprites.entities.logo
        local lw, lh = e.w * Sprites.SCALE, e.h * Sprites.SCALE
        local motion = not app.settings.reducedMotion
        local t = now()
        -- Larger for the 16:9 view (ui.LOGO_MENU; was 1.12x): a layer scales
        -- about its centre, so its box is set down by half the growth and
        -- its top edge stays where it was.
        local S = ui.LOGO_MENU
        local lx = math.floor((VIEW_W - lw) / 2)
        local ly = top + math.floor(lh * (S - 1.12) / 2)
        ui.layer("logo", lx, ly, lw, lh, ui.drawLogo, lx, ly, nil,
            motion and 0.03 * math.sin(t * 0.9) or 0, motion and (S + 0.02 * math.sin(t * 1.3)) or S,
            motion and 3 * math.sin(t * 1.7) or 0, 0.5)
    else
        love.graphics.setFont(fonts.big)
        love.graphics.setColor(tint(MINT, 1))
        Say.printf("REEF REAPER", 0, top, VIEW_W, "center")
    end
    love.graphics.setFont(fonts.small)
    local prof = ui.profile
    if prof and prof.runs > 0 then
        ui.shadowPrintf(Lang.t("title.stats", { pearls = prof.cores, wave = prof.best.wave, runs = prof.runs, wins = prof.wins }),
            0, 10, VIEW_W - 16, "right", AMBER, 0.8)
    end

    -- The buttons in a row, sized to their labels; the first (PLAY, or
    -- CONTINUE over a saved run) the biggest.
    local base, gap = 1.2, 14
    local sizes, total = {}, 0
    for i, b in ipairs(ui.MAIN_MENU) do
        local w = ui.bigButtonW(b, i == 1 and 170 or 110)
        local h = (i == 1) and 50 or 42
        sizes[i] = { w, h }
        total = total + w * base + ((i > 1) and gap or 0)
    end
    -- (Five buttons over a saved run: the row shrinks to fit the screen.)
    local gaps = gap * (#ui.MAIN_MENU - 1)
    if total > VIEW_W - 80 then
        local k = (VIEW_W - 80 - gaps) / (total - gaps)
        base, total = base * k, VIEW_W - 80
    end
    local x = (VIEW_W - total) / 2
    local order = {}
    for i = 1, #ui.MAIN_MENU do
        if i ~= ui.menuFocus then order[#order + 1] = i end
    end
    order[#order + 1] = ui.menuFocus                     -- the focused one on top
    local centres = {}
    for i, s in ipairs(sizes) do
        centres[i] = x + s[1] * base / 2
        x = x + s[1] * base + gap
    end
    for _, i in ipairs(order) do
        ui.placeButton("main" .. i, ui.MAIN_MENU[i], centres[i], rowY, sizes[i][1], sizes[i][2],
            ui.menuFocus == i, base, ui.menuArmed == ui.MAIN_MENU[i].id, i)
    end
    ui.drawSaveNotice(rowY - 160)
end

-- The run saved mid-way (runsave.lua; the owner's decision for 1.0: mid-run
-- saves). Every wave's and boss fight's start writes run.sav
-- (Game.onCheckpoint), so a run left by MAIN MENU, QUIT GAME, closing the
-- window or a crash comes back from there: CONTINUE on the title. A run
-- that ends (bankRun), a new run, or an erase deletes it; PLAY over a saved
-- run asks first (START OVER?). ui.savedRun: a run is kept now. One this
-- build can't read is moved aside instead (ui.checkSavedRun).
ui.MAIN_BASE = ui.MAIN_MENU
function ui.refreshMenus()
    local list = {}
    if ui.savedRun then list[#list + 1] = { id = "continue", key = "menu.continue", lamp = "glow" } end
    for _, b in ipairs(ui.MAIN_BASE) do
        if b.id == "play" then b.confirm = ui.savedRun and "confirm.start_over" or nil end
        list[#list + 1] = b
    end
    ui.MAIN_MENU = list
    ui.menuFocus = math.max(1, math.min(ui.menuFocus or 1, #list))
    for _, b in ipairs(ui.PAUSE_MENU) do
        if b.id == "menu" then b.confirm = (not ui.savedRun) and "confirm.abandon_run" or nil end
        if b.id == "quit" then b.confirm = ui.savedRun and "confirm.quit_run_kept" or "confirm.quit_run_ends" end
    end
end
function ui.discardSavedRun()
    if not ui.saveLocked and (ui.savedRun or love.filesystem.getInfo(RunSave.FILE)) then
        pcall(love.filesystem.remove, RunSave.FILE)
    end
    ui.savedRun = false
    ui.refreshMenus()
end
Game.onCheckpoint = function(state, kind)
    if state ~= app.game or ui.saveLocked then return end   -- (the title's swarm, a tool's game: not the player's run)
    local text, why = RunSave.snapshot(state, kind, require("version"))
    if text and pcall(love.filesystem.write, RunSave.FILE, text) then
        if not ui.savedRun then ui.savedRun = true; ui.refreshMenus() end
    else
        print("The run was not saved: " .. tostring(why))
    end
end
function ui.continueRun()
    local ok, text = pcall(love.filesystem.read, RunSave.FILE)
    local st, kind = RunSave.load(ok and text or nil, Game)
    if not st then
        ui.checkSavedRun()                              -- (kept aside, and the title says so)
        Sound.play("hit", 0.6)
        return
    end
    ui.menuArmed, ui.menu = nil, "main"
    ui.resuming = true                                 -- (the run-start reset keeps its save)
    app.game = st
    app.game:setAimAssist(app.settings.aimAssist ~= false)
    Game.resumeCheckpoint(app.game, kind)
    Sound.play("pickup")
end

-- Whether a run is saved (CONTINUE on the title). One this build can't read is
-- moved aside, never deleted (runsave.lua RunSave.check), and the title says
-- so (ui.saveNotice) until a button there is pressed. ui.saveLocked: it could
-- not be moved, so nothing is written over it.
function ui.checkSavedRun()
    local status, name = RunSave.check(love.filesystem, Game, os.date("%Y%m%d-%H%M%S"))
    ui.savedRun, ui.saveLocked = status == "ok", status == "stuck"
    if status == "aside" then
        ui.saveNotice = { key = "notice.save.aside", name = name }              -- (its words: drawn, ui.drawSaveNotice)
    elseif status == "stuck" then
        ui.saveNotice = { key = "notice.save.stuck" }
    end
    ui.refreshMenus()
end

-- That notice, or the profile's (ui.refundNotice, ui_settings.lua; the run's
-- first when both), on the title under the logo, its foot at y, over the
-- creatures in the water.
function ui.drawSaveNotice(y)
    local notice = ui.saveNotice or ui.refundNotice
    if not notice then return end
    local text = Lang.t(notice.key, notice)
    local font = fonts.small
    local w = 820
    local _, lines = Say.wrap(font, text, w - 32)
    local h = #lines * Say.height(font) + 24
    local x = (VIEW_W - w) / 2
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.95)
    love.graphics.rectangle("fill", x, y - h, w, h, 6, 6)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
    love.graphics.rectangle("line", x + 0.5, y - h + 0.5, w - 1, h - 1, 6, 6)
    love.graphics.setFont(font)
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
    Say.printf(text, x + 16, y - h + 12, w - 32, "center")
end

function ui.menuActivate(id)
    if ui.saveNotice then ui.saveNotice = nil            -- (told once: a button pressed, it goes;
    else ui.refundNotice = nil end                       -- two notices, one press each)
    if id == "continue" then ui.continueRun(); return end
    if id == "play" and ui.savedRun then                 -- (a saved run: asked first)
        if ui.menuArmed ~= "play" then ui.menuArmed = "play"; Sound.play("hit", 0.9); return end
        ui.menuArmed = nil
        ui.discardSavedRun()
    end
    if id == "play" then
        ui.menu, ui.cornerFocus = "play", nil
        Sound.play("pickup")
    elseif id == "options" then
        ui.openSettings()
    elseif id == "quit" then
        love.event.quit()
    elseif id == "collection" then
        ui.openCollection()
    end
end

function ui.menuKey(key)
    local n = #ui.MAIN_MENU
    if key == "left" or key == "a" or key == "up" or key == "w" then
        ui.menuFocus, ui.menuArmed = (ui.menuFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "right" or key == "d" or key == "down" or key == "s" then
        ui.menuFocus, ui.menuArmed = ui.menuFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.menuActivate(ui.MAIN_MENU[ui.menuFocus].id)
    elseif key == "escape" or key == "backspace" then
        local q = 1
        for i, b in ipairs(ui.MAIN_MENU) do if b.id == "quit" then q = i end end
        if ui.menuArmed then ui.menuArmed = nil; Sound.play("hit", 1.6); return end   -- (Esc first takes back a confirm)
        if ui.menuFocus ~= q then Sound.play("hit", 1.6) end
        ui.menuFocus = q                                  -- Esc finds QUIT, it does not press it
    end
end

-- The creature screen's corner button: back to the menu. (The Workshop is
-- MODIFY CREATURE now, under the creature's panel: ui.MODIFY.)
ui.CORNER = {
    { id = "back",     key = "menu.back",  lamp = "glow" },
}
-- MODIFY CREATURE: the chosen creature's Workshop, in its panel under the
-- depth picker (the owner, 2026-12-03: "relocate the customization button.
-- It should be under the creature select area and say 'modify creature'";
-- in the corner it was the mouse's alone; under the panel it fell off the
-- screen for four of the six, whose panels fill it). The pad's Triangle / Y (and Tab) opens it too, shown
-- under it (Controls.button: "tab").
ui.MODIFY = { id = "modify", key = "menu.modify", lamp = "violet" }
ui.MODIFY_H = 66                                  -- its room at the right column's foot (its key under it)
function ui.drawCorners()
    -- Stacked in the left margin, clear of the logo.
    local w = 0
    for _, b in ipairs(ui.CORNER) do w = math.max(w, ui.bigButtonW(b)) end
    for i, b in ipairs(ui.CORNER) do
        ui.placeButton("corner" .. i, b, 16 + w * 0.8 / 2, 30 + (i - 1) * 40, w, 34, ui.cornerFocus == i, 0.8, false, i + 4)
    end
end

function ui.cornerActivate(i)
    if i == 1 then
        ui.menu = "main"
        Sound.play("pickup")
    end
end

-- The pause menu ----------------------------------------------------------------
function ui.drawPauseMenu(state)
    ui.backdrop("pause", 0.86)
    love.graphics.setFont(fonts.big)
    ui.heading(Lang.t("pause.title"), 0, 112, VIEW_W, IVORY, MINT, 3)
    love.graphics.setFont(fonts.small)
    local where = { wave = state.wave or 1, level = state.level or 1, creature = Creatures.name(state.creatureId):upper() }
    local info
    if state.run and (state.run.threat or 0) > 0 then
        where.threat = Threat.name(state.run.threat):upper()
        info = Lang.t("pause.info_threat", where)
    else
        info = Lang.t("pause.info", where)
    end
    ui.shadowPrintf(info, 0, 176, VIEW_W, "center", AMBER, 0.85)
    local w, h, base = 0, 42, 1.3
    for _, b in ipairs(ui.PAUSE_MENU) do w = math.max(w, ui.bigButtonW(b)) end
    local order = {}
    for i = 1, #ui.PAUSE_MENU do
        if i ~= ui.pauseFocus then order[#order + 1] = i end
    end
    order[#order + 1] = ui.pauseFocus
    for _, i in ipairs(order) do
        ui.placeButton("pause" .. i, ui.PAUSE_MENU[i], VIEW_W / 2, 262 + (i - 1) * 76, w, h,
            ui.pauseFocus == i, base, ui.pauseArmed == i, i)
    end
end

function ui.openPause()
    ui.pauseFocus, ui.pauseArmed = 1, nil
end

-- A choice: resume, options, or (pressed twice: it asks first) leave the run.
function ui.pauseActivate(i)
    local b = ui.PAUSE_MENU[i]
    if b.confirm and ui.pauseArmed ~= i then
        ui.pauseArmed = i
        Sound.play("hit", 0.9)
        return
    end
    ui.pauseArmed = nil
    if b.id == "resume" then
        Game.keypressed(app.game, "p")
        Sound.play("pickup")
    elseif b.id == "items" then
        ui.openBody()
    elseif b.id == "options" then
        ui.openSettings()
    elseif b.id == "menu" then
        ui.toMenu()
    elseif b.id == "quit" then
        love.event.quit()
    end
end

function ui.pauseKey(key)
    local n = #ui.PAUSE_MENU
    if key == "up" or key == "w" then
        ui.pauseFocus, ui.pauseArmed = (ui.pauseFocus - 2) % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "down" or key == "s" or key == "tab" then
        ui.pauseFocus, ui.pauseArmed = ui.pauseFocus % n + 1, nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        ui.pauseActivate(ui.pauseFocus)
    elseif key == "escape" or key == "p" or key == "backspace" then
        if ui.pauseArmed then
            ui.pauseArmed = nil                           -- Esc first takes back a confirm
        else
            ui.pauseActivate(1)
        end
    end
end

return {}
