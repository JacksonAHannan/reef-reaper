-- Reef Reaper -- the fish as drawn: their flight states, statuses and
-- dissolving deaths, the meat chunks, poses and forms, glows, elites'
-- tells, the light, tentacles, shadows, latchers, the swarm (drawAliens),
-- the attack tells, the hazards on the floor (carcass, net, seeps, vents,
-- chains, coils, shells), lobs and telegraphs. Split from main.lua
-- (2026-12-05); its functions fill app.fx.

local app = require("app")
local Game = require("game")
local Sprites = require("sprites")
local Swarm = require("swarm")
local Effects = require("effects")
local Clarity = require("clarity")
local Sound = require("sound")
local Champions = require("champions")
local Attackers = require("attackers")
local Util = require("util")
local FOOT_H, VOID, IVORY, MINT, CORAL, AMBER = app.FOOT_H, app.VOID, app.IVORY, app.MINT, app.CORAL, app.AMBER
local PANEL, RULE, VIOLET, now, fx, ui = app.PANEL, app.RULE, app.VIOLET, app.now, app.fx, app.ui
local hex = Util.hex

-- Entities -----------------------------------------------------------------
local FLIGHT_STATES = { entering = true, diving = true, returning = true, crawling = true, feeding = true,
    frenzied = true, hooking = true, rushing = true, scatter = true, sweeping = true, rising = true,
    pilfering = true, fleeing = true, conga = true, mending = true, coilswim = true, coiling = true, coildazed = true,
    lungetell = true, lunging = true, flung = true }

fx.SHADOW = { 0, 0, 0 }

-- Statuses on screen: a tint per status (it wins over the form tint),
-- paralysed fish hang still, frenzied ones jitter, venomed ones drip.
fx.STATUS = {
    para   = { 0.78, 0.9, 1.0 },      -- frost white
    frenzy = { 1.0, 0.52, 0.56 },     -- ember
    venom  = { 0.72, 1.0, 0.5 },      -- acid
}
-- A statused jelly's lights burn the status colour (light follows events),
-- and a translucent wash of it lies over the body. The recolour shader keeps
-- each pixel's brightness and swaps its colour.
fx.STATUS_SHINE = { para = { 0.85, 0.95, 1.0 }, frenzy = hex("#FF2E3F"), venom = hex("#9BFF3C") }
function fx.statusShine(a)
    if a.para then return fx.STATUS_SHINE.para, 0.5 end
    if a.frenzy then return fx.STATUS_SHINE.frenzy, 0.3 + 0.2 * ui.wave(14) end
    if a.venom then return fx.STATUS_SHINE.venom, 0.35 end
    return nil
end

