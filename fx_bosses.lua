-- Reef Reaper -- the bosses as drawn: each boss's parts and poses, its
-- lights, crackle and strobe, its hazards and lanes, its marks, and the
-- champion's and boss's bars and shell pips. Split from main.lua
-- (2026-12-05); its functions fill app.fx.

local Say = require("say")
local app = require("app")
local Boss = require("boss")
local Lang = require("lang")
local Sprites = require("sprites")
local Effects = require("effects")
local Champions = require("champions")
local Game = require("game")
local Util = require("util")
local VIEW_W, VIEW_H, HUD_H, VOID, IVORY = app.VIEW_W, app.VIEW_H, app.HUD_H, app.VOID, app.IVORY
local MINT, CORAL, AMBER, VIOLET, tint, now = app.MINT, app.CORAL, app.AMBER, app.VIOLET, app.tint, app.now
local fx, ui, fonts = app.fx, app.ui, app.fonts
local hex = Util.hex

-- A boss part's animation and frame: its stub once broken, its tell while
-- telegraphing, damaged below half HP, else idle. Each part keeps its own
-- clock (offset by its slot) so the parts move out of step.
function fx.bossPose(b, part, t, slot)
    local name, base = b.def.art, part.art
    if part.dead then
        local stub = base .. "_stub"
        if app.sprites:has(name, stub) then return stub, 1 end
        return nil
    end
    if part.tell and app.sprites:has(name, base .. "_tell") then
        return base .. "_tell", (app.sprites:frameAt(name, base .. "_tell", part.tellT))
    end
    local anim = (part.hp < part.max * 0.5 and app.sprites:has(name, base .. "_damaged")) and (base .. "_damaged")
        or (base .. "_idle")
    return anim, (app.sprites:frameAt(name, anim, t + slot * 0.37))
end

fx.bossAnims, fx.bossFrames = {}, {}          -- per draw slot, reused each frame

-- A charge's lane (boss.lua, jelly.lua): a band from the boss to where the
-- creature was, brightening through the tell (steady once it locks: the
-- dash's cue), chevrons running down it toward the end.
function fx.drawBossLane(b, t)
    local L = b.lane
    local dx, dy = L.x1 - L.x0, L.y1 - L.y0
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    local ux, uy = dx / len, dy / len
    local nx, ny = -uy * L.w / 2, ux * L.w / 2
    local lu = b.lunge or b.move
    local k = (lu and lu.stage == "tell" and lu.tell) and math.min(1, lu.t / math.max(lu.tell, 0.01)) or 1
    if L.locked then k = 1 end
    local pulse = app.settings.reducedMotion and 0.5 or (0.5 + 0.5 * math.sin(t * 14))
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], (0.08 + 0.1 * k) * (0.7 + 0.3 * pulse))
    love.graphics.polygon("fill", L.x0 + nx, L.y0 + ny, L.x1 + nx, L.y1 + ny, L.x1 - nx, L.y1 - ny, L.x0 - nx, L.y0 - ny)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.35 + 0.4 * k)
    love.graphics.setLineWidth(2)
    love.graphics.line(L.x0 + nx, L.y0 + ny, L.x1 + nx, L.y1 + ny)
    love.graphics.line(L.x0 - nx, L.y0 - ny, L.x1 - nx, L.y1 - ny)
    local step, run = 46, app.settings.reducedMotion and 0 or (t * 120) % 46
    for d = run, len - 10, step do
        local px, py = L.x0 + ux * d, L.y0 + uy * d
        local cw = L.w * 0.22
        love.graphics.line(px - uy * cw - ux * 10, py + ux * cw - uy * 10, px, py, px + uy * cw - ux * 10, py - ux * cw - uy * 10)
    end
    love.graphics.setLineWidth(1)
end

-- The giant jellyfish (jelly.lua). Its tentacles: flowing chains drawn as
-- the small jellies' are (one mesh), in its art's violet, a wave of colour
-- running down them and coral photophores chasing it. Only what crackles
-- hurts (the owner, 2026-12-01): their tips crackle, ivory sparks in a
-- magenta halo (the colour of hostile fire), flaring as a lash tells; the
-- overcharge's light runs down them, then they crackle root to tip. Its bell
-- (the art, or a drawn stand-in) glows and strobes with the music (fx.light;
-- the owner: "it needs to be glowing and strobing more with color").
fx.JELLY = { body = hex("#123A4A"), rim = hex("#4FD8FF"), canal = hex("#1FA0E6"), core = hex("#FFB35C"),
    lit = hex("#FF5FE0"), lethal = hex("#FFC4CC"), tent = hex("#5A3FB0"), tentDark = hex("#2C2466"),
    bead = hex("#FF847C"), spark = hex("#EDF0DF") }
fx.HALO4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
fx.jellyTint = { { 1, 1, 1 }, { 1, 1, 1 } }

-- How loud the jellyfish's crackle is (Sound.loop "crackle"): its live
-- stretches, louder the nearer one is to the creature; loud all round while
-- it is overcharged. 0 with no jellyfish.
function fx.crackleLevel(state)
    local b = state and state.boss
    if b and not b.tents and b.def and b.def.rig and b.parts and state.player and state.mode == "playing"
        and (b.entering or 0) <= 0 then
        -- the eel's jaw, the squid's limbs: louder as a lethal stretch nears
        local p = state.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local best, lit = math.huge, false
        for _, z in ipairs(fx.bossLethal(b)) do
            local d = (z.x1 - px) ^ 2 + (z.y1 - py) ^ 2
            if d < best then best = d end
            lit = lit or z.lit
        end
        if not lit then return 0 end
        local near = math.max(0, 1 - math.sqrt(best) / 260)
        return math.max(0.7 * near * near, 0.25)
    end
    if not (b and b.tents and state.player and state.mode == "playing") or (b.entering or 0) > 0 then return 0 end
    local Jelly = require("jelly")
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local best = math.huge
    for _, tt in ipairs(b.tents) do
        local from = Jelly.liveFrom(b, tt)
        if from then
            for i = from, tt.n, 3 do
                local d = (tt.x[i] - px) ^ 2 + (tt.y[i] - py) ^ 2
                if d < best then best = d end
            end
        end
    end
    local near = math.max(0, 1 - math.sqrt(best) / 260)
    return math.max(0.7 * near * near, b.live and 0.6 or 0, 0.08)
end

-- The crackle on the other bosses (the owner: "some kind of consistent
-- visual cue for where bosses do and don't do damage"): the jellyfish's own
-- arcs (fx.drawJellyCrackle) along whatever kills: the eel's jaw, its outer
-- stretch, while it swings (faint through the tell); the squid's arms and
-- club while they strike. Each stretch: from (x0, y0) to (x1, y1).
function fx.bossLethal(b)
    local out = {}
    local rig = b.def and b.def.rig
    if rig == "eel" and not b.parts.jaw.dead then
        local Eel = b.rig                                   -- (the eel's, or the gulper's: Boss.GULPER)
        local m = b.move
        local tell = b.parts.jaw.tell
        if b.jawArmed or tell then
            local hx, hy, a, L = Eel.jaw(b)
            local f = 1 - Eel.T.jaw.lethal
            out[#out + 1] = { x0 = hx + math.cos(a) * L * f, y0 = hy + math.sin(a) * L * f,
                x1 = hx + math.cos(a) * L, y1 = hy + math.sin(a) * L, lit = b.jawArmed }
        end
    elseif rig == "squid" then
        for _, p in ipairs(b.list) do
            local c = p.chain
            if c and p.armed and not p.dead then
                -- a tentacle kills along its club (its last third), an arm all along
                local from = p.tentacle and math.max(1, math.floor(c.n * 0.66)) or 1
                for i = from, c.n - 1 do
                    out[#out + 1] = { x0 = c.x[i], y0 = c.y[i], x1 = c.x[i + 1], y1 = c.y[i + 1], lit = true }
                end
            end
        end
    end
    return out
end

function fx.drawBossCrackle(b, t)
    if not (b and b.def and b.parts) or (b.entering or 0) > 0 then return end
    local L = fx.bossLethal(b)
    if #L == 0 then return end
    local J, G = fx.JELLY, fx.SHOT_GLOW
    local calm = app.settings.reducedMotion
    local seed = calm and 0 or math.floor(t * (app.settings.reduceFlash and 6 or 18))
    local pack, quad, hash = fx.packColor, fx.tentQuad, fx.hash01
    local halo = pack(G[1], G[2], G[3], 0.5)
    local dim = pack(G[1], G[2], G[3], 0.25)
    local core = pack(J.spark[1], J.spark[2], J.spark[3], 0.95)
    local k = b.k or 1
    local floor = math.floor
    fx.tentBegin()
    for j, z in ipairs(L) do
        local dx, dy = z.x1 - z.x0, z.y1 - z.y0
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 1 then
            local nx, ny = -dy / len, dx / len
            local steps = math.max(2, floor(len / 14))
            local bow = (z.lit and 12 or 6) * k
            local px, py = floor(z.x0), floor(z.y0)
            for s = 1, steps do
                local u = s / steps
                local h0 = j * 131 + s * 7 + seed * 17
                local off = (s < steps) and (hash(h0) - 0.5) * bow or 0
                local qx, qy = floor(z.x0 + dx * u + nx * off), floor(z.y0 + dy * u + ny * off)
                if z.lit then
                    quad(px, py, qx, qy, 2.5 * k, halo)
                    quad(px, py, qx, qy, 0.9 * k, core)
                elseif hash(h0 + 5) < 0.5 then
                    quad(px, py, qx, qy, 1.6 * k, dim)
                end
                px, py = qx, qy
            end
            if z.lit then                                  -- sparks off the end
                for s = 1, 2 do
                    local h0 = j * 53 + s * 11 + seed * 29
                    local a = hash(h0) * 2 * math.pi
                    local r = (6 + 10 * hash(h0 + 3)) * k
                    quad(floor(z.x1), floor(z.y1), floor(z.x1 + math.cos(a) * r), floor(z.y1 + math.sin(a) * r), 0.9 * k, core)
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- Where a sound sits left to right (-1..1) for a point in the water.
function fx.panX(x)
    local W = app.game and app.game.world
    local w = (W and W.w) or 1280
    return math.max(-1, math.min(1, (x or w / 2) / w * 2 - 1))
end

-- The low-health heartbeat's level (research/sound-design.md: a slow
-- thud-thud under the mix): loud at critical health, soft below half,
-- silent otherwise (clarity.lua Clarity.low).
function fx.heartLevel(state)
    if not (state and state.mode == "playing" and state.stats) then return 0 end
    local low = require("clarity").low(state.hp, state.stats.hpMax)
    if low >= 2 then return 0.75 end
    if low == 1 then return 0.3 end
    return 0
end

-- A pseudo-random 0..1 from a whole number (the crackle's kinks: the same
-- for a frame, new the next).
function fx.hash01(n)
    local x = math.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end

-- How strongly the music's light swings things (reduced motion and reduced
-- flashes, less).
function fx.strobeK()
    return app.settings.reducedMotion and 0.25 or (app.settings.reduceFlash and 0.45 or 1)
end

-- A fast flicker's share (the currents' 6 Hz glow pulse): none with reduced
-- flashes or reduced motion (2026-12-05, overnight: a 1.0 accessibility check).
function fx.flickerK()
    return (app.settings.reducedMotion or app.settings.reduceFlash) and 0 or 1
end

function fx.drawJelly(state, ox, oy, alpha)
    local b = state.boss
    local T = require("jelly").T
    local t = now()
    if ox then                                                  -- (its seabed shadow)
        local x, y, w, h = Boss.box(b, b.parts.bell)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", x + w / 2 + ox, y + h / 2 + oy, w / 2, h / 2)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.bell.w * b.S * 0.95)
    love.graphics.setBlendMode("alpha")
    fx.drawJellyTentacles(b, t)
    if app.sprites and app.sprites.entities.boss_jelly_bell then fx.drawJellyBellArt(b, t) else fx.drawJellyBellStandIn(b, t) end
    fx.drawJellyCrackle(b, t)
end

-- The tentacles: their bodies, then their light added (lightOnly: the light
-- alone, over the dark).
function fx.drawJellyTentacles(b, t, lightOnly)
    local Jelly = require("jelly")
    local J, n = fx.JELLY, Jelly.T.tent.n
    local L, k = fx.light, fx.strobeK()
    local pack, quad = fx.packColor, fx.tentQuad
    local G = fx.SHOT_GLOW
    if not lightOnly then
        fx.tentBegin()
        for _, tt in ipairs(b.tents) do
            local X, Y = tt.x, tt.y
            local dim = (tt.state == "limp") and 0.6 or 1
            for i = 2, n do
                local f = (i - 2) / (n - 2)
                local c = (f < 0.6) and J.tent or J.tentDark
                quad(X[i - 1], Y[i - 1], X[i], Y[i], (4.5 - 2.6 * f) * b.k, pack(c[1] * dim, c[2] * dim, c[3] * dim, 0.92))
            end
        end
        fx.tentFlush()
    end
    fx.tentBegin()
    local charge = b.charge or 0
    for _, tt in ipairs(b.tents) do
        local X, Y = tt.x, tt.y
        local from = Jelly.liveFrom(b, tt)
        local limp = tt.state == "limp"
        local flare = (tt.lit and 1 or 0) + 0.6 * (tt.charge or 0)   -- a lash's or grab's tip, telling
        -- (coiling, its charge held in: the tip glows, building, no crackle)
        local gather = (not from and tt.state == "coil") and (tt.charge or 0) or nil
        local tip = Jelly.tipFrom()
        for i = 2, n do
            local f = (i - 2) / (n - 2)
            local x1, y1, x2, y2 = X[i - 1], Y[i - 1], X[i], Y[i]
            if from and i > from then
                -- crackling: a magenta halo, an ivory core
                local flick = app.settings.reducedMotion and 0.85 or (0.65 + 0.35 * math.sin(t * 47 + i * 2.3 + tt.j))
                local a = math.min(1, (0.75 + 0.25 * flare) * flick)
                quad(x1, y1, x2, y2, (5 + 3 * flare) * b.k, pack(G[1], G[2], G[3], 0.42 * a))
                quad(x1, y1, x2, y2, (1.2 + 0.8 * flare) * b.k, pack(J.spark[1], J.spark[2], J.spark[3], a))
            elseif gather and i > tip then
                quad(x1, y1, x2, y2, (3 + 5 * gather) * b.k, pack(G[1], G[2], G[3], 0.2 + 0.45 * gather))
            elseif charge > 0 and f <= charge then
                -- the overcharge's light, run down so far, brightest at its front
                local front = math.max(0, 1 - (charge - f) * 6)
                quad(x1, y1, x2, y2, (2 + 4 * front) * b.k, pack(G[1], G[2], G[3], 0.25 + 0.35 * front))
                quad(x1, y1, x2, y2, (1 + 1.5 * front) * b.k, pack(J.spark[1], J.spark[2], J.spark[3], 0.4 + 0.6 * front))
            elseif not limp then
                -- a wave of colour running root to tip, the hue walking round with the beat
                local wave = 0.5 + 0.5 * math.sin(t * 5 - i * 0.35 + tt.j)
                local r, g, bb = fx.hostileRainbow(L.hue + f * 0.35 - t * 0.12)
                local a = math.min(1, (0.2 + 0.4 * wave * (0.4 + 0.6 * L.beat * k)) * (1 - 0.3 * f))
                quad(x1, y1, x2, y2, 1.5 * b.k, pack(r, g, bb, a))
                if i % 5 == 0 then                              -- a coral photophore
                    local ba = math.min(1, 0.35 + 0.65 * math.max(0, math.sin(t * 6 - i * 0.5)) * (0.5 + 0.5 * L.beat * k))
                    quad(x2, y2 - 2 * b.k, x2, y2 + 2 * b.k, 2 * b.k, pack(J.bead[1], J.bead[2], J.bead[3], ba))
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- The crackle: kinked arcs leaping along each crackling stretch (new kinks
-- many times a second; still with reduced motion), sparks off the tips, and
-- round the bell as it jets. Pixel-snapped.
function fx.drawJellyCrackle(b, t)
    local Jelly = require("jelly")
    local n = Jelly.T.tent.n
    local J, G = fx.JELLY, fx.SHOT_GLOW
    local calm = app.settings.reducedMotion
    local seed = calm and 0 or math.floor(t * (app.settings.reduceFlash and 6 or 18))
    local pack, quad, hash = fx.packColor, fx.tentQuad, fx.hash01
    local halo = pack(G[1], G[2], G[3], 0.5)
    local core = pack(J.spark[1], J.spark[2], J.spark[3], 0.95)
    local floor = math.floor
    local function arc(x0, y0, x3, y3, h0, bow)
        local dx, dy = x3 - x0, y3 - y0
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1 then return end
        local nx, ny = -dy / len, dx / len
        local px, py = floor(x0), floor(y0)
        for s = 1, 3 do
            local u = s / 3
            local off = (s < 3) and (hash(h0 + s) - 0.5) * bow or 0
            local qx, qy = floor(x0 + dx * u + nx * off), floor(y0 + dy * u + ny * off)
            quad(px, py, qx, qy, 2.5 * b.k, halo)
            quad(px, py, qx, qy, 0.9 * b.k, core)
            px, py = qx, qy
        end
    end
    fx.tentBegin()
    for _, tt in ipairs(b.tents) do
        local from = Jelly.liveFrom(b, tt)
        if from then
            local X, Y = tt.x, tt.y
            local step = b.live and 6 or 3
            for i = from + (seed + tt.j) % step, n - 3, step do
                local h0 = i * 7 + tt.j * 131 + seed * 17
                if hash(h0) < (tt.lit and 0.9 or 0.6) then
                    arc(X[i], Y[i], X[i + 3], Y[i + 3], h0, (10 + (tt.lit and 8 or 0)) * b.k)
                end
            end
            -- sparks off the tip
            for s = 1, (tt.lit and 4 or 2) do
                local h0 = tt.j * 53 + s * 11 + seed * 29
                local a = hash(h0) * 2 * math.pi
                local r = (6 + 10 * hash(h0 + 3)) * b.k
                arc(X[n], Y[n], X[n] + math.cos(a) * r, Y[n] + math.sin(a) * r, h0, 4 * b.k)
            end
        end
    end
    local m = b.move
    if m and m.kind == "jet" and m.stage == "go" then
        local x, y, w, h = Boss.box(b, b.parts.bell)
        for s = 1, 7 do
            local h0 = s * 37 + seed * 13
            local a1, a2 = hash(h0) * 2 * math.pi, hash(h0 + 1) * 2 * math.pi
            arc(x + w / 2 + math.cos(a1) * w / 2, y + h / 2 + math.sin(a1) * h / 2,
                x + w / 2 + math.cos(a2) * w / 2, y + h / 2 + math.sin(a2) * h / 2, h0, 18 * b.k)
        end
    end
    -- The curtain: the tips' crackle, wall to wall but its gap (two
    -- strands, the same cue as a live tip).
    local z = m and m.kind == "curtain" and m.wall
    if z then
        local W = app.game and app.game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        local g0, g1 = z.gapY - z.gap / 2, z.gapY + z.gap / 2
        for strand = 0, 1 do
            for y = top, bottom - 20, 20 do
                if y + 20 < g0 or y > g1 then
                    local h0 = floor(y) * 3 + strand * 977 + seed * 19
                    local x0 = z.x + (hash(h0) - 0.5) * z.thick
                    local x1 = z.x + (hash(h0 + 20 * 3) - 0.5) * z.thick
                    arc(x0, y, x1, y + 20, h0, z.thick * 0.6)
                end
            end
        end
    end
    love.graphics.setBlendMode("add")
    fx.tentFlush()
    love.graphics.setBlendMode("alpha")
