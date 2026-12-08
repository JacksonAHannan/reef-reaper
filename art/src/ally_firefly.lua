-- ally_firefly: an ally, a Gills companion of the creature (cardfx2.lua).
-- The Firefly Squid: a tiny mint squid with an amber-light photophore. idle
-- jets (4 frames): arms spread, trailing, bunched as the mantle squeezes,
-- trailing; idle_glow lights the mantle tip, the arm tips and the
-- photophore, which flares ivory on the squeeze.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 5x5, pivot (2,2).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_firefly.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_firefly` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_firefly` or `--pxo-force`.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 100, 100, 100, 100 }, frames = {
            {
                "..e..",
                ".ede.",
                ".dxd.",
                ".ddd.",
                "c.c.c",
            },
            {
                "..e..",
                ".ede.",
                ".dxd.",
                ".ddd.",
                ".c.c.",
            },
            {
                "..e..",
                ".ede.",
                ".dxd.",
                "..d..",
                "..c..",
            },
            {
                "..e..",
                ".ede.",
                ".dxd.",
                ".ddd.",
                ".c.c.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "the mantle tip is one lit pixel", durations = { 100, 100, 100, 100 }, frames = {
            {
                "..e..",
                ".e.e.",
                ".x7x.",
                ".dxd.",
                "d.d.d",
            },
            {
                "..e..",
                ".e.e.",
                ".x7x.",
                ".dxd.",
                ".d.d.",
            },
            {
                "..e..",
                ".e.e.",
                ".777.",
                "..x..",
                "..d..",
            },
            {
                "..e..",
                ".e.e.",
                ".x7x.",
                ".dxd.",
                ".d.d.",
            },
        } },
    },
}
