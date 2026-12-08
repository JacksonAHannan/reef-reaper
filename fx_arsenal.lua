-- Reef Reaper -- what the creature's cards put in the water: familiars,
-- thralls, the card expansion's things (cardfx2.lua), the arsenal (Phase 5,
-- arsenal.lua) and the Anglerfish's lures. Split from main.lua (2026-12-05);
-- its functions fill app.fx.

local app = require("app")
local Cards = require("cards")
local CardFx = require("cardfx")
local Effects = require("effects")
local Sprites = require("sprites")
local Clarity = require("clarity")
local IVORY, MINT, CORAL, AMBER, VIOLET, now = app.IVORY, app.MINT, app.CORAL, app.AMBER, app.VIOLET, app.now
local fx, ui = app.fx, app.ui
local GORE = Effects.GORE

-- One familiar: its own art (the art agent's), turned to its heading, with
-- its glow; until that art exists, a fry tinted in the creature's mint.
-- A card's small effect from its own art (art/src/cardfx_bits.lua, art job
-- 7: an Acid Bubble, Roe Drop's sac), lit with its glow. False when the art
-- is missing, so the caller draws its old shapes.
local function drawBit(anim, x, y)
    if not (app.sprites and app.sprites:has("cardfx_bits", anim)) then return false end
    local f = app.sprites:frameAt("cardfx_bits", anim, app.settings.reducedMotion and 0 or now())
    app.sprites:draw("cardfx_bits", anim, f, x, y, false, 1, 0)
    if app.sprites:has("cardfx_bits", anim .. "_glow") then
        love.graphics.setBlendMode(ui.splitBlend())
        app.sprites:draw("cardfx_bits", anim .. "_glow", f, x, y, false, 0.9 * fx.light.glow, 0)
        love.graphics.setBlendMode("alpha")
    end
    return true
end

-- One of the card marks (art/src/cardfx_marks.lua, art job 7: the Shadow
-- Twin's ink, Husk Pod's cracks) laid over a creature's copy: bodyA its
-- alpha, glowA its light's (added), frame by time unless one is given, k its
-- scale (default 1, the art's own pixels). False when the art is missing.
local function drawMark(anim, x, y, frame, bodyA, glowA, k)
    local sp = app.sprites
    if not (sp and sp:has("cardfx_marks", anim)) then return false end
    local f = frame or sp:frameAt("cardfx_marks", anim, app.settings.reducedMotion and 0 or now())
    local scaled = k and k ~= 1
    if scaled then sp:drawScaled("cardfx_marks", anim, f, x, y, 0, k, bodyA)
    else sp:draw("cardfx_marks", anim, f, x, y, false, bodyA, 0) end
    if sp:has("cardfx_marks", anim .. "_glow") then
        love.graphics.setBlendMode(ui.splitBlend())
        if scaled then sp:drawScaled("cardfx_marks", anim .. "_glow", f, x, y, 0, k, glowA)
        else sp:draw("cardfx_marks", anim .. "_glow", f, x, y, false, glowA, 0) end
        love.graphics.setBlendMode("alpha")
    end
    return true
end

local function drawFamiliar(name, x, y, heading, small)
    local t = now()
    local art = (app.sprites and app.sprites:has(name, "idle")) and name or nil
    if art then
        local f = app.sprites:frameAt(art, "idle", t)
        app.sprites:draw(art, "idle", f, x, y, false, 1, heading)
        if app.sprites:has(art, "idle_glow") then
            love.graphics.setBlendMode(ui.splitBlend())
            app.sprites:draw(art, "idle_glow", f, x, y, false, 0.9, heading)
            love.graphics.setBlendMode("alpha")
        end
    elseif app.sprites and app.sprites:has("fry", "idle") then
        app.sprites.tint = MINT
        local f = app.sprites:frameAt("fry", "idle", t)
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.scale(small and 0.8 or 1.2)
        app.sprites:draw("fry", "idle", f, 0, 0, false, 1, heading)
        if app.sprites:has("fry", "idle_glow") then            -- lit, so it reads as a friend, not a shadow
            love.graphics.setBlendMode(ui.splitBlend())
            app.sprites.tint = IVORY
            app.sprites:draw("fry", "idle_glow", f, 0, 0, false, 1, heading)
            love.graphics.setBlendMode("alpha")
        end
        love.graphics.pop()
        app.sprites.tint = nil
    else
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
        love.graphics.circle("fill", x, y, small and 5 or 8, 12)
    end
end

function fx.drawFamiliars(state)
    local f = state.familiars
    if not f then return end
    if f.remora then drawFamiliar("remora", f.remora.x, f.remora.y, f.remora.aim + math.pi / 2) end
    if f.pilot then
        drawFamiliar("pilot_fish", f.pilot.x, f.pilot.y, 0)
        if f.pilot.t <= 0 then                      -- ready: a small light over it
            love.graphics.setBlendMode("add")
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.25 + 0.15 * fx.light.beat)
            love.graphics.circle("fill", f.pilot.x, f.pilot.y, 16, 16)
            love.graphics.setBlendMode("alpha")
        end
    end
    if f.bait then
        for _, fish in ipairs(f.bait.fish) do drawFamiliar("bait_fish", fish.x, fish.y, fish.heading or 0, true) end
    end
end

-- The creature's allies, marked and lit (W56, the owner, 2026-12-07:
-- "There's still some visibility problems with enemies versus friendly
-- units"; art job 35, the owner: "creatures spawning from the player ...
-- need their own glow art for dark levels"). Every friendly unit (clarity.lua
-- Clarity.allies) wears the creature marker's line: mint, an art pixel
-- outside its silhouette (fx.ALLY_LINE_SHADER: the pixels round the
-- sprite's own, in its own art pixels, so it turns with it and never tints a
-- translucent body); one drawn in shapes, a mint ring an art pixel round
-- it. Drawn over the depth light and the Deep Dark, so it reads in the deep
-- as in the shallows; what fadeOwnFx thins near the creature is thinned
-- here too (fx.ownBegin). When the water is dark, as before: their
-- `idle_glow` (a mint lit contour with amber eyes) drawn again over it,
-- additively, at the frame, place and heading their bodies have, as
-- fx.drawEnemyGlow does the fish's; the risen (fx.drawThralls), the Comb
-- Ring and, in the Deep Dark, the creature's hunting spores.
fx.ALLY_LINE_SHADER = [[
extern vec2 texel;
extern vec4 rect;
float cover(Image t, vec2 uv) {
    if (uv.x < rect.x || uv.y < rect.y || uv.x > rect.z || uv.y > rect.w) return 0.0;
    return Texel(t, uv).a;
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    if (cover(tex, tc) > 0.1) return vec4(0.0);
    float n = max(max(cover(tex, tc + vec2(texel.x, 0.0)), cover(tex, tc - vec2(texel.x, 0.0))),
        max(cover(tex, tc + vec2(0.0, texel.y)), cover(tex, tc - vec2(0.0, texel.y))));
    return (n > 0.1) ? color : vec4(0.0);
}
]]
fx.allyList = {}
fx.allyQuads = setmetatable({}, { __mode = "k" })
-- An ally's art and animation: its own, a risen fish's swimming art, or the
-- creature's (the Shadow Twin, the Cuttle Ghost); nil when it has none.
function fx.allyArt(state, e)
    local sp = app.sprites
    if e.art then
        local anim = e.anim or "idle"
        return sp:has(e.art, anim) and e.art or nil, anim
    end
    if e.thrall then
        local name = fx.formArt({ type = e.thrall.type, form = e.thrall.form })
        if not sp.entities[name] then return nil end
        for _, try in ipairs({ "flight", "idle", "idle_intact", "fly" }) do
            if sp:has(name, try) then return name, try end
        end
        return nil
    end
    if e.creature then
        local name = app.playerArt and app.playerArt(state)
        if name and sp.entities[name] and sp:has(name, "idle") then return name, "idle" end
    end
    return nil
