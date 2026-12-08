-- ally_polyp: an ally, a companion of the creature (cardfx2.lua).
-- The Polyp Ring: a mint polyp, its crown of mint_light tentacles round an
-- amber mouth, on an ivory-haze stalk.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 7x7, pivot (3,3).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_polyp.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_polyp` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_polyp` or `--pxo-force`.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "e.e.e.e",
                "d.ddd.d",
                ".ddwdd.",
                ".cdddc.",
                "..c6c..",
                "..c6c..",
                "..666..",
            },
        } },
    },
}
