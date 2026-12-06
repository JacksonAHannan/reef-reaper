-- Reef Reaper -- the cards as drawn and the screens built of them: the pick
-- screen (a stat or graft draft: its cards, REROLL, BANISH and SKIP, its keys
-- and mouse), the card frames, tier marks, gems and faces, the Collection's
-- card, the inspect tooltips and the body screen. Split from main.lua
-- (2026-12-05); its functions fill app.ui.

local Say = require("say")
local app = require("app")
local Game = require("game")
local Sound = require("sound")
local Effects = require("effects")
local Pool = require("pool")
local Families = require("families")
local Inspect = require("inspect")
local Sprites = require("sprites")
local Cards = require("cards")
local Traits = require("traits")
local Threat = require("threat")
local Kit = require("ui_kit")
local Lang = require("lang")
local Fit = require("fit")
local VIEW_W, VIEW_H, VOID, IVORY, MINT = app.VIEW_W, app.VIEW_H, app.VOID, app.IVORY, app.MINT
local CORAL, AMBER, PANEL, VIOLET, tint, now = app.CORAL, app.AMBER, app.PANEL, app.VIOLET, app.tint, app.now
local ROMAN, fx, ui, fonts = app.ROMAN, app.fx, app.ui, app.fonts
local drawItemIconPlain = Kit.drawItemIconPlain

-- Draft screen -------------------------------------------------------------
-- After a wave: one stat upgrade pick per banked level (statbuffs.lua);
-- after a boss, a pick of its parts to graft (grafts.lua). Items are bought
-- in the shop: play opens no item pick (game.lua openDraft). Two cards (up
-- to four with the Third Eye), three buttons (reroll from a per-run supply,
-- banish, skip). Focus 1-4 is a card, 5-7 a button. Choices are refused for
-- a moment after a draft opens, so a Dash or Bomb press meant for the last
-- fish never takes a card by accident.
local DRAFT_LOCK = 0.45
-- (CARD_H was 330 until 2026-12-06: two lines taller for translations, the
-- owner's L6; the buttons under the cards moved down with them. tools/loc fit
-- measures what fits.)
local CARD_W, CARD_H, CARD_GAP, CARD_Y = 252, 372, 30, 130   -- CARD_W also sizes the buttons
-- The buttons' focus slots come after the cards (up to four, with the Third
-- Eye from the Workshop), left to right: reroll, banish, skip.
-- The buttons: reroll, banish (the card last in focus; it was REGROW
-- CHITIN until skip took that over, 2026-11-30), skip.
local DRAFT_REROLL, DRAFT_BANISH, DRAFT_SKIP = 5, 6, 7
local BTN_H, BTN_Y = 58, 518
ui.DRAFT_TIP_X, ui.DRAFT_TIP_Y = 500, BTN_Y + BTN_H + 10       -- (a first-time tip: under the buttons, clear of the stats)
ui.DRAFT_NARROW_W = 180                                          -- a card of the four-card stat pick
ui.GRAFT_CARD = { w = 240, gap = 16, h = 384, y = 148, btnY = 552 }
local RARITY_COLOR = { common = IVORY, rare = MINT, epic = VIOLET, keystone = AMBER, graft = AMBER }

local draftUI = { draft = nil, age = 0, focus = 1, denied = nil, deniedAt = 0, recede = {},
    navX = 0, navY = 0, navTimer = 0,
    lift = { 0, 0, 0, 0, 0, 0, 0 }, pulse = { 0, 0, 0, 0, 0, 0, 0 },
    pressAt = { -9, -9, -9, -9, -9, -9, -9 },
    cards = 2, cardW = CARD_W, gap = CARD_GAP, cx = VIEW_W / 2, btnW = CARD_W,
    cardH = CARD_H, cardY = CARD_Y, btnY = BTN_Y }

-- Two or three cards at full width, or four narrower ones.
local function cardX(i)
    local n, w, gap = draftUI.cards, draftUI.cardW, draftUI.gap
    local total = n * w + (n - 1) * gap
    return math.floor(draftUI.cx - total / 2) + (i - 1) * (w + gap)
end

-- The button row, left to right: reroll, banish, skip (a level pick's Skip
-- carries its stat buff).
local function draftButtons()
    if app.game and not Game.opened(app.game, "banish") then return { DRAFT_REROLL, DRAFT_SKIP } end
    return { DRAFT_REROLL, DRAFT_BANISH, DRAFT_SKIP }
