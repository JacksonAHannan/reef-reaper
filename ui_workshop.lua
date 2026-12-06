-- Reef Reaper -- the workshop (workshop.lua): each creature's tree on a 5 x 4
-- grid of tiles, buying (hold to keep buying), the families page, its keys
-- and mouse. Split from main.lua (2026-12-05); its functions fill app.ui.
-- The tree screen (2026-12-06, research/workshop-incremental.md section 7):
-- a revealed node shows its name, level and next price; the next step out a
-- "?" tile; arrows or the D-pad move between tiles, Q/E (PageUp/PageDown, a
-- pad's shoulders) turn the page, as the Collection does.

local Families = require("families")
local Workshop = require("workshop")
local Creatures = require("creatures")
local Milestones = require("milestones")
local Save = require("save")
local Sound = require("sound")
local Say = require("say")
local app = require("app")
local Kit = require("ui_kit")
local Lang = require("lang")
local Controls = require("controls")
local VIEW_W, VIEW_H, IVORY, MINT, CORAL = app.VIEW_W, app.VIEW_H, app.IVORY, app.MINT, app.CORAL
local AMBER, tint, now, ui, fonts, prompts = app.AMBER, app.tint, app.now, app.ui, app.fonts, app.prompts
local drawPanel, drawFocus = Kit.drawPanel, Kit.drawFocus

-- The tree pages' panel, and its grid: tiles TILE_W x TILE_H, PITCH_X and
-- PITCH_Y apart, from GRID_Y below the panel's top.
ui.TREE_W, ui.TREE_H = 1040, 668
local TILE_W, TILE_H, PITCH_X, PITCH_Y, GRID_Y = 184, 56, 204, 92, 122
local BACK_W, BACK_H = 300, 30
-- Holding the buy key: the first repeat after HOLD_FIRST s, then every HOLD_NEXT.
local HOLD_FIRST, HOLD_NEXT = 0.4, 0.12

local function families() return ui.workshopCreature == "families" end

-- The panel's size and place for the page shown.
local function panel()
    local w, h = ui.TREE_W, ui.TREE_H
    if families() then w, h = ui.WORKSHOP_W, ui.WORKSHOP_H end
    return (VIEW_W - w) / 2, (VIEW_H - h) / 2, w, h
end

-- A Pearl count to show: grouped below 100,000 (12,340), then short (123K, 26.5M).
-- n Pearls in words ("1 PEARL", "12,340 PEARLS", "26.5M PEARLS").
local function pearls(n)
    return Lang.t("workshop.pearls", { n = ui.pearlCount(n), count = math.floor(tonumber(n) or 0) })
end

function ui.pearlCount(n)
    n = math.floor(tonumber(n) or 0)
    local function short(v, unit)
        local s = (v < 100) and string.format("%.1f", v) or string.format("%d", math.floor(v))
        return (s:gsub("%.0$", "")) .. unit
    end
    if n >= 1e12 then return short(n / 1e12, "T") end
    if n >= 1e9 then return short(n / 1e9, "B") end
    if n >= 1e6 then return short(n / 1e6, "M") end
    if n >= 1e5 then return short(n / 1e3, "K") end
    local s = tostring(n)
    while true do
        local t, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        s = t
        if k == 0 then break end
    end
    return s
end

-- The creature whose tree the panel shows (each has its own; the user's
-- playtest notes, 2026-11-29), and its levels.
local function creature() return ui.workshopCreature or "spitfin" end
local function levels() return Workshop.levels(ui.profile, creature()) end

-- The families page's rows (its families, then BACK).
function ui.workshopOrder()
    if families() then return Families.ORDER end
    return Workshop.orderFor(creature())
end
function ui.workshopRows() return #Families.ORDER + 1 end

-- The Workshop's pages: each creature's tree, then FAMILIES (the card
-- expansion, bought by family: milestones.lua; the owner's pick, 2026-12-02).
function ui.workshopCycle(cur, step)
    local pages = {}
    for _, id in ipairs(Creatures.ORDER) do pages[#pages + 1] = id end
    pages[#pages + 1] = "families"
    local at = 1
    for i, id in ipairs(pages) do if id == cur then at = i end end
    return pages[(at - 1 + step) % #pages + 1]
end

-- The tiles drawn on a creature's page: { node, state, x, y }, state "open"
-- or "unknown" (workshop.lua Workshop.state). by[id] finds one.
function ui.workshopTiles(x, y)
    local out, by = {}, {}
    local lv = levels()
    for _, n in ipairs(Workshop.layout(creature())) do
        local st = Workshop.state(lv, creature(), n.id)
        if st then
            local t = { node = n, id = n.id, state = st,
                x = x + 20 + (n.col - 1) * PITCH_X, y = y + GRID_Y + (n.row - 1) * PITCH_Y }
            out[#out + 1] = t
            by[n.id] = t
        end
    end
    out.by = by
    return out
end

-- (Above the footer's room for two lines: a longer language's keys wrap.)
local function backRect(x, y, w, h)
    return x + (w - BACK_W) / 2, y + h - 98, BACK_W, BACK_H
end

function ui.buyFamily(i)
    local ok, why = Milestones.buyFamily(ui.profile, Families.ORDER[i])
    if ok then
        pcall(Save.write, love.filesystem, ui.profile)
        ui.syncUnlocks()
        ui.workshopBought, ui.workshopDenied = { row = i, t0 = now() }, nil
        Sound.play("bombready")
    else
        ui.workshopDenied = { row = i, t0 = now(), why = (why == "open") and "open" or "pearls" }
        Sound.play("hit", 0.6)
    end
end

function ui.openWorkshop(creatureId)
    ui.workshopCreature = creatureId or (app.game and app.game.creatureId) or "spitfin"
    ui.workshopOpen, ui.workshopFocus, ui.workshopNode = true, 1, "teeth"
    ui.workshopT0, ui.workshopBought, ui.workshopDenied, ui.workshopHold = now(), nil, nil, nil
    ui.workshopRevealed = {}
    Sound.play("pickup")
end

-- The profile changed: save it and hand the next run its Workshop (and an
-- aspect, when the aspect node opened one).
function ui.workshopChanged()
    pcall(Save.write, love.filesystem, ui.profile)
    if ui.syncUnlocks then ui.syncUnlocks()
    elseif app.game then app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile)) end
end

-- Buy a level of node id in the shown creature's tree. Returns whether it
-- was bought. quiet: a held repeat's (no refusal sound).
function ui.buyWorkshop(id, quiet)
    local c = creature()
    local before = {}
    for _, n in ipairs(Workshop.layout(c)) do before[n.id] = Workshop.state(levels(), c, n.id) end
    local ok, why = Workshop.buy(ui.profile, c, id)
    if ok then
        ui.workshopChanged()
        ui.workshopBought, ui.workshopDenied = { row = id, t0 = now() }, nil
        -- The nodes it revealed fade in.
        ui.workshopRevealed = ui.workshopRevealed or {}
        for _, n in ipairs(Workshop.layout(c)) do
            local st = Workshop.state(levels(), c, n.id)
            if st ~= before[n.id] then ui.workshopRevealed[n.id] = now() end
        end
        Sound.play("bombready")
    else
        ui.workshopDenied = { row = id, t0 = now(), why = why }
        if not quiet then Sound.play("hit", 0.6) end
    end
    return ok
end

-- The tile nearest the focused one in direction (dx, dy): its row or
-- column first, then the nearest along the way. nil when none.
local function nearest(from, dx, dy)
    local cur = Workshop.layout(creature()).by[from]
    if not cur then return nil end
    local best, bestScore
    for _, n in ipairs(Workshop.layout(creature())) do
        if n.id ~= from and Workshop.state(levels(), creature(), n.id) then
            local ax, ay = n.col - cur.col, n.row - cur.row
            local along = ax * dx + ay * dy
            if along > 0 then
                local across = math.abs(ax * dy) + math.abs(ay * dx)
                local score = across * 100 + along
                if not bestScore or score < bestScore then best, bestScore = n.id, score end
            end
        end
    end
    return best
end

local function turnPage(step)
    ui.workshopCreature = ui.workshopCycle(ui.workshopCreature, step)
    ui.workshopFocus = math.min(ui.workshopFocus or 1, ui.workshopRows())
    if not families() then
        local by = Workshop.layout(creature()).by
        if ui.workshopNode ~= "back" and not (by[ui.workshopNode] and Workshop.state(levels(), creature(), ui.workshopNode)) then
            ui.workshopNode = "teeth"
        end
    end
    ui.workshopBought, ui.workshopDenied, ui.workshopHold, ui.workshopRevealed = nil, nil, nil, {}
    Sound.play("hit", 1.6)
end

local function close()
    ui.workshopOpen, ui.workshopHold = false, nil
    Sound.play("pickup")
end

-- The families page's keys: up/down the rows, left/right or Q/E the pages.
local function familiesKey(key)
    local n, rows = #Families.ORDER, ui.workshopRows()
    if key == "up" or key == "w" or key == "down" or key == "s" then
        local d = (key == "up" or key == "w") and -1 or 1
        ui.workshopFocus = (ui.workshopFocus - 1 + d) % rows + 1
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        if ui.workshopFocus <= n then ui.buyFamily(ui.workshopFocus) else close() end
    end
end

-- source: what pressed the buy ("key", "pad" or "mouse"), so a hold repeats
-- only while that one stays down.
function ui.workshopKey(key, source)
    if key == "escape" or key == "tab" or key == "backspace" then return close() end
    if key == "q" or key == "pageup" or key == "e" or key == "pagedown" then
        return turnPage((key == "q" or key == "pageup") and -1 or 1)
    end
    if families() then
        if key == "left" or key == "a" or key == "right" or key == "d" then
            return turnPage((key == "left" or key == "a") and -1 or 1)
        end
        return familiesKey(key)
    end
    local dirs = { left = { -1, 0 }, a = { -1, 0 }, right = { 1, 0 }, d = { 1, 0 },
        up = { 0, -1 }, w = { 0, -1 }, down = { 0, 1 }, s = { 0, 1 } }
    local dir = dirs[key]
    if dir then
        local at = ui.workshopNode
        if at == "back" then
            if dir[2] < 0 then ui.workshopNode = ui.workshopLastNode or "teeth" end
        else
            local to = nearest(at, dir[1], dir[2])
            if to then
                ui.workshopNode = to
            elseif dir[2] > 0 then
                ui.workshopLastNode, ui.workshopNode = at, "back"
            end
        end
        ui.workshopHold = nil
        if ui.workshopNode ~= at then Sound.play("hit", 1.6) end
    elseif key == "return" or key == "kpenter" or key == "space" then
        local id = ui.workshopNode
        if id == "back" then return close() end
        ui.buyWorkshop(id)
        ui.workshopHold = { id = id, next = now() + HOLD_FIRST, source = source or "key" }
    end
end

-- Whether the press that started a hold is still down.
local function stillDown(source)
    if source == "mouse" then return love.mouse.isDown(1) end
    if source == "pad" then
        for _, js in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
            if js:isGamepad() and js:isGamepadDown("a") then return true end
        end
        return false
    end
    return love.keyboard.isDown("return", "kpenter", "space")
end

-- Each frame: a held buy key buys again (HOLD_FIRST, then every HOLD_NEXT)
-- while the focus stays and the Pearls last.
function ui.updateWorkshop()
    local hold = ui.workshopHold
    if not (ui.workshopOpen and hold) then return end
    if hold.id ~= ui.workshopNode or families() or not stillDown(hold.source) then
        ui.workshopHold = nil
        return
    end
    if now() >= hold.next then
        if ui.buyWorkshop(hold.id, true) then hold.next = now() + HOLD_NEXT else ui.workshopHold = nil end
    end
end

-- The mouse (2026-12-05, overnight: a click on a creature's UPGRADES opened
-- the Workshop, then the mouse did nothing): the tile or row under the
-- pointer takes the focus and a click buys as Enter does (holding the button
-- keeps buying); the "<" and ">" beside the page's name turn the page.
-- Returns "page", -1/1; "node", id; "back"; or "row", i (the families page).
function ui.workshopHit(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local x, y, w, h = panel()
    if vy >= y + 56 and vy <= y + 68 + Say.height(fonts.hud) then
        local name = families() and Lang.t("workshop.families") or Lang.upper(Creatures.name(creature()))
        local nameW, arrowW = Say.width(fonts.hud, name), Say.width(fonts.hud, "<")
        local lx, gx = x + w / 2 - nameW / 2 - 34, x + w / 2 + nameW / 2 + 20
        if vx >= lx - 14 and vx <= lx + arrowW + 14 then return "page", -1 end
        if vx >= gx - 14 and vx <= gx + arrowW + 14 then return "page", 1 end
        return nil
    end
    if families() then
        local n, top, gap = #Families.ORDER, y + 120, 4
        local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
        local rowW, rx = w - 100, x + 50
        if vx < rx or vx > rx + rowW or vy < top then return nil end
        local i = math.floor((vy - top) / (rowH + gap)) + 1
        if i > ui.workshopRows() or vy > top + (i - 1) * (rowH + gap) + rowH then return nil end
        return "row", i
    end
    for _, t in ipairs(ui.workshopTiles(x, y)) do
        if vx >= t.x and vx <= t.x + TILE_W and vy >= t.y and vy <= t.y + TILE_H then return "node", t.id end
    end
    local bx, by, bw, bh = backRect(x, y, w, h)
    if vx >= bx and vx <= bx + bw and vy >= by and vy <= by + bh then return "back" end
    return nil
end

function ui.workshopMouseMoved(mx, my)
    local what, i = ui.workshopHit(mx, my)
    if what == "row" and i ~= ui.workshopFocus then
        ui.workshopFocus = i
        Sound.play("hit", 1.6)
    elseif (what == "node" or what == "back") and (i or "back") ~= ui.workshopNode then
        ui.workshopNode, ui.workshopHold = i or "back", nil
        Sound.play("hit", 1.6)
    end
end

function ui.workshopMousePressed(mx, my, button)
    if button ~= 1 then return end
    local what, i = ui.workshopHit(mx, my)
    if what == "page" then
        ui.workshopKey((i < 0) and "q" or "e")
    elseif what == "row" then
        ui.workshopFocus = i
        ui.workshopKey("return")
    elseif what == "node" or what == "back" then
        ui.workshopNode = i or "back"
        ui.workshopKey("return", "mouse")
    end
end

function ui.drawWorkshop()
    ui.backdrop("pause", 0.93)
    local x, y, w, h = panel()
    ui.layer("workshop", x, y, w, h, ui.drawWorkshopBody, x, y, nil, 0, ui.pop(ui.workshopT0), 0, 0.6)
end

-- The keys a page's footer names: { switch, move, take, back }.
local function footerKeys()
    local p = prompts()
    local kb = app.lastDevice ~= "gamepad"
    return { switch = kb and "Q/E" or Controls.padNamesOf(p).shoulders,
        move = Controls.key(kb and "arrows" or "d_pad"), take = p.take,
        back = kb and Controls.key("esc") or p.back }
end

-- The page's name between "<" and ">", and its Pearls line.
local function drawHead(x, y, w, title, line)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("workshop.title"), x, y + 34, w, AMBER, CORAL, 3)
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    Say.printf(title, x, y + 62, w, "center")
    local nameW = Say.width(fonts.hud, title)
    love.graphics.setColor(tint(AMBER, 1))
    Say.print("<", x + w / 2 - nameW / 2 - 34, y + 62)
    Say.print(">", x + w / 2 + nameW / 2 + 20, y + 62)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 1))
    ui.fitPrintf(line, x + 20, y + 94, w - 40, "center")
end

-- The Workshop's FAMILIES page: each family's expansion cards, open or for
-- Pearls (milestones.lua), a list.
function ui.drawFamiliesPage(x, y)
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    drawPanel(x, y, w, h)
    local prof = ui.profile
    drawHead(x, y, w, Lang.t("workshop.families"), pearls(prof.cores))
    local order = Families.ORDER
    local n = #order
    local top, gap = y + 120, 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW, rx = w - 100, x + 50
    for i = 1, n + 1 do
        local ry = top + (i - 1) * (rowH + gap)
        local focused = ui.workshopFocus == i
        ui.button(focused and "focus" or "normal", rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - Say.height(fonts.hud)) / 2)
        love.graphics.setFont(fonts.hud)
        if i == n + 1 then
            love.graphics.setColor(tint(IVORY, 1))
            Say.printf(Lang.t("workshop.back"), rx, ty, rowW, "center")
        else
            local fam = order[i]
            local c = ui.TAG_COLOR[fam] or IVORY
            love.graphics.setColor(c[1], c[2], c[3], 1)
            Say.print(Lang.upper(Families.name(fam)), rx + 18, ty)
            love.graphics.setFont(fonts.small)
            local drop = fonts.pixel and 6 or 2
            if Milestones.familyOpen(prof, fam) then
                love.graphics.setColor(tint(MINT, 0.85))
                Say.printf(Lang.t("workshop.open"), rx, ty + drop, rowW - 18, "right")
            else
                local afford = prof.cores >= Milestones.EXPANSION_PRICE
                love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.6))
                Say.printf(pearls(Milestones.EXPANSION_PRICE), rx, ty + drop, rowW - 18, "right")
            end
            love.graphics.setColor(tint(IVORY, 0.6))
            Say.printf(Lang.t("workshop.cards", { n = Milestones.familySize(fam) }), rx, ty + drop, rowW / 2 + 40, "right")
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        end
    end
    local f = ui.workshopFocus
    local help, hc = "", IVORY
    local denied = ui.workshopDenied
    if denied and denied.row == f and now() - denied.t0 < 1.2 then
        help, hc = Lang.t((denied.why == "open") and "workshop.denied.open" or "workshop.denied.pearls"), CORAL
    elseif f <= n then
        local fam = order[f]
        local words = { family = Families.name(fam), n = Milestones.familySize(fam), rank = Milestones.EXPANSION_RANK,
            best = (prof.famBest or {})[fam] or 0 }
        help = Lang.t(Milestones.familyOpen(prof, fam) and "workshop.family.open" or "workshop.family.buy", words)
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(hc, 0.8))
    local helpY = top + (n + 2) * (rowH + gap) + 8
    ui.fitBlock(help, x + 20, helpY, w - 40, math.max(Say.height(fonts.small), y + h - 46 - helpY), "center")
    local k = footerKeys()
    love.graphics.setColor(tint(IVORY, 0.6))
    ui.fitLines(Lang.t("workshop.footer.families", { switch = k.switch, take = k.take, back = k.back }),
        x + 20, y + h - 40, w - 40, 2, "center")
