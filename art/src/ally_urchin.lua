-- ally_urchin: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Urchin: a mint test with an amber mouth, ivory and haze spines all
-- round.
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
        { name = "idle", loop = true, durations = { 167 }, frames = {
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
        } },
    },
}