end
local function buttonW() return draftUI.btnW end
local function buttonX(which)
    local list = draftButtons()
    local w, gap = buttonW(), (#list == 4) and 14 or 24
    local at = 1
    for i, b in ipairs(list) do if b == which then at = i end end
    return math.floor(draftUI.cx - (#list * w + (#list - 1) * gap) / 2) + (at - 1) * (w + gap)
end

-- Reset the focus when a new draft opens (each draft is a new table).
local function syncDraftUI()
    if app.game.draft ~= draftUI.draft then
        draftUI.draft = app.game.draft
        draftUI.age = 0                       -- seconds open, counted in love.update
        local n = app.game.draft and #app.game.draft.offers or 0
        draftUI.focus = (n > 0) and 1 or DRAFT_SKIP
        draftUI.lastCard = 1                  -- the card BANISH takes: the last one in focus
        draftUI.denied = nil
        draftUI.cards = math.max(2, n)
        -- A stat pick is laid out like the shop: the body's side on the left
        -- (the owner, 2026-12-01), the cards and buttons right of it.
        -- (A graft pick too, its graft previewed on the creature: the owner,
        -- 2026-12-03.)
        draftUI.cardW = (n >= 4) and ui.DRAFT_NARROW_W or 224
        draftUI.gap = (n >= 4) and 10 or 20
        draftUI.cx = math.floor((ui.BODY_W + VIEW_W) / 2)
        draftUI.btnW = 224
        draftUI.cardH, draftUI.cardY, draftUI.btnY = CARD_H, CARD_Y, BTN_Y
        -- A graft's text runs long: a wider, taller card, lower (its
        -- crown clear of the heading), the buttons under it.
        if app.game.draft and app.game.draft.kind == "graft" then
            local G = ui.GRAFT_CARD
            draftUI.cardW, draftUI.gap = G.w, G.gap
            draftUI.cardH, draftUI.cardY, draftUI.btnY = G.h, G.y, G.btnY
        end
        ui.DRAFT_TIP_Y = draftUI.btnY + BTN_H + 10
    end
end

local draftMoveInner
local function draftMove(dx, dy)
    local before = draftUI.focus
    draftMoveInner(dx, dy)
    if draftUI.focus ~= before then
        draftUI.pulse[draftUI.focus] = 1
        Sound.play("hit", 1.6)
    end
end

draftMoveInner = function(dx, dy)
    syncDraftUI()
    local n = #app.game.draft.offers
    local f = draftUI.focus
    local list = draftButtons()
    if f < DRAFT_REROLL then
        if dy > 0 then
            -- Down to the button under the card, by where the card sits.
            draftUI.focus = list[1 + math.min(#list - 1, math.floor((f - 1) / math.max(1, n) * #list))]
        elseif dx ~= 0 and n > 0 then
            draftUI.focus = math.max(1, math.min(n, f + dx))
        end
    else
        local at = 1
        for i, b in ipairs(list) do if b == f then at = i end end
        if dy < 0 and n > 0 then
            draftUI.focus = (at == 1) and 1 or ((at == #list) and n or math.ceil(n / 2))
        elseif dx ~= 0 then
            draftUI.focus = list[math.max(1, math.min(#list, at + dx))]
        end
    end
end

local function deny(which)
    draftUI.denied, draftUI.deniedAt = which, now()
    Sound.play("hit")
end

-- Text in a rainbow, each letter its own hue, dancing up and down.
function ui.rainbowText(text, cx, y, font, alpha, speed)
    love.graphics.setFont(font)
    local motion = not app.settings.reducedMotion
    local t = motion and now() or 0
    local w = Say.width(font, text)
    local x = math.floor(cx - w / 2)
    local n, k = 0, 0
    for _ in text:gmatch(Lang.UTF8) do n = n + 1 end
    for ch in text:gmatch(Lang.UTF8) do               -- (by letter: an accented one is two bytes or more)
        k = k + 1
        local r, g, b = fx.rainbow(k / n * 0.8 + t * (speed or 0.6))
        local dy = motion and math.floor(math.sin(t * 9 + k * 0.7) * 3 + 0.5) or 0
        love.graphics.setColor(0, 0, 0, 0.7 * (alpha or 1))
        Say.print(ch, x + 2, y + dy + 2)
        love.graphics.setColor(r, g, b, alpha or 1)
        Say.print(ch, x, y + dy)
        x = x + Say.width(font, ch)
    end
end

-- Act on a card or button (the focused one when which is nil).
local function draftActivate(which)
    syncDraftUI()
    if draftUI.age < DRAFT_LOCK then return end
    which = which or draftUI.focus
    if which < DRAFT_REROLL and app.game.draft.kind == "stat" then
        -- A level's stat upgrade (statbuffs.lua).
        local ok, kind = app.game:draftPick(which)
        if not ok then return end
        local SB = require("statbuffs")
        local S = SB.def(kind, app.game)
        app.toast = { text = SB.name(S):upper() .. ": " .. SB.short(S), color = MINT, t0 = now() }
        Sound.play("shieldup")
        Effects.gore(cardX(which) + draftUI.cardW / 2, draftUI.cardY + draftUI.cardH / 2, 2.5, Effects.ui)
        ui.spin = 1.4
        return
    end
    if which < DRAFT_REROLL then
        -- A boss's part (it announces itself: the "graft" event).
        if not app.game:draftPick(which) then return end
        Effects.gore(cardX(which) + draftUI.cardW / 2, draftUI.cardY + draftUI.cardH / 2, 2.5, Effects.ui)
        ui.spin = 1.4                                  -- the backdrop whirls
    elseif which == DRAFT_REROLL then
        if app.game:draftReroll() then
            Sound.play("pickup")
            draftUI.pressAt[DRAFT_REROLL] = now()
            ui.spin = 1.0
        else
            deny(DRAFT_REROLL)
        end
    elseif which == DRAFT_BANISH then
        local i = draftUI.lastCard or 1
        local id = app.game.draft.offers[i]
        if id and app.game:draftBanish(i) then
            draftUI.pressAt[DRAFT_BANISH] = now()
            draftUI.pulse[i] = 1
            ui.spin = 1.0
            Sound.play("pickup", 0.7)
            app.toast = { text = Lang.t("toast.banished", { card = Lang.upper(Pool.name(id)) }), color = CORAL, t0 = now() }
        else
            deny(DRAFT_BANISH)
        end
    elseif which == DRAFT_SKIP then
        -- A missing layer mended (game.lua draftSkip).
        draftUI.pressAt[DRAFT_SKIP] = now()
        local reward = app.game:skipReward()
        app.game:draftSkip()
        Sound.play("pickup")
        if reward == "chitin" then app.toast = { text = Lang.t("toast.mended"), color = MINT, t0 = now() } end
    end
end

local function draftKey(key)
    if (key == "escape" or key == "backspace") and app.game.draft and app.game.draft.fromShop then   -- (back to the Den)
        if app.game:growthBack() then Sound.play("hit", 1.2) end
        return
    end
    if key == "left" or key == "a" then draftMove(-1, 0)
    elseif key == "right" or key == "d" then draftMove(1, 0)
    elseif key == "up" or key == "w" then draftMove(0, -1)
    elseif key == "down" or key == "s" then draftMove(0, 1)
    elseif key == "return" then draftActivate()
    elseif key == "1" or key == "2" or key == "3" or key == "4" then
        if tonumber(key) <= #app.game.draft.offers then draftActivate(tonumber(key)) end
    elseif key == "r" then draftActivate(DRAFT_REROLL)
    elseif key == "i" then                               -- inspect: a tooltip on the focused thing
        ui.insp.padOn = not ui.insp.padOn
        Sound.play("hit", ui.insp.padOn and 1.4 or 1.1)
    elseif key == "b" and Game.opened(app.game, "banish") then
        if type(draftUI.focus) == "number" and draftUI.focus < DRAFT_REROLL then draftUI.lastCard = draftUI.focus end
        draftActivate(DRAFT_BANISH)
    end
end

-- Stick or D-pad: one step per push, then repeats while held.
local function updateDraftNav(dt, x, y)
    local dx, dy = 0, 0
    if math.abs(x) >= math.abs(y) then
        dx = (x > 0.5) and 1 or ((x < -0.5) and -1 or 0)
    else
        dy = (y > 0.5) and 1 or ((y < -0.5) and -1 or 0)
    end
    if dx ~= draftUI.navX or dy ~= draftUI.navY then
        draftUI.navX, draftUI.navY = dx, dy
        if dx ~= 0 or dy ~= 0 then
            draftMove(dx, dy)
            draftUI.navTimer = 0.38
        end
    elseif dx ~= 0 or dy ~= 0 then
        draftUI.navTimer = draftUI.navTimer - dt
        if draftUI.navTimer <= 0 then
            draftMove(dx, dy)
            draftUI.navTimer = 0.14
        end
    end
end

-- A card's frame (the owner, 2026-12-02: "change the borders to the color of
-- the card family"; their pick, the ornament ladder): its family's colours,
-- its rarity in the ornament (keystones wear a crown on the top edge). The
-- rarity's own frame until the family's art exists. frame: a rarity, or a
-- rarity and family ("epic_acid", from ui.frameFor).
local function drawFrame(rarity, x, y, w, h, alpha)
    if app.sprites and app.sprites:has("card_frames", rarity) then
        app.sprites:drawNineSlice("card_frames", rarity, x, y, w, h, alpha)
        local fam = rarity:match("^keystone_(%a+)$")
        if fam and app.sprites:has("card_frames", "crown_" .. fam) then
            love.graphics.setColor(1, 1, 1, alpha or 1)
            app.sprites:draw("card_frames", "crown_" .. fam, 1, x + w / 2, y)   -- (on the frame's pixel grid)
        end
    elseif rarity:find("_", 1, true) then
        drawFrame(rarity:match("^(%a+)_"), x, y, w, h, alpha)   -- (the family's art not drawn yet)
    else
        love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], alpha)
        love.graphics.rectangle("fill", x, y, w, h)
        local c = RARITY_COLOR[rarity] or IVORY
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2)
    end
end

-- The frame for card id: its rarity, in its family's colours.
function ui.frameFor(id)
    local def = Pool.def(id)
    local rarity = (def and def.rarity) or "common"
    if rarity == "graft" then rarity = "keystone" end   -- (a boss's part: crowned)
    local fam = def and def.family
    return fam and (rarity .. "_" .. fam:lower()) or rarity
end


-- A small horizontal shake for a refused button.
local function shake(which)
    if draftUI.denied ~= which then return 0 end
    local k = now() - draftUI.deniedAt
    if k > 0.3 then return 0 end
    return math.floor(math.sin(k * 60) * 6 * (1 - k / 0.3) + 0.5)
end

-- A card's tier on its frame, in its family's colours (sprites.lua
-- Sprites:drawTier, which leaves the short cards bare).
function ui.drawTierMark(id, tier, x, y, w, h)
    local def = Pool.def(id)
    if app.sprites then app.sprites:drawTier(def and def.family, tier, x, y, w, h, 1) end
end

-- The card's shared parts: frame, focus, label, icon, name, text, footnote.
-- Each family's colour (the old tags' colours, kept: VENOM violet, the
-- owner's call, 2026-11-30).
ui.TAG_COLOR = {
    VENOM = VIOLET, ACID = MINT, LIGHT = AMBER, SPORE = { 0.62, 0.9, 0.42 }, INK = { 0.38, 0.78, 1 },
    BLOOD = CORAL, SHELL = IVORY, GUT = { 0.85, 0.62, 0.5 },
}

-- The families' colours as the settings have them (FAMILY COLOURS: the
-- standard, or the colour-blind palette, families.lua Families.COLOURBLIND).
-- Every draw reads ui.TAG_COLOR, so swapping its entries recolours the
-- badges, outlines, glows and texts at once (the art's own gems stay).
ui.TAG_STANDARD = {}
for fam, c in pairs(ui.TAG_COLOR) do ui.TAG_STANDARD[fam] = c end
function ui.applyFamilyColours()
    local cb = app.settings.colourblind
    for fam, c in pairs(ui.TAG_STANDARD) do
        ui.TAG_COLOR[fam] = (cb and Families.COLOURBLIND[fam]) or c
    end
    fx.GLOW_COLOR.ACID = (not cb) and fx.GLOW_ACID or nil              -- (Acid's own glow, standard only)
end

-- ---------------------------------------------------------------------------
-- Inspecting (the UI overhaul, phase A; inspect.lua says what a thing does).
-- Screens register what can be inspected as they draw (ui.inspectable);
-- after the frame, the one under the mouse, or a pad's inspect focus, gets
-- its tooltip. The pad: on the pick screen Y / Triangle toggles a tooltip
-- on the focused thing; in play it opens YOUR BODY, where the focused entry
-- always shows one.
-- ---------------------------------------------------------------------------
ui.insp = { items = {}, padOn = false, padKey = nil }
local inspColorsSet = false
function ui.inspectable(key, x, y, w, h, info)
    local L = ui.insp.items
    L[#L + 1] = { key = key, x = x, y = y, w = w, h = h, info = info }
end

-- An info table drawn as a tooltip beside rect r (view space). Taller than
-- the screen (a long language), it widens a step at a time (WIDER) until it
-- fits: the inspect pane is where a cut card's whole text is read.
ui.TOOLTIP_WIDER = { 420, 510 }
function ui.drawTooltip(info, r)
    if not info then return end
    local W, pad = 330, 12
    local tw, h
    love.graphics.setFont(fonts.small)
    local function hgt(text, font) local _, l = Say.wrap(font, text, tw); return #l * Say.height(font) end
    local function measure()
        tw = W - pad * 2
        h = pad + Say.height(fonts.hud) + 4 + hgt(info.sub or "", fonts.small) + 8
        for _, l in ipairs(info.lines or {}) do h = h + hgt(l.text, fonts.body) + 6 end
        h = h + pad - 6
    end
    measure()
    for _, wider in ipairs(ui.TOOLTIP_WIDER) do
        if h <= VIEW_H - 16 then break end
        W = wider
        measure()
    end
    local x = r.x + r.w + 12
    if x + W > VIEW_W - 8 then x = r.x - W - 12 end
    if x < 8 then x = math.max(8, math.min(VIEW_W - W - 8, r.x + r.w / 2 - W / 2)) end
    local y = math.max(8, math.min((r.bottom or (VIEW_H - 8)) - h, r.y))
    local c = info.color or IVORY
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.97)
    love.graphics.rectangle("fill", x, y, W, h, 6, 6)
    love.graphics.setColor(c[1], c[2], c[3], 0.9)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, W - 2, h - 2, 6, 6)
    love.graphics.setLineWidth(1)
    local ty = y + pad
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    Say.printf(info.title or "", x + pad, ty, tw, "left")
    ty = ty + Say.height(fonts.hud) + 4
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.55))
    Say.printf(info.sub or "", x + pad, ty, tw, "left")
    ty = ty + hgt(info.sub or "", fonts.small) + 8
    love.graphics.setFont(fonts.body)
    for _, l in ipairs(info.lines or {}) do
        local lc = l.color or IVORY
        love.graphics.setColor(lc[1], lc[2], lc[3], 1)
        Say.printf(l.text, x + pad, ty, tw, "left")
        ty = ty + hgt(l.text, fonts.body) + 6
    end
end

-- After the frame: the tooltip for what the mouse is over (keyboard and
-- mouse), or the pad's inspect focus.
function ui.drawInspect()
    if not inspColorsSet then
        Inspect.colors({ ivory = IVORY, dim = { 0.6, 0.64, 0.7 }, mint = MINT, amber = AMBER, coral = CORAL,
            family = ui.TAG_COLOR, variant = fx.VARIANT_COLOR })
        inspColorsSet = true
    end
    local items, target = ui.insp.items, nil
    -- The mouse inspects when it is in use: not a pad player, or moved lately.
    if app.lastDevice ~= "gamepad" or now() - (ui.mouseAt or -9) < 3 then
        local mx, my = love.mouse.getPosition()
        local scale, offX, offY, scaleY = ui.letterbox()
        local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
        for i = #items, 1, -1 do
            local it = items[i]
            if vx >= it.x and vx <= it.x + it.w and vy >= it.y and vy <= it.y + it.h then target = it; break end
        end
    end
    if not target and ui.insp.padKey then
        for _, it in ipairs(items) do if it.key == ui.insp.padKey then target = it end end
    end
    if not target then return end
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.7)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", target.x - 2, target.y - 2, target.w + 4, target.h + 4, 4, 4)
    love.graphics.setLineWidth(1)
    local info = target.info
    if type(info) == "function" then info = info() end
    ui.drawTooltip(info, ui.insp.anchor or target)          -- (anchor: a screen's own place for it, YOUR BODY's)
end

-- YOUR BODY: the run's body parts and their cards, its stat buffs and its
-- family ranks, every one inspectable (I, or a pad's Y / Triangle, in play;
-- YOUR BODY in the pause menu). It pauses the run under it.
ui.body = { open = false, focus = 1, entries = {}, resume = false }
function ui.openBody()
    if not app.game then return end
    ui.body.resume = false
    if app.game.mode == "playing" or app.game.mode == "waveclear" then
        Game.keypressed(app.game, "p")
        ui.body.resume = app.game.mode == "paused"
    end
    ui.body.open, ui.body.focus = true, 1                    -- (the window opens: ui.win)
    Sound.play("pickup")
end
function ui.closeBody()
    ui.body.open = false
    if ui.body.resume and app.game and app.game.mode == "paused" then Game.keypressed(app.game, "p") end
    Sound.play("hit", 1.6)
end
function ui.bodyKey(key)
    local E, f = ui.body.entries, ui.body.focus
    if key == "escape" or key == "i" or key == "backspace" or key == "b" then ui.closeBody(); return end
    if #E == 0 then return end
    local cur = E[f] or E[1]
    -- (Across the creature window as the shop moves: the nearest the way pressed.)
    local dx = (key == "left" or key == "a") and -1 or ((key == "right" or key == "d") and 1 or 0)
    local dy = (key == "up" or key == "w") and -1 or ((key == "down" or key == "s") and 1 or 0)
    if dx ~= 0 or dy ~= 0 then
        local cx, cy = cur.x + cur.w / 2, cur.y + cur.h / 2
        local best, bestScore
        for i, e in ipairs(E) do
            if i ~= f then
                local ex, ey = e.x + e.w / 2, e.y + e.h / 2
                local along = (ex - cx) * dx + (ey - cy) * dy
                if along > 4 then
                    local score = along + 2 * (math.abs((ex - cx) * dy) + math.abs((ey - cy) * dx))
                    if not bestScore or score < bestScore then best, bestScore = i, score end
                end
            end
        end
        ui.body.focus = best or f
    end
    if ui.body.focus ~= f then Sound.play("hit", 1.6) end
end


-- An item's families for its card label: its family (a bridge's two), or
-- GUT for the neutral growth cards.
-- (Its own copy, kept per card and variant: Families.list's is shared.)
ui.cardFamCache = { holo = {}, plain = {} }
function ui.cardFamilies(id, variant)
    local which = (variant == "holo") and "holo" or "plain"
    local kept = ui.cardFamCache[which][id]
    if kept then return kept end
    local list = {}
    for k, f in ipairs(Families.list(id)) do list[k] = f end
    if #list > 0 then                                  -- (Twin Maws: no family; "Gut" is not shown)
        list.gems = {}
        for k in ipairs(list) do list.gems[k] = (which == "holo") and 2 or 1 end   -- (Iridescent counts twice)
    end
    ui.cardFamCache[which][id] = list
    return list
end

-- Whether card id counts toward family fam's rank.
function ui.countsFor(id, fam)
    for _, f in ipairs(Families.list(id)) do if f == fam then return true end end
    return false
end

-- Family gems (the systems synthesis, 2026-12-02, the owner's pick: "the
-- language"): what a card counts toward each family's rank, shown as small
-- gems in the family's colour beside its family word. A plain card one, a
-- bridge one to each of its two, an Iridescent card two. (A hand-drawn
-- ui_gems sprite, a frame a family, replaces the drawn diamond when it
-- exists.) Returns the width drawn.
ui.GEM = 11                                        -- (about the small font's capitals)
function ui.drawGems(fam, n, x, cy, alpha)
    local s, gap = ui.GEM, 2
    local c = ui.TAG_COLOR[fam] or IVORY
    for k = 1, n or 1 do
        local gx = x + (k - 1) * (s + gap) + s / 2
        if ui.has("ui_gems", fam:lower()) then
            -- (at its own size, ui.GEM: the sprite drawer's scale is the world's)
            local e = app.sprites.entities.ui_gems
            local q = e.anims[fam:lower()].quads[1]
            local sc = s / (e.w or 11)
            love.graphics.setColor(1, 1, 1, alpha or 1)
            love.graphics.draw(e.image, q, math.floor(gx - s / 2 + 0.5), math.floor(cy - s / 2 + 0.5), 0, sc, sc)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9 * (alpha or 1))
            love.graphics.polygon("fill", gx, cy - s / 2 - 1, gx + s / 2 + 1, cy, gx, cy + s / 2 + 1, gx - s / 2 - 1, cy)
            love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
            love.graphics.polygon("fill", gx, cy - s / 2, gx + s / 2, cy, gx, cy + s / 2, gx - s / 2, cy)
            love.graphics.setColor(1, 1, 1, 0.55 * (alpha or 1))
            love.graphics.rectangle("fill", gx - 1, cy - s / 2 + 1, 1, 1)
        end
    end
    return (n or 1) * (s + gap) - gap
end
function ui.gemsWidth(n) return (n or 1) * (ui.GEM + 2) - 2 end

-- The card's label line: its rarity, then its families. A family the run
-- has grown shows its count toward the next rank (VENOM 3/4) and is bright;
-- one it has not is dim; one this card would rank up is amber.
function ui.drawCardLabel(x, y, w, label, labelColor, tags)
    love.graphics.setFont(fonts.small)
    local font = fonts.small
    local parts = { { label, labelColor, 1 } }
    for k, tag in ipairs(tags or {}) do
        local n = draftUI.held and draftUI.held[tag] or 0
        local step = (tag ~= Families.GUT) and Families.nextStep(n) or nil
        local ranks = step and n + 1 >= step and Families.RANKS[tag] and Families.RANKS[tag][step]
        local text = (n > 0 and step) and (tag .. " " .. n .. "/" .. step) or tag
        parts[#parts + 1] = { text, ranks and AMBER or (ui.TAG_COLOR[tag] or IVORY), (n > 0 or ranks) and 1 or 0.5,
            gems = tags.gems and tags.gems[k], fam = tag }
    end
    -- Too wide for the card (two long tags, or the narrow four-card draft):
    -- tighten the gaps, then drop the rarity word (the frame shows it too).
    local function width(gap)
        local total = 0
        for k, p in ipairs(parts) do
            total = total + Say.width(font, p[1]) + ((k > 1) and gap or 0) + (p.gems and (4 + ui.gemsWidth(p.gems)) or 0)
        end
        return total
    end
    local gap = Say.width(font, "  ")
    if width(gap) > w - 48 then gap = Say.width(font, " ") end           -- clear of the frame's border
    if width(gap) > w - 48 and #parts > 1 then table.remove(parts, 1) end
    -- A label alone (a stat upgrade's: no tags to drop the rarity for) that is
    -- still wider than the card less its margins (as the names', w - 24), as a
    -- translation's is on the four-card pick's narrow cards: squeezed to it,
    -- not run past the frame (and on the last card, past the view). English's
    -- 141 px on the 180 px card is as before.
    if #parts == 1 and not parts[1].fam and width(0) > w - 24 then
        love.graphics.setColor(tint(parts[1][2], parts[1][3]))
        ui.fitPrintf(parts[1][1], x + 12, y, w - 24, "center")
        return
    end
    local total = width(gap)
    local px = math.floor(x + (w - total) / 2)
    for k, p in ipairs(parts) do
        if k > 1 then px = px + gap end
        love.graphics.setColor(tint(p[2], p[3]))
        Say.print(p[1], px, y)
        px = px + Say.width(font, p[1])
        if p.gems then
            px = px + 4
            px = px + ui.drawGems(p.fam, p.gems, px, y + Say.height(font) / 2 + 1, 1)
        end
    end
end

-- An item's card art (the user's playtest notes, 2026-11-29: "items should
-- all have their own card art"; the art agent draws them in batches). Its
-- full-detail frame when drawn (the user, 2026-11-30: "Full detail": 216x84,
-- shown 1:1, in sheets card_hd_01.. of up to ten, by item id), else its first
-- frame in card_art (72x28 at 3x), else nil. Returns { entity, frame, scale }.
ui.ART_W, ui.ART_H = 216, 84                    -- the window: card_hd 1:1, card_art's 72x28 at 3x
ui.HD_SHEETS = 99                               -- card_hd_01 .. as many as are drawn (a missing one is passed over; each card's look cached)
ui.cardArtCache = {}
function ui.cardArt(id)
    if not (id and app.sprites) then return nil end
    local d = Pool.def(id)
    if d and d.art then id = d.art end        -- a new card borrowing an old card's pictures (cards.lua)
    local hit = ui.cardArtCache[id]
    if hit ~= nil then return hit or nil end
    local found = false
    for k = 1, ui.HD_SHEETS do
        local name = string.format("card_hd_%02d", k)
        local e = app.sprites.entities[name]
        local a = e and e.anims.art
        local f = a and a.index and a.index[id]
        if f then
            found = { name, f, 1 }
            break
        end
    end
    if not found and app.sprites:has("card_art", "art") then
        local f = app.sprites:named("card_art", "art", id)
        if f then found = { "card_art", f, Sprites.SCALE } end
    end
    ui.cardArtCache[id] = found
    return found or nil
end

local function drawCardShell(x, y, w, frame, label, labelColor, drawIcon, name, text, tags, note, art, h, id, tier,
    variant, oneLine)
    h = h or CARD_H
    drawFrame(frame, x, y, w, h, 1)
    if id then ui.drawTierMark(id, tier, x, y, w, h) end   -- (a stat upgrade has no tier)
    local nameY = y + 108
    if art then
        -- The art in a window under the frame's top border, the rarity and
        -- tags over its dark top edge, and the icon a mark in its top-right
        -- corner. On a narrow card (the four-card pick) the window crops the
        -- art's dark sides (in whole art pixels) rather than scaling it, so
        -- its pixels stay even.
        local px = art[3]
        local aw = math.min(ui.ART_W, math.floor((w - 24) / px) * px)
        local ah = ui.ART_H
        local ax, ay = math.floor(x + (w - aw) / 2), y + 16
        local sx, sy, sw, sh = love.graphics.getScissor()
        local x1, y1 = love.graphics.transformPoint(ax, ay)
        local x2, y2 = love.graphics.transformPoint(ax + aw, ay + ah)
        love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
            math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
        local e = app.sprites.entities[art[1]]
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(e.image, e.anims.art.quads[art[2]], ax - (ui.ART_W - aw) / 2, ay, 0, art[3], art[3])
        love.graphics.setScissor(sx, sy, sw, sh)
        love.graphics.push()
        love.graphics.translate(ax + aw - 20, ay + ah - 20)
        love.graphics.scale(0.6, 0.6)
        drawIcon(0, 0)
        love.graphics.pop()
        -- A dark band under the rarity and tags, over the art's top edge.
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
        love.graphics.rectangle("fill", ax, ay, aw, Say.height(fonts.small) + 6)
        ui.drawCardLabel(x, y + 20, w, label, labelColor, tags)
        nameY = ay + ah + 10            -- clear of the art (the pixel font draws taller than it reports)
    else
        ui.drawCardLabel(x, y + 24, w, label, labelColor, tags)
        drawIcon(x + w / 2, y + 74)
    end
    -- Names wider than the card (CHITINOUS LAYER) drop to the small caps.
    local title = name:upper()
    local fits = Say.width(fonts.mid, title) <= w - 24
    local font = fits and fonts.mid or fonts.small
    love.graphics.setFont(font)
    love.graphics.setColor(tint(IVORY, 1))
    local tw = Say.width(font, title)
    if tw <= w - 24 then
        Say.printf(title, x + 10, nameY + ((fits or not fonts.pixel) and 0 or 3), w - 20, "center")
    else
        -- Too long even small (a long name with its tier, e.g. HEART OF THE
        -- EATEN III): narrowed to one line rather than wrapping onto the text.
        local sx = (w - 24) / tw
        Say.print(title, math.floor(x + w / 2 - tw * sx / 2), nameY + (fonts.pixel and 3 or 0), 0, sx, 1)
    end
    -- The text stops clear of the footnote (the user's playtest notes,
    -- 2026-11-29: "the item text always overlaps"). A text too long for the
    -- room under the tier pips starts higher, in the pips' place (a new item
    -- is always tier I); returns whether it did.
    -- (A one-line note, a family rank's, is fitted to its line: footnote().)
    local noteLines = 1
    if note and not oneLine then
        local _, nl = Say.wrap(fonts.small, note, w - 36)
        noteLines = #nl
    end
    local foot = Sprites.cardFoot(h, Say.height(fonts.small), variant)
    local function room(top) return foot - noteLines * Say.height(fonts.small) - 8 - top end
    local _, lines = Say.wrap(fonts.body, text, w - 36)
    local high = #lines * Say.height(fonts.body) > room(170)
    -- With art, the text follows the name (no pips: a levelled card's name
    -- says its tier); returned as high, so the caller draws no pips.
    local textTop = art and Sprites.cardTextTop(nameY - y + Say.height(font), #lines * Say.height(fonts.body),
        foot - (note and noteLines * Say.height(fonts.small) or 0)) or (high and 146 or 170)
    -- One fit rule (localisation, the owner's L6): a text still too long for
    -- its room is cut at a whole line, "..." after it, never drawn over the
    -- footnote; the whole of it is in the card's inspect pane.
    local floor = art and (foot - (note and noteLines * Say.height(fonts.small) or 0)) or room(0)
    local fit = math.max(1, math.floor((floor - textTop) / Say.height(fonts.body)))
    local cut = #lines > fit
    if cut then text = ui.cutText(lines, fit, w - 36, fonts.body) end
    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.88))
    Say.printf(text, x + 18, y + textTop, w - 36, "center")
    return x, y, high or art ~= nil, cut
end

-- A text's first n wrapped lines (lines: from Say.wrap), the last ending in
-- "..." (lang/en.lua "card.cut"), words dropped from it until that fits
-- width; one string, its lines joined by line breaks.
function ui.cutText(lines, n, width, font)
    local out = {}
    for k = 1, n do out[k] = lines[k] end
    local last = (out[n] or ""):gsub("%s+$", "")
    local function more(s) return Lang.t("card.cut", { text = s }) end
    while last ~= "" and Say.width(font, more(last)) > width do
        last = last:match("^(.*%S)%s+%S+$") or last:match("^(.*)" .. Lang.UTF8 .. "$") or ""
    end
    out[n] = more(last)
    return table.concat(out, "\n")
end

local function footnote(x, y, w, text, color, alpha, h, variant, oneLine)
    -- Anchored to the card's foot, above its variant's label; long ones take
    -- two lines, but a one-line note (a family rank's, already fitted) is
    -- squeezed to its line, never wrapped.
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(color, alpha or 1))
    if oneLine then
        local foot = Sprites.cardFoot(h or CARD_H, Say.height(fonts.small), variant)
        ui.fitPrintf(text, x + 18, y + foot - Say.height(fonts.small), w - 36, "center")
        return
    end
    local _, lines = Say.wrap(fonts.small, text, w - 36)
    local foot = Sprites.cardFoot(h or CARD_H, Say.height(fonts.small), variant)
    Say.printf(text, x + 18, y + foot - #lines * Say.height(fonts.small), w - 36, "center")
end

-- Tier pips under the name: the tier this card gives pulsing, the rest empty.
local function drawTierPips(x, y, w, tier)
    local pip, gap = 21, 6
    local px0 = x + w / 2 - (Pool.MAX_TIER * pip + (Pool.MAX_TIER - 1) * gap) / 2 + pip / 2
    for k = 1, Pool.MAX_TIER do
        ui.pip((k < tier) and "filled" or ((k == tier) and "next" or "empty"), px0 + (k - 1) * (pip + gap), y + 150)
    end
end

-- An item's card face at (x, y), w wide: its rarity and tags, art (or
-- icon), name, tier pips and text at its tier, and its footnote. Returns its
-- frame. The pick and the Collection draw it (its variant comes from the
-- layer: fx.CARD_SHADER).
function ui.drawItemFace(state, id, x, y, w, tier, note, noteColor, noteAlpha, variant, h, noteShort, noteBuild, noteName)
    local def = Pool.def(id)
    local rarity = def.rarity or "common"
    local frame = ui.frameFor(id)
    local title = Pool.name(id) .. ((tier > 1) and (" " .. ROMAN[tier]) or "")
    -- A narrow card (the four-card pick) shows its short text where it has
    -- one (pool.lua Pool.short; the owner's L6), its whole text in the pane.
    local creature = state and state.creatureId
    local text = (w <= ui.DRAFT_NARROW_W and Pool.short(id, creature, tier)) or Pool.text(id, creature, tier)
    -- A note with a short form (a family rank's "BLOOD 2: BLOOD FRENZY" and
    -- "BLOOD 2"; "REPLACES GULPER III" and "REPLACES GULPER") is always one
    -- line, which the text's room counts on (fit.lua Fit.note; tools/loc fit):
    -- squeezed, else its short form, else (a note that names a card) the name
    -- cut with "...", else cut. Its whole is in the card's inspect pane.
    local oneLine = note and noteShort and true or nil
    if oneLine then note = ui.fitNote(fonts.small, note, noteShort, w - 36, noteBuild, noteName) end
    local _, _, high = drawCardShell(x, y, w, frame, RARITY_COLOR[rarity] and Lang.t("rarity." .. rarity) or "", RARITY_COLOR[rarity] or IVORY,
        function(cx, cy) drawItemIconPlain(state, id, cx, cy, 1) end,
        title, text, ui.cardFamilies(id, variant), note, ui.cardArt(id), h,
        id, tier, variant, oneLine)
    if not high then drawTierPips(x, y, w, tier) end
    if note then footnote(x, y, w, note, noteColor, noteAlpha, h, variant, oneLine) end
    return frame
end

-- Where a card face's variant label sits: its centre, on a card h tall at y.
function ui.variantMarkY(y, h)
    return y + select(2, Sprites.cardFoot(h, Say.height(fonts.small), true))
end

-- The rects of a card's variant pill and FUSION mark (left unshaded).
function ui.variantMarkRect(v, cx, y)
    local V = Cards.VARIANTS[v]
    local font = fonts.small
    local w, h = Say.width(font, V and Cards.variantName(v) or "") + 24, Say.height(font) + 8
    return { cx - w / 2, y - h / 2, cx + w / 2, y + h / 2 }
end

-- The Collection's card for an item entry (its items tab, and YOUR ITEMS):
-- the item's card at its tier (I, or the run's), in the variant viewed (or
-- the run's), tilting and shaded as in a pick. A variant not yet found
-- shows faded, NOT FOUND YET. Beside it: its best win, what the variant
-- does and how many items are found in it, what III does, and what the
-- card's foot has no room for.
function ui.drawCollCard(it, px, py, pw, ph)
    local C = ui.collection
    local cx0, cy0 = px + 8, py + math.floor((ph - CARD_H) / 2)
    local v, found = it.variant, true
    if not C.held then
        local pick = ui.COLL_VARIANTS[C.variant or 1]
        v = (pick ~= "base") and pick or nil
        found = (v == nil) or (it.variants and it.variants[v]) or false
    end
    local state = C.held and app.game or nil
    local saved = draftUI.held
    draftUI.held = state and Traits.familyCounts(state) or {}
    local holes = {}
    if v then holes[1] = ui.variantMarkRect(v, cx0 + CARD_W / 2, ui.variantMarkY(cy0, CARD_H)) end
    local tx, ty = ui.cardTilt("collcard", cx0 + CARD_W / 2, cy0 + CARD_H / 2, CARD_W, CARD_H, true, 0.7)
    ui.layer("collcard", cx0, cy0, CARD_W, CARD_H, function()
        ui.drawItemFace(state, it.id, cx0, cy0, CARD_W, it.tier or 1, it.cardNote, AMBER, 0.6, v)
        if v then ui.drawVariantMark(v, cx0 + CARD_W / 2, ui.variantMarkY(cy0, CARD_H)) end
    end, nil, nil, nil, 0, 1, 0, 0.3, found and 1 or 0.4, { variant = v, tx = tx, ty = ty, holes = holes })
    draftUI.held = saved
    local font = fonts.small
    local lh = Say.height(font)
    if not found then
        local label = Lang.t("collection.not_found")
        local w, h = Say.width(font, label) + 24, lh + 10
        local mx, my = cx0 + CARD_W / 2, cy0 + CARD_H / 2
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.92)
        love.graphics.rectangle("fill", mx - w / 2, my - h / 2, w, h, h / 2, h / 2)
        love.graphics.setFont(font)
        love.graphics.setColor(tint(CORAL, 1))
        Say.printf(label, mx - w / 2, my - lh / 2 + (fonts.pixel and 1 or 0), w, "center")
    end
    -- The column beside the card, clipped to the panel.
    local sx = cx0 + CARD_W + 14
    local sw = px + pw - 8 - sx
    local y = py + 6
    local ssx, ssy, ssw, ssh = love.graphics.getScissor()
    local x1, y1 = love.graphics.transformPoint(sx - 4, py)
    local x2, y2 = love.graphics.transformPoint(sx + sw + 4, py + ph)
    love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
        math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
    love.graphics.setFont(font)
    local paras, tall = {}, 0
    local function para(text, color, alpha)
        local _, lines = Say.wrap(font, text, sw)
        paras[#paras + 1] = { text, color, alpha, #lines * lh }
        tall = tall + #lines * lh + 6
    end
    if v then
        para(fx.variantShort(v), (v == "negative") and IVORY or fx.VARIANT_COLOR[v], found and 0.95 or 0.5)
        if not C.held then
            local n, all = 0, 0
            for _, e in ipairs(ui.collList()) do
                all = all + 1
                if e.variants and e.variants[v] then n = n + 1 end
            end
            para(Lang.t("collection.variant.found", { n = n, total = all }), IVORY, 0.6)
        end
    end
    if it.atIII then para(Lang.t("collection.at_iii", { text = it.atIII }), IVORY, 0.8) end
    if it.extra then para(it.extra, MINT, 0.9) end
    local won, wonLines, head = nil, 1, 0
    if it.badge then
        won = Lang.t("collection.best_win", { depth = Lang.upper(Threat.name(it.badge)) })
        wonLines = #select(2, Say.wrap(font, won, sw - 28))
        head = math.max(28, wonLines * lh + 6)
    end
    -- (A column too tall for its panel: the best win narrowed onto one
    -- line, and the paragraphs closer.)
    local gap = 6
    if head + tall > ph then
        gap, y, wonLines, head = 2, py + 2, 1, won and 26 or 0
    end
    if won then
        ui.drawBadge(it.badge, sx + 11, y + 11, 11, true)
        local bc = fx.THREAT_COLORS[Threat.ZONES[Threat.clamp(it.badge)].zone]
        love.graphics.setColor(bc[1], bc[2], bc[3], 1)
        love.graphics.setFont(font)                    -- (the badge leaves its own small one set)
        if wonLines > 1 then
            Say.printf(won, sx + 28, y + 11 - lh / 2, sw - 28, "left")
        else
            Say.print(won, sx + 28, y + 11 - lh / 2, 0, math.min(1, (sw - 28) / Say.width(font, won)), 1)
        end
        y = y + head
    end
    love.graphics.setFont(font)
    for _, p in ipairs(paras) do
        love.graphics.setColor(tint(p[2], p[3] or 1))
        Say.printf(p[1], sx, y, sw, "left")
        y = y + p[4] + gap
    end
    love.graphics.setScissor(ssx, ssy, ssw, ssh)
end

-- The Collection's variant chips (under the items grid): BASE and each
-- variant, flowing in rows w wide from (x, y); each by name and a mark for
-- the focused item (lit when found, a ring when not); the chosen one wears
-- the lights. Returns their height; measure only draws nothing.
function ui.variantChips(it, x, y, w, measure)
    local C = ui.collection
    local font = fonts.small
    local lh = Say.height(font)
    local chipH, gap = lh + 8, 5
    local cx, cy = x, y
    for k, key in ipairs(ui.COLL_VARIANTS) do
        local name = (key == "base") and Lang.t("collection.variant.base") or Lang.upper(Cards.variantName(key))
        local cw = Say.width(font, name) + 28
        if cx > x and cx + cw > x + w then cx, cy = x, cy + chipH + gap end
        if not measure then
            local on = (C.variant or 1) == k
            local have = key == "base" or (it and it.variants and it.variants[key])
            -- The chosen chip: a brighter face and a crisp outline (a glow
            -- would spill over its neighbours).
            love.graphics.setColor(1, 1, 1, on and 0.16 or 0.05)
            love.graphics.rectangle("fill", cx, cy, cw, chipH, 4, 4)
            if on then
                love.graphics.setColor(tint(AMBER, 0.95))
                love.graphics.setLineWidth(2)
                love.graphics.rectangle("line", cx + 1, cy + 1, cw - 2, chipH - 2, 4, 4)
                love.graphics.setLineWidth(1)
            end
            local c = (key == "base" or key == "negative") and IVORY or fx.VARIANT_COLOR[key]
            local ty = cy + 4 + (fonts.pixel and 1 or 0)
            if key == "holo" then
                ui.rainbowText(name, cx + 8 + Say.width(font, name) / 2, ty, font, have and 1 or 0.45, 0.4)
            else
                love.graphics.setFont(font)
                love.graphics.setColor(c[1], c[2], c[3], (on or have) and 1 or 0.45)
                Say.print(name, cx + 8, ty)
            end
            love.graphics.setColor(c[1], c[2], c[3], have and 1 or 0.45)
            love.graphics.circle(have and "fill" or "line", cx + cw - 10, cy + chipH / 2, 3.5, 10)
            C.variantRects[k] = { cx, cy, cw, chipH }
        end
        cx = cx + cw + gap
    end
    return cy + chipH - y + 8
end

-- An offered graft: its card face (drawn as an item's).
local function drawItemCard(state, i, id)
    local def = Pool.def(id)
    local new = Lang.t("card.note.new")
    local note, noteColor, noteAlpha = new, IVORY, 0.6
    local noteShort, noteBuild, noteName             -- the note's short form (ui.drawItemFace)
    -- A note that names a card: its whole, and its short form (without the
    -- tier, for REPLACES) built for the name as given, so a cut name keeps
    -- the verb.
    local function named(key, shortKey, card, extra)
        local name = Lang.upper(Pool.name(card))
        local whole
        whole, noteShort, noteBuild = Fit.named(key, shortKey, name, extra)
        noteName = name
        return whole
    end
    -- A slot card names its slot, or what it replaces (body.lua).
    local Body = require("body")
    local slot = Body.slot(id)
    if slot and note == new then note, noteColor, noteAlpha = Lang.upper(Body.name(slot)), IVORY, 0.7 end
    local v0 = state.draft and state.draft.variants and state.draft.variants[i]
    local old = Body.replaces(state, id, v0)
    if old then
        note, noteColor, noteAlpha = named("card.note.replaces", "card.note.replaces_short", old,
            { tier = ROMAN[Pool.tier(state, old)] }), CORAL, 0.9
    end
    -- A card that ranks a family up says so (the item overhaul's preview):
    -- "VENOM 2: VIRULENCE".
    do
        local v = state.draft and state.draft.variants and state.draft.variants[i]
        local w = (v == "holo") and 2 or 1
        for _, f in ipairs(Families.list(id)) do
            local n = draftUI.held and draftUI.held[f] or 0
            for _, step in ipairs(Families.RANK_STEPS) do
                local r = Families.RANKS[f][step]
                if r and n < step and n + w >= step then
                    local words = { family = Lang.upper(Families.name(f)), step = step, rank = Lang.upper(Families.rankName(r)) }
                    note, noteColor, noteAlpha = Lang.t("card.note.rank", words), AMBER, 0.75 + 0.25 * ui.wave(5)
                    noteShort = Lang.t("card.note.rank_short", words)
                    noteBuild, noteName = nil, nil     -- (a rank note's whole is cut at its end)
                end
            end
        end
    end
    -- Twin Maws shapes a shot type (shots.lua: the Maws' globs): the card
    -- says so when the run has the other half.
    if note == new then
        if id == "twin_cannons" then
            for sid in pairs(require("shots").NOT_GLOB) do
                if Pool.held(state, sid) then
                    note, noteColor, noteAlpha = named("card.note.shapes", "card.note.shapes_short", sid), MINT, 0.8
                end
            end
        elseif require("shots").NOT_GLOB[id] then
            local by = Pool.held(state, "twin_cannons") and "twin_cannons"
            if by then
                note, noteColor, noteAlpha = named("card.note.shaped_by", "card.note.shaped_by_short", by), MINT, 0.8
            end
        end
    end
    -- Its variant and tier (game.lua dressOffers): a levelled-up card says so.
    local d = state.draft
    local variant = d and d.variants and d.variants[i]
    local tier = (d and d.tiers and d.tiers[i]) or 1
    local x, y = cardX(i), draftUI.cardY
    ui.drawItemFace(state, id, x, y, draftUI.cardW, tier, note, noteColor, noteAlpha, variant, draftUI.cardH,
        noteShort, noteBuild, noteName)
    -- ...and its variant on the foot, above the tier ornament.
    if variant then ui.drawVariantMark(variant, x + draftUI.cardW / 2, ui.variantMarkY(y, draftUI.cardH)) end
end

-- A level's stat upgrade (statbuffs.lua): a plain card, its icon borrowed
-- from the card it folded, and how many you have.
function ui.drawStatCard(state, i, kind)
    local SB = require("statbuffs")
    local S = SB.def(kind, state)
    local have = SB.count(state, kind)
    local x, y, w = cardX(i), draftUI.cardY, draftUI.cardW
    -- At its foot, the stat it changes: now, and after (the owner,
    -- 2026-12-01: "we should see how much they're buffing the creatures
    -- stats by"); every stat it changes shows by the creature, for the card
    -- in focus. Too wide for one line, the stat's name goes above.
    local changes = ui.statPreview(state, kind).changes
    local ch = changes[1]
    for _, c in ipairs(changes) do if c[1] == S.row then ch = c end end   -- (the row it is named for)
    local room = w - 36
    local one = ch and Say.width(fonts.small, ch[1] .. "  " .. ch[2] .. " > " .. ch[3]) <= room
    -- (Two lines, the stat's name above, only where the text leaves room for
    -- them; else its values alone, on one: the owner, 2026-12-04, text
    -- collided here. drawCardShell starts a tall text at 146.)
    local lh = Say.height(fonts.small)
    local _, tl = Say.wrap(fonts.body, SB.text(S) .. ".", room)
    local bare = ch and not one and 146 + #tl * Say.height(fonts.body) > CARD_H - 20 - 2 * lh - 8
    local note = ch and ((one and ch[1]) or (bare and ch[2]) or (ch[1] .. "\n" .. ch[1]))
        or ((have > 0) and Lang.t("card.stat.have", { n = have }) or Lang.t("card.note.new"))
    drawCardShell(x, y, w, "common", Lang.t("card.stat.kind"), MINT,
        function(cx, cy) drawItemIconPlain(state, S.art, cx, cy, 1) end, SB.name(S), SB.text(S) .. ".", nil, note, nil)
    if not ch then
        footnote(x, y, w, note, (have > 0) and MINT or IVORY, 0.8)
        return
    end
    love.graphics.setFont(fonts.small)
    local vals = ch[2] .. " > " .. ch[3]
    local seg = { { tint(AMBER, 0.75) }, ch[2], { tint(IVORY, 0.6) }, " > ", { tint(MINT, 1) }, ch[3] }
    local ly = y + CARD_H - 20 - ((one or bare) and 1 or 2) * lh
    local vx = x + 18
    if bare then
        local k = math.min(1, room / Say.width(fonts.small, vals))     -- (narrowed to fit)
        love.graphics.setColor(1, 1, 1, 1)
        Say.print(seg, x + w / 2 - Say.width(fonts.small, vals) * k / 2, ly, 0, k, 1)
        return
    elseif one then
        love.graphics.setColor(tint(IVORY, 0.7))
        local lw = Say.width(fonts.small, ch[1] .. "  ")
        vx = x + w / 2 - (lw + Say.width(fonts.small, vals)) / 2
        Say.print(ch[1] .. "  ", vx, ly)
        vx = vx + lw
    else
        love.graphics.setColor(tint(IVORY, 0.7))
        Say.printf(ch[1], x + 18, ly, room, "center")
        ly = ly + lh
        local k = math.min(1, room / Say.width(fonts.small, vals))     -- (narrowed to fit, rarely: two lines)
        vx = x + w / 2 - Say.width(fonts.small, vals) * k / 2
        love.graphics.setColor(1, 1, 1, 1)
        Say.print(seg, vx, ly, 0, k, 1)
        return
    end
    love.graphics.setColor(1, 1, 1, 1)
    Say.print(seg, vx, ly)
end

local function drawButtonFace(which, label, detail, enabled, detailColor, x)
    local focused = draftUI.focus == which
    -- Disabled differs in shape and colour (steel, no blood), not just dimming.
    local bw = buttonW()
    local by = draftUI.btnY
    ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), x, by, bw, BTN_H)
    love.graphics.setFont(fonts.hud)
    if focused and enabled then
        ui.heading(label, x + 6, by + 7, bw - 12, IVORY, AMBER, 2)
    else
        love.graphics.setColor(tint(IVORY, enabled and 1 or 0.6))
        ui.fitPrintf(label, x + 6, by + 7, bw - 12, "center")           -- (a translation's longer words are squeezed in)
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(detailColor or AMBER, enabled and 1 or 0.85))
    ui.fitPrintf(detail, x + 6, by + 31, bw - 12, "center")
end

local function drawButton(which, label, detail, enabled, detailColor)
    local x = buttonX(which) + shake(which)
    local focused = draftUI.focus == which
    local motion = not app.settings.reducedMotion
    -- Pressable buttons: the face rides above its shadow and presses flat
    -- onto it when used; disabled ones have no shadow.
    local pressed = (now() - draftUI.pressAt[which]) < 0.12
    local rot = motion and 0.012 * math.sin(now() * 1.6 + which * 2) or 0
    local sc = (motion and focused) and (1.03 + 0.02 * math.sin(now() * 5)) or 1
    local dy = pressed and 3 or 0
    local lift = (not enabled) and 0 or (pressed and 0.05 or (focused and 0.6 or 0.3))
    local bw = buttonW()
    ui.layer("button" .. which, x, draftUI.btnY, bw, BTN_H,
        function() drawButtonFace(which, label, detail, enabled, detailColor, x) end, nil, nil, nil,
        rot, sc, dy, lift)
    if focused then
        ui.lumenRim(x + bw / 2, draftUI.btnY + BTN_H / 2 + dy, bw * sc, BTN_H * sc, enabled and 1 or 0.45)
    end
end

local function drawDraft(state)
    syncDraftUI()
    -- BANISH takes the card last in focus (by keys, stick or mouse).
    local nOffers = state.draft and #state.draft.offers or 0
    if type(draftUI.focus) == "number" and draftUI.focus < DRAFT_REROLL then draftUI.lastCard = draftUI.focus end
    draftUI.lastCard = math.max(1, math.min(nOffers, draftUI.lastCard or 1))
    draftUI.held = Traits.familyCounts(state)
    ui.backdrop("draft", 0.9)
    local d = state.draft
    local hx, hw = ui.BODY_W, VIEW_W - ui.BODY_W          -- the header's span
    if d.kind == "stat" then
        local f = draftUI.focus
        local kind = (type(f) == "number" and f < DRAFT_REROLL) and d.offers[f] or nil
        ui.drawBodySide(state, kind and ui.statPreview(state, kind) or nil)
    else
        local f = draftUI.focus
        local id = (type(f) == "number" and f < DRAFT_REROLL) and d.offers[f] or nil
        ui.drawBodySide(state, nil, nil, nil, id)
    end

    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("draft.title", { wave = state.wave }), hx, 52, hw, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    local sub
    if (state.tierUp or 0) > 0 then
        sub = Lang.t("draft.sub.tier_up")
    elseif d.kind == "graft" then
        sub = Lang.t((state.graft and state.graft.path) and "draft.sub.graft_grow" or "draft.sub.graft")
    else
        local left = state.levelsBanked or 1
        sub = (left > 1) and Lang.t("draft.sub.grew_levels", { levels = Lang.t("shop.levels_to_spend", { count = left }) })
            or Lang.t("draft.sub.grew")
    end
    -- (Clear of the focused card's rim, which rises over the cards' top: the owner,
    -- 2026-12-04, text collided here.)
    Say.printf(sub, hx, 82, hw, "center")

    local t = now()
    -- The focused card is brought forward: bigger, higher, a deeper shadow
    -- and a rainbow rim; the others shrink back and darken. Size, position,
    -- shadow and light all mark it, so focus never rests on colour alone.
    -- It draws last, over its neighbours.
    local f = draftUI.focus
    local cardFocus = f <= #d.offers
    local order = {}
    for i = 1, #d.offers do
        if i ~= f then order[#order + 1] = i end
    end
    if cardFocus then order[#order + 1] = f end
    for _, i in ipairs(order) do
        local id = d.offers[i]
        -- Each card is dealt up from below a beat after the one before,
        -- leaning as it flies; then it sways. Taking focus gives it a
        -- pop: a squash and a wobble at two frequencies that die away.
        local back = ui.back((draftUI.age - (i - 1) * 0.07) / 0.32)
        local lift = draftUI.lift[i]
        local recede = (cardFocus and i ~= f) and (1 - lift) or 0
        draftUI.recede[i] = recede
        local offY = (1 - back) * 300 - 4 * lift + 8 * recede
        local pulse = draftUI.pulse[i]
        local e = (1 - pulse) / 3.5                    -- seconds since focus landed
        local sc = 1 + 0.08 * lift - 0.05 * recede + 0.07 * math.sin(50.8 * e) * pulse ^ 3
        local rot = 0.022 * math.sin(t * 1.1 + i * 2.1)
            + (1 - back) * 0.35 * (i - 2 + 0.5)
            + 0.06 * math.sin(40.8 * e) * pulse ^ 2 * ((i % 2 == 0) and 1 or -1)
        if app.settings.reducedMotion then
            offY, rot = 0, 0
            sc = (cardFocus and i == f) and 1.08 or ((recede > 0) and 0.95 or 1)
        end
        -- Its look: its variant's shader over the whole card, a tilt (toward
        -- the mouse in focus), its marks unshaded, darker as it recedes.
        local variant = d.variants and d.variants[i]
        local cx = cardX(i) + draftUI.cardW / 2
        local holes = {}
        local cardY, cardH = draftUI.cardY, draftUI.cardH
        if variant then holes[#holes + 1] = ui.variantMarkRect(variant, cx, ui.variantMarkY(cardY, cardH)) end
        local tx, ty = ui.cardTilt("card" .. i, cx, cardY + cardH / 2 + offY, draftUI.cardW, cardH,
            cardFocus and i == f, i * 2.1)
        ui.layer("card" .. i, cardX(i), cardY, draftUI.cardW, cardH,
            (d.kind == "stat") and ui.drawStatCard or drawItemCard, state, i, id,
            rot, sc, offY, 0.25 + lift, nil,
            { variant = variant, tx = tx, ty = ty, holes = holes, dim = 0.3 * recede })
        if cardFocus and i == f then
            ui.rainbowRim(cardX(i) + draftUI.cardW / 2, cardY + cardH / 2 + offY, draftUI.cardW, cardH, rot, sc,
                app.settings.reducedMotion and 1 or lift)
        end
    end

    local rr = state.rerolls or 0
    if d.kind == "graft" then
        drawButton(DRAFT_REROLL, Lang.t("draft.reroll"), Lang.t("draft.not_grafts"), false, IVORY)
    else
        drawButton(DRAFT_REROLL, Lang.t("draft.reroll"), Lang.t("draft.rerolls", { n = rr }), rr > 0, rr > 0 and AMBER or CORAL)
    end
    if Game.opened(state, "banish") then                 -- (not open yet: no button)
        drawButton(DRAFT_BANISH, Lang.t("draft.banish"), Lang.t((d.kind == "graft") and "draft.not_grafts" or "draft.not_stats"), false, IVORY)
    end
    -- Skip: a missing layer mended.
    local reward = app.game:skipReward()
    local skipDetail = Lang.t((reward == "chitin") and "draft.skip.chitin" or "draft.skip.nothing")
    drawButton(DRAFT_SKIP, Lang.t("draft.skip"), skipDetail, true, (reward == "chitin") and MINT or IVORY)
    love.graphics.setFont(fonts.small)

    -- What can be inspected here (inspect.lua): the cards and SKIP (the body's
    -- side shows what is grown). A pad's inspect (Y / Triangle) shows the focused one's.
    for i, id in ipairs(d.offers or {}) do
        local tier, v = (d.tiers and d.tiers[i]) or 1, d.variants and d.variants[i]
        ui.inspectable("card" .. i, cardX(i), draftUI.cardY, draftUI.cardW, draftUI.cardH, function()
            if d.kind == "stat" then return Inspect.stat(id, require("statbuffs").count(state, id), true, state) end
            return Inspect.card(state, id, tier, v)
        end)
    end
    ui.inspectable("skip", buttonX(DRAFT_SKIP), draftUI.btnY, buttonW(), BTN_H, function()
        return { title = Lang.t("draft.skip"), color = IVORY, sub = Lang.t("draft.skip.sub"),
            lines = { { text = Lang.t((app.game:skipReward() == "chitin") and "draft.skip.text_chitin" or "draft.skip.text_nothing"), color = IVORY } } }
    end)
    if ui.insp.padOn then
        local f = draftUI.focus
        ui.insp.padKey = (type(f) == "number" and f < DRAFT_REROLL and ("card" .. f))
            or (f == DRAFT_SKIP and "skip") or nil
    end
end

-- The mouse on the draft (2026-11-29; the menus already took it): hovering
-- a card or a button focuses it, as the arrows do; a click takes it, held
-- back for DRAFT_LOCK like the keys. ui.draftHit mirrors the layout of
-- drawDraft, unscaled (a focused card's swell is small).
function ui.draftHit(mx, my)
    local d = app.game and app.game.draft
    if not d then return nil end
    syncDraftUI()
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i = 1, #d.offers do
        local x = cardX(i)
        if vx >= x and vx <= x + draftUI.cardW and vy >= draftUI.cardY and vy <= draftUI.cardY + draftUI.cardH then return i end
    end
    for _, which in ipairs(draftButtons()) do
        local x = buttonX(which)
        if vx >= x and vx <= x + buttonW() and vy >= draftUI.btnY and vy <= draftUI.btnY + BTN_H then return which end
    end
    return nil
end

function ui.draftHover(which)
    local changed = draftUI.focus ~= which
    draftUI.focus = which
    if changed then
        draftUI.pulse[which] = 1
        Sound.play("hit", 1.6)
    end
end

function ui.draftClick(which)
    ui.draftHover(which)
    draftActivate(which)
end

return {
    drawFrame = drawFrame,
    drawDraft = drawDraft,
    DRAFT_SKIP = DRAFT_SKIP,
    draftUI = draftUI,
    syncDraftUI = syncDraftUI,
    updateDraftNav = updateDraftNav,
    draftKey = draftKey,
}