end

-- A short colour wash over a row or tile that fades over 0.5 s (a purchase,
-- a refusal); mark.row is the row's index or the tile's id.
function ui.rowWash(mark, i, c, rx, ry, rw, rh)
    if not (mark and mark.row == i) then return end
    local k = (now() - mark.t0) / 0.5
    if k >= 1 then return end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(c[1], c[2], c[3], 0.4 * (1 - k))
    love.graphics.rectangle("fill", rx, ry, rw, rh)
    love.graphics.setBlendMode("alpha")
end

-- The lines between a parent's tile and its child's: along a row, or out of
-- the parent's right side, down the gap and into the child's left side.
local function drawLinks(tiles)
    local lv = levels()
    love.graphics.setLineWidth(2)
    for _, t in ipairs(tiles) do
        local p = t.node.parent and tiles.by[t.node.parent]
        if p then
            local lit = Workshop.level(lv, t.id) > 0 and Workshop.level(lv, p.id) > 0
            local c = lit and AMBER or IVORY
            love.graphics.setColor(tint(c, lit and 0.85 or 0.35))
            local x1, y1 = p.x + TILE_W, p.y + TILE_H / 2
            local x2, y2 = t.x, t.y + TILE_H / 2
            if y1 == y2 then
                love.graphics.line(x1, y1, x2, y2)
            else
                local gx = x2 - (PITCH_X - TILE_W) / 2
                love.graphics.line(x1, y1, gx, y1, gx, y2, x2, y2)
            end
        end
    end
    love.graphics.setLineWidth(1)
