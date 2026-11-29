-- pilot_fish: a familiar, an ally that swims with the creature.
-- The pilot fish (the Pilot Fish item): a mint fish banded with dark stripes,
-- amber eyes. idle sculls the tail (3 frames, 140 ms); idle_glow lights the eyes
-- and the snout.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 9x12, pivot (4,5), hitbox 1,1 6x9.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/pilot_fish.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=pilot_fish` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=pilot_fish` or `--pxo-force`.
return {
    frameW = 9, frameH = 12,
    pivot = { 4, 5 },
    hitbox = { x = 1, y = 1, w = 6, h = 9 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 140, 140, 140 }, frames = {
            {
                "...ee....",
                "..eddc...",
                ".wdddcw..",
                ".bbbbbb..",
                ".dedddc..",
                "cbbbbbbc.",
                ".ddddcc..",
                "..bbbbb..",
                "..dddc...",
                "...bb....",
                "...dc....",
                "..c..c...",
            },
            {
                "...ee....",
                "..eddc...",
                ".wdddcw..",
                ".bbbbbb..",
                ".dedddc..",
                "cbbbbbbc.",
                ".ddddcc..",
                "..bbbbb..",
                "..dddc...",
                "...bb....",
                "..dc.....",
                ".c..c....",
            },
            {
                "...ee....",
                "..eddc...",
                ".wdddcw..",
                ".bbbbbb..",
                ".dedddc..",
                "cbbbbbbc.",
                ".ddddcc..",
                "..bbbbb..",
                "..dddc...",
                "...bb....",
                "....dc...",
                "...c..c..",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 140, 140, 140 }, frames = {
            {
                "...ee....",
                ".........",
                ".x....x..",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
            {
                "...ee....",
                ".........",
                ".x....x..",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
            {
                "...ee....",
                ".........",
                ".x....x..",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
    },
}
