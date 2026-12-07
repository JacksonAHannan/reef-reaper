-- Reef Reaper -- the workshop (workshop.lua): its rows, buying and
-- prestige, the families page, its keys and mouse. Split from main.lua
-- (2026-12-05); its functions fill app.ui.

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

-- The creature whose tree the panel shows (each has its own; the user's
-- playtest notes, 2026-11-29), and that tree's rows.
function ui.workshopOrder()
    if ui.workshopCreature == "families" then return Families.ORDER end
    return Workshop.orderFor(ui.workshopCreature or "spitfin")
end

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

-- Rows on the page: its items, PRESTIGE (a creature's), BACK.
function ui.workshopRows()
    return #ui.workshopOrder() + ((ui.workshopCreature == "families") and 1 or 2)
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

function ui.openWorkshop(creature)
    ui.workshopCreature = creature or (app.game and app.game.creatureId) or "spitfin"
    ui.workshopOpen, ui.workshopFocus = true, 1
    ui.workshopT0, ui.workshopBought, ui.workshopDenied, ui.workshopArmed = now(), nil, nil, nil
    Sound.play("pickup")
end

-- The profile changed: save it and hand the next run its Workshop.
function ui.workshopChanged()
    pcall(Save.write, love.filesystem, ui.profile)
    if app.game then app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile)) end
end

function ui.buyWorkshop(i)
    local ok, why = Workshop.buy(ui.profile, ui.workshopCreature, ui.workshopOrder()[i])
    if ok then
        ui.workshopChanged()
        ui.workshopBought, ui.workshopDenied = { row = i, t0 = now() }, nil
        Sound.play("bombready")
    else
        ui.workshopDenied = { row = i, t0 = now(), why = why }
        Sound.play("hit", 0.6)
    end
end

function ui.prestigeWorkshop(row)
    local c = ui.workshopCreature
    if not Workshop.complete(Workshop.levels(ui.profile, c), c) then
        ui.workshopDenied = { row = row, t0 = now(), why = "incomplete" }
        Sound.play("hit", 0.6)
        return
    end
    local armed = ui.workshopArmed
    if not (armed and now() - armed < 3) then
        ui.workshopArmed = now()                 -- the first press only asks
        Sound.play("snipercharge")
        return
    end
    ui.workshopArmed = nil
    Workshop.prestige(ui.profile, c)
    ui.workshopChanged()
    ui.workshopBought = { row = row, t0 = now() }
    app.flash = math.max(app.flash, 0.25)
    Sound.play("wave")
end

function ui.workshopKey(key)
    local n = #ui.workshopOrder()
    local rows = ui.workshopRows()               -- the items, PRESTIGE, BACK
    local families = ui.workshopCreature == "families"
    if key == "left" or key == "a" or key == "right" or key == "d" then
        -- Another page; the focus keeps its place from the bottom (trees
        -- differ in length), so BACK stays put.
        local fromEnd = rows - ui.workshopFocus
        ui.workshopCreature = ui.workshopCycle(ui.workshopCreature, (key == "left" or key == "a") and -1 or 1)
        local m = ui.workshopRows()
        ui.workshopFocus = math.max(1, math.min(m, m - fromEnd))
        ui.workshopArmed, ui.workshopBought, ui.workshopDenied = nil, nil, nil
        Sound.play("hit", 1.6)
    elseif key == "up" or key == "w" or key == "down" or key == "s" then
        local d = (key == "up" or key == "w") and -1 or 1
        ui.workshopFocus = (ui.workshopFocus - 1 + d) % rows + 1
        ui.workshopArmed = nil
        Sound.play("hit", 1.6)
    elseif key == "return" or key == "kpenter" or key == "space" then
        local f = ui.workshopFocus
        if f <= n and families then
            ui.buyFamily(f)
        elseif f <= n then
            ui.buyWorkshop(f)
        elseif f == n + 1 and not families then
            ui.prestigeWorkshop(f)
        else
            ui.workshopOpen = false
            Sound.play("pickup")
        end
    elseif key == "escape" or key == "tab" or key == "backspace" then
        ui.workshopOpen = false
        Sound.play("pickup")
    end
end

