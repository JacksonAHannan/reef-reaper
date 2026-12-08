-- ally_hare: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Hare: a mint slug with ivory-tipped rhinophores and void eyes;
-- squirt swells it (while g.hare.squirt > 0).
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
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "..7...7..",
                "..e...e..",
                "..ddddd..",
                ".dd0d0dd.",
                "cddedeedc",
                ".cdddddc.",
                "..ccccc..",
            },
        } },
        { name = "squirt", durations = { 167 }, frames = {
            {
                "..7...7..",
                "..e...e..",
                ".ddddddd.",
                "ddd0d0ddd",
                "cddedeedc",
                "cdddddddc",
                ".ccccccc.",
            },
        } },
    },
}
