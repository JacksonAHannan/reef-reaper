-- Reef Reaper -- the UI kit, shared by every screen (art/STYLE.md, "UI
-- standard"): the fonts and their roles; motion gates for reduced motion;
-- tilted layers and the card shader they draw through; the menu backdrop;
-- the rainbow rim and wave headings; bone panels, buttons, bars and pips;
-- shadowed text; item and HUD icons, and the row of held items; the
-- variants' looks and marks; times as text; the letterbox. Split from
-- main.lua (2026-12-05); its functions fill app.ui and app.fx.

local Say = require("say")
local app = require("app")
local Sprites = require("sprites")
local Cards = require("cards")
local Pool = require("pool")
local Util = require("util")
local Effects = require("effects")
local Lang = require("lang")
local Fit = require("fit")
local VIEW_W, VIEW_H, VOID, IVORY, MINT = app.VIEW_W, app.VIEW_H, app.VOID, app.IVORY, app.MINT
local CORAL, AMBER, PANEL, RULE, VIOLET, tint = app.CORAL, app.AMBER, app.PANEL, app.RULE, app.VIOLET, app.tint
local now, ROMAN, ART_SCALE, ART_W, ART_H, fx = app.now, app.ROMAN, app.ART_SCALE, app.ART_W, app.ART_H, app.fx
local ui, fonts = app.ui, app.fonts
local hex = Util.hex
local GORE = Effects.GORE

-- Drawing helpers ----------------------------------------------------------
-- Text roles (art/STYLE.md, "UI standard"): the caps pixel font for the HUD,
-- labels, buttons and minor headings (hud, mid); the mixed-case small font
-- for body copy and small print (body, small); the large font for headings
-- (big). All at 3x. Vector fonts stand in when the art cannot load.
local function buildFonts()
    local caps = app.sprites and app.sprites:font("font_pixel")
    local small = app.sprites and app.sprites:font("font_pixel_small")
    local large = app.sprites and app.sprites:font("font_pixel_large")
    if caps and small and large then
        fonts.hud, fonts.mid = caps, caps
        fonts.body, fonts.small = small, small
        fonts.big = large
        fonts.pixel = true
        return
    end
    fonts.hud   = love.graphics.newFont(19)
    fonts.body  = love.graphics.newFont(17)
    fonts.small = love.graphics.newFont(14)
    fonts.mid   = love.graphics.newFont(26)
    fonts.big   = love.graphics.newFont(48)
    fonts.pixel = false
end

-- The UI kit (art/STYLE.md, "UI standard"): bone panels and buttons, the jaw
-- focus cursor, bars, pips and shadowed text. Each draws a plain shape when
-- the art is missing. (ui itself: app.lua.)

-- Motion gates for reduced motion: ui.wave is a -1..1 pulse that holds at 1
-- (steady, fully lit) when motion is reduced; ui.t() is the animation clock,
-- held at 0 (first frame) when motion is reduced.
function ui.wave(speed, phase)
    if app.settings.reducedMotion then return 1 end
    return math.sin(now() * speed + (phase or 0))
end

function ui.t()
    return app.settings.reducedMotion and 0 or now()
end

-- Menu motion (research/ui-feel.md). All of
-- it holds still under reduced motion.

-- Ease-out with overshoot (0..1 -> 0..1, peaking a little past 1).
function ui.back(k)
    k = math.max(0, math.min(1, k))
    local c1 = 1.70158
    return 1 + (c1 + 1) * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end

-- A panel's pop-in scale since t0: 0.86 -> 1 with a small overshoot.
function ui.pop(t0)
    if app.settings.reducedMotion then return 1 end
    return 0.86 + 0.14 * ui.back((now() - (t0 or 0)) / 0.32)
end

-- Tilted layers: content drawn crisp (nearest) into its own canvas at the
-- window's pixel density, then drawn smoothly (linear) with a lean, a scale
-- and a drop shadow that is the same canvas darkened.
-- Rotating pixel art directly with nearest sampling shears it.
-- fn(a, b, c) draws the content at its usual absolute position (x, y, w, h).
ui.layers = {}
ui.LAYER_MARGIN = 44                      -- room for jaw cursors and wobble
-- look (optional, a card's): { variant, tx, ty, holes, dim } draws the layer
-- through the card shader (fx.CARD_SHADER): the variant's effect over the
-- whole card, a tilt toward tx/ty, holes (rects) left unshaded, dimmed by dim.
function ui.layer(key, x, y, w, h, fn, a, b, c, rot, sc, dy, lift, alpha, look)
    local m, k = ui.LAYER_MARGIN, ui.screenScale or 1
    local cw, ch = math.ceil((w + 2 * m) * k), math.ceil((h + 2 * m) * k)
    local L = ui.layers[key]
    if not L or L.w ~= cw or L.h ~= ch then
        L = { canvas = love.graphics.newCanvas(cw, ch), w = cw, h = ch }
        L.canvas:setFilter("linear", "linear")
        ui.layers[key] = L
    end
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.setCanvas(L.canvas)
    -- Drop the screen's letterbox scissor before clearing: a clear obeys the
    -- scissor, and the letterbox's offset left the canvas's first offX
    -- columns (and offY rows) uncleared, so old frames piled up there (a
    -- stale rainbow strip beside a menu button in a wide window).
    love.graphics.setScissor()
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.origin()
    love.graphics.scale(k, k)
    love.graphics.translate(m - x, m - y)
    fn(a, b, c)
    love.graphics.pop()
    love.graphics.setCanvas(previous)

    rot, sc, dy, lift, alpha = rot or 0, sc or 1, dy or 0, lift or 0, alpha or 1
    local ox, oy = (m + w / 2) * k, (m + h / 2) * k
    local cx, cy = x + w / 2, y + h / 2
    love.graphics.setBlendMode("alpha", "premultiplied")
    if lift > 0 then
        -- A fake light at the screen centre: the shadow falls away from it,
        -- further the higher the layer is lifted.
        local sx = (cx - VIEW_W / 2) * 0.02 + 2 + 5 * lift
        local sy = 4 + 9 * lift
        love.graphics.setColor(0, 0, 0, 0.42 * alpha)
        love.graphics.draw(L.canvas, cx + sx, cy + dy + sy, rot, sc / k, sc / k, ox, oy)
    end
    love.graphics.setColor(alpha, alpha, alpha, alpha)
    if not (look and fx.drawCardLayer(L, look, x, y, w, h, m, k, cx, cy + dy, rot, sc)) then
        love.graphics.draw(L.canvas, cx, cy + dy, rot, sc / k, sc / k, ox, oy)
    end
    love.graphics.setBlendMode("alpha")
end

-- A card's tilt (fx.CARD_SHADER): the focused card leans toward the mouse
-- when it is over it, as if pressed there; otherwise every card sways
-- gently, the focused one more. Eased; none with reduced motion. Radians.
ui.tilts, ui.TILT_MAX = {}, 0.16
function ui.cardTilt(key, cx, cy, w, h, focused, seed)
    if app.settings.reducedMotion then return 0, 0 end
    local t = now()
    local tx, ty
    local mv = ui.mouseView
    if focused and mv and (t - (ui.mouseAt or -99)) < 3
       and math.abs(mv[1] - cx) < w / 2 + 30 and math.abs(mv[2] - cy) < h / 2 + 30 then
        tx = math.max(-1, math.min(1, (mv[1] - cx) / (w / 2)))
        ty = math.max(-1, math.min(1, (mv[2] - cy) / (h / 2)))
    else
        local amp = focused and 0.55 or 0.25
        tx, ty = amp * math.sin(t * 0.9 + seed), amp * 0.7 * math.sin(t * 0.7 + seed * 1.7)
    end
    local st = ui.tilts[key] or { 0, 0 }
    local e = math.min(1, love.timer.getDelta() * 8)
    st[1], st[2] = st[1] + (tx - st[1]) * e, st[2] + (ty - st[2]) * e
    ui.tilts[key] = st
    return st[1] * ui.TILT_MAX, st[2] * ui.TILT_MAX
end

-- The menu backdrop: a slow psychedelic swirl of bioluminescent ink behind
-- the draft, pause, settings and summary. A domain-warped field, posterised
-- into a few bands with glowing veins where it folds, rendered at art
-- resolution so it stays pixel art. Colours per screen; ui.spin rises when
-- a card is taken and eases back.
ui.BACKDROP_SHADER = [[
extern number time;
extern vec2 res;
extern number swirl;
extern vec3 c1;
extern vec3 c2;
extern vec3 c3;
extern vec3 glow;

float wave(vec2 p, float t) {
    return sin(p.x * 1.7 + t) + sin(p.y * 1.3 - t * 0.8) + sin((p.x + p.y) * 0.9 + t * 0.6);
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 uv = (sc - 0.5 * res) / res.y;
    float r = length(uv);
    float a = atan(uv.y, uv.x) + swirl * (1.2 - r) * 2.5 + time * 0.05;
    vec2 p = vec2(cos(a), sin(a)) * r * 6.0;
    vec2 q = vec2(wave(p, time * 0.7), wave(p + vec2(4.3, 1.7), time * 0.6));
    vec2 w = p + 1.4 * q;
    float v = 0.5 + 0.5 * sin(wave(w, time * 0.5) * 1.3);
    v = floor(v * 6.0) / 5.0;
    vec3 col = mix(c1, c2, smoothstep(0.15, 0.55, v));
    col = mix(col, c3, smoothstep(0.6, 0.95, v));
    float vein = 1.0 - smoothstep(0.0, 0.08, abs(sin(wave(w * 1.3, time * 0.9))));
    col += glow * vein * 0.55;
    col *= 1.0 - 0.6 * r * r;
    return vec4(col, 1.0) * color;
}
]]
-- From the bioluminescent palette (art/STYLE.md): deep water bands with one
-- signal colour in the veins.
ui.BACKDROPS = {
    draft   = { c1 = hex("#070A1A"), c2 = hex("#0A2E5C"), c3 = hex("#2C2466"), glow = hex("#D63BD0") },  -- glow_deep, violet_deep; magenta_mid
    pause   = { c1 = hex("#060814"), c2 = hex("#0A2E5C"), c3 = hex("#16183C"), glow = hex("#1FA0E6") },  -- glow_deep; glow_mid
    death   = { c1 = hex("#0E030A"), c2 = hex("#3D1A47"), c3 = hex("#7A0F22"), glow = hex("#FF2E3F") },  -- coral_deep, ember_dark; ember
    victory = { c1 = hex("#03121A"), c2 = hex("#0A2E5C"), c3 = hex("#183A55"), glow = hex("#4FD8FF") },  -- glow_deep, mint_deep; glow
}
ui.spin = 0.4

-- The draft's focus: a deep-sea rainbow rim, like the iridescent comb rows
-- of a comb jelly, with light travelling round it. It hugs a rounded box of
-- size w x h (the card) in the card's own transform, sampled in art pixels
-- so it stays pixel art. Drawn additively. With reduced motion the colours
-- hold still.
ui.RIM_MARGIN = 30
ui.RIM_SHADER = [[
extern vec2 size;
extern vec2 halfSize;
extern number radius;
extern number time;
extern number power;
const vec3 C0 = vec3(0.310, 0.847, 1.000);   // glow #4FD8FF
const vec3 C1 = vec3(0.502, 0.878, 0.635);   // mint #80E0A2
const vec3 C2 = vec3(0.945, 0.776, 0.416);   // amber #F1C66A
const vec3 C3 = vec3(0.839, 0.231, 0.816);   // magenta #D63BD0
const vec3 C4 = vec3(0.616, 0.498, 0.949);   // violet #9D7FF2
vec3 rainbow(float u) {
    u = fract(u) * 5.0;
    float f = fract(u);
    if (u < 1.0) return mix(C0, C1, f);
    if (u < 2.0) return mix(C1, C2, f);
    if (u < 3.0) return mix(C2, C3, f);
    if (u < 4.0) return mix(C3, C4, f);
    return mix(C4, C0, f);
}
float sdRound(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 p = (tc - 0.5) * size;
    p = (floor(p / 3.0) + 0.5) * 3.0;
    float d = sdRound(p, halfSize, radius);
    float u = atan(p.y / halfSize.y, p.x / halfSize.x) / 6.2831853;
    vec3 c = rainbow(u + time * 0.12) * 1.1;
    // A band of light two art px outside the frame (clear of its pale
    // border, so the colours stay saturated), in a glow that pulses along
    // the rows like beating comb plates.
    float rim = 1.0 - smoothstep(1.5, 4.5, abs(d - 6.0));
    float halo = (d > 0.0) ? exp(-d / 12.0) : 0.0;
    float combs = 0.55 + 0.45 * sin(u * 6.2831853 * 16.0 - time * 6.0);
    float a = (rim * 1.0 + halo * 1.0 * combs) * power;
    return vec4(c * a, a) * color;
}
]]

function ui.rainbowRim(cx, cy, w, h, rot, sc, power)
    if power <= 0.01 then return end
    if ui.rimShader == nil then
        local ok, shader = pcall(love.graphics.newShader, ui.RIM_SHADER)
        ui.rimShader = ok and shader or false
        local d = love.image.newImageData(1, 1)
        d:setPixel(0, 0, 1, 1, 1, 1)
        ui.whitePixel = love.graphics.newImage(d)
    end
    local m = ui.RIM_MARGIN
    local sw, sh = w + 2 * m, h + 2 * m
    if ui.rimShader then
        local s = ui.rimShader
        s:send("size", { sw, sh })
        s:send("halfSize", { w / 2, h / 2 })
        s:send("radius", 9)
        s:send("time", app.settings.reducedMotion and 0 or now())
        s:send("power", power)
        love.graphics.setShader(s)
        -- Added on screen; inside a layer canvas, plain (premultiplied) alpha,
        -- so the layer never holds colour without alpha (see ui.splitBlend).
        love.graphics.setBlendMode(love.graphics.getCanvas() and "alpha" or "add", "premultiplied")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(ui.whitePixel, cx, cy, rot or 0, sw * (sc or 1), sh * (sc or 1), 0.5, 0.5)
        love.graphics.setBlendMode("alpha")
        love.graphics.setShader()
        return
    end
    -- Without shaders: an outline whose colour cycles.
    local k = app.settings.reducedMotion and 0 or (now() * 0.5) % 1
    local c = (k < 0.33) and MINT or ((k < 0.66) and AMBER or VIOLET)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.rotate(rot or 0)
    love.graphics.scale(sc or 1, sc or 1)
    love.graphics.setColor(c[1], c[2], c[3], power)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", -w / 2 - 3, -h / 2 - 3, w + 6, h + 6, 9, 9)
    love.graphics.setLineWidth(1)
    love.graphics.pop()
end

function ui.backdrop(kind, alpha)
    if ui.backdropShader == nil then
        local ok, shader = pcall(love.graphics.newShader, ui.BACKDROP_SHADER)
        ui.backdropShader = ok and shader or false
        if ok then
            ui.backdropCanvas = love.graphics.newCanvas(ART_W, ART_H)
            ui.backdropCanvas:setFilter("nearest", "nearest")
        end
    end
    if not ui.backdropShader then
        love.graphics.setColor(0, 0, 0, alpha)        -- no shader support: a plain dim
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
        return
    end
    local pal = ui.BACKDROPS[kind] or ui.BACKDROPS.pause
    local sh = ui.backdropShader
    sh:send("time", app.settings.reducedMotion and 7 or now())
    sh:send("res", { ART_W, ART_H })
    sh:send("swirl", app.settings.reducedMotion and 0.4 or ui.spin)
    sh:send("c1", pal.c1); sh:send("c2", pal.c2); sh:send("c3", pal.c3); sh:send("glow", pal.glow)
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.setCanvas(ui.backdropCanvas)
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setShader(sh)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", 0, 0, ART_W, ART_H)
    love.graphics.pop()
    love.graphics.setCanvas(previous)
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(ui.backdropCanvas, 0, 0, 0, ART_SCALE, ART_SCALE)
end

-- A wave heading in the current font: each letter rides a wave, the
-- colour swings between c and c2, and magenta and cyan ghosts split either
-- side. Centred in [x, x + w].
-- How the split copies blend: added (they glow) when drawn straight to the
-- screen, but plain alpha inside a layer canvas. An added copy leaves colour
-- with no alpha in the canvas, and when the layer is drawn tilted and scaled
-- with smooth sampling those pixels smear into bright outlines that drift
-- with the sway (the white outline seen on the logo's first letters, which
-- came and went too fast for screenshots).
function ui.splitBlend()
    local cv = love.graphics.getCanvas()
    if cv and cv == fx.ownCanvas then cv = fx.ownPrev end    -- (fading your effects: as drawn where they land)
    return cv and "alpha" or "add"
end

ui.SPLIT_A = { 1, 0.25, 0.7 }
ui.SPLIT_B = { 0.25, 0.95, 1 }
function ui.heading(text, x, y, w, c, c2, amp)
    local font = love.graphics.getFont()
    local motion = not app.settings.reducedMotion
    local t = now()
    local mix = motion and (0.5 + 0.5 * math.sin(t * 2.2)) or 0
    c2 = c2 or c
    local r, g, b = c[1] + (c2[1] - c[1]) * mix, c[2] + (c2[2] - c[2]) * mix, c[3] + (c2[3] - c[3]) * mix
    amp = amp or 4
    local x0 = math.floor(x + (w - Say.width(font, text)) / 2)
    -- A heading wider than its room (a translation) is squeezed to it.
    local k = (w and w > 0) and ui.fitK(font, text, w) or 1
    if k < 1 then
        love.graphics.push()
        love.graphics.translate(x + w / 2, y + Say.height(font) / 2)
        love.graphics.scale(k, k)
        love.graphics.translate(-(x + w / 2), -(y + Say.height(font) / 2))
    end
    local split = motion and (2 + math.floor(1.5 + 1.5 * math.sin(t * 3.7))) or 3
    local splitBlend = ui.splitBlend()
    Say.pin(text)
    for pass = 1, 4 do
        local cx = x0
        if pass == 2 or pass == 3 then love.graphics.setBlendMode(splitBlend) end
        local i = 0
        for ch in text:gmatch(Lang.UTF8) do           -- (by letter: an accented one is two bytes or more)
            i = i + 1
            local dy = motion and math.floor(math.sin(t * 5 + i * 0.55) * amp + 0.5) or 0
            if ch ~= " " then
                if pass == 1 then
                    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
                    Say.print(ch, cx + 3, y + dy + 3)
                elseif pass == 2 then
                    love.graphics.setColor(ui.SPLIT_A[1], ui.SPLIT_A[2], ui.SPLIT_A[3], 0.55)
                    Say.print(ch, cx - split, y + dy)
                elseif pass == 3 then
                    love.graphics.setColor(ui.SPLIT_B[1], ui.SPLIT_B[2], ui.SPLIT_B[3], 0.55)
                    Say.print(ch, cx + split, y + dy)
                else
                    love.graphics.setColor(r, g, b, 1)
                    Say.print(ch, cx, y + dy)
                end
            end
            cx = cx + Say.width(font, ch)
        end
        if pass == 2 or pass == 3 then love.graphics.setBlendMode("alpha") end
    end
    Say.pin()
    if k < 1 then love.graphics.pop() end
end

function ui.has(name, anim)
    return app.sprites ~= nil and app.sprites:has(name, anim)
end

-- An entity's "idle" animation, or its first by name (for art like bg_title
-- whose animation name the code need not know).
function ui.firstAnim(name)
    local e = app.sprites and app.sprites.entities[name]
    if not e then return nil end
    if e.anims.idle then return "idle" end
    local best
    for k in pairs(e.anims) do
        if not best or k < best then best = k end
    end
    return best
end

-- A bone button: look is "normal", "focus" or "disabled".
function ui.button(look, x, y, w, h, alpha)
    if ui.has("ui_button", look) then
        app.sprites:drawNineSlice("ui_button", look, x, y, w, h, alpha or 1)
        return
    end
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], alpha or 1)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    local c = (look == "disabled") and RULE or ((look == "focus") and CORAL or IVORY)
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 8, 8)
end

