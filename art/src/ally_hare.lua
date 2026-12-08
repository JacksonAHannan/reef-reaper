-- ally_hare: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Hare: a mint slug with ivory-tipped rhinophores and void eyes.
-- idle (4 frames) sways the rhinophores out and in as the parapodia flap
-- down and up; squirt (2 frames, while g.hare.squirt > 0) swells it, the
-- rhinophores flicking back. idle_glow and squirt_glow light the
-- rhinophores, contour and spots mint and the eyes amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 9x7, pivot (4,3).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_hare.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_hare` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_hare` or `--pxo-force`.
return {
    frameW = 9, frameH = 7,
    pivot = { 4, 3 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..7...7..",
                "..e...e..",
                "..ddddd..",
                ".dd0d0dd.",
                "cddedeedc",
                ".cdddddc.",
                "..ccccc..",
            },
            {
                ".7.....7.",
                "..e...e..",
                "..ddddd..",
                ".dd0d0dd.",
                ".ddedeed.",
                "ccdddddcc",
                "..ccccc..",
            },
            {
                "..7...7..",
                "..e...e..",
                "..ddddd..",
                ".dd0d0dd.",
                "cddedeedc",
                ".cdddddc.",
                "..ccccc..",
            },
            {
                "...7.7...",
                "..e...e..",
                "..ddddd..",
                "cdd0d0ddc",
                ".ddedeed.",
                ".cdddddc.",
                "..ccccc..",
            },
        } },
        { name = "squirt", loop = true, durations = { 167, 167 }, frames = {
            {
                "..7...7..",
                "..e...e..",
                ".ddddddd.",
                "ddd0d0ddd",
                "cddedeedc",
                "cdddddddc",
                ".ccccccc.",
            },
            {
                ".7.....7.",
                "..e...e..",
                ".ddddddd.",
                "ddd0d0ddd",
                "cddedeedc",
                "cdddddddc",
                ".ccccccc.",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..e...e..",
                "..d...d..",
                "...ddd...",
                ".d.x.x.d.",
                "e..d.dd.e",
                ".c.....c.",
                "...ccc...",
            },
            {
                ".e.....e.",
                "..d...d..",
                "...ddd...",
                ".d.x.x.d.",
                ".d.d.ddd.",
                "e.......e",
                "...ccc...",
            },
            {
                "..e...e..",
                "..d...d..",
                "...ddd...",
                ".d.x.x.d.",
                "e..d.dd.e",
                ".c.....c.",
                "...ccc...",
            },
            {
                "...e.e...",
                "..d...d..",
                "...ddd...",
                "e..x.x..e",
                ".d.d.ddd.",
                ".c.....c.",
                "...ccc...",
            },
        } },
        { name = "squirt_glow", loop = true, durations = { 167, 167 }, frames = {
            {
                "..e...e..",
                "..d...d..",
                ".d.....d.",
                "d..x.x..d",
                "e..d.dd.e",
                "c.......c",
                "...ccc...",
            },
            {
                ".e.....e.",
                "..d...d..",
                ".d.....d.",
                "d..x.x..d",
                "e..d.dd.e",
                "c.......c",
                "...ccc...",
            },
        } },
    },
}
