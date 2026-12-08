-- ally_lure: an ally, a companion of the creature (cardfx2.lua).
-- The Lure Gut's lure: an amber-light orb with an ivory heart on a mint
-- stalk; idle_glow lights the orb.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 5x5, pivot (2,2).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_lure.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_lure` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_lure` or `--pxo-force`.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "..x..",
                ".xwx.",
                "xw7wv",
                ".vwv.",
                "..c..",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167 }, frames = {
            {
                "..x..",
                ".xwx.",
                "xw7wx",
                ".xwx.",
                ".....",
            },
        } },
    },
}