-- A bar centred on cy: the bone tube, then the fill (kind "fill_meat",
-- "fill_jaw", "fill_health" or "fill_chitin") clipped to fill (0..1). flash
-- (0..1) brightens the fill.
function ui.bar(fill, x, cy, w, kind, flash)
    fill = math.max(0, math.min(1, fill))
    if not ui.has("ui_bar", "frame") then
        love.graphics.setColor(tint(RULE, 1))
        love.graphics.rectangle("fill", x, cy - 4, w, 8)
        local c = (flash and flash > 0.3) and IVORY or ((kind == "fill_jaw") and CORAL or GORE.blood)
        love.graphics.setColor(tint(c, 0.95))
        love.graphics.rectangle("fill", x, cy - 4, math.floor(w * fill), 8)
        return
    end
    local h = app.sprites.entities.ui_bar.h * Sprites.SCALE
    local y = math.floor(cy - h / 2)
    app.sprites:drawNineSlice("ui_bar", "frame", x, y, w, h, 1)
    if fill <= 0 then return end
    -- The scissor works in screen pixels, so clip through the transform.
    local sx, sy, sw, sh = love.graphics.getScissor()
    local x1, y1 = love.graphics.transformPoint(x, y)
    local x2, y2 = love.graphics.transformPoint(x + w * fill, y + h)
    love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
        math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
    app.sprites:drawNineSlice("ui_bar", kind, x, y, w, h, 1)
    if flash and flash > 0 then
        love.graphics.setBlendMode("add")
        app.sprites:drawNineSlice("ui_bar", kind, x, y, w, h, 0.7 * flash)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setScissor(sx, sy, sw, sh)