-- The mouse in the Workshop (2026-12-05, overnight: a click on a creature's
-- UPGRADES opened it, then the mouse did nothing): the row under the pointer
-- takes the focus and a click buys it as Enter does (PRESTIGE asks twice);
-- the "<" and ">" beside the page's name turn the page. Returns "row", i or
-- "page", -1/1 (the layout of ui.drawWorkshopBody and ui.drawFamiliesPage).
function ui.workshopHit(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    local families = ui.workshopCreature == "families"
    if vy >= y + 56 and vy <= y + 68 + Say.height(fonts.hud) then
        local name = families and Lang.t("workshop.families") or Lang.upper(Creatures.name(ui.workshopCreature or "spitfin"))
        local nameW, arrowW = Say.width(fonts.hud, name), Say.width(fonts.hud, "<")
        local lx, gx = x + w / 2 - nameW / 2 - 34, x + w / 2 + nameW / 2 + 20
        if vx >= lx - 14 and vx <= lx + arrowW + 14 then return "page", -1 end
        if vx >= gx - 14 and vx <= gx + arrowW + 14 then return "page", 1 end
        return nil
    end
    local n, top, gap = #ui.workshopOrder(), y + 120, 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW, rx = w - 100, x + 50
    if vx < rx or vx > rx + rowW or vy < top then return nil end
    local i = math.floor((vy - top) / (rowH + gap)) + 1
    if i > ui.workshopRows() or vy > top + (i - 1) * (rowH + gap) + rowH then return nil end
    return "row", i
end

function ui.workshopMouseMoved(mx, my)
    local what, i = ui.workshopHit(mx, my)
    if what == "row" and i ~= ui.workshopFocus then
        ui.workshopFocus, ui.workshopArmed = i, nil
        Sound.play("hit", 1.6)
    end
end

function ui.workshopMousePressed(mx, my, button)
    if button ~= 1 then return end
    local what, i = ui.workshopHit(mx, my)
    if what == "page" then
        ui.workshopKey((i < 0) and "left" or "right")
    elseif what == "row" then
        if i ~= ui.workshopFocus then ui.workshopFocus, ui.workshopArmed = i, nil end
        ui.workshopKey("return")
    end
end

function ui.drawWorkshop()
    ui.backdrop("pause", 0.93)
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    local x, y = (VIEW_W - w) / 2, (VIEW_H - h) / 2
    ui.layer("workshop", x, y, w, h, ui.drawWorkshopBody, x, y, nil, 0, ui.pop(ui.workshopT0), 0, 0.6)
end

-- The Workshop's FAMILIES page: each family's expansion cards, open or for
-- Pearls (milestones.lua), in the creature pages' layout.
function ui.drawFamiliesPage(x, y)
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("workshop.title"), x, y + 34, w, AMBER, CORAL, 3)
    local prof = ui.profile
    love.graphics.setFont(fonts.hud)
    local title = Lang.t("workshop.families")
    love.graphics.setColor(tint(IVORY, 1))
    Say.printf(title, x, y + 62, w, "center")
    local nameW = Say.width(fonts.hud, title)
    love.graphics.setColor(tint(AMBER, 1))
    Say.print("<", x + w / 2 - nameW / 2 - 34, y + 62)
    Say.print(">", x + w / 2 + nameW / 2 + 20, y + 62)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 1))
    Say.printf(Lang.t("workshop.pearls", { n = prof.cores }), x, y + 94, w, "center")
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
                Say.printf(Lang.t("workshop.pearls", { n = Milestones.EXPANSION_PRICE }), rx, ty + drop, rowW - 18, "right")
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
    local p = prompts()
    local back = (app.lastDevice == "keyboard") and Controls.key("esc") or p.back
    local switch = Controls.key((app.lastDevice == "keyboard") and "left_right" or "d_pad")
    love.graphics.setColor(tint(IVORY, 0.6))
    Say.printf(Lang.t("workshop.footer.families", { switch = switch, take = p.take, back = back }),
        x + 20, y + h - 40, w - 40, "center")
end

-- A short colour wash over a row that fades over 0.5 s (a purchase, a refusal).
function ui.rowWash(mark, i, c, rx, ry, rw, rh)
    if not (mark and mark.row == i) then return end
    local k = (now() - mark.t0) / 0.5
    if k >= 1 then return end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(c[1], c[2], c[3], 0.4 * (1 - k))
    love.graphics.rectangle("fill", rx, ry, rw, rh)
    love.graphics.setBlendMode("alpha")
end