end
-- One ally's line: its frame grown an art pixel each way (the frame's own
-- bounds sent, so the sheet's next frame never shows), placed as
-- Sprites:draw places the frame, turned to its heading.
local function drawLine(sh, name, anim, f, cx, cy, rot, k)
    local e = app.sprites.entities[name]
    local quad = e.anims[anim].quads[f] or e.anims[anim].quads[1]
    local iw, ih = e.image:getDimensions()
    local qx, qy, qw, qh = quad:getViewport()
    local big = fx.allyQuads[quad]
    if not big then
        big = love.graphics.newQuad(qx - 1, qy - 1, qw + 2, qh + 2, iw, ih)
        fx.allyQuads[quad] = big
    end
    sh:send("texel", { 1 / iw, 1 / ih })
    sh:send("rect", { qx / iw, qy / ih, (qx + qw) / iw, (qy + qh) / ih })
    local s = Sprites.SCALE * (k or 1)
    local x = math.floor(cx - e.ax * s + 0.5) + e.ax * s
    local y = math.floor(cy - e.ay * s + 0.5) + e.ay * s
    love.graphics.draw(e.image, big, x, y, rot or 0, s, s, e.ax + 1, e.ay + 1)
end
local function allyLines(state, list, own, t, dark)
    local sp, S = app.sprites, Sprites.SCALE
    local A, C = Clarity.ALLY_A, Clarity.ALLY
    local sh = ui.shader("allyLine", fx.ALLY_LINE_SHADER)
    local rings = false
    if sh then love.graphics.setShader(sh) end
    for _, e in ipairs(list) do
        if (e.own or false) == own then
            local name, anim = fx.allyArt(state, e)
            if not name then
                rings = true
            elseif sh then
                love.graphics.setColor(C[1], C[2], C[3], A * (e.alpha or 1))
                drawLine(sh, name, anim, sp:frameAt(name, anim, t + (e.phase or 0)), e.x, e.y, e.heading, e.k)
            end
        end
    end
    love.graphics.setShader()
    if not rings then return end
    -- Those drawn in shapes (or missing their art): a mint ring round each;
    -- the Comb Ring (mint itself) redrawn over the dark.
    love.graphics.setLineWidth(S)
    for _, e in ipairs(list) do
        if (e.own or false) == own and not fx.allyArt(state, e) then
            if e.ring then
                if dark then
                    love.graphics.setLineWidth(2)
                    love.graphics.setColor(C[1], C[2], C[3], 0.35 + 0.2 * fx.light.beat)
                    love.graphics.circle("line", e.x, e.y, e.r, 48)
                    love.graphics.setLineWidth(S)
                end
            else
                love.graphics.setColor(C[1], C[2], C[3], A * (e.alpha or 1))
                love.graphics.circle("line", e.x, e.y, (e.r or Clarity.ALLY_RING_R) + S, 16)
            end
        end
    end
    love.graphics.setLineWidth(1)
