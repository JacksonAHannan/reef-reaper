-- Reef Reaper -- what is drawn over the screens: the first-time tips, the
-- HUD, the footer, the themed wave's banner, the toast, and a fusion's
-- fanfare. Split from main.lua (2026-12-05); its functions fill app.ui and
-- app.fx.

local Boss = require("boss")
local Lang = require("lang")
local Tips = require("tips")
local Say = require("say")
local app = require("app")
local Save = require("save")
local Game = require("game")
local Creatures = require("creatures")
local Threat = require("threat")
local Sound = require("sound")
local Controls = require("controls")
local Pool = require("pool")
local Families = require("families")
local Kit = require("ui_kit")
local Lang = require("lang")
local VIEW_W, VIEW_H, HUD_H, FOOT_H, VOID = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H, app.VOID
local IVORY, MINT, CORAL, AMBER, PANEL, RULE = app.IVORY, app.MINT, app.CORAL, app.AMBER, app.PANEL, app.RULE
local tint, now, fx, ui, SH, fonts, prompts = app.tint, app.now, app.fx, app.ui, app.SH, app.fonts, app.prompts
local rumble = app.rumble
local drawHudIcon, hudIconName = Kit.drawHudIcon, Kit.hudIconName

-- First-time tips (tips.lua): a short note beside each part of the game the
-- first time it appears, never pausing the game or taking input; once a
-- profile, and off in the settings. One at a time, queued; a tip waits for
-- its screen. In play it shows Tips.PLAY_TIME s; on a menu screen until the
-- screen changes (or Tips.MENU_MIN s when another waits).
ui.tipQueue, ui.tipNow = {}, nil
ui.TIP_W = 340

-- The screen's kind (the shop's or draft's), as tips.lua names them.
function ui.tipKind(g)
    if g.mode == "draft" then return g.draft and g.draft.kind end
    if g.mode == "shop" and g.shop then
        return g.shop.keystones and "keystones" or g.shop.spoils and "spoils" or g.shop.molt and "molt" or "shop"
    end
    return nil
end

