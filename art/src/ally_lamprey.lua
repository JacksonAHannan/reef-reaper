-- ally_lamprey: an ally, a companion of the creature (cardfx2.lua).
-- A Lamprey: an amber sucker disc with ivory teeth on a wriggling mint body.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 7x7, pivot (3,3).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_lamprey.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_lamprey` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_lamprey` or `--pxo-force`.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "..www..",
                ".w707w.",
                "..ede..",
                "...dd..",
                "..dd...",
                "...dd..",
                "....c..",
            },
        } },
    },
}