end

-- One tile: its look, name, level and price.
-- A tile's level at its bottom left, its price (or MAXED) at its right, each
-- squeezed to its own room (a price is at most "99,999", 69 px, before it is
-- short: "123K"). lang/en.lua's workshop.level.
local LEVEL_W = 84
local PRICE_X = 12 + LEVEL_W + 6
local PRICE_W = TILE_W - 12 - PRICE_X
local function drawTile(t, focused)
    local lv, prof = levels(), ui.profile
    local id, x, y = t.id, t.x, t.y
    local shown = ui.workshopRevealed and ui.workshopRevealed[id]
    local alpha = shown and math.min(1, (now() - shown) / 0.3) or 1
    if app.settings.reducedMotion then alpha = 1 end
    if t.state == "unknown" then
        ui.button(focused and "focus" or "disabled", x, y, TILE_W, TILE_H, 0.55 * alpha)
        if focused then drawFocus(x, y, TILE_W, TILE_H) end
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(tint(IVORY, 0.45 * alpha))
        Say.printf(Lang.t("workshop.unknown"), x, y + (TILE_H - Say.height(fonts.hud)) / 2, TILE_W, "center")
        return
    end
    ui.button(focused and "focus" or "normal", x, y, TILE_W, TILE_H, alpha)
    if focused then drawFocus(x, y, TILE_W, TILE_H) end
    local n = Workshop.level(lv, id)
    local cost = Workshop.nextCost(lv, id)
    local afford = cost and prof.cores >= cost
    love.graphics.setFont(fonts.hud)
    local nameC = Workshop.DEFS[id].signature and AMBER or IVORY
    love.graphics.setColor(tint(nameC, alpha))
    ui.fitPrintf(Lang.upper(Workshop.name(id)), x + 10, y + 7, TILE_W - 20, "center")
    love.graphics.setFont(fonts.small)
    local ly = y + TILE_H - Say.height(fonts.small) - 7
    if n > 0 then
        love.graphics.setColor(tint(IVORY, 0.75 * alpha))
        ui.fitPrintf(Lang.t("workshop.level", { n = n }), x + 12, ly, LEVEL_W, "left")
    end
    if not cost then
        love.graphics.setColor(tint(MINT, 0.85 * alpha))
        ui.fitPrintf(Lang.t("workshop.maxed"), x + PRICE_X, ly, PRICE_W, "right")
    elseif afford then
        love.graphics.setColor(tint(AMBER, (0.8 + 0.2 * ui.wave(7)) * alpha))
        ui.fitPrintf(Lang.t("workshop.price", { n = ui.pearlCount(cost) }), x + PRICE_X, ly, PRICE_W, "right")
    else
        love.graphics.setColor(tint(IVORY, 0.6 * alpha))
        ui.fitPrintf(Lang.t("workshop.price", { n = ui.pearlCount(cost) }), x + PRICE_X, ly, PRICE_W, "right")
    end
    ui.rowWash(ui.workshopBought, id, AMBER, x, y, TILE_W, TILE_H)
    ui.rowWash(ui.workshopDenied, id, CORAL, x, y, TILE_W, TILE_H)