-- Queue tip id if this profile has yet to see it.
function ui.tip(id)
    if not Tips.due(ui.profile, app.settings.tips ~= false, id) then return end
    if ui.tipNow and ui.tipNow.id == id then return end
    for _, q in ipairs(ui.tipQueue) do if q == id then return end end
    ui.tipQueue[#ui.tipQueue + 1] = id
end

-- The tips a screen brings the first time (love.update, on a mode change).
function ui.tipsForScreen(g)
    local kind = ui.tipKind(g)
    if g.mode == "playing" and (g.wave or 1) <= 1 then
        ui.tip("eat"); ui.tip("dash")
    elseif g.mode == "descent" then
        ui.tip("descent")
    elseif g.mode == "draft" then
        if kind == "stat" then ui.tip("levels") elseif kind == "trophy" then ui.tip("trophy") end
    elseif g.mode == "shop" then
        if kind ~= "shop" and Tips.applies("variants", g) then ui.tip("variants") end   -- (a boss's shops too)
        if kind == "shop" then
            for _, id in ipairs(Tips.SHOP_ORDER) do                -- (one a visit)
                if Tips.applies(id, g) and Tips.due(ui.profile, app.settings.tips ~= false, id) then ui.tip(id); break end
            end
        elseif kind == "molt" then
            ui.tip("molt")
        elseif kind == "keystones" then
            ui.tip("keystone")
        end
    end
end

function ui.updateTips(dt)
    if not app.game then return end
    local cur = ui.tipNow
    local kind = ui.tipKind(app.game)
    if cur then
        if not Tips.fits(cur.id, app.game.mode, kind) then
            -- Its screen has gone (a pause keeps it, hidden).
            if app.game.mode ~= "paused" then ui.tipNow = nil end
        else
            if not (ui.tipHidden and app.game.mode == "shop") then cur.t = cur.t + dt end
            local waiting = false
            for _, q in ipairs(ui.tipQueue) do if Tips.fits(q, app.game.mode, kind) then waiting = true end end
            if (app.game.mode == "playing" and cur.t >= Tips.PLAY_TIME + Tips.FADE)
                or (app.game.mode ~= "playing" and (cur.t >= Tips.MENU_TIME + Tips.FADE or (waiting and cur.t >= Tips.MENU_MIN))) then
                ui.tipNow = nil
            end
        end
    end
    -- (In play a tip waits out a theme's or a champion's banner, which it
    -- would cover at a big HUD: fx.themeBanner.)
    local banner = app.game.mode == "playing" and fx.themeBanner and (now() - fx.themeBanner.t0) < fx.THEME_TIME
    if not ui.tipNow and app.settings.tips ~= false and not banner then
        for i, id in ipairs(ui.tipQueue) do
            if Tips.fits(id, app.game.mode, kind) then
                table.remove(ui.tipQueue, i)
                if Tips.due(ui.profile, true, id) then
                    local first = not next(ui.profile and ui.profile.tips or {})
                    Tips.mark(ui.profile, id)
                    if ui.profile then pcall(Save.write, love.filesystem, ui.profile) end
                    ui.tipNow = { id = id, t = 0, first = first, text = Tips.text(id, prompts(), app.game) }
                end
                break
            end
        end
    end
end

-- A tip as drawn. In play, a card under the HUD at the top right (at the
-- HUD's scale): its title over its text. On a menu screen, a strip in the
-- screen's free band (ui.tipPlace, by the screens' layouts below): the
-- title run into the text. The mint rule down its left marks a tip.
function ui.drawTip(g)
    local cur = ui.tipNow
    if not cur or g.mode == "paused" or ui.settingsOpen or ui.body.open or app.settings.tips == false
        or (ui.tipHidden and g.mode == "shop") then return end
    local pad, fh = 12, Say.height(fonts.small)
    local foot = cur.first and Lang.t("tip.foot") or ""
    local a = math.min(1, cur.t / Tips.FADE)
    local life = (g.mode == "playing") and Tips.PLAY_TIME or Tips.MENU_TIME
    a = math.max(0, math.min(a, (life + Tips.FADE - cur.t) / Tips.FADE))
    if app.settings.reducedMotion then a = (a > 0) and 1 or 0 end
    local x, y, w, S, stacked = ui.tipPlace(g)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.scale(S, S)
    local h
    if stacked then
        local _, lines = Say.wrap(fonts.small, cur.text .. foot, w - 2 * pad)
        h = pad + Say.height(fonts.hud) + 6 + #lines * fh + pad
        ui.button("normal", 0, 0, w, h, a)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], a)
        Say.print(Tips.title(cur.id), pad + 2, pad)
        love.graphics.setFont(fonts.small)
        Say.printf({ { IVORY[1], IVORY[2], IVORY[3], 0.92 * a }, cur.text, { IVORY[1], IVORY[2], IVORY[3], 0.55 * a }, foot },
            pad + 2, pad + Say.height(fonts.hud) + 6, w - 2 * pad, "left")
    else
        love.graphics.setFont(fonts.small)
        local head = Lang.t("tip.head", { title = Tips.title(cur.id) })
        local _, lines = Say.wrap(fonts.small, head .. cur.text .. foot, w - 2 * pad)
        h = #lines * fh + 2 * pad - 2
        ui.button("normal", 0, 0, w, h, a)
        Say.printf({ { AMBER[1], AMBER[2], AMBER[3], a }, head, { IVORY[1], IVORY[2], IVORY[3], 0.92 * a }, cur.text,
            { IVORY[1], IVORY[2], IVORY[3], 0.55 * a }, foot }, pad + 2, pad - 1, w - 2 * pad, "left")
    end
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.9 * a)            -- (a tip's mark: the mint rule)
    love.graphics.rectangle("fill", 0, 5, 3, h - 10)
    love.graphics.pop()
end

local function drawHUD(state)
    local capsH = Say.height(fonts.hud)
    local scoreText = string.format("%06d", math.floor(fx.scoreShown))
    local charges = state.dashCharges or 1
    local maxCharges = (state.stats and state.stats.dashCharges) or 1
    local jawCharges = state.bombCharges or 0
    local jawMax = (state.stats and state.stats.bombMax) or 3
    -- Health and chitin (W52): a chitin bar and a health bar, the health's
    -- number after them; a spare layer (Coral Heart, Leech Barb III) a chitin
    -- icon before them.
    local hpMax = (state.stats and state.stats.hpMax) or require("stats").BASE.hpMax
    local hp = math.max(0, state.hp or hpMax)
    local chitinMax = (state.stats and state.stats.chitinMax) or 0
    local chitin = math.max(0, state.chitin or 0)
    local spare = state.spare or 0
    local hpText = tostring(math.ceil(hp - 1e-6))
    local lowHp = require("clarity").low(hp, hpMax)

    -- Fit: the full layout (the bars, a slot per Jaw charge, a SCORE label)
    -- when it fits at the chosen scale, else compact counters ("X3", the
    -- health's number); and never a scale whose layout would overrun the
    -- screen.
    local scoreLabel, lvWidest = Lang.t("hud.score"), Lang.t("hud.level", { level = "00" })
    local labelW, countW = Say.width(fonts.small, scoreLabel) + 9, Say.width(fonts.small, "X0") + 6
    local hpW = Say.width(fonts.small, "000") + 6
    local core = 22 + Say.width(fonts.hud, scoreText) + 26 + 30 + Say.width(fonts.hud, lvWidest) + 10 + 72 + 10
        + Say.width(fonts.small, "+00") + 24 + 22 + 24 * maxCharges + 14 + 48 + 18
    local CH_BAR, HP_BAR = 40, 72
    local full = core + labelW + 24 * jawMax + 26 + CH_BAR + 6 + 26 + HP_BAR + hpW + 14 * spare
    local compactW = core + 24 + countW + 26 + 26 + hpW
    local want = app.settings.hudScale
    local compact = full * want > VIEW_W
    local S = math.min(want, VIEW_W / (compact and compactW or full))
    local W = VIEW_W / S

    love.graphics.push()
    love.graphics.scale(S, S)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, W, HUD_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, HUD_H - 2, W, 2)

    local midY = math.floor(HUD_H / 2)
    local ty = math.floor((HUD_H - capsH) / 2)
    local sy = ty + (fonts.pixel and 6 or 2)      -- small caps on the caps font's baseline
    local motion = not app.settings.reducedMotion

    -- The bar holds live state as icons and numbers: the score and growth on
    -- the left; chitin, the Jaw and dashes on the right. Context (the chain,
    -- the wave) and warnings sit in a quiet row just under it.
    local x = 22
    if not compact then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        Say.print(scoreLabel, x, sy)
        x = x + labelW
    end
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    Say.print(scoreText, x, ty)
    x = x + Say.width(fonts.hud, scoreText) + 26

    -- Growth: level, the meat bar (eaten meat flies into it), banked levels.
    drawHudIcon(hudIconName("meat", "scrap"), x + 12, midY, 1)
    x = x + 30
    love.graphics.setColor(tint(AMBER, 1))
    local lvText = Lang.t("hud.level", { level = state.level or 1 })
    local lp = motion and (1 + 0.5 * fx.lvPop) or 1
    Say.print(lvText, x, ty + capsH / 2, 0, lp, lp, 0, capsH / 2)
    x = x + Say.width(fonts.hud, lvWidest) + 10
    local need = Game.levelNeed(state.level or 1, state.wave, state.threat or 0)
    local fill = math.max(0, math.min(1, (state.xp or 0) / need))
    if fill < fx.barShown - 0.02 then fx.barShown = fill end     -- a level up empties it at once
    fx.barShown = fx.barShown + (fill - fx.barShown) * 0.25
    local barW = 72
    ui.bar(fx.barShown, x, midY, barW, "fill_meat", fx.barPop)
    fx.hudBarX, fx.hudBarY = (x + math.floor(barW * fx.barShown)) * S, midY * S   -- in view pixels
    local feastX = x
    x = x + barW + 10
    if (state.levelsBanked or 0) > 0 then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(MINT, 0.75 + 0.25 * ui.wave(6)))
        Say.print("+" .. state.levelsBanked, x, sy)
    end
    -- The purse: meat to spend in the shop (shop.lua).
    x = x + Say.width(fonts.small, "+00") + 6
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    local meatLabel = Lang.t("hud.meat")
    Say.print(meatLabel, x, sy)
    x = x + Say.width(fonts.small, meatLabel .. " ") + 2
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(AMBER, 1))
    Say.print(tostring(state.purse or 0), x, ty)
    x = x + Say.width(fonts.hud, tostring(state.purse or 0)) - Say.width(fonts.small, "+00")

    -- Under the bar, left: the kill chain.
    local subCy = HUD_H + 18
    local mult = state.comboMultiplier and state:comboMultiplier() or 1
    if (state.chain or 0) >= 2 then
        local pop = motion and (1 + 0.35 * app.comboPop) or 1
        drawHudIcon("combo", 22 + 12, subCy, mult > 1 and 1 or 0.6)
        local text = (mult > 1) and string.format("X%g", mult) or Lang.t("hud.chain", { n = state.chain })
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85)
        Say.print(text, 22 + 33, subCy + 3, 0, pop, pop, 0, capsH / 2)
        love.graphics.setColor(tint(mult > 1 and AMBER or IVORY, mult > 1 and 1 or 0.75))
        Say.print(text, 22 + 30, subCy, 0, pop, pop, 0, capsH / 2)
    end

    local leftEnd = x + Say.width(fonts.small, "+00")

    -- Right cluster, laid out right to left: dashes, the Jaw, chitin.
    x = W - 22
    for i = maxCharges, 1, -1 do
        x = x - 24
        drawHudIcon("dash_ready", x + 12, midY, (i <= charges) and 1 or 0.28)
    end

    -- The Jaw: a bar growing the next charge, then its charges (only a
    -- creature with a Jaw: the Moray, and the Eel's gorge).
    love.graphics.setFont(fonts.small)
    if Creatures.get(state.creatureId).jaw then
        local jawBarW = 48
        x = x - 14 - jawBarW
        -- Tired after a rescue (game.lua JAW_TIRED): the bar greyed, its
        -- rest running out, nothing growing.
        if Game.jawTired(state) then
            app.sprites.tint = { 0.5, 0.5, 0.56 }
            ui.bar(1 - (state.jawTiredT or 0) / Game.JAW_TIRED, x, midY, jawBarW, "fill_jaw")
            app.sprites.tint = nil
        else
            ui.bar(state.bombCharge or 0, x, midY, jawBarW, "fill_jaw")
        end
        love.graphics.setFont(fonts.small)
        if compact then
            x = x - countW
            love.graphics.setColor(tint(IVORY, jawCharges > 0 and 1 or 0.6))
            Say.print("X" .. jawCharges, x + 3, sy)
            x = x - 24
            drawHudIcon(hudIconName("jaw", "combo"), x + 12, midY, jawCharges > 0 and 1 or 0.4)
        else
            for i = jawMax, 1, -1 do
                x = x - 24
                local alpha = (i <= jawCharges) and (0.8 + 0.2 * ui.wave(6, i)) or 0.22
                drawHudIcon(hudIconName("jaw", "combo"), x + 12, midY, alpha)
            end
        end
    end

    x = x - 18
    -- The health's number: coral when low (clarity.lua Clarity.low).
    x = x - hpW
    love.graphics.setFont(fonts.small)
    local hpA = (lowHp >= 2 and motion) and (0.6 + 0.4 * ui.wave(6)) or 1
    love.graphics.setColor(tint((lowHp >= 1) and CORAL or IVORY, hpA))
    Say.print(hpText, x + 3, sy)
    if compact then
        x = x - 26
        drawHudIcon(hudIconName("health", "life"), x + 12, midY, 1)
        x = x - 26
        drawHudIcon(hudIconName("chitin", "deflector_charge"), x + 12, midY, chitin > 0 and 1 or 0.4)
    else
        -- The health (its ember fill, the heart left of it) and, left of
        -- that, the chitin (its mint fill).
        x = x - HP_BAR
        ui.bar(hp / math.max(1, hpMax), x, midY, HP_BAR, "fill_health", fx.hpFlash)
        x = x - 26
        drawHudIcon(hudIconName("health", "life"), x + 12, midY, 1)
        x = x - 6 - CH_BAR
        if chitinMax > 0 then
            ui.bar(chitin / chitinMax, x, midY, CH_BAR, "fill_chitin")
        end
        x = x - 26
        drawHudIcon(hudIconName("chitin", "deflector_charge"), x + 12, midY, chitin > 0 and 1 or 0.4)
        for _ = 1, spare do
            x = x - 14
            drawHudIcon(hudIconName("chitin", "deflector_charge"), x + 7, midY, 1)
        end
    end
    -- The trophies' cue row (trophyfx.lua TrophyFx.cues), left of the
    -- chitin: a small icon each that keeps a count or a state, lit while it
    -- is ready or running, with its count beside it.
    local cues = require("trophyfx").cues(state)
    if #cues > 0 then
        love.graphics.setFont(fonts.small)
        for k = #cues, 1, -1 do
            local c = cues[k]
            if c.n then
                local s = tostring(c.n)
                x = x - Say.width(fonts.small, s) - 2
                love.graphics.setColor(tint(AMBER, c.lit and 1 or 0.4))
                Say.print(s, x, sy)
            end
            x = x - 20
            love.graphics.push()
            love.graphics.translate(x + 9, midY)
            love.graphics.scale(18 / 52, 18 / 52)
            Kit.drawItemIconPlain(state, c.id, 0, 0, c.lit and 1 or 0.35)
            love.graphics.pop()
        end
        x = x - 6
    end

    -- The wave and any warning sit in the bar's middle gap when they fit, so
    -- nothing covers the mothership's lane just under the bar; whatever does
    -- not fit drops to the quiet row under the bar's right end.
    love.graphics.setFont(fonts.small)
    local waveText = state.boss and Lang.upper(Boss.name(state.boss.kind)) or Lang.t("hud.wave", { wave = math.max(1, math.floor(state.wave or 1)) })
    local runThreat = state.run and state.run.threat or 0
    if runThreat > 0 and state.mode ~= "title" then
        waveText = Lang.t("hud.wave_depth", { wave = waveText, depth = Lang.upper(Threat.name(runThreat)) })
    end
    local status, statusColor
    local live = state.mode == "playing" or state.mode == "rescue"
    if live and lowHp >= 2 then
        status, statusColor = Lang.t("hud.low_health"), CORAL
    elseif live and state.gorgeReady then
        status, statusColor = Lang.t("hud.gorge_primed"), AMBER
    end
    local gapL, gapR = leftEnd + 16, x - 16
    local subY = subCy - (fonts.pixel and 8 or 9)
    local below = W - 22
    ui.hudSubRight = false                     -- (whether the row under the bar's right end is in use: ui.tipPlace)
    if status then
        if Say.width(fonts.small, status) <= gapR - gapL then
            love.graphics.setColor(tint(statusColor, 1))
            Say.printf(status, gapL, sy, gapR - gapL, "center")
        else
            ui.shadowPrintf(status, 0, subY, below, "right", statusColor, 1)
            below = below - Say.width(fonts.small, status) - 24
            ui.hudSubRight = true
        end
    end
    if not status and Say.width(fonts.small, waveText) <= gapR - gapL then
        love.graphics.setColor(tint(IVORY, 0.75))
        Say.printf(waveText, gapL, sy, gapR - gapL, "center")
    else
        ui.shadowPrintf(waveText, 0, subY, below, "right", IVORY, 0.75)
        ui.hudSubRight = true
    end
    -- The feast stream, under the growth bar (below the boss bar in a fight).
    fx.drawFeastStream(feastX - 4, HUD_H + 8 + (state.boss and 34 or 0))
    love.graphics.pop()
end

local function drawFooter(state)
    local S = app.settings.hudScale
    local W = VIEW_W / S
    love.graphics.push()
    love.graphics.translate(0, VIEW_H - FOOT_H * S)
    love.graphics.scale(S, S)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, W, FOOT_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, 0, W, 2)

    local p = prompts()
    local draft = state.mode == "draft"
    local jawKind = Creatures.get(state.creatureId).jaw
    local jawWord = jawKind and ((jawKind == "gorge") and "gorge" or "jaw") or "none"   -- (an id: "foot.<id>")
    local cards = (draft and state.draft) and #state.draft.offers or 3
    local summary = state.mode == "gameover" or state.mode == "victory"
    local menu = (state.mode == "title" and "t" .. ui.menu) or (state.mode == "paused" and "pz") or nil
    local tide = state.mode == "tide" or state.mode == "descent"
    local descent = state.mode == "descent"
    local shop = state.mode == "shop"
    if shop and state.shop then cards = #state.shop.offers end
    local holding = shop and ui.shopHolding and ui.shopHolding()
    local fromShop = draft and state.draft and state.draft.fromShop
    local key = tostring(p) .. (draft and "d" or descent and "e" or tide and "w" or shop and "h" or summary and "s" or menu or "p") .. jawWord .. tostring(Sound.muted) .. S .. cards
        .. (fromShop and "D" or "")
        .. (holding and "H" or "")
        .. (Game.opened(state, "banish") and "" or "n")
    if key ~= ui.footerKey then
        local list
        -- (A prompt: its key, its words, its id, and the key's short name for a crowded line.)
        local function f(keyName, id, short) return { keyName, Lang.t("foot." .. id), id, short } end
        local kn, either = Controls.key, function(a, b) return Lang.t("prompt.either", { a = a, b = b }) end
        local function muteWord() return Sound.muted and "muted" or "mute" end
        if draft then
            -- Number keys reach every card: 1-4 with the Third Eye.
            local choose = p.choose:gsub("1%-3", "1-" .. cards)
            list = { f(choose, "choose"), f(p.take, "take"), f(p.reroll, "reroll"), f(p.inspect, "inspect") }
            if p.banish and Game.opened(state, "banish") then list[#list + 1] = f(p.banish, "banish") end   -- a pad reaches it on the button row
            if fromShop then list[#list + 1] = f(p.putBack, "back") end      -- (to the Den)
        elseif tide then
            list = { f((p.choose:gsub("1%-3", descent and "1-3" or "1-2")), "choose"), f(p.take, "take"), f(p.pause, "pause") }
        elseif shop then
            -- The body and the shop (ui.shopKey): pick a card up, put it down.
            local kb = p == Controls.PROMPTS.keyboard
            if holding then
                list = { f(kn(kb and "arrows" or "d_pad"), "where"), f(p.take, "put_down"), f(p.putBack, "put_back") }
            else
                list = { f(kb and either(kn("arrows"), kn("mouse")) or kn("d_pad"), "choose", kb and kn("arrows")),
                         f(kb and either(kn("enter"), kn("drag")) or p.take, "pick_up", kb and kn("enter")),
                         f(p.upgrade, "upgrade") }
                if kb then
                    list[#list + 1] = f(p.sell, "sell")
                    list[#list + 1] = f(p.reroll, "reroll")
                end
            end
        elseif menu then
            local kb = app.lastDevice == "keyboard"
            if state.mode == "paused" then
                list = { f(kn(kb and "up_down" or "d_pad"), "choose"), f(p.take, "select"), f(kb and kn("esc") or p.pause, "resume") }
            elseif ui.menu == "main" then
                list = { f(kn(kb and "arrows" or "d_pad"), "choose"), f(kb and kn("enter") or p.take, "select"), f(p.workshop, "workshop") }
            else
                list = { f(kn(kb and "left_right" or "d_pad"), "creature"), f(p.start, "hunt"), f(p.workshop, "modify"),
                         f(kb and kn("esc") or p.back, "menu") }
                if ui.aspectOpen(state.creatureId) then table.insert(list, 3, f(kb and "F" or p.reroll, "aspect")) end
            end
            if p.mute then list[#list + 1] = f(p.mute, muteWord()) end
        elseif summary then
            -- The run summary's own keys (ui.summaryKey); Esc is MAIN MENU here.
            list = { f(p.restart, "hunt_again"), f((p == Controls.PROMPTS.keyboard) and kn("esc") or p.settings, "main_menu"),
                     f(p.workshop, "workshop") }
            if p.mute then list[#list + 1] = f(p.mute, muteWord()) end
        else
            list = { f(p.move, "move"), f(p.dash, "dash") }
            if jawKind then list[#list + 1] = f(p.bomb, jawWord) end
            -- What the run's items do (ui.openHeld): a key on the keyboard,
            -- the pause menu on a gamepad.
            list[#list + 1] = f((app.lastDevice == "gamepad") and (p.body or p.inspect) or p.inspect, "your_body")   -- inspect (inspect.lua; a pad's: its map's)
            list[#list + 1] = f(p.pause, "pause")
            if p.mute then list[#list + 1] = f(p.mute, muteWord()) end
        end
        if Sound.muted and not p.mute then list[#list + 1] = f("", "muted") end
        -- At larger scales the least needed prompts drop off the end (QUIT,
        -- then MUTE unless muted, then MOVE) until the rest fits.
        local function width()
            local n = 0
            for i, kv in ipairs(list) do
                n = n + Say.width(fonts.small, ((i > 1) and "   " or "") .. kv[1] .. ((kv[1] ~= "") and "  " or "") .. kv[2])
            end
            return n
        end
        local order = { "quit", "mute", "move", "dash" }
        for _, drop in ipairs(order) do
            if width() <= W - 24 then break end
            for i = #list, 1, -1 do
                if list[i][3] == drop then table.remove(list, i) end
            end
        end
        -- Still too long (the shop's at the largest HUD): the shorter key
        -- names, and a line past even that is narrowed, never wrapped off
        -- the screen's foot.
        if width() > W - 24 then
            for _, kv in ipairs(list) do kv[1] = kv[4] or kv[1] end
        end
        ui.footerSqueeze = math.min(1, (W - 24) / width())
        local text = {}
        for i, kv in ipairs(list) do
            text[#text + 1] = { IVORY[1], IVORY[2], IVORY[3], 0.9 }
            text[#text + 1] = ((i > 1) and "   " or "") .. kv[1] .. ((kv[1] ~= "") and "  " or "")
            text[#text + 1] = (kv[3] == "muted") and { AMBER[1], AMBER[2], AMBER[3], 1 } or { IVORY[1], IVORY[2], IVORY[3], 0.6 }
            text[#text + 1] = kv[2]
        end
        ui.footerKey, ui.footerText = key, text
        -- (The build label with it: whatever redoes the footer's words, as a
        -- change of language does, redoes the label's.)
        ui.buildText = Lang.t("hud.build", { version = tostring(require("version")):upper() })
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(1, 1, 1, 1)
    local squeeze = ui.footerSqueeze or 1
    -- The settings and the Collection print their own prompts: the screen's
    -- under them (TAB WORKSHOP, Y on a pad) named keys that do something else
    -- there, so the strip keeps only the build (the Steam Deck audit).
    local quiet = ui.settingsOpen or ui.collection.open
    if quiet then
        -- (no prompts)
    elseif squeeze < 1 then
        Say.print(ui.footerText, 12, fonts.pixel and 9 or 11, 0, squeeze, 1)
    else
        Say.printf(ui.footerText, 0, fonts.pixel and 9 or 11, W, "center")
    end
    -- The build, at the left of the title's footer: a player can name it in
    -- a report (version.lua; 2026-12-05, overnight).
    if state.mode == "title" then
        local plain = {}
        for _, part in ipairs(ui.footerText) do if type(part) == "string" then plain[#plain + 1] = part end end
        local font = love.graphics.getFont()
        local left = (W - Say.width(font, table.concat(plain))) / 2
        if quiet or left > Say.width(font, ui.buildText) + 36 then          -- (only clear of the prompts: a big HUD has no room)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.35)
            Say.print(ui.buildText, 12, fonts.pixel and 9 or 11)
        end
    end
    love.graphics.pop()
end


-- The creature screen's panel and its right column. Wide enough that the
-- longest creature text still ends above the foot of the screen (at 800 the
-- Tiger's and the Moray's pushed PRESS TO HUNT and the warning off it).
ui.TITLE_W, ui.TITLE_RIGHT_W = 1040, 302

-- A first-time tip's place (ui.drawTip): x, y, width, scale, and whether it
-- stacks its title over its text. In play, under the HUD at the top right;
-- in the shop, the band between the offers (and REROLL and BANISH) and the
-- waters; on a draft, under its buttons.
function ui.tipPlace(g)
    if g.mode == "playing" then
        local S, w = app.settings.hudScale, ui.TIP_W
        local x, y = VIEW_W - 16 - w * S, math.floor(HUD_H * S) + 14
        -- A boss's or a champion's bar under the HUD (fx.drawBossBar,
        -- fx.drawChampionBar; the wider, 420): a big HUD's tip reaches it, so
        -- it sits below the bar and its OPEN line instead (2026-12-05).
        local e = g.championAt
        local bar = g.boss or (e and not e.dead and e.state ~= "queued")
        if bar and x < (VIEW_W + 420) / 2 + 12 then y = math.floor(HUD_H * S) + 70 end
        -- The wave (or a status) dropped to the row under the HUD's right
        -- end, where the tip sits: below that row (drawHUD).
        if ui.hudSubRight then y = math.max(y, math.floor((HUD_H + 30) * S) + 8) end
        return x, y, w, S, true
    elseif g.mode == "shop" then
        -- (A panel grown into this band, or a column beside it: the tip keeps
        -- to the other side.)
        local y = SH.BTN_Y + SH.BTN_H + 8
        if (SH.ui.sideBottom or 0) > y then return SH.PANE_X, y, SH.PANE_W, 1, false end
        local right = ((SH.ui.paneBottom or 0) > y) and (SH.PANE_X - 8) or SH.VR
        return SH.GRID_X, y, right - SH.GRID_X, 1, false
    elseif g.mode == "descent" then                          -- (under the three cards)
        return 120, ui.DESCENT_Y + ui.descentH() / 2 + 36, VIEW_W - 240, 1, false
    end
    return ui.DRAFT_TIP_X, ui.DRAFT_TIP_Y, VIEW_W - 16 - ui.DRAFT_TIP_X, 1, false
end

-- A short line after a pick ("RAPID FIRE II", or an evolution).
-- A themed wave's banner (the owner, 2026-12-04: themed waves "that feel
-- distinct and unique"): its name and what it does, swelling in across the
-- upper water and fading after FX.THEME_TIME s.
fx.THEME_TIME = 3.0
function fx.drawThemeBanner()
    local b = fx.themeBanner
    if not b then return end
    local t = now() - b.t0
    if t > fx.THEME_TIME then fx.themeBanner = nil; return end
    local a = math.min(1, t / 0.25) * math.min(1, (fx.THEME_TIME - t) / 0.6)
    local s = app.settings.reducedMotion and 1 or (1 + 0.25 * math.max(0, 1 - t / 0.3) ^ 2)
    love.graphics.push()
    -- (Lower by what a larger HUD adds, clear of a champion's bar under it.)
    love.graphics.translate(VIEW_W / 2, 150 + math.floor(HUD_H * (app.settings.hudScale - 1)))
    love.graphics.scale(s, s)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.55 * a)
    love.graphics.rectangle("fill", -VIEW_W / 2, -46, VIEW_W, 104)
    love.graphics.setFont(fonts.big)
    ui.heading(b.name, -VIEW_W / 2, -40, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    ui.shadowPrintf(b.blurb or "", -VIEW_W / 2, 26, VIEW_W, "center", IVORY, 0.85 * a)
    love.graphics.pop()
end

local function drawToast()
    if not app.toast then return end
    local k = (now() - app.toast.t0) / (app.toast.life or 2.4)
    if k >= 1 then app.toast = nil; return end
    local a = (k < 0.8) and 1 or (1 - (k - 0.8) / 0.2)
    -- (a tide's: its danger and reward on a line under its name)
    local two = app.toast.danger and app.toast.reward
    local gap = "     "
    local subW = two and Say.width(fonts.small, app.toast.danger .. gap .. app.toast.reward) or 0
    love.graphics.setFont(fonts.mid)
    local w, h = math.max(Say.width(fonts.mid, app.toast.text), subW) + 60, two and 76 or 48
    -- (Grown from its top edge, which moves down with the theme banner above
    -- it: a larger HUD never lays it over the banner's line.)
    local x, y = math.floor((VIEW_W - w) / 2), 210 + math.floor(HUD_H * (app.settings.hudScale - 1))
    local S = math.min(app.settings.hudScale, (VIEW_W - 20) / w)
    love.graphics.push()
    love.graphics.translate(VIEW_W / 2, y)
    love.graphics.scale(S, S)
    love.graphics.translate(-VIEW_W / 2, -y)
    ui.button("normal", x, y, w, h, a)
    love.graphics.setColor(app.toast.color[1], app.toast.color[2], app.toast.color[3], a)
    local ty = two and (y + 8) or (y + math.floor((h - Say.height(fonts.mid)) / 2))
    Say.printf(app.toast.text, 0, ty, VIEW_W, "center")
    if two then
        love.graphics.setFont(fonts.small)
        local sx = math.floor((VIEW_W - subW) / 2)
        local sy = y + h - Say.height(fonts.small) - 10
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], a)
        Say.print(app.toast.danger, sx, sy)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
        Say.print(app.toast.reward, sx + Say.width(fonts.small, app.toast.danger .. gap), sy)
    end
    love.graphics.pop()
end

-- A fusion's fanfare (the owner, 2026-12-04: "there should be an animation
-- with a lot of fanfare when this happens"; their pick: a full-screen
-- moment). The screen dims; the two cards fly in from the sides, circle each
-- other faster and tighter as the charge builds, and crash in a white flash
-- and a burst of their families' colours; the fused card pops up, its
-- partner stacked behind it, under FUSION and the duo's name, with the two
-- cards' names and the duo's rule. A press before the crash goes to the
-- crash; after it, ends it. One at a time (ui.fuseShow, a queue).
ui.FUSE = { fly = 0.55, orbit = 0.75, hold = 2.2, w = 168, h = 224, cy = 336 }
ui.fuseShow, ui.fuseBits = {}, {}
function ui.queueFusion(e)
    ui.fuseShow[#ui.fuseShow + 1] = { duo = e.duo, a = e.a, b = e.b, slot = e.slot }
end
function ui.fusionActive() return ui.fuseShow[1] ~= nil end
function ui.fusionSkip()
    local f = ui.fuseShow[1]
    if not (f and f.t0) then return f ~= nil end
    local F = ui.FUSE
    local t, crash = now() - f.t0, F.fly + F.orbit
    if t < 0.25 then return true end                 -- (a press as it opens: kept from skipping it)
    if t < crash then f.t0 = now() - crash
    else table.remove(ui.fuseShow, 1); ui.fuseBits = {} end
    return true
end
-- Its pixels: art-pixel squares flung out and fading.
function ui.fuseBitsAt(x, y, n, colors, speed)
    for _ = 1, n do
        local a = math.random() * 2 * math.pi
        local v = speed * (0.35 + 0.65 * math.random())
        ui.fuseBits[#ui.fuseBits + 1] = { x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v,
            c = colors[math.random(#colors)], life = 0.5 + 0.6 * math.random(), t = 0 }
    end
end
function ui.drawFusion(state)
    local f = ui.fuseShow[1]
    if not (f and state) then return end
    local Fuse = require("fuse")
    local D = Fuse.DUOS[f.duo]
    if not D then table.remove(ui.fuseShow, 1); return end
    local F = ui.FUSE
    if not f.t0 then
        f.t0 = now()
        Sound.play("jelly_charge", 0.8)
    end
    local t, crash = now() - f.t0, F.fly + F.orbit
    if t >= crash + F.hold then
        table.remove(ui.fuseShow, 1)
        ui.fuseBits = {}
        return
    end
    local motion = not app.settings.reducedMotion
    local ca, cb = ui.TAG_COLOR[D.fams[1]] or AMBER, ui.TAG_COLOR[D.fams[2]] or MINT
    local cx, cy, cw, ch = VIEW_W / 2, F.cy, F.w, F.h
    local dim = math.min(1, t / 0.3) * math.min(1, (crash + F.hold - t) / 0.35)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.88 * dim)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    local sx, sy = 0, 0
    if motion and t >= crash and t < crash + 0.45 then
        local k = 1 - (t - crash) / 0.45
        sx, sy = (math.random() * 2 - 1) * 12 * k, (math.random() * 2 - 1) * 12 * k
    end
    love.graphics.push()
    love.graphics.translate(sx, sy)
    local function card(id, key, x, y, rot, sc, alpha, whole)
        local part = SH.Body.slot(id)
        SH.drawCard(state, key, id, Pool.tier(state, id), state.variants and state.variants[id], x - cw / 2, y - ch / 2,
            cw, ch, Lang.upper(SH.Body.name(part or "MAW")), ui.TAG_COLOR[Families.of(id)],
            { rot = rot, sc = sc or 1, lift = 0.6, alpha = alpha or 1, single = not whole })
    end
    local dt = love.timer.getDelta()
    if t < crash then
        local ax, ay, bx, by, rot
        if t < F.fly then
            local k = 1 - (1 - t / F.fly) ^ 3
            ax, bx = -cw + (cx - 190 + cw) * k, VIEW_W + cw - (VIEW_W + cw - cx - 190) * k
            ay, by, rot = cy, cy, (1 - k) * 0.5
        else
            local k = (t - F.fly) / F.orbit
            local ang = math.pi * 3.5 * k * k
            local r = 190 * (1 - k) ^ 1.4
            ax, ay = cx - math.cos(ang) * r, cy - math.sin(ang) * r * 0.45
            bx, by = cx + math.cos(ang) * r, cy + math.sin(ang) * r * 0.45
            rot = 0.35 * math.sin(ang)
            if motion then
                ui.fuseBitsAt(ax, ay, 2, { ca }, 60)
                ui.fuseBitsAt(bx, by, 2, { cb }, 60)
            end
            -- The charge: a light growing between them.
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, 0.5 * k)
            love.graphics.draw(fx.glowTex(), cx, cy, 0, (40 + 160 * k) / 32, (40 + 160 * k) / 32, 16, 16)
            love.graphics.setBlendMode("alpha")
        end
        card(f.a, "fuse:a", ax, ay, rot)
        card(f.b, "fuse:b", bx, by, -rot)
    else
        if not f.crashed then
            f.crashed = true
            Sound.play("bossdeath", 0.7)
            Sound.play("levelup", 1)
            ui.fuseBitsAt(cx, cy, motion and 110 or 30, { ca, cb, IVORY, AMBER }, 520)
            rumble(1.0, 1.0, 0.35)
        end
        local k = t - crash
        local pop = motion and (1 + 0.3 * math.exp(-k * 6) * math.cos(k * 16)) or 1
        love.graphics.setBlendMode("add")
        love.graphics.setColor(ca[1], ca[2], ca[3], 0.35)
        love.graphics.draw(fx.glowTex(), cx - 30, cy, 0, 300 / 32, 300 / 32, 16, 16)
        love.graphics.setColor(cb[1], cb[2], cb[3], 0.35)
        love.graphics.draw(fx.glowTex(), cx + 30, cy, 0, 300 / 32, 300 / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        card(f.a, "fuse:ab", cx, cy, 0, pop, 1, true)                    -- (the one combined card)
        ui.lumenRim(cx, cy, cw * pop + 18, ch * pop + 18, 1)
        local ta = math.min(1, k / 0.3)
        love.graphics.setFont(fonts.mid)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], ta)
        Say.printf(Lang.t("fuse.title"), 0, 70, VIEW_W, "center")
        love.graphics.setFont(fonts.big)
        ui.heading(Lang.upper(Fuse.name(f.duo)), 0, 100, VIEW_W, ca, cb, 4)
        love.graphics.setFont(fonts.small)
        ui.shadowPrintf(Lang.t("fuse.pair", { a = Lang.upper(Pool.name(f.a)), b = Lang.upper(Pool.name(f.b)) }), 0, cy + ch / 2 + 26,
            VIEW_W, "center", IVORY, 0.85 * ta)
        love.graphics.setFont(fonts.body)
        ui.shadowPrintf(Fuse.text(f.duo, state.creatureId), VIEW_W / 2 - 320, cy + ch / 2 + 54, 640, "center", MINT, ta)
        if k > 1.0 then
            love.graphics.setFont(fonts.small)
            ui.shadowPrintf(Lang.t(app.lastDevice == "gamepad" and "prompt.any_button" or "prompt.any_key"),
                0, VIEW_H - FOOT_H - 34, VIEW_W, "center", IVORY, 0.5 + 0.3 * ui.wave(2))
        end
    end
    -- Its pixels.
    for i = #ui.fuseBits, 1, -1 do
        local b = ui.fuseBits[i]
        b.t = b.t + dt
        if b.t >= b.life then
            table.remove(ui.fuseBits, i)
        else
            b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
            b.vx, b.vy = b.vx * (1 - 2.5 * dt), b.vy * (1 - 2.5 * dt)
            love.graphics.setColor(b.c[1], b.c[2], b.c[3], 1 - b.t / b.life)
            love.graphics.rectangle("fill", math.floor(b.x / 3) * 3, math.floor(b.y / 3) * 3, 3, 3)
        end
    end
    love.graphics.pop()
    -- The crash's white flash (softer with reduced flashes).
    if t >= crash and t < crash + 0.4 then
        local a = (1 - (t - crash) / 0.4) * (app.settings.reduceFlash and 0.3 or 0.9)
        if not motion then a = a * 0.5 end
        love.graphics.setColor(1, 1, 1, a)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
end

return {
    drawToast = drawToast,
    drawHUD = drawHUD,
    drawFooter = drawFooter,
}