fx.RECOLOR_SHADER = [[
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 p = Texel(tex, tc);
    float l = max(p.r, max(p.g, p.b));
    return vec4(color.rgb * (0.35 + 0.65 * l), p.a * color.a);
}
]]
-- Dissolving deaths (the visual polish plan C9; the owner's pick): a dead
-- fish keeps its last pose for DISSOLVE_TIME and burns away art pixel by
-- art pixel (noise on the sheet's own texels, so it stays pixel art), a
-- glowing edge in the water's light running ahead of the hole.
fx.DISSOLVE_TIME, fx.DISSOLVE_MAX = 0.42, 40
fx.DISSOLVE_SHADER = [[
extern number k;
extern vec2 texel;
extern vec3 edge;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc) * color;
    if (c.a <= 0.0) return c;
    vec2 p = floor(tc / texel);
    float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    if (n < k) return vec4(0.0);
    if (n < k + 0.16) return vec4(edge, c.a);
    return c;
}
]]
fx.dying = {}
-- A fish died: its pose now, to dissolve (the kill event's enemy).
function fx.dissolveFrom(a)
    if not (app.sprites and a) or a.type == "mothership" or #fx.dying >= fx.DISSOLVE_MAX then return end
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, now())
    if not name or warp or not app.sprites.entities[name] then return end
    local c = fx.lightTint(cx)
    fx.dying[#fx.dying + 1] = { name = name, anim = anim, frame = frame, x = cx, y = cy, flip = flip, rot = rot,
        t0 = now(), edge = { 0.45 + 0.25 * c[1], 0.8 + 0.2 * c[2], 0.9 + 0.1 * c[3] } }   -- (bioluminescent, the light's tint on it)
end
-- The dissolve batched (the performance pass, 2026-12-04: a shader switch
-- and three sends a dying fish made a mass kill's frame 25-35 ms): the
-- progress rides on each draw's alpha and the edge's light on its colour,
-- so the shader's one uniform is the sheet's texel, and a sheet's dying
-- fish draw in one batch.
fx.DISSOLVE_BATCH_SHADER = [[
extern vec2 texel;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 c = Texel(tex, tc);
    if (c.a <= 0.0) return c;
    vec2 p = floor(tc / texel);
    float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    if (n < color.a) return vec4(0.0);
    if (n < color.a + 0.16) return vec4(color.rgb, c.a);
    return c;
}
]]
-- A sheet's texel size, kept (no table a draw).
fx.texels = setmetatable({}, { __mode = "k" })
function fx.texelOf(img)
    local v = fx.texels[img]
    if not v then v = { 1 / img:getWidth(), 1 / img:getHeight() }; fx.texels[img] = v end
    return v
end

-- Group list's items by key(item), those keep(item) allows, into the reused
-- G: G.names in first-seen order, G.groups[name] = { n = count, items... }.
-- (Reused tables: no garbage a frame once warm.)
function fx.groupInto(G, list, key, keep)
    local names, groups = G.names, G.groups
    for i = 1, #names do
        local g = groups[names[i]]
        for k = 1, g.n do g[k] = nil end
        g.n = 0
    end
    for i = #names, 1, -1 do names[i] = nil end
    for i = 1, #list do
        local it = list[i]
        if not keep or keep(it) then
            local name = key(it)
            if name then
                local g = groups[name]
                if not g then g = { n = 0 }; groups[name] = g end
                if g.n == 0 then names[#names + 1] = name end
                g.n = g.n + 1
                g[g.n] = it
            end
        end
    end
    return G
end
fx.dyingGroups = { names = {}, groups = {} }
function fx.dyingKey(d) return d.name end

function fx.drawDying()
    local list = fx.dying
    if #list == 0 then return end
    local t = now()
    for i = #list, 1, -1 do
        if (t - list[i].t0) / fx.DISSOLVE_TIME >= 1 then table.remove(list, i) end
    end
    if #list == 0 then return end
    local sh = ui.shader("dissolveBatch", fx.DISSOLVE_BATCH_SHADER)
    if not sh then return end
    local G = fx.groupInto(fx.dyingGroups, list, fx.dyingKey)
    love.graphics.setShader(sh)
    local saved = app.sprites.tint
    for _, name in ipairs(G.names) do
        sh:send("texel", fx.texelOf(app.sprites.entities[name].image))
        local g = G.groups[name]
        for k = 1, g.n do
            local d = g[k]
            app.sprites.tint = d.edge                      -- (the edge's light, and the progress as alpha)
            app.sprites:draw(d.name, d.anim, d.frame, d.x, d.y, d.flip, (t - d.t0) / fx.DISSOLVE_TIME, d.rot)
        end
    end
    app.sprites.tint = saved
    love.graphics.setShader()
end

-- A fish warping in dissolves in from the dark (the polish plan C9): its
-- body, the dissolve run backwards over the warp (1 at the start, 0 when
-- it has arrived), under the warp's own ring.
function fx.drawSpawnIn(a, t)
    if not (app.sprites and a.state == "warping") then return end
    local name = fx.formArt(a)
    if not (app.sprites.entities[name] and app.sprites:has(name, "idle")) then return end
    local sh = ui.shader("dissolve", fx.DISSOLVE_SHADER)
    if not sh then return end
    local img = app.sprites.entities[name].image
    sh:send("k", math.max(0, math.min(1, (a.warp or 0) / Game.WARP_TIME)))
    sh:send("texel", { 1 / img:getWidth(), 1 / img:getHeight() })
    sh:send("edge", { 0.45, 0.9, 1 })
    love.graphics.setShader(sh)
    app.sprites:draw(name, "idle", app.sprites:frameAt(name, "idle", t), a.cx, a.cy, false, 1, 0)
    love.graphics.setShader()
end

function fx.recolor()
    if fx.recolorShader == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.RECOLOR_SHADER)
        fx.recolorShader = ok and sh or false
    end
    return fx.recolorShader or nil
end
fx.ACID = hex("#9BFF3C")
fx.EMBER = hex("#FF2E3F")
-- A Cleaner Wrasse's mending (W56: it was mint, the allies' colour): rose,
-- or pale lilac in the colour-blind palette (rose reads as mint under
-- deuteranopia).
fx.MEND = hex("#FF9EC4")
fx.MEND_CVD = hex("#E6B8FF")
function fx.mendColour() return (app.settings and app.settings.colourblind) and fx.MEND_CVD or fx.MEND end

function fx.statusTint(a)
    if a.para then return fx.STATUS.para end
    if a.frenzy then return fx.STATUS.frenzy end
    if a.venom then return fx.STATUS.venom end
    return nil
end

-- Boss break-up (playtest 2026-11-29: "the boss would literally break apart
-- into different chunks"). A breaking part's art is cut into chunks of about
-- 7 art px, each a piece of its frame and of its glow, flung outward from
-- the boss's centre to tumble and sink. They hang through the freeze frame.
fx.chunks, fx.chunkMasks = {}, {}
fx.BOSS_PANEL_DELAY = 1.2         -- s the wave-clear panel waits after a boss falls

-- The share (0..1) of an art rect on a sheet that is opaque.
function fx.opaqueShare(e, x, y, w, h)
    local d = fx.chunkMasks[e.file]
    if d == nil then
        local ok, img = pcall(love.image.newImageData, e.file)
        d = ok and img or false
        fx.chunkMasks[e.file] = d
    end
    if not d then return 1 end
    local n = 0
    for j = y, y + h - 1 do
        for i = x, x + w - 1 do
            local _, _, _, a = d:getPixel(i, j)
            if a > 0.1 then n = n + 1 end
        end
    end
    return n / math.max(1, w * h)
end

function fx.breakPart(b, part, power)
    local name = b and b.def.art
    if not (app.sprites and part and app.sprites.entities[name]) then return end
    local e = app.sprites.entities[name]
    local anim = part.art .. "_damaged"
    if not app.sprites:has(name, anim) then anim = part.art .. "_idle" end
    if not app.sprites:has(name, anim) then return end
    local a = e.anims[anim]
    local qx, qy = a.quads[1]:getViewport()
    local glow = a.glow and e.anims[a.glow]
    local gx, gy = 0, 0
    if glow then gx, gy = glow.quads[1]:getViewport() end
    local iw, ih = e.image:getDimensions()
    local bx = part.flip and (e.w - part.bx - part.bw) or part.bx    -- a mirror part's art is its twin's
    local S = Sprites.SCALE * (b.k or 1)
    local cols = math.max(1, math.floor(part.bw / 7 + 0.5))
    local rows = math.max(1, math.floor(part.bh / 7 + 0.5))
    for i = 0, cols - 1 do
        for j = 0, rows - 1 do
            local sx = math.floor(bx + i * part.bw / cols)
            local sy = math.floor(part.by + j * part.bh / rows)
            local sw = math.floor(bx + (i + 1) * part.bw / cols) - sx
            local sh = math.floor(part.by + (j + 1) * part.bh / rows) - sy
            if sw > 0 and sh > 0 and fx.opaqueShare(e, qx + sx, qy + sy, sw, sh) > 0.15 then
                local mid = sx + sw / 2
                local x = part.flip and (b.cx + (e.ax - mid) * S) or (b.cx + (mid - e.ax) * S)
                local y = b.cy + (sy + sh / 2 - e.ay) * S
                local ang = math.atan2(y - b.cy, x - b.cx) + (love.math.random() - 0.5) * 0.9
                local v = (130 + love.math.random() * 230) * power
                fx.chunks[#fx.chunks + 1] = {
                    image = e.image, quad = love.graphics.newQuad(qx + sx, qy + sy, sw, sh, iw, ih),
                    glow = glow and love.graphics.newQuad(gx + sx, gy + sy, sw, sh, iw, ih),
                    x = x, y = y, vx = math.cos(ang) * v, vy = math.sin(ang) * v - 60 * power,
                    rot = 0, spin = (love.math.random() * 2 - 1) * 7, S = S, flip = part.flip,
                    ox = sw / 2, oy = sh / 2, t = 0, life = 1.5 + love.math.random() * 0.9,
                    hue = love.math.random(),
                }
            end
        end
    end
end

function fx.updateChunks(dt)
    if fx.hitstop > 0 then return end
    local list = fx.chunks
    for i = #list, 1, -1 do
        local c = list[i]
        c.t = c.t + dt
        if c.t >= c.life or (c.corpse and fx.eatChunk(c)) then
            table.remove(list, i)
        elseif c.corpse then
            -- A piece of the dead creature drifts, slowing, sinking a little.
            local drag = math.min(1, dt * 2.4)
            c.vx = c.vx * (1 - drag)
            c.vy = c.vy * (1 - drag) + 40 * dt
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            c.rot = c.rot + c.spin * dt
            c.spin = c.spin * (1 - math.min(1, dt * 1.5))
        else
            local drag = math.min(1, dt * 1.3)
            c.vx = c.vx * (1 - drag)
            c.vy = c.vy * (1 - drag) + 170 * dt                -- sinking through the water
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            c.rot = c.rot + c.spin * dt
            if not app.settings.reducedMotion and love.math.random() < dt * 14 then
                Effects.spawn(c.x, c.y, 1, { fx.hostileRainbow(c.hue + c.t * 0.5) }, 40, 2, 30)   -- shed glowing motes
            end
        end
    end
end

-- The dead creature breaks apart (the user's idea, 2026-11-29): its body,
-- with its glow, cut into chunks of about 4 art px that burst gently apart
-- and hang in the water for the swarm (Game.stepFeeding) to eat.
function fx.shatterCreature(state, x, y)
    if not (app.sprites and state) then return end
    local name = app.playerArt(state)
    local e = app.sprites.entities[name]
    local a = e and e.anims.idle
    if not a then return end
    local qx, qy = a.quads[1]:getViewport()
    local glow = a.glow and e.anims[a.glow]
    local gx, gy = 0, 0
    if glow then gx, gy = glow.quads[1]:getViewport() end
    local iw, ih = e.image:getDimensions()
    local S, cell = Sprites.SCALE * Clarity.growK(fx.viewScale), 4     -- (as big as it had grown)
    for sx = 0, e.w - 1, cell do
        for sy = 0, e.h - 1, cell do
            local sw, sh = math.min(cell, e.w - sx), math.min(cell, e.h - sy)
            if fx.opaqueShare(e, qx + sx, qy + sy, sw, sh) > 0.2 then
                local cx = x + (sx + sw / 2 - e.ax) * S
                local cy = y + (sy + sh / 2 - e.ay) * S
                local ang = math.atan2(cy - y, cx - x) + (love.math.random() - 0.5) * 1.2
                local v = 40 + love.math.random() * 110
                fx.chunks[#fx.chunks + 1] = {
                    image = e.image, quad = love.graphics.newQuad(qx + sx, qy + sy, sw, sh, iw, ih),
                    glow = glow and love.graphics.newQuad(gx + sx, gy + sy, sw, sh, iw, ih),
                    x = cx, y = cy, vx = math.cos(ang) * v, vy = math.sin(ang) * v,
                    rot = 0, spin = (love.math.random() * 2 - 1) * 4, S = S, flip = false,
                    ox = sw / 2, oy = sh / 2, t = 0, life = 3.4 + love.math.random() * 0.8,
                    hue = love.math.random(), corpse = true,
                }
            end
        end
    end
end

-- A feeding fish within reach of a corpse chunk eats it: a puff of blood and
-- a crunch (the crunches thinned so a frenzy does not roar). True if eaten.
function fx.eatChunk(c)
    if not app.game then return false end
    for _, a in ipairs(app.game.aliens) do
        if a.state == "feeding" then
            local dx, dy = a.cx - c.x, a.cy - c.y
            if dx * dx + dy * dy < 24 * 24 then
                Effects.gore(c.x, c.y, 0.45)
                if now() - (fx.lastChomp or -1) > 0.06 then
                    Sound.play("kill", 0.85 + love.math.random() * 0.4)
                    fx.lastChomp = now()
                end
                return true
            end
        end
    end
    return false
end

-- Each chunk, then (added) its glow and, as it breaks off, a white-hot flash.
function fx.drawChunks()
    local list = fx.chunks
    if #list == 0 then return end
    for _, c in ipairs(list) do
        love.graphics.setColor(1, 1, 1, math.min(1, (c.life - c.t) / 0.5))
        love.graphics.draw(c.image, c.quad, c.x, c.y, c.rot, c.flip and -c.S or c.S, c.S, c.ox, c.oy)
    end
    love.graphics.setBlendMode(ui.splitBlend())
    for _, c in ipairs(list) do
        local fade = math.min(1, (c.life - c.t) / 0.5)
        local sx = c.flip and -c.S or c.S
        if c.glow then
            love.graphics.setColor(1, 1, 1, 0.95 * fade)
            love.graphics.draw(c.image, c.glow, c.x, c.y, c.rot, sx, c.S, c.ox, c.oy)
        end
        if c.t < 0.18 then
            love.graphics.setColor(1, 1, 1, 0.9 * (1 - c.t / 0.18))
            love.graphics.draw(c.image, c.quad, c.x, c.y, c.rot, sx, c.S, c.ox, c.oy)
        end
    end
    love.graphics.setBlendMode("alpha")
end

local PLATED_ANIM = { "idle_broken", "idle_cracked", "idle_intact" }   -- by thirds of its HP

-- One enemy, by type and state. Flyers in the air turn to their heading.
-- Glow colours for code-drawn parts (tentacles), by palette ramp name: dark,
-- mid, bright (art/palette.lua and art/STYLE.md, "Bioluminescent enemies").
fx.RAMPS = {
    glow    = { hex("#0F5A99"), hex("#1FA0E6"), hex("#4FD8FF") },
    magenta = { hex("#7A1A7E"), hex("#D63BD0"), hex("#FF5FE0") },
    acid    = { hex("#2E6A1E"), hex("#5FC22A"), hex("#9BFF3C") },
    ember   = { hex("#7A0F22"), hex("#FF2E3F"), hex("#FFC4CC") },
}
fx.RAMPS.prism = fx.RAMPS.glow

-- A jellyfish's pulse: 0 at rest, rising fast through the bell's contraction
-- (the first third of the cycle) and sinking slowly as it relaxes.
function fx.pulseLift(phase)
    if phase < 0.33 then return math.sin(phase / 0.33 * math.pi / 2) end
    return 1 - (phase - 0.33) / 0.67
end

-- How an enemy is drawn this frame: entity, animation, frame, centre,
-- mirror, rotation, and whether it is a warp-in. Enemies whose art faces up
-- (meta.faces = "up", the bioluminescent redesign) turn to their heading in
-- flight and pulse instead of bobbing; older art keeps its heading frames.
function fx.enemyPose(a, t)
    -- Each pass (tentacles, shadow, body, flash, glow) asks; work it out once
    -- per drawn frame and keep it on the swimmer's state.
    local st = fx.swim[a]
    if st and st.poseFrame == fx.frameNo then
        return st.pN, st.pA, st.pF, st.pX, st.pY, st.pFl, st.pR, st.pW
    end
    local n, an, f, x, y, fl, r, w = fx.poseOf(a, t)
    if n and not app.sprites.entities[n] then
        n = "drone"
        an, f = "idle", app.sprites:frameAt("drone", "idle", t)
    elseif n and not app.sprites:has(n, an) then
        an, f = "idle", app.sprites:frameAt(n, "idle", t)
    end
    if st then
        st.poseFrame = fx.frameNo
        st.pN, st.pA, st.pF, st.pX, st.pY, st.pFl, st.pR, st.pW = n, an, f, x, y, fl, r, w
    end
    return n, an, f, x, y, fl, r, w
end

-- An enemy's art for its form (fx.formSheet, below). fx.formArt returns the
-- entity name and whether the base art is standing in for a form (then it is
-- tinted).
fx.formNames = {}
-- A new fish's art not yet drawn: an older fish's, tinted (game.lua
-- Game.ART_STANDIN). The third return is the stand-in, when one is used.
fx.STANDIN_TINT = { shieldback = { 0.75, 0.95, 1.0 },       -- (the Bonehelm's helm, paled to nacre)
    wrasse = { 0.55, 1.0, 0.7 },                             -- (a Lanternfish, mint: the mender)
    coiler = { 1.0, 0.72, 0.55 },                            -- (a Hookfang, warm: the constrictor)
    chainjelly = { 0.75, 0.8, 1.0 },                         -- (a Pulse Jelly, cold: the current)
    latcher = { 0.85, 1.0, 0.75 },                           -- (a Pilferer, pale green: the remora)
    eray = { 1.0, 0.95, 0.55 } }                             -- (a Bombardier, electric yellow: the ray)
-- A kind's art for a form: <kind>_elder for form 3, <kind>_adult for form 2,
-- falling back (elder, then adult, then the base). Also a fish's body parts
-- (coiler_body: fx.drawCoil).
function fx.formSheet(kind, form)
    local names = fx.formNames[kind]
    if not names then
        names = { kind, kind .. "_adult", kind .. "_elder" }
        fx.formNames[kind] = names
    end
    for f = math.min(form or 1, 3), 2, -1 do
        if app.sprites.entities[names[f]] then return names[f] end
    end
    return kind
end

-- The fish a sheet is of, by its name: a form's base (latcher_elder is a
-- latcher), any other name itself. Every pose, facing and body rule matches
-- a form by this, so a new form's art needs no code of its own.
fx.baseNames = {}
function fx.baseName(name)
    local base = fx.baseNames[name]
    if not base then
        base = name:match("^(.+)_adult$") or name:match("^(.+)_elder$") or name
        fx.baseNames[name] = base
    end
    return base
end

-- The sheet `name` plays `anim` from: its own when it has it, else its base
-- fish's; nil when neither does.
function fx.sheetFor(name, anim)
    if app.sprites:has(name, anim) then return name end
    local base = fx.baseName(name)
    if base ~= name and app.sprites:has(base, anim) then return base end
    return nil
end
-- (For a pose the code plays without asking: its own sheet when neither has it.)
function fx.sheet(name, anim) return fx.sheetFor(name, anim) or name end

function fx.formArt(a)
    if a.champArt and app.sprites.entities[a.champArt] then return a.champArt, false end   -- (a champion's own art)
    if a.ownArt and app.sprites.entities[a.ownArt] then return a.ownArt, false end         -- (a Convoy's carrier: job 28)
    local stand = Game.ART_STANDIN[a.type]
    if stand and not app.sprites.entities[a.type] then return stand, false, stand end
    local kind, form = a.type, a.form or 1
    local name = fx.formSheet(kind, form)
    return name, name == kind and form > 1
end

function fx.poseOf(a, t)
    local s = a.state
    if s == "queued" then return nil end
    if s == "warping" then
        local progress = Game.WARP_TIME - (a.warp or 0)
        return "warp_in", "warp", app.sprites:frameAt("warp_in", "warp", progress), a.cx, a.cy, false, 0, true
    end
    local kind = a.type
    local name = fx.formArt(a)                       -- the adult or elder art, when drawn
    local e = app.sprites.entities[name]
    local up = e and e.faces == "up"
    local st = fx.swim[a]
    local tt = t + (st and st.phase or 0)            -- schools pulse out of step
    local bob, lean = fx.pose(a, t)
    if up and not app.settings.reducedMotion and e.anims.idle and e.anims.idle.total > 0 then
        bob = -3 * fx.pulseLift((tt % e.anims.idle.total) / e.anims.idle.total)
    end
    if a.para then
        bob, tt = 0, 0                               -- held still: no pulse, frozen frame
    end
    -- A champion in its own art (job 25): its attacks' poses when drawn
    -- (the toll, the flare, the lunge turned to its heading, the rear), its
    -- idle otherwise.
    if a.champion and name == a.champArt and e then
        local function has(an) return e.anims[an] ~= nil end
        -- (Job 44: the peal's tell, the brake after a chained rush, the
        -- spit as the ring closes.)
        if a.tollT and a.peal and has("peal") then
            return name, "peal", app.sprites:frameAt(name, "peal", (a.tollTell or Champions.PEAL.TELL) - a.tollT), a.cx, a.cy, false, 0
        elseif a.tollT and has("toll") then
            return name, "toll", app.sprites:frameAt(name, "toll", (a.tollTell or Champions.TOLL.TELL) - a.tollT), a.cx, a.cy, false, 0
        elseif a.flareT and has("flare") then
            return name, "flare", app.sprites:frameAt(name, "flare", Champions.FLARE.TELL - a.flareT), a.cx, a.cy, false, 0
        elseif s == "lungetell" and a.lungeTell == Champions.LUNGE.SNAP and has("brake") then
            return name, "brake", app.sprites:frameAt(name, "brake", Champions.LUNGE.SNAP - (a.lungeT or 0)), a.cx, a.cy, false, (a.lungeAim or 0) + math.pi / 2
        elseif s == "coiling" and a.spitT and has("spit") then
            return name, "spit", app.sprites:frameAt(name, "spit", Champions.COIL.SPIT - a.spitT), a.cx, a.cy, false, 0
        elseif (s == "lunging" or s == "lungetell") and has("lunge") then
            local rot = (s == "lunging") and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or ((a.lungeAim or 0) + math.pi / 2)
            return name, "lunge", app.sprites:frameAt(name, "lunge", tt), a.cx, a.cy, false, rot
        elseif s == "coilrear" and has("rear") then
            return name, "rear", app.sprites:frameAt(name, "rear", Attackers.COIL.REAR - (a.rearT or 0)), a.cx, a.cy, false, 0
        end
    end
    -- The Latcher (its art, job 26): clinging, flat in profile with its
    -- disc (+y) pressed into the creature; flung, tumbling.
    -- (Its forms too, by base name: fx.baseName.)
    if kind == "latcher" and fx.baseName(name) == kind and e then
        local cling = s == "latched" and fx.sheetFor(name, "cling")
        local flung = s == "flung" and fx.sheetFor(name, "flung")
        if cling then
            return cling, "cling", app.sprites:frameAt(cling, "cling", tt), a.cx, a.cy, false, (a.latchA or 0) + math.pi / 2
        elseif flung then
            return flung, "flung", app.sprites:frameAt(flung, "flung", tt), a.cx, a.cy, false, app.settings.reducedMotion and 0 or (t * 12)
        end
    end
    -- The Shieldback (its own art, drawn facing down: art/QUEUE.md job 21)
    -- turned to its face; a glob glancing off plays its block once.
    if kind == "shieldback" and a.face and fx.baseName(name) == kind and e then
        local since = fx.shellFlash[a] and (t - fx.shellFlash[a]) or 99
        local rot = a.face - math.pi / 2
        local cracked = (a.shellOpen or 0) > 0 and fx.sheetFor(name, "cracked")
        if cracked then                                      -- (cracked open: its shell split, job 21)
            return cracked, "cracked", app.sprites:frameAt(cracked, "cracked", tt), a.cx, a.cy, false, rot
        end
        local block = fx.sheetFor(name, "block")
        if block and since < app.sprites:duration(block, "block") then
            return block, "block", app.sprites:frameAt(block, "block", since), a.cx, a.cy, false, rot
        end
        return name, "idle", app.sprites:frameAt(name, "idle", tt), a.cx, a.cy, false, rot
    end
    local cx, cy = a.cx, a.cy + bob
    if a.frenzy and not app.settings.reducedMotion then
        cx = cx + math.floor(math.sin(t * 61 + (st and st.phase or 0)) * 2 + 0.5)
    end
    -- Swimming free, every up-facing fish turns crown first to its heading,
    -- the anchored and the mothership too (the user's playtest notes,
    -- 2026-11-29: in the rush to feed after a game over, plated and sniper
    -- fish slid in backwards and motherships flew sideways).
    local heading = (up and FLIGHT_STATES[s]) and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or nil
    -- A fish in its own art (a Convoy's carrier): its idle, turned to the
    -- way it swims (it faces up).
    if a.ownArt and name == a.ownArt then
        local rot = up and (math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2) or 0
        return name, "idle", app.sprites:frameAt(name, "idle", tt), cx, cy, false, rot
    end
    if kind == "mothership" then
        if up then
            local rot = (s == "feeding" and heading) or ((a.vx > 0) and math.pi / 2 or -math.pi / 2)
            local sh = fx.sheet(name, "fly")
            return sh, "fly", app.sprites:frameAt(sh, "fly", tt), cx, cy, false, rot
        end
        -- The old art faces left; mirror it when crossing to the right.
        local sh = fx.sheet(name, "fly")
        return sh, "fly", app.sprites:frameAt(sh, "fly", t), cx, cy, a.vx > 0, 0
    elseif kind == "plated" then
        -- Damage can be fractional (Heavy Rounds, Skewer splash): round up.
        local anim = PLATED_ANIM[math.max(1, math.min(3, math.ceil(a.hp / (a.maxHp or 3) * 3)))]
        local sh = fx.sheet(name, anim)
        return sh, anim, app.sprites:frameAt(sh, anim, tt), cx, cy, false, heading or lean
    elseif kind == "sniper" then
        if a.charge then
            local el = (a.chargeTotal or Game.SNIPER_CHARGE) - a.charge
            local sh = fx.sheet(name, "charge")
            return sh, "charge", app.sprites:frameAt(sh, "charge", el), cx, cy, false, heading or lean
        elseif a.recoil then
            local sh = fx.sheet(name, "recoil")
            return sh, "recoil", app.sprites:frameAt(sh, "recoil", 0.24 - a.recoil), cx, cy, false, heading or lean
        end
        return name, "idle", app.sprites:frameAt(name, "idle", tt), cx, cy, false, heading or lean
    elseif kind == "spineburr" and (s == "burst" or s == "fusing") then
        -- Spent (its elder's second ring still to come), or swelling on its fuse.
        if s == "burst" then return nil end
        local el = Game.ENEMY_TYPES.spineburr.mine.fuse - (a.fuse or 0)
        local sh = fx.sheet(name, "swell")
        return sh, "swell", app.sprites:frameAt(sh, "swell", el), cx, cy, false, 0
    elseif kind == "hookfang" and (s == "locking" or s == "rushing") then
        -- Jaw first down its lane (up again on an adult's second rush).
        if s == "locking" then
            local el = Game.ENEMY_TYPES.hookfang.hook.lock - (a.lock or 0)
            local sh = fx.sheet(name, "open")
            return sh, "open", app.sprites:frameAt(sh, "open", el), a.cx, a.cy, false, math.pi
        end
        local sh = fx.sheet(name, "rush")
        return sh, "rush", app.sprites:frameAt(sh, "rush", t), a.cx, a.cy, false, ((a.vy or 0) > 0) and math.pi or 0
    -- The newer attackers' moves, in their own art (art/QUEUE.md job 9,
    -- 2026-12-01): each plays through its move's timer (attackers.lua).
    elseif kind == "bombardier" and a.recoil and fx.sheetFor(name, "throw") then
        local sh = fx.sheet(name, "throw")
        return sh, "throw", app.sprites:frameAt(sh, "throw", 0.5 - a.recoil), cx, cy, false, heading or lean
    elseif kind == "pulsejelly" and a.pulseT and fx.sheetFor(name, "swell") then
        local P = require("attackers").PULSE
        local sh = fx.sheet(name, "swell")
        return sh, "swell", app.sprites:frameAt(sh, "swell", P.WINDUP - a.pulseT), cx, cy, false, heading or lean
    elseif kind == "torchfin" and a.sweep and fx.sheetFor(name, "beam") then
        local sh = fx.sheet(name, "beam")
        return sh, "beam", app.sprites:frameAt(sh, "beam", t), cx, cy, false, heading or lean
    elseif kind == "torchfin" and a.beamT and fx.sheetFor(name, "charge") then
        local B = require("attackers").BEAM
        local sh = fx.sheet(name, "charge")
        return sh, "charge", app.sprites:frameAt(sh, "charge", B.CHARGE - a.beamT), cx, cy, false, heading or lean
    elseif kind == "shadowfin" and s == "ambushstrike" and fx.sheetFor(name, "strike") then
        local A = require("attackers").AMBUSH
        local sh = fx.sheet(name, "strike")
        return sh, "strike", app.sprites:frameAt(sh, "strike", A.STRIKE - (a.strikeT or 0)), a.cx, a.cy, false, 0
    elseif kind == "brooder" and a.swellT and fx.sheetFor(name, "swell") then
        local Br = require("attackers").BROOD
        local sh = fx.sheet(name, "swell")
        return sh, "swell", app.sprites:frameAt(sh, "swell", Br.SWELL - a.swellT), cx, cy, false, heading or lean
    elseif s == "lurking" then
        return nil                                   -- a Shadowfin under the water: only its shadow shows
    elseif kind == "riftworm" then
        -- Drawn up from the seabed (its pivot is its foot); unseen while it
        -- telegraphs.
        if s == "rifttell" then return nil end
        local foot = a.cy + a.h / 2
        if s == "riftstrike" then
            local sh = fx.sheet(name, "strike")
            return sh, "strike", app.sprites:frameAt(sh, "strike", 0.3 - (a.riftT or 0)), a.cx, foot, false, 0
        end
        local sh = fx.sheet(name, "exposed")
        return sh, "exposed", app.sprites:frameAt(sh, "exposed", t), a.cx, foot, false, 0
    elseif FLIGHT_STATES[s] then
        if up then
            -- Swimming free: the art turns to its heading, crown first. (The
            -- small fish have no flight animation: they swim in their idle.)
            local sh = fx.sheetFor(name, "flight")
            local fly = sh and "flight" or "idle"
            sh = sh or name
            return sh, fly, app.sprites:frameAt(sh, fly, tt), a.cx, a.cy, false,
                math.atan2(a.vy or 0, a.vx or 0) + math.pi / 2
        end
        -- Older art: one of its drawn headings, no bob.
        local frame, rot = Sprites.heading(a.vx, a.vy)
        return fx.sheet(name, "flight"), "flight", frame, a.cx, a.cy, false, rot
    elseif s == "windup" and kind == "sporepuff" and fx.sheetFor(name, "puff") then
        local el = Game.ENEMY_TYPES.sporepuff.windup - (a.windup or 0)
        local sh = fx.sheet(name, "puff")
        return sh, "puff", app.sprites:frameAt(sh, "puff", el), cx, cy, false, lean
    elseif s == "windup" and kind == "diver" then
        local el = Game.ENEMY_TYPES.diver.windup - (a.windup or 0)
        local sh = fx.sheet(name, "windup")
        return sh, "windup", app.sprites:frameAt(sh, "windup", el), cx, cy, false, lean
    elseif s == "windup" and kind == "lanternfish" then
        -- A Lantern Shoal brightens before it dives.
        local el = Game.ENEMY_TYPES.lanternfish.windup - (a.windup or 0)
        local sh = fx.sheet(name, "bright")
        return sh, "bright", app.sprites:frameAt(sh, "bright", el), cx, cy, false, lean
    end
    -- A Coiler rearing (art job 23) and a Chain Jelly's current running (24).
    local rear = kind == "coiler" and s == "coilrear" and fx.sheetFor(name, "rear")
    if rear then
        return rear, "rear", app.sprites:frameAt(rear, "rear", Attackers.COIL.REAR - (a.rearT or 0)), cx, cy, false, lean
    end
    local live = kind == "chainjelly" and a.drift and fx.sheetFor(name, "live")
    if live and Attackers.chainLiveAt(a.drift, a) then
        return live, "live", app.sprites:frameAt(live, "live", tt), cx, cy, false, lean
    end
    local charge = kind == "eray" and a.rayT and fx.sheetFor(name, "charge")
    if charge then                                          -- (an Electric Ray charging: job 27)
        return charge, "charge", app.sprites:frameAt(charge, "charge", tt), cx, cy, false, lean
    end
    -- (A stand-in drawn with poses of its own, such as the Bonehelm's helm
    -- for the Shieldback: its whole one.)
    local idle = (e and not e.anims.idle and e.anims.idle_intact) and "idle_intact" or "idle"
    return name, idle, app.sprites:frameAt(name, idle, tt), cx, cy, false, lean
end

-- The enemy's body, offset (for its seabed shadow) and faded by alpha.
local function drawEnemy(a, t, ox, oy, alpha)
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, t)
    if not name then return end
    ox, oy = ox or 0, oy or 0
    if warp and ox ~= 0 then return end              -- no shadow under a warp-in
    if a.drawK and not warp and name ~= a.champArt and name ~= a.ownArt then   -- (a champion or a carrier: its fish grown huge, till its own art)
        app.sprites:drawScaled(name, anim, frame, cx + ox, cy + oy, rot or 0, a.drawK, alpha or 1, flip)
        return
    end
    app.sprites:draw(name, anim, frame, cx + ox, cy + oy, flip, alpha or 1, rot)
end

-- The enemy's emissive layer (its X_glow animation), drawn additively by the
-- caller, with a soft halo hugging each lit pixel, baked at load (a scale-up
-- about the centre pushed the halo of far-out lights, such as the
-- siphonophore's float, away from them; four offset draws cost too much).
-- part "halo" or "glow": the caller draws every enemy's halo first, then
-- every glow, so each texture's draws stay consecutive and batch (the halo is
-- a separate baked sheet; alternating them per enemy broke every batch).
function fx.drawEnemyGlow(a, t, part)
    local name, anim, frame, cx, cy, flip, rot, warp = fx.enemyPose(a, t)
    if not name or warp then return end
    local glow = app.sprites.entities[name].anims[anim].glow
    if not glow then return end
    local L = fx.light
    if a.drawK and name ~= a.champArt and name ~= a.ownArt then   -- (a champion grown: its light scaled with it, no halo)
        if part ~= "halo" then app.sprites:drawScaled(name, glow, frame, cx, cy, rot or 0, a.drawK, L.glow, flip) end
        return
    end
    if part == "halo" then
        app.sprites.tint = fx.lightTint(cx)
        app.sprites:drawHalo(name, glow, frame, cx, cy, flip, L.halo + ((a.type == "parasite") and 0.35 or 0), rot)
        app.sprites.tint = nil
    else
        app.sprites:draw(name, glow, frame, cx, cy, flip, L.glow, rot)
    end
end

-- Elite tells (elites.lua; research/enemy-design.md 2.5: each affix has a
-- visible tell, read by shape and light, not colour alone).
fx.CRUST = hex("#A3ABC6")                    -- haze: bone
fx.EMBER = hex("#FF2E3F")
fx.SICK = hex("#E6B8FF")                     -- pale lilac, sickly (W56: it was mint_light, the allies' colour)
function fx.drawEliteCrust(a, t)
    -- Armoured: a barnacled bone rim, the body drawn in bone one step out.
    app.sprites.tint = fx.CRUST
    for _, o in ipairs({ { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }) do drawEnemy(a, t, o[1], o[2], 1) end
    app.sprites.tint = nil
end
-- Every elite also wears a ring in its affix's colour, pulsing, so it is
-- picked out of a dense school at a glance (drawn under the bodies).
fx.ELITE_RING = { armoured = fx.CRUST, frenzied = fx.EMBER, parasitic = fx.SICK,
    venomous = hex("#9BFF3C"), ink = hex("#7A5CC8"), flashstep = hex("#BFF3FF") }
function fx.drawEliteRing(a, t)
    local c = fx.ELITE_RING[a.elite]
    if not c then return end
    local pulse = app.settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 5 + a.cx * 0.05))
    local r = math.max(a.w, a.h) * (0.72 + 0.08 * pulse)
    love.graphics.setColor(c[1], c[2], c[3], 0.25 + 0.2 * pulse)
    love.graphics.circle("fill", a.cx, a.cy, r, 24)
    love.graphics.setColor(c[1], c[2], c[3], 0.65 + 0.3 * pulse)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", a.cx, a.cy, r, 24)
    love.graphics.setLineWidth(1)
end
function fx.drawEliteTell(a, t)
    local calm = app.settings.reducedMotion
    if a.elite == "frenzied" then
        -- An ember flicker over the body.
        local on = calm and 0.5 or ((math.floor(t * 12) % 2 == 0) and 0.85 or 0.35)
        love.graphics.setBlendMode(ui.splitBlend())
        app.sprites.tint = fx.EMBER
        drawEnemy(a, t, 0, 0, on)
        app.sprites.tint = nil
        love.graphics.setBlendMode("alpha")
    elseif a.elite == "venomous" then
        -- A slow green pulse washing over it.
        local on = calm and 0.4 or (0.25 + 0.35 * (0.5 + 0.5 * math.sin(t * 4)))
        love.graphics.setBlendMode(ui.splitBlend())
        app.sprites.tint = fx.ELITE_RING.venomous
        drawEnemy(a, t, 0, 0, on)
        app.sprites.tint = nil
        love.graphics.setBlendMode("alpha")
    elseif a.elite == "ink" then
        -- A dark stain dripping off it.
        for i = 0, 2 do
            local y = a.cy + a.h * 0.4 + ((calm and i * 8 or (t * 30 + i * 8)) % 24)
            love.graphics.setColor(0.13, 0.09, 0.22, 0.85)
            love.graphics.circle("fill", a.cx + (i - 1) * 6, y, 3, 8)
        end
    elseif a.elite == "flashstep" then
        -- Its afterimage; a bright flash before it hops.
        local off = calm and 0 or math.sin(t * 9) * 5
        app.sprites.tint = fx.ELITE_RING.flashstep
        drawEnemy(a, t, off, 0, a.blinkTell and 0.75 or 0.25)
        app.sprites.tint = nil
    elseif a.elite == "parasitic" then
        -- Pale growths creeping round it.
        local k = calm and 0 or t * 0.8
        for i = 0, 3 do
            local ang = k + i * 1.57
            local gx = math.floor(a.cx + math.cos(ang) * a.w * 0.42)
            local gy = math.floor(a.cy + math.sin(ang) * a.h * 0.42)
            love.graphics.setColor(fx.SICK[1], fx.SICK[2], fx.SICK[3], 1)
            love.graphics.rectangle("fill", gx - 4, gy - 4, 9, 9)
            love.graphics.setColor(fx.CRUST[1], fx.CRUST[2], fx.CRUST[3], 1)
            love.graphics.rectangle("fill", gx - 4, gy + 5, 9, 3)
        end
    end
end

-- Music-synced light (the user's idea, 2026-11-29): the enemies' and the
-- bosses' bioluminescence follows the playing song's pulse map
-- (Sound.pulse), whichever song it is. Each kick flares their halos, the
-- song's body sets how bright they breathe, hats glint in their glow, and
-- each kick turns their colour one step round the rainbow, washing across
-- the school by position. Reduced motion keeps a gentle glow and one hue.
fx.light = { beat = 0, body = 0.5, spark = 0, hue = 0, halo = 0.5, glow = 0.95 }
fx.lightTintBuf = { 1, 1, 1 }

function fx.updateLight()
    local beat, body, spark = Sound.pulse()
    local L = fx.light
    local calm = app.settings.reducedMotion
    -- (Reduced flashes: the colour changes at most three times a second, and
    -- the beat's light swings less.)
    local soft = app.settings.reduceFlash
    if beat > 0.6 and L.beat <= 0.6 and not calm and (not soft or now() - (L.hueAt or -1) >= 1 / 3) then
        L.hue, L.hueAt = (L.hue + 1 / 7) % 1, now()
    end
    L.beat, L.body, L.spark = beat, body, spark
    local k = calm and 0.25 or (soft and 0.45 or 1)
    L.halo = 0.3 + 0.12 * body + k * 0.55 * beat
    L.glow = 0.7 + 0.15 * body + k * 0.3 * math.max(beat, 0.6 * spark)
    if app.sprites then app.sprites.glowLevel = math.min(1, L.glow * 1.1) end   -- (the overlays' glow layers: sprites.lua)
end

-- The beat aura: a soft bloom of the current hue behind something glowing,
-- swelling and brightening on each kick. Callers draw every aura in one pass
-- (one texture, so the draws batch), in the canvas-safe blend.
function fx.drawAura(x, y, size)
    local L = fx.light
    local tex = fx.glowTex()
    local calm = app.settings.reducedMotion
    local r, g, b = fx.hostileRainbow(L.hue + x / 900)
    local a = calm and (0.07 + 0.06 * L.beat) or (0.06 + 0.1 * L.body + 0.34 * L.beat)
    local d = size * (calm and 1.4 or (1.3 + 0.45 * L.beat)) / 32
    love.graphics.setColor(r, g, b, a)
    love.graphics.draw(tex, x, y, 0, d, d, 16, 16)
end

-- The enemies' colour round the hue wheel (h in 0..1): fx.rainbow's, with
-- the hues near the allies' mint left out (clarity.lua Clarity.hostileHue;
-- W56: no enemy wears the creature's colour), wider in the colour-blind palette.
function fx.hostileRainbow(h)
    return fx.rainbow(Clarity.hostileHue(h, app.settings and app.settings.colourblind))
end

-- The halo's colour for something at x: white, washed toward the current
-- hue (shifted along the screen) as much as the kick is strong. Reused table.
function fx.lightTint(x)
    local L, c = fx.light, fx.lightTintBuf
    local r, g, b = fx.hostileRainbow(L.hue + x / 900)
    local w = app.settings.reducedMotion and 0.15 or (0.2 + 0.6 * L.beat)
    c[1], c[2], c[3] = 1 + (r - 1) * w, 1 + (g - 1) * w, 1 + (b - 1) * w
    return c
end

-- Tentacles: Verlet chains (research/swim-animation.md 3) hung from the
-- roots in meta.tentacles, trailing behind the body as it moves and swaying
-- in the current, drawn as glowing pixel lines that fade toward the tip.
function fx.updateTentacles(a, t, dt)
    local name, anim, frame, cx, cy, flip, rot = fx.enemyPose(a, t)
    if not name then return nil end
    local e = app.sprites.entities[name]
    local defs = e.tentacles
    if not defs then return nil end
    local st = fx.swim[a]
    if not st then return nil end
    local S = Sprites.SCALE
    local c, sn = math.cos(rot), math.sin(rot)
    local bx, by = -sn, c                            -- "behind" the crown
    local tents = st.tents
    if not tents or st.tentsOf ~= name then
        tents = {}
        for k, d in ipairs(defs) do tents[k] = { x = {}, y = {}, px = {}, py = {} } end
        st.tents, st.tentsOf = tents, name
    end
    for k, d in ipairs(defs) do
        local T = tents[k]
        local lx, ly = (d.x + 0.5 - e.ax) * S, (d.y + 0.5 - e.ay) * S
        local rx, ry = cx + lx * c - ly * sn, cy + lx * sn + ly * c
        local gap = (d.spacing or 2) * S
        local n = d.n or 5
        if not T.x[1] or math.abs(T.x[1] - rx) > 80 or math.abs(T.y[1] - ry) > 80 then
            for i = 1, n do
                T.x[i], T.y[i] = rx + bx * gap * (i - 1), ry + by * gap * (i - 1)
                T.px[i], T.py[i] = T.x[i], T.y[i]
            end
        end
        T.x[1], T.y[1] = rx, ry
        local hang = 900 * dt * dt
        for i = 2, n do
            local vx, vy = (T.x[i] - T.px[i]) * 0.86, (T.y[i] - T.py[i]) * 0.86   -- water drag
            T.px[i], T.py[i] = T.x[i], T.y[i]
            local sway = app.settings.reducedMotion and 0 or 14 * dt * math.sin(t * 2.1 + i * 0.7 + k * 1.3 + st.phase)
            T.x[i] = T.x[i] + vx + bx * hang + c * sway
            T.y[i] = T.y[i] + vy + by * hang + sn * sway
        end
        for i = 2, n do                              -- inextensible: each link keeps its length
            local dx, dy = T.x[i] - T.x[i - 1], T.y[i] - T.y[i - 1]
            local d2 = math.sqrt(dx * dx + dy * dy)
            if d2 > 1e-6 then
                T.x[i], T.y[i] = T.x[i - 1] + dx / d2 * gap, T.y[i - 1] + dy / d2 * gap
            end
        end
    end
    return tents, defs
end

-- All tentacles are drawn in one call: every segment's quad is written
-- straight into one vertex buffer through LuaJIT's FFI (plain memory writes the
-- JIT compiles), then uploaded once. Per-segment love.graphics calls were
-- most of a wave-12 frame: ~6000 C calls that LuaJIT cannot compile.
fx.TENT_MAX = 8000                       -- segments per frame (48000 vertices)
fx.tentColors = setmetatable({}, { __mode = "k" })   -- [tentacle def] = packed colour per segment

-- Vertex layout: float x, float y, then r, g, b, a bytes (12 bytes), viewed as
-- floats and int32s. Indexing a cdata pointer by number never allocates;
-- pointer arithmetic and struct references do (45 KB of garbage per frame
-- in the first try). The views live in this block so they stay upvalues.
do
    local ffi, bit = require("ffi"), require("bit")
    local F, I
    function fx.tentBegin()
        if not F then
            local count = fx.TENT_MAX * 6
            fx.tentData = love.data.newByteData(count * 12)
            local ptr = fx.tentData:getFFIPointer()
            F, I = ffi.cast("float*", ptr), ffi.cast("int32_t*", ptr)
            fx.tentMesh = love.graphics.newMesh({ { "VertexPosition", "float", 2 }, { "VertexColor", "byte", 4 } },
                count, "triangles", "stream")
        end
        fx.tentUsed = 0
    end

    -- A colour (0..1 channels) as the packed bytes of one vertex.
    function fx.packColor(r, g, b, a)
        return bit.bor(math.floor(r * 255 + 0.5), bit.lshift(math.floor(g * 255 + 0.5), 8),
            bit.lshift(math.floor(b * 255 + 0.5), 16), bit.lshift(math.floor(a * 255 + 0.5), 24))
    end

    -- One segment: a quad hw either side of p1 -> p2, overlapping its
    -- neighbours by half a pixel, in one packed colour.
    function fx.tentQuad(x1, y1, x2, y2, hw, c)
        local i = fx.tentUsed
        if i >= fx.TENT_MAX then return end
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1e-6 then return end
        local ux, uy = dx / len, dy / len
        local nx, ny = -uy * hw, ux * hw
        local sx, sy, ex, ey = x1 - ux * 0.5, y1 - uy * 0.5, x2 + ux * 0.5, y2 + uy * 0.5
        local o = i * 18
        F[o], F[o + 1], I[o + 2] = sx + nx, sy + ny, c
        F[o + 3], F[o + 4], I[o + 5] = sx - nx, sy - ny, c
        F[o + 6], F[o + 7], I[o + 8] = ex + nx, ey + ny, c
        F[o + 9], F[o + 10], I[o + 11] = ex + nx, ey + ny, c
        F[o + 12], F[o + 13], I[o + 14] = sx - nx, sy - ny, c
        F[o + 15], F[o + 16], I[o + 17] = ex - nx, ey - ny, c
        fx.tentUsed = i + 1
    end
end

function fx.drawTentacles(tents, defs)
    for k, d in ipairs(defs) do
        local T = tents[k]
        local ramp = fx.RAMPS[d.ramp or "glow"] or fx.RAMPS.glow
        local n = d.n or 5
        local hw = (d.width or 1) * Sprites.SCALE / 2
        local packed = fx.tentColors[d]
        if not packed then
            -- Bright ramp step on the first half, mid on the rest, fading out.
            packed = {}
            for i = 2, n do
                local f = (i - 2) / math.max(1, n - 2)
                local col = (f < 0.5) and ramp[3] or ramp[2]
                packed[i] = fx.packColor(col[1], col[2], col[3], 0.85 * (1 - 0.75 * f))
            end
            fx.tentColors[d] = packed
        end
        local X, Y = T.x, T.y
        for i = 2, n do
            fx.tentQuad(X[i - 1], Y[i - 1], X[i], Y[i], hw, packed[i])
        end
    end
end

function fx.tentFlush()
    if fx.tentUsed == 0 then return end
    fx.tentMesh:setVertices(fx.tentData, 1)
    fx.tentMesh:setDrawRange(1, fx.tentUsed * 6)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(fx.tentMesh)
end

local SHAPE_COLOR = { drone = CORAL, diver = AMBER, plated = IVORY, sniper = CORAL, mothership = CORAL }

-- Seabed shadows: each swimmer and piece of meat as a dark silhouette on the
-- seabed far below, offset away from a light at the upper left. The seabed is
-- part of the far water, so the shadows drift with its parallax. Bullets cast
-- none, so shots stay the clearest thing on screen.
local function drawShadows(state)
    if not app.sprites then return end
    local t = now()
    local ox = fx.SHADOW_DX + fx.parX * 0.035
    local oy = fx.SHADOW_DY + fx.parY * 0.035
    app.sprites.tint = fx.SHADOW
    for _, k in ipairs(state.pickups or {}) do
        if k.kind ~= "shield" and k.src and app.sprites:has("meat_chunks", k.src) then
            local n = #app.sprites.entities.meat_chunks.anims[k.src].quads
            app.sprites:draw("meat_chunks", k.src, math.floor(k.phase * 100) % n + 1, k.cx + ox, k.cy + oy, false, 0.22)
        end
    end
    local aliens = state.aliens or {}
    for i = 1, #aliens do
        drawEnemy(aliens[i], t, ox, oy, 0.3)
    end
    fx.drawBoss(state, ox * 1.6, oy * 1.6, 0.3)       -- it floats higher: a farther shadow
    local m = state.mode
    local p = state.player
    if p and p.w and m ~= "title" and m ~= "gameover" and m ~= "draft" then
        local art = app.playerArt(state)
        love.graphics.push()                         -- (grown as the creature is, about its middle)
        love.graphics.translate(p.x + p.w / 2 + ox, p.y + p.h / 2 + oy)
        love.graphics.scale(fx.growK)
        love.graphics.translate(-(p.x + p.w / 2), -(p.y + p.h / 2))
        if fx.rig and fx.rig.art == art then
            love.graphics.setColor(0, 0, 0, 0.3)
            love.graphics.draw(fx.rig.mesh)          -- last frame's body: a frame late is invisible
        else
            local anim, frame, flip = app.playerPose(t, art)
            local bob, lean = fx.pose(p, t, 2)
            app.sprites:draw(art, anim, frame, p.x + p.w / 2, p.y + p.h / 2 + bob, flip, 0.3, lean)
        end
        love.graphics.pop()
    end
    app.sprites.tint = nil
end

-- Does fish a cling to you where it is drawn over your body (drawWorld's
-- fx.drawClinging) rather than with the swarm? Not while the body is hidden.
function fx.clingsOver(a) return a.state == "latched" and fx.overBody == true end

-- One fish's body: its elite crust and tell, its tints, a hit's flash.
function fx.drawEnemyBody(a, t)
    local _, tinted, stand = fx.formArt(a)
    if a.elite == "armoured" then fx.drawEliteCrust(a, t) end
    app.sprites.tint = fx.statusTint(a) or (stand and fx.STANDIN_TINT[a.type])
        or (tinted and fx.FORM_TINT[a.form]) or nil
    fx.drawSpawnIn(a, t)                      -- a warping fish's body, dissolving in
    drawEnemy(a, t)
    if a.elite then fx.drawEliteTell(a, t) end
    local f = fx.hitFlash[a]
    if f and f > 0 then
        love.graphics.setBlendMode("add")
        app.sprites.tint = IVORY
        drawEnemy(a, t)
        love.graphics.setBlendMode("alpha")
    end
    local shine, shineA = fx.statusShine(a)
    -- A tick of your poison or bleed (W86; fx_damage.lua fx.dotPulse): the
    -- wash flares to its family's colour and fades back (a poisoned fish's
    -- own wash, so no draw more for it).
    local dc, da = fx.dotPulse(a)
    if dc then
        if shine then
            local w, m = da / fx.DOT_PULSE_A, fx.PULSE_MIX
            m[1], m[2], m[3] = shine[1] + (dc[1] - shine[1]) * w, shine[2] + (dc[2] - shine[2]) * w, shine[3] + (dc[3] - shine[3]) * w
            shine, shineA = m, shineA + da
        else
            shine, shineA = dc, da
        end
    end
    local sh = shine and fx.recolor()
    if sh then
        love.graphics.setShader(sh)
        app.sprites.tint = shine
        drawEnemy(a, t, 0, 0, shineA)
        love.graphics.setShader()
    end
    app.sprites.tint = nil
end
fx.PULSE_MIX = { 0, 0, 0 }                           -- (a pulse's colour, written each draw: no table a fish)

-- The coral arc filling round a clinging fish as its bite comes.
function fx.drawLatchTell(a)
    if not a.latchT then return end
    local k = math.min(1, a.latchT / Attackers.latchBiteOf(a))
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
    fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * 0.7, 1, 0, 0, nil, -math.pi / 2, -math.pi / 2 + 2 * math.pi * k)
end

-- The fish clinging to you, over the grown body and its marker, with the arc
-- of the bite coming: under the enemy shots and the hazards (2026-12-05, the
-- owner's pick: under the body they were lost from the second depth on).
-- Drawn here only, so their light is added once.
function fx.drawClinging(state)
    if not (app.sprites and fx.overBody and state.aliens) then return end
    local t = now()
    for i = 1, #state.aliens do
        local a = state.aliens[i]
        if a.state == "latched" then
            if a.elite then fx.drawEliteRing(a, t) end
            fx.drawEnemyBody(a, t)
            love.graphics.setBlendMode("add")
            local shine = fx.statusShine(a)
            local sh = shine and fx.recolor()
            if sh then love.graphics.setShader(sh) end
            app.sprites.tint = sh and shine or nil
            fx.drawEnemyGlow(a, t, "halo")
            fx.drawEnemyGlow(a, t, "glow")
            app.sprites.tint = nil
            if sh then love.graphics.setShader() end
            love.graphics.setBlendMode("alpha")
            fx.drawLatchTell(a)
            love.graphics.setColor(1, 1, 1, 1)
        end
    end
end

fx.glowGroups = { names = {}, groups = {} }
function fx.glowKey(a) return (fx.formArt(a)) end
function fx.glowKeep(a) return a.state ~= "queued" and not fx.statusShine(a) and not fx.clingsOver(a) end

local function drawAliens(state)
    local aliens = state.aliens
    if not aliens then return end
    local t = now()
    if not app.sprites then
        for i = 1, #aliens do
            local a = aliens[i]
            if a.state ~= "queued" then
                local c = SHAPE_COLOR[a.type] or CORAL
                love.graphics.setColor(c[1], c[2], c[3], a.state == "warping" and 0.4 or 1)
                love.graphics.rectangle("fill", a.x, a.y, a.w, a.h, 6, 6)
            end
        end
        return
    end
    -- Three passes so draws still batch: glowing tentacles under the bodies,
    -- the bodies (with hit flashes), then the emissive layers, both added.
    local dt = math.min(1 / 30, math.max(0, t - (fx.tentT or t)))
    fx.tentT = t
    fx.tentBegin()
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and a.state ~= "warping" and app.sprites.entities[fx.formArt(a)].tentacles then
            local tents, defs = fx.updateTentacles(a, t, dt)
            if tents then fx.drawTentacles(tents, defs) end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    -- Under the bodies, each glowing fish's beat aura (music-synced light).
    love.graphics.setBlendMode(ui.splitBlend())
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and a.state ~= "warping" then fx.drawAura(a.cx, a.cy, math.max(a.w, a.h)) end
    end
    love.graphics.setBlendMode("alpha")
    for i = 1, #aliens do
        local a = aliens[i]
        if a.elite and a.state ~= "queued" and a.state ~= "warping" and not fx.clingsOver(a) then fx.drawEliteRing(a, t) end
    end
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and not fx.clingsOver(a) then fx.drawEnemyBody(a, t) end
    end
    fx.drawDying()                                   -- the dead, dissolving (fx.dissolveFrom)
    love.graphics.setBlendMode("add")
    -- The lights, sheet by sheet (the performance pass, 2026-12-04: added
    -- light shows no order, and drawn fish by fish the sheets took turns,
    -- one draw call a fish; 134 of a wave 12 frame's 350).
    local anyStatus = false
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" and fx.statusShine(a) then anyStatus = true; break end
    end
    local G = fx.groupInto(fx.glowGroups, aliens, fx.glowKey, fx.glowKeep)
    for _, name in ipairs(G.names) do
        local g = G.groups[name]
        for k = 1, g.n do fx.drawEnemyGlow(g[k], t, "halo") end
        for k = 1, g.n do fx.drawEnemyGlow(g[k], t, "glow") end
    end
    -- Statused fish: their lights burn the status colour.
    local sh = anyStatus and fx.recolor()
    if anyStatus then
        if sh then love.graphics.setShader(sh) end
        for i = 1, #aliens do
            local a = aliens[i]
            local shine = a.state ~= "queued" and not fx.clingsOver(a) and fx.statusShine(a)
            if shine then
                app.sprites.tint = sh and shine or nil
                fx.drawEnemyGlow(a, t, "halo")
                fx.drawEnemyGlow(a, t, "glow")
            end
        end
        app.sprites.tint = nil
        if sh then love.graphics.setShader() end
    end
    love.graphics.setBlendMode("alpha")
    -- The Vent Field's vents (attackers.lua).
    if state.vents then fx.drawVents(state, t) end
    -- The Cold Seep's columns (attackers.lua).
    if state.seeps then fx.drawSeeps(state, t) end
    -- The Ghost Net (attackers.lua).
    if state.net then fx.drawNet(state, t) end
    -- The Electric Rays' lines of current, edge to edge (attackers.lua).
    for _, L in ipairs(state.rayLines or {}) do fx.drawRayLine(L, state.world, t) end
    -- The Shieldbacks' shells, over everything of theirs (the tentacles too),
    -- and each Cleaner Wrasse's mending: mint motes crawling to its patient,
    -- the patient ringed (interim, on the art-pixel grid, until its art).
    for i = 1, #aliens do
        local a = aliens[i]
        if a.type == "shieldback" and a.face and a.state ~= "queued" and a.state ~= "warping" then fx.drawShell(a, t) end
        if a.type == "coiler" then fx.drawCoil(a, t) end
        if a.champion then fx.drawChampionLight(a, t); fx.drawChampionTell(a, t) end
        if a.rayT then                                       -- (an Electric Ray charging: sparks round it)
            local k = 1 - a.rayT / Attackers.RAY.CHARGE
            love.graphics.setColor(0.31, 0.85, 1, 0.4 + 0.6 * k)
            fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * (0.9 - 0.25 * k), 1, 2, math.floor(t * 20))
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.3 + 0.6 * k)
            fx.tellLine(a.cx - a.w, a.cy + a.h / 2, a.cx + a.w, a.cy + a.h / 2, 1, 1, math.floor(t * 30))
        end
        if a.carrier and a.state == "carrier" and a.maxHp then   -- (a carrier's health, over it: the chase)
            local S = Sprites.SCALE
            local bw, by = math.max(a.w, 60), a.cy - a.h / 2 - 4 * S
            local bx = a.cx - bw / 2
            love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.85)
            love.graphics.rectangle("fill", fx.tellSnap(bx - S), fx.tellSnap(by - S), bw + 2 * S, 3 * S)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            love.graphics.rectangle("fill", fx.tellSnap(bx), fx.tellSnap(by), math.max(S, bw * math.max(0, a.hp / a.maxHp)), S)
        end
        if a.state == "latched" and not fx.clingsOver(a) then fx.drawLatchTell(a) end   -- (its bite coming)
        if a.type == "chainjelly" and a.drift and Attackers.chainLead(a.drift) == a then fx.drawChain(a.drift, t) end
        local pt = a.type == "wrasse" and a.state == "mending" and a.patient
        if pt and not pt.dead then
            local d = math.sqrt((pt.cx - a.cx) ^ 2 + (pt.cy - a.cy) ^ 2)
            if d < Attackers.MEND.NEAR * 1.5 and app.sprites and app.sprites:has("mend_motes", "mote") then
                -- Its art (mend_motes, art job 22): motes chained from it to
                -- the patient, each on its own phase, drifting toward it; the
                -- ring scaled round the patient. The art is rose (fx.MEND, art
                -- job 43); recoloured only to the colour-blind palette's
                -- fx.MEND_CVD.
                local rc = app.settings and app.settings.colourblind and fx.recolor()
                if rc then love.graphics.setShader(rc); app.sprites.tint = fx.mendColour() end
                local S = Sprites.SCALE
                local gap = 5 * S
                local nm = math.max(1, math.floor(d / gap))
                local drift = (t * 2.5) % 1
                for m = 0, nm - 1 do
                    local u = math.min(1, (m + drift) / nm)
                    local fr = app.sprites:frameAt("mend_motes", "mote", t + m * 0.13)
                    local x, y = a.cx + (pt.cx - a.cx) * u, a.cy + (pt.cy - a.cy) * u
                    app.sprites:draw("mend_motes", "mote", fr, x, y, false, 0.9)
                    love.graphics.setBlendMode("add")
                    app.sprites:draw("mend_motes", "mote_glow", fr, x, y, false, fx.light.glow)
                    love.graphics.setBlendMode("alpha")
                end
                local rk = math.max(pt.w, pt.h) * 1.25 / (13 * S)
                local fr = app.sprites:frameAt("mend_motes", "ring", t)
                app.sprites:drawScaled("mend_motes", "ring", fr, pt.cx, pt.cy, 0, rk, 0.9)
                love.graphics.setBlendMode("add")
                app.sprites:drawScaled("mend_motes", "ring_glow", fr, pt.cx, pt.cy, 0, rk, fx.light.glow)
                love.graphics.setBlendMode("alpha")
                if rc then love.graphics.setShader(); app.sprites.tint = nil end
            elseif d < Attackers.MEND.NEAR * 1.5 then
                local c = fx.mendColour()
                love.graphics.setColor(c[1], c[2], c[3], 0.85)
                fx.tellLine(a.cx, a.cy, pt.cx, pt.cy, 1, 2, fx.tellCrawl(t, 1))
                love.graphics.setColor(c[1], c[2], c[3], 0.4 + 0.3 * math.sin(t * 9))
                fx.tellRing(pt.cx, pt.cy, math.max(pt.w, pt.h) * 0.6, 1, 2, fx.tellCrawl(t, 1))
            end
        end
    end
end

-- A charging sniper paints its locked aim: a pulsing line that brightens as
-- the shot approaches.
-- The content pass's telegraphs (research/enemy-design.md 2.8: every threat
-- shows before it lands): a Hookfang's lane, a Riftworm's seam, a
-- Spineburr's fuse.
function fx.drawNewTells(state, a, t)
    local T = fx.TELL
    if a.type == "hookfang" and a.state == "locking" and a.laneX then
        -- Medium: the lane it will rush down, outlined; filled in its last half second.
        local lock = Game.ENEMY_TYPES.hookfang.hook.lock
        local left = a.lock or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / lock, left, t)
        local w, top, bottom = a.w, a.cy + a.h / 2, state.world.h
        local E = fx.EMBER
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(a.laneX - w / 2, top, w, bottom - top)
        end
        -- (Its way: chevrons down the lane, the way it rushes; without the
        -- art, its edges' dashes crawl that way.)
        local chev = fx.tellChevrons(a.laneX, top, a.laneX, bottom, fx.CHEVRON_GAP, t, E, edge)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        local crawl = chev and 0 or fx.tellCrawl(t, 1)
        fx.tellLine(a.laneX - w / 2, top, a.laneX - w / 2, bottom, 3, 2, crawl)
        fx.tellLine(a.laneX + w / 2, top, a.laneX + w / 2, bottom, 3, 2, crawl)
    elseif a.type == "riftworm" and a.state == "rifttell" then
        -- Medium: the column it strikes up, outlined from a crack in the
        -- seabed under you; filled in its last half second.
        local left = a.riftT or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / 1.0, left, t)
        local foot = a.cy + a.h / 2
        local reach = a.fullH or 120
        local x0, x1 = a.cx - a.w / 2, a.cx + a.w / 2
        local E = fx.EMBER
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(x0, foot - reach, a.w, reach)
        end
        -- (Its way: chevrons up the column, the way it strikes.)
        local chev = fx.tellChevrons(a.cx, foot, a.cx, foot - reach, fx.CHEVRON_GAP, t, E, edge)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        local crawl = chev and 0 or fx.tellCrawl(t, -1)
        fx.tellLine(x0, foot, x0, foot - reach, 3, 2, crawl)
        fx.tellLine(x1, foot, x1, foot - reach, 3, 2, crawl)
        fx.tellLine(x0, foot - reach, x1, foot - reach, 1, 1, 0)
        -- The crack: a jagged bright seam on the seabed, wider than the worm
        -- (rift_crack; the vector seam without the art).
        local ca = math.min(1, edge + 0.15)
        if not fx.effectSprite("rift_crack", "tell", app.sprites and app.sprites:frameAt("rift_crack", "tell", t), a.cx, foot, 0, 1, ca) then
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], ca)
            fx.tellCrack(a.cx, foot, a.w * 2.4, t)
        end
    elseif a.type == "spineburr" and a.state == "fusing" then
        -- Low: a ring closing on the burr as its fuse burns.
        local fuse = Game.ENEMY_TYPES.spineburr.mine.fuse
        local left = a.fuse or 0
        local k = 1 - left / fuse
        local edge = fx.tellAlpha("low", k, left, t)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], edge)
        fx.tellRing(a.cx, a.cy, a.w * (1.5 - 0.6 * k), 2, 1, 0)
    else
        fx.drawAttackTells(state, a, t)
    end
end

-- The new attackers' telegraphs and attacks (attackers.lua). Each flashes in
-- its last half second (the telegraph rule for special attacks, 2026-11-30).
local function flashing(left, t)
    if app.settings.reducedMotion or left > 0.5 then return 1 end
    return (math.floor(t * 14) % 2 == 0) and 1 or 0.45
end

-- The warning language (the owner's pick, 2026-12-04: "re-evaluate the
-- indicator to the scale of the attack ... more visually coherent with the
-- rest of the style of the game"). A warning marks where the attack will hit,
-- as loud as the attack is hard to avoid:
--   low     an outline (the Bombardier's ring, the Pulse Jelly's, a mine's)
--   medium  an outline, filled in its last half second (the Hookfang's lane,
--           the Riftworm's column, a flank sweep's lane, the Shadowfin's spot)
--   high    a filled footprint, a bright edge and its direction (the
--           Torchfin's sweep)
-- Ember marks where it hits, amber once its aim is locked; every one flashes
-- in its last half second; dashes crawl the way the attack moves (still, with
-- reduced motion). Drawn on the art-pixel grid (Sprites.SCALE) as stand-ins
-- until the art agent's pixel tiles.
fx.TELL = { fill = { medium = 0.20, high = 0.20 } }   -- (drawn up to three times a frame: under the fish, over the dark)
-- A warning's edge and fill alpha now: tier, k its progress (0 to 1), left
-- its seconds to go.
function fx.tellAlpha(tier, k, left, t)
    local f = flashing(left, t)
    if tier == "high" then return (0.6 + 0.35 * k) * f, (0.08 + fx.TELL.fill.high * k) * f end
    if tier == "medium" then return (0.45 + 0.4 * k) * f, (left <= 0.5 and fx.TELL.fill.medium or 0) * f end
    return (0.3 + 0.35 * k) * f, 0
end
-- How far the dashes have crawled (art pixels), dir +1 or -1; none with reduced motion.
function fx.tellCrawl(t, dir)
    if app.settings.reducedMotion then return 0 end
    return math.floor(t * 12) * -(dir or 1)
end
-- A value on the art-pixel grid.
function fx.tellSnap(v)
    local S = Sprites.SCALE
    return math.floor(v / S + 0.5) * S
end
-- A filled rectangle on the art-pixel grid.
function fx.tellRect(x, y, w, h)
    local x0, y0 = fx.tellSnap(x), fx.tellSnap(y)
    love.graphics.rectangle("fill", x0, y0, fx.tellSnap(x + w) - x0, fx.tellSnap(y + h) - y0)
end
-- A dashed line of art pixels from (x1, y1) to (x2, y2): dash pixels on, gap
-- off (gap 0: solid), shifted by phase pixels.
function fx.tellLine(x1, y1, x2, y2, dash, gap, phase)
    local S = Sprites.SCALE
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return end
    local n = math.floor(len / S)
    local ux, uy = dx / len * S, dy / len * S
    local period = dash + gap
    phase = phase or 0
    if dx ~= 0 and dy ~= 0 then
        for i = 0, n do
            if gap == 0 or (i + phase) % period < dash then
                love.graphics.rectangle("fill", fx.tellSnap(x1 + ux * i - S / 2), fx.tellSnap(y1 + uy * i - S / 2), S, S)
            end
        end
        return
    end
    -- Level or upright (a lane, a column's edge): each dash's art pixels,
    -- a whole art pixel apart on the grid, as one rectangle, the same
    -- pixels in a third of the draws (the frame benchmark, 2026-12-05: a
    -- wave of flank sweeps drew 6,800 squares a frame here).
    local from = nil
    for i = 0, n + 1 do
        local on = i <= n and (gap == 0 or (i + phase) % period < dash)
        if on then
            if not from then from = i end
        elseif from then
            local xa, ya = fx.tellSnap(x1 + ux * from - S / 2), fx.tellSnap(y1 + uy * from - S / 2)
            local xb, yb = fx.tellSnap(x1 + ux * (i - 1) - S / 2), fx.tellSnap(y1 + uy * (i - 1) - S / 2)
            local x, y = math.min(xa, xb), math.min(ya, yb)
            love.graphics.rectangle("fill", x, y, math.max(xa, xb) - x + S, math.max(ya, yb) - y + S)
            from = nil
        end
    end
end
-- A dashed ellipse of art pixels (rx, ry; ry nil: a ring), from angle a0 to a1.
-- A champion in its own art (art job 25), lit as the jelly boss's bell is
-- (fx.drawJellyBellArt): its body washed in the beat's hue, strobing, its
-- glow haloed a pixel round in the opposite hue, so its patterns change
-- with the music.
fx.champTint = { { 1, 1, 1 }, { 1, 1, 1 } }
function fx.drawChampionLight(a, t)
    if a.state == "queued" or a.state == "warping" then return end
    local name, anim, frame, x, y, _, rot = fx.enemyPose(a, t)
    if not name or name ~= a.champArt then return end
    local L, k = fx.light, fx.strobeK()
    local hue = L.hue + t * 0.05
    local c1, c2 = fx.champTint[1], fx.champTint[2]
    c1[1], c1[2], c1[3] = fx.hostileRainbow(hue)
    c2[1], c2[2], c2[3] = fx.hostileRainbow(hue + 0.5)
    love.graphics.setBlendMode("add")
    app.sprites.tint = c1
    app.sprites:drawScaled(name, anim, frame, x, y, rot or 0, 1, math.min(1, 0.1 + 0.3 * L.beat * k))
    if app.sprites:has(name, anim .. "_glow") then
        local px = Sprites.SCALE
        app.sprites.tint = c2
        for _, o in ipairs(fx.HALO4) do
            app.sprites:drawScaled(name, anim .. "_glow", frame, x + o[1] * px, y + o[2] * px, rot or 0, 1, 0.45 * L.glow)
        end
    end
    app.sprites.tint = nil
    love.graphics.setBlendMode("alpha")
end

-- A champion's tells (champions.lua), on the art-pixel grid: the
-- Bellwether's toll a coral ring drawing in on it (its peal two, the outer
-- following); the Tyrant's flare its fan's lines brightening toward the
-- creature; its lunge the lane in coral chevrons, crawling the way it will
-- come.
function fx.drawChampionTell(a, t)
    local r = math.max(a.w, a.h)
    if a.tollT then
        local k = 1 - a.tollT / (a.tollTell or Champions.TOLL.TELL)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.4 + 0.6 * k)
        fx.tellRing(a.cx, a.cy, r * (1.6 - 0.8 * k), 2, 1, fx.tellCrawl(t, 1))
        if a.peal then fx.tellRing(a.cx, a.cy, r * (2.1 - 0.8 * k), 2, 1, fx.tellCrawl(t, -1)) end
    elseif a.flareT and app.game then
        local k = 1 - a.flareT / Champions.FLARE.TELL
        local px, py = app.game.player.x + app.game.player.w / 2, app.game.player.y + app.game.player.h / 2
        local aim = math.atan2(py - a.cy, px - a.cx)
        local F = Champions.FLARE
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.25 + 0.6 * k)
        for i = 1, F.BOLTS do
            local ang = aim + (i - (F.BOLTS + 1) / 2) * F.SPREAD
            fx.tellLine(a.cx, a.cy, a.cx + math.cos(ang) * 260, a.cy + math.sin(ang) * 260, 1, 3, fx.tellCrawl(t, 1))
        end
    elseif a.state == "lungetell" and a.lungeAim then
        local k = 1 - a.lungeT / (a.lungeTell or Champions.LUNGE.TELL)
        local x2, y2 = a.cx + math.cos(a.lungeAim) * 1400, a.cy + math.sin(a.lungeAim) * 1400
        if not fx.tellChevrons(a.cx, a.cy, x2, y2, 10, t, CORAL, 0.5 + 0.5 * k) then
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
            fx.tellLine(a.cx, a.cy, x2, y2, 2, 2, fx.tellCrawl(t, 1))
        end
    end
end

-- The Vent Field's vents (attackers.lua Attackers.VENT), interim on the
-- art-pixel grid until their art: each mouth a mound on the seabed; a
-- rumble its column marked in coral dashes, bubbles rising up it and the
-- mouth brightening; an eruption a column of scalding water, amber and
-- ivory, its edges wavering, to the top of the water.
-- The Whale Fall's carcass (attackers.lua Attackers.WHALE; art job 29):
-- its whole frame on the seabed as seen (fx.floorY): its mound and mats lie
-- under its pivot, which on the seabed line would leave them behind the
-- control bar. Its mats' light additive; bitten once a bite.
-- Its pose now: the animation, its frame and its anchor's height; nil
-- without its art.
function fx.carcassPose(state, t)
    if not (app.sprites and app.sprites:has("whale_fall", "idle")) then return end
    local anim, ft = "idle", t
    if fx.carcassBite and t - fx.carcassBite < app.sprites:duration("whale_fall", "bitten") then
        anim, ft = "bitten", t - fx.carcassBite
    end
    local e = app.sprites.entities.whale_fall
    return anim, app.sprites:frameAt("whale_fall", anim, ft), fx.floorY(state.world) - (e.h - e.ay) * Sprites.SCALE
end

function fx.drawCarcass(state, t)
    local c = state.carcass
    local anim, f, y = fx.carcassPose(state, t)
    if not anim then return end
    app.sprites:draw("whale_fall", anim, f, c.x, y, c.flip, 1, 0)
    if app.sprites:has("whale_fall", anim .. "_glow") then
        love.graphics.setBlendMode("add")
        app.sprites:draw("whale_fall", anim .. "_glow", f, c.x, y, c.flip, 0.9 * fx.light.glow, 0)
        love.graphics.setBlendMode("alpha")
    end
end

-- Its mats' light again over the dark, as a fish's (fx.drawEnemyGlow; the
-- owner, 2026-12-08). part "halo" or "glow"; the caller blends additively.
function fx.drawCarcassGlow(state, t, part)
    local c = state.carcass
    if not c then return end
    local anim, f, y = fx.carcassPose(state, t)
    local glow = anim and anim .. "_glow"
    if not (glow and app.sprites:has("whale_fall", glow)) then return end
    if part == "halo" then
        app.sprites.tint = fx.lightTint(c.x)
        app.sprites:drawHalo("whale_fall", glow, f, c.x, y, c.flip, fx.light.halo)
        app.sprites.tint = nil
    else
        app.sprites:draw("whale_fall", glow, f, c.x, y, c.flip, fx.light.glow, 0)
    end
end

-- The seabed as seen: the world's bottom less the control bar that covers
-- it (drawFooter, FOOT_H at the HUD's scale), in world units. What sits on
-- the seabed is drawn here, or the bar hides it.
function fx.floorY(W)
    return W.bottom - FOOT_H * (app.settings.hudScale or 1) * (fx.viewScale or W.scale or 1)
end

-- The Ghost Net (attackers.lua Attackers.NET): a square mesh of art-pixel
-- cords, pale and frayed, its torn holes left open; floats along its top.
function fx.drawNet(state, t)
    local net, N, S = state.net, Attackers.NET, Sprites.SCALE
    local k = state.world.scale or 1
    local mesh = N.MESH * k
    local x0, y0 = net.x - net.w / 2, net.y
    local x1, y1 = x0 + net.w, y0 + net.h
    local holes = {}
    for _, h in ipairs(net.holes) do holes[#holes + 1] = { h.x - h.half, h.x + h.half } end
    table.sort(holes, function(a, b) return a[1] < b[1] end)
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.06)
    love.graphics.rectangle("fill", fx.tellSnap(x0), fx.tellSnap(y0), net.w, net.h)
    -- The upright cords.
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.42)
    local x = x0
    while x <= x1 do
        if not Attackers.netHole(net, x) then
            love.graphics.rectangle("fill", fx.tellSnap(x), fx.tellSnap(y0), S, fx.tellSnap(y1) - fx.tellSnap(y0))
        end
        x = x + mesh
    end
    -- The level cords, broken where it is torn.
    local y = y0
    while y <= y1 do
        local from = x0
        for _, h in ipairs(holes) do
            if h[2] > from and h[1] < x1 then
                if h[1] > from then love.graphics.rectangle("fill", fx.tellSnap(from), fx.tellSnap(y), fx.tellSnap(h[1]) - fx.tellSnap(from), S) end
                from = math.max(from, h[2])
            end
        end
        if from < x1 then love.graphics.rectangle("fill", fx.tellSnap(from), fx.tellSnap(y), fx.tellSnap(x1) - fx.tellSnap(from), S) end
        y = y + mesh
    end
    -- The head rope and its floats.
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", fx.tellSnap(x0), fx.tellSnap(y0) - S, fx.tellSnap(x1) - fx.tellSnap(x0), S)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85)
    local fx0 = x0
    while fx0 <= x1 do
        love.graphics.rectangle("fill", fx.tellSnap(fx0) - S, fx.tellSnap(y0 + math.sin(t * 1.6 + fx0 * 0.02) * S) - 2 * S, 2 * S, 2 * S)
        fx0 = fx0 + mesh * 4
    end
end

-- The Cold Seep's columns (attackers.lua Attackers.SEEP): a faint column of
-- water from the seabed as seen to the top, bubbles of an art pixel or two
-- rising up it, wobbling, faster near the seabed; a mound at its foot.
function fx.drawSeeps(state, t)
    local W, Sp, S = state.world, Attackers.SEEP, Sprites.SCALE
    local half = Sp.WIDTH * (W.scale or 1) / 2
    local floor = fx.floorY(W)
    for i, c in ipairs(state.seeps) do
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.09)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half), W.top, half * 2, floor - W.top)
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.3)
        fx.tellLine(c.x - half, floor, c.x - half, W.top, 1, 4, fx.tellCrawl(t, 1))
        fx.tellLine(c.x + half, floor, c.x + half, W.top, 1, 4, fx.tellCrawl(t, 1))
        love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half * 0.7), fx.tellSnap(floor - 2 * S), half * 1.4, 2 * S)
        love.graphics.rectangle("fill", fx.tellSnap(c.x - half * 0.4), fx.tellSnap(floor - 3 * S), half * 0.8, S)
        for b = 0, 29 do
            local speed = 0.18 + 0.05 * (b % 4)
            local u = (t * speed + b * 0.0337 + c.phase) % 1
            local y = floor - u * (floor - W.top)
            local x = c.x + math.sin(t * 2.3 + b * 1.7 + c.phase) * half * 0.6
            local big = b % 3 == 0
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.8 * (1 - u * 0.5))
            if big then
                love.graphics.rectangle("line", fx.tellSnap(x) + 0.5, fx.tellSnap(y) + 0.5, 2 * S - 1, 2 * S - 1)
            else
                love.graphics.rectangle("fill", fx.tellSnap(x), fx.tellSnap(y), S, S)
            end
        end
    end