end

-- What the focused tile's node does, under the grid: its name and level,
-- what a level does, its total now and at the next level, the next price (or
-- why it was refused).
local function drawDetail(x, y, w, tiles)
    local id = ui.workshopNode
    local t = tiles.by[id]
    if not t then return end
    local lv = levels()
    local top = y + GRID_Y + 3 * PITCH_Y + TILE_H + 16
    local lines = {}
    if t.state == "unknown" then
        lines[1] = { Lang.t("workshop.unknown"), IVORY, fonts.hud }
        lines[2] = { Lang.t("workshop.detail.unknown", { parent = Lang.upper(Workshop.name(t.node.parent)) }), IVORY, fonts.small }
    else
        local n, last = Workshop.level(lv, id), Workshop.max(id)
        local name = Lang.upper(Workshop.name(id))
        lines[1] = { last and Lang.t("workshop.detail.head_last", { name = name, n = n, max = last })
            or Lang.t("workshop.detail.head", { name = name, n = n }),
            Workshop.DEFS[id].signature and AMBER or IVORY, fonts.hud }
        lines[2] = { Workshop.text(id), IVORY, fonts.small }
        local cost = Workshop.nextCost(lv, id)
        local function at(k) return Workshop.at(id, k) end
        if n == 0 then
            lines[3] = { Lang.t("workshop.detail.first", { next = at(1) }), MINT, fonts.small }
        elseif not cost then
            lines[3] = { Lang.t("workshop.detail.last", { now = at(n) }), MINT, fonts.small }
        else
            lines[3] = { Lang.t("workshop.detail.now_next", { now = at(n), next = at(n + 1), level = n + 1 }), MINT, fonts.small }
        end
        local denied = ui.workshopDenied
        if denied and denied.row == id and now() - denied.t0 < 1.2 then
            local why = ({ maxed = "workshop.denied.maxed", hidden = "workshop.denied.hidden" })[denied.why] or "workshop.denied.pearls"
            lines[4] = { Lang.t(why), CORAL, fonts.small }
        elseif cost then
            lines[4] = { Lang.t("workshop.detail.price", { price = pearls(cost) }),
                (ui.profile.cores >= cost) and AMBER or IVORY, fonts.small }
        end
    end
    local ly = top
    for _, l in ipairs(lines) do
        love.graphics.setFont(l[3])
        love.graphics.setColor(tint(l[2], 0.9))
        ui.fitPrintf(l[1], x + 20, ly, w - 40, "center")
        ly = ly + Say.height(l[3]) + 4
    end
