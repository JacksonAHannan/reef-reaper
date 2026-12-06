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
--   chitinPips      the chitin layers as pips at the creature: faint at
--                   rest, lit after a hit or a mend, the cracked one
--                   flashing, and lit and pulsing at low chitin.
-- And the game's rule, no setting (the same day): the creature grows at each
-- molt, drawn bigger as the camera pulls back (growK), its hurt box half as
-- much (hurtK).
--
-- The marker's core and the pips are drawn sprites (creature_core,
-- chitin_pips; art job 38), placed by the functions at the end of this file,
-- with the code-drawn rectangles kept as the fallback; the marker's rim is
-- drawn from the rig's mesh.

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

-- Chitin at the creature: the pips' timing. ALERT s lit after a hit or a
-- mend (the last FADE s of it easing back), the cracked layer flashing for
-- CRACK s at FLASH_HZ; at rest REST_A.
Clarity.ALERT, Clarity.FADE, Clarity.CRACK, Clarity.FLASH_HZ = 1.6, 0.4, 0.9, 8
Clarity.REST_A = 0.3

function Clarity.newPips()
    return { shields = nil, alert = 0, crack = 0, crackAt = nil }
end

-- One frame of dt s, the creature at shields of max layers. A layer lost
-- starts its crack (which layer: crackAt) and lights the row; one mended
-- lights it.
function Clarity.stepPips(P, dt, shields, max)
    shields = shields or 0
    if P.shields == nil then P.shields = shields end
    if shields < P.shields then
        P.crack, P.crackAt, P.alert = Clarity.CRACK, shields + 1, Clarity.ALERT
    elseif shields > P.shields then
        P.alert = Clarity.ALERT
    end
    P.shields = shields
    P.alert = math.max(0, P.alert - dt)
    P.crack = math.max(0, P.crack - dt)
    if P.crack <= 0 then P.crackAt = nil end
end

-- How low the chitin is: 2 with none left (the next hit ends the run), 1
-- with the last of several (fx.heartLevel's two), else 0.
function Clarity.low(shields, max)
    if (max or 0) <= 0 then return 0 end
    if (shields or 0) <= 0 then return 2 end
    if shields == 1 and max > 1 then return 1 end
    return 0
end

-- The row's alpha: whole at low chitin, lit after a hit or mend, else faint.
function Clarity.pipAlpha(P, shields, max)
    if Clarity.low(shields, max) > 0 then return 1 end
    local k = math.min(1, P.alert / Clarity.FADE)
    return Clarity.REST_A + (1 - Clarity.REST_A) * k
end

-- Pip i of max: "full", "empty" or "crack" (the layer just lost, while its
-- flash is on: at FLASH_HZ, or steady when flicker is 0, i.e. reduced
-- flashes or motion).
function Clarity.pipKind(P, i, shields, t, flicker)
    if i <= (shields or 0) then return "full" end
    if P.crackAt == i and P.crack > 0 then
        if (flicker or 1) <= 0 then return "crack" end
        return (math.floor((t or 0) * Clarity.FLASH_HZ * 2) % 2 == 0) and "crack" or "empty"
    end
    return "empty"
end

-- Where the drawn sprites go (art job 38: `creature_core`, 4x4, and
-- `chitin_pips`, 5x6; fx_world.lua draws them). k is world units per art
-- pixel, Sprites.SCALE * the camera's world-per-screen-pixel, so an art pixel
-- is a wave-1 art pixel on screen at every depth. Positions are snapped to
-- whole world units, as the stand-in rectangles' were.
Clarity.CORE_MID = 2          -- the core's frame middle (art px), on the hitbox's middle
Clarity.PIP_W, Clarity.PIP_H = 5, 6
Clarity.CRACK_FRAMES = 3      -- the crack anim's frames, CRACK / 3 s each (300 ms)

-- The core frame's top-left, its middle on (cx, cy).
function Clarity.corePlace(cx, cy, k)
    return math.floor(cx - Clarity.CORE_MID * k + 0.5), math.floor(cy - Clarity.CORE_MID * k + 0.5)
end

-- Pip i of max's top-left: the pitch is a pip and a one-art-pixel gap, the row
-- centred on cx, the frame's bottom row on bottom (where the stand-in
-- squares' bottom was).
function Clarity.pipPlace(i, max, k, cx, bottom)
    local pitch = (Clarity.PIP_W + 1) * k
    local row = max * pitch - k
    local x0 = cx - row / 2
    return math.floor(x0 + (i - 1) * pitch + 0.5), math.floor(bottom - Clarity.PIP_H * k + 0.5)
end

-- The sprite anim of a pip of pipKind kind at low chitin level low (see
-- Clarity.low): an empty socket turns coral with none left.
function Clarity.pipAnim(kind, low)
    if kind == "full" then return "full" end
    if kind == "crack" then return "crack" end
    return (low == 2) and "empty_low" or "empty"
end

-- The crack anim's frame (1-3) while P.crack runs down from CRACK: the flash,
-- the plate in two, the socket with flecks. The flash's off beats (pipKind
-- "empty") still blink it; a steady flicker plays it through.
function Clarity.crackFrame(P)
    local n = Clarity.CRACK_FRAMES
    local f = 1 + math.floor((Clarity.CRACK - (P.crack or 0)) / (Clarity.CRACK / n) + 1e-9)
    return math.max(1, math.min(n, f))
end

return Clarity