end
function fx.drawAllyLight(state)
    if not (app.sprites and state.player) then return end
    local list = fx.allyList
    for i = #list, 1, -1 do list[i] = nil end
    Clarity.allies(state, list)
    local t = now()
    local sp = app.sprites
    local dark = fx.dark > 0.01
    local dim = dark or (fx.ambient or 1) <= 0.985
    if dim then
        love.graphics.setBlendMode("add")
        for _, e in ipairs(list) do
            -- The glow of the pose shown (puff_glow while the Puffer puffs),
            -- as faint as the body (the Egg Clutch's regrowing egg).
            -- On its body's frame (its own beat, Clarity.allyPhase).
            local glow = e.anim and (e.anim .. "_glow") or "idle_glow"
            if e.art and sp:has(e.art, glow) then
                sp:drawScaled(e.art, glow, sp:frameAt(e.art, e.anim or "idle", t + (e.phase or 0)), e.x, e.y, e.heading or 0, e.k or 1,
                    0.9 * (e.alpha or 1))
            end
        end
        love.graphics.setBlendMode("alpha")
        fx.drawThralls(state)
        if dark then fx.drawSporesLit(state) end
    end
    allyLines(state, list, false, t, dim)
    local own = fx.ownBegin(state)
    allyLines(state, list, true, t, dim)
    fx.ownEnd(own)
end

-- Phase 5 (arsenal.lua). On the sea floor ("ground", under the fish):
-- anemones, mines, quills, decoys, vents, whirlpools. Over the creature:
-- auras, orbiters, hatchlings, lice, tendrils, the cloak and the Leviathan.
fx.INK = { 0.16, 0.1, 0.24 }
fx.BURST_COLOR = { roe = { 1, 0.6, 0.25 }, decoy = { 0.42, 0.3, 0.6 }, mine = VIOLET, bloom = VIOLET,
    scent = GORE.blood }
-- A risen fish's halo (art job 35: `risen_glow`, small, medium, large) by its
-- art's hitbox, as the sheet was drawn: the longer side up to 7 px small, up
-- to 14 medium, else large.
function fx.risenSize(name)
    local e = app.sprites.entities[name]
    local hb = e and e.meta and e.meta.hitbox
    local m = hb and math.max(hb.w, hb.h) or (e and math.max(e.w, e.h)) or 14
    return (m <= 7) and "small" or ((m <= 14) and "medium" or "large")
end

-- Thrall (keystone): each risen fish is its own kind, drawn as a mint ghost
-- of itself, facing its prey, fading as its time runs out (whole while it
-- trails you between waves, its time stopped), with a halo of soul-light over
-- it (`risen_glow`) so any kind reads as risen. Drawn again over the dark
-- (fx.drawAllyLight).
function fx.drawThralls(state)
    local S = state.keystone
    if not (S and app.sprites and #S.thralls > 0) then return end
    -- Additive, so the dark bodies turn to light: a soft mint glow, then the
    -- fish itself lit mint (a multiplied tint left them nearly black).
    local tex = fx.glowTex()
    love.graphics.setBlendMode("add")
    for _, h in ipairs(S.thralls) do
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.35 * Clarity.thrallFade(h))
        love.graphics.draw(tex, h.x, h.y, 0, 64 / 32, 64 / 32, 16, 16)
    end
    app.sprites.tint = MINT
    for _, h in ipairs(S.thralls) do
        local name = fx.formArt({ type = h.type, form = h.form })
        -- Its swimming art; an armoured fish has only its plated idles, the
        -- mothership its "fly" (a risen fish of any kind must draw).
        local anim
        if app.sprites.entities[name] then
            for _, try in ipairs({ "flight", "idle", "idle_intact", "fly" }) do
                if app.sprites:has(name, try) then anim = try; break end
            end
        end
        if anim then
            app.sprites:draw(name, anim, app.sprites:frameAt(name, anim, now()), h.x, h.y, false,
                0.9 * Clarity.thrallFade(h), h.heading or 0)
        end
    end
    app.sprites.tint = nil
    if app.sprites:has("risen_glow", "medium") then
        local ft = app.settings.reducedMotion and 0 or now()
        for _, h in ipairs(S.thralls) do
            local size = fx.risenSize(fx.formArt({ type = h.type, form = h.form }))
            app.sprites:draw("risen_glow", size, app.sprites:frameAt("risen_glow", size, ft), h.x, h.y, false,
                0.9 * Clarity.thrallFade(h), 0)
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- A companion's sprite (ally_<kind>, art job 43) at its pivot, k its scale,
-- i its place in its kind's list (its own beat, Clarity.allyPhase, as its
-- glow and line have it); false while the sheet is missing (the shapes
-- stand in).
local function allySprite(name, anim, x, y, alpha, k, i)
    local sp = app.sprites
    anim = anim or "idle"
    if not (sp and sp:has(name, anim)) then return false end
    sp:drawScaled(name, anim, sp:frameAt(name, anim, now() + Clarity.allyPhase(i)), x, y, 0, k or 1, alpha or 1)
    return true