end

-- The bell drawn in code (until the art loads): a dome, radial canals, the
-- core (burning amber while open) and the rim's photophores.
function fx.drawJellyBellStandIn(b, t)
    local J = fx.JELLY
    local bell = b.parts.bell
    local x, y, w, h = Boss.box(b, bell)
    local cx, cy = x + w / 2, y + h * 0.42
    local sq = b.squeeze or 0
    local rx, ry = w / 2 * (1 - 0.12 * sq), h * 0.5 * (1 + 0.08 * sq)
    local L = fx.light
    love.graphics.setColor(J.body[1], J.body[2], J.body[3], 0.82)
    love.graphics.arc("fill", "pie", cx, cy, rx, ry > 0 and -math.pi or 0, 0, 40)
    love.graphics.ellipse("fill", cx, cy, rx, ry * 0.22)
    love.graphics.setColor(J.canal[1], J.canal[2], J.canal[3], 0.35 + 0.25 * L.body)
    love.graphics.setLineWidth(2)
    for k = 1, 9 do
        local a = math.pi + k / 10 * math.pi
        love.graphics.line(cx, cy - ry * 0.15, cx + math.cos(a) * rx * 0.92, cy + math.sin(a) * ry * 0.92)
    end
    love.graphics.setLineWidth(1)
    local open = require("jelly").isOpen(b)
    local cc = open and J.core or J.canal
    love.graphics.setColor(cc[1], cc[2], cc[3], open and (0.65 + 0.35 * math.sin(t * 10)) or 0.45)
    love.graphics.circle("fill", cx, cy - ry * 0.35, rx * 0.2, 24)
    love.graphics.setBlendMode("add")
    for k = 0, 23 do
        local a = math.pi + (k + 0.5) / 24 * math.pi
        local px, py = cx + math.cos(a) * rx, cy + math.sin(a) * ry
        local r, g, bb = fx.hostileRainbow(L.hue + k / 24 + t * 0.15)
        love.graphics.setColor(r, g, bb, 0.35 + 0.65 * L.beat * ((k + math.floor(t * 8)) % 3 == 0 and 1 or 0.4))
        love.graphics.rectangle("fill", math.floor(px) - 3, math.floor(py) - 3, 6, 6)
    end
    love.graphics.setBlendMode("alpha")
    if bell.flash then
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.arc("fill", "pie", cx, cy, rx, -math.pi, 0, 40)
    end
end

-- The gulping eel (eel.lua), drawn in code until its art (art/QUEUE.md job
-- 2): its body coils off to its side, the tail lure glowing (flashing as it
-- tells, dark through the gulp), the head with its skull plate and maw (the
-- maw burning amber when open), and the jaw, the oar, its lethal outer
-- stretch lit magenta through a tell and ember while it swings.
fx.EEL = { body = hex("#173B3A"), belly = hex("#2C6B5E"), canal = hex("#4FD8FF"), plate = hex("#3A3550"),
    maw = hex("#0B0E16"), core = hex("#FFB35C"), lure = hex("#FF5FE0"), tooth = hex("#EDF0DF") }
-- The eel's hand-drawn pieces (art/QUEUE.md job 2; STYLE.md "Eel boss"):
-- the body's links turned along its chain (their backs kept up), the coils
-- armoured, the tail thin; the lure at the tail; the head (its pose by the
-- move: rearing for the slam, gaping for the gulp, the throat bulging,
-- stunned, plateless once the plate breaks); the jaw from its hinge (lit
-- through its tell, swinging, lodged). Each piece's glow added over it at
-- the music's light; a hit flashes it ivory.
function fx.eelArt()
    local E = app.sprites and app.sprites.entities
    return E and E.boss_eel_head and E.boss_eel_jaw and E.boss_eel_body and E.boss_eel_lure and true or false
end