end

function fx.drawVents(state, t)
    local W, V, S = state.world, Attackers.VENT, Sprites.SCALE
    local half = V.WIDTH / 2
    local floor = fx.floorY(W)
    for i, v in ipairs(state.vents) do
        local glow = (v.phase == "rumble") and (1 - v.t / V.RUMBLE) or ((v.phase == "erupt") and 1 or 0.15)
        -- The mouth.
        love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
        love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.8), fx.tellSnap(floor - 3 * S), half * 1.6, 3 * S)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 + 0.65 * glow)
        love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.35), fx.tellSnap(floor - 4 * S), half * 0.7, S)
        if v.phase == "rumble" then
            local k = 1 - v.t / V.RUMBLE
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.35 + 0.55 * k)
            fx.tellLine(v.x - half, W.bottom, v.x - half, W.top, 2, 3, fx.tellCrawl(t, -1))
            fx.tellLine(v.x + half, W.bottom, v.x + half, W.top, 2, 3, fx.tellCrawl(t, -1))
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
            for b = 0, 5 do
                local u = ((t * (0.6 + 0.2 * b) + b * 0.37 + i * 0.13) % 1) * k
                local bx = v.x + math.sin(t * 3 + b * 2.1) * half * 0.5
                love.graphics.rectangle("fill", fx.tellSnap(bx), fx.tellSnap(floor - u * (floor - W.top) * 0.6), S, S)
            end
        elseif v.phase == "erupt" then
            local k = math.min(1, (V.ERUPT - v.t) / 0.15, v.t / 0.25)
            love.graphics.setBlendMode("add")
            for row = W.top, W.bottom, 4 * S do
                local wob = math.sin(row * 0.05 + t * 14) * S * 1.5
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 * k)
                love.graphics.rectangle("fill", fx.tellSnap(v.x - half + wob), fx.tellSnap(row), V.WIDTH, 4 * S)
                love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.45 * k)
                love.graphics.rectangle("fill", fx.tellSnap(v.x - half * 0.35 - wob), fx.tellSnap(row), half * 0.7, 4 * S)
            end
            love.graphics.setBlendMode("alpha")
        end
    end