end

-- The card expansion's things in the water (cardfx2.lua): on the ground, the
-- venom streamers' and ink lines' trails; over the fish, the lamprey globs
-- latched on. The companions are sprites (allySprite), the shapes kept as
-- the fallback.
function fx.drawExpansion(state, layer)
    local s = state.cardfx2
    if not s then return end
    if layer == "ground" then
        local trails = s.trails
        if trails and #trails > 0 then
            for i = 1, #trails do
                local tr = trails[i]
                local k = math.min(1, tr.t / 0.4)
                if tr.kind == "venom" then
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.55 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 3, math.floor(tr.y) - 3, 6, 6)
                elseif tr.kind == "cloud" then              -- Toxic Carcass: a venom cloud
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.16 * k)
                    love.graphics.circle("fill", tr.x, tr.y, tr.r or 50, 24)
                    love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4 * k)
                    love.graphics.circle("line", tr.x, tr.y, tr.r or 50, 24)
                elseif tr.kind == "coral" then
                    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.75 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 5, math.floor(tr.y) - 5, 10, 10)
                    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 2, math.floor(tr.y) - 4, 3, 3)
                else
                    love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.7 * k)
                    love.graphics.rectangle("fill", math.floor(tr.x) - 4, math.floor(tr.y) - 4, 8, 8)
                end
            end
        end
        for i, f in ipairs(s.fruits or {}) do                -- Fruiting Body: a bulb swelling to burst
            local k = Clarity.fruitK(f)
            if allySprite("ally_fruit", nil, f.x, f.y, 1, k, i) then goto nextFruit end
            love.graphics.setColor(0.55, 0.25, 0.45, 1)
            love.graphics.rectangle("fill", f.x - 2, f.y, 4, 10)
            love.graphics.setColor(1, 0.55, 0.8, 1)
            love.graphics.circle("fill", f.x, f.y, 7 * k, 12)
            ::nextFruit::
        end
        for i, L in ipairs(s.lures or {}) do                 -- Lure Gut: a hunting lure
            love.graphics.setBlendMode("add")
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.45)
            love.graphics.draw(fx.glowTex(), L.x, L.y, 0, 1.2, 1.2, 16, 16)
            love.graphics.setBlendMode("alpha")
            if not allySprite("ally_lure", nil, L.x, L.y, 1, 1, i) then
                love.graphics.setColor(1, 0.95, 0.7, 1)
                love.graphics.circle("fill", L.x, L.y, 4, 8)
            end
        end
        for i, pod in ipairs(s.pods or {}) do                -- Seed Pod: an egg swelling to hatch
            local k = Clarity.podK(pod)
            if not allySprite("ally_seed_pod", nil, pod.x, pod.y, 1, k, i) then
                love.graphics.setColor(0.45, 0.3, 0.08, 1)
                love.graphics.circle("fill", pod.x, pod.y, 7 * k, 10)
                love.graphics.setColor(1, 0.86, 0.45, 1)
                love.graphics.circle("fill", pod.x - 1, pod.y - 1, 5 * k, 10)
            end
        end
        local t = now()
        for _, sp in ipairs(s.sparks or {}) do               -- Spark Trail: a flickering spark
            local f = app.settings.reducedMotion and 0.8 or (0.6 + 0.4 * math.sin(t * 20 + sp.x))
            love.graphics.setColor(0.55, 0.85, 1, f)
            love.graphics.polygon("fill", sp.x, sp.y - 6, sp.x + 4, sp.y, sp.x, sp.y + 6, sp.x - 4, sp.y)
        end
        return
    end
    -- The Gills' companions (cardfx2.lua X.gillsTick), round the creature.
    local g = s.gills
    local p = state.player
    if g and p then
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local t = now()
        if g.mist then
            love.graphics.setColor(fx.ACID[1], fx.ACID[2], fx.ACID[3], 0.07)
            love.graphics.circle("fill", px, py, g.mist, 32)
        end
        if g.halo then
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.25)
            love.graphics.setLineWidth(6)
            love.graphics.circle("line", px, py, g.halo, 40)
            love.graphics.setLineWidth(1)
        end
        if g.ring then                                -- (the Comb Ring: mint, yours; drawn again over the dark)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.35 + 0.2 * fx.light.beat)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", px, py, g.ring, 48)
            love.graphics.setLineWidth(1)
        end
        for i, u in ipairs(g.urchin or {}) do
            if allySprite("ally_urchin", nil, u.x, u.y, 1, 1, i) then goto nextUrchin end
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 1)
            for k = 0, 7 do
                local a = k / 8 * 2 * math.pi + t
                love.graphics.line(u.x, u.y, u.x + math.cos(a) * 10, u.y + math.sin(a) * 10)
            end
            love.graphics.setColor(0.2, 0.08, 0.3, 1)
            love.graphics.circle("fill", u.x, u.y, 6, 10)
            ::nextUrchin::
        end
        if g.puffer and allySprite("ally_puffer", ((g.puffer.puff or 0) > 0) and "puff" or nil, g.puffer.x, g.puffer.y) then
            -- (drawn)
        elseif g.puffer then
            local r = (g.puffer.puff or 0) > 0 and 14 or 9
            love.graphics.setColor(0.95, 0.85, 0.45, 1)
            love.graphics.circle("fill", g.puffer.x, g.puffer.y, r, 14)
            love.graphics.setColor(0.3, 0.2, 0.05, 1)
            love.graphics.circle("fill", g.puffer.x + r * 0.4, g.puffer.y - 2, 2, 6)
        end
        if g.cucumber and not allySprite("ally_cucumber", nil, g.cucumber.x, g.cucumber.y) then
            love.graphics.setColor(fx.ACID[1] * 0.6, fx.ACID[2] * 0.6, fx.ACID[3] * 0.4, 1)
            love.graphics.ellipse("fill", g.cucumber.x, g.cucumber.y, 12, 6)
        end
        if g.firefly then
            love.graphics.setBlendMode("add")
            love.graphics.setColor(0.45, 0.75, 1, 0.5)
            love.graphics.draw(fx.glowTex(), g.firefly.x, g.firefly.y, 0, 1, 1, 16, 16)
            love.graphics.setBlendMode("alpha")
            if not allySprite("ally_firefly", nil, g.firefly.x, g.firefly.y) then
                love.graphics.setColor(0.8, 0.95, 1, 1)
                love.graphics.circle("fill", g.firefly.x, g.firefly.y, 3, 8)
            end
        end
        for i, pl in ipairs(g.polyps and g.polyps.list or {}) do
            if pl.x and not allySprite("ally_polyp", nil, pl.x, pl.y, 1, 1, i) then
                love.graphics.setColor(1, 0.55, 0.8, 1)
                love.graphics.circle("fill", pl.x, pl.y, 6, 10)
                love.graphics.setColor(1, 0.85, 0.95, 1)
                love.graphics.circle("fill", pl.x, pl.y - 2, 2, 6)
            end
        end
        for i, e in ipairs(g.eggs or {}) do
            local a = (e.regrow or 0) > 0 and 0.25 or 1
            if e.x and not allySprite("ally_egg", nil, e.x, e.y, a, 1, i) then
                love.graphics.setColor(0.45, 0.3, 0.08, a)
                love.graphics.circle("fill", e.x, e.y, 6, 10)
                love.graphics.setColor(1, 0.86, 0.45, a)
                love.graphics.circle("fill", e.x - 1, e.y - 1, 4, 10)
            end
        end
        if g.hare and not allySprite("ally_hare", ((g.hare.squirt or 0) > 0) and "squirt" or nil, g.hare.x, g.hare.y) then
            love.graphics.setColor(0.55, 0.35, 0.7, 1)
            love.graphics.ellipse("fill", g.hare.x, g.hare.y, 11 + 3 * (g.hare.squirt or 0), 7)
        end
        for i, l in ipairs(g.lampreys or {}) do
            if l.x and not allySprite("ally_lamprey", nil, l.x, l.y, 1, 1, i) then
                love.graphics.setColor(0.35, 0.12, 0.15, 1)
                love.graphics.setLineWidth(3)
                love.graphics.line(l.x - 6, l.y + 4, l.x + 6, l.y - 4)
                love.graphics.setLineWidth(1)
            end
        end
        if g.cookie and not allySprite("ally_cookiecutter", nil, g.cookie.x, g.cookie.y) then
            love.graphics.setColor(0.6, 0.65, 0.7, 1)
            love.graphics.ellipse("fill", g.cookie.x, g.cookie.y, 9, 4)
        end
        for i, pe in ipairs(g.pearls or {}) do
            if not allySprite("ally_pearl", nil, pe.x, pe.y, 1, 1, i) then
                love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
                love.graphics.circle("fill", pe.x, pe.y, 6, 12)
                love.graphics.setColor(0.75, 0.7, 0.85, 1)
                love.graphics.circle("line", pe.x, pe.y, 6, 12)
            end
        end
        if g.turtle and not allySprite("ally_turtle", nil, g.turtle.x, g.turtle.y) then
            love.graphics.setColor(0.25, 0.55, 0.35, 1)
            love.graphics.circle("fill", g.turtle.x, g.turtle.y, 10, 12)
            love.graphics.setColor(0.6, 0.85, 0.5, 1)
            love.graphics.circle("line", g.turtle.x, g.turtle.y, 6, 6)
        end
    end
    if g and p and s.beam and s.beam.angle then          -- Lighthouse: the sweeping beam
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local a = s.beam.angle
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.55, 0.85, 1, 0.35)
        love.graphics.setLineWidth(10)
        love.graphics.line(px, py, px + math.cos(a) * 420, py + math.sin(a) * 420)
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.setLineWidth(2)
        love.graphics.line(px, py, px + math.cos(a) * 420, py + math.sin(a) * 420)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
    end
    if p and (s.clamShut or 0) > 0 then                 -- Clam Heart: the shut shell
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.5)
        love.graphics.setLineWidth(4)
        love.graphics.circle("line", px, py, 34, 24)
        love.graphics.setLineWidth(1)
    end
    local latches = s.latches
    if latches and #latches > 0 then
        love.graphics.setLineWidth(3)
        for i = 1, #latches do
            local L = latches[i]
            if not L.a.dead then
                love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.85)
                love.graphics.arc("line", "open", L.a.cx, L.a.cy, math.max(L.a.w, L.a.h) * 0.45, -2.4, -0.7, 8)
            end
        end
        love.graphics.setLineWidth(1)
    end
