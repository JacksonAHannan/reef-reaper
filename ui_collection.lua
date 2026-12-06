-- Reef Reaper -- the Collection: every creature, card, family, milestone and
-- fish, and the records, in tabs; its grid, its focused card, its keys and
-- mouse. Split from main.lua (2026-12-05); its functions fill app.ui.

local Sound = require("sound")
local app = require("app")
local Game = require("game")
local Pool = require("pool")
local Cards = require("cards")
local Sprites = require("sprites")
local Save = require("save")
local Champions = require("champions")
local Creatures = require("creatures")
local Milestones = require("milestones")
local Families = require("families")
local Traits = require("traits")
local Threat = require("threat")
local Controls = require("controls")
local Kit = require("ui_kit")
local Achievements = require("achievements")
local Lang = require("lang")
local VIEW_W, VIEW_H, HUD_H, FOOT_H, IVORY = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H, app.IVORY
local MINT, CORAL, AMBER, RULE, tint, now = app.MINT, app.CORAL, app.AMBER, app.RULE, app.tint, app.now
local ROMAN, fx, ui, fonts, prompts = app.ROMAN, app.fx, app.ui, app.fonts, app.prompts
local drawItemIcon, drawPanel = Kit.drawItemIcon, Kit.drawPanel

-- The collection ------------------------------------------------------------------
-- Every creature, item and evolution, browsable: a grid of icons and the
-- focused one's card. Locked creatures show as silhouettes with how to earn
-- them.
ui.COLLECTION_TABS = { "CREATURES", "ITEMS", "FAMILIES", "MILESTONES", "FISH", "RECORDS" }
ui.collection = { open = false, tab = 1, index = 1, scroll = 0, variant = 1 }
-- The items tab shows each item's card (the user, 2026-11-29: "The cards
-- should also be part of the collection"), in the variant chosen here.
ui.COLL_VARIANTS = { "base", "shiny", "foil", "holo", "negative" }

function ui.openCollection()
    ui.collection.open, ui.collection.t0, ui.collection.held = true, now(), false
    ui.collection.scroll = 0
    Sound.play("pickup")
end

-- What the run's items do, mid-run (the user's playtest notes, 2026-11-29:
-- "We should be able to toggle a view to see what upgrades do"): the
-- Collection with one tab, YOUR ITEMS. I (or the pause menu) opens it; the
-- run pauses while it is open and goes on when it closes.
function ui.openHeld()
    local C = ui.collection
    if not app.game then return end
    C.resumeAfter = false
    if app.game.mode == "playing" or app.game.mode == "waveclear" then
        Game.keypressed(app.game, "p")                   -- pause the run under it
        C.resumeAfter = app.game.mode == "paused"
    end
    C.open, C.t0, C.held, C.index, C.scroll = true, now(), true, 1, 0
    Sound.play("pickup")
end

-- The Collection's tabs and entries: held mode has its own.
function ui.collTabs()
    return ui.collection.held and { "YOUR ITEMS" } or ui.COLLECTION_TABS
end
function ui.collList()
    local C = ui.collection
    if C.held then return ui.heldEntries() end
    return ui.collectionItems(C.tab)
end
function ui.collLayoutTab()
    local C = ui.collection
    return C.held and 2 or C.tab                    -- held items lay out as the items tab
end

-- The run's items: each at its tier, in the creature's own words, with what
-- III does.
function ui.heldEntries()
    local out = {}
    local state = app.game
    if not state then return out end
    local creature = state.creatureId
    for _, id in ipairs(Pool.ORDER) do
        if Pool.held(state, id) then
            local def = Pool.def(id)
            local tier = Pool.tier(state, id)
            local text = Pool.text(id, creature, tier)
            if tier < Pool.MAX_TIER then text = text .. "\nAt III: " .. Pool.text(id, creature, Pool.MAX_TIER) end
            local note
            local v = state.variants and state.variants[id]
            if v then note = fx.variantText(v):upper() end
            out[#out + 1] = { name = (v and (Cards.VARIANTS[v].name .. " ") or "") .. def.name:upper() .. " " .. (ROMAN[tier] or ""),
                text = text, note = note, id = id, tier = tier, variant = v,
                atIII = (tier < Pool.MAX_TIER) and Pool.text(id, creature, Pool.MAX_TIER) or nil,
                tags = ui.cardFamilies(id), icon = function(cx, cy) drawItemIcon(state, id, cx, cy, 1) end }
        end
    end
    if #out == 0 then
        out[1] = { name = "NO ITEMS YET", text = "Level up to take your first.", icon = function() end }
    end
    return out
end

-- The entries of a tab: { name, text, note, tags, icon = function(cx, cy) }.
-- A fish's picture for the fish book: its own art, or its stand-in tinted,
-- in its idle (or its whole pose), sized to the grid's cell.
function ui.fishIcon(kind, cx, cy, a, unseen, champ)
    local name = kind
    local stand = Game.ART_STANDIN[kind]
    if champ and app.sprites.entities[champ] then name = champ
    elseif stand and not app.sprites.entities[kind] then name = stand end
    local e = app.sprites.entities[name]
    if not e then return end
    local anim = e.anims.idle and "idle" or (e.anims.idle_intact and "idle_intact") or next(e.anims)
    local k = math.min(champ and 1.6 or 1.2, 52 / (math.max(e.w, e.h) * Sprites.SCALE))
    app.sprites.tint = unseen and ui.LOCKED_TINT or ((stand and name == stand) and fx.STANDIN_TINT[kind]) or nil
    app.sprites:drawScaled(name, anim, app.sprites:frameAt(name, anim, now()), cx, cy, 0, k, unseen and 0.85 or (a or 1))
    app.sprites.tint = nil