end

function ui.drawWorkshopBody(x, y)
    if families() then return ui.drawFamiliesPage(x, y) end
    local w, h = ui.TREE_W, ui.TREE_H
    drawPanel(x, y, w, h)
    local prof = ui.profile
    local c = creature()
    -- Whose tree: < NAME >, then the Pearls (and a prestige from before).
    local prestige = Workshop.prestigeOf(prof, c)
    local head = pearls(prof.cores)
    if prestige > 0 then
        head = Lang.t("workshop.prestige.head", { pearls = head, n = prestige,
            pct = math.floor(((1 + Workshop.PRESTIGE_POWER) ^ prestige - 1) * 100 + 0.5) })
    end
    drawHead(x, y, w, Lang.upper(Creatures.name(c)), head)

    local tiles = ui.workshopTiles(x, y)
    if not tiles.by[ui.workshopNode] and ui.workshopNode ~= "back" then ui.workshopNode = "teeth" end
    drawLinks(tiles)
    for _, t in ipairs(tiles) do drawTile(t, ui.workshopNode == t.id) end
    drawDetail(x, y, w, tiles)

    local bx, by, bw, bh = backRect(x, y, w, h)
    local onBack = ui.workshopNode == "back"
    ui.button(onBack and "focus" or "normal", bx, by, bw, bh)
    if onBack then drawFocus(bx, by, bw, bh) end
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    Say.printf(Lang.t("workshop.back"), bx, by + math.floor((bh - Say.height(fonts.hud)) / 2), bw, "center")

    local k = footerKeys()
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    ui.fitLines(Lang.t("workshop.footer", k), x + 20, y + h - 46, w - 40, 2, "center")
end

return {}