function fx.drawEelArt(b, t, glowOnly)
    local Eel = require("eel")
    local T = Eel.T
    local P = b.parts
    local face = -b.side
    local k = b.k
    local L = fx.light
    local px = Sprites.SCALE * k
    -- (glowOnly: over the dark, each piece shows dimly in its own light, a
    -- dangerous one, strong, near full)
    local function piece(name, anim, frame, x, y, rot, fX, fY, flash, strong)
        app.sprites:drawScaled(name, anim, frame, x, y, rot, k, glowOnly and (strong and 0.85 or 0.4) or 1, fX, fY)
        if app.sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            app.sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, k, math.min(1, L.glow * (glowOnly and 1.4 or 1.1)), fX, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            app.sprites.tint = IVORY
            app.sprites:drawScaled(name, anim, frame, x, y, rot, k, 0.6, fX, fY)
            app.sprites.tint = nil
        end
    end
    -- The body, tail first, each link pointing toward the head.
    local c = b.body
    local n = c.n
    local function coilOf(i)
        for q, span in ipairs(T.coils) do
            if i >= span[1] and i <= span[2] then return P["coil" .. q] end
        end
    end
    for i = n, 1, -1 do
        local j = (i > 1) and i - 1 or 2
        local a = (i > 1) and math.atan2(c.y[j] - c.y[i], c.x[j] - c.x[i]) or math.atan2(c.y[1] - c.y[2], c.x[1] - c.x[2])
        local coil = coilOf(i)
        local anim = (i > n - 3) and "thin" or "link"
        if coil then anim = coil.dead and "broken" or "coil" end
        if not app.sprites:has("boss_eel_body", anim) then anim = "link" end
        local frame = app.sprites:frameAt("boss_eel_body", anim, t + i * 0.11)
        piece("boss_eel_body", anim, frame, c.x[i], c.y[i], a, false, math.cos(a) < 0, coil and coil.flash)
    end
    -- The lure, its tail end on the last link, pointing up the body.
    if not P.lure.dead then
        local a = math.atan2(c.y[n - 1] - c.y[n], c.x[n - 1] - c.x[n])
        local anim = b.lureDark and "dark" or (b.lureFlash and "flash" or "idle")
        if not app.sprites:has("boss_eel_lure", anim) then anim = "idle" end
        local lx, ly = c.x[n] - math.cos(a) * 9 * px, c.y[n] - math.sin(a) * 9 * px
        local frame = app.sprites:frameAt("boss_eel_lure", anim, t)
        piece("boss_eel_lure", anim, frame, lx, ly, a, false, math.cos(a) < 0, P.lure.flash)
    end
    -- The head.
    local m = b.move
    local anim = "idle"
    if P.plate.dead then anim = "plateless"
    elseif (b.stunned or 0) > 0 or (not m and (b.recover or 0) > 0 and (b.lastMove == "lunge" or b.lastMove == "lunge2")) then
        anim = "stunned"                                   -- (a channel broken; a lunge string's recovery)
    elseif m and m.kind == "gulp" then anim = "gape"
    elseif (b.bulge or 0) > 0 then anim = "bulge"
    elseif m and m.kind == "slam" and m.stage == "tell" then anim = "rear" end
    if not app.sprites:has("boss_eel_head", anim) then anim = "idle" end
    local hf = app.sprites:frameAt("boss_eel_head", anim, m and m.t or t)
    piece("boss_eel_head", anim, hf, b.cx, b.cy, 0, face < 0, false, P.maw.flash or P.plate.flash)
    -- The maw open: the core burning amber in its gullet ring.
    if (b.open or 0) > 0 then
        local mx, my = Eel.at(b, T.maw[1] + T.maw[3] / 2, T.maw[2] + T.maw[4] / 2)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(fx.EEL.core[1], fx.EEL.core[2], fx.EEL.core[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.draw(fx.glowTex(), mx, my, 0, 1.6 * k, 1.6 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    -- The jaw, the oar.
    if not P.jaw.dead then
        local hx, hy, a = Eel.jaw(b)
        local ja = b.jawArmed and "swing" or (P.jaw.tell and "tell") or (b.lodged and "lodged") or "idle"
        if not app.sprites:has("boss_eel_jaw", ja) then ja = "idle" end
        local jf = app.sprites:frameAt("boss_eel_jaw", ja, (ja == "tell" and m) and m.t or t)
        piece("boss_eel_jaw", ja, jf, hx, hy, a, false, face < 0, P.jaw.flash, true)
    end
end

-- The gulper (gulper.lua; research/gulper-rework.md section 6). Each piece
-- is drawn from its own sheet once it lands (boss_gulper_*), and until then
-- from the eel's pictures and stand-ins drawn in code:
--   the body: one strip bent along the spine (a mesh, as the creatures'),
--     widened round a swallowed bulge; the stand-in: the eel's links, swelled;
--   the organ clusters (the coils) and the tail organ on it;
--   the pouch: the membrane mapped onto a fan from the hinge to its rim; the
--     stand-in: a dark polygon with a violet rim;
--   the head, turned to aim the mouth; the jaw's two bones, each stretched
--     from joint to joint (the outer one lengthens as it unfolds); the
--     throat burning when open.
fx.GULPER = { pouch = hex("#07060D"), inner = hex("#7A3CFF"), rim = hex("#9B6BFF"), bone = hex("#1B2333"),
    boneLit = hex("#FF6B6B"), tooth = hex("#EDF0DF") }
fx.gulperMeshes = {}
local function gulperMesh(key, n)
    local m = fx.gulperMeshes[key]
    if not m or m.n ~= n then
        m = { n = n, mesh = love.graphics.newMesh(n, "strip", "stream") }
        fx.gulperMeshes[key] = m
    end
    return m.mesh
end

function fx.drawGulperArt(b, t, glowOnly)
    local G, C, E = b.rig, fx.GULPER, fx.EEL
    local T = G.T
    local P = b.parts
    local face = -b.side
    local k = b.k
    local L = fx.light
    local px = Sprites.SCALE * k
    local ents = app.sprites.entities
    local function has(name, anim) return ents[name] ~= nil and app.sprites:has(name, anim) end
    local glowAlpha = math.min(1, L.glow * (glowOnly and 1.4 or 1.1))
    local function piece(name, anim, frame, x, y, rot, fX, fY, flash, strong, sc)
        local s = k * (sc or 1)
        app.sprites:drawScaled(name, anim, frame, x, y, rot, s, glowOnly and (strong and 0.85 or 0.4) or 1, fX, fY)
        if app.sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            app.sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, s, glowAlpha, fX, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            app.sprites.tint = IVORY
            app.sprites:drawScaled(name, anim, frame, x, y, rot, s, 0.6, fX, fY)
            app.sprites.tint = nil
        end
    end
    -- A sheet's frame drawn with its own x and y scales (the bones stretch).
    local function stretched(name, anim, frame, x, y, rot, sx, sy, alpha)
        local e = ents[name]
        local q = e.anims[anim].quads
        love.graphics.setColor(1, 1, 1, alpha)
        love.graphics.draw(e.image, q[frame] or q[1], x, y, rot, sx, sy, e.ax, e.ay)
    end
    local c = b.body
    local n = c.n
    local _, _, bulgeAt = G.inside(b)
    local function swell(i)
        return bulgeAt and (1 + 0.75 * math.exp(-((i - bulgeAt) / 1.3) ^ 2)) or 1
    end
    -- The body.
    if has("boss_gulper_body", "idle") then
        -- One strip, the head end at its top row, its left edge the back
        -- (kept up whichever way it faces).
        -- Each cross-section as wide as the strip is drawn there (from 26
        -- art px at the neck to 6 at the tail: the art agent's note), its
        -- texture cut to the same width, so the tail's empty margins never
        -- fold; and each turns at most a step from the one before, so a
        -- tight bend never folds the skin over itself (as fillRigMesh).
        local e = ents.boss_gulper_body
        local frame = app.sprites:frameAt("boss_gulper_body", "idle", t)
        -- The spine smoothed for drawing (two passes of neighbour averaging,
        -- the neck and the tail kept): the chain kinks when the head darts.
        local sx, sy = fx.gulperSpine or {}, fx.gulperSpineY or {}
        fx.gulperSpine, fx.gulperSpineY = sx, sy
        for i = 1, n do sx[i], sy[i] = c.x[i], c.y[i] end
        for _ = 1, 2 do
            local px0, py0 = sx[1], sy[1]
            for i = 2, n - 1 do
                local nxp, nyp = (px0 + 2 * sx[i] + sx[i + 1]) / 4, (py0 + 2 * sy[i] + sy[i + 1]) / 4
                px0, py0 = sx[i], sy[i]
                sx[i], sy[i] = nxp, nyp
            end
        end
        local c = { x = sx, y = sy, n = n }
        local function fill(mesh, anim)
            local q = e.anims[anim].quads
            local qx, qy, qw, qh = (q[frame] or q[1]):getViewport()
            local iw, ih = e.image:getDimensions()
            local prev
            for i = 1, n do
                local i0, i1 = math.max(1, i - 1), math.min(n, i + 1)
                local a = math.atan2(c.y[i1] - c.y[i0], c.x[i1] - c.x[i0])
                if prev then
                    local d = (a - prev + math.pi) % (2 * math.pi) - math.pi
                    local dmax = 0.55
                    if d > dmax then a = prev + dmax elseif d < -dmax then a = prev - dmax end
                end
                prev = a
                local nx, ny = -math.sin(a), math.cos(a)
                local artHalf = 13 - 10 * (i - 1) / (n - 1)       -- (the drawn taper: 13 to 3 art px either side)
                local w = artHalf * px * swell(i)
                local cut = artHalf / (e.w / 2)                    -- (the share of the row the drawing spans)
                local uMid = (qx + qw / 2) / iw
                local uBack, uBelly = uMid - qw / 2 * cut / iw, uMid + qw / 2 * cut / iw
                if face < 0 then uBack, uBelly = uBelly, uBack end
                local v = (qy + (i - 1) / (n - 1) * qh) / ih
                mesh:setVertex(2 * i - 1, c.x[i] + nx * w, c.y[i] + ny * w, uBack, v)
                mesh:setVertex(2 * i, c.x[i] - nx * w, c.y[i] - ny * w, uBelly, v)
            end
            mesh:setTexture(e.image)
            love.graphics.draw(mesh)
        end
        love.graphics.setColor(1, 1, 1, glowOnly and 0.4 or 1)
        fill(gulperMesh("body", 2 * n), "idle")
        if app.sprites:has("boss_gulper_body", "idle_glow") then
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, glowAlpha)
            fill(gulperMesh("bodyGlow", 2 * n), "idle_glow")
            love.graphics.setBlendMode("alpha")
        end
    else
        -- The stand-in: the eel's links, tail first, swelling round the bulge.
        local function coilOf(i)
            for q, span in ipairs(T.coils) do
                if i >= span[1] and i <= span[2] then return P["coil" .. q] end
            end
        end
        for i = n, 1, -1 do
            local j = (i > 1) and i - 1 or 2
            local a = (i > 1) and math.atan2(c.y[j] - c.y[i], c.x[j] - c.x[i]) or math.atan2(c.y[1] - c.y[2], c.x[1] - c.x[2])
            local coil = coilOf(i)
            local anim = (i > n - 3) and "thin" or "link"
            if coil then anim = coil.dead and "broken" or "coil" end
            if not app.sprites:has("boss_eel_body", anim) then anim = "link" end
            local frame = app.sprites:frameAt("boss_eel_body", anim, t + i * 0.11)
            piece("boss_eel_body", anim, frame, c.x[i], c.y[i], a, false, math.cos(a) < 0, coil and coil.flash, false, swell(i))
        end
    end
    -- The organ clusters (the three coils), on the strip.
    if has("boss_gulper_organ", "idle") then
        for q, span in ipairs(T.coils) do
            local p = P["coil" .. q]
            local i = math.floor((span[1] + span[2]) / 2)
            local a = math.atan2(c.y[i - 1] - c.y[i], c.x[i - 1] - c.x[i])
            local anim = (p.dead and has("boss_gulper_organ", "broken")) and "broken" or "idle"
            piece("boss_gulper_organ", anim, app.sprites:frameAt("boss_gulper_organ", anim, t + q * 0.3), c.x[i], c.y[i], a,
                false, math.cos(a) < 0, p.flash)
        end
    end
    -- The bulge's sheen.
    if bulgeAt and has("boss_gulper_bulge", "idle") then
        local x, y = G.inside(b)
        local i = math.max(2, math.min(n, math.floor(bulgeAt + 0.5)))
        local a = math.atan2(c.y[i - 1] - c.y[i], c.x[i - 1] - c.x[i])
        piece("boss_gulper_bulge", "idle", app.sprites:frameAt("boss_gulper_bulge", "idle", t), x, y, a, false, math.cos(a) < 0)
    end
    -- The tail organ.
    if not P.lure.dead then
        local a = math.atan2(c.y[n - 1] - c.y[n], c.x[n - 1] - c.x[n])
        local name = has("boss_gulper_lure", "idle") and "boss_gulper_lure" or "boss_eel_lure"
        local anim = b.lureFlash and "flash" or "idle"
        if not app.sprites:has(name, anim) then anim = "idle" end
        local lx, ly = c.x[n] - math.cos(a) * 9 * px, c.y[n] - math.sin(a) * 9 * px
        piece(name, anim, app.sprites:frameAt(name, anim, t), lx, ly, a, false, math.cos(a) < 0, P.lure.flash)
    end
    -- The pouch.
    local open = b.gape / T.jaw.gape
    if not P.jaw.dead and (open > 0.03 or b.inflate > 0.03 or has("boss_gulper_pouch", "idle")) then
        local poly = G.pouch(b)                              -- (drawn shut too: its folded skin fills the mouth)
        local anim = (b.inflate > 0.5 and has("boss_gulper_pouch", "full")) and "full" or "idle"
        if has("boss_gulper_pouch", anim) then
            -- The membrane on a fan: each rim point (the snout round to the
            -- jaw's tip) joined to the hinge; u around the rim, v outward.
            local e = ents.boss_gulper_pouch
            local frame = app.sprites:frameAt("boss_gulper_pouch", anim, t)
            local hx, hy = poly[1], poly[2]
            local m = #poly / 2 - 2                                   -- (the rim: all but the hinge and the joint)
            local function fill(mesh, a2)
                local q = e.anims[a2].quads
                local qx, qy, qw, qh = (q[frame] or q[1]):getViewport()
                local iw, ih = e.image:getDimensions()
                for j = 1, m do
                    local u = (qx + (j - 1) / (m - 1) * qw) / iw
                    mesh:setVertex(2 * j - 1, hx, hy, u, qy / ih)
                    mesh:setVertex(2 * j, poly[2 * j + 1], poly[2 * j + 2], u, (qy + qh) / ih)
                end
                mesh:setTexture(e.image)
                love.graphics.draw(mesh)
            end
            love.graphics.setColor(1, 1, 1, glowOnly and 0.4 or 1)
            fill(gulperMesh("pouch", 2 * m), anim)
            if app.sprites:has("boss_gulper_pouch", anim .. "_glow") then
                love.graphics.setBlendMode("add")
                love.graphics.setColor(1, 1, 1, glowAlpha * math.max(0.35, b.inflate))
                fill(gulperMesh("pouchGlow", 2 * m), anim .. "_glow")
                love.graphics.setBlendMode("alpha")
            end
        else
            local ok, tris = pcall(love.math.triangulate, poly)
            if ok and tris and not glowOnly then
                love.graphics.setColor(C.pouch[1], C.pouch[2], C.pouch[3], 0.94)
                for _, tri in ipairs(tris) do love.graphics.polygon("fill", tri) end
                if b.inflate > 0.02 then
                    love.graphics.setBlendMode("add")
                    love.graphics.setColor(C.inner[1], C.inner[2], C.inner[3], (0.10 + 0.08 * L.beat) * b.inflate)
                    for _, tri in ipairs(tris) do love.graphics.polygon("fill", tri) end
                    love.graphics.setBlendMode("alpha")
                end
            end
            love.graphics.setLineWidth(2 * k)
            love.graphics.setColor(C.rim[1], C.rim[2], C.rim[3], glowOnly and 0.5 or 0.85)
            love.graphics.polygon("line", poly)
            love.graphics.setLineWidth(1)
        end
    end
    -- The head, turned to aim its mouth.
    local m = b.move
    local headName = has("boss_gulper_head", "idle") and "boss_gulper_head" or "boss_eel_head"
    local anim = "idle"
    if P.plate.dead then anim = "plateless"
    elseif (b.stunned or 0) > 0 then anim = "stunned"
    elseif m and m.stage == "tell" and headName == "boss_gulper_head" then anim = "tell" end
    if not app.sprites:has(headName, anim) then anim = "idle" end
    piece(headName, anim, app.sprites:frameAt(headName, anim, t), b.cx, b.cy, face * b.tilt, face < 0, false,
        P.maw.flash or P.plate.flash)
    -- The throat open: the core burning amber.
    if (b.open or 0) > 0 then
        local mx, my = G.at(b, T.throat[1], T.throat[2])
        love.graphics.setBlendMode("add")
        love.graphics.setColor(E.core[1], E.core[2], E.core[3], 0.6 + 0.4 * math.sin(t * 12))
        love.graphics.draw(fx.glowTex(), mx, my, 0, 1.6 * k, 1.6 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    -- The jaw's two bones (lit while they kill).
    if not P.jaw.dead then
        local Hx, Hy, Jx, Jy, Tx, Ty = G.jawPoints(b)
        local lit = b.jawArmed or P.jaw.tell
        if has("boss_gulper_jaw1", "idle") and has("boss_gulper_jaw2", "idle") then
            local banim = b.jawArmed and "lit" or (P.jaw.tell and "tell") or "idle"
            local sy = (face < 0) and -px or px                        -- (its teeth toward the snout)
            local function bone(name, x0, y0, x1, y1, artLen)
                local a2 = app.sprites:has(name, banim) and banim or "idle"
                local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
                local rot = math.atan2(y1 - y0, x1 - x0)
                local frame = app.sprites:frameAt(name, a2, t)
                local sx = len / artLen                                -- (screen px an art px, along it)
                stretched(name, a2, frame, x0, y0, rot, sx, sy, glowOnly and (lit and 0.9 or 0.35) or 1)
                if app.sprites:has(name, a2 .. "_glow") then
                    love.graphics.setBlendMode("add")
                    stretched(name, a2 .. "_glow", frame, x0, y0, rot, sx, sy, glowAlpha)
                    love.graphics.setBlendMode("alpha")
                end
            end
            bone("boss_gulper_jaw1", Hx, Hy, Jx, Jy, T.jaw.bone1)
            bone("boss_gulper_jaw2", Jx, Jy, Tx, Ty, T.jaw.bone2)
        else
            local w = T.jaw.r * b.S * 0.9
            local col = lit and C.boneLit or C.bone
            love.graphics.setColor(col[1], col[2], col[3], glowOnly and (lit and 0.9 or 0.35) or 1)
            love.graphics.setLineWidth(w)
            love.graphics.line(Hx, Hy, Jx, Jy, Tx, Ty)
            love.graphics.setLineWidth(1)
            love.graphics.circle("fill", Hx, Hy, w / 2)
            love.graphics.circle("fill", Jx, Jy, w / 2)
            love.graphics.circle("fill", Tx, Ty, w / 2)
            if not glowOnly then
                love.graphics.setColor(C.tooth[1], C.tooth[2], C.tooth[3], 1)
                local dx, dy = Tx - Jx, Ty - Jy
                local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
                local ux, uy = dx / d, dy / d
                local nx, ny = -uy, ux
                local hx0, hy0 = G.at(b, 0, 0)
                if (nx * (hx0 - Jx) + ny * (hy0 - Jy)) < 0 then nx, ny = -nx, -ny end   -- (teeth toward the snout)
                for q = 1, 5 do
                    local s = q / 6
                    local x, y = Jx + dx * s + nx * w * 0.6, Jy + dy * s + ny * w * 0.6
                    love.graphics.polygon("fill", x - ux * 2 * k, y - uy * 2 * k, x + ux * 2 * k, y + uy * 2 * k,
                        x + nx * 5 * k, y + ny * 5 * k)
                end
            end
            if P.jaw.flash and not glowOnly then
                love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
                love.graphics.setLineWidth(w)
                love.graphics.line(Hx, Hy, Jx, Jy, Tx, Ty)
                love.graphics.setLineWidth(1)
            end
        end
    end
end

-- The gulper's water (boss_gulper_fx): the jets out of its gills as they
-- fire (gulper.lua b.jetFx), and while it balloons the water streaking into
-- its mouth.
function fx.drawGulperFx(b)
    if not (app.sprites and app.sprites:has("boss_gulper_fx", "jet")) then return end
    local G = b.rig
    local function sheet(anim, fr, x, y, a, alpha)
        app.sprites:drawScaled("boss_gulper_fx", anim, fr, x, y, a, b.k, alpha)
        if app.sprites:has("boss_gulper_fx", anim .. "_glow") then
            love.graphics.setBlendMode("add")
            app.sprites:drawScaled("boss_gulper_fx", anim .. "_glow", fr, x, y, a, b.k, fx.light.glow * alpha)
            love.graphics.setBlendMode("alpha")
        end
    end
    local j = b.jetFx
    if j then
        local age = b.t - j.at
        local dur = app.sprites:duration("boss_gulper_fx", "jet")
        if age >= 0 and age < math.max(0.2, dur) then
            local fr = app.sprites:frameAt("boss_gulper_fx", "jet", age)
            local d = 14 * b.S
            sheet("jet", fr, j.x + math.cos(j.ang) * d, j.y + math.sin(j.ang) * d, j.ang, 1)
        end
    end
    local m = b.move
    if m and m.kind == "engulf" and m.stage == "balloon" and app.sprites:has("boss_gulper_fx", "suck") then
        local mx, my = G.mouthCentre(b)
        local a0 = G.mouthDir(b)
        local u = math.min(1, m.t / G.T.engulf.balloon)
        local t = now()
        for i = 1, 5 do
            local spread = (i - 3) * 0.32
            local ph = (t * 1.6 + i * 0.23) % 1                 -- (each streak drawn in, again)
            local r = (1 - ph) * 150 * b.k + 30 * b.k
            local a = a0 + spread
            local x, y = mx + math.cos(a) * r, my + math.sin(a) * r
            local fr = app.sprites:frameAt("boss_gulper_fx", "suck", t + i * 0.11)
            sheet("suck", fr, x, y, a + math.pi, math.min(1, u * 1.5) * (0.4 + 0.6 * ph))
        end
    end
end

function fx.drawGulper(state, ox, oy, alpha)
    local b = state.boss
    local T = b.rig.T
    local S = b.S
    if ox then                                                  -- (its seabed shadow)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy + 30, T.head.w * S * 0.5, T.head.h * S * 0.25)
        return
    end
    local t = now()
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.head.w * S * 0.8)
    love.graphics.setBlendMode("alpha")
    fx.drawGulperArt(b, t)
    fx.drawGulperFx(b)
    -- Swallowed: how many bites to burst out, over the bulge.
    if state.swallowed and b.swallow then
        local x, y = b.rig.inside(b)
        local need = T.swallow.bites
        local left = math.max(0, T.swallow.digest - b.swallow.t)
        local text = Lang.t("bossbar.bite_out", { n = b.swallow.bites, need = need })
        love.graphics.setFont(fonts.small)
        local tx = math.max(8, math.min(VIEW_W - 248, x - 120))             -- (on the screen)
        local ty = math.max(40, y - 70 * b.k)
        ui.shadowPrintf(text, tx, ty, 240, "center", (left < 0.8) and CORAL or AMBER, 1)
    end
end

function fx.drawEel(state, ox, oy, alpha)
    local b = state.boss
    if b.gulper then return fx.drawGulper(state, ox, oy, alpha) end
    local E, T = fx.EEL, require("eel").T
    local Eel = require("eel")
    local t = now()
    local S = b.S
    if ox then                                                  -- (its seabed shadow)
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy + 30, T.head.w * S * 0.5, T.head.h * S * 0.25)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    fx.drawAura(b.cx, b.cy, T.head.w * S * 0.8)
    love.graphics.setBlendMode("alpha")
    if fx.eelArt() then return fx.drawEelArt(b, t) end
    -- The body, tail first (the coils' links thicker).
    local c = b.body
    for i = c.n, 1, -1 do
        local f = 1 - (i - 1) / c.n
        local r = T.body.r * S * (0.45 + 0.55 * f)
        local coil
        for k, span in ipairs(T.coils) do
            if i >= span[1] and i <= span[2] then coil = b.parts["coil" .. k] end
        end
        local col = E.body
        if coil and coil.dead then col = { E.body[1] * 0.6, E.body[2] * 0.6, E.body[3] * 0.6 } end
        love.graphics.setColor(col[1], col[2], col[3], 1)
        love.graphics.circle("fill", c.x[i], c.y[i], r, 16)
        love.graphics.setColor(E.belly[1], E.belly[2], E.belly[3], 1)
        love.graphics.circle("fill", c.x[i], c.y[i] + r * 0.35, r * 0.55, 12)
        if coil and coil.flash then
            love.graphics.setColor(1, 1, 1, 0.6)
            love.graphics.circle("fill", c.x[i], c.y[i], r, 16)
        end
        if i % 2 == 0 then                                     -- canal lights pulsing down the body
            local L = fx.light
            love.graphics.setColor(E.canal[1], E.canal[2], E.canal[3], 0.35 + 0.4 * L.body * (0.5 + 0.5 * math.sin(t * 4 - i * 0.6)))
            love.graphics.rectangle("fill", math.floor(c.x[i]) - 2, math.floor(c.y[i] - r * 0.55), 4, 4)
        end
    end
    -- The tail lure.
    if not b.parts.lure.dead then
        local lx, ly = c.x[c.n], c.y[c.n]
        -- (Its flash is a tell: with reduced flashes it pulses slowly, not at 5 Hz.)
        local flashW = (fx.flickerK() > 0) and 30 or 8
        local on = b.lureDark and 0.15 or (b.lureFlash and (0.6 + 0.4 * math.sin(t * flashW)) or (0.55 + 0.35 * fx.light.beat))
        love.graphics.setBlendMode("add")
        love.graphics.setColor(E.lure[1], E.lure[2], E.lure[3], 0.6 * on)
        love.graphics.draw(fx.glowTex(), lx, ly, 0, 2.2 * b.k, 2.2 * b.k, 16, 16)
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(1, 0.75 + 0.25 * on, 0.9, 1)
        love.graphics.circle("fill", lx, ly, T.lure.r * S * 0.5, 12)
        if b.parts.lure.flash then love.graphics.setColor(1, 1, 1, 0.8); love.graphics.circle("fill", lx, ly, T.lure.r * S * 0.5, 12) end
    end
    -- The head.
    local face = -b.side
    love.graphics.setColor(E.body[1], E.body[2], E.body[3], 1)
    love.graphics.ellipse("fill", b.cx, b.cy, T.head.w * S / 2, T.head.h * S / 2, 28)
    love.graphics.setColor(E.belly[1], E.belly[2], E.belly[3], 1)
    love.graphics.ellipse("fill", b.cx + face * 6 * S, b.cy + 10 * S, T.head.w * S * 0.36, T.head.h * S * 0.22, 20)
    -- the maw, burning when open
    local mx, my = Eel.at(b, T.maw[1] + T.maw[3] / 2, T.maw[2] + T.maw[4] / 2)
    local open = (b.open or 0) > 0
    local gape = (b.move and b.move.kind == "gulp") and 1.4 or 1
    love.graphics.setColor(E.maw[1], E.maw[2], E.maw[3], 1)
    love.graphics.ellipse("fill", mx, my, T.maw[3] * S * 0.55 * gape, T.maw[4] * S * 0.45 * gape, 18)
    if open then
        love.graphics.setColor(E.core[1], E.core[2], E.core[3], 0.65 + 0.35 * math.sin(t * 10))
        love.graphics.circle("fill", mx, my, T.maw[4] * S * 0.25, 14)
    end
    if (b.bulge or 0) > 0 then                                -- the throat bulging (the second jaw's tell)
        love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * b.bulge)
        love.graphics.circle("line", mx, my, T.maw[4] * S * (0.4 + 0.3 * b.bulge), 16)
    end
    if b.parts.maw.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", mx, my, T.maw[3] * S * 0.55, T.maw[4] * S * 0.45, 18) end
    -- the eye
    local ex, ey = Eel.at(b, 6, -10)
    love.graphics.setColor(1, 0.85, 0.4, 1)
    love.graphics.circle("fill", ex, ey, 3 * S, 10)
    love.graphics.setColor(0.05, 0.05, 0.08, 1)
    love.graphics.circle("fill", ex + face * S, ey, 1.4 * S, 8)
    -- the skull plate
    if not b.parts.plate.dead then
        local px, py = Eel.at(b, T.plate[1] + T.plate[3] / 2, T.plate[2] + T.plate[4] / 2)
        love.graphics.setColor(E.plate[1], E.plate[2], E.plate[3], 1)
        love.graphics.ellipse("fill", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16)
        love.graphics.setColor(0.6, 0.55, 0.8, 0.7)
        love.graphics.ellipse("line", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16)
        if b.parts.plate.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", px, py, T.plate[3] * S / 2, T.plate[4] * S / 2, 16) end
    end
    -- The jaw, the oar.
    if not b.parts.jaw.dead then
        local hx, hy, a, L, jx, jy = Eel.jaw(b)
        local r = T.jaw.r * S
        local cut = 1 - T.jaw.lethal
        local kx, ky = hx + math.cos(a) * L * cut, hy + math.sin(a) * L * cut
        love.graphics.setLineWidth(r * 2)
        love.graphics.setColor(E.body[1] * 1.2, E.body[2] * 1.2, E.body[3] * 1.2, 1)
        love.graphics.line(hx, hy, kx, ky)
        local lc = E.belly
        if b.jawArmed then lc = fx.EMBER elseif b.parts.jaw.tell then lc = fx.SHOT_GLOW end
        love.graphics.setColor(lc[1], lc[2], lc[3], 1)
        love.graphics.line(kx, ky, jx, jy)
        love.graphics.setLineWidth(1)
        -- teeth along the lethal stretch
        love.graphics.setColor(E.tooth[1], E.tooth[2], E.tooth[3], 1)
        local nx, ny = -math.sin(a), math.cos(a)
        for k = 0, 5 do
            local u = cut + (1 - cut) * k / 5
            local x, y = hx + math.cos(a) * L * u, hy + math.sin(a) * L * u
            love.graphics.polygon("fill", x - math.cos(a) * 3, y - math.sin(a) * 3, x + math.cos(a) * 3, y + math.sin(a) * 3,
                x + nx * r * 1.6, y + ny * r * 1.6)
        end
        if b.parts.jaw.flash then
            love.graphics.setLineWidth(r * 2)
            love.graphics.setColor(1, 1, 1, 0.7)
            love.graphics.line(hx, hy, jx, jy)
            love.graphics.setLineWidth(1)
        end
    end
end

-- The eel's markers and hazards (drawn over everything: drawWorld).
function fx.drawEelHazards(b, t)
    local J = fx.JELLY
    local calm = app.settings.reducedMotion
    for _, z in ipairs(b.hazards) do
        local fade = 1 - z.t / math.max(z.life, 1e-6)
        if z.kind == "ring" then
            local n = math.max(12, math.floor(z.r / 6))
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                love.graphics.setColor(J.lethal[1], J.lethal[2], J.lethal[3], 0.85 * fade)
                love.graphics.rectangle("fill", math.floor(z.x + math.cos(a) * z.r) - 2, math.floor(z.y + math.sin(a) * z.r) - 2, 4, 4)
            end
        elseif z.kind == "clap" and b.gulper and app.sprites and app.sprites:has("boss_gulper_fx", "snap") then
            -- The gulper's snap: crescents of water round where its lips meet
            -- (the sheet's snapFrom), along its mouth's way.
            local e = app.sprites.entities.boss_gulper_fx
            local from = e.meta and e.meta.snapFrom or { 24, 24 }
            local a = b.rig.mouthDir(b)
            local s = Sprites.SCALE * b.k
            local ox, oy = (e.ax - from[1] - 0.5) * s, (e.ay - from[2] - 0.5) * s
            local x = z.x + math.cos(a) * ox - math.sin(a) * oy
            local y = z.y + math.sin(a) * ox + math.cos(a) * oy
            local fr = app.sprites:frameAt("boss_gulper_fx", "snap", z.t * 3 / math.max(0.05, z.life))
            app.sprites:drawScaled("boss_gulper_fx", "snap", fr, x, y, a, b.k, 1)
            if app.sprites:has("boss_gulper_fx", "snap_glow") then
                love.graphics.setBlendMode("add")
                app.sprites:drawScaled("boss_gulper_fx", "snap_glow", fr, x, y, a, b.k, fx.light.glow)
                love.graphics.setBlendMode("alpha")
            end
        elseif (z.kind == "impact" or z.kind == "clap") and app.sprites and app.sprites:has("boss_eel_fx", z.kind) then
            -- (the art: the impact drawn about 45 px across, the clap 40; scaled to the hazard)
            local across = (z.kind == "impact") and 45 or 40
            local sc = (2 * z.r) / (across * Sprites.SCALE)
            local fr = app.sprites:frameAt("boss_eel_fx", z.kind, z.t)
            app.sprites:drawScaled("boss_eel_fx", z.kind, fr, z.x, z.y, 0, sc, 1)
            if app.sprites:has("boss_eel_fx", z.kind .. "_glow") then
                love.graphics.setBlendMode("add")
                app.sprites:drawScaled("boss_eel_fx", z.kind .. "_glow", fr, z.x, z.y, 0, sc, fx.light.glow)
                love.graphics.setBlendMode("alpha")
            end
        elseif z.kind == "impact" or z.kind == "clap" then
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5 * fade)
            love.graphics.circle("fill", z.x, z.y, z.r, 32)
        elseif z.kind == "inner" then
            -- The second jaw shoots out of the maw: a stalk, and the jaw's
            -- art at its end when drawn.
            local u = math.min(1, z.t / math.max(0.06, z.life * 0.3))
            local ex, ey = z.x0 + (z.x1 - z.x0) * u, z.y0 + (z.y1 - z.y0) * u
            love.graphics.setLineWidth(z.r * 0.7)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.9)
            love.graphics.line(z.x0, z.y0, ex, ey)
            love.graphics.setLineWidth(1)
            if app.sprites and app.sprites:has("boss_eel_innerjaw", "bite") then
                local a = math.atan2(z.y1 - z.y0, z.x1 - z.x0)
                local fr = app.sprites:frameAt("boss_eel_innerjaw", "bite", z.t)
                local back = 22 * Sprites.SCALE * b.k                -- (its gape, anchors.gape, on the end)
                local sx, sy = ex - math.cos(a) * back, ey - math.sin(a) * back
                app.sprites:drawScaled("boss_eel_innerjaw", "bite", fr, sx, sy, a, b.k, 1, false, math.cos(a) < 0)
                if app.sprites:has("boss_eel_innerjaw", "bite_glow") then
                    love.graphics.setBlendMode("add")
                    app.sprites:drawScaled("boss_eel_innerjaw", "bite_glow", fr, sx, sy, a, b.k, fx.light.glow, false, math.cos(a) < 0)
                    love.graphics.setBlendMode("alpha")
                end
            end
        elseif z.kind == "shadow" and app.sprites and app.sprites:has("boss_shadow", "grow") then
            -- the triple slam's, in its art: growing where the jaw will strike
            local u = math.min(1, z.t / math.max(z.life, 1e-6))
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, u), z.x, z.y + 6, 0, z.r / 45, z.r / 45, 0.6)
            local n = Effects.ringPieces(0, "lock", z.r * (0.4 + 0.6 * u) / Sprites.SCALE, 7.5, 0, math.floor(z.x))
            Effects.drawPieces("boss_ring", n, z.x, z.y, t, 0.8, fx.light.glow, 0.4)
        elseif z.kind == "shadow" then
            -- the triple slam's: growing where the jaw will strike
            local u = math.min(1, z.t / math.max(z.life, 1e-6))
            love.graphics.setColor(0, 0, 0, 0.25 + 0.35 * u)
            love.graphics.ellipse("fill", z.x, z.y + 6, z.r * (0.3 + 0.7 * u), z.r * (0.12 + 0.3 * u))
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * u)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", z.x, z.y, z.r * (0.4 + 0.6 * u), 24)
            love.graphics.setLineWidth(1)
        elseif z.kind == "coilring" then
            local n = 48
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                local off = (a - z.gapA + math.pi) % (2 * math.pi) - math.pi
                if math.abs(off) > z.gap / 2 then
                    love.graphics.setColor(fx.EEL.body[1], fx.EEL.body[2], fx.EEL.body[3], 0.95)
                    love.graphics.circle("fill", z.x + math.cos(a) * z.r, z.y + math.sin(a) * z.r, z.thick / 2, 10)
                end
            end
        end
    end
    local m = b.marker
    if m and app.sprites and app.sprites:has("boss_ring", "track_n")
        and (m.kind == "arc" or m.kind == "slam" or m.kind == "gulp" or m.kind == "coil") then
        -- In the drawn ring pieces (the plain lines below without the sheet).
        if m.kind == "arc" then
            local base = (m.face > 0) and 0 or math.pi
            local A0, A1 = base + m.face * m.a0, base + m.face * m.a1
            fx.markerArc(m.x, m.y, m.r, A0, A1, m.locked, t, 5)
            fx.markerArc(m.x, m.y, m.r * m.from, A0, A1, m.locked, t, 9)
        elseif m.kind == "coil" then
            fx.markerArc(m.x, m.y, m.r, m.gapA + m.gap / 2, m.gapA + 2 * math.pi - m.gap / 2, m.locked, t, 7)
        else
            fx.markerRing(m.x, m.y, m.r, m.locked, t, 11)
        end
        m = nil
    end
    if m then
        local c = m.locked and fx.SHOT_GLOW or IVORY
        love.graphics.setColor(c[1], c[2], c[3], m.locked and 0.9 or 0.5)
        love.graphics.setLineWidth(m.locked and 3 or 2)
        if m.kind == "arc" then
            local base = (m.face > 0) and 0 or math.pi
            local steps = 24
            for k = 0, steps - 1 do
                local a1 = m.a0 + (m.a1 - m.a0) * k / steps
                local a2 = m.a0 + (m.a1 - m.a0) * (k + 1) / steps
                local A1, A2 = base + m.face * a1, base + m.face * a2
                love.graphics.line(m.x + math.cos(A1) * m.r, m.y + math.sin(A1) * m.r, m.x + math.cos(A2) * m.r, m.y + math.sin(A2) * m.r)
                love.graphics.line(m.x + math.cos(A1) * m.r * m.from, m.y + math.sin(A1) * m.r * m.from,
                    m.x + math.cos(A2) * m.r * m.from, m.y + math.sin(A2) * m.r * m.from)
            end
        elseif m.kind == "slam" or m.kind == "gulp" then
            love.graphics.circle("line", m.x, m.y, m.r, 32)
        elseif m.kind == "coil" then
            local n = 48
            for k = 0, n - 1 do
                local a = k / n * 2 * math.pi
                local off = (a - m.gapA + math.pi) % (2 * math.pi) - math.pi
                if math.abs(off) > m.gap / 2 and k % 2 == 0 then
                    local a2 = a + 2 * math.pi / n
                    love.graphics.line(m.x + math.cos(a) * m.r, m.y + math.sin(a) * m.r, m.x + math.cos(a2) * m.r, m.y + math.sin(a2) * m.r)
                end
            end
        end
        love.graphics.setLineWidth(1)
    end
end

-- The giant squid (squid.lua), drawn in code until its art (art/QUEUE.md
-- job 3): the arms and feeding tentacles hanging and swaying (lit ember in
-- a strike, magenta through a tell), the mantle flashing red on the clock
-- of its tells (faster and faster to the move), the eye covered by the arms
-- except in windows, when it burns amber.
fx.SQUID = { mantle = hex("#5A1A2E"), skin = hex("#8C2F45"), arm = hex("#6E2236"), sucker = hex("#F2B8C0"),
    eye = hex("#FFB35C"), lid = hex("#3A0F1C") }
-- The squid's hand-drawn pieces (art/QUEUE.md job 3; STYLE.md "Squid boss
-- (rigged parts)"): each arm and feeding tentacle a chain of link pieces
-- turned along it (magenta through a tell, ember in a strike), a club on
-- each tentacle (spread as it strikes); the body (flashing on the clock of
-- its tells, its bands running down for the rain, blanched, jetting,
-- stunned) with the eye drawn over it, open (burning) in its windows. Each
-- piece's glow added at the music's light; a hit flashes it ivory.
function fx.squidArt()
    local E = app.sprites and app.sprites.entities
    return E and E.boss_squid_body and E.boss_squid_arm and E.boss_squid_tentacle and E.boss_squid_club and true or false
end

function fx.drawSquidArt(b, t, glowOnly)
    local P = b.parts
    local k = b.k
    local L = fx.light
    -- (glowOnly: over the dark, each piece shows dimly in its own light, a
    -- limb telling or striking near full)
    local function piece(name, anim, frame, x, y, rot, fY, flash, strong)
        app.sprites:drawScaled(name, anim, frame, x, y, rot, k, glowOnly and (strong and 0.85 or 0.4) or 1, false, fY)
        if app.sprites:has(name, anim .. "_glow") then
            love.graphics.setBlendMode("add")
            app.sprites:drawScaled(name, anim .. "_glow", frame, x, y, rot, k, math.min(1, L.glow * (glowOnly and 1.4 or 1.1)), false, fY)
            love.graphics.setBlendMode("alpha")
        end
        if flash and not glowOnly then
            app.sprites.tint = IVORY
            app.sprites:drawScaled(name, anim, frame, x, y, rot, k, 0.6, false, fY)
            app.sprites.tint = nil
        end
    end
    -- The limbs, behind the body.
    for _, p in ipairs(b.list) do
        local c = p.chain
        if c then
            local name = p.tentacle and "boss_squid_tentacle" or "boss_squid_arm"
            local pose = p.armed and "strike" or (p.tell and "tell") or "link"
            local last = p.dead and 1 or c.n - 1
            for i = 1, last do
                local a = math.atan2(c.y[i + 1] - c.y[i], c.x[i + 1] - c.x[i])
                local anim = p.dead and "stump" or ((p.arm and i == c.n - 1 and pose == "link") and "tip" or pose)
                if not app.sprites:has(name, anim) then anim = "link" end
                local frame = app.sprites:frameAt(name, anim, t + i * 0.09)
                piece(name, anim, frame, c.x[i], c.y[i], a, math.cos(a) < 0, p.flash, p.armed or p.tell)
            end
            if p.tentacle and not p.dead then
                local a = math.atan2(c.y[c.n] - c.y[c.n - 1], c.x[c.n] - c.x[c.n - 1])
                local anim = p.armed and "spread" or "club"
                if not app.sprites:has("boss_squid_club", anim) then anim = "club" end
                piece("boss_squid_club", anim, app.sprites:frameAt("boss_squid_club", anim, t), c.x[c.n], c.y[c.n], a,
                    math.cos(a) < 0, p.flash, p.armed or p.tell)
            end
        end
    end
    -- The body.
    local m = b.move
    local anim = "idle"
    if m and m.kind == "jet" and m.stage == "go" then anim = "jet"
    elseif (b.stunned or 0) > 0 or (not m and (b.recover or 0) > 0 and b.lastMove == "jet") then
        anim = "stunned"                                   -- (a channel broken; a jet string's recovery)
    elseif (b.blanch or 0) > 0.5 then anim = "blanch"
    elseif b.bands then anim = "bands"
    elseif (b.flash or 0) > 0.5 then anim = "flash" end
    if not app.sprites:has("boss_squid_body", anim) then anim = "idle" end
    local frame = (anim == "bands") and math.max(1, math.min(5, math.ceil((b.bands or 0) * 5)))
        or app.sprites:frameAt("boss_squid_body", anim, t)
    -- (turned with its swimming, b.rot; its mantle narrowing a little as it
    -- squeezes: squid.lua swim)
    local sq = b.squeeze or 0
    love.graphics.push()
    love.graphics.translate(b.cx, b.cy)
    love.graphics.rotate(b.rot or 0)
    love.graphics.scale(1 - 0.08 * sq, 1 + 0.03 * sq)
    piece("boss_squid_body", anim, frame, 0, 0, 0, false, P.mantle.flash)
    -- The eye over it: open in its windows, burning amber.
    local open = (b.open or 0) > 0
    local ea = open and "eye_open" or "eye_shut"
    if app.sprites:has("boss_squid_body", ea) then
        piece("boss_squid_body", ea, 1, 0, 0, 0, false, P.eye.flash)
    end
    love.graphics.pop()
    if open then
        local Squid = require("squid")
        local T = Squid.T
        local ex, ey = Squid.at(b, T.eye[1] + T.eye[3] / 2, T.eye[2] + T.eye[4] / 2)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(fx.SQUID.eye[1], fx.SQUID.eye[2], fx.SQUID.eye[3], 0.55 + 0.35 * math.sin(t * 9))
        love.graphics.draw(fx.glowTex(), ex, ey, 0, 1.8 * k, 1.8 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
end

-- The Dread Squid reworked (dreadsquid.lua; research/squid-rework.md), drawn
-- in code until its art lands (stand-ins, as the gulper's were): the mantle
-- (from the Grapple: its skin's pattern running the way the sweep comes, its
-- photophores in Last Light), the arms hanging from it, the gripping arms on
-- the walls, the reaching arms and clubs, the beak, the eye (its lids, its
-- pupil a slit that follows you), the decoy eyes, the finale's burst.
fx.DREAD = { mantle = hex("#4A1226"), skin = hex("#7A2338"), arm = hex("#5E1A2E"), sucker = hex("#F2B8C0"),
    iris = hex("#FFB35C"), sclera = hex("#1A0A12"), lid = hex("#2A0C18"), photo = hex("#7FF5FF"), beak = hex("#14080C"),
    code = hex("#FFE3EA") }

-- The Dread Squid's drawn sheets (art/QUEUE.md job 15), each in place of its
-- stand-in once it lands: the eye (its lids by the moment; its pupil under
-- the lids, following you, narrowed as the Gaze locks), the mantle (its
-- skin's pattern running the sweep's way; its photophores lit in Last
-- Light), the arms (the arm strip on a line), the gripping walls, the clubs.
-- The bodies are drawn before the dark; glowOnly, their glow over it
-- (drawBossLight), so in Last Light only its lights are seen.
fx.dreadMeshes = {}
local function dreadMesh(key, n)
    local m = fx.dreadMeshes[key]
    if not m or m.n ~= n then
        m = { n = n, mesh = love.graphics.newMesh(2 * n, "strip", "stream") }
        fx.dreadMeshes[key] = m
    end
    return m.mesh
end
-- The arm strip (its base at row 0, its lit back the left edge, its suckers
-- the right) laid along the points xs, ys (n of them), hw px either side.
function fx.dreadStrip(key, xs, ys, n, anim, t, hw, mirror, alpha, glow)
    local e = app.sprites.entities.boss_dread_arm
    local name = glow and (anim .. "_glow") or anim
    if not (e and e.anims[anim] and e.anims[name]) then return end
    local fr = app.sprites:frameAt("boss_dread_arm", anim, t)
    local q = e.anims[name].quads[fr] or e.anims[name].quads[1]
    local qx, qy, qw, qh = q:getViewport()
    local iw, ih = e.image:getDimensions()
    local uL, uR = qx / iw, (qx + qw) / iw
    if mirror then uL, uR = uR, uL end
    local mesh = dreadMesh(key, n)
    for i = 1, n do
        local i0, i1 = math.max(1, i - 1), math.min(n, i + 1)
        local dx, dy = xs[i1] - xs[i0], ys[i1] - ys[i0]
        local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / d, dx / d
        local v = (qy + (i - 1) / (n - 1) * qh) / ih
        mesh:setVertex(2 * i - 1, xs[i] + nx * hw, ys[i] + ny * hw, uL, v)
        mesh:setVertex(2 * i, xs[i] - nx * hw, ys[i] - ny * hw, uR, v)
    end
    mesh:setTexture(e.image)
    if glow then love.graphics.setBlendMode("add") end
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(mesh)
    if glow then love.graphics.setBlendMode("alpha") end
end
-- A straight arm from (x0, y0) to (x1, y1): its suckers toward the seabed.
local dreadXs, dreadYs = {}, {}
function fx.dreadArmLine(key, x0, y0, x1, y1, anim, t, hw, alpha, glow)
    local n = 8
    for i = 1, n do
        local u = (i - 1) / (n - 1)
        dreadXs[i], dreadYs[i] = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
    end
    -- (the strip's sucker side is the right of its run: below when it runs left)
    fx.dreadStrip(key, dreadXs, dreadYs, n, anim, t, hw, x1 > x0, alpha, glow)
end
function fx.dreadArt() return app.sprites and app.sprites:has("boss_dread_eye", "watch") end
function fx.drawDreadArt(state, b, glowOnly, px, py)
    local D = require("dreadsquid")
    local T = D.T
    local P = b.parts
    local t = now()
    local k, S = b.k, b.S
    local W = b.world
    local ents = app.sprites.entities
    local function has(name, anim) return ents[name] ~= nil and app.sprites:has(name, anim) end
    local fade = b.finale and math.max(0, 1 - b.finale.t / T.finale) or 1
    local glowA = math.min(1, fx.light.glow * 1.2) * fade
    -- One sheet's frame (its body, or glowOnly its glow, added).
    local function piece(name, anim, fr, x, y, rot, sc, flipX, a)
        if glowOnly then
            local g = anim .. "_glow"
            if not has(name, g) then return end
            love.graphics.setBlendMode("add")
            app.sprites:drawScaled(name, g, fr, x, y, rot, k * (sc or 1), glowA * (a or 1), flipX)
            love.graphics.setBlendMode("alpha")
        else
            app.sprites:drawScaled(name, anim, fr, x, y, rot, k * (sc or 1), fade * (a or 1), flipX)
        end
    end
    local inView = (b.act >= 2 and not b.trans) or (b.trans and b.trans.kind == "rise") or b.embrace or b.finale
    local lastLight = b.act >= 3 or b.embrace
    local armAnim = lastLight and "dark" or "idle"
    local ARM = 0.8                                             -- (the arms a little under its scale: their reach)
    -- The mantle, the head's base just above the eye.
    if inView and has("boss_dread_mantle", "idle") then
        local anim = b.flare and "flare" or (b.code and (((b.code.dir or 1) < 0) and "code_left" or "code_right")) or "idle"
        if glowOnly and lastLight and anim ~= "flare" then anim = "idle" end      -- (its photophores lit)
        local fr = app.sprites:frameAt("boss_dread_mantle", anim, t)
        piece("boss_dread_mantle", anim, fr, b.cx, b.cy - 10 * S, 0)
    end
    -- The arms hanging round the beak.
    if inView and has("boss_dread_arm", armAnim) then
        for i = 1, 6 do
            local a0 = (i - 3.5) * 0.28
            local xs, ys = {}, {}
            xs[1], ys[1] = b.cx + math.sin(a0) * 40 * S, b.cy + 30 * S
            for s = 1, 6 do
                xs[s + 1] = xs[1] + math.sin(a0) * s * 14 * S + math.sin(t * 1.3 + i + s * 0.6) * 10 * k
                ys[s + 1] = ys[1] + s * 16 * S
            end
            fx.dreadStrip("hang" .. i, xs, ys, 7, armAnim, t + i * 0.3, 12 * S * ARM, i > 3, fade, glowOnly)
        end
    end
    -- The gripping arms along the walls (the sheet drawn for the left wall).
    if b.arena and has("boss_dread_wall", "idle") then
        local tileH = 64 * S
        for i = 1, 2 do
            local x = (i == 1) and b.arena.left or b.arena.right
            if x > 1 and x < W.w - 1 and not P["arm" .. i].dead then
                local hit = P["arm" .. i].flash
                local anim = (hit and has("boss_dread_wall", "flash")) and "flash" or "idle"
                local j = 0
                for y = W.top - tileH, W.bottom, tileH do
                    local fr = hit and 2 or app.sprites:frameAt("boss_dread_wall", anim, t + j * 0.37)
                    piece("boss_dread_wall", anim, fr, x, y, 0, 1, i == 2)
                    j = j + 1
                end
            end
        end
    end
    -- The reaching arms (the Gaze's): their suckers lit as they lodge.
    if has("boss_dread_arm", "idle") then
        for i = 1, 2 do
            local a = b.arms[i]
            if a then
                local anim = a.lodged and "lodged" or armAnim
                fx.dreadArmLine("reach" .. i, a.x0, a.y0, a.x1, a.y1, anim, t, 12 * S * ARM, fade, glowOnly)
            end
        end
    end
    -- The clubs on their stalks, lit as they draw back (the parry).
    if has("boss_dread_club", "idle") then
        local i = 0
        for _, c in pairs(b.clubs or {}) do
            i = i + 1
            local ang = math.atan2(c.y - c.y0, c.x - c.x0)
            local sx, sy = c.x - math.cos(ang) * 16 * S, c.y - math.sin(ang) * 16 * S
            fx.dreadArmLine("stalk" .. i, c.x0, c.y0, sx, sy, armAnim, t, 12 * S * 0.4, fade, glowOnly)
            local anim = c.retracting and "retract" or "idle"
            piece("boss_dread_club", anim, app.sprites:frameAt("boss_dread_club", anim, t), c.x, c.y, ang)
        end
    end
    -- The beak, under the eye (its lower lid over the beak's top rows):
    -- opening as it pulls, its chomp, broken.
    if inView and has("boss_dread_beak", "closed") then
        local bx, by = b.cx + T.beak[1] * S, b.cy + T.beak[2] * S
        local m = b.move
        local anim, fr = "closed", nil
        if P.beak.dead then
            anim = has("boss_dread_beak", "broken") and "broken" or "closed"
        elseif m and m.kind == "beak" and m.stage == "tell" and has("boss_dread_beak", "opening") then
            anim, fr = "opening", math.min(3, 1 + math.floor(m.t / math.max(1e-6, m.tell) * 3))
        elseif m and m.kind == "beak" and m.stage == "chomp" and has("boss_dread_beak", "chomp") then
            anim, fr = "chomp", app.sprites:frameAt("boss_dread_beak", "chomp", m.t)
        end
        fr = fr or app.sprites:frameAt("boss_dread_beak", anim, t)
        piece("boss_dread_beak", anim, fr, bx, by, 0)
        if not glowOnly and P.beak.flash then
            app.sprites.tint = IVORY
            app.sprites:drawScaled("boss_dread_beak", anim, fr, bx, by, 0, k, 0.6)
            app.sprites.tint = nil
        end
    end
    -- The decoy eyes (Ink Bloom): their slits fixed where the real one's
    -- follows you; gazing as one marks where it strikes.
    if has("boss_dread_decoy", "idle") then
        for i, d in ipairs(b.decoys or {}) do
            local anim = (d.strike and has("boss_dread_decoy", "gaze")) and "gaze" or "idle"
            piece("boss_dread_decoy", anim, app.sprites:frameAt("boss_dread_decoy", anim, t + i * 0.29), d.x, d.y, 0)
        end
    end
    -- The eye, and its pupil under the lids.
    local Kit = require("bosskit")
    local open = (b.open or 0) > 0 or b.embrace
    local anim
    if b.finale then anim = "burst"
    elseif Kit.stunned(b) then anim = "stunned"
    elseif b.entering > 0 then anim = ((b.eyeOpen or 0) < 0.25) and "shut" or (((b.eyeOpen or 0) < 0.85) and "watch" or "open")
    elseif open then anim = "open"
    else anim = "watch" end
    if not has("boss_dread_eye", anim) then anim = "watch" end
    local fr
    if anim == "burst" then
        fr = math.min(4, 1 + math.floor(b.finale.t / T.finale * 4))
    else
        fr = app.sprites:frameAt("boss_dread_eye", anim, t)
    end
    piece("boss_dread_eye", anim, fr, b.cx, b.cy, 0)
    local meta = ents.boss_dread_eye.meta
    local ap = meta and meta.aperture and meta.aperture[anim]
    local pe = ents.boss_dread_pupil
    if ap and pe and anim ~= "burst" then
        local dx, dy = (px or b.cx) - b.cx, (py or b.cy + 1) - b.cy
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local ox, oy = math.floor(dx / d * 6 + 0.5), math.floor(dy / d * 4 + 0.5)
        local panim = (b.gaze and b.gaze.locked and has("boss_dread_pupil", "narrow")) and "narrow" or "idle"
        local name = glowOnly and (panim .. "_glow") or panim
        if pe.anims[name] then
            -- Its rows that show between the lids (the eye's aperture rows).
            local r0 = math.max(0, ap[1] - 10 - oy)
            local r1 = math.min(pe.h - 1, ap[2] - 10 - oy)
            if r1 >= r0 then
                local q = pe.anims[name].quads[app.sprites:frameAt("boss_dread_pupil", panim, t)] or pe.anims[name].quads[1]
                local qx, qy = q:getViewport()
                local iw, ih = pe.image:getDimensions()
                fx.pupilQuad = fx.pupilQuad or love.graphics.newQuad(0, 0, 1, 1, iw, ih)
                fx.pupilQuad:setViewport(qx, qy + r0, pe.w, r1 - r0 + 1, iw, ih)
                if glowOnly then love.graphics.setBlendMode("add") end
                love.graphics.setColor(1, 1, 1, glowOnly and glowA or fade)
                love.graphics.draw(pe.image, fx.pupilQuad, b.cx + ox * S, b.cy + oy * S, 0, S, S, pe.ax, pe.ay - r0)
                if glowOnly then love.graphics.setBlendMode("alpha") end
            end
        end
    end
    if not glowOnly and P.eye.flash then
        app.sprites.tint = IVORY
        app.sprites:drawScaled("boss_dread_eye", anim, fr, b.cx, b.cy, 0, k, 0.55)
        app.sprites.tint = nil
    end
end

function fx.drawDread(state, ox, oy, alpha)
    local b = state.boss
    if ox then return end                                       -- (no seabed shadow: it is the dark)
    local art = fx.dreadArt()
    if art then
        local p = state.player
        fx.dreadLook = { p.x + p.w / 2, p.y + p.h / 2 }
    end
    local D = require("dreadsquid")
    local T = D.T
    local C = fx.DREAD
    local t = now()
    local k, S = b.k, b.S
    local P = b.parts
    local p = state.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local W = state.world
    local inView = (b.act >= 2 and not b.trans) or (b.trans and b.trans.kind == "rise") or b.embrace or b.finale
    local fade = b.finale and math.max(0, 1 - b.finale.t / T.finale) or 1
    local function col(c, a) love.graphics.setColor(c[1], c[2], c[3], (a or 1) * fade) end
    -- The mantle, up out of the water's top, and the arms hanging round the beak.
    if inView and not (art and app.sprites:has("boss_dread_mantle", "idle")) then
        local top = W.top - 200 * k
        local wHead, wTop = 46 * S, 30 * S
        col(C.mantle)
        love.graphics.polygon("fill", b.cx - wHead, b.cy - 10 * S, b.cx + wHead, b.cy - 10 * S, b.cx + wTop, top, b.cx - wTop, top)
        if b.code then                                          -- its skin's pattern: chevrons running the sweep's way
            local n, d = 5, b.code.dir
            for i = 0, n - 1 do
                local u = ((i / n) + (b.code.k or 0) * d * 1.5) % 1
                local x = b.cx + (u - 0.5) * 1.6 * wTop
                local y = b.cy - 30 * S
                col(C.code, 0.75)
                love.graphics.setLineWidth(4 * k)
                love.graphics.line(x - d * 8 * k, y - 12 * k, x + d * 8 * k, y, x - d * 8 * k, y + 12 * k)
                love.graphics.setLineWidth(1)
            end
        end
        if b.act >= 3 or b.embrace then                          -- its photophores
            for i = 0, 7 do
                local y = b.cy - 20 * S - i * 22 * S
                for sd = -1, 1, 2 do
                    local x = b.cx + sd * (wHead - (wHead - wTop) * (i / 8)) * 0.85
                    col(C.photo, 0.5 + 0.5 * math.sin(t * 5 + i))
                    love.graphics.circle("fill", x, y, 4 * k)
                end
            end
        end
        for i = 1, (art and app.sprites:has("boss_dread_arm", "idle")) and 0 or 6 do   -- the hanging arms
            local a0 = (i - 3.5) * 0.28
            local x0, y0 = b.cx + math.sin(a0) * 40 * S, b.cy + 30 * S
            local px2, py2 = x0, y0
            col(C.arm)
            love.graphics.setLineWidth(9 * k)
            for s = 1, 6 do
                local x = x0 + math.sin(a0) * s * 14 * S + math.sin(t * 1.3 + i + s * 0.6) * 10 * k
                local y = y0 + s * 16 * S
                love.graphics.line(px2, py2, x, y)
                px2, py2 = x, y
            end
            love.graphics.setLineWidth(1)
        end
    end
    if art then fx.drawDreadArt(state, b, false, px, py) end
    -- The gripping arms on the walls.
    if b.arena and not (art and app.sprites:has("boss_dread_wall", "idle")) then
        for i = 1, 2 do
            local x = (i == 1) and b.arena.left or b.arena.right
            if x > 1 and x < W.w - 1 and not P["arm" .. i].dead then
                local r = T.walls.r * S
                col(C.arm)
                love.graphics.rectangle("fill", x - r, W.top - 20, 2 * r, W.bottom - W.top + 40)
                col(C.sucker, 0.8)
                for y = W.top, W.bottom, 26 * k do love.graphics.circle("fill", x + ((i == 1) and r * 0.6 or -r * 0.6), y, 5 * k) end
                if P["arm" .. i].flash then col(IVORY, 0.5); love.graphics.rectangle("fill", x - r, W.top, 2 * r, W.bottom - W.top) end
            end
        end
    end
    -- The reaching arms (the Gaze's) and the clubs.
    for i = 1, 2 do
        local a = not (art and app.sprites:has("boss_dread_arm", "idle")) and b.arms[i]
        if a then
            col(C.arm)
            love.graphics.setLineWidth(18 * k)
            love.graphics.line(a.x0, a.y0, a.x1, a.y1)
            love.graphics.setLineWidth(1)
            col(a.lodged and C.sucker or C.skin, 1)
            love.graphics.circle("fill", a.x1, a.y1, 16 * k)
        end
    end
    for _, c in pairs((art and app.sprites:has("boss_dread_club", "idle")) and {} or (b.clubs or {})) do
        col(C.arm)
        love.graphics.setLineWidth(8 * k)
        love.graphics.line(c.x0, c.y0, c.x, c.y)
        love.graphics.setLineWidth(1)
        col(c.retracting and C.sucker or C.skin)
        love.graphics.circle("fill", c.x, c.y, T.spear.r * k)
    end
    -- The beak (from the Grapple), opening as it pulls.
    if inView and not P.beak.dead and not (art and app.sprites:has("boss_dread_beak", "closed")) then
        local bx, by, br = b.cx + T.beak[1] * S, b.cy + T.beak[2] * S, T.beak[3] * S
        local m = b.move
        local gape = (m and m.kind == "beak" and m.stage == "tell") and math.min(1, m.t / m.tell) or 0
        col(C.beak)
        love.graphics.polygon("fill", bx - br, by - br * 0.2 - gape * br * 0.6, bx + br, by - br * 0.2 - gape * br * 0.6, bx, by + br * 0.3 - gape * br)
        love.graphics.polygon("fill", bx - br * 0.8, by + br * 0.2 + gape * br * 0.6, bx + br * 0.8, by + br * 0.2 + gape * br * 0.6, bx, by + br + gape * br)
        if P.beak.flash then col(IVORY, 0.6); love.graphics.circle("fill", bx, by, br) end
    end
    -- The decoy eyes (Ink Bloom).
    local function eye(x, y, r, open, real)
        col(C.sclera)
        love.graphics.ellipse("fill", x, y, r * 1.35, r)
        col(C.iris, real and 1 or 0.55)
        love.graphics.circle("fill", x, y, r * 0.75 * open)
        local dx, dy = px - x, py - y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        col(C.sclera)
        love.graphics.ellipse("fill", x + dx / d * r * 0.3, y + dy / d * r * 0.3, r * 0.14, r * 0.6 * open)
        if open < 1 then                                          -- its lids
            col(C.lid)
            love.graphics.rectangle("fill", x - r * 1.4, y - r * 1.05, r * 2.8, r * (1 - open))
            love.graphics.rectangle("fill", x - r * 1.4, y + r * 1.05 - r * (1 - open), r * 2.8, r * (1 - open))
        end
    end
    if not (art and app.sprites:has("boss_dread_decoy", "idle")) then
        for _, d in ipairs(b.decoys or {}) do eye(d.x, d.y, T.eye.r * S * 0.6, 1, false) end
    end
    -- The eye: lidded but for its openings, wide when open.
    local open = (b.open or 0) > 0 or b.embrace or b.finale
    local lidK = (b.entering > 0) and b.eyeOpen or (open and 1 or 0.45)
    if not art then eye(b.cx, b.cy, T.eye.r * S, lidK, true) end
    if open then
        love.graphics.setBlendMode("add")
        col(C.iris, 0.5 + 0.4 * math.sin(t * 9))
        love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, 3 * k, 3 * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
    if P.eye.flash and not art then col(IVORY, 0.55); love.graphics.circle("fill", b.cx, b.cy, T.eye.r * S) end
    -- The finale: the eye bursts in light.
    if b.finale then
        local u = b.finale.t / T.finale
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 0.95, 0.85, math.max(0, 1 - u))
        love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, (4 + u * 40) * k, (4 + u * 40) * k, 16, 16)
        love.graphics.setBlendMode("alpha")
    end
end

-- What can hurt you, over the dark: the Gaze's light and its mark, the
-- beak's pull, the slams and their shadows, the spear, the sweeps (only the
-- suckers of the arms in the dark), the Embrace's ring with its gaps.
function fx.drawDreadHazards(b, t)
    local C = fx.DREAD
    local k = b.k
    if b.gaze then
        local g = b.gaze
        local dx, dy = g.x - b.cx, g.y - b.cy
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / d, dx / d
        local e = app.sprites and app.sprites.entities.boss_dread_fx
        local cone = e and (e.anims.cone_glow or e.anims.cone)
        if cone then
            -- The drawn light (its meta.beam: apex at frame (24, 0), base at
            -- (24, 160), half 24 across), from the eye to the mark.
            local fr = app.sprites:frameAt("boss_dread_fx", "cone", t)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 1, 1, g.locked and 1 or 0.7)
            love.graphics.draw(e.image, cone.quads[fr] or cone.quads[1], b.cx, b.cy, math.atan2(dy, dx) - math.pi / 2,
                g.r / 24, d / 160, 24, 0)
            love.graphics.setBlendMode("alpha")
        else
            love.graphics.setBlendMode("add")
            love.graphics.setColor(C.iris[1], C.iris[2], C.iris[3], g.locked and 0.22 or 0.12)
            love.graphics.polygon("fill", b.cx, b.cy, g.x + nx * g.r, g.y + ny * g.r, g.x - nx * g.r, g.y - ny * g.r)
            love.graphics.setBlendMode("alpha")
        end
        if not fx.markerRing(g.x, g.y, g.r, g.locked, t, 17) then
            local c = g.locked and CORAL or AMBER
            love.graphics.setColor(c[1], c[2], c[3], 0.9)
            love.graphics.setLineWidth(3)
            love.graphics.circle("line", g.x, g.y, g.r)
            love.graphics.setLineWidth(1)
        end
    end
    if b.marker and b.marker.kind == "beak" and fx.markerRing(b.marker.x, b.marker.y, b.marker.r, b.marker.locked, t, 19) then
        -- (drawn in the ring pieces)
    elseif b.marker and b.marker.kind == "beak" then
        local m = b.marker
        local c = m.locked and CORAL or AMBER
        love.graphics.setColor(c[1], c[2], c[3], 0.85)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", m.x, m.y, m.r)
        love.graphics.setLineWidth(1)
    end
    for _, z in ipairs(b.hazards) do
        local u = z.life > 0 and math.min(1, z.t / z.life) or 0
        if z.kind == "shadow" and app.sprites and app.sprites:has("boss_shadow", "grow") then
            -- where an arm (or a decoy's strike) lands: the shadow growing,
            -- the lock ring tightening (as the eel's slams)
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, u), z.x, z.y + 6, 0, z.r / 45, z.r / 45, 0.6)
            local n = Effects.ringPieces(0, "lock", z.r * (0.4 + 0.6 * u) / Sprites.SCALE, 7.5, 0, math.floor(z.x))
            Effects.drawPieces("boss_ring", n, z.x, z.y, t, 0.8, fx.light.glow, 0.4)
        elseif z.kind == "spear" and fx.bandTiles("live", z.x0, z.y0, z.x1, z.y1, z.r * 2 / 72, t, 23) then
            -- (the club's spear: the live lane's crackle along its line)
        elseif z.kind == "shadow" then
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.25 + 0.35 * u)
            love.graphics.circle("fill", z.x, z.y, z.r * (0.4 + 0.6 * u))
            love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.9)
            love.graphics.circle("line", z.x, z.y, z.r)
        elseif (z.kind == "slam" or z.kind == "chomp") and app.sprites and app.sprites:has("boss_dread_fx", z.kind) then
            -- (drawn about 23 px across the slam, 19 the chomp: scaled to the
            -- hazard, played once over its life)
            local across = (z.kind == "slam") and 23 or 19
            local sc = z.r / (across * Sprites.SCALE)
            local tt = u * app.sprites:duration("boss_dread_fx", z.kind)
            local fr = app.sprites:frameAt("boss_dread_fx", z.kind, tt)
            app.sprites:drawScaled("boss_dread_fx", z.kind, fr, z.x, z.y, 0, sc, 1)
            if app.sprites:has("boss_dread_fx", z.kind .. "_glow") then
                love.graphics.setBlendMode("add")
                app.sprites:drawScaled("boss_dread_fx", z.kind .. "_glow", fr, z.x, z.y, 0, sc, math.min(1, fx.light.glow * 1.3))
                love.graphics.setBlendMode("alpha")
            end
        elseif z.kind == "slam" or z.kind == "chomp" then
            love.graphics.setColor(1, 0.35, 0.35, 0.7 * (1 - u))
            love.graphics.circle("fill", z.x, z.y, z.r)
        elseif z.kind == "spear" then
            love.graphics.setColor(1, 0.35, 0.35, 0.8 * (1 - u))
            love.graphics.setLineWidth(z.r * 2)
            love.graphics.line(z.x0, z.y0, z.x1, z.y1)
            love.graphics.setLineWidth(1)
        elseif z.kind == "sweep" and app.sprites and app.sprites:has("boss_dread_arm", "idle") then
            local anim = z.dark and "dark" or "idle"
            local top, bottom = b.world.top - 20, b.world.bottom + 20
            fx.dreadArmLine("sweep" .. tostring(_), z.x, top, z.x, bottom, anim, t, z.w / 2, 1, false)
            fx.dreadArmLine("sweep" .. tostring(_), z.x, top, z.x, bottom, anim, t, z.w / 2, math.min(1, fx.light.glow * 1.3), true)
        elseif z.kind == "sweep" then
            if not z.dark then
                love.graphics.setColor(C.arm[1], C.arm[2], C.arm[3], 0.95)
                love.graphics.rectangle("fill", z.x - z.w / 2, b.world.top, z.w, b.world.bottom - b.world.top)
            end
            love.graphics.setColor(C.sucker[1], C.sucker[2], C.sucker[3], 0.9)
            for y = b.world.top, b.world.bottom, 24 * k do love.graphics.circle("fill", z.x, y, 5 * k) end
        elseif z.kind == "ring" then
            local n = 72
            love.graphics.setLineWidth(z.thick)
            love.graphics.setColor(C.arm[1], C.arm[2], C.arm[3], 0.95)
            for i = 0, n - 1 do
                local a = i / n * 2 * math.pi
                local inGap = false
                for g = 0, z.gaps - 1 do
                    local off = (a - (z.gapA + g * 2 * math.pi / z.gaps) + math.pi) % (2 * math.pi) - math.pi
                    if math.abs(off) <= z.gap / 2 then inGap = true end
                end
                if not inGap then
                    local a2 = (i + 1) / n * 2 * math.pi
                    love.graphics.line(z.x + math.cos(a) * z.r, z.y + math.sin(a) * z.r, z.x + math.cos(a2) * z.r, z.y + math.sin(a2) * z.r)
                end
            end
            love.graphics.setLineWidth(1)
            love.graphics.setColor(C.sucker[1], C.sucker[2], C.sucker[3], 0.9)
            for i = 0, n - 1, 3 do
                local a = i / n * 2 * math.pi
                love.graphics.circle("fill", z.x + math.cos(a) * (z.r - z.thick * 0.3), z.y + math.sin(a) * (z.r - z.thick * 0.3), 4 * k)
            end
        end
    end
end

-- Its light over the dark (the boss's glow pass): the eye, the photophores.
function fx.drawDreadGlow(b, t)
    local C = fx.DREAD
    if fx.dreadArt() then
        local look = fx.dreadLook or {}
        fx.drawDreadArt(nil, b, true, look[1], look[2])
    end
    love.graphics.setBlendMode("add")
    love.graphics.setColor(C.iris[1], C.iris[2], C.iris[3], 0.35)
    love.graphics.draw(fx.glowTex(), b.cx, b.cy, 0, 2.2 * b.k, 2.2 * b.k, 16, 16)
    love.graphics.setBlendMode("alpha")
end

function fx.drawSquid(state, ox, oy, alpha)
    local b = state.boss
    if b and b.dread then return fx.drawDread(state, ox, oy, alpha) end
    local Q, T = fx.SQUID, require("squid").T
    local Squid = require("squid")
    local t = now()
    local S = b.S
    if ox then
        love.graphics.setColor(0, 0, 0, alpha or 0.3)
        love.graphics.ellipse("fill", b.cx + ox, b.cy + oy, T.mantle.w * S * 0.5, T.mantle.w * S * 0.2)
        return
    end
    love.graphics.setBlendMode(ui.splitBlend())
    local mx, my = Squid.at(b, 0, -30)                         -- (the mantle, turned with it)
    fx.drawAura(mx, my, T.mantle.h * S * 0.8)
    love.graphics.setBlendMode("alpha")
    if fx.squidArt() then return fx.drawSquidArt(b, t) end
    -- The limbs.
    for _, p in ipairs(b.list) do
        if p.chain and not p.dead then
            local c = p.chain
            local base = (p.tentacle and T.tentacles.r or T.arms.r) * S
            for i = 2, c.n do
                local f = (i - 2) / math.max(1, c.n - 2)
                local w = base * (1.1 - 0.6 * f)
                local col = Q.arm
                if p.armed then col = fx.EMBER elseif p.tell then col = fx.SHOT_GLOW end
                love.graphics.setLineWidth(w * 2)
                love.graphics.setColor(col[1], col[2], col[3], 1)
                love.graphics.line(c.x[i - 1], c.y[i - 1], c.x[i], c.y[i])
                if i % 2 == 0 then
                    love.graphics.setColor(Q.sucker[1], Q.sucker[2], Q.sucker[3], 0.8)
                    love.graphics.circle("fill", c.x[i], c.y[i], math.max(1.5, w * 0.35), 6)
                end
            end
            if p.tentacle then                                -- the club
                love.graphics.setColor((p.armed and fx.EMBER or Q.skin)[1], (p.armed and fx.EMBER or Q.skin)[2], (p.armed and fx.EMBER or Q.skin)[3], 1)
                love.graphics.circle("fill", c.x[c.n], c.y[c.n], T.tentacles.club * S * 0.6, 12)
            end
            if p.flash then
                love.graphics.setColor(1, 1, 1, 0.7)
                love.graphics.setLineWidth(base * 2)
                love.graphics.line(c.x[1], c.y[1], c.x[c.n], c.y[c.n])
            end
            love.graphics.setLineWidth(1)
        end
    end
    -- The mantle, its fins, flashing on the clock.
    local mx, my, mw, mh = b.cx + T.mantleBox[1] * S, b.cy + T.mantleBox[2] * S, T.mantleBox[3] * S, T.mantleBox[4] * S
    local fl = b.flash or 0
    local blanch = b.blanch or 0
    local r = Q.mantle[1] + (1 - Q.mantle[1]) * (fl * 0.6 + blanch)
    local g = Q.mantle[2] + (0.9 - Q.mantle[2]) * (fl * 0.2 + blanch)
    local bl = Q.mantle[3] + (0.9 - Q.mantle[3]) * (fl * 0.25 + blanch)
    for i = 1, 2 do
        local f = b.parts["fin" .. i]
        if not f.dead then
            local x, y, w, h = b.cx + T.fins[i][1] * S, b.cy + T.fins[i][2] * S, T.fins[i][3] * S, T.fins[i][4] * S
            love.graphics.setColor(Q.skin[1], Q.skin[2], Q.skin[3], 1)
            love.graphics.polygon("fill", x, y + h, x + w / 2, y, x + w, y + h)
        end
    end
    love.graphics.setColor(r, g, bl, 1)
    love.graphics.ellipse("fill", mx + mw / 2, my + mh / 2, mw / 2, mh / 2, 28)
    -- chromatophore bands (the rain's tell runs them down the mantle)
    for k = 1, 5 do
        local y = my + mh * (k / 6)
        local lit = b.bands and (k / 5 <= b.bands) and 1 or 0.35
        love.graphics.setColor(Q.skin[1], Q.skin[2] * 0.8, Q.skin[3], lit)
        love.graphics.ellipse("fill", mx + mw / 2, y, mw * 0.42, mh * 0.04, 16)
    end
    if b.parts.mantle.flash then love.graphics.setColor(1, 1, 1, 0.5); love.graphics.ellipse("fill", mx + mw / 2, my + mh / 2, mw / 2, mh / 2, 28) end
    -- The head and eye.
    local ex, ey, ew, eh = b.cx + T.eye[1] * S, b.cy + T.eye[2] * S, T.eye[3] * S, T.eye[4] * S
    love.graphics.setColor(Q.skin[1], Q.skin[2], Q.skin[3], 1)
    love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.75, eh * 0.9, 20)
    local open = (b.open or 0) > 0
    if open then
        love.graphics.setColor(Q.eye[1], Q.eye[2], Q.eye[3], 0.75 + 0.25 * math.sin(t * 9))
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.42, 16)
        love.graphics.setColor(0.05, 0.02, 0.03, 1)
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.12, eh * 0.32, 10)
    else
        love.graphics.setColor(Q.lid[1], Q.lid[2], Q.lid[3], 1)
        love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.18, 16)
    end
    if b.parts.eye.flash then love.graphics.setColor(1, 1, 1, 0.6); love.graphics.ellipse("fill", ex + ew / 2, ey + eh / 2, ew * 0.42, eh * 0.42, 16) end
    -- the funnel
    if not b.parts.funnel.dead then
        local fx0, fy0, fw, fh = b.cx + T.funnel[1] * S, b.cy + T.funnel[2] * S, T.funnel[3] * S, T.funnel[4] * S
        love.graphics.setColor(Q.mantle[1], Q.mantle[2], Q.mantle[3], 1)
        love.graphics.rectangle("fill", fx0, fy0, fw, fh, 4, 4)
    end
end

-- The squid's markers and hazards (over everything: drawWorld).
-- One of the squid's hazard sprites (art/src/boss_squid_*.lua), its glow
-- added over it; false when the sheet is not loaded (then the shapes below).
function fx.squidHazardArt(name, anim, fr, x, y, sc, flipX)
    if not (app.sprites and app.sprites:has(name, anim)) then return false end
    app.sprites:drawScaled(name, anim, fr, x, y, 0, sc, 1, flipX)
    if app.sprites:has(name, anim .. "_glow") then
        love.graphics.setBlendMode("add")
        app.sprites:drawScaled(name, anim .. "_glow", fr, x, y, 0, sc, fx.light.glow, flipX)
        love.graphics.setBlendMode("alpha")
    end
    return true
end

function fx.drawSquidHazards(b, t)
    if b.dread then return fx.drawDreadHazards(b, t) end
    local S = Sprites.SCALE
    for _, z in ipairs(b.hazards) do
        -- The art (boss_squid_bar, _ink, _fx): the sweep's arm in tiles with
        -- its tip leading, the ink decoy churning and then popping, the
        -- beak's snap, the club's hit; scaled to each hazard.
        local drawn = false
        if z.kind == "bar" and app.sprites and app.sprites:has("boss_squid_bar", "tile") then
            local e = app.sprites.entities.boss_squid_bar
            local sc = z.thick / (e.h or 24) / S
            local tw = 60 * S * sc                                    -- (a tile: 60 art px)
            local left = z.vx < 0                                     -- (leading to the left: mirrored)
            local n = math.max(1, math.floor((z.len - tw) / tw + 0.5))
            local fr = app.sprites:frameAt("boss_squid_bar", "tile", z.t)
            local x0 = left and (z.x + z.len / 2) or (z.x - z.len / 2)
            local step = left and -tw or tw
            for i = 0, n - 1 do fx.squidHazardArt("boss_squid_bar", "tile", fr, x0 + i * step, z.y, sc, left) end
            fx.squidHazardArt("boss_squid_bar", "tip", app.sprites:frameAt("boss_squid_bar", "tip", z.t), x0 + n * step, z.y, sc, left)
            drawn = true
        elseif z.kind == "ink" and app.sprites and app.sprites:has("boss_squid_ink", "churn") then
            -- (its ellipse, r x 1.4r, fills the art's 40 x 56 frame)
            local sc = (2 * z.r) / (40 * S)
            local pop = app.sprites.entities.boss_squid_ink.anims.pop
            local popT = (pop and pop.total) or 0.3
            if pop and z.life - z.t <= popT then
                drawn = fx.squidHazardArt("boss_squid_ink", "pop", app.sprites:frameAt("boss_squid_ink", "pop", popT - (z.life - z.t)), z.x, z.y, sc)
            else
                drawn = fx.squidHazardArt("boss_squid_ink", "churn", app.sprites:frameAt("boss_squid_ink", "churn", z.t), z.x, z.y, sc)
            end
        elseif z.kind == "snap" then
            drawn = fx.squidHazardArt("boss_squid_fx", "snap", app.sprites and app.sprites:has("boss_squid_fx", "snap")
                and app.sprites:frameAt("boss_squid_fx", "snap", z.t) or 1, z.x, z.y, z.r / (40 * S))
        elseif z.kind == "club" and z.t >= 0 then
            drawn = fx.squidHazardArt("boss_squid_fx", "club_hit", app.sprites and app.sprites:has("boss_squid_fx", "club_hit")
                and app.sprites:frameAt("boss_squid_fx", "club_hit", z.t) or 1, z.x, z.y, z.r / (9 * S))
        end
        if drawn then
            -- (the art)
        elseif z.kind == "bar" then
            local Q = fx.SQUID
            love.graphics.setColor(Q.arm[1], Q.arm[2], Q.arm[3], 1)
            love.graphics.rectangle("fill", z.x - z.len / 2, z.y - z.thick / 2, z.len, z.thick, 12, 12)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.9)
            love.graphics.setLineWidth(3)
            love.graphics.rectangle("line", z.x - z.len / 2, z.y - z.thick / 2, z.len, z.thick, 12, 12)
            love.graphics.setLineWidth(1)
            love.graphics.setColor(Q.sucker[1], Q.sucker[2], Q.sucker[3], 0.9)
            for k = 0, 9 do
                love.graphics.circle("fill", z.x - z.len / 2 + (k + 0.5) / 10 * z.len, z.y + z.thick * 0.25, 4, 8)
            end
        elseif z.kind == "club" then
            if z.t < 0 then
                local u = 1 + z.t / 0.6
                love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * u)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", z.x, z.y, z.r, 20)
                love.graphics.setLineWidth(1)
            else
                love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.8)
                love.graphics.circle("fill", z.x, z.y, z.r, 20)
            end
        elseif z.kind == "snap" then
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5)
            love.graphics.circle("fill", z.x, z.y, z.r, 32)
        elseif z.kind == "ink" then
            local fade = math.min(1, (z.life - z.t) / 0.5)
            love.graphics.setColor(fx.INK[1], fx.INK[2], fx.INK[3], 0.85 * fade)
            love.graphics.ellipse("fill", z.x, z.y, z.r, z.r * 1.4, 20)
            love.graphics.setColor(VIOLET[1], VIOLET[2], VIOLET[3], 0.4 * fade)
            love.graphics.ellipse("line", z.x, z.y, z.r, z.r * 1.4, 20)
        end
    end
    local m = b.marker
    if m and m.kind == "ball" and fx.markerRing(m.x, m.y, m.r, m.locked, now(), 13) then m = nil end
    if m and m.kind == "ball" then
        local c = m.locked and fx.SHOT_GLOW or IVORY
        love.graphics.setColor(c[1], c[2], c[3], m.locked and 0.9 or 0.5)
        love.graphics.setLineWidth(m.locked and 3 or 2)
        love.graphics.circle("line", m.x, m.y, m.r, 40)
        love.graphics.setLineWidth(1)
    end
