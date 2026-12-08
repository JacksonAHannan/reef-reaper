-- Reef Reaper -- the creature's readability (2026-12-05). Pure Lua (no LOVE
-- calls): main.lua draws it (fx.drawCreatureMarker, fx.ownBegin/ownEnd,
-- fx.drawChitinPips, fx.growK) and steps the pips each frame in every mode;
-- the simulation reads the hurt box here (game.lua, attackers.lua,
-- hazards.lua). This module holds the numbers and the timing.
--
-- Three settings, on unless the player turns them off (the owner, 2026-12-05):
--   creatureMarker  a mint outline on the creature over every effect, and a
--                   mint core over everything.
--   fadeOwnFx       the creature's own pools, bursts, rings and spores thin
--                   out within FADE_RADIUS screen px of it.
--   chitinPips      the creature's health and chitin as two thin bars over
--                   it (W52: a pip a chitin layer before): faint at rest,
--                   lit after a hit or a heal, the hit flashing, and lit and
--                   pulsing at low health. (The setting keeps its old key.)
-- And the game's rule, no setting (the same day): the creature grows at each
-- molt, drawn bigger as the camera pulls back (growK), its hurt box half as
-- much (hurtK).
--
-- The marker's core is a drawn sprite (creature_core; art job 38), placed by
-- the functions at the end of this file, with the code-drawn rectangles kept
-- as the fallback; the marker's rim is drawn from the rig's mesh. The bars
-- are the creature_bars sprite (art job 42), rectangles as the fallback.

local Clarity = {}

-- Fade your effects near you: inside FADE_INNER screen px an effect keeps
-- FADE_FLOOR of itself, rising to whole at FADE_RADIUS.
Clarity.FADE_RADIUS = 80
Clarity.FADE_INNER = 28
Clarity.FADE_FLOOR = 0.25

-- How much of an effect d screen px from the creature is drawn (the fade
-- shader's curve, a smoothstep between FADE_INNER and the radius).
function Clarity.fadeAt(d, radius)
    local r1 = radius or Clarity.FADE_RADIUS
    local r0 = Clarity.FADE_INNER * r1 / Clarity.FADE_RADIUS
    local u = math.max(0, math.min(1, (d - r0) / math.max(1e-6, r1 - r0)))
    u = u * u * (3 - 2 * u)
    return Clarity.FADE_FLOOR + (1 - Clarity.FADE_FLOOR) * u
end

-- Grown at each molt: the camera pulls back by the world's scale (waves.lua
-- WORLD_SCALE: 1, 1.2, 1.44), which draws everything smaller on screen. The
-- creature is drawn GROW_EXP-th power of it instead, so each molt reads
-- about 10% bigger on screen (1, 1.10, 1.21) where it was 17% smaller
-- (1, 0.83, 0.69). It follows the camera's glide, so it grows as it pulls back.
Clarity.GROW_EXP = math.log(1.32) / math.log(1.2)
-- The creature's drawn scale in world units at camera scale viewScale.
function Clarity.growK(viewScale)
    return math.max(1, viewScale or 1) ^ Clarity.GROW_EXP
end
-- Its size on screen against wave 1's.
function Clarity.onScreen(viewScale)
    return Clarity.growK(viewScale) / math.max(1, viewScale or 1)
end
-- Where its maw is drawn, grown k times about its middle: the top of its base
-- box carried out with it. The Jaw's stalk starts here.
function Clarity.maw(p, k)
    return p.x + p.w / 2, p.y + p.h / 2 - p.h / 2 * (k or 1)
end

-- The maw the spit and the Jaw leave from in the simulation: the drawing's, at
-- the world's scale (the owner, 2026-12-05). mouthOut is how far past the base
-- box's top it stands: 0, 3.84, 8.91; wave 1's is the base box's top exactly.
function Clarity.mouthOut(state)
    return state.player.h / 2 * (Clarity.growK(state.world.scale) - 1)