end

-- A level pip centred on (cx, cy): kind "empty", "filled" or "next".
function ui.pip(kind, cx, cy)
    if ui.has("ui_pips", kind) then
        app.sprites:draw("ui_pips", kind, app.sprites:frameAt("ui_pips", kind, ui.t()), cx, cy)
        return
    end
    if kind == "filled" then
        love.graphics.setColor(tint(MINT, 1))
    elseif kind == "next" then
        love.graphics.setColor(tint(MINT, 0.55 + 0.45 * ui.wave(7)))
    else
        love.graphics.setColor(tint(RULE, 1))
    end
    love.graphics.rectangle("fill", cx - 7, cy - 7, 14, 14)
end

-- Text over the playfield or art: a VOID copy 1 art px down-right first.
function ui.shadowPrintf(text, x, y, limit, align, c, a)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85 * (a or 1))
    Say.printf(text, x + 3, y + 3, limit, align)
    love.graphics.setColor(c[1], c[2], c[3], a or 1)
    Say.printf(text, x, y, limit, align)
end

-- Text that a translation made longer than its room (lang/README.md, "Fit"):
-- the label is squeezed (all of it, evenly) to fit, never past MIN_FIT of its
-- size, and what a squeeze cannot save is cut at a letter with "...". English
-- that already fits is drawn exactly as before (k = 1, no transform). The
-- measuring is fit.lua's (tests/test_fit_text.lua).
ui.MIN_FIT = Fit.MIN_FIT