end

function fx.drawArsenal(state, layer)
    local S = state.arsenal
    if not (S and state.player) then return end
    local t = now()
    local spin = app.settings.reducedMotion and 0 or t
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    if layer == "ground" then
        for _, an in ipairs(S.anemones) do
            local fade = math.min(1, an.life / 0.6)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.06 * fade)
            love.graphics.circle("fill", an.x, an.y, 90, 32)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.16 * fade)
            love.graphics.circle("line", an.x, an.y, 90, 32)
            drawFamiliar("anemone_sprout", an.x, an.y, 0)
        end
        for _, m in ipairs(S.mines) do
            -- Roe Drop's sac in its art (art job 7); an ink mine (or no art), drawn.
            if not (m.roe and drawBit("roe", m.x, m.y)) then
                local pulse = 0.5 + 0.5 * math.sin(spin * 6)
                love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.9)
                love.graphics.circle("fill", m.x, m.y, 9, 14)
                love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.5 + 0.4 * pulse)
                for k = 0, 5 do
                    local ang = k * math.pi / 3 + spin
                    love.graphics.line(m.x + math.cos(ang) * 8, m.y + math.sin(ang) * 8,
                        m.x + math.cos(ang) * 14, m.y + math.sin(ang) * 14)
                end
                love.graphics.circle("line", m.x, m.y, 9, 14)
            end
        end
        love.graphics.setLineWidth(2)
        for _, q in ipairs(S.quills) do
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], math.min(1, q.life / 0.4))
            love.graphics.line(q.x, q.y + 6, q.x, q.y - 8)
        end
        for _, d in ipairs(S.decoys) do
            local u = 1 - d.t / (d.t0 or 0.8)        -- (a glowing decoy's own delay: cardfx.lua)
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.5 + 0.3 * u)
            love.graphics.circle("fill", d.x, d.y, 14 + 6 * u, 16)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.3 * u)
            love.graphics.circle("line", d.x, d.y, d.r * u, 24)
        end
        local W = state.world
        for _, v in ipairs(S.vents) do
            local a = math.min(1, v.life / 0.3)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.22 * a)
            love.graphics.rectangle("fill", v.x - 22, W.top, 44, W.zoneBottom - W.top)
            love.graphics.setColor(1, 0.85, 0.5, 0.3 * a)
            love.graphics.rectangle("fill", v.x - 7, W.top, 14, W.zoneBottom - W.top)
            love.graphics.setBlendMode("alpha")
        end
        for _, m in ipairs(S.maelstroms) do
            local a = math.min(1, m.life / 0.5, (m.max - m.life) / 0.3)
            for k = 0, 2 do
                love.graphics.setColor(fx.INK[1] + 0.2, fx.INK[2] + 0.3, fx.INK[3] + 0.4, 0.35 * a)
                local pts = {}
                for s = 0, 24 do
                    local u = s / 24
                    local ang = -spin * 4 + k * 2 * math.pi / 3 + u * 5
                    pts[#pts + 1] = m.x + math.cos(ang) * 110 * u
                    pts[#pts + 1] = m.y + math.sin(ang) * 110 * u
                end
                love.graphics.line(pts)
            end
        end
        love.graphics.setLineWidth(1)
        return
    end
    -- Stinging Cells: a faint, twitching halo of nettles.
    local n = Cards.tier(state.items, "stinging_cells")
    if n > 0 then
        local r = require("arsenal").T.stinging_cells.r[n]
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.08)
        love.graphics.circle("fill", px, py, r, 28)
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4)
        for k = 0, 11 do
            local ang = k * math.pi / 6 + spin * 0.7
            love.graphics.points(px + math.cos(ang) * r, py + math.sin(ang) * r)
        end
    end
    -- Leech Tendrils.
    love.graphics.setLineWidth(3)
    for _, l in ipairs(S.links) do
        love.graphics.setColor(GORE.blood[1], GORE.blood[2], GORE.blood[3], math.min(1, l.t / 0.1))
        local mx, my = (px + l.x) / 2 + math.sin(t * 20) * 10, (py + l.y) / 2
        love.graphics.line(love.math.newBezierCurve(px, py, mx, my, l.x, l.y):render(3))
    end
    love.graphics.setLineWidth(1)
    -- Orbiters: Bone Shards (ivory splinters), the Jellyfish Halo.
    for _, o in ipairs(S.orbit) do
        if o.kind == "shard" then
            love.graphics.push()
            love.graphics.translate(o.x, o.y)
            love.graphics.rotate(o.ang + math.pi / 2)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.polygon("fill", 0, -8, 3, 0, 0, 8, -3, 0)
            love.graphics.pop()
        elseif o.kind == "bubble" then
            -- Acid Bubbles (cardfx.lua) in their art (art job 7); without it, drawn shapes.
            if not drawBit("bubble", o.x, o.y) then
                love.graphics.setColor(0.55, 0.95, 0.35, 0.35)
                love.graphics.circle("fill", o.x, o.y, 7, 14)
                love.graphics.setColor(0.75, 1, 0.5, 0.9)
                love.graphics.circle("line", o.x, o.y, 7, 14)
                love.graphics.points(o.x - 2, o.y - 3)
            end
        else
            drawFamiliar("halo_jelly", o.x, o.y, 0, true)
        end
    end
    -- The Gills' other stand-ins (cardfx.lua) until their art is drawn: the
    -- Ink Veil's ring, the Shadow Twin (your creature in ink).
    local cf = state.cardfx
    if cf and cf.veil then
        if app.sprites and app.sprites:has("cardfx_bits", "veil_n") then
            -- The veil's ring of ink laid from its pieces (art job 7), as the
            -- Anglerfish's glow lays aura_rim's: translucent, the crest on the radius.
            local n = Effects.ringPieces(0, "veil", cf.veil / Sprites.SCALE, 8, 0, 3)
            Effects.drawPieces("cardfx_bits", n, px, py, app.settings.reducedMotion and 0 or now(), 0.45,
                0.6 * fx.light.glow, 0.25 * fx.light.halo)
        else
            love.graphics.setLineWidth(3)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.12)
            love.graphics.circle("line", px, py, cf.veil, 48)
            love.graphics.setLineWidth(1)
        end
    end
    if cf and cf.twin and not cf.twin.gone and app.sprites then
        -- Its ink curling round it (art job 7), under the tinted copy.
        drawMark("twin_wisps", cf.twin.x, cf.twin.y, nil, 0.8, 0.6 * fx.light.glow)
        local art = app.playerArt(state)
        if art and app.sprites.entities[art] and app.sprites:has(art, "idle") then
            app.sprites.tint = fx.INK
            app.sprites:draw(art, "idle", app.sprites:frameAt(art, "idle", t), cf.twin.x, cf.twin.y, false, 0.7, 0)
            app.sprites.tint = nil
        end
    end
    -- The Hide's (cardfx.lua): Cuttle Ghost's double (your creature in ink,
    -- as the twin), Husk Pod's husks (your creature, pale and still).
    if cf and (cf.ghost or (cf.husks and #cf.husks > 0)) and app.sprites then
        local art = app.playerArt(state)
        if art and app.sprites.entities[art] and app.sprites:has(art, "idle") then
            if cf.ghost then
                app.sprites.tint = fx.INK
                app.sprites:draw(art, "idle", app.sprites:frameAt(art, "idle", t), cf.ghost.x, cf.ghost.y, false,
                    0.7 * math.min(1, cf.ghost.t / 0.4), 0)
            end
            app.sprites.tint = IVORY
            for _, h in ipairs(cf.husks or {}) do app.sprites:draw(art, "idle", 1, h.x, h.y, false, 0.45, 0) end
            app.sprites.tint = nil
            -- Each husk cracks open as its wait runs out (art job 7: a hairline,
            -- a split with acid light, wide open): frame 1-3 by thirds of the wait.
            for _, h in ipairs(cf.husks or {}) do
                local p = 1 - h.t / (h.wait or CardFx.H.husk.delay)
                drawMark("husk_crack", h.x, h.y, math.max(1, math.min(3, math.floor(p * 3) + 1)), 0.9,
                    0.8 * fx.light.glow)
            end
        end
    end
    for _, h in ipairs(S.hatch) do drawFamiliar("hatchling", h.x, h.y, h.heading or 0, true) end
    for _, l in ipairs(S.lice) do drawFamiliar("louse", l.x, l.y, l.heading or 0, true) end
    -- Vampire Squid: the ink cloak.
    if S.cloak then
        love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.35 * math.min(1, S.cloak / 0.4))
        love.graphics.circle("fill", px, py, 40, 24)
    end
    -- Hidden in your ink (ink.lua): a ring in Ink's colour round you, fading
    -- as the fish find you again. (A stand-in until its art.)
    local hide = state.inkHide
    if hide then
        local k = hide.inside and 1 or math.max(0, 1 - (hide.out or 0) / require("ink").SEEN)
        local c = ui.TAG_COLOR.INK
        love.graphics.setColor(c[1], c[2], c[3], 0.6 * k)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", px, py, 30, 20)
        love.graphics.setLineWidth(1)
    end
    -- Leviathan's Call: a huge jaw rises through the column above you.
    local L = fx.leviathan
    if L then
        local k = (t - L.t0) / 0.5
        if k >= 1 then
            fx.leviathan = nil
        else
            local top = state.world.top
            local h = (L.y - top) * math.min(1, k * 2.5)
            local w = L.width
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.45 * (1 - k))
            love.graphics.rectangle("fill", L.x - w / 2, L.y - h, w, h)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9 * (1 - k))
            local close = math.min(1, k * 3)
            for yy = L.y - h, L.y - 20, 34 do
                local gap = (1 - close) * w * 0.4
                love.graphics.polygon("fill", L.x - w / 2, yy, L.x - gap, yy + 8, L.x - w / 2, yy + 16)
                love.graphics.polygon("fill", L.x + w / 2, yy, L.x + gap, yy + 8, L.x + w / 2, yy + 16)
            end
        end
    end
