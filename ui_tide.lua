-- Reef Reaper -- the tide before each wave (tides.lua) and the descent's
-- three cards (descent.lua): their cards, focus, keys and choices. Split
-- from main.lua (2026-12-05); its functions fill app.ui.

local Lang = require("lang")
local Say = require("say")
local app = require("app")
local Waves = require("waves")
local Descent = require("descent")
local Sound = require("sound")
local VIEW_W, IVORY, MINT, CORAL, AMBER, RULE = app.VIEW_W, app.IVORY, app.MINT, app.CORAL, app.AMBER, app.RULE
local tint, now, fx, ui, fonts = app.tint, app.now, app.fx, app.ui, app.fonts

-- The tide before each wave (tides.lua; Phase 6): Calm Waters beside one
-- riskier tide, both in full view with every row in the same place (name,
-- DANGER, REWARD) so they compare straight across (design library,
-- forms.md: a small exclusive set stays visible). Focus is a lift, a larger
-- card and the jellyfish lights, as on the menus, never colour alone. The
-- cards deal up from below; input waits TIDE_LOCK so a press left over from
-- the draft cannot choose a tide.
ui.TIDES = require("tides")
ui.tideFocus = 1
ui.TIDE_W, ui.TIDE_H, ui.TIDE_GAP, ui.TIDE_Y, ui.TIDE_LOCK = 330, 330, 56, 390, 0.45

function ui.tideAge() return now() - (ui.modeT0 or 0) end

-- Tide id's reward line and short one, as this run reads them (tides.lua).
function ui.tideReward(id) return ui.TIDES.reward(id, app.game and app.game.run and app.game.run.closed) end

function ui.drawTideCard(id, x, y, w, h, focused)
    local def = ui.TIDES.DEFS[id]
    local ramp = ui.LUMEN[def.lamp]
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ramp, math.floor(x + w / 2 - 7.5), y + 20)
    love.graphics.setFont(fonts.mid)
    ui.shadowFit(ui.TIDES.name(id), x + 10, y + 50 + (fonts.pixel and 3 or 0), w - 20, "center", ramp[3], 1)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", x + 24, y + 94, w - 48, 3)
    for _, r in ipairs({ { Lang.t("tide.card.danger"), ui.TIDES.danger(id), CORAL, 112 },
        { Lang.t("tide.card.reward"), (ui.tideReward(id)), MINT, 222 } }) do
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(r[3], 0.95))
        Say.printf(r[1], x + 18, y + r[4], w - 36, "center")
        love.graphics.setFont(fonts.body)
        love.graphics.setColor(tint(IVORY, 0.88))
        ui.fitBlock(r[2], x + 18, y + r[4] + 26, w - 36, ((r[4] == 112) and 222 or (h - 12)) - r[4] - 26 - 4, "center")   -- (a long translation squeezes, never into the next heading)
    end
end