end

function ui.collectionItems(tab)
    local out = {}
    if tab == 5 then
        -- The fish book (fishbook.lua): each fish met, what it does and the
        -- answer; the rest "?" (met: save.lua seen.fish_<type>).
        local Fishbook = require("fishbook")
        local function met(key)
            return Save.hasSeen(ui.profile, key) or (app.game and app.game.run and app.game.run.seen and app.game.run.seen[key]) or false
        end
        local n, total = 0, #Fishbook.ORDER + #Fishbook.CHAMPIONS
        for _, kind in ipairs(Fishbook.ORDER) do if met(Fishbook.key(kind)) then n = n + 1 end end
        for _, id in ipairs(Fishbook.CHAMPIONS) do if met(Fishbook.champKey(id)) then n = n + 1 end end
        local note = "MET " .. n .. " OF " .. total .. "."
        for _, kind in ipairs(Fishbook.ORDER) do
            local seen = met(Fishbook.key(kind))
            local def = Game.ENEMY_TYPES[kind]
            out[#out + 1] = { name = seen and (def and def.name or kind):upper() or "???",
                text = seen and Fishbook.TEXT[kind] or "Not met yet. Once a run meets this fish, it joins the book.",
                note = note, locked = not seen,
                icon = function(cx, cy, a) ui.fishIcon(kind, cx, cy, a, not seen) end }
        end
        for _, id in ipairs(Fishbook.CHAMPIONS) do
            local D = Champions.DEFS[id]
            local seen = met(Fishbook.champKey(id))
            out[#out + 1] = { name = seen and D.name or "??? (A CHAMPION)",
                text = seen and (D.blurb .. " Spit barely scratches a champion; your dash bites go through.")
                    or "Not met yet. Each depth's champion waits at the end of its third wave.",
                note = note, locked = not seen,
                icon = function(cx, cy, a) ui.fishIcon(D.type, cx, cy, a, not seen, "champ_" .. id) end }
        end
        return out
    end
    if tab == 1 then
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.get(id)
            local locked = app.game and app.game.unlocked and not app.game.unlocked[id]
            -- Its badge (the highest Threat won) shows on the card, with its line.
            out[#out + 1] = { name = c.name:upper(), text = c.blurb,
                note = locked and ("LOCKED. TO UNLOCK: " .. c.unlock.text) or nil, locked = locked,
                badge = (not locked) and ui.creatureBadge(id) or nil,
                icon = function(cx, cy)
                    local art = c.art
                    if not app.sprites:has(art, "idle") then art = c.fallbackArt or "interceptor" end
                    if locked then app.sprites.tint = ui.LOCKED_TINT end
                    app.sprites:draw(art, "idle", app.sprites:frameAt(art, "idle", now()), cx, cy, false, locked and 0.85 or 1)
                    app.sprites.tint = nil
                end }
        end
    elseif tab == 2 then
        -- Every card: its tier I and what III does. A card no run has
        -- offered yet is a "?" (discovery: the systems review 4.9, the
        -- owner's picks, 2026-12-02); the run under way counts.
        local function seenCard(id)
            return Save.hasSeen(ui.profile, id) or (app.game and app.game.run and app.game.run.seen and app.game.run.seen[id]) or false
        end
        local seenN = 0
        for _, id in ipairs(Pool.ORDER) do if seenCard(id) then seenN = seenN + 1 end end
        local noVariants = (ui.closedSystems() or {}).variants
        local unseenNote = "SEEN " .. seenN .. " OF " .. #Pool.ORDER .. " CARDS."
        for _, id in ipairs(Pool.ORDER) do
          if not seenCard(id) then
            out[#out + 1] = { name = "???", text = "Not seen yet. Once a run offers you this card, it joins the Collection.",
                note = unseenNote, unseen = true,
                icon = function(cx, cy, a)
                    a = a or 1
                    love.graphics.setColor(1, 1, 1, 0.06 * a)
                    love.graphics.circle("fill", cx, cy, 24, 24)
                    love.graphics.setColor(tint(RULE, a))
                    love.graphics.setLineWidth(2)
                    love.graphics.circle("line", cx, cy, 24, 24)
                    love.graphics.setLineWidth(1)
                    love.graphics.setFont(fonts.mid)
                    love.graphics.setColor(tint(IVORY, 0.55 * a))
                    love.graphics.printf("?", cx - 24, cy - math.floor(fonts.mid:getHeight() / 2), 48, "center")
                end }
          else
            local def = Pool.def(id)
            local note
            local extra                                  -- what the card's footnote has no room for
            if def.keystone then
                local m = Milestones.forKeystone(id)
                local open = m and ui.profile and Milestones.done(ui.profile, m)
                local fam = def.family and (Families.NAME[def.family] or def.family):upper()
                note = "KEYSTONE: in a boss's spoils, one a run" .. (fam and
                    (", once you have grown " .. fam .. " (RANK 4 FROM THE SECOND BOSS).") or ".")
                    .. ((m and not open) and ("  OPENS WITH THE MILESTONE " .. m.name:upper() .. ".") or "")
                extra = "KEYSTONE: from a boss, one a run" .. (fam and (", with " .. fam) or "") .. "."
                    .. ((m and not open) and (" OPENS WITH " .. m.name:upper() .. ".") or "")
            end
            local found = {}
            for _, v in ipairs(Cards.VARIANT_ORDER) do found[v] = Save.hasVariant(ui.profile, id, v) end
            out[#out + 1] = { name = def.name:upper(), text = def.text[1] .. "\nAt III: " .. def.text[3],
                badge = ui.profile and ui.profile.badge and ui.profile.badge[id], variants = (not noVariants) and found or nil,
                id = id, tier = 1, atIII = def.text[3], extra = extra,
                note = note, tags = ui.cardFamilies(id), icon = function(cx, cy, a) drawItemIcon(nil, id, cx, cy, a or 1) end }
          end
        end
    elseif tab == 4 then
        -- Milestones (Phase 6): goals across runs, their progress and reward.
        for _, m in ipairs(Milestones.LIST) do
            local p = ui.profile
            local done = p and Milestones.done(p, m)
            local have, goal = 0, m.goal
            if p then have, goal = Milestones.progress(p, m) end
            local opens = Milestones.opensText(m)
            local reward = ((m.cores > 0) and ("+" .. m.cores .. " PEARLS") or "")
                .. (opens and (((m.cores > 0) and "; " or "") .. "OPENS " .. opens
                    .. (((ui.closedSystems() or {})[m.opens[1]]) and "" or " (OPEN)")) or "")
                .. (m.keystone and ("; OPENS THE KEYSTONE " .. Pool.def(m.keystone).name:upper()) or "")
                .. (m.family and ("; OPENS " .. Families.NAME[m.family]:upper() .. "'S " .. Milestones.familySize(m.family)
                    .. " EXPANSION CARDS" .. ((ui.profile and Milestones.familyOpen(ui.profile, m.family)) and " (OPEN)" or "")) or "")
                .. (m.perk and ("; OPENS THE " .. Milestones.PERKS[m.perk].name:upper() .. ": " .. Milestones.PERKS[m.perk].text) or "")
            local note = done and ("DONE.  " .. reward) or (have .. " / " .. goal .. ".  " .. reward)
            out[#out + 1] = { name = m.name:upper(), text = m.text, note = note, locked = not done,
                icon = function(cx, cy)
                    local k = goal > 0 and math.min(1, have / goal) or 0
                    love.graphics.setColor(tint(RULE, 1))
                    love.graphics.setLineWidth(4)
                    love.graphics.circle("line", cx, cy, 18, 28)
                    if k > 0 then
                        love.graphics.setColor(tint(done and AMBER or MINT, 1))
                        love.graphics.arc("line", "open", cx, cy, 18, -math.pi / 2, -math.pi / 2 + 2 * math.pi * k, 28)
                    end
                    love.graphics.setLineWidth(1)
                    if done then
                        love.graphics.setColor(tint(AMBER, 1))
                        love.graphics.circle("fill", cx, cy, 7, 16)
                    end
                end }
        end
    elseif tab == 3 then
        -- The families' ranks (the item overhaul): what each rank adds, and
        -- the run's count.
        local held = app.game and Traits.familyCounts(app.game) or {}
        for _, tag in ipairs(Families.ORDER) do
            local n = held[tag] or 0
            local lines = {}
            for _, step in ipairs(Families.RANK_STEPS) do
                local r = Families.RANKS[tag][step]
                if r then lines[#lines + 1] = step .. ". " .. r.name .. ": " .. r.text end
            end
            local note = "GROW " .. tag .. " ITEMS TO RANK UP."
            local E = Families.EACH[tag]                  -- (its bonus for each card grown: Venom's commons)
            if E then note = note .. " " .. E.short end
            if app.game and app.game.mode ~= "title" and n > 0 then note = note .. "  THIS RUN: " .. n end
            local size = Milestones.familySize(tag)
            local open = ui.profile and Milestones.familyOpen(ui.profile, tag)
            if open then
                note = note .. "\n\nITS " .. size .. " EXPANSION CARDS: OPEN."
            elseif ui.profile then
                note = note .. "\n\nITS " .. size .. " EXPANSION CARDS OPEN AT RANK " .. Milestones.EXPANSION_RANK
                    .. " IN A RUN (YOUR BEST: " .. ((ui.profile.famBest or {})[tag] or 0) .. "), OR FOR "
                    .. Milestones.EXPANSION_PRICE .. " PEARLS IN THE WORKSHOP."
            end
            -- (Its note goes under the grid, beside the rules, which fill the
            -- panel: side, drawCollection.)
            out[#out + 1] = { name = Families.NAME[tag]:upper(), text = table.concat(lines, "\n"), side = note,
                sideColor = open and MINT or AMBER, tags = { tag },
                icon = function(cx, cy)
                    local c = ui.TAG_COLOR[tag] or IVORY
                    love.graphics.setColor(c[1], c[2], c[3], 0.35)
                    love.graphics.circle("fill", cx, cy, 20, 20)
                    love.graphics.setColor(c[1], c[2], c[3], 1)
                    love.graphics.circle("line", cx, cy, 20, 20)
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf(tag:sub(1, 1), cx - 20, cy - fonts.small:getHeight() / 2, 40, "center")
                end }
        end
        -- The fusions after them (fuse.lua; the owner, 2026-12-04: "a fusion
        -- chart"): the ring of seven duos, each two families' and its rule.
        local Fuse = require("fuse")
        local noFusions = (ui.closedSystems() or {}).fusions
        if noFusions then                                  -- (not open yet: the milestone to reach for them)
            local m = Milestones.opener("fusions")
            out[#out + 1] = { name = "FUSIONS", text = "Two cards of the right families in one part can fuse into one.",
                side = "FUSIONS OPEN WITH THE MILESTONE " .. m.name:upper() .. ": " .. m.text:upper(),
                sideColor = AMBER, locked = true, note = "OPENS WITH " .. m.name:upper() .. ": " .. m.text:upper(),
                icon = function(cx, cy)
                    love.graphics.setColor(tint(RULE, 1))
                    love.graphics.setLineWidth(4)
                    love.graphics.circle("line", cx, cy, 18, 28)
                    love.graphics.setLineWidth(1)
                    love.graphics.setColor(tint(AMBER, 1))
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf("+", cx - 10, cy - fonts.small:getHeight() / 2, 20, "center")
                end }
        end
        for _, id in ipairs(noFusions and {} or Fuse.ORDER) do
            local D = Fuse.DUOS[id]
            local f1, f2 = D.fams[1], D.fams[2]
            out[#out + 1] = { name = D.name:upper(), text = D.text,
                side = "A FUSION: A " .. Families.NAME[f1]:upper() .. " CARD AND A " .. Families.NAME[f2]:upper()
                    .. " CARD IN ONE PART FUSE ONCE BOTH ARE AT III. THEY TAKE ONE PLACE, AND THE PART GROWS ONE FREE.",
                sideColor = AMBER, tags = { f1, f2 },
                icon = function(cx, cy)
                    for k, f in ipairs({ f1, f2 }) do
                        local c = ui.TAG_COLOR[f] or IVORY
                        local x = cx + ((k == 1) and -8 or 8)
                        love.graphics.setColor(c[1], c[2], c[3], 0.35)
                        love.graphics.circle("fill", x, cy, 15, 18)
                        love.graphics.setColor(c[1], c[2], c[3], 1)
                        love.graphics.circle("line", x, cy, 15, 18)
                    end
                    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
                    love.graphics.setFont(fonts.small)
                    love.graphics.printf("+", cx - 10, cy - fonts.small:getHeight() / 2, 20, "center")
                end }
        end
    end
    return out
end

ui.COLL_COLS, ui.COLL_CELL = 6, 72
-- A tab's grid: columns, cell size and icon scale. The items tab packs 7
-- smaller cells a row, icons at 2x (crisp pixels), leaving room for the
-- card and its column. Grids taller than their room scroll (the wheel, the
-- arrows).
function ui.collGrid(tab)
    if tab == 2 then return 7, 44, 2 / 3 end
    return ui.COLL_COLS, ui.COLL_CELL, 1
end
function ui.collectionRect()
    local w, h = 880, 560
    return (VIEW_W - w) / 2, math.floor((HUD_H + VIEW_H - FOOT_H - h) / 2) - 8, w, h
end

-- RECORDS (2026-12-05, the owner's list for 1.0: a run history and stats
-- screen): the Collection's sixth tab. On the left the profile's lifetime
-- totals (save.lua) and each creature's record; on the right the last runs,
-- newest first, from the pace log's runs file (pacelog.lua: every run that
-- ended, or was left, on this machine).
function ui.recentRuns(n)
    local ok, text = pcall(love.filesystem.read, require("pacelog").RUNS_FILE)
    if not ok or not text then return {} end
    local rows = require("pacelog").parse(text)
    local out = {}
    for i = #rows, math.max(1, #rows - n + 1), -1 do out[#out + 1] = rows[i] end
    return out
end
local function mmss(s)
    s = math.floor((tonumber(s) or 0) + 0.5)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
-- RECORDS has two pages, STATS (below) and ACHIEVEMENTS, chosen by two
-- buttons under the tabs (a click) or LEFT/RIGHT (a key, the D-pad); nothing
-- on either page waits on the pointer.
ui.RECORDS_PAGES = { "stats", "achievements" }
local ACH_COLS = 1
function ui.recordsPage() return ui.collection.recPage == 2 and 2 or 1 end

-- The page buttons; their rects are kept for the mouse.
local function drawPageButtons(x, y, w)
    local C = ui.collection
    local p = ui.profile or {}
    local done = 0
    for _, a in ipairs(Achievements.LIST) do if Achievements.unlocked(p, a.id) then done = done + 1 end end
    local labels = { Lang.t("records.page.stats"),
        Lang.t("records.page.achievements") .. "  " .. Lang.t("records.ach.count", { done = done, total = #Achievements.LIST }) }
    local bw, bh, gap = 300, 26, 10
    local bx = x + math.floor((w - (2 * bw + gap)) / 2)
    C.pageRects = {}
    for i, label in ipairs(labels) do
        local on = ui.recordsPage() == i
        local rx = bx + (i - 1) * (bw + gap)
        ui.button(on and "focus" or "normal", rx, y + 108, bw, bh)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.7))
        love.graphics.printf(label, rx, y + 108 + math.floor((bh - fonts.small:getHeight()) / 2), bw, "center")
        C.pageRects[i] = { rx, y + 108, bw, bh }
    end
end

-- The rows an ACHIEVEMENTS page shows at once, and the most it scrolls.
function ui.achLayout(x, y, w, h)
    local top, bottom = y + 144, y + h - 52
    local per = fonts.small:getHeight() + 11
    local rows = math.max(1, math.floor((bottom - top) / per))
    local total = math.ceil(#Achievements.LIST / ACH_COLS)
    return top, bottom, per, rows, math.max(0, total - rows)
end

function ui.scrollAchievements(rows)
    local C = ui.collection
    local x, y, w, h = ui.collectionRect()
    local _, _, _, _, most = ui.achLayout(x, y, w, h)
    C.achScroll = math.max(0, math.min(most, math.floor((C.achScroll or 0) + rows)))
end

function ui.drawAchievements(x, y, w, h)
    local C = ui.collection
    local p = ui.profile or {}
    local top, bottom, per, rows, most = ui.achLayout(x, y, w, h)
    C.achScroll = math.max(0, math.min(most, math.floor(C.achScroll or 0)))
    local lx = x + 40
    local trackW = 10
    local areaW = w - 80 - trackW - 8
    local colW = areaW
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.rectangle("fill", lx - 10, top - 6, areaW + 20, bottom - top + 6, 8, 8)
    local nameW = 290
    local descW = colW - 26 - nameW - 16
    for r = 0, rows - 1 do
        local a = Achievements.LIST[C.achScroll + r + 1]
        if a then
            local cy = top + r * per
            local got = Achievements.unlocked(p, a.id)
            -- The state is a mark and a colour, never the colour alone: a ticked
            -- box when done, an empty one when not.
            love.graphics.setColor(tint(got and MINT or IVORY, got and 1 or 0.45))
            love.graphics.rectangle("line", lx + 0.5, cy + 3.5, 15, 15)
            if got then
                love.graphics.setLineWidth(2)
                love.graphics.line(lx + 4, cy + 11, lx + 7, cy + 15, lx + 13, cy + 7)
                love.graphics.setLineWidth(1)
            end
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(got and AMBER or IVORY, got and 1 or 0.75))
            local name = a.name:upper()
            love.graphics.print(name, lx + 26, cy, 0, math.min(1, nameW / math.max(1, fonts.small:getWidth(name))), 1)
            love.graphics.setColor(tint(IVORY, got and 0.75 or 0.62))
            love.graphics.print(a.desc, lx + 26 + nameW + 16, cy, 0, math.min(1, descW / math.max(1, fonts.small:getWidth(a.desc))), 1)
        end
    end
    -- The scroll track: the thumb, and (a click) a page up or down.
    local tx = lx + areaW + 14
    C.achTrack = nil
    if most > 0 then
        local th = bottom - top
        love.graphics.setColor(tint(IVORY, 0.12))
        love.graphics.rectangle("fill", tx, top - 6, trackW, th + 6, 4, 4)
        local bh = math.max(24, th * rows / (rows + most))
        local by = top - 6 + (th + 6 - bh) * C.achScroll / most
        love.graphics.setColor(tint(AMBER, 0.8))
        love.graphics.rectangle("fill", tx, by, trackW, bh, 4, 4)
        C.achTrack = { tx - 6, top - 6, trackW + 12, th + 6 }
    end
end

function ui.drawRecordsFooter(x, y, w, h)
    local pr = prompts()
    local kb = app.lastDevice ~= "gamepad"
    local back = kb and "ESC" or pr.back
    local group = kb and "TAB  NEXT GROUP" or ((pr == Controls.PROMPTS.playstation) and "L1/R1  GROUP" or "LB/RB  GROUP")
    local page = kb and (Lang.t("records.hint.page_kb") .. (ui.recordsPage() == 2 and ("   " .. Lang.t("records.hint.scroll_kb")) or ""))
        or Lang.t("records.hint.pad")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf(page .. "   " .. group .. "   " .. back .. "  BACK", x + 20, y + h - 40, w - 40, "center")
end

function ui.drawRecords(x, y, w, h)
    drawPageButtons(x, y, w)
    if ui.recordsPage() == 2 then
        ui.drawAchievements(x, y, w, h)
        ui.drawRecordsFooter(x, y, w, h)
        return
    end
    local p = ui.profile or {}
    local best = p.best or {}
    local lx, top = x + 40, y + 144
    local colW = math.floor((w - 100) / 2)
    local rx = lx + colW + 30
    local bottom = y + h - 52
    local lineH = fonts.small:getHeight() + 3
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.rectangle("fill", lx - 10, top - 8, colW + 10, bottom - top, 8, 8)
    love.graphics.rectangle("fill", rx - 10, top - 8, colW + 20, bottom - top, 8, 8)
    local function heading(text, hx, hy)
        love.graphics.setFont(fonts.hud)
        love.graphics.setColor(tint(MINT, 1))
        love.graphics.print(text, hx, hy)
        return hy + fonts.hud:getHeight() + 6
    end
    -- Lifetime: two columns of totals.
    local cy = heading("LIFETIME", lx, top)
    local stats = {
        { "RUNS", p.runs or 0 }, { "WINS", p.wins or 0 },
        { "BOSSES", p.bosses or 0 }, { "FISH", p.fish or 0 },
        { "PEARLS", p.coresEarned or 0 }, { "BEST WAVE", best.wave or 0 },
        { "BEST CHAIN", best.chain or 0 }, { "BEST TIME", ((best.winTime or 0) > 0) and mmss(best.winTime) or "-" },
        { "ENDLESS", ((best.endless or 0) > 0) and ("WAVE " .. best.endless) or "-" }, { "DEPTH", Threat.name(p.threat or 0):upper() },
    }
    love.graphics.setFont(fonts.small)
    local half = math.floor((colW - 14) / 2)
    for i, st in ipairs(stats) do
        local sx = lx + ((i % 2 == 0) and (half + 14) or 0)
        local sy = cy + math.floor((i - 1) / 2) * lineH
        love.graphics.setColor(tint(IVORY, 0.7))
        love.graphics.print(st[1], sx, sy)
        love.graphics.setColor(tint(AMBER, 1))
        love.graphics.printf(tostring(st[2]), sx, sy, half, "right")
    end
    cy = cy + math.ceil(#stats / 2) * lineH + 12
    -- Each creature played: runs, wins, best wave.
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(MINT, 1))
    love.graphics.print("CREATURES", lx, cy)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    love.graphics.printf("RUNS  WINS  BEST", lx, cy + fonts.hud:getHeight() - fonts.small:getHeight(), colW - 10, "right")
    cy = cy + fonts.hud:getHeight() + 6
    local any = false
    for _, id in ipairs(Creatures.ORDER) do
        local c = (p.creature or {})[id]
        if c and (c.runs or 0) > 0 and cy + lineH <= bottom then
            any = true
            love.graphics.setColor(tint(IVORY, 0.85))
            love.graphics.print(Creatures.get(id).name:upper(), lx, cy)
            love.graphics.setColor(tint(AMBER, 1))
            love.graphics.printf(string.format("%d  %4d  %4d", c.runs or 0, c.wins or 0, c.bestWave or 0), lx, cy, colW - 10, "right")
            cy = cy + lineH
        end
    end
    if not any then
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.print("None yet.", lx, cy)
    end
    -- The last runs, newest first: the creature and how it ended, then the
    -- day, the depth and the time.
    local ry = heading("RECENT RUNS", rx, top)
    love.graphics.setFont(fonts.small)
    local per = 2 * lineH + 6
    local runs = ui.recentRuns(math.max(1, math.floor((bottom - ry) / per)))
    if #runs == 0 then
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.printf("None yet: every run you finish or leave is kept here.", rx, ry, colW, "left")
    end
    for _, r in ipairs(runs) do
        local wave = tonumber(r.wave) and tostring(r.wave) or "?"           -- (a row from another column order)
        local def = Creatures.DEFS[tostring(r.creature)]
        local name = def and def.name:upper() or tostring(r.creature):upper()
        local ended = (r.result == "won") and "WON"
            or ((r.endless == "yes") and ("ENDLESS, WAVE " .. wave))
            or ((r.result == "dead") and ("DIED AT WAVE " .. wave))
            or ("LEFT AT WAVE " .. wave)
        love.graphics.setColor(tint(IVORY, 0.95))
        love.graphics.print(name, rx, ry)
        love.graphics.setColor(tint((r.result == "won") and MINT or ((r.result == "dead") and CORAL or IVORY), 1))
        love.graphics.printf(ended, rx, ry, colW, "right")
        local date = tostring(r.date or ""):match("^%d+%-(%d+%-%d+ %d+:%d+)") or tostring(r.date or "")
        love.graphics.setColor(tint(IVORY, 0.5))
        love.graphics.print(date .. "   " .. Threat.name(tonumber(r.threat) or 0):upper(), rx, ry + lineH)
        love.graphics.printf(mmss(r.time), rx, ry + lineH, colW, "right")
        ry = ry + per
    end
    ui.drawRecordsFooter(x, y, w, h)
end

function ui.drawCollection()
    ui.backdrop("draft", 0.93)
    local x, y, w, h = ui.collectionRect()
    local C = ui.collection
    ui.layer("collection", x, y, w, h, function()
        drawPanel(x, y, w, h)
        love.graphics.setFont(fonts.mid)
        ui.heading(C.held and "THIS RUN" or "COLLECTION", x, y + 26, w, AMBER, CORAL, 3)
        -- Tabs.
        local tx = x + 40
        local nTabs = #ui.collTabs()
        local tw = (w - 80 - (nTabs - 1) * 10) / nTabs
        -- One font for every tab: the small caps once any label is too wide
        -- (five tabs since the milestones), as the cards' long names do.
        local tabFont = fonts.hud
        for _, name in ipairs(ui.collTabs()) do
            if fonts.hud:getWidth(name) > tw - 10 then tabFont = fonts.small end
        end
        C.tabRects = {}
        for i, name in ipairs(ui.collTabs()) do
            local bx = tx + (i - 1) * (tw + 10)
            local on = C.tab == i
            ui.button(on and "focus" or "normal", bx, y + 66, tw, 36)
            local font = tabFont
            love.graphics.setFont(font)
            love.graphics.setColor(tint(on and AMBER or IVORY, on and 1 or 0.7))
            -- (A label still too wide for its tab is squeezed to fit, as a
            -- family badge's is.)
            local lw = font:getWidth(name)
            local kx = math.min(1, (tw - 8) / math.max(1, lw))
            love.graphics.print(name, math.floor(bx + (tw - lw * kx) / 2), y + 66 + math.floor((36 - font:getHeight()) / 2), 0, kx, 1)
            C.tabRects[i] = { bx, y + 66, tw, 36 }
        end
        -- RECORDS: its own page (ui.drawRecords), no grid.
        if not C.held and ui.COLLECTION_TABS[C.tab] == "RECORDS" then
            C.cellRects, C.variantRects = {}, {}
            ui.drawRecords(x, y, w, h)
            return
        end
        -- The grid: the rows that fit, scrolled to keep the focused one in
        -- view (the user, 2026-11-29: "the item collection doesn't appear
        -- to scroll"); the wheel scrolls it too.
        local items = ui.collList()
        C.index = math.max(1, math.min(#items, C.index))
        local cols, cell, iconScale = ui.collGrid(ui.collLayoutTab())
        local gx, gy = x + 40, y + 124
        if C.lastTab ~= C.tab or C.lastHeld ~= C.held then C.scroll, C.lastTab, C.lastHeld = 0, C.tab, C.held end
        -- The items tab views one variant at a time (chips under the grid):
        -- its cells found in it wear it, the rest fade.
        -- (Variants not open yet: no chips, the milestone to reach in their
        -- place.)
        local noVariants = ui.collLayoutTab() == 2 and not C.held and (ui.closedSystems() or {}).variants
        if noVariants then C.variant = 1 end
        local chipsOn = ui.collLayoutTab() == 2 and not C.held and not noVariants
        local variantNote
        if noVariants then
            local m = Milestones.opener("variants")
            variantNote = "CARD VARIANTS OPEN WITH THE MILESTONE " .. m.name:upper() .. ": " .. m.text:upper()
        end
        local chipsH = chipsOn and ui.variantChips(nil, gx, 0, cols * cell, true)
            or (variantNote and (#select(2, fonts.small:getWrap(variantNote, cols * cell)) * fonts.small:getHeight() + 8)) or 0
        local view = chipsOn and ui.COLL_VARIANTS[C.variant or 1] or "base"
        local rows = math.max(1, math.floor((y + h - 60 - gy - chipsH) / cell))
        local totalRows = math.ceil(#items / cols)
        local frow = math.floor((C.index - 1) / cols)
        if C.follow then
            if frow < C.scroll then C.scroll = frow elseif frow >= C.scroll + rows then C.scroll = frow - rows + 1 end
            C.follow = false
        end
        C.scroll = math.max(0, math.min(math.max(0, totalRows - rows), math.floor(C.scroll or 0)))
        C.cellRects = {}
        for i, it in ipairs(items) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols) - C.scroll
            local cx, cy = gx + col * cell + cell / 2, gy + row * cell + cell / 2
            if row >= 0 and row < rows then
                local on = C.index == i
                love.graphics.setColor(1, 1, 1, on and 0.12 or 0.04)
                love.graphics.rectangle("fill", cx - cell / 2 + 3, cy - cell / 2 + 3, cell - 6, cell - 6, 6, 6)
                local has = view == "base" or (it.variants and it.variants[view])
                local shaded = (view ~= "base" and has) and fx.useVariant(view)
                if iconScale ~= 1 then
                    love.graphics.push()
                    love.graphics.translate(cx, cy)
                    love.graphics.scale(iconScale, iconScale)
                    it.icon(0, 0, has and 1 or 0.28)
                    love.graphics.pop()
                else
                    it.icon(cx, cy, has and 1 or 0.28)
                end
                if shaded then love.graphics.setShader() end
                if on then ui.lumenRim(cx, cy, cell - 12, cell - 12, 0.9) end
                if it.badge then ui.drawBadge(it.badge, cx + cell / 2 - 15, cy - cell / 2 + 14, 10, true) end
                if it.variants then ui.drawVariantDots(it.variants, cx, cy + cell / 2 - 9) end
                C.cellRects[i] = { cx - cell / 2, cy - cell / 2, cell, cell }
            end
        end
        -- A family's note (its count this run, its expansion) under the grid.
        local focused = items[C.index]
        if focused and focused.side then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(focused.sideColor or IVORY, 0.9))
            love.graphics.printf(focused.side, gx + 4, gy + math.min(totalRows, rows) * cell + 16, cols * cell - 8, "left")
        end
        -- The scrollbar, when the grid scrolls.
        if totalRows > rows then
            local tx0, th = gx + cols * cell + 6, rows * cell - 6
            local bh = math.max(16, th * rows / totalRows)
            local by = gy + 3 + (th - bh) * C.scroll / (totalRows - rows)
            love.graphics.setColor(1, 1, 1, 0.08)
            love.graphics.rectangle("fill", tx0, gy + 3, 6, th, 3, 3)
            love.graphics.setColor(tint(MINT, 0.8))
            love.graphics.rectangle("fill", tx0, by, 6, bh, 3, 3)
        end
        C.variantRects = {}
        if chipsOn then ui.variantChips(items[C.index], gx, y + h - 60 - chipsH + 8, cols * cell) end
        if variantNote then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(AMBER, 0.9))
            love.graphics.printf(variantNote, gx, y + h - 60 - chipsH + 8, cols * cell, "left")
        end
        -- The focused entry: an item's card, or its own panel.
        local it = items[C.index]
        local px, pw = gx + cols * cell + 24, x + w - 40 - (gx + cols * cell + 24)
        love.graphics.setColor(0, 0, 0, 0.25)
        love.graphics.rectangle("fill", px, y + 124, pw, h - 124 - 60, 8, 8)
        if it and it.id then
            ui.drawCollCard(it, px, y + 124, pw, h - 124 - 60)
        elseif it then
            love.graphics.push()
            love.graphics.translate(px + pw / 2, y + 190)
            love.graphics.scale(2, 2)
            it.icon(0, 0)
            love.graphics.pop()
            if it.badge then ui.drawBadge(it.badge, px + pw - 30, y + 150, 15) end
            love.graphics.setFont(fonts.mid)
            love.graphics.setColor(tint(it.locked and IVORY or AMBER, 1))
            love.graphics.printf(it.name, px + 10, y + 262, pw - 20, "center")
            local ty = y + 262 + fonts.mid:getHeight() + 6
            if it.tags then
                ui.drawCardLabel(px, ty, pw, "", IVORY, it.tags)
                ty = ty + fonts.small:getHeight() + 8
            end
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, 0.88))
            love.graphics.printf(it.text or "", px + 16, ty, pw - 32, "center")
            local _, lines = fonts.small:getWrap(it.text or "", pw - 32)
            ty = ty + #lines * fonts.small:getHeight() + 12
            if it.note then
                love.graphics.setColor(tint(it.locked and CORAL or MINT, 0.95))
                love.graphics.printf(it.note, px + 16, ty, pw - 32, "center")
                local _, noteLines = fonts.small:getWrap(it.note, pw - 32)
                ty = ty + #noteLines * fonts.small:getHeight() + 8
            end
            if it.variants then
                -- The variants found (apart from its badge): each by name, lit when found.
                local font = fonts.small
                love.graphics.setFont(font)
                local names = {}
                local total = 0
                for _, v in ipairs(Cards.VARIANT_ORDER) do
                    names[#names + 1] = v
                    total = total + font:getWidth(Cards.VARIANTS[v].name) + 12
                end
                local vx = math.floor(px + (pw - total + 12) / 2)
                local n = 0
                for _, v in ipairs(names) do
                    local on = it.variants[v]
                    if on then n = n + 1 end
                    local c = fx.VARIANT_COLOR[v]
                    if v == "negative" then c = IVORY end
                    love.graphics.setColor(c[1], c[2], c[3], on and 1 or 0.22)
                    love.graphics.print(Cards.VARIANTS[v].name, vx, ty)
                    vx = vx + font:getWidth(Cards.VARIANTS[v].name) + 12
                end
                ty = ty + font:getHeight() + 6
            end
            if it.badge then
                local bc = fx.THREAT_COLORS[Threat.ZONES[Threat.clamp(it.badge)].zone]
                love.graphics.setColor(bc[1], bc[2], bc[3], 1)
                love.graphics.printf("BEST WIN: " .. Threat.name(it.badge):upper(), px + 16, ty, pw - 32, "center")
            end
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        local p = prompts()
        local back = (app.lastDevice == "keyboard") and (C.held and "I OR ESC" or "ESC") or p.back
        local variantKey = (not C.held and ui.collLayoutTab() == 2 and not noVariants)
            and (((app.lastDevice == "keyboard") and "V" or p.inspect) .. "  VARIANT   ") or ""   -- (p.inspect: the Y button's name)
        -- (A pad browses on the D-pad and changes group on the shoulders.)
        local kb = app.lastDevice ~= "gamepad"
        local browse = kb and "ARROWS" or "D-PAD"
        local group = kb and "TAB  NEXT GROUP" or ((p == Controls.PROMPTS.playstation) and "L1/R1  GROUP" or "LB/RB  GROUP")
        love.graphics.printf(string.format(C.held and "%d / %d      %s  BROWSE   %s  RESUME"
            or "%d / %d      %s  BROWSE   %s%s   %s  BACK", C.index, #items, browse,
            C.held and back or variantKey, C.held and "" or group, C.held and "" or back),
            x + 20, y + h - 40, w - 40, "center")
    end, nil, nil, nil, 0, ui.pop(C.t0), 0, 0.6)
end

function ui.collectionKey(key)
    local C = ui.collection
    local n = math.max(1, #ui.collList())             -- (RECORDS has no grid: nothing to move through)
    local cols = ui.collGrid(ui.collLayoutTab())
    local moved = true
    local records = not C.held and ui.COLLECTION_TABS[C.tab] == "RECORDS"
    if records and (key == "left" or key == "a" or key == "right" or key == "d") then
        C.recPage = ((key == "left" or key == "a") and 1 or 2)
    elseif records and (key == "up" or key == "w" or key == "down" or key == "s") then
        if ui.recordsPage() == 2 then
            ui.scrollAchievements((key == "up" or key == "w") and -1 or 1)
        else
            moved = false
        end
    elseif key == "left" or key == "a" then
        C.index = (C.index - 2) % n + 1
    elseif key == "right" or key == "d" then
        C.index = C.index % n + 1
    elseif key == "up" or key == "w" then
        if C.index - cols >= 1 then C.index = C.index - cols end
    elseif key == "down" or key == "s" then
        if C.index + cols <= n then C.index = C.index + cols end
    elseif key == "v" and not C.held and ui.collLayoutTab() == 2 and not (ui.closedSystems() or {}).variants then
        C.variant = (C.variant or 1) % #ui.COLL_VARIANTS + 1
    elseif (key == "tab" or key == "e" or key == "pagedown") and not C.held then
        C.tab, C.index = C.tab % #ui.COLLECTION_TABS + 1, 1
    elseif (key == "q" or key == "pageup") and not C.held then
        C.tab, C.index = (C.tab - 2) % #ui.COLLECTION_TABS + 1, 1
    elseif key == "escape" or key == "backspace" or key == "return" or (key == "i" and C.held) then
        C.open = false
        if C.held then
            C.held = false
            if C.resumeAfter and app.game and app.game.mode == "paused" then Game.keypressed(app.game, "p") end
            C.resumeAfter = false
        end
        Sound.play("pickup")
        return
    else
        moved = false
    end
    if moved then
        C.follow = true
        Sound.play("hit", 1.6)
    end
end

-- The collection under the mouse: a tab or a cell.
function ui.collectionHit(mx, my)
    local C = ui.collection
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i, r in pairs(C.tabRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "tab", i end
    end
    if not C.held and ui.COLLECTION_TABS[C.tab] == "RECORDS" then
        for i, r in pairs(C.pageRects or {}) do
            if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "recpage", i end
        end
        local t = C.achTrack
        if t and ui.recordsPage() == 2 and vx >= t[1] and vx <= t[1] + t[3] and vy >= t[2] and vy <= t[2] + t[4] then
            return "recscroll", (vy < t[2] + t[4] / 2) and -1 or 1
        end
    end
    for i, r in pairs(C.cellRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "cell", i end
    end
    for i, r in pairs(C.variantRects or {}) do
        if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "variant", i end
    end
    return nil
end

-- Game over and victory share one summary of the run: a wide, short panel
-- centred between the HUD and the footer, its stats in two columns.
ui.SUMMARY_W, ui.SUMMARY_H = 820, 562              -- (its least height: a row of items)
ui.SUMMARY_MAX_H = VIEW_H - HUD_H - FOOT_H - 12       -- (its most: between the HUD and the footer)
ui.SUMMARY_ROW = 13                                   -- items a row at most
ui.SUMMARY_TITLE_Y, ui.SUMMARY_SUB_Y = 26, 80         -- (the heading clear of the frame's top)
-- The buttons: tall enough for the name and the small line under it, and up
-- off the frame's foot (the two lines ran together, over the frame).
ui.SUMMARY_BTN = { h = 52, lift = 72, labelY = 4, keyY = 31 }

return {}