end

-- A rigged boss's hazards, markers and lane, drawn with the enemy shots over
-- everything (drawWorld).
function fx.drawBossHazards(state)
    local b = state.boss
    if not (b and b.rig and b.hazards) then return end
    local t = now()
    local rig = b.def.rig
    if rig == "eel" then fx.drawEelHazards(b, t)
    elseif rig == "squid" then fx.drawSquidHazards(b, t)
    else fx.drawJellyHazards(b, t) end
    if rig == "eel" or rig == "squid" then fx.drawBossCrackle(b, t) end   -- (where it kills)
    if b.lane then fx.drawBossLane(b, t) end
    fx.drawBossLanes(b, t)
    fx.drawBossMarks(b, t)
    fx.drawBossChannel(b, t)
end

-- The bosses' painted lanes (bosskit.lua): through the warning a line that
-- brightens, ticked along its length; live, a band that crackles (an ink
-- lane dark, with a magenta rim).
function fx.drawBossLanes(b, t)
    if not (b.lanes and #b.lanes > 0) then return end
    if app.sprites and app.sprites:has("boss_lane", "warn") then
        -- (the art: warning tiles by progress, then the live crackle, or ink)
        for i, z in ipairs(b.lanes) do
            local ux, uy = math.cos(z.a), math.sin(z.a)
            local x0, y0, x1, y1 = z.x - ux * z.half, z.y - uy * z.half, z.x + ux * z.half, z.y + uy * z.half
            local sy = z.w / 72
            if not z.on then
                local fr = fx.progressFrame(4, z.t / math.max(z.warn, 1e-6))
                local dx, dy = x1 - x0, y1 - y0
                local len = math.sqrt(dx * dx + dy * dy)
                local step, a = 32 * Sprites.SCALE, z.a
                for k = 0, math.ceil(len / step) - 1 do
                    fx.bossFx("boss_lane", "warn", fr, x0 + ux * k * step, y0 + uy * k * step, a, 1, sy)
                end
            else
                fx.bandTiles((z.look == "ink") and "ink" or "live", x0, y0, x1, y1, sy, t, i * 31)
            end
        end
        return
    end
    local G = fx.SHOT_GLOW
    local seed = app.settings.reducedMotion and 0 or math.floor(t * 18)
    for _, z in ipairs(b.lanes) do
        local ux, uy = math.cos(z.a), math.sin(z.a)
        local x0, y0, x1, y1 = z.x - ux * z.half, z.y - uy * z.half, z.x + ux * z.half, z.y + uy * z.half
        local nx, ny = -uy * z.w / 2, ux * z.w / 2
        if not z.on then
            local u = math.min(1, z.t / math.max(z.warn, 1e-6))
            love.graphics.setColor(G[1], G[2], G[3], 0.12 + 0.28 * u)
            love.graphics.polygon("fill", x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny)
            love.graphics.setColor(G[1], G[2], G[3], 0.35 + 0.6 * u)
            love.graphics.setLineWidth(2)
            love.graphics.line(x0 + nx, y0 + ny, x1 + nx, y1 + ny)
            love.graphics.line(x0 - nx, y0 - ny, x1 - nx, y1 - ny)
            love.graphics.setLineWidth(1)
        else
            local ink = z.look == "ink"
            local body = ink and fx.INK or G
            love.graphics.setColor(body[1], body[2], body[3], ink and 0.85 or 0.6)
            love.graphics.polygon("fill", x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny)
            love.graphics.setColor(ink and G[1] or IVORY[1], ink and G[2] or IVORY[2], ink and G[3] or IVORY[3], 0.95)
            local len = 2 * z.half
            for d = 0, len, 18 do
                local px, py = x0 + ux * d, y0 + uy * d
                local j = (fx.hash01(math.floor(d) + seed * 13) - 0.5) * z.w * 0.7
                love.graphics.rectangle("fill", math.floor(px - uy * j) - 2, math.floor(py + ux * j) - 2, 4, 4)
            end
        end
    end
end

-- The bosses' marks (bosskit.lua): through the fuse a ring that fills
-- toward its burst, then the burst crackles (what hurts crackles).
-- The bosses' effects in their hand-drawn art (art/src/boss_mark, boss_lane,
-- boss_shadow, boss_ring; their headers hold each contract): a frame, its
-- glow added at the music's light. False when the sheet is not loaded (then
-- the shapes as before).
function fx.bossFx(name, anim, frame, x, y, rot, sx, sy, alpha)
    if not (app.sprites and app.sprites:has(name, anim)) then return false end
    local e = app.sprites.entities[name]
    local a = e.anims[anim]
    local q = a.quads[frame] or a.quads[1]
    local S = Sprites.SCALE
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(e.image, q, x, y, rot or 0, S * sx, S * (sy or sx), e.ax, e.ay)
    local g = e.anims[anim .. "_glow"]
    if g then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 1, 1, (alpha or 1) * fx.light.glow)
        love.graphics.draw(e.image, g.quads[frame] or g.quads[1], x, y, rot or 0, S * sx, S * (sy or sx), e.ax, e.ay)
        love.graphics.setBlendMode("alpha")
    end
    return true