function ui.drawTide(state)
    ui.backdrop("draft", 0.9)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("tide.screen.title"), 0, 58, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    Say.printf(Lang.t(state.tideRoutes and "tide.screen.choose_route" or "tide.screen.choose_water",
        { wave = state.wave + 1 }), 0, 92, VIEW_W, "center")
    local w, h, gap = ui.TIDE_W, ui.TIDE_H, ui.TIDE_GAP
    local motion = not app.settings.reducedMotion
    local age, t = ui.tideAge(), now()
    for i, id in ipairs(state.tideOffer or {}) do
        local focused = ui.tideFocus == i
        local f = ui.menuLift["tide" .. i] or 0
        local back = motion and ui.back((age - (i - 1) * 0.08) / 0.32) or 1
        local cx = VIEW_W / 2 + (i - 1.5) * (w + gap)
        local cy = ui.TIDE_Y + (1 - back) * 340
        local sc = motion and (1 + 0.06 * f) or (focused and 1.06 or 1)
        local rot = motion and (0.018 * math.sin(t * 1.1 + i * 2.1) * (1 - f) + (1 - back) * 0.3 * (i - 1.5)) or 0
        local dy = motion and -6 * f or 0
        local ramp = ui.LUMEN[ui.TIDES.DEFS[id].lamp]
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3], (0.1 + 0.16 * f + 0.12 * fx.light.beat) * back)
        love.graphics.draw(fx.glowTex(), cx, cy + dy, 0, (w + 120) / 32, (h + 120) / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        local x, y = cx - w / 2, cy - h / 2
        ui.layer("tide" .. i, x, y, w, h, function() ui.drawTideCard(id, x, y, w, h, focused) end, nil, nil, nil,
            rot, sc, dy, 0.35 + 0.35 * f)
        -- Its route's theme, above it (before a themed wave).
        local route = state.tideRoutes and state.tideRoutes[i] and Waves.THEMES[state.tideRoutes[i]]
        if route then
            local top = cy + dy - h * sc / 2 - 16                   -- (clear of the card and its lights as it lifts and swells)
            love.graphics.setFont(fonts.small)
            local rid = state.tideRoutes[i]
            local _, bl = Say.wrap(fonts.small, Waves.themeBlurb(rid), w + 40)
            local by = top - #bl * Say.height(fonts.small)
            ui.shadowPrintf(Waves.themeBlurb(rid), x - 20, by, w + 40, "center", IVORY, 0.8 * back)
            love.graphics.setFont(fonts.mid)
            ui.shadowPrintf(Waves.themeName(rid), x - 20, by - Say.height(fonts.mid) - 4, w + 40, "center", AMBER, back)
        end
        if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
        ui.menuRects["tide" .. i] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
    end
end

-- The descent (descent.lua): between depths, three things the creature
-- sinks past, each a card in the water screen's style (its name, GAIN in
-- mint, COST in coral, the rows level across), focus a lift and the lights;
-- input waits DESCENT_LOCK.
ui.descentFocus = 1
ui.DESCENT_W, ui.DESCENT_H, ui.DESCENT_GAP, ui.DESCENT_Y, ui.DESCENT_LOCK = 300, 320, 36, 380, 0.45
-- Each stop's picture (art/src/descent_events.lua, art job 31: 84x28 art px,
-- 252x84 on the card) under the title's rule; the card grows PIC for it.
ui.DESCENT_PIC = 92
function ui.descentArt() return app.sprites and app.sprites:has("descent_events", "scene") end
function ui.descentH() return ui.DESCENT_H + (ui.descentArt() and ui.DESCENT_PIC or 0) end

function ui.drawDescentCard(id, x, y, w, h, focused, d)
    local def = Descent.DEFS[id]
    local ramp = ui.LUMEN[def.lamp]
    ui.button(focused and "focus" or "normal", x, y, w, h)
    ui.drawOrb(ramp, math.floor(x + w / 2 - 7.5), y + 20)
    love.graphics.setFont(fonts.mid)
    ui.shadowFit(Descent.name(id), x + 10, y + 50 + (fonts.pixel and 3 or 0), w - 20, "center", ramp[3], 1)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", x + 24, y + 94, w - 48, 3)
    local pic = 0
    local frame = ui.descentArt() and app.sprites:named("descent_events", "scene", id)
    if frame then
        love.graphics.setColor(1, 1, 1, 1)
        app.sprites:draw("descent_events", "scene", frame, x + w / 2, y + 104 + 42, false, 1, 0)
        pic = ui.DESCENT_PIC
    end
    for _, r in ipairs({ { Lang.t("descent.card.gain"), Descent.gainText(id, d, app.game and app.game.threat or 0), MINT, 112 + pic },
        { Lang.t("descent.card.cost"), Descent.cost(id), CORAL, 222 + pic } }) do
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(r[3], 0.95))
        Say.printf(r[1], x + 18, y + r[4], w - 36, "center")
        love.graphics.setFont(fonts.body)
        love.graphics.setColor(tint(IVORY, 0.88))
        ui.fitBlock(r[2], x + 18, y + r[4] + 26, w - 36, ((r[4] == 112 + pic) and (222 + pic) or (h - 12)) - r[4] - 26 - 4, "center")
    end
