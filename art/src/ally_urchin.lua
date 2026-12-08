-- ally_urchin: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Urchin: a mint test with an amber mouth, ivory and haze spines all
-- round. idle (4 frames) flexes the spines, the straight ones in, then the
-- diagonal ones; idle_glow lights the spine tips, the test's contour and
-- the mouth amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 9x9, pivot (4,4).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_urchin.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_urchin` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_urchin` or `--pxo-force`.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "....7....",
                ".7..6..7.",
                "..6ddd6..",
                "..dcccd..",
                "76dcwcd67",
                "..dcccd..",
                "..6ddd6..",
                ".7..6..7.",
                "....7....",
            },
            {
                ".........",
                ".7..7..7.",
                "..6ddd6..",
                "..dcccd..",
                ".7dcwcd7.",
                "..dcccd..",
                "..6ddd6..",
                ".7..7..7.",
                ".........",
            },
            {
                "....7....",
                ".7..6..7.",
                "..6ddd6..",
                "..dcccd..",
                "76dcwcd67",
                "..dcccd..",
                "..6ddd6..",
                ".7..6..7.",
                "....7....",
            },
            {
                "....7....",
                "....6....",
                "..7ddd7..",
                "..dcccd..",
                "76dcwcd67",
                "..dcccd..",
                "..7ddd7..",
                "....6....",
                "....7....",
            },
        } },
        { name = "idle_glow", loop = true, particles = "the spine tips and the mouth are single lit pixels", durations = { 167, 167, 167, 167 }, frames = {
            {
                "....e....",
                ".e.....e.",
                "...ded...",
                "..d...d..",
                "e.d.x.d.e",
                "..d...d..",
                "...ddd...",
                ".e.....e.",
                "....e....",
            },
            {
                ".........",
                ".e..e..e.",
                "...ded...",
                "..d...d..",
                ".ed.x.de.",
                "..d...d..",
                "...ddd...",
                ".e..e..e.",
                ".........",
            },
            {
                "....e....",
                ".e.....e.",
                "...ded...",
                "..d...d..",
                "e.d.x.d.e",
                "..d...d..",
                "...ddd...",
                ".e.....e.",
                "....e....",
            },
            {
                "....e....",
                ".........",
                "..edede..",
                "..d...d..",
                "e.d.x.d.e",
                "..d...d..",
                "..eddde..",
                ".........",
                "....e....",
            },
        } },
    },
}