function ui.drawWorkshopBody(x, y)
    if ui.workshopCreature == "families" then return ui.drawFamiliesPage(x, y) end
    local w, h = ui.WORKSHOP_W, ui.WORKSHOP_H
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("workshop.title"), x, y + 34, w, AMBER, CORAL, 3)
    local prof = ui.profile
    local c = ui.workshopCreature or "spitfin"
    local order = ui.workshopOrder()
    local levels = Workshop.levels(prof, c)
    local prestige = Workshop.prestigeOf(prof, c)
    -- Whose tree: < NAME >, then the Pearls and its prestige.
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    local cname = Lang.upper(Creatures.name(c))
    Say.printf(cname, x, y + 62, w, "center")
    local nameW = Say.width(fonts.hud, cname)
    love.graphics.setColor(tint(AMBER, 1))
    Say.print("<", x + w / 2 - nameW / 2 - 34, y + 62)
    Say.print(">", x + w / 2 + nameW / 2 + 20, y + 62)
    love.graphics.setFont(fonts.small)
    local head = Lang.t("workshop.pearls", { n = prof.cores })
    if prestige > 0 then
        head = Lang.t("workshop.prestige.head", { pearls = head, n = prestige,
            pct = math.floor(((1 + Workshop.PRESTIGE_POWER) ^ prestige - 1) * 100 + 0.5) })
    end
    Say.printf(head, x, y + 94, w, "center")

    -- Rows fit the tree: its signature items, the shared eight, PRESTIGE, BACK.
    local n = #order
    local top = y + 120
    local gap = 4
    local rowH = math.min(38, math.floor((h - (top - y) - 104) / (n + 2)) - gap)
    local rowW = w - 100
    local rx = x + 50
    local complete = Workshop.complete(levels, c)
    local armed = ui.workshopArmed and now() - ui.workshopArmed < 3
    local labelDrop = fonts.pixel and 6 or 2
    for i = 1, n + 2 do
        local ry = top + (i - 1) * (rowH + gap)
        local focused = ui.workshopFocus == i
        local enabled = (i ~= n + 1) or complete
        ui.button((not enabled) and "disabled" or (focused and "focus" or "normal"), rx, ry, rowW, rowH)
        if focused then drawFocus(rx, ry, rowW, rowH) end
        local ty = ry + math.floor((rowH - Say.height(fonts.hud)) / 2)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(tint(IVORY, enabled and 1 or 0.6))
        if i == n + 2 then
            Say.printf(Lang.t("workshop.back"), rx, ty, rowW, "center")
        elseif i == n + 1 then
            local label = Lang.t(armed and "workshop.prestige.armed" or "workshop.prestige")
            love.graphics.setColor(tint(armed and CORAL or (complete and AMBER or IVORY), enabled and 1 or 0.6))
            Say.printf(label, rx, ty, rowW, "center")
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        else
            local id = order[i]
            local lv, max = Workshop.level(levels, id), Workshop.max(id)
            local cost = Workshop.nextCost(levels, id)
            local afford = cost and prof.cores >= cost
            -- This creature's own items in amber, the shared eight in ivory.
            if Workshop.DEFS[id].signature then love.graphics.setColor(tint(AMBER, 1)) end
            -- Levels as pips, right to left from the price; the next one
            -- pulses when it is affordable.
            -- The pips end clear of the widest price ("000 PEARLS": the
            -- currency's name grew from CORES).
            local pipEnd = rx + rowW - 18 - Say.width(fonts.small, Lang.t("workshop.pearls", { n = "000" })) - 22
            -- (A translation's longer name is squeezed clear of the pips.)
            ui.fitPrintf(Lang.upper(Workshop.name(id, c)), rx + 18, ty, pipEnd - (max - 1) * 24 - 14 - (rx + 18), "left")
            for k = 1, max do
                local kind = (k <= lv) and "filled" or ((k == lv + 1 and afford) and "next" or "empty")
                ui.pip(kind, pipEnd - (max - k) * 24, ry + rowH / 2)
            end
            love.graphics.setFont(fonts.small)
            if not cost then
                love.graphics.setColor(tint(MINT, 0.85))
                Say.printf(Lang.t("workshop.maxed"), rx, ty + labelDrop, rowW - 18, "right")
            else
                love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.6))
                Say.printf(Lang.t("workshop.pearls", { n = cost }), rx, ty + labelDrop, rowW - 18, "right")
            end
            ui.rowWash(ui.workshopBought, i, AMBER, rx, ry, rowW, rowH)
            ui.rowWash(ui.workshopDenied, i, CORAL, rx, ry, rowW, rowH)
        end
    end

    -- The focused row's effect, or why it was refused.
    local f = ui.workshopFocus
    local help, hc = "", IVORY
    local denied = ui.workshopDenied
    if denied and denied.row == f and now() - denied.t0 < 1.2 then
        help, hc = Lang.t((denied.why == "maxed") and "workshop.denied.maxed"
            or ((denied.why == "incomplete") and "workshop.denied.incomplete" or "workshop.denied.pearls")), CORAL
    elseif f <= n then
        help = Workshop.text(order[f], c)
    elseif f == n + 1 then
        local pct = math.floor(Workshop.PRESTIGE_POWER * 100 + 0.5)
        help = Lang.t(complete and "workshop.prestige.help" or "workshop.prestige.help_locked", { creature = Creatures.name(c), pct = pct })
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(hc, 0.8))
    Say.printf(help, x + 20, top + (n + 2) * (rowH + gap) + 8, w - 40, "center")
    local p = prompts()
    local back = (app.lastDevice == "keyboard") and Controls.key("esc") or p.back
    local switch = Controls.key((app.lastDevice == "keyboard") and "left_right" or "d_pad")
    love.graphics.setColor(tint(IVORY, 0.6))
    ui.fitLines(Lang.t("workshop.footer", { switch = switch, take = p.take, back = back }),
        x + 20, y + h - 40, w - 40, 2, "center")
end

return {}