function ui.fitK(font, text, w) return Fit.k(font, text, w) end
function ui.fitCut(font, text, w, k) return Fit.cut(font, text, w, k) end
function ui.fitNote(font, full, short, w, build, name) return Fit.note(font, full, short, w, build, name) end

-- One line of text, in the current font and colour, in a box w wide at x, y:
-- Say.printf's call when it fits, else squeezed about the box's middle (the
-- line keeps its top and its height's centre). Returns the squeeze.
function ui.fitPrintf(text, x, y, w, align)
    local font = love.graphics.getFont()
    local k = Fit.k(font, text, w)
    if k >= 1 then
        Say.printf(text, x, y, w, align)
        return 1
    end
    text = Fit.cut(font, text, w, k)
    love.graphics.push()
    love.graphics.translate(x, y + Say.height(font) * (1 - k) / 2)
    love.graphics.scale(k, k)
    Say.printf(text, 0, 0, w / k, align)
    love.graphics.pop()
    return k
end

-- Text in a box w wide and h tall, in the current font and colour: wrapped
-- where it fits (as Say.printf does), else squeezed (the whole block, evenly,
-- never past MIN_FIT) until it fits, else cut at its last whole line with
-- "...". valign "middle" or "bottom" places a short block in the box (the
-- default is the top). Returns the squeeze. English that fits is Say.printf's
-- own call, unchanged.
function ui.fitBlock(text, x, y, w, h, align, valign)
    local font = love.graphics.getFont()
    local k, lines, shown = Fit.block(font, text, w, h)
    local bh = #lines * Say.height(font) * k
    local top = y
    if valign == "middle" then top = y + (h - bh) / 2 elseif valign == "bottom" then top = y + h - bh end
    if k >= 1 then
        Say.printf(shown, x, math.floor(top + 0.5), w, align)
        return 1
    end
    love.graphics.push()
    love.graphics.translate(x, math.floor(top + 0.5))
    love.graphics.scale(k, k)
    Say.printf(shown, 0, 0, w / k, align)
    love.graphics.pop()
    return k
end

-- A line of text at y (as Say.printf puts it) whose room is up to n lines:
-- one line is drawn exactly where Say.printf draws it, a longer one grows
-- upward from the same bottom edge (ui.fitBlock), squeezed or cut when n lines are not
-- enough. For footers and hints.
function ui.fitLines(text, x, y, w, n, align)
    local lh = Say.height(love.graphics.getFont())
    local H = lh * n + 2
    -- (A second line grows upward: the line's own bottom edge stays put, which is
    -- where a footer meets its panel's border.)
    return ui.fitBlock(text, x, y + lh - H, w, H, align, "bottom")
end

-- ui.shadowPrintf for one line that is squeezed to its room (ui.fitPrintf).
function ui.shadowFit(text, x, y, w, align, c, a)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85 * (a or 1))
    ui.fitPrintf(text, x + 3, y + 3, w, align)
    love.graphics.setColor(c[1], c[2], c[3], a or 1)
    ui.fitPrintf(text, x, y, w, align)
end

-- Card variants (cards.lua VARIANTS; the user's playtest notes, 2026-11-29):
-- a mode per variant. A card wears its variant through the card shader
-- (fx.CARD_SHADER, below); a held item's small icon through this one, the
-- same looks in miniature: shiny richer with a glint, foil metal under a
-- sheen, holographic a rainbow, negative inverted.
fx.VARIANT_MODE = { shiny = 1, foil = 2, holo = 3, negative = 4 }
-- (The deep-sea looks, 2026-11-30: Glowing a bioluminescent pulse, Nacre a
-- pearl sheen, Iridescent a comb jelly's running rainbow, Abyssal dark and
-- inverted, edged in pale light.)
fx.VARIANT_COLOR = { shiny = { 0.55, 1, 0.85 }, foil = { 0.96, 0.9, 0.94 }, holo = { 0.7, 0.85, 1 }, negative = { 0.2, 0.2, 0.3 } }
fx.VARIANT_SHADER = [[
extern number mode;
extern number time;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float band(float s, float pos, float w) {
    float d = (s - pos) / w;
    return floor(exp(-d * d) * 5.0) / 5.0;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc) * color;
    if (c.a <= 0.0) return c;
    vec2 cell = floor(sc / 3.0);
    float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
    float s = fract((cell.x * 0.75 + cell.y * 0.45) / 40.0 - time * 0.25);
    if (mode < 1.5) {
        // Glowing: a bioluminescent pulse.
        float pulse = floor((0.5 + 0.5 * sin(time * 2.2)) * 4.0) / 4.0;
        c.rgb += (0.12 + 0.22 * pulse) * smoothstep(0.25, 0.9, l) * vec3(0.4, 1.0, 0.8);
    } else if (mode < 2.5) {
        // Nacre: a pearl sheen.
        vec3 pearl = mix(vec3(1.0, 0.86, 0.92), vec3(0.86, 1.0, 0.93), 0.5 + 0.5 * sin(s * 12.0 + time));
        c.rgb = mix(c.rgb, vec3(l) * pearl * 1.2 + 0.06, 0.6) + band(s, 0.5, 0.12) * 0.45 * pearl;
    } else if (mode < 3.5) {
        // Iridescent: a comb jelly's running rainbow.
        vec3 rb = hue(fract(cell.y / 6.0 - time * 0.5));
        float comb = (mod(cell.y, 3.0) < 1.0) ? 1.0 : 0.35;
        c.rgb = 1.0 - (1.0 - c.rgb) * (1.0 - rb * (0.25 + 0.45 * l) * comb);
    } else {
        // Abyssal: opposite colours at the same brightness, cold.
        vec3 inv = vec3(1.0) - c.rgb;
        inv += l - dot(inv, vec3(0.299, 0.587, 0.114));
        c.rgb = mix(vec3(l), inv, 0.75) * vec3(0.8, 0.88, 1.05) * 0.85;
    }
    c.rgb = clamp(c.rgb, 0.0, 1.0);
    return c;
}
]]
-- The card shader (the user, 2026-11-29: card effects "should be done
-- through lua filters and shaders"). A card is drawn into its layer's canvas
-- (ui.layer), then the canvas through this shader on a subdivided mesh:
-- - the vertex stage tilts the card in perspective (ui.cardTilt);
-- - the pixel stage lays the variant's effect over the whole card (frame,
--   art, text): its pattern snapped to the art's pixels, its light moving
--   with the tilt and a slow drift. Shiny: richer colour, a glint sweeping
--   across, pixel stars twinkling. Foil: brushed metal under two bands of
--   light. Holographic: a rainbow that shifts as the card tilts, on a fine
--   grid. Negative: inverted, a cool shine across it.
-- Holes (the variant pill, the FUSION mark) stay unshaded; dim darkens it.
fx.CARD_SHADER = [[
uniform vec2 tilt;
uniform vec2 res;
uniform vec2 pivot;
#ifdef VERTEX
uniform float focal;
vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vec2 p = (vertex_position.xy - pivot) * res;
    float cy = cos(tilt.x), sy = sin(tilt.x);
    float cx = cos(tilt.y), sx = sin(tilt.y);
    vec3 q = vec3(p.x * cy, p.y, p.x * sy);
    q = vec3(q.x, q.y * cx - q.z * sx, q.y * sx + q.z * cx);
    float k = focal / (focal + q.z);
    vertex_position.xy = pivot + q.xy * k / res;
    return transform_projection * vertex_position;
}
#endif
#ifdef PIXEL
uniform float mode;
uniform float time;
uniform float px;
uniform float dim;
uniform vec4 rect;
uniform vec4 hole1;
uniform vec4 hole2;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float band(float s, float pos, float w) {
    float d = (s - pos) / w;
    return floor(exp(-d * d) * 5.0) / 5.0;
}
bool inside(vec2 uv, vec4 r) { return uv.x >= r.x && uv.y >= r.y && uv.x <= r.z && uv.y <= r.w; }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
    vec4 t = Texel(tex, uv);
    if (mode < 0.5 || t.a <= 0.003 || !inside(uv, rect) || inside(uv, hole1) || inside(uv, hole2)) {
        return vec4(t.rgb * (1.0 - dim), t.a) * color;
    }
    vec2 rel = (uv - rect.xy) * res / px;
    vec2 cell = floor(rel);
    vec2 size = max(vec2(1.0), (rect.zw - rect.xy) * res / px);
    vec2 q = cell / size;
    vec3 c = t.rgb / t.a;
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    float lt = tilt.x * 2.6 + tilt.y * 1.4 + sin(time * 0.45) * 0.2;
    float s = q.x * 0.75 + q.y * 0.45;
    // How near the card's edge this pixel is (0 at the edge).
    float edge = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
    if (mode < 1.5) {
        // Glowing: a bioluminescent pulse, strongest round the edges, the
        // bright parts lit from within, and motes of light drifting up.
        float lift = smoothstep(0.3, 0.85, l);
        float pulse = floor((0.5 + 0.5 * sin(time * 2.2 + lt)) * 5.0) / 5.0;
        float rim = 1.0 - smoothstep(0.0, 0.16, edge);
        c += (0.1 + 0.25 * pulse) * lift * vec3(0.45, 1.0, 0.82);
        c += rim * (0.15 + 0.45 * pulse) * vec3(0.3, 0.95, 0.8);
        vec2 home = floor(cell / 9.0);
        float h = hash(home);
        float rise = fract(time * 0.12 + h);
        vec2 mote = vec2(home.x * 9.0 + 2.0 + floor(hash(home + 5.7) * 5.0), (home.y + 1.0 - rise) * 9.0);
        vec2 mq = mote / size;
        bool clear = mq.y < 0.33 || mq.y > 0.8 || mq.x < 0.1 || mq.x > 0.9;
        if (h > 0.55 && clear && abs(cell.x - mote.x) < 0.5 && abs(cell.y - floor(mote.y)) < 0.5) {
            c += (1.0 - lift) * vec3(0.55, 1.0, 0.85) * (1.0 - abs(rise - 0.5) * 2.0);
        }
    } else if (mode < 2.5) {
        // Nacre: mother-of-pearl, the colours softened toward pale pearl, a
        // pink-and-green sheen sweeping across as the card tilts.
        vec3 pearl = mix(vec3(1.0, 0.86, 0.92), vec3(0.86, 1.0, 0.93), 0.5 + 0.5 * sin(q.x * 9.0 - q.y * 6.0 + time * 0.8));
        vec3 m = mix(c, vec3(l) * pearl * 1.2 + 0.06, 0.62);
        float pos = 0.55 + lt * 0.8 + sin(time * 0.6) * 0.15;
        float s2 = q.x * 0.6 - q.y * 0.55 + 0.3;
        float b = band(s2, pos, 0.18) * 0.6 + band(s2, pos - 0.28, 0.05) * 0.45;
        c = m + b * pearl * (0.4 + 0.6 * l);
    } else if (mode < 3.5) {
        // Iridescent: a comb jelly's rainbow running in bands down its comb
        // rows, brighter on the bright parts.
        vec3 rb = hue(fract(q.y * 2.5 + q.x * 0.3 - time * 0.35 + lt * 0.5));
        float comb = (mod(cell.y, 4.0) < 1.0) ? 1.0 : 0.45;
        float w = (0.2 + 0.5 * l) * comb;
        c = 1.0 - (1.0 - c) * (1.0 - rb * w);
        c += band(fract(q.y * 1.2 - time * 0.25), 0.5, 0.06) * rb * 0.4;
    } else {
        // Abyssal: its colours turned to their opposites but each pixel as
        // dark or bright as it was (so it stays dark and its text reads),
        // cold and dimmed, its edges lit pale and a few slow motes.
        vec3 inv = vec3(1.0) - c;
        inv += l - dot(inv, vec3(0.299, 0.587, 0.114));
        inv = mix(vec3(l), inv, 0.75) * vec3(0.8, 0.88, 1.05) * 0.85;
        c = clamp(inv, 0.0, 1.0) + vec3(0.01, 0.015, 0.04);
        float rim = 1.0 - smoothstep(0.0, 0.07, edge);
        c += rim * (0.35 + 0.15 * sin(time * 1.3)) * vec3(0.75, 0.85, 1.0);
        vec2 home = floor(cell / 12.0);
        float h = hash(home + 2.3);
        vec2 mote = home * 12.0 + floor(vec2(hash(home + 9.1), fract(hash(home + 4.4) + time * 0.05)) * 12.0);
        if (h > 0.6 && abs(cell.x - mote.x) < 0.5 && abs(cell.y - mote.y) < 0.5) c += vec3(0.5, 0.6, 0.8) * 0.6;
    }
    c = clamp(c, 0.0, 1.0) * (1.0 - dim);
    return vec4(c * t.a, t.a) * color;
}
#endif
]]
function fx.cardShader()
    if fx.cardShaderObj == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.CARD_SHADER)
        fx.cardShaderObj = ok and sh or false
        if not ok then print("card shader: " .. tostring(sh)) end
    end
    return fx.cardShaderObj or nil
