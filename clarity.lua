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
-- are drawn rectangles until they have art of their own (art/QUEUE.md; the
-- chitin_pips sprite was the pips').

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
-- CRACK s at FLASH_HZ; at rest REST_A. (The chitin regrowing on its own lights
-- nothing: it would light the bars every few seconds.)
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
-- the most: about a hit from the end), 1 below Health.LOW (fx.heartLevel's
-- two), else 0.
function Clarity.low(hp, max)
    if (max or 0) <= 0 then return 0 end
    local H = require("health")
    hp = hp or max
    if hp <= max * H.CRITICAL + 1e-9 then return 2 end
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
