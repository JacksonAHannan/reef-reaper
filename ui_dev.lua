-- Reef Reaper -- the developer cheats' keys and their panel (dev.lua). Split
-- from main.lua (2026-12-05); its functions fill app.ui.

local Dev = require("dev")
local Say = require("say")
local app = require("app")
local Game = require("game")
local Save = require("save")
local Sound = require("sound")
local VIEW_W, VIEW_H, VOID, MINT, VIOLET = app.VIEW_W, app.VIEW_H, app.VOID, app.MINT, app.VIOLET
local tint, now, ui, fonts = app.tint, app.now, app.ui, app.fonts

-- Developer cheats (dev.lua): F1 toggles them; F2-F8 act while they are on,
-- and a legend in the lower left lists them.
function ui.devKey(key)
    local label
    if key == "f2" then
        label = Dev.toggleGod(app.game)
    elseif key == "f3" then
        label = Dev.clearWave(app.game)
    elseif key == "f4" then
        label = Dev.nextBoss(app.game, Game.BOSS_EVERY, Game.LAST_WAVE)
    elseif key == "f5" then
        label = Dev.levelUp(app.game)
    elseif key == "f6" then
        label = Dev.refill(app.game)
    elseif key == "f7" then
        label = Dev.hurtBoss(app.game)
    elseif key == "f8" then
        ui.devSpeed = Dev.nextSpeed(ui.devSpeed or 1)
        label = "SPEED X" .. ui.devSpeed
    elseif key == "f10" then
        ui.devAllCreatures = not ui.devAllCreatures
        ui.syncUnlocks()
        label = ui.devAllCreatures and "ALL CREATURES, ZONES AND SYSTEMS OPEN" or "CREATURE, ZONE AND SYSTEM LOCKS BACK"
    elseif key == "f12" then
        -- The old second and final bosses (the eel and the squid) in place
        -- of the shipped reworks, the gulper and the Dread Squid (2026-12-06),
        -- from the next of their fights, and back (boss.lua). ui.devReworks
        -- marks the run a cheat's while the old ones are in.
        local Boss = require("boss")
        local on = not (Boss.GULPER and Boss.DREAD)
        Boss.GULPER, Boss.DREAD, ui.devReworks = on, on, not on
        label = on and "THE GULPER AND THE DREAD SQUID BACK (THEIR NEXT FIGHTS)" or "THE OLD EEL AND SQUID (THEIR NEXT FIGHTS)"
    elseif key == "f9" then
        ui.profile.cores = ui.profile.cores + 500
        pcall(Save.write, love.filesystem, ui.profile)
        label = "+500 PEARLS (" .. ui.profile.cores .. ")"
    else
        return false
    end
    ui.devNote = { text = label or "NOT NOW", t0 = now() }
    Sound.play("pickup", label and 1.4 or 0.7)
    return true
end

function ui.drawDev()
    if not ui.dev then return end
    -- One quiet line just above the footer, clear of the draft's buttons.
    local parts = { "DEV" }
    for _, k in ipairs(Dev.KEYS) do
        local v = ""
        if k.key == "f2" and app.game.devGod then v = " ON" end
        if k.key == "f8" then v = " X" .. (ui.devSpeed or 1) end
        if k.key == "f12" and ui.devReworks then v = " ON" end
        parts[#parts + 1] = k.key:upper() .. " " .. k.short .. v
    end
    local line = table.concat(parts, "   ")
    love.graphics.setFont(fonts.small)
    local w, lh = Say.width(fonts.small, line), Say.height(fonts.small)
    local x, y = math.floor((VIEW_W - w) / 2), VIEW_H - 52
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
    love.graphics.rectangle("fill", x - 8, y - 4, w + 16, lh + 8)
    love.graphics.setColor(tint(VIOLET, 1))
    Say.print(line, x, y)
    local n = ui.devNote
    if n and now() - n.t0 < 1.6 then
        ui.shadowPrintf(n.text, 0, y - lh - 12, VIEW_W, "center", VIOLET, 1)
    end
    -- The wave's pace as it plays (pacelog.lua), for playtests: its time, the
    -- tail after its last fish set out, the waiting on spawns, kills a
    -- second, the longest stretch without a kill, layers lost.
    local w = app.game and app.game.run and app.game.run.paceCur
    if w then
        local function ms(s) s = math.floor(s + 0.5); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
        local pace = string.format("PACE  WAVE %d %s  TIME %s  TAIL %s  WAIT %s  KILLS/S %.2f  NO-KILL %.0fs  LAYERS %d  LEFT %d",
            w.wave, (w.theme ~= "" and w.theme:upper() or "PLAIN"), ms(w.time), ms(w.tail), ms(w.wait),
            (w.time > 0) and (w.kills / w.time) or 0, w.gap, w.layers, app.game.budgetLeft or 0)
        local pw = Say.width(fonts.small, pace)
        local px = math.floor((VIEW_W - pw) / 2)
        local py = y - lh - 12 - ((n and now() - n.t0 < 1.6) and (lh + 8) or 0)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.72)
        love.graphics.rectangle("fill", px - 8, py - 4, pw + 16, lh + 8)
        love.graphics.setColor(tint(MINT, 1))
        Say.print(pace, px, py)
    end
end

-- Workshop: spend Cores on permanent power (workshop.lua) between runs, from
-- the title or a run's summary. One row per item, then PRESTIGE (open once
-- every item is maxed; it asks for a second press, since it empties the
-- Workshop), then BACK. A purchase saves at once and applies from the next
-- run.
ui.WORKSHOP_W, ui.WORKSHOP_H = 680, 668

return {}