end
function Clarity.mouthY(state)
    return state.player.y - Clarity.mouthOut(state)
end

-- The hurt box: what can hurt, catch or cling to the creature (enemy shots,
-- rams, a boss's body and strikes, Latchers, currents, beams, sacs, vents,
-- clouds, the gape; and a close dodge, which counts the strikes that would
-- have hit) reads its box grown half as much as the drawing, at the world's
-- scale (the owner, 2026-12-05): where the drawing is s times wave 1's in
-- world units, the box is 1 + (s - 1) / 2 times: 1, 1.16, 1.37. The base box
-- (state.player.w, h) is unchanged, and movement, the dash (its bite, its
-- slip through a shot) and the meat go on reading it.
function Clarity.hurtK(worldScale)
    return 1 + (Clarity.growK(worldScale) - 1) / 2
end
function Clarity.hurtSize(state)
    local p, k = state.player, Clarity.hurtK(state.world.scale)
    return p.w * k, p.h * k
end
-- The box itself, about the creature's middle.
function Clarity.hurtBox(state)
    local p = state.player
    local w, h = Clarity.hurtSize(state)
    return { x = p.x + (p.w - w) / 2, y = p.y + (p.h - h) / 2, w = w, h = h }
end
-- The round the lines, clouds and bursts test against.
function Clarity.hurtRadius(state)
    return (Clarity.hurtSize(state)) * 0.35
end

-- Health and chitin at the creature: the bars' timing. ALERT s lit after a
-- hit or a heal (the last FADE s of it easing back), the hit flashing for
-- CRACK s at FLASH_HZ; at rest REST_A. (Chitin mended lights nothing.)
Clarity.ALERT, Clarity.FADE, Clarity.CRACK, Clarity.FLASH_HZ = 1.6, 0.4, 0.9, 8
Clarity.REST_A = 0.3

function Clarity.newPips()
    return { chitin = nil, hp = nil, alert = 0, crack = 0 }
end

-- One frame of dt s, the creature at chitin and hp. A hit (either lower)
-- starts the flash and lights the bars; a heal lights them.
function Clarity.stepPips(P, dt, chitin, hp)
    chitin, hp = chitin or 0, hp or 0
    if P.chitin == nil then P.chitin, P.hp = chitin, hp end
    if hp < P.hp - 1e-6 or chitin < P.chitin - 1e-6 then
        P.crack, P.alert = Clarity.CRACK, Clarity.ALERT
    elseif hp > P.hp + 1e-6 then
        P.alert = Clarity.ALERT
    end
    P.chitin, P.hp = chitin, hp
    P.alert = math.max(0, P.alert - dt)
    P.crack = math.max(0, P.crack - dt)
end

-- How low the health is: 2 at critical health (health.lua Health.CRITICAL of
-- the most, or CRITICAL_HP points: about a hit from the end), 1 below
-- Health.LOW (fx.heartLevel's two), else 0.
function Clarity.low(hp, max)
    if (max or 0) <= 0 then return 0 end
    local H = require("health")
    hp = hp or max
    if hp <= math.max(max * H.CRITICAL, H.CRITICAL_HP) + 1e-9 then return 2 end
    if hp <= max * H.LOW + 1e-9 then return 1 end
    return 0
end

-- The bars' alpha: whole at low health, lit after a hit or heal, else faint.
function Clarity.pipAlpha(P, hp, max)
    if Clarity.low(hp, max) > 0 then return 1 end
    local k = math.min(1, P.alert / Clarity.FADE)
    return Clarity.REST_A + (1 - Clarity.REST_A) * k
end

-- Whether the hit's flash shows now (at FLASH_HZ while P.crack runs, or
-- steady when flicker is 0: reduced flashes or motion).
function Clarity.flashOn(P, t, flicker)
    if (P.crack or 0) <= 0 then return false end
    if (flicker or 1) <= 0 then return true end
    return math.floor((t or 0) * Clarity.FLASH_HZ * 2) % 2 == 0