end
-- A progress frame: 1..n as u runs 0..1 (the sheets' "picked by progress").
function fx.progressFrame(n, u) return math.max(1, math.min(n, 1 + math.floor(n * u))) end

-- A boss's marker in the drawn ring pieces (boss_ring; STYLE.md "Boss area
-- effects"; art/QUEUE.md job 11): track pieces while it follows you, lock
-- pieces once it is set; turn spins it. False when the sheet is missing.
function fx.markerRing(x, y, r, locked, t, seed, turn)
    if not (app.sprites and app.sprites:has("boss_ring", "track_n")) then return false end
    local n = Effects.ringPieces(0, locked and "lock" or "track", r / Sprites.SCALE, 7.5, turn or 0, seed or 0)
    Effects.drawPieces("boss_ring", n, x, y, t, locked and 0.9 or 0.7, fx.light.glow, locked and 0.5 or 0.3)
    return true
end
-- The same along an arc from angle a0 to a1 (rad, in the water).
function fx.markerArc(x, y, r, a0, a1, locked, t, seed)
    if not (app.sprites and app.sprites:has("boss_ring", "track_n")) then return false end
    local R = r / Sprites.SCALE
    local count = math.max(2, math.floor(math.abs(a1 - a0) * R / 7.5 + 0.5))
    local n = 0
    for k = 0, count do
        local a = a0 + (a1 - a0) * k / count
        n = Effects.piece(n + 1, locked and "lock" or "track", a + math.pi / 2, math.cos(a) * R, math.sin(a) * R,
            Effects.hash(seed or 0, k) * 2)
    end
    Effects.drawPieces("boss_ring", n, x, y, t, locked and 0.9 or 0.7, fx.light.glow, locked and 0.5 or 0.3)
    return true
end

-- Tiles laid along a band from (x0, y0) to (x1, y1), turned to it, scaled
-- across by sy (the boss_lane tiles: 32 art px each).
function fx.bandTiles(anim, x0, y0, x1, y1, sy, t, seed)
    local dx, dy = x1 - x0, y1 - y0
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 or not (app.sprites and app.sprites:has("boss_lane", anim)) then return false end
    local ux, uy, a = dx / len, dy / len, math.atan2(dy, dx)
    local step = 32 * Sprites.SCALE
    local n = math.ceil(len / step)
    for i = 0, n - 1 do
        local fr = app.sprites:frameAt("boss_lane", anim, t + fx.hash01(i * 7 + (seed or 0)) * 0.6)
        fx.bossFx("boss_lane", anim, fr, x0 + ux * i * step, y0 + uy * i * step, a, 1, sy)
    end
    return true
end

function fx.drawBossMarks(b, t)
    if not (b.marks and #b.marks > 0) then return end
    if app.sprites and app.sprites:has("boss_mark", "fuse") then
        -- (the art: the fuse by its progress, then the burst played once)
        local M = require("bosskit").T.marks
        for _, m in ipairs(b.marks) do
            local k = m.r / 60
            if not m.live then
                fx.bossFx("boss_mark", "fuse", fx.progressFrame(4, m.t / M.fuse), m.x, m.y, 0, k)
            else
                fx.bossFx("boss_mark", "burst", app.sprites:frameAt("boss_mark", "burst", m.t - M.fuse), m.x, m.y, 0, k)
            end
        end
        return
    end
    local M = require("bosskit").T.marks
    local G = fx.SHOT_GLOW
    local calm = app.settings.reducedMotion
    for _, m in ipairs(b.marks) do
        local x, y, r = math.floor(m.x), math.floor(m.y), m.r
        if not m.live then
            local u = math.min(1, m.t / M.fuse)
            love.graphics.setColor(G[1], G[2], G[3], 0.12 + 0.2 * u)
            love.graphics.circle("fill", x, y, r * u, 28)
            love.graphics.setLineWidth(2)
            love.graphics.setColor(G[1], G[2], G[3], 0.55 + 0.45 * u)
            love.graphics.circle("line", x, y, r, 28)
            love.graphics.setLineWidth(1)
        else
            local k = 1 - (m.t - M.fuse) / M.burst
            love.graphics.setColor(G[1], G[2], G[3], 0.55 * k)
            love.graphics.circle("fill", x, y, r, 28)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9 * k)
            local seed = calm and 0 or math.floor(t * 20)
            for a = 1, 7 do
                local h = fx.hash01(a * 13 + seed + math.floor(m.x))
                local ang = h * 2 * math.pi
                local rr = r * (0.4 + 0.6 * fx.hash01(a * 7 + seed))
                love.graphics.line(x, y, math.floor(x + math.cos(ang) * rr), math.floor(y + math.sin(ang) * rr))
            end
        end
    end
end

-- A boss channelling (bosskit.lua): a ring round it, filling as the
-- channel runs, with a pip for each dash bite still needed to break it.
function fx.drawBossChannel(b, t)
    local c = b.channel
    if not c then return end
    local need = require("bosskit").T.channel.bites
    local x, y, w, h = Boss.box(b, b.parts.core)
    local cx, cy, r = x + w / 2, y + h / 2, math.max(w, h) * 0.62
    if app.sprites and app.sprites:has("boss_ring", "bite") then
        -- the art: the channel's ember ring, a fang over it a bite to break it
        local n = Effects.ringPieces(0, "channel", r / Sprites.SCALE, 8, t * 0.3, 3)
        Effects.drawPieces("boss_ring", n, cx, cy, t, 0.9, fx.light.glow, 0.5)
        for i = 1, need do
            local a = -math.pi / 2 + (i - (need + 1) / 2) * 0.32
            fx.bossFx("boss_ring", (i <= c.bites) and "bite_done" or "bite", 1, cx + math.cos(a) * (r + 16),
                cy + math.sin(a) * (r + 16), 0, 1)
        end
        return
    end
    love.graphics.setLineWidth(3)
    love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.5 + 0.4 * math.sin(t * 9))
    love.graphics.circle("line", cx, cy, r, 40)
    love.graphics.setLineWidth(1)
    for i = 1, need do
        local a = -math.pi / 2 + (i - (need + 1) / 2) * 0.32
        local px, py = cx + math.cos(a) * (r + 14), cy + math.sin(a) * (r + 14)
        local done = i <= c.bites
        local col = done and MINT or IVORY
        love.graphics.setColor(col[1], col[2], col[3], done and 1 or 0.75)
        love.graphics.rectangle(done and "fill" or "line", math.floor(px) - 5, math.floor(py) - 5, 10, 10)
    end