end
-- A unit square in n x n cells, so the tilt's perspective bends smoothly.
function fx.cardMesh()
    if not fx.cardMeshObj then
        local n, verts, map = 12, {}, {}
        for j = 0, n do
            for i = 0, n do verts[#verts + 1] = { i / n, j / n, i / n, j / n, 1, 1, 1, 1 } end
        end
        for j = 0, n - 1 do
            for i = 0, n - 1 do
                local a = j * (n + 1) + i + 1
                local b, c = a + 1, a + n + 1
                local d = c + 1
                for _, v in ipairs({ a, b, c, b, d, c }) do map[#map + 1] = v end
            end
        end
        fx.cardMeshObj = love.graphics.newMesh(verts, "triangles", "static")
        fx.cardMeshObj:setVertexMap(map)
    end
    return fx.cardMeshObj
end
-- Draw a layer's canvas (ui.layer) through the card shader. Returns false
-- when the shader is unavailable (the caller draws it plain).
-- (The sends' vectors, reused: a send copies them into the shader. The
-- performance pass, 2026-12-04: two closures and six tables a card a frame.)
fx.cardScratch = { tilt = { 0, 0 }, res = { 0, 0 }, pivot = { 0, 0 }, rect = { 0, 0, 0, 0 },
    hole1 = { 0, 0, 0, 0 }, hole2 = { 0, 0, 0, 0 }, none = { -1, -1, -1, -1 } }
function fx.cardSend(sh, name, value)
    if sh:hasUniform(name) then sh:send(name, value) end
end
-- The card-space rect (x0, y0)-(x1, y1) into out.
function fx.cardUV(out, m, x, y, k, cw, ch, x0, y0, x1, y1)
    out[1], out[2] = (m + x0 - x) * k / cw, (m + y0 - y) * k / ch
    out[3], out[4] = (m + x1 - x) * k / cw, (m + y1 - y) * k / ch
    return out
end
function fx.drawCardLayer(L, look, x, y, w, h, m, k, cx, cy, rot, sc)
    local sh = fx.cardShader()
    if not sh then return false end
    local cw, ch = L.w, L.h
    local V, send, uv = fx.cardScratch, fx.cardSend, fx.cardUV
    local px, py = (m + w / 2) * k / cw, (m + h / 2) * k / ch
    send(sh, "mode", fx.VARIANT_MODE[look.variant] or 0)
    send(sh, "time", app.settings.reducedMotion and 0 or now())
    V.tilt[1], V.tilt[2] = look.tx or 0, look.ty or 0
    send(sh, "tilt", V.tilt)
    V.res[1], V.res[2] = cw, ch
    send(sh, "res", V.res)
    V.pivot[1], V.pivot[2] = px, py
    send(sh, "pivot", V.pivot)
    send(sh, "focal", 1.8 * math.max(cw, ch))
    send(sh, "px", Sprites.SCALE * k)
    send(sh, "dim", look.dim or 0)
    send(sh, "rect", uv(V.rect, m, x, y, k, cw, ch, x, y, x + w, y + h))
    local holes = look.holes
    local h1, h2 = holes and holes[1], holes and holes[2]
    send(sh, "hole1", h1 and uv(V.hole1, m, x, y, k, cw, ch, h1[1], h1[2], h1[3], h1[4]) or V.none)
    send(sh, "hole2", h2 and uv(V.hole2, m, x, y, k, cw, ch, h2[1], h2[2], h2[3], h2[4]) or V.none)
    local mesh = fx.cardMesh()
    mesh:setTexture(L.canvas)
    love.graphics.setShader(sh)
    love.graphics.draw(mesh, cx, cy, rot, sc / k * cw, sc / k * ch, px, py)
    love.graphics.setShader()
    return true
end

-- Set the variant's shader (nil: none) for a small icon (a held item's).
-- Returns whether one was set.
function fx.useVariant(v)
    if not v then return false end
    if fx.variantShader == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.VARIANT_SHADER)
        fx.variantShader = ok and sh or false
    end
    local sh = fx.variantShader
    if not sh then return false end
    sh:send("mode", fx.VARIANT_MODE[v] or 1)
    sh:send("time", app.settings.reducedMotion and 0 or now())
    love.graphics.setShader(sh)
    return true