end

-- The bars' place, in art pixels of k world units (an art pixel is a wave-1
-- art pixel on screen at every depth): BAR_W wide, centred on cx; the health
-- bar HP_H tall, its bottom on bottom; the chitin's CHITIN_H tall over it,
-- one art pixel apart. Returns x, the health bar's y, the chitin bar's y, the
-- width, the two heights (whole world units).
Clarity.BAR_W, Clarity.HP_H, Clarity.CHITIN_H = 14, 2, 1
function Clarity.barPlace(k, cx, bottom)
    local w = math.floor(Clarity.BAR_W * k + 0.5)
    local hh, ch, gap = math.max(1, math.floor(Clarity.HP_H * k + 0.5)), math.max(1, math.floor(Clarity.CHITIN_H * k + 0.5)),
        math.max(1, math.floor(k + 0.5))
    local x = math.floor(cx - w / 2 + 0.5)
    local hy = math.floor(bottom - hh + 0.5)
    return x, hy, hy - gap - ch, w, hh, ch
end

-- YOURS AT A GLANCE (W56; the owner, 2026-12-07: "There's still some
-- visibility problems with enemies versus friendly units", the allies and
-- companions). Every friendly unit wears the creature's own signature: its
-- marker's mint line one art pixel round it (fx.drawAllyMarks: its sprite's
-- silhouette, or a ring round one drawn in shapes), with its body and light
-- redrawn over it, over the depths' dark and the Deep Dark. No enemy wears
-- mint: the fish's music-driven light skips the hues near it
-- (Clarity.hostileHue), and the enemy cues once drawn in mint (the
-- Wrasse's mending, the parasitic elite's ring) are drawn in colours of
-- their own (fx_enemies.lua). Shape carries it as much as colour (the
-- design library: read by shape and light, not colour alone): an enemy's
-- elite ring is a filled disc under it; an ally's mark hugs its outline.
Clarity.ALLY = { 0.502, 0.878, 0.635 }   -- app.MINT, the creature marker's line
Clarity.ALLY_A = 0.85                    -- the line's alpha
Clarity.ALLY_RING_R = 8                  -- an ally drawn without art: its ring's radius (world px)

-- Every kind of friendly unit, where it lives in a run's state, and its
-- art (an entity in the sprite manifest) or r, the radius of the shape it
-- is drawn as (fx_arsenal.lua). own: drawn among the creature's own
-- effects (fadeOwnFx thins it near the creature, as it did).
Clarity.ALLY_KINDS = {
    "remora", "pilot", "bait", "anemone", "halo_jelly", "hatchling", "louse", "thrall", "twin", "ghost",
    "firefly", "comb_ring", "polyp", "egg", "urchin", "puffer", "cucumber", "hare", "lamprey", "cookiecutter",
    "pearl", "turtle", "seed_pod", "fruit", "lure",
}