end

-- The jellyfish's marker: where a grab's tips will close (tracking, then
-- locked: the dash's cue).
function fx.drawJellyHazards(b, t)
    local J = fx.JELLY
    local mv = b.move
    -- The curtain: a column of crackling tips, wall to wall, but its gap.
    local z = mv and mv.kind == "curtain" and mv.wall
    if z then
        local W = app.game and app.game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        local g0, g1 = z.gapY - z.gap / 2, z.gapY + z.gap / 2
        local seed = app.settings.reducedMotion and 0 or math.floor(t * 18)
        -- (its crackle is drawn with the tips': fx.drawJellyCrackle)
        if app.sprites and app.sprites:has("boss_lane", "curtain") then
            -- the art: the column from each wall to the gap, frayed at it
            local sy = z.thick / 26
            local step = 32 * Sprites.SCALE
            local function column(ya, yb, dir)              -- (dir: +1 down toward the gap from the top)
                local len = math.abs(yb - ya) - 12 * Sprites.SCALE
                if len <= 0 then return end
                local n = math.max(1, math.floor(len / step))
                local a = (dir > 0) and math.pi / 2 or -math.pi / 2
                for k = 0, n - 1 do
                    local fr = app.sprites:frameAt("boss_lane", "curtain", t + fx.hash01(k * 5 + dir) * 0.4)
                    fx.bossFx("boss_lane", "curtain", fr, z.x, ya + dir * k * step, a, 1, sy)
                end
                fx.bossFx("boss_lane", "curtain_end", app.sprites:frameAt("boss_lane", "curtain_end", t), z.x,
                    ya + dir * n * step, a, 1, sy)
            end
            column(top, g0, 1)
            column(bottom, g1, -1)
        else
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.22)
            love.graphics.rectangle("fill", z.x - z.thick / 2, top, z.thick, g0 - top)
            love.graphics.rectangle("fill", z.x - z.thick / 2, g1, z.thick, bottom - g1)
        end
        -- the gap's edges: bright ticks
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.9)
        love.graphics.rectangle("fill", z.x - 18, g0 - 3, 36, 3)
        love.graphics.rectangle("fill", z.x - 18, g1, 36, 3)
    end
    -- The stabs' shadows: growing where each will land.
    for _, sh in ipairs((mv and mv.shadows) or {}) do
        if sh.u and sh.x and app.sprites and app.sprites:has("boss_shadow", "grow") then
            -- the art: the shadow growing, the lock ring round where it lands
            fx.bossFx("boss_shadow", "grow", fx.progressFrame(5, sh.u), sh.x, sh.y + 6, 0, 1, 1, 0.6)
            local n = Effects.ringPieces(0, "lock", (10 + 34 * sh.u) / Sprites.SCALE, 7.5, 0, math.floor(sh.x))
            Effects.drawPieces("boss_ring", n, sh.x, sh.y, t, 0.8, fx.light.glow, 0.4)
        elseif sh.u and sh.x then
            love.graphics.setColor(0, 0, 0, 0.25 + 0.3 * sh.u)
            love.graphics.ellipse("fill", sh.x, sh.y + 6, 14 + 30 * sh.u, 6 + 12 * sh.u)
            love.graphics.setColor(fx.SHOT_GLOW[1], fx.SHOT_GLOW[2], fx.SHOT_GLOW[3], 0.4 + 0.6 * sh.u)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", sh.x, sh.y, 10 + 34 * sh.u, 20)
            love.graphics.setLineWidth(1)
        end
    end
    local m = b.marker
    if not m then return end
    local c = m.locked and J.lit or IVORY
    love.graphics.setColor(c[1], c[2], c[3], m.locked and 1 or 0.55)
    love.graphics.setLineWidth(m.locked and 3 or 2)
    if m.kind == "gap" then
        -- the curtain's start and gap, shown through its tell
        local W = app.game and app.game.world
        local top, bottom = W and W.top or 0, W and (W.zoneBottom or W.h) or VIEW_H
        for y = top, bottom, 24 do
            if y < m.y - m.gap / 2 or y > m.y + m.gap / 2 then love.graphics.line(m.x, y, m.x, y + 12) end
        end
        love.graphics.line(m.x - 24, m.y - m.gap / 2, m.x + 24, m.y - m.gap / 2)
        love.graphics.line(m.x - 24, m.y + m.gap / 2, m.x + 24, m.y + m.gap / 2)
        love.graphics.setLineWidth(1)
        return
    end
    local r = m.r or 52
    love.graphics.setLineWidth(1)
    if fx.markerRing(m.x, m.y, r, m.locked, t, 15, (m.locked or app.settings.reducedMotion) and 0 or t * 2) then return end
    love.graphics.setLineWidth(m.locked and 3 or 2)
    local n = 16
    for k = 0, n - 1 do
        if m.locked or k % 2 == 0 then
            local a1 = k / n * 2 * math.pi + ((m.locked or app.settings.reducedMotion) and 0 or t * 2)
            local a2 = a1 + math.pi / n
            love.graphics.line(m.x + math.cos(a1) * r, m.y + math.sin(a1) * r, m.x + math.cos(a2) * r, m.y + math.sin(a2) * r)
        end
    end
    love.graphics.setLineWidth(1)
