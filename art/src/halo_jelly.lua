-- halo_jelly: an ally, an item's companion of the creature.
-- A halo jelly (the Jellyfish Halo item): a small violet bell with a mint rim
-- and mint tentacles that circles the creature. idle pulses (3 frames, 180 ms);
-- idle_glow lights the rim and a glint on the bell.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 9x9, pivot (4,4), hitbox 1,0 7x6.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/halo_jelly.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=halo_jelly` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=halo_jelly` or `--pxo-force`.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 1, y = 0, w = 7, h = 6 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 180, 180, 180 }, frames = {
            {
                "...hhh...",
                "..hiihh..",
                ".hihhhhg.",
                ".hhhhhgg.",
                ".ddddddd.",
                "..c.c.c..",
                ".c..c..c.",
                "..c.c.c..",
                ".........",
            },
            {
                "...hhh...",
                "..hiihh..",
                "..hhhhg..",
                "..hhhgg..",
                "..ddddd..",
                "...c.c...",
                "..c...c..",
                "...c.c...",
                "..c...c..",
            },
            {
                "...hhh...",
                "..hiihh..",
                ".hihhhhg.",
                "..hhhhg..",
                ".d.ddd.d.",
                ".c.c.c.c.",
                "..c...c..",
                ".c.....c.",
                ".........",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 180, 180, 180 }, frames = {
            {
                ".........",
                "...i.....",
                ".........",
                ".........",
                "..e.e.e..",
                ".........",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                "...i.....",
                ".........",
                ".........",
                "...e.e...",
                ".........",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                "...i.....",
                ".........",
                ".........",
                ".e..e..e.",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
    },
}
