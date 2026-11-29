-- remora: a familiar, an ally that swims with the creature.
-- The remora (the Remora item): a mint fish seen from above, the striped ivory
-- sucker disc on its head, amber eyes. idle sculls the forked tail (3 frames,
-- 140 ms); idle_glow lights the eyes amber and the disc's ridges.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 11x13, pivot (5,6), hitbox 3,1 5x9.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/remora.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=remora` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=remora` or `--pxo-force`.
return {
    frameW = 11, frameH = 13,
    pivot = { 5, 6 },
    hitbox = { x = 3, y = 1, w = 5, h = 9 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 140, 140, 140 }, frames = {
            {
                "....ccc....",
                "...c767c...",
                "...c676c...",
                "...c767c...",
                "..wcdddcw..",
                "...ddedd...",
                ".b.ddedd.b.",
                "..bdddddb..",
                "...ddedd...",
                "....ddd....",
                "....cdc....",
                ".....c.....",
                "....c.c....",
            },
            {
                "....ccc....",
                "...c767c...",
                "...c676c...",
                "...c767c...",
                "..wcdddcw..",
                "...ddedd...",
                ".b.ddedd.b.",
                "..bdddddb..",
                "...ddedd...",
                "....ddd....",
                "...cdc.....",
                "...c.......",
                "..c.c......",
            },
            {
                "....ccc....",
                "...c767c...",
                "...c676c...",
                "...c767c...",
                "..wcdddcw..",
                "...ddedd...",
                ".b.ddedd.b.",
                "..bdddddb..",
                "...ddedd...",
                "....ddd....",
                ".....cdc...",
                ".......c...",
                "......c.c..",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 140, 140, 140 }, frames = {
            {
                "...........",
                "....e.e....",
                ".....e.....",
                "....e.e....",
                "..x.....x..",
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
                "....e.e....",
                ".....e.....",
                "....e.e....",
                "..x.....x..",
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
                "....e.e....",
                ".....e.....",
                "....e.e....",
                "..x.....x..",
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
