-- hatchling: an ally, an item's companion of the creature.
-- A hatchling (the Hatchlings item): a tiny mint fish with an ivory jaw, amber
-- eyes, that hunts. idle flicks the tail (3 frames, 100 ms); idle_glow lights
-- the eyes.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 7x7, pivot (3,3), hitbox 1,0 5x5.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/hatchling.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=hatchling` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=hatchling` or `--pxo-force`.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 1, y = 0, w = 5, h = 5 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 100, 100, 100 }, frames = {
            {
                "..7.7..",
                ".wdedw.",
                ".ddddd.",
                "..d7d..",
                "..cdc..",
                "...c...",
                "..c.c..",
            },
            {
                "..7.7..",
                ".wdedw.",
                ".ddddd.",
                "..d7d..",
                "..cdc..",
                "..c....",
                ".c.c...",
            },
            {
                "..7.7..",
                ".wdedw.",
                ".ddddd.",
                "..d7d..",
                "..cdc..",
                "....c..",
                "...c.c.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 100, 100, 100 }, frames = {
            {
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
        } },
    },
}