end

-- What a variant does, in words (the pick screen and the views).
function fx.variantText(v)
    if not Cards.VARIANTS[v] then return "" end
    return Cards.variantName(v) .. ": " .. Cards.variantJob(v) .. "."
end

-- What a variant does, short (the Collection's column).
function fx.variantShort(v)
    if not Cards.VARIANTS[v] then return "" end
    return Cards.variantName(v) .. ": " .. Cards.variantShort(v) .. "."
end

-- The Collection's marks for the variants found: a dot each, in the
-- variant's colour, lit when found (a ring when not).
function ui.drawVariantDots(found, cx, y)
    local step = 9
    local x0 = cx - step * (#Cards.VARIANT_ORDER - 1) / 2
    for k, v in ipairs(Cards.VARIANT_ORDER) do
        local c = fx.VARIANT_COLOR[v]
        if v == "negative" then c = IVORY end
        local x = x0 + (k - 1) * step
        if found[v] then
            love.graphics.setColor(c[1], c[2], c[3], 1)
            love.graphics.circle("fill", x, y, 3, 8)
        else
            love.graphics.setColor(c[1], c[2], c[3], 0.3)
            love.graphics.circle("line", x, y, 3, 8)
        end
    end
end

-- The variant's pill at a card's foot (ui.variantMarkY).
function ui.drawVariantMark(v, cx, y)
    if not Cards.VARIANTS[v] then return end
    local name = Cards.variantName(v)
    local font = fonts.small
    local w = Say.width(font, name) + 24
    local h = Say.height(font) + 8
    local neg = v == "negative"
    love.graphics.setColor(neg and 0.92 or VOID[1], neg and 0.92 or VOID[2], neg and 0.88 or VOID[3], 0.95)
    love.graphics.rectangle("fill", cx - w / 2, y - h / 2, w, h, h / 2, h / 2)
    if v == "holo" then
        ui.rainbowText(name, cx, y - Say.height(font) / 2 + (fonts.pixel and 1 or 0), font, 1, 0.4)
    else
        local c = fx.VARIANT_COLOR[v]
        love.graphics.setFont(font)
        love.graphics.setColor(c[1], c[2], c[3], 1)
        Say.printf(name, cx - w / 2, y - Say.height(font) / 2 + (fonts.pixel and 1 or 0), w, "center")
    end
end

-- A HUD icon name, or its older stand-in while the new art is missing.
local function hudIconName(preferred, fallback)
    if app.sprites and app.sprites:has("hud_icons", "icons") and app.sprites:named("hud_icons", "icons", preferred) then
        return preferred
    end
    return fallback
end

-- HUD ----------------------------------------------------------------------
local function drawHudIcon(name, cx, cy, alpha)
    if app.sprites then
        app.sprites:draw("hud_icons", "icons", app.sprites:named("hud_icons", "icons", name), cx, cy, false, alpha)
    else
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], alpha)
        love.graphics.circle("fill", cx, cy, 9)
    end
