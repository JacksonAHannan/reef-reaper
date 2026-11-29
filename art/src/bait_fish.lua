-- bait_fish: a familiar, an ally that swims with the creature.
-- One bait fish (the Bait Ball item draws 3-5 of them): a tiny mint fish, amber
-- eyes. idle flicks the tail (3 frames, 120 ms); idle_glow lights the eyes.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 7x7, pivot (3,3), hitbox 2,1 3x4.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/bait_fish.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=bait_fish` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=bait_fish` or `--pxo-force`.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 2, y = 1, w = 3, h = 4 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 120, 120, 120 }, frames = {
            {
                "...e...",
                "..ede..",
                ".wdddw.",
                "..ddd..",
                "..dcd..",
                "...c...",
                "..c.c..",
            },
            {
                "...e...",
                "..ede..",
                ".wdddw.",
                "..ddd..",
                "..dcd..",
                "..c....",
                ".c.c...",
            },
            {
                "...e...",
                "..ede..",
                ".wdddw.",
                "..ddd..",
                "..dcd..",
                "....c..",
                "...c.c.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 120, 120, 120 }, frames = {
            {
                ".......",
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                ".......",
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                ".......",
                ".......",
                ".x...x.",
                ".......",
                ".......",
                ".......",
                ".......",
            },
        } },
    },
}