end

function fx.drawLures(state)
    local lures = state.lures
    if not (lures and #lures > 0 and state.player) then return end
    local p = state.player
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    -- The filament hangs from the esca, the tip of the stalk on the snout
    -- (about 11 art px ahead of the hitbox centre), wherever the head points.
    local heading = (fx.rig and fx.rig.heading) or fx.UP
    local ex, ey = cx + math.cos(heading) * 33, cy + math.sin(heading) * 33
    local t = now()
    -- Three or more lures make a ring (the Anglerfish's: the user, 2026-11-29,
    -- "an orbital circle around him"): a glowing circle through them, and
    -- one filament from the esca to the nearest. Fewer hang on filaments.
    local ring = #lures >= 3
    local nearest = 1
    if ring then
        local orbit = (state.stats and state.stats.lureOrbit) or math.sqrt((lures[1].x - cx) ^ 2 + (lures[1].y - cy) ^ 2)
        local best = math.huge
        for i, L in ipairs(lures) do
            local d = (L.x - ex) ^ 2 + (L.y - ey) ^ 2
            if d < best then best, nearest = d, i end
        end
        love.graphics.setBlendMode("add")
        love.graphics.setLineWidth(8)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.08 + 0.06 * fx.light.beat)
        love.graphics.circle("line", cx, cy, orbit, 48)
        love.graphics.setLineWidth(2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.28 + 0.12 * fx.light.beat)
        love.graphics.circle("line", cx, cy, orbit, 48)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setLineWidth(2)
    for i, L in ipairs(lures) do
        if not ring or i == nearest or L.cast then
            -- A cast lure's filament glows brighter while it is out.
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], L.cast and 0.55 or 0.22)
            love.graphics.line(ex, ey, L.x, L.y)
        end
        local flick = app.settings.reducedMotion and 1
            or (0.75 + 0.15 * math.sin(t * 11 + i) + 0.1 * math.sin(t * 23.7 + i * 2))
        love.graphics.setBlendMode("add")
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.16 * flick)
        local g = L.size or 1                            -- Kingly Esca's great orb
        if L.storm and not app.settings.reducedMotion and (math.floor(t * 9 + i) % 3 == 0) then
            love.graphics.setColor(0.6, 0.95, 1.0, 0.5 * flick)  -- the Storm Lure crackles
            love.graphics.circle("line", L.x, L.y, 14 * g, 12)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.16 * flick)
        end
        love.graphics.circle("fill", L.x, L.y, 18 * g, 20)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.45 * flick)
        love.graphics.circle("fill", L.x, L.y, 9 * g, 16)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.95 * flick)
        love.graphics.circle("fill", L.x, L.y, 4 * g, 12)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setLineWidth(1)
end

return {}