end

-- The bell (art: boss_jelly_bell): under it a bloom of the beat's hue,
-- swelling on each kick; over the dome a wash of that hue, strobing (and
-- building as the overcharge tells); its glow layer haloed a pixel round in
-- the opposite hue; its core a bloom of its own, amber and burning while
-- open.
function fx.drawJellyBellArt(b, t, lightOnly)
    local Jelly = require("jelly")
    local name = "boss_jelly_bell"
    local m = b.move
    local anim = "idle"
    if m and m.kind == "jet" then anim = (m.stage == "tell") and "squeeze" or (m.stage == "go") and "jet" or "recoil"
    elseif (b.charge or 0) > 0 and not b.live then anim = "squeeze"
    elseif b.parts.bell.hp < b.parts.bell.max * 0.5 then anim = "damaged" end
    if not app.sprites:has(name, anim) then anim = "idle" end
    local frame = app.sprites:frameAt(name, anim, t)
    local L, k = fx.light, fx.strobeK()
    local open = Jelly.isOpen(b)
    local B = Jelly.T.bell
    local tex = fx.glowTex()
    local hue = L.hue + t * 0.05
    local c1, c2 = fx.jellyTint[1], fx.jellyTint[2]
    c1[1], c1[2], c1[3] = fx.hostileRainbow(hue)
    c2[1], c2[2], c2[3] = fx.hostileRainbow(hue + 0.5)
    local charge = b.charge or 0
    love.graphics.setBlendMode("add")
    local sw = B.w * b.S * (1.1 + 0.25 * L.beat * k) / 32 * 0.6
    local sh = B.h * b.S * (1.1 + 0.25 * L.beat * k) / 32 * 0.6
    love.graphics.setColor(c1[1], c1[2], c1[3], math.min(1, 0.22 + 0.3 * L.beat * k + 0.3 * charge))
    love.graphics.draw(tex, b.cx, b.cy, 0, sw, sh, 16, 16)
    if not lightOnly then
        love.graphics.setBlendMode("alpha")
        app.sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k, 1)
        love.graphics.setBlendMode("add")
    end
    -- (in the dark the wash is the dome's own light: stronger, so its body shows)
    app.sprites.tint = c1
    app.sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k,
        math.min(1, (lightOnly and 0.3 or 0.1) + 0.3 * L.beat * k + 0.4 * charge))
    if app.sprites:has(name, anim .. "_glow") then
        local px = Sprites.SCALE * b.k
        app.sprites.tint = c2
        for _, o in ipairs(fx.HALO4) do
            app.sprites:drawScaled(name, anim .. "_glow", frame, b.cx + o[1] * px, b.cy + o[2] * px, 0, b.k, 0.45 * L.glow)
        end
        app.sprites.tint = nil
        app.sprites:drawScaled(name, anim .. "_glow", frame, b.cx, b.cy, 0, b.k, math.min(1, L.glow * (open and 1.5 or 1.15)))
    end
    app.sprites.tint = nil
    local cx, cy = Jelly.socket(b, "core")
    local cc = open and fx.JELLY.core or c1
    love.graphics.setColor(cc[1], cc[2], cc[3], open and (0.6 + 0.4 * math.sin(t * 12)) or math.min(1, 0.35 + 0.4 * L.beat * k))
    local cs = (open and 2.4 or (1.4 + 0.5 * L.beat * k)) * b.k
    love.graphics.draw(tex, cx, cy, 0, cs, cs, 16, 16)
    love.graphics.setBlendMode("alpha")
    if b.parts.bell.flash and not lightOnly then
        app.sprites.tint = IVORY
        app.sprites:drawScaled(name, anim, frame, b.cx, b.cy, 0, b.k, 0.6)
        app.sprites.tint = nil
    end
