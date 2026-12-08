-- ally_lamprey: an ally, a companion of the creature (cardfx2.lua).
-- A Lamprey: an amber sucker disc with ivory teeth on a wriggling mint body.
-- idle (4 frames) runs an S-wave down the body twice, the disc open, then
-- closed; idle_glow lights the disc and eyes amber (the teeth while it
-- gapes) and the body's left edge mint.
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
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..www..",
                ".w707w.",
                "..ede..",
                "...dd..",
                "..dd...",
                "...dd..",
                "....c..",
            },
            {
                "..www..",
                ".w707w.",
                "..ede..",
                "..dd...",
                "...dd..",
                "..dd...",
                "..c....",
            },
            {
                "..www..",
                ".w777w.",
                "..ede..",
                "...dd..",
                "..dd...",
                "...dd..",
                "....c..",
            },
            {
                "..www..",
                ".w777w.",
                "..ede..",
                "..dd...",
                "...dd..",
                "..dd...",
                "..c....",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..xxx..",
                ".x7.7x.",
                "..x.x..",
                "...d...",
                "..d....",
                "...d...",
                "....c..",
            },
            {
                "..xxx..",
                ".x7.7x.",
                "..x.x..",
                "..d....",
                "...d...",
                "..d....",
                "..c....",
            },
            {
                "..xxx..",
                ".x...x.",
                "..x.x..",
                "...d...",
                "..d....",
                "...d...",
                "....c..",
            },
            {
                "..xxx..",
                ".x...x.",
                "..x.x..",
                "..d....",
                "...d...",
                "..d....",
                "..c....",
            },
        } },
    },
}