end

local function drawPanel(x, y, w, h)
    if ui.has("ui_panel", "panel") then
        app.sprites:drawNineSlice("ui_panel", "panel", x, y, w, h, 1)
        return
    end
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    love.graphics.setColor(tint(MINT, 0.7))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 10, 10)
    love.graphics.setLineWidth(1)
end

local function drawDim(alpha)
    love.graphics.setColor(0, 0, 0, alpha)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
end

local function drawFallbackIcon(cx, cy, alpha, color)
    local c = color or MINT
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    love.graphics.rectangle("fill", cx - 16, cy - 16, 32, 32, 4, 4)
end

-- An item's icon: a former mutation's (or its evolution's, once evolved) or
-- a former trophy's.
local drawItemIconPlain
local function drawItemIcon(state, id, cx, cy, alpha)
    -- A held item wears its variant's look (fx.useVariant).
    local v = state and state.variants and state.variants[id]
    if v and fx.useVariant(v) then
        drawItemIconPlain(state, id, cx, cy, alpha)
        love.graphics.setShader()
        return
    end
    return drawItemIconPlain(state, id, cx, cy, alpha)
end
drawItemIconPlain = function(state, id, cx, cy, alpha)
    local d = Pool.def(id)
    if d and d.art then id = d.art end        -- a new card borrowing an old card's pictures (cards.lua)
    if app.sprites and app.sprites:has("icons_items", "icons") then
        local f = app.sprites:named("icons_items", "icons", id)
        if f then return app.sprites:draw("icons_items", "icons", f, cx, cy, false, alpha) end
    end
    drawFallbackIcon(cx, cy, alpha, AMBER)
end

-- The items the run holds, in display order.
function ui.heldItems(state)
    local ids = {}
    for _, id in ipairs(Pool.ORDER) do
        if Pool.held(state, id) then ids[#ids + 1] = id end
    end
    return ids
end

-- share ({ [id] = percent }): the summary's damage screen, under each tier.
local function drawIconRow(state, cy, maxW, ids, focusId, share)
    love.graphics.setFont(fonts.small)
    if #ids == 0 then
        love.graphics.setColor(tint(IVORY, 0.6))
        Say.printf(Lang.t("summary.no_items"), 0, cy - 8, VIEW_W, "center")
        return
    end
    local step = math.min(76, maxW / #ids)
    local x0 = VIEW_W / 2 - step * (#ids - 1) / 2
    for i, id in ipairs(ids) do
        local cx = x0 + (i - 1) * step
        local tier = Pool.tier(state, id)
        local maxed = focusId and tier >= Pool.MAX_TIER
        drawItemIcon(state, id, cx, cy, maxed and 0.35 or 1)
        love.graphics.setColor(tint(IVORY, maxed and 0.35 or 0.75))
        Say.printf(ROMAN[tier] or "", cx - 30, cy + 28, 60, "center")
        if share then
            local pct = share[id]
            love.graphics.setColor(tint(pct and AMBER or IVORY, pct and 1 or 0.35))
            Say.printf(pct and (pct .. "%") or "-", cx - 34, cy + 44, 68, "center")
        end
        if id == focusId then ui.lumenRim(cx, cy + 6, math.max(40, step - 8), 64, 0.9) end
    end
end

local function formatTime(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- The view's letterbox in the window: its scale and top-left offset.
-- The view's fit to the window: x scale, x and y offsets, y scale (fx.letterbox).
function ui.letterbox() return fx.letterbox() end

-- A card pushed back while another holds the focus: darkened over its
-- frame's own shape (the art's rounded corners stay clear).
local function drawFocus(x, y, w, h)
    -- The focused row or button wears the jellyfish lights (ui.lumenRim, the
    -- button theme); the draft's cards keep the rainbow rim. Shape and light
    -- mark it, not colour alone: the row's face also turns to its focus style.
    ui.lumenRim(x + w / 2, y + h / 2, w, h, 0.9)
end

return {
    drawHudIcon = drawHudIcon,
    hudIconName = hudIconName,
    drawDim = drawDim,
    drawPanel = drawPanel,
    drawItemIcon = drawItemIcon,
    formatTime = formatTime,
    drawIconRow = drawIconRow,
    drawItemIconPlain = drawItemIconPlain,
    drawFocus = drawFocus,
    buildFonts = buildFonts,
}