end

-- The boss (art/STYLE.md, "Bosses (part-based)"): every part's frame at the
-- shared origin, back to front, mirrored parts flipped about the centre
-- column. ox, oy and alpha draw its shadow instead.
function fx.drawBoss(state, ox, oy, alpha)
    local b = state.boss
    if b and b.rig then
        local rig = b.def.rig
        return ((rig == "eel" and fx.drawEel) or (rig == "squid" and fx.drawSquid) or fx.drawJelly)(state, ox, oy, alpha)
    end
    if not (b and app.sprites and app.sprites.entities[b.def.art]) then return end
    local name, t = b.def.art, now()
    local shadow = ox ~= nil
    if not shadow and b.lane then fx.drawBossLane(b, t) end
    if not shadow then
        -- Its beat aura, behind it (music-synced light).
        love.graphics.setBlendMode(ui.splitBlend())
        fx.drawAura(b.cx, b.cy, b.def.frameW * b.S * 0.7)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.push()
    love.graphics.translate(b.cx + (ox or 0), b.cy + (oy or 0))
    love.graphics.scale(b.k, b.k)
    local poseAnim, poseFrame = fx.bossAnims, fx.bossFrames
    for slot, id in ipairs(b.def.draw) do
        local part = b.parts[id]
        local anim, frame = fx.bossPose(b, part, t, slot)
        poseAnim[slot], poseFrame[slot] = anim or false, frame
        if anim then
            app.sprites:draw(name, anim, frame, 0, 0, part.flip, alpha or 1)
            if not shadow and part.flash then
                love.graphics.setBlendMode("add")
                app.sprites.tint = IVORY
                app.sprites:draw(name, anim, frame, 0, 0, part.flip, 0.85)
                app.sprites.tint = nil
                love.graphics.setBlendMode("alpha")
            elseif not shadow and part.venom then
                -- Poisoned (the Glass Medusa): an acid wash, deeper per stack.
                love.graphics.setBlendMode("add")
                app.sprites.tint = fx.ACID
                app.sprites:draw(name, anim, frame, 0, 0, part.flip, 0.12 + 0.07 * (part.venomStacks or 1))
                app.sprites.tint = nil
                love.graphics.setBlendMode("alpha")
            end
            -- A tick of your poison or bleed on it (W86; fx_damage.lua): a
            -- pulse of the family's colour, added.
            local dc, da = (not shadow) and fx.dotPulse(part)
            if dc then
                love.graphics.setBlendMode("add")
                app.sprites.tint = dc
                app.sprites:draw(name, anim, frame, 0, 0, part.flip, da)
                app.sprites.tint = nil
                love.graphics.setBlendMode("alpha")
            end
        end
    end
    if not shadow then
        -- The emissive layer (each part's X_glow): every halo, then every
        -- glow, so each texture's draws stay consecutive; added.
        local anims = app.sprites.entities[name].anims
        love.graphics.setBlendMode("add")
        for pass = 1, 2 do
            for slot, id in ipairs(b.def.draw) do
                local anim = poseAnim[slot]
                local glow = anim and anims[anim].glow
                if glow then
                    local flip = b.parts[id].flip
                    if pass == 1 then
                        app.sprites.tint = fx.lightTint(b.cx)
                        app.sprites:drawHalo(name, glow, poseFrame[slot], 0, 0, flip, fx.light.halo)
                        app.sprites.tint = nil
                    else
                        app.sprites:draw(name, glow, poseFrame[slot], 0, 0, flip, fx.light.glow)
                    end
                end
            end
        end
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.pop()
    if shadow then return end
    love.graphics.setBlendMode("add")
    for _, part in ipairs(b.list) do
        local px, py, pw, ph = Boss.box(b, part)
        local x, y = px + pw / 2, py + ph / 2
        if part.tell and not part.dead then
            -- The tell: light gathering into the part, a ring closing on it.
            local tell = (part.attack and part.attack.tell) or 0.6
            local k = math.min(1, part.tellT / tell)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.35 * k)
            love.graphics.circle("fill", x, y, 10 + 14 * k, 20)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.6 * k)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", x, y, 18 + 50 * (1 - k), 28)
            love.graphics.setLineWidth(1)
        elseif part.core and b.entering <= 0 and Boss.shielded(b, part) then
            -- The core is out of reach while a guard lives: a faint shimmer.
            local wob = app.settings.reducedMotion and 0 or 0.06 * math.sin(t * 5)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.14 + wob)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", x, y, math.max(pw, ph) * 0.62, 32)
            love.graphics.setLineWidth(1)
        end
    end
    love.graphics.setBlendMode("alpha")
end

-- A champion's name and health under the HUD bar (champions.lua), where a
-- boss's bar goes (there is never both).
function fx.drawChampionBar(state)
    local e = state.championAt
    if not e or e.dead or state.boss or state.mode ~= "playing" or e.state == "queued" then return end
    local w = math.min(360, VIEW_W - 200)
    local x = math.floor((VIEW_W - w) / 2)
    local y = math.floor(HUD_H * app.settings.hudScale) + 34     -- (the bar's middle: it stands 21 tall)
    ui.bar(math.max(0, e.hp / math.max(1e-9, e.maxHp)), x, y, w, "fill_meat", 0)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(AMBER, 1))
    Say.printf(Champions.name(e.champion), x, y - 26, w, "center")   -- (clear above the bar)
end

-- The boss's name and health under the HUD bar (screen space).
function fx.drawBossBar(state)
    local b = state.boss
    if not b then return end
    local w = math.min(420, VIEW_W - 160)
    local x = math.floor((VIEW_W - w) / 2)
    local y = math.floor(HUD_H * app.settings.hudScale) + 22
    local fill = Boss.healthFraction(b)
    local arrive = 1 - b.entering / Boss.ENTER_TIME
    fx.bossFlash = math.max(0, (fx.bossFlash or 0) - 0.08)
    ui.bar(fill * arrive, x, y, w, "fill_meat", fx.bossFlash)
    -- Its armor (bosskit.lua), a steel strip under the health. Broken, it
    -- stays off until the boss's next big move or phase ("ARMOR BROKEN"
    -- under an empty strip); then it comes back whole, the strip refilling
    -- in amber ("ARMOR BACK"). In an opening hits pass it by (mint, "OPEN").
    if b.armorMax and b.armorMax > 0 then
        local ay = y + 14
        local open = (b.open or 0) > 0
        local calm = app.settings.reducedMotion
        local F = require("bosskit").T.armor.flash
        local back = (b.armorFlash or 0) > 0                    -- (just refilled: Kit.rearm)
        local broken = not back and (b.armor or 0) <= 0
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.7)
        love.graphics.rectangle("fill", x - 1, ay - 1, w + 2, 6)
        local frac = math.max(0, b.armor or 0) / b.armorMax * arrive
        if back then
            -- (it sweeps full over its first fifth, then glows down to steel)
            local u = (F - b.armorFlash) / F
            frac = frac * math.min(1, u * 5)
            local k = calm and 0.6 or (0.6 + 0.4 * math.sin(now() * 14))
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.6 + 0.4 * k * (1 - u))
        else
            local c = open and MINT or IVORY
            love.graphics.setColor(c[1], c[2], c[3], open and (calm and 0.75 or (0.55 + 0.35 * math.sin(now() * 10))) or 0.85)
        end
        love.graphics.rectangle("fill", x, ay, math.floor(w * frac), 4)
        if back then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            Say.printf(Lang.t("bossbar.armor_back"), x, ay + 6, w, "center")
        elseif broken then
            -- (an opening means nothing more with the armor off: no "OPEN")
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.6)
            Say.printf(Lang.t("bossbar.armor_broken"), x, ay + 6, w, "center")
        elseif open then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 1)
            Say.printf(Lang.t("bossbar.open"), x, ay + 6, w, "center")
        elseif (b.enraged or 0) > 0 then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(fx.EMBER[1], fx.EMBER[2], fx.EMBER[3], 0.7 + 0.3 * math.sin(now() * 12))
            Say.printf(Lang.t("bossbar.enraged"), x, ay + 6, w, "center")
        end
    end
end

-- The Deepshell's stored shells: three amber pips over its head, just above
-- the dash bar (filled when loaded).
function fx.drawShellPips(state)
    local p = state.player
    if not (state.absorbs and p and p.w) then return end
    local S = Sprites.SCALE
    local above = ((fx.rig and fx.rig.headDist) or p.h / 2) * fx.growK
    local y = math.floor(p.y + p.h / 2 - above - 8 * S + 0.5)
    local n = (state.stats and state.stats.shellMax) or Game.SHELL_MAX   -- Deep Store adds
    local x0 = math.floor(p.x + p.w / 2 - (n * 2 * S + (n - 1) * S) / 2 + 0.5)
    for i = 1, n do
        local x = x0 + (i - 1) * 3 * S
        local loaded = i <= (state.shellCharges or 0)
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.5)
        love.graphics.rectangle("fill", x - 1, y - 1, 2 * S + 2, 2 * S + 2)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], loaded and 1 or 0.25)
        love.graphics.rectangle("fill", x, y, 2 * S, 2 * S)
    end
end

return {}
