-- The creature's core (2026-12-05, readiness A6; W9's CREATURE MARKER,
-- clarity.lua): a mint bead with an ivory glint in a rounded VOID rim,
-- drawn last of all the world on the hitbox's middle so the creature's
-- centre always shows. The hitbox below is the bead itself, so the sprite
-- centres on it (Sprites places by the hitbox's centre).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/creature_core.pxo is the master copy;
-- this file is derived from it with `lovec art/tool --from-pxo=creature_core`
-- (rows unchanged). Never run `--pxo-only=creature_core` or `--pxo-force`.
return {
    frameW = 4, frameH = 4,
    pivot = { 1, 1 },
    hitbox = { x = 1, y = 1, w = 2, h = 2 },
    anims = {
        { name = "core", darkEdges = "the VOID rim keeps it readable over bright effects", frames = {
            {
                ".00.",
                "07d0",
                "0dc0",
                ".00.",
            },
        } },
    },
}
