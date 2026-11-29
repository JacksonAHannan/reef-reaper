-- cleaner_shrimp: a familiar, an ally that swims with the creature.
-- The cleaner shrimp (the Cleaner Shrimp item): an ivory shrimp seen from above,
-- a mint stripe down its back, a mint tail fan, amber eyes. idle waves the long
-- antennae (3 frames, 160 ms); idle_glow lights the eyes.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 11x13, pivot (5,7), hitbox 3,3 5x9.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/cleaner_shrimp.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=cleaner_shrimp` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=cleaner_shrimp` or `--pxo-force`.
return {
    frameW = 11, frameH = 13,
    pivot = { 5, 7 },
    hitbox = { x = 3, y = 3, w = 5, h = 9 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 160, 160, 160 }, frames = {
            {
                ".e.......e.",
                "..e.....e..",
                "...e...e...",
                "...w7c7w...",
                "..576c675..",
                "...76c67...",
                "..576c675..",
                "...76c67...",
                "....6c6....",
                "....6c6....",
                "....5c5....",
                "...dcccd...",
                "..dd...dd..",
            },
            {
                "e.......e..",
                ".e.....e...",
                "..e...e....",
                "...w7c7w...",
                "..576c675..",
                "...76c67...",
                "..576c675..",
                "...76c67...",
                "....6c6....",
                "....6c6....",
                "....5c5....",
                "...dcccd...",
                "..dd...dd..",
            },
            {
                "..e.......e",
                "...e.....e.",
                "....e...e..",
                "...w7c7w...",
                "..576c675..",
                "...76c67...",
                "..576c675..",
                "...76c67...",
                "....6c6....",
                "....6c6....",
                "....5c5....",
                "...dcccd...",
                "..dd...dd..",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 160, 160, 160 }, frames = {
            {
                "...........",
                "...........",
                "...........",
                "...x...x...",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...........",
                "...x...x...",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...........",
                "...x...x...",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
            },
        } },
    },
}