end

-- An Electric Ray's line of current (attackers.lua Attackers.RAY): the
-- hand-drawn lightning (bolt) chained edge to edge, flickering, over a cyan
-- glow: a hazard across the whole water, dashed through.
function fx.drawRayLine(L, W, t)
    local x1, x2, y = W.left, W.right, L.y
    local n = 14
    local seed = math.floor(t * 14)
    local pts = {}
    for s = 0, n do
        local u = s / n
        local jy = (s == 0 or s == n) and 0 or math.sin(seed * 5.3 + s * 9.7) * 7
        pts[#pts + 1] = x1 + (x2 - x1) * u
        pts[#pts + 1] = y + jy
    end
    love.graphics.setBlendMode("add")
    love.graphics.setLineWidth(12)
    love.graphics.setColor(0.31, 0.85, 1, 0.22 + 0.1 * fx.flickerK() * math.sin(t * 40))
    love.graphics.line(pts)
    love.graphics.setLineWidth(4)
    love.graphics.setColor(0.31, 0.85, 1, 0.45)
    love.graphics.line(pts)
    love.graphics.setLineWidth(1)
    love.graphics.setBlendMode("alpha")
    if app.sprites and app.sprites:has("bolt") then
        fx.drawBolt({ x1 = x1, y1 = y, x2 = x2, y2 = y, t0 = seed / 14 }, pts, (t * 7) % 0.5, t)
    else
        love.graphics.setColor(0.9, 0.97, 1, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.line(pts)
        love.graphics.setLineWidth(1)
    end
end

-- A Chain pair's current (attackers.lua Attackers.CHAIN): live, the
-- hand-drawn lightning (bolt) chained between them, flickering; dim, a
-- dotted violet line where it will be (brightening through its first
-- warning). Nothing once one end is eaten.
function fx.drawChain(D, t)
    if D.broken then return end
    for _, sg in ipairs(Attackers.chainSegments(D)) do      -- (an elder's three: two currents)
        fx.drawChainSegment(D, sg[1].cx, sg[1].cy, sg[2].cx, sg[2].cy, t)
    end
end

function fx.drawChainSegment(D, x1, y1, x2, y2, t)
    if Attackers.chainLive(D) then
        local pts = { x1, y1 }
        for s = 1, 5 do
            local u = s / 6
            local seed = math.floor(t * 14)
            pts[#pts + 1] = x1 + (x2 - x1) * u + math.sin(seed * 7.1 + s * 3.3) * 6
            pts[#pts + 1] = y1 + (y2 - y1) * u + math.sin(seed * 5.3 + s * 9.7) * 10
        end
        pts[#pts + 1], pts[#pts + 2] = x2, y2
        local arc = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, t0 = math.floor(t * 14) / 14 }
        -- (A hazard line: a cyan glow under the bolt so it stands out of a
        -- crowded formation.)
        love.graphics.setBlendMode("add")
        love.graphics.setLineWidth(10)
        love.graphics.setColor(0.31, 0.85, 1, 0.28 + 0.12 * fx.flickerK() * math.sin(t * 40))
        love.graphics.line(pts)
        love.graphics.setLineWidth(4)
        love.graphics.setColor(0.31, 0.85, 1, 0.45)
        love.graphics.line(pts)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
        if app.sprites and app.sprites:has("bolt") then
            fx.drawBolt(arc, pts, (t * 7) % 0.5, t)
        else
            love.graphics.setColor(0.9, 0.97, 1, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.line(pts)
            love.graphics.setLineWidth(1)
        end
    else
        local C = Attackers.CHAIN
        local warm = (D.t < C.WARN) and (D.t / C.WARN) or 0.4
        love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.25 + 0.5 * warm)
        fx.tellLine(x1, y1, x2, y2, 1, 2, fx.tellCrawl(t, 1))
    end
end

-- The sheets a Coiler's body plays its segments and its tail from: its
-- form's body, as its head picks its art (fx.formSheet), the base's for an
-- animation that lacks; the Great Coiler keeps the base's.
function fx.coilBody(a)
    local body = fx.formSheet("coiler_body", a.champArt and 1 or a.form)
    return fx.sheet(body, "segment"), fx.sheet(body, "tail")
end

-- A Coiler (attackers.lua Attackers.COIL), interim on the art-pixel grid:
-- rearing, a coral ring pulsing round it; ringing the creature, the ring it
-- closes along (coral dashes crawling its way, brighter as it tightens) and
-- its body trailing round behind its head; dazed, a few stars of ivory.
function fx.drawCoil(a, t)
    local s = a.state
    if s == "coilrear" then
        local k = 1 - (a.rearT or 0) / Attackers.COIL.REAR
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.5 + 0.5 * k)
        fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * (0.9 - 0.3 * k), 2, 1, 0)
    elseif s == "coiling" and a.ringR then
        local k = 1 - a.ringR / math.max(1, a.ringR0 or a.ringR)
        local S = Sprites.SCALE
        -- (A hard attack, loudly warned: two rows of dashes, brightening
        -- as it closes.)
        -- (One row of dashes: the body makes it loud. The benchmark, 2026-12-04:
        -- two rows and a body a segment every 2 art px cost the frames a
        -- Coiler rang in, about 4 ms at their slowest.)
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.6 + 0.4 * k)
        fx.tellRing(a.ringX, a.ringY, a.ringR, 3, 2, fx.tellCrawl(t, a.coilDir or 1))
        -- Its body from its art (coiler_body, art job 23, or its form's
        -- coiler_body_adult or _elder when drawn): segments laid round the
        -- ring behind the head (the first meta.neck art px back, then one
        -- every meta.link), each turned along the ring, its light phased down
        -- the coil, then the tail; a champion's at its size.
        if app.sprites and app.sprites:has("coiler_body", "segment") then
            local ents = app.sprites.entities
            local kk = a.drawK or 1
            local head = ents[fx.formArt(a)]
            local neck = (head and head.meta.neck or ents.coiler and ents.coiler.meta.neck or 10) * S * kk
            local own = a.champArt and ents[a.champArt]            -- (the Great Coiler's own head: its spacing, job 25)
            if own then
                kk = own.meta.bodyK or kk
                neck = (own.meta.neck or 22) * S
            end
            local seg, tail = fx.coilBody(a)
            local link = (ents[seg].meta.link or ents.coiler_body.meta.link or 4) * S * kk
            local dir = a.coilDir or 1
            local run = math.min(a.ringR * 4.4, 2 * math.pi * a.ringR - neck)
            local count = math.max(4, math.floor((run - neck) / link))
            local base = app.sprites:frameAt(seg, "segment", t)
            local nf = #ents[seg].anims.segment.quads
            for i = count, 0, -1 do
                local along = neck + i * link
                local ang = a.coilA - dir * along / math.max(1, a.ringR)
                local x, y = a.ringX + math.cos(ang) * a.ringR, a.ringY + math.sin(ang) * a.ringR
                local rot = ang + dir * math.pi / 2 + math.pi / 2     -- (its up toward the head, along the ring)
                local anim = (i == count) and "tail" or "segment"
                local sheet = (i == count) and tail or seg
                local fr = (anim == "tail") and 1 or ((base - 1 + i) % nf + 1)
                app.sprites:drawScaled(sheet, anim, fr, x, y, rot, kk, 1)
                local glow = ents[sheet].anims[anim].glow
                if glow then
                    love.graphics.setBlendMode("add")
                    app.sprites:drawScaled(sheet, glow, fr, x, y, rot, kk, fx.light.glow)
                    love.graphics.setBlendMode("alpha")
                end
            end
            return
        end
        -- Its body: segments trailing back round the ring from its head,
        -- thick near the head, banded amber.
        local n = math.max(10, math.floor(a.ringR * 4.4 / (3 * S)))
        local stepA = math.min(0.34, 3 * S / math.max(1, a.ringR))
        for i = 1, n do
            local ang = a.coilA - (a.coilDir or 1) * i * stepA
            local x, y = a.ringX + math.cos(ang) * a.ringR, a.ringY + math.sin(ang) * a.ringR
            local c = (i % 4 == 0) and AMBER or IVORY
            love.graphics.setColor(c[1], c[2], c[3], 0.95 * (1 - 0.6 * i / n))
            local sz = S * ((i < n * 0.6) and 3 or 2)
            love.graphics.rectangle("fill", fx.tellSnap(x - sz / 2), fx.tellSnap(y - sz / 2), sz, sz)
        end
    elseif s == "coildazed" then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.8)
        for i = 0, 2 do
            local ang = t * 4 + i * 2.1
            local S = Sprites.SCALE
            love.graphics.rectangle("fill", fx.tellSnap(a.cx + math.cos(ang) * 16 - S / 2), fx.tellSnap(a.cy - 18 + math.sin(ang) * 5 - S / 2), S, S)
        end
    end
end

-- A Shieldback's shell (game.lua Game.SHIELD), on the art-pixel grid: a
-- thick arc over its face, the way it turns, pale nacre with a teal rim that
-- flashes when a glob glances off it (fx.shellFlash). Interim, until its art
-- (art/QUEUE.md).
fx.shellFlash = setmetatable({}, { __mode = "k" })
function fx.drawShell(a, t)
    if app.sprites and app.sprites:has("shieldback", "cracked") then return end   -- (its shell, cracked or not, is in its art)
    if (a.shellOpen or 0) > 0 then                       -- (cracked open: a few shards, dim)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.35)
        fx.tellRing(a.cx, a.cy, math.max(a.w, a.h) * 0.78, 1, 3, 0, nil, a.face - Game.SHIELD.ARC, a.face + Game.SHIELD.ARC)
        return
    end
    if app.sprites and app.sprites:has("shieldback", "idle") then return end   -- (its shell is in its art now)
    local A = Game.SHIELD.ARC
    local chips = a.shellChips or 0
    local r = math.max(a.w, a.h) * 0.78
    local f = fx.shellFlash[a]
    local k = f and math.max(0, 1 - (t - f) / 0.18) or 0
    for layer = 0, 2 do
        local c = (layer == 1) and IVORY or { 0.31, 0.85, 1 }        -- (the bolts' cyan)
        local alpha = (layer == 1) and 1 or (0.7 + 0.3 * k)
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        -- (chipped: gaps open in it as it nears cracking)
        local crack = Game.shellCrack(a)
        local gap = (chips >= crack * 0.6) and 2 or ((chips >= crack * 0.3) and 1 or 0)
        fx.tellRing(a.cx, a.cy, r + layer * Sprites.SCALE, (gap > 0) and 3 or 1, gap, layer, nil, a.face - A, a.face + A)
    end
end

function fx.tellRing(cx, cy, rx, dash, gap, phase, ry, a0, a1)
    local S = Sprites.SCALE
    ry, a0, a1 = ry or rx, a0 or 0, a1 or 2 * math.pi
    local n = math.max(8, math.floor(math.abs(a1 - a0) * math.max(rx, ry) / S))
    local period = dash + gap
    phase = phase or 0
    for i = 0, n do
        if gap == 0 or (i + phase) % period < dash then
            local a = a0 + (a1 - a0) * i / n
            love.graphics.rectangle("fill", fx.tellSnap(cx + math.cos(a) * rx - S / 2), fx.tellSnap(cy + math.sin(a) * ry - S / 2), S, S)
        end
    end
end
-- A filled wedge from (cx, cy), angles a0 to a1, out to len.
function fx.tellWedge(cx, cy, a0, a1, len)
    local pts = { cx, cy }
    local n = 14
    for i = 0, n do
        local a = a0 + (a1 - a0) * i / n
        pts[#pts + 1] = cx + math.cos(a) * len
        pts[#pts + 1] = cy + math.sin(a) * len
    end
    love.graphics.polygon("fill", pts)
end
-- An effect sprite's frame (art/QUEUE.md job 18, hand-drawn): its body at
-- alpha, then its light added (its baked halo and its glow) at the depth's
-- light; k scales it, flipY mirrors it across its row. False without the art.
function fx.effectSprite(name, anim, frame, x, y, rot, k, alpha, flipY)
    if not (app.sprites and app.sprites:has(name, anim)) then return false end
    app.sprites:drawScaled(name, anim, frame, x, y, rot or 0, k or 1, alpha, false, flipY)
    local glow = anim .. "_glow"
    if app.sprites:has(name, glow) then
        love.graphics.setBlendMode("add")
        local L = fx.light
        if (k or 1) == 1 and not flipY then app.sprites:drawHalo(name, glow, frame, x, y, false, L.halo * (alpha or 1), rot) end
        app.sprites:drawScaled(name, glow, frame, x, y, rot or 0, k or 1, L.glow * (alpha or 1), false, flipY)
        love.graphics.setBlendMode("alpha")
    end
    return true
end
-- Direction chevrons (tell_chevron) from (x1, y1) toward (x2, y2), every gap
-- art pixels, crawling that way as the dashes do (still, with reduced
-- motion); tinted c (the art is neutral, so the tint multiplies). False
-- without the art.
function fx.tellChevrons(x1, y1, x2, y2, gap, t, c, alpha)
    if not (app.sprites and app.sprites:has("tell_chevron", "mark")) then return false end
    local S = Sprites.SCALE
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return true end
    local ux, uy = dx / len, dy / len
    local rot = math.atan2(dy, dx)
    local f = app.sprites:frameAt("tell_chevron", "mark", t)
    local off = app.settings.reducedMotion and 0 or (-fx.tellCrawl(t, 1) % gap) * S
    app.sprites.tint = c
    for d = off + gap * S / 2, len - S, gap * S do
        app.sprites:draw("tell_chevron", "mark", f, fx.tellSnap(x1 + ux * d), fx.tellSnap(y1 + uy * d), false, alpha, rot)
    end
    app.sprites.tint = nil
    return true
end
-- The same along an arc round (cx, cy) at radius r, from angle a0 to a1,
-- pointing the way it runs.
function fx.tellChevronArc(cx, cy, r, a0, a1, gap, t, c, alpha)
    if not (app.sprites and app.sprites:has("tell_chevron", "mark")) then return false end
    local S = Sprites.SCALE
    local span = math.abs(a1 - a0) * r
    local dir = (a1 >= a0) and 1 or -1
    local f = app.sprites:frameAt("tell_chevron", "mark", t)
    local off = app.settings.reducedMotion and 0 or (-fx.tellCrawl(t, 1) % gap) * S
    app.sprites.tint = c
    for d = off + gap * S / 2, span - S, gap * S do
        local a = a0 + dir * d / r
        app.sprites:draw("tell_chevron", "mark", f, fx.tellSnap(cx + math.cos(a) * r), fx.tellSnap(cy + math.sin(a) * r), false, alpha,
            a + dir * math.pi / 2)
    end
    app.sprites.tint = nil
    return true
end
fx.CHEVRON_GAP = 12                                  -- art px between direction chevrons

-- A crack: a jagged seam of art pixels w wide, centred on (cx, y), flickering.
function fx.tellCrack(cx, y, w, t)
    local S = Sprites.SCALE
    local n = math.floor(w / S)
    local flick = app.settings.reducedMotion and 0 or math.floor(t * 10)
    for i = 0, n do
        local h = ((i * 7 + flick) % 3 == 0) and 2 or 1
        love.graphics.rectangle("fill", fx.tellSnap(cx - w / 2 + i * S), fx.tellSnap(y) - h * S, S, h * S)
    end
end

function fx.drawAttackTells(state, a, t)
    local A = Attackers
    local E = fx.EMBER
    if a.type == "torchfin" and a.beamT and a.beamAim then
        -- High: the whole wedge it will sweep (centred on its aim, following
        -- you until it locks), filling as it charges; the edge it starts from
        -- bright, amber once locked; dashes running the way it will sweep.
        local Bm = A.BEAM
        local k = 1 - a.beamT / Bm.CHARGE
        local locked = a.beamT <= Bm.LOCK
        local half = (((a.form or 1) >= 2) and Bm.ADULT_SWEEP or Bm.SWEEP) / 2
        local dir = a.beamDir or 1
        local a0, a1 = a.beamAim - dir * half, a.beamAim + dir * half
        local len = Bm.LEN
        local edge, fill = fx.tellAlpha("high", k, a.beamT, t)
        love.graphics.setColor(E[1], E[2], E[3], fill)
        fx.tellWedge(a.cx, a.cy, a0, a1, len)
        local c = locked and AMBER or E
        love.graphics.setColor(c[1], c[2], c[3], edge)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a0) * len, a.cy + math.sin(a0) * len, 1, 0, 0)          -- where it starts
        love.graphics.setColor(E[1], E[2], E[3], edge * 0.6)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a1) * len, a.cy + math.sin(a1) * len, 2, 3, 0)          -- where it ends
        love.graphics.setColor(c[1], c[2], c[3], edge * 0.8)
        fx.tellLine(a.cx, a.cy, a.cx + math.cos(a.beamAim) * len, a.cy + math.sin(a.beamAim) * len, 1, 3, 0)   -- through you
        -- The sweep's way: chevrons along two arcs, from start to end
        -- (without the art, dashes crawling along them).
        local crawl = fx.tellCrawl(t, 1)
        love.graphics.setColor(c[1], c[2], c[3], edge)
        for _, r in ipairs({ 150, 330 }) do
            if not fx.tellChevronArc(a.cx, a.cy, r, a0, a1, fx.CHEVRON_GAP, t, c, edge) then
                love.graphics.setColor(c[1], c[2], c[3], edge)
                if dir > 0 then fx.tellRing(a.cx, a.cy, r, 2, 3, crawl, nil, a0, a1)
                else fx.tellRing(a.cx, a.cy, r, 2, 3, crawl, nil, a1, a0) end
            end
        end
    elseif a.type == "torchfin" and a.sweep and a.beamAng then
        -- The beam, and the rest of its sweep still to come, faintly.
        local sw = a.sweep
        love.graphics.setColor(E[1], E[2], E[3], 0.12)
        fx.tellWedge(a.cx, a.cy, a.beamAng, sw.a1, A.BEAM.LEN)
        local w = A.BEAM.WIDTH
        if app.sprites and app.sprites:has("torchfin_beam", "segment") then
            -- The beam in pixels (torchfin_beam): its muzzle at the fish,
            -- segments end to end out to its length, every other one flipped
            -- across the beam so the pour never repeats.
            local S = Sprites.SCALE
            local tile = 16 * S
            local ux, uy = math.cos(a.beamAng), math.sin(a.beamAng)
            local fr = app.sprites:frameAt("torchfin_beam", "segment", t)
            local i = 0
            for d = tile, A.BEAM.LEN, tile do
                i = i + 1
                fx.effectSprite("torchfin_beam", "segment", fr, a.cx + ux * d, a.cy + uy * d, a.beamAng, 1, 0.85, i % 2 == 0)
            end
            fx.effectSprite("torchfin_beam", "muzzle", app.sprites:frameAt("torchfin_beam", "muzzle", t), a.cx, a.cy, a.beamAng, 1, 1)
        else
            love.graphics.push()
            love.graphics.translate(a.cx, a.cy)
            love.graphics.rotate(a.beamAng)
            love.graphics.setColor(E[1], E[2], E[3], 0.25)
            love.graphics.rectangle("fill", 0, -w, A.BEAM.LEN, w * 2)
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.85)
            love.graphics.rectangle("fill", 0, -w / 2, A.BEAM.LEN, w)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.95)
            love.graphics.rectangle("fill", 0, -w / 6, A.BEAM.LEN, w / 3)
            love.graphics.pop()
        end
    elseif a.type == "pulsejelly" and a.pulseT then
        -- Low: a ring closing on the jelly as it swells.
        local k = 1 - a.pulseT / A.PULSE.WINDUP
        local edge = fx.tellAlpha("low", k, a.pulseT, t)
        love.graphics.setColor(0.78, 0.56, 1, edge)
        fx.tellRing(a.cx, a.cy, a.w * (2.2 - 1.4 * k), 2, 1, 0)
    elseif a.type == "shadowfin" and a.state == "lurking" and a.spotX then
        -- Medium: its shadow on you, growing; ringed once it holds, filled
        -- with ember in its last half second.
        local k = 1 - a.tell / a.tellTotal
        local rx = 34 * (0.4 + 0.6 * k)
        -- (Its shadow: the ray's shape sharpening as it rises, shadowfin_shadow;
        -- an ellipse without the art.)
        if not fx.effectSprite("shadowfin_shadow", "grow", math.min(4, 1 + math.floor(4 * k)), a.spotX, a.spotY, 0, 1, 0.3 + 0.4 * k) then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.3 + 0.4 * k)
            love.graphics.ellipse("fill", a.spotX, a.spotY, rx, rx * 0.62)
        end
        if a.tellTotal - a.tell >= A.AMBUSH.TRACK then
            local edge, fill = fx.tellAlpha("medium", k, a.tell, t)
            if fill > 0 then
                love.graphics.setColor(E[1], E[2], E[3], fill)
                love.graphics.ellipse("fill", a.spotX, a.spotY, rx + 4, rx * 0.62 + 3)
            end
            love.graphics.setColor(E[1], E[2], E[3], edge)
            fx.tellRing(a.spotX, a.spotY, rx + 4, 2, 1, 0, rx * 0.62 + 3)
        end
    elseif a.type == "bellshell" and a.state ~= "warping" then
        -- Its ward (not an attack): a faint dotted ring, no fill, so it never
        -- competes with a warning.
        love.graphics.setColor(0.7, 0.85, 1, 0.3 + 0.08 * math.sin(t * 3))
        fx.tellRing(a.cx, a.cy, A.WARD.RADIUS, 1, 2, 0)
    elseif a.type == "brooder" and a.swellT then
        local k = 1 - a.swellT / A.BROOD.SWELL
        love.graphics.setColor(0.55, 1, 0.6, fx.tellAlpha("low", k, a.swellT, t))
        fx.tellRing(a.cx, a.cy, a.w * (1.8 - 1.0 * k), 2, 1, 0)
    elseif a.type == "pilferer" and (a.loot or 0) > 0 then
        -- Carrying meat: catch it.
        for k = 1, math.min(3, a.loot) do
            love.graphics.setColor(0.85, 0.25, 0.25, 1)
            love.graphics.circle("fill", a.cx - 8 + (k - 1) * 8, a.cy + a.h / 2 + 4, 3, 8)
        end
        love.graphics.setColor(E[1], E[2], E[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.circle("line", a.cx, a.cy, a.w * 0.9, 20)
    elseif a.state == "sweepwind" then
        -- Medium: the lane it will sweep, across the water at its height,
        -- once a row (its fish share it); dashes running the way it comes.
        local key = math.floor(a.cy / 8)
        local seen = fx.laneSeen
        if seen and seen[key] then return end
        if seen then seen[key] = true end
        local W = state.world
        local left = a.sweepT or 0
        local edge, fill = fx.tellAlpha("medium", 1 - left / A.SWEEP.WINDUP, left, t)
        local y0, y1 = a.cy - a.h / 2, a.cy + a.h / 2
        if fill > 0 then
            love.graphics.setColor(E[1], E[2], E[3], fill)
            fx.tellRect(W.left, y0, W.right - W.left, a.h)
        end
        local dir = (a.slot and a.slot.zone == "left") and 1 or -1
        -- (Its way: chevrons along the lane, the way it comes.)
        local xa, xb = (dir > 0) and W.left or W.right, (dir > 0) and W.right or W.left
        local chev = fx.tellChevrons(xa, a.cy, xb, a.cy, fx.CHEVRON_GAP, t, E, edge)
        local crawl = chev and 0 or fx.tellCrawl(t, dir)
        love.graphics.setColor(E[1], E[2], E[3], edge)
        fx.tellLine(W.left, y0, W.right, y0, 3, 2, crawl)
        fx.tellLine(W.left, y1, W.right, y1, 3, 2, crawl)
    end
end

-- Bombardier sacs: the ring where each will land, and the sac on its arc.
function fx.drawLobs(state)
    local L = Attackers.LOB
    for _, l in ipairs(state.lobs or {}) do
        -- Low (the warning language, 2026-12-04: step out of it): where it
        -- lands, outlined; filled only while its fuse burns.
        local total = L.FLIGHT + L.FUSE
        local k = math.min(1, l.t / total)
        local E = fx.EMBER
        local edge = fx.tellAlpha("low", k, total - l.t, now())
        if l.t >= L.FLIGHT then
            love.graphics.setColor(E[1], E[2], E[3], 0.22 * flashing(total - l.t, now()))
            love.graphics.circle("fill", l.x1, l.y1, l.r, 32)
        end
        love.graphics.setColor(E[1], E[2], E[3], edge)
        fx.tellRing(l.x1, l.y1, l.r, 2, 2, 0)
        local x, y, h = Attackers.lobPos(l)
        if h > 0.5 then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.35)
            love.graphics.ellipse("fill", x, y, 7, 4)
        end
        -- The sac: a lit shot (a magenta glow, an ember rim), never a lump
        -- of meat (research/projectile-clarity.md R4); bombardier_sac's, or
        -- vector circles without the art.
        local art = app.sprites and app.sprites:has("bombardier_sac", "fly")
        love.graphics.setBlendMode(ui.splitBlend())
        love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.6)
        love.graphics.draw(fx.glowTex(), x, y - h, 0, 40 / 32, 40 / 32, 16, 16)
        love.graphics.setBlendMode("alpha")
        if art then
            fx.effectSprite("bombardier_sac", "fly", app.sprites:frameAt("bombardier_sac", "fly", l.t), x, y - h, 0, 1, 1)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
            love.graphics.circle("fill", x, y - h, 10, 14)
            love.graphics.setColor(E[1], E[2], E[3], 1)
            love.graphics.circle("fill", x, y - h, 8, 12)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 1)
            love.graphics.circle("fill", x - 1, y - h - 1, 4, 10)
        end
    end