local function add(out, kind, x, y, e)
    if not (x and y) then return end
    e = e or {}
    e.kind, e.x, e.y = kind, x, y
    out[#out + 1] = e
end

-- The friendly units in the water now, as { kind, x, y, art, anim (art's
-- animation, "idle" when nil), k (art's scale, 1 when nil), heading, r,
-- phase (s added to the clock for its frame, Clarity.allyPhase), own, thrall (a risen fish: its type and form), creature (the creature's
-- own art: a Shadow Twin, a Cuttle Ghost), alpha }. Never a fish of the
-- school, a boss or a shot: those are the enemy's.
-- How swollen a Seed Pod and a Fruiting Body are (1 at rest): the scale
-- their art is drawn at (fx_arsenal.lua fx.drawExpansion) and its line.
function Clarity.podK(pod) return 1 + 0.25 * math.max(0, 1 - (pod.t or 0)) end
function Clarity.fruitK(fr) return 1 + 0.6 * math.max(0, 1 - (fr.t or 0) / 2) end
-- A companion's own beat (art job 47's follow-up, the owner, 2026-12-08):
-- the frames come from the clock, so two polyps or two eggs swam in
-- lockstep. The i-th of a kind runs ALLY_PHASE s ahead of the one before,
-- by its place in its list (never random); its body (fx_arsenal.lua
-- allySprite), glow and line (fx.drawAllyLight) all add it, so they keep
-- one frame. 0.29 s is about 1.7 frames at 167 ms and 2.6 at 110 ms, so
-- neighbours never share a frame of a 4-frame idle.
Clarity.ALLY_PHASE = 0.29
function Clarity.allyPhase(i) return ((i or 1) - 1) * Clarity.ALLY_PHASE end
-- A risen fish's strength: it fades through its last second of hunting, and
-- is whole while it trails you between waves (its time stopped: W80).
function Clarity.thrallFade(h) return h.follow and 1 or math.min(1, (h.life or 1) / 1.0) end
function Clarity.allies(state, out)
    out = out or {}
    local f = state.familiars
    if f then
        if f.remora then add(out, "remora", f.remora.x, f.remora.y, { art = "remora", heading = (f.remora.aim or 0) + math.pi / 2 }) end
        if f.pilot then add(out, "pilot", f.pilot.x, f.pilot.y, { art = "pilot_fish", heading = 0 }) end
        if f.bait then
            for _, fish in ipairs(f.bait.fish or {}) do add(out, "bait", fish.x, fish.y, { art = "bait_fish", heading = fish.heading or 0 }) end
        end
    end
    local A = state.arsenal
    if A then
        for _, an in ipairs(A.anemones or {}) do
            add(out, "anemone", an.x, an.y, { art = "anemone_sprout", heading = 0, own = true, alpha = math.min(1, (an.life or 1) / 0.6) })
        end
        for _, o in ipairs(A.orbit or {}) do
            if o.kind ~= "shard" and o.kind ~= "bubble" then add(out, "halo_jelly", o.x, o.y, { art = "halo_jelly", heading = 0, own = true }) end
        end
        for _, h in ipairs(A.hatch or {}) do add(out, "hatchling", h.x, h.y, { art = "hatchling", heading = h.heading or 0, own = true }) end
        for _, l in ipairs(A.lice or {}) do add(out, "louse", l.x, l.y, { art = "louse", heading = l.heading or 0, own = true }) end
    end
    local K = state.keystone
    for _, h in ipairs(K and K.thralls or {}) do
        add(out, "thrall", h.x, h.y, { thrall = h, heading = h.heading or 0, alpha = 0.9 * Clarity.thrallFade(h) })
    end
    local cf = state.cardfx
    if cf then
        if cf.twin and not cf.twin.gone then add(out, "twin", cf.twin.x, cf.twin.y, { creature = true, heading = 0, own = true, alpha = 0.7 }) end
        if cf.ghost then
            add(out, "ghost", cf.ghost.x, cf.ghost.y, { creature = true, heading = 0, own = true, alpha = 0.7 * math.min(1, (cf.ghost.t or 1) / 0.4) })
        end
    end
    local s = state.cardfx2
    if s then
        local g = s.gills
        if g then
            local p = state.player
            -- (Each in its own sheet, ally_<kind> (art job 43); the r is the
            -- ring's while a sheet is missing. The Comb Ring stays a ring.)
            if g.firefly then add(out, "firefly", g.firefly.x, g.firefly.y, { art = "ally_firefly", r = 4, own = true }) end
            if g.ring and p and p.w then add(out, "comb_ring", p.x + p.w / 2, p.y + p.h / 2, { r = g.ring, own = true, ring = true }) end
            for i, pl in ipairs(g.polyps and g.polyps.list or {}) do
                add(out, "polyp", pl.x, pl.y, { art = "ally_polyp", r = 6, own = true, phase = Clarity.allyPhase(i) })
            end
            for i, e in ipairs(g.eggs or {}) do
                add(out, "egg", e.x, e.y, { art = "ally_egg", r = 6, own = true, alpha = ((e.regrow or 0) > 0) and 0.25 or 1,
                    phase = Clarity.allyPhase(i) })
            end
            for i, u in ipairs(g.urchin or {}) do
                add(out, "urchin", u.x, u.y, { art = "ally_urchin", r = 10, own = true, phase = Clarity.allyPhase(i) })
            end
            if g.puffer then
                local puff = (g.puffer.puff or 0) > 0
                add(out, "puffer", g.puffer.x, g.puffer.y, { art = "ally_puffer", anim = puff and "puff" or nil, r = puff and 14 or 9, own = true })
            end
            if g.cucumber then add(out, "cucumber", g.cucumber.x, g.cucumber.y, { art = "ally_cucumber", r = 12, own = true }) end
            if g.hare then
                add(out, "hare", g.hare.x, g.hare.y, { art = "ally_hare", anim = ((g.hare.squirt or 0) > 0) and "squirt" or nil, r = 12, own = true })
            end
            for i, l in ipairs(g.lampreys or {}) do
                add(out, "lamprey", l.x, l.y, { art = "ally_lamprey", r = 8, own = true, phase = Clarity.allyPhase(i) })
            end
            if g.cookie then add(out, "cookiecutter", g.cookie.x, g.cookie.y, { art = "ally_cookiecutter", r = 9, own = true }) end
            for i, pe in ipairs(g.pearls or {}) do
                add(out, "pearl", pe.x, pe.y, { art = "ally_pearl", r = 6, own = true, phase = Clarity.allyPhase(i) })
            end
            if g.turtle then add(out, "turtle", g.turtle.x, g.turtle.y, { art = "ally_turtle", r = 10, own = true }) end
        end
        for i, pod in ipairs(s.pods or {}) do
            local k = Clarity.podK(pod)
            add(out, "seed_pod", pod.x, pod.y, { art = "ally_seed_pod", k = k, r = 7 * k, own = true, phase = Clarity.allyPhase(i) })
        end
        for i, fr in ipairs(s.fruits or {}) do
            local k = Clarity.fruitK(fr)
            add(out, "fruit", fr.x, fr.y, { art = "ally_fruit", k = k, r = 7 * k, own = true, phase = Clarity.allyPhase(i) })
        end
        for i, L in ipairs(s.lures or {}) do
            add(out, "lure", L.x, L.y, { art = "ally_lure", r = 6, own = true, phase = Clarity.allyPhase(i) })
        end
    end
    return out
end

-- The enemies' light never takes the ally's hue. The fish's halos, beat
-- auras and the bosses' lights walk round the hue wheel with the music
-- (fx_enemies.lua fx.lightTint, fx.drawAura; fx.rainbow's 0..1 wheel: 0 red,
-- 1/3 green, 1/2 cyan, 2/3 blue); they walk round it with SKIP left out,
-- the band that comes within HOSTILE_MIN_DE of mint (OKLab, x100) for full
-- colour vision, washed toward white as a halo is (fx.lightTint: at least
-- 14.1 apart). In the colour-blind palette (settings colourblind) the band
-- is SKIP_CVD, wrapping past 1: under deuteranopia and protanopia a pale
-- red, orange, yellow or cyan reads as mint too, so the light keeps to the
-- blues and violets (0.58 to 0.84; at least 11.4 apart, simulated after
-- Machado et al., 2009: tests/test_ally_marks.lua).
-- A colour round the hue wheel (h in 0..1), bright and a little pale: the
-- music's light (fx.rainbow).
function Clarity.rainbow(h)
    h = (h % 1) * 6
    local i, f = math.floor(h), h % 1
    local r, g, b
    if i == 0 then r, g, b = 1, f, 0
    elseif i == 1 then r, g, b = 1 - f, 1, 0
    elseif i == 2 then r, g, b = 0, 1, f
    elseif i == 3 then r, g, b = 0, 1 - f, 1
    elseif i == 4 then r, g, b = f, 0, 1
    else r, g, b = 1, 0, 1 - f end
    return 0.35 + 0.65 * r, 0.35 + 0.65 * g, 0.35 + 0.65 * b
end
Clarity.SKIP = { 0.22, 0.58 }
Clarity.SKIP_CVD = { 0.84, 1.58 }
Clarity.HOSTILE_MIN_DE = 13
function Clarity.hostileHue(h, colourblind)
    local band = colourblind and Clarity.SKIP_CVD or Clarity.SKIP
    local a, b = band[1], band[2]
    return (b + (h % 1) * (1 - (b - a))) % 1
end

-- OKLab of an sRGB colour (0..1), and the distance between two (x100: a
-- just-noticeable difference is about 2; the families' palette keeps 15
-- apart).
local function lin(c) return (c <= 0.04045) and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
function Clarity.oklab(c)
    local r, g, b = lin(c[1]), lin(c[2]), lin(c[3])
    local l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
    local m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
    local s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
    return 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
end
function Clarity.deltaE(c1, c2)
    local L1, a1, b1 = Clarity.oklab(c1)
    local L2, a2, b2 = Clarity.oklab(c2)
    return 100 * math.sqrt((L1 - L2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

-- CLOSE CALLS PAY (W56; the owner, 2026-12-07: "We should be rewarding
-- skill and swim speed more"; their pick, close calls pay). A graze: an
-- enemy shot passes within PAD world px of the hurt box (x hurtK, as the
-- box grows) without touching it, while the creature swims (at least
-- MIN_SWIM of its swim speed, measured as it moved) and is not untouchable
-- after a hit. Each shot once, when it has gone by; one that touches the
-- box, or comes close while the creature rests or is untouchable after a
-- hit, never pays. A graze pays DASH of a dash back (the refund's owner:
-- cardfx.lua CardFx.refundDash, quietly) and MEAT meat, at most once each
-- GAP s and CAP times a wave (every graze is counted in the logs).
-- A dash past counts too (W59; the owner, 2026-12-07: "Dashing counts
-- too"), at DASHING of both: a shot close by at any time while the dash or
-- its slip keeps the creature untouchable. A dash is fast, so it meets
-- MIN_SWIM; the GAP and the CAP are the same ones; a shot that goes through
-- the box is a dodge (Slip Skin's, the close dodge's), not a graze.
Clarity.GRAZE = { PAD = 18, MIN_SWIM = 0.35, GAP = 0.3, CAP = 8, DASH = 0.1, MEAT = 1, DASHING = 0.5 }

-- The graze band's width now (world px).
function Clarity.grazePad(state)
    return Clarity.GRAZE.PAD * Clarity.hurtK(state.world and state.world.scale)
end

-- The gap between a shot's box and the hurt box (0 when they touch).
function Clarity.gap(b, h)
    local dx = math.max(0, b.x - (h.x + h.w), h.x - (b.x + b.w))
    local dy = math.max(0, b.y - (h.y + h.h), h.y - (b.y + b.h))
    return math.sqrt(dx * dx + dy * dy)
end

-- Where the drawn sprite goes (art job 38: `creature_core`, 4x4;
-- fx_world.lua draws it). k is world units per art
-- pixel, Sprites.SCALE * the camera's world-per-screen-pixel, so an art pixel
-- is a wave-1 art pixel on screen at every depth. Positions are snapped to
-- whole world units, as the stand-in rectangles' were.
Clarity.CORE_MID = 2          -- the core's frame middle (art px), on the hitbox's middle
-- The core frame's top-left, its middle on (cx, cy).
function Clarity.corePlace(cx, cy, k)
    return math.floor(cx - Clarity.CORE_MID * k + 0.5), math.floor(cy - Clarity.CORE_MID * k + 0.5)
end

return Clarity