end

function ui.drawDescent(state)
    ui.backdrop("draft", 0.9)
    love.graphics.setFont(fonts.mid)
    ui.heading(Lang.t("descent.screen.title"), 0, 58, VIEW_W, AMBER, CORAL, 4)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.8))
    Say.printf(Lang.t("descent.screen.sub"), 0, 92, VIEW_W, "center")
    local offer = state.descentOffer or {}
    local n = #offer
    local w, h, gap = ui.DESCENT_W, ui.descentH(), ui.DESCENT_GAP
    local motion = not app.settings.reducedMotion
    local age, t = now() - (ui.modeT0 or 0), now()
    local d = math.max(1, state.run and state.run.bosses or 1)
    for i, id in ipairs(offer) do
        local focused = ui.descentFocus == i
        local f = ui.menuLift["descent" .. i] or 0
        local back = motion and ui.back((age - (i - 1) * 0.08) / 0.32) or 1
        local cx = VIEW_W / 2 + (i - (n + 1) / 2) * (w + gap)
        local cy = ui.DESCENT_Y + (1 - back) * 340
        local sc = motion and (1 + 0.06 * f) or (focused and 1.06 or 1)
        local rot = motion and (0.018 * math.sin(t * 1.1 + i * 2.1) * (1 - f) + (1 - back) * 0.3 * (i - (n + 1) / 2)) or 0
        local dy = motion and -6 * f or 0
        local ramp = ui.LUMEN[Descent.DEFS[id].lamp]
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(ramp[2][1], ramp[2][2], ramp[2][3], (0.1 + 0.16 * f + 0.12 * fx.light.beat) * back)
        love.graphics.draw(fx.glowTex(), cx, cy + dy, 0, (w + 120) / 32, (h + 120) / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        local x, y = cx - w / 2, cy - h / 2
        ui.layer("descent" .. i, x, y, w, h, function() ui.drawDescentCard(id, x, y, w, h, focused, d) end, nil, nil, nil,
            rot, sc, dy, 0.35 + 0.35 * f)
        if focused then ui.lumenRim(cx, cy + dy, w * sc, h * sc, 0.5 + 0.5 * f) end
        ui.menuRects["descent" .. i] = { cx = cx, cy = cy + dy, hw = w * sc / 2, hh = h * sc / 2 }
    end
end

function ui.descentActivate(i)
    if not app.game or app.game.mode ~= "descent" or now() - (ui.modeT0 or 0) < ui.DESCENT_LOCK then return end
    ui.descentFocus = i
    if app.game:chooseDescent(i) then ui.spin = 1.0 end
end

function ui.descentKey(key)
    local n = #(app.game.descentOffer or {})
    if key == "left" or key == "a" or key == "right" or key == "d" then
        local f = math.max(1, math.min(n, ui.descentFocus + ((key == "left" or key == "a") and -1 or 1)))
        if f ~= ui.descentFocus then
            ui.descentFocus = f
            Sound.play("hit", 1.6)
        end
    elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= n then
        ui.descentActivate(tonumber(key))
    elseif key == "return" then
        ui.descentActivate(ui.descentFocus)
    end
end

function ui.tideActivate(i)
    if not app.game or app.game.mode ~= "tide" or ui.tideAge() < ui.TIDE_LOCK then return end
    ui.tideFocus = i
    if app.game:chooseTide(i) then ui.spin = 1.0 end
end

function ui.tideKey(key)
    local n = #(app.game.tideOffer or {})
    if key == "left" or key == "a" or key == "right" or key == "d" then
        local f = math.max(1, math.min(n, ui.tideFocus + ((key == "left" or key == "a") and -1 or 1)))
        if f ~= ui.tideFocus then
            ui.tideFocus = f
            Sound.play("hit", 1.6)
        end
    elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= n then
        ui.tideActivate(tonumber(key))
    elseif key == "return" then
        ui.tideActivate(ui.tideFocus)
    end
end

return {}