end

local function drawTelegraphs(state)
    local t = now()
    fx.laneSeen = {}                                  -- (a flank sweep's lane: once a row)
    fx.drawLobs(state)
    -- A sweeping column's wall (tell_column, art job 45; fx_events.lua
    -- `sweepwarn`): from the formation's top to the creature's floor for
    -- Swarm.COLUMNS.WARN s, until the column starts across, its chevrons
    -- the way it will cross.
    local cw = fx.columnWarns
    if cw and #cw > 0 then
        local W, art = state.world, app.sprites and app.sprites:has("tell_column", "wall")
        for i = #cw, 1, -1 do
            local c = cw[i]
            local age = t - c.t0
            if age < 0 or age > Swarm.COLUMNS.WARN then
                table.remove(cw, i)
            elseif art and W then
                local w = app.sprites.entities.tell_column.w * Sprites.SCALE
                local top, bottom = W.formationTop, W.zoneBottom
                love.graphics.push()
                love.graphics.translate(c.x, 0)
                if c.flip then love.graphics.scale(-1, 1) end
                app.sprites:drawNineSlice("tell_column", "wall", -w / 2, top, w, bottom - top, 0.85,
                    app.sprites:frameAt("tell_column", "wall", t))
                love.graphics.pop()
            end
        end
    end
    for _, a in ipairs(state.aliens or {}) do
        fx.drawNewTells(state, a, t)
        if a.charge and a.aimX then
            local dx, dy = a.aimX - a.cx, a.aimY - a.cy
            local len = math.sqrt(dx * dx + dy * dy)
            if len > 1 then
                dx, dy = dx / len, dy / len
                local k = 1 - a.charge / (a.chargeTotal or Game.SNIPER_CHARGE)
                local alpha = (0.3 + 0.6 * k) * flashing(a.charge, t)   -- (its last half second flashes)
                -- An elder's fan draws all three lines.
                local angles = a.fan and { 0, -math.rad(12), math.rad(12) } or { 0 }
                for _, ang in ipairs(angles) do
                    local c, sn = math.cos(ang), math.sin(ang)
                    local ux, uy = dx * c - dy * sn, dx * sn + dy * c
                    if app.sprites then
                        local rot = math.atan2(-ux, uy)     -- the tile's long axis points south
                        -- (A volley's line the softer tell_volley, art job 45.)
                        local tile = (a.volley and app.sprites:has("tell_volley", "pulse")) and "tell_volley" or "sniper_telegraph"
                        local frame = app.sprites:frameAt(tile, "pulse", t)
                        -- (Sprites:draw's turned path written out for the
                        -- line's 94 tiles: one look-up and one colour; W79.)
                        local e, S = app.sprites.entities[tile], Sprites.SCALE
                        local quads = e.anims.pulse.quads
                        local quad, img, ax, ay = quads[frame] or quads[1], e.image, e.ax, e.ay
                        local tint = app.sprites.tint
                        if tint then love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
                        else love.graphics.setColor(1, 1, 1, alpha) end
                        for d = 30, 1150, 12 do
                            if rot ~= 0 then
                                love.graphics.draw(img, quad, math.floor(a.cx + ux * d - ax * S + 0.5) + ax * S,
                                    math.floor(a.cy + uy * d - ay * S + 0.5) + ay * S, rot, S, S, ax, ay)
                            else
                                app.sprites:draw(tile, "pulse", frame, a.cx + ux * d, a.cy + uy * d, false, alpha, rot)
                            end
                        end
                    else
                        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], alpha)
                        love.graphics.line(a.cx, a.cy, a.cx + ux * 1150, a.cy + uy * 1150)
                    end
                end
            end
        end
    end
end

return {
    drawTelegraphs = drawTelegraphs,
    drawShadows = drawShadows,
    drawAliens = drawAliens,
}
