-- Reef Reaper -- a run's end: the run log (lastrun.txt and the pace logs),
-- banking a finished run, the damage by source, the summary screen with its
-- buttons, keys and mouse, and the wave-clear panel. Split from main.lua
-- (2026-12-05); its functions fill app.ui and app.fx.

local Creatures = require("creatures")
local Pool = require("pool")
local Families = require("families")
local Game = require("game")
local Say = require("say")
local app = require("app")
local Save = require("save")
local Threat = require("threat")
local Milestones = require("milestones")
local Sound = require("sound")
local Waves = require("waves")
local Workshop = require("workshop")
local Effects = require("effects")
local Kit = require("ui_kit")
local Lang = require("lang")
local Controls = require("controls")
local VIEW_W, VIEW_H, HUD_H, FOOT_H, IVORY = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H, app.IVORY
local MINT, CORAL, AMBER, tint, now, ROMAN = app.MINT, app.CORAL, app.AMBER, app.tint, app.now, app.ROMAN
local fx, ui, fonts, prompts = app.fx, app.ui, app.fonts, app.prompts
local drawPanel, formatTime, drawIconRow = Kit.drawPanel, Kit.formatTime, Kit.drawIconRow

-- The last run, written to lastrun.txt in the save folder (the owner,
-- 2026-12-03, after a run they could not lose and could not say why): its
-- creature and end, trophies, cards, stat buffs and family ranks, and what
-- reached the creature and what became of it (game.lua logHit).
function ui.writeRunLog(state)
    local run = state and state.run
    if not run then return end
    local L = {}
    local function line(text) L[#L + 1] = text end
    local function sorted(t)
        local list = {}
        for k, n in pairs(t or {}) do list[#list + 1] = { k, n } end
        table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
        local out = {}
        for _, e in ipairs(list) do out[#out + 1] = e[1] .. " " .. e[2] end
        return (#out > 0) and table.concat(out, ", ") or "none"
    end
    local c = Creatures.get(state.creatureId)
    local secs = math.floor(run.time or 0)
    line("Reef Reaper: the last run, " .. os.date("%Y-%m-%d %H:%M"))
    line(string.format("%s: %s at wave %d, depth %d, %d:%02d, %d kills%s", Creatures.name(c.id),
        (run.result == "won") and "won" or "ended", state.wave or 0, run.threat or 0, math.floor(secs / 60), secs % 60,
        run.kills or 0, state.devGod and "  (dev god mode on at the end)" or ""))
    local tr = {}
    for _, id in ipairs(require("trophies").list(state)) do tr[#tr + 1] = Pool.name(id) end
    line("Trophies: " .. (#tr > 0 and table.concat(tr, ", ") or "none"))
    local cards = {}
    for _, id in ipairs(ui.heldItems(state)) do
        local v = state.variants and state.variants[id]
        cards[#cards + 1] = Pool.name(id) .. " " .. (ROMAN[Pool.tier(state, id)] or "") .. (v and (" (" .. v .. ")") or "")
    end
    line("Cards: " .. ((#cards > 0) and table.concat(cards, ", ") or "none"))
    local SB = require("statbuffs")
    local buffs = {}
    for _, k in ipairs(SB.ORDER) do
        local n = SB.count(state, k)
        if n > 0 then buffs[#buffs + 1] = SB.name(SB.def(k, state)) .. ((n > 1) and (" x" .. n) or "") end
    end
    line("Stat buffs: " .. ((#buffs > 0) and table.concat(buffs, ", ") or "none"))
    local fams = {}
    for _, f in ipairs(Families.ORDER) do
        local n = (state.ranks or {})[f] or 0
        if n > 0 then fams[#fams + 1] = f .. " " .. n end
    end
    line("Families: " .. ((#fams > 0) and table.concat(fams, ", ") or "none"))
    local H = run.hits or {}
    line("")
    line("What reached the creature: " .. sorted(H.causes))
    local took = H.taken or {}                                  -- (health.lua, W52: damage, not layers)
    local function n(v) return math.floor((v or 0) + 0.5) end
    line(string.format("What became of it: %s\nDamage taken: chitin %d, health %d; healed %d (bites %d)", sorted(H.counts),
        n(took.chitin), n(took.health), n(run.healed), n(run.stolen)))
    -- Wave by wave, and the playtest log every run adds to (pacelog.lua; the
    -- owner, 2026-12-05: measurement tools for pacing and balance).
    local PaceLog = require("pacelog")
    if run.paceCur then PaceLog.endWave(state, "") end      -- (a run left mid-wave)
    line("")
    for _, l in ipairs(PaceLog.table(run)) do line(l) end
    line(PaceLog.timeLine(run))
    line(PaceLog.grazeLine(run))                             -- (close calls pay: game.lua Game.grazed, W56)
    pcall(love.filesystem.write, "lastrun.txt", table.concat(L, "\n") .. "\n")
    local meta = { date = os.date("%Y-%m-%d %H:%M"), build = require("version"), seed = state.runSeed or "",
        creature = state.creatureId, threat = run.threat or 0, result = run.result or "quit", wave = state.wave or 0,
        release = require("build").release and "yes" or "no",
        time = math.floor((run.time or 0) * 10 + 0.5) / 10, kills = run.kills or 0,
        cause = (run.result == "dead") and Game.causeCode(run.cause) or "", cards = #ui.heldItems(state),
        endless = state.endless and "yes" or "", speed = app.settings.gameSpeed or 1 }
    pcall(function()
        love.filesystem.createDirectory("playtest")
        local function append(path, header, lines)
            if #lines == 0 then return end
            if not love.filesystem.getInfo(path) then love.filesystem.write(path, header .. "\n") end
            love.filesystem.append(path, table.concat(lines, "\n") .. "\n")
        end
        -- (Each wave once: a won run that dives on into endless is written again
        -- at its end, with only its new waves.)
        append(PaceLog.WAVES_FILE, PaceLog.header(), PaceLog.waveRows(run, meta, (run.paceWritten or 0) + 1))
        run.paceWritten = #(run.waves or {})
        append(PaceLog.CHOICES_FILE, PaceLog.choiceHeader(), PaceLog.choiceRows(run, meta, (run.choicesWritten or 0) + 1))
        run.choicesWritten = #(run.choices or {})
        append(PaceLog.RUNS_FILE, PaceLog.runHeader(), { PaceLog.runRow(run, meta) })
    end)
end

-- Bank a finished run once (on its gameover or victory event) and keep what
-- it earned for the summary, including any creature it unlocked. On fx, not ui: handleEvent, which calls it, is
-- defined above ui.
function fx.bankRun()
    ui.discardSavedRun()                               -- (a run that ended is not continued)
    if app.game and app.game.endless and ui.bankedRun == app.game.run and ui.bankedEndless ~= app.game.run then
        -- An endless dive ends: its win was banked when it was won; the
        -- deeper waves are their own record and pay their own Pearls.
        ui.bankedEndless = app.game.run
        ui.writeRunLog(app.game)
        local earned, record = Save.recordEndless(ui.profile, app.game.run, app.game.wave, Threat.coreMul(app.game.run.threat or 0))
        ui.payout = { earned = earned, beat = { endless = record }, unlocked = {}, milestones = {} }
        pcall(Save.write, love.filesystem, ui.profile)
        return
    end
    if not (app.game and app.game.run) or ui.bankedRun == app.game.run then return end
    ui.bankedRun = app.game.run
    local before = Creatures.unlocked(ui.profile)
    local earned, beat = Save.record(ui.profile, app.game.run, app.game.score, app.game.creatureId)
    ui.writeRunLog(app.game)
    local reached = Milestones.claim(ui.profile)
    local opened = {}
    for _, id in ipairs(Creatures.ORDER) do
        if Creatures.unlocked(ui.profile)[id] and not before[id] then opened[#opened + 1] = Creatures.name(id) end
    end
    -- (The systems the run went without and the profile has opened since: this
    -- run's end, or a quit part way through it.)
    ui.payout = { earned = earned, beat = beat, unlocked = opened, milestones = reached,
        systems = Milestones.namesOf(Milestones.newlyOpen(app.game.run.closed, Milestones.closed(ui.profile))) }
    ui.followOpened(beat)                              -- (the picker, before syncUnlocks reads it)
    ui.syncUnlocks()
    pcall(Save.write, love.filesystem, ui.profile)
    ui.syncUnlocks()
    if #opened > 0 then Sound.play("bombready") end
end

-- Held items as a centred row, each with its tier (I, II, III; amber once
-- evolved). focusId marks the one the draft's upgrade row has in focus;
-- while it does, items already at III are dimmed (they cannot be upgraded).
-- The run's damage by source (game.lua credit) as shares: { [item id] =
-- percent } for the grown items, and one line for the rest (the creature's
-- own attacks, poison, set bonuses), most first. nil when nothing was dealt.
-- (The creature's own sources and the stat buffs', named "damage.<source>".)
local SOURCES = { spit = true, shell = true, bite = true, burst = true,
    jaw = true, lures = true, aura = true, poison = true, frenzy = true, other = true,
    spore_laden = true, bloodletting = true }
-- A source of damage's name, in capitals: a family rule, one of the
-- creature's own, a card, else its id (the shop's LAST WAVE too, W78).
function ui.damageSourceName(src)
    local fam = src:match("^rank:(%u+)$")
    local rule = fam and Families.RANKS[fam] and Families.RANKS[fam][2]
    return (rule and Lang.upper(Families.rankName(rule))) or (SOURCES[src] and Lang.t("damage." .. src))
        or (Pool.def(src) and Lang.upper(Pool.name(src))) or src:upper()
end
function ui.damageShares(state)
    local d = state.run and state.run.damage
    if not d then return nil end
    local total = 0
    for _, v in pairs(d) do total = total + v end
    if total <= 0 then return nil end
    local share, rest = {}, {}
    for src, v in pairs(d) do
        local pct = math.floor(v / total * 100 + 0.5)
        if Pool.held(state, src) then
            share[src] = (pct < 1 and v > 0) and "<1" or pct
        elseif pct >= 1 then
            rest[#rest + 1] = { ui.damageSourceName(src), pct }
        end
    end
    -- (Ties by name: the list came in a table's order, which changes from one
    -- launch to the next.)
    table.sort(rest, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local line
    for i = 1, math.min(5, #rest) do
        local part = Lang.t("summary.damage.part", { name = rest[i][1], pct = rest[i][2] })
        line = line and Lang.t("summary.damage.join", { head = line, tail = part }) or part
    end
    return share, line
end

-- The line under the heading: how the run ended. A win that opened a deeper
-- level for its creature says that instead (and true): the note above the
-- buttons is often taken (a first win's names new creatures), and a line more
-- would squeeze the items.
function ui.summarySub(state)
    local won = state.mode == "victory"
    local run = state.run
    local beat = won and ui.bankedRun == run and ui.payout and ui.payout.beat
    if beat and beat.threat then
        return Lang.t("summary.depth_opened", { depth = Lang.upper(Threat.name(beat.threat)),
            creature = Lang.upper(Creatures.name(beat.creature)) }), true
    end
    -- A death names its killing hit, finishing the heading: "DEVOURED / by a
    -- Comb Jelly's ram, at wave 5." (game.lua Game.causeText).
    local cause = not won and Game.causeText(run.cause)
    local sub = won and Lang.t("summary.sub.won", { n = Game.LAST_WAVE })
        or (cause and Lang.t("summary.sub.cause", { cause = cause, wave = state.wave }))
        or Lang.t("summary.sub.eaten", { creature = Creatures.name(state.creatureId) })
    if state.endless then
        local pay = (ui.bankedEndless == run and ui.payout) or { earned = 0, beat = {} }
        sub = Lang.t(cause and "summary.sub.endless_cause" or "summary.sub.endless", { wave = state.wave, cause = cause })
        if pay.beat.endless then sub = Lang.t("summary.sub.deepest", { sub = sub }) end
    end
    if (run.threat or 0) > 0 then sub = Lang.t("summary.sub.depth", { sub = sub, depth = Threat.name(run.threat) }) end
    return sub
end

-- Where the summary's parts go, top down, from the panel's top (the owner,
-- 2026-12-04: "Victory screen often gets crowded with items": a second row
-- of items ran into the damage line and the milestone, the panel fixed).
-- As many rows of items as they need, then the rest of the damage, then
-- the note; the panel grows to hold them, and past the room between the
-- HUD and the footer the rows close up.
function ui.summaryLayout(state)
    local L = {}
    L.sub, L.opened = ui.summarySub(state)
    local _, subLines = Say.wrap(fonts.small, L.sub, ui.SUMMARY_W - 48)
    L.top = ui.SUMMARY_SUB_Y + #subLines * Say.height(fonts.small) + 12
    L.items = L.top + 5 * 26 + 16
    L.held = ui.heldItems(state)
    L.share, L.rest = ui.damageShares(state)
    local n = #L.held
    local rows = math.max(1, math.ceil(n / ui.SUMMARY_ROW))
    L.per = math.max(1, math.ceil(n / rows))
    local below = L.share and 66 or 46                -- (an icon's tier and share under its centre)
    -- The systems this run opened take a line of their own above the note.
    L.nowOpen = (ui.bankedRun == state.run and ui.payout and ui.payout.systems) or nil
    local extra = L.nowOpen and (Say.height(fonts.small) + 6) or 0
    local function place(pitch)
        L.rowY = {}
        local cy = L.items + ((rows == 1) and 64 or 54)
        for r = 1, rows do L.rowY[r] = cy; cy = cy + pitch end
        local bottom = L.rowY[rows] + below
        L.restY = bottom + 6
        L.noteY = (L.rest and (L.restY + 28) or (bottom + 12)) + extra
        return L.noteY + Say.height(fonts.small) + 14 + ui.SUMMARY_BTN.lift  -- (the buttons below)
    end
    local need = place(below + 24)
    if need > ui.SUMMARY_MAX_H and rows > 1 then
        need = place(below + 24 - math.ceil((need - ui.SUMMARY_MAX_H) / (rows - 1)))
    end
    L.h = math.max(ui.SUMMARY_H, math.min(ui.SUMMARY_MAX_H, need))
    L.noteY = math.max(L.noteY, L.h - ui.SUMMARY_BTN.lift - 34)   -- (with room, just above the buttons)
    L.openY = L.noteY - extra
    return L
end

function ui.summaryRect()
    local w = ui.SUMMARY_W
    local h = (app.game and app.game.run) and ui.summaryLayout(app.game).h or ui.SUMMARY_H
    -- (Up from a larger HUD's taller foot.)
    return (VIEW_W - w) / 2, math.floor((HUD_H + VIEW_H - FOOT_H * app.settings.hudScale - h) / 2), w, h
end

-- The summary's buttons: HUNT AGAIN and MAIN MENU, and between them (a won
-- run not yet diving) DIVE DEEPER, into endless waves (Game:diveDeeper).
function ui.summaryChoices()
    local p = prompts()
    local list = { { id = "again", label = Lang.t("summary.again"), key = p.restart } }
    if app.game and app.game.mode == "victory" and not app.game.endless then
        list[#list + 1] = { id = "deeper", label = Lang.t("summary.deeper"), key = Lang.t("summary.deeper.sub") }
    end
    list[#list + 1] = { id = "menu", label = Lang.t("summary.menu"), key = (app.lastDevice == "keyboard") and Controls.key("esc") or p.settings }
    return list
end
function ui.summaryButton(i, n)
    n = n or #ui.summaryChoices()
    local x, y, w, h = ui.summaryRect()
    local gap = 24
    local bw = (n >= 3) and 220 or 230
    local B = ui.SUMMARY_BTN
    return x + (w - n * bw - (n - 1) * gap) / 2 + (i - 1) * (bw + gap), y + h - B.lift, bw, B.h
end

local function drawSummaryBody(state, x, y, w, h)
    local won = state.mode == "victory"
    local run = state.run
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    ui.heading(Lang.t(won and "summary.victory" or "summary.devoured"), x, y + ui.SUMMARY_TITLE_Y, w, won and MINT or CORAL, won and IVORY or AMBER, 4)
    love.graphics.setFont(fonts.small)
    local L = ui.summaryLayout(state)
    love.graphics.setColor(tint(IVORY, 0.78))
    if L.opened then love.graphics.setColor(tint(CORAL, app.settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5)))) end
    Say.printf(L.sub, x + 24, y + ui.SUMMARY_SUB_Y, w - 48, "center")
    local top = y + L.top

    -- The numbers count up as the summary opens.
    local k = app.settings.reducedMotion and 1 or math.max(0, math.min(1, (now() - ui.summaryT0() - 0.35) / 0.9))
    k = 1 - (1 - k) ^ 3
    local function up(n) return math.floor((n or 0) * k + 0.5) end
    local depth = Waves.SECTORS[Waves.sector(state.wave)] or "shallows"
    local pay = (ui.bankedRun == run and ui.payout) or { earned = 0, beat = {} }
    local beat = pay.beat
    -- The hunt on the left, the feeding on the right. A new record is tagged
    -- NEW right after its label, its value in amber.
    local function label(id) return Lang.t("summary.stat." .. id) end
    local pearls = { earned = up(pay.earned), held = ui.profile and ui.profile.cores or 0 }
    local cols = {
        {
            { label("waves"), state.endless and tostring(run.wavesCleared)
                or Lang.t("unit.of", { a = run.wavesCleared, b = Game.LAST_WAVE }), beat.wave },
            { label("depth"), state.endless and Lang.t("summary.endless") or Lang.t("sector." .. depth) },
            { label("time"), formatTime(run.time), beat.winTime },
            { label("level"), tostring(state.level or 1) },
            { label("score"), string.format("%06d", up(math.max(0, math.floor(state.score or 0)))), beat.score },
        },
        {
            { label("eaten"), tostring(up(run.kills)), beat.kills },
            { label("bitten"), tostring(up(run.bites)) },
            { label("chain"), tostring(up(run.bestChain)), beat.chain },
            { label("meat"), tostring(up(state.meat)) },
            { label("pearls"), Lang.t("summary.pearls", pearls), nil, AMBER, Lang.t("summary.pearls.short", pearls) },
        },
    }
    local labelDrop = fonts.pixel and 6 or 2          -- small caps on the caps font's baseline
    local margin = 60                                 -- at both edges and between the columns
    local colW = (w - 3 * margin) / 2
    for c, rows in ipairs(cols) do
        local cx = x + margin + (c - 1) * (colW + margin)
        for i, r in ipairs(rows) do
            local ry = top + (i - 1) * 26
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, 0.66))
            -- A value too long for its row falls back to its short form.
            local value = r[2]
            if r[5] and Say.width(fonts.small, r[1]) + 12 + Say.width(fonts.hud, value) > colW then value = r[5] end
            -- (A translation's longer label, and its NEW tag, are squeezed clear of the value.)
            local newW = r[3] and (Say.width(fonts.small, Lang.t("summary.new")) + 10) or 0
            local lk = ui.fitPrintf(r[1], cx, ry + labelDrop, colW - Say.width(fonts.hud, value) - 12 - newW, "left")
            if r[3] then
                love.graphics.setColor(tint(AMBER, app.settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
                Say.print(Lang.t("summary.new"), cx + Say.width(fonts.small, r[1]) * lk + 10, ry + labelDrop)
            end
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(tint(r[4] or (r[3] and AMBER) or IVORY, 1))
            Say.printf(value, cx, ry, colW, "right")
        end
    end

    local my = y + L.items
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    -- The damage screen (the design review, 2026-11-30): each item's share
    -- of the run's damage under it, and what wasn't an item on one line.
    local share, rest, held = L.share, L.rest, L.held
    Say.printf(Lang.t(share and "summary.items.share" or "summary.items"), x, my, w, "center")
    for r, cy in ipairs(L.rowY) do
        local i0 = (r - 1) * L.per + 1
        drawIconRow(state, y + cy, w - 80, { unpack(held, i0, math.min(#held, i0 + L.per - 1)) }, nil, share)
    end
    if rest then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.8))
        ui.fitBlock(rest, x + 30, y + L.restY, w - 60, 26, "center")
    end

    love.graphics.setFont(fonts.small)
    local opened = (ui.bankedRun == run and ui.payout and ui.payout.unlocked) or {}
    local reached = (ui.bankedRun == run and ui.payout and ui.payout.milestones) or {}
    if #opened > 0 then
        love.graphics.setColor(tint(AMBER, app.settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
        local names
        for _, name in ipairs(opened) do names = names and Lang.t("list.comma", { head = names, tail = name }) or name end
        ui.fitLines(Lang.t("summary.new_creature", { names = Lang.upper(names) }), x + 20, y + L.noteY, w - 40, 2, "center")
    elseif #reached > 0 then
        -- (Its name, then each piece's words take the line so far as {line}.)
        local m = reached[1]
        local line = Lang.t("summary.milestone", { name = Lang.upper(Milestones.name(m)) })
        if m.cores > 0 then line = Lang.t("summary.milestone.pearls", { line = line, n = m.cores }) end
        if m.keystone then line = Lang.t("summary.milestone.opens", { line = line, what = Lang.upper(Pool.name(m.keystone)) }) end
        if m.perk then line = Lang.t("summary.milestone.opens", { line = line, what = Lang.upper(Milestones.perkName(m.perk)) }) end
        if #reached > 1 then line = Lang.t("summary.milestone.more", { line = line, n = #reached - 1 }) end
        love.graphics.setColor(tint(AMBER, app.settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(5))))
        ui.fitLines(line, x + 20, y + L.noteY, w - 40, 2, "center")
    end

    if L.nowOpen then                                  -- (a new profile's next step: milestones.lua)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(MINT, 1))
        ui.fitLines(Lang.t("summary.now_open", { what = L.nowOpen }), x + 20, y + L.openY, w - 40, 2, "center")
    end

    -- The buttons: hunt again, dive deeper (a won run), or back to the title
    -- (ui.summaryKey). The Workshop's key is in the footer.
    local ready = (now() - ui.summaryT0()) >= ui.SUMMARY_LOCK
    local choices = ui.summaryChoices()
    for i, c in ipairs(choices) do
        local b = { c.label, c.key }
        local bx, by, bw, bh = ui.summaryButton(i, #choices)
        local focused = ui.summaryFocus == i
        ui.button(focused and "focus" or "normal", bx, by, bw, bh)
        love.graphics.setFont(fonts.hud)
        if focused and ready then
            ui.heading(b[1], bx + 8, by + ui.SUMMARY_BTN.labelY, bw - 16, IVORY, AMBER, 2)
        else
            love.graphics.setColor(tint(IVORY, ready and 0.85 or 0.6))
            ui.fitPrintf(b[1], bx + 8, by + ui.SUMMARY_BTN.labelY, bw - 16, "center")
        end
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(AMBER, ready and 0.9 or 0.6))
        ui.fitPrintf(b[2], bx + 8, by + ui.SUMMARY_BTN.keyY, bw - 16, "center")
        if focused then ui.lumenRim(bx + bw / 2, by + bh / 2, bw, bh, 1) end
    end
end

-- The run summary's choices. Activation waits SUMMARY_LOCK s after it opens,
-- so a Dash or Enter mashed as the run ends never skips it. Enter (or Start)
-- takes the focused button; R hunts again; Esc or Backspace goes to the menu.
ui.SUMMARY_LOCK = 0.6
ui.summaryFocus = 1

function ui.summaryKey(key)
    local ready = (now() - ui.summaryT0()) >= ui.SUMMARY_LOCK
    local choices = ui.summaryChoices()
    local n = #choices
    if key == "left" or key == "a" or key == "up" then
        ui.summaryFocus = (math.max(1, math.min(n, ui.summaryFocus)) - 2) % n + 1
        Sound.play("hit", 1.6)
        return true
    elseif key == "right" or key == "d" or key == "down" then
        ui.summaryFocus = math.max(1, math.min(n, ui.summaryFocus)) % n + 1
        Sound.play("hit", 1.6)
        return true
    elseif key == "return" or key == "kpenter" then
        if ready then
            local c = choices[math.max(1, math.min(n, ui.summaryFocus))]
            if c.id == "again" then ui.huntAgain()
            elseif c.id == "deeper" then ui.diveDeeper()
            else ui.toMenu() end
        end
        return true
    elseif key == "r" then
        if ready then ui.huntAgain() end
        return true
    elseif key == "escape" or key == "backspace" then
        if ready then ui.toMenu() end
        return true
    end
    return false
end

function ui.huntAgain()
    Game.keypressed(app.game, "return")
end

function ui.diveDeeper()
    if app.game:diveDeeper() then Sound.play("dive") end
end

-- Back to the title: a fresh game on the same creature (the run is banked).
-- A run left unfinished is not banked; what it discovered (the cards it
-- offered, the fish it met) still joins the Collection (save.lua Save.see).
function ui.keepDiscoveries()
    if app.game and app.game.run and ui.bankedRun ~= app.game.run and app.game.mode ~= "title" and ui.profile then
        Save.see(ui.profile, app.game.run)
        Milestones.claim(ui.profile)                    -- (a boss beaten or wave 9 reached counts, left or not)
        pcall(Save.write, love.filesystem, ui.profile)
        -- (and its pace: a run left part way still tells where the time went;
        -- not a run kept to continue, which writes its own at its end)
        if not ui.savedRun then
            if (app.game.run.result or "") == "" then app.game.run.result = "quit" end
            pcall(ui.writeRunLog, app.game)
        end
    end
end

function ui.toMenu()
    local id = app.game.creatureId
    ui.keepDiscoveries()                               -- (left from the pause menu)
    app.game = Game.new({ creature = id })
    app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
    ui.syncUnlocks()
    Effects.clear()
    app.toast, ui.swim, ui.handoff, ui.titleOutT0 = nil, nil, nil, nil
    fx.levelTexts, fx.chunks = {}, {}
    ui.menu, ui.menuFocus = "main", 1
    Sound.play("pickup")
end


-- Which summary button (1 or 2) is under a window point, if any.
function ui.summaryHit(mx, my)
    if not (app.game and (app.game.mode == "gameover" or app.game.mode == "victory"))
        or ui.settingsOpen or ui.workshopOpen then
        return nil
    end
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    local n = #ui.summaryChoices()
    for i = 1, n do
        local bx, by, bw, bh = ui.summaryButton(i, n)
        if vx >= bx and vx <= bx + bw and vy >= by and vy <= by + bh then return i end
    end
    return nil
end

-- When the summary shows: at once after a win; after a death, once the swarm
-- has fed (Game.DEATH_TIME), so the body's end plays uncovered.
function ui.summaryT0()
    local died = app.game and app.game.mode == "gameover"
    return (ui.modeT0 or 0) + (died and Game.DEATH_TIME or 0)
end

local function drawSummary(state)
    if now() < ui.summaryT0() then return end
    local won = state.mode == "victory"
    ui.backdrop(won and "victory" or "death", 0.9)
    local x, y, w, h = ui.summaryRect()
    ui.layer("summary", x, y, w, h, function() drawSummaryBody(state, x, y, w, h) end, nil, nil, nil,
        0, ui.pop(ui.summaryT0()), 0, 0.6)
end

local function drawWaveClear(state)
    local w, h = 520, 112
    local x, y = (VIEW_W - w) / 2, 292
    local S = app.settings.hudScale
    love.graphics.push()
    love.graphics.translate(VIEW_W / 2, y + h / 2)
    love.graphics.scale(S, S)
    love.graphics.translate(-VIEW_W / 2, -(y + h / 2))
    drawPanel(x, y, w, h)

    local last = state.wave >= Game.LAST_WAVE
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    Say.printf(Lang.t(last and "waveclear.final" or "waveclear.title"), x, y + 30, w, "center")

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    Say.printf(Lang.t("waveclear.sub"), x, y + 62, w, "center")
    love.graphics.pop()
end

return {
    drawSummary = drawSummary,
    drawWaveClear = drawWaveClear,
}
