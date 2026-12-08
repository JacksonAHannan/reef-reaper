-- ally_cucumber: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Cucumber: a mint sausage with ivory papillae on its back, tube
-- feet beneath, its feeding tentacles mint_light at the right.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 9x5, pivot (4,2).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_cucumber.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_cucumber` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_cucumber` or `--pxo-force`.
return {
    frameW = 9, frameH = 5,
    pivot = { 4, 2 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "..7.7.7..",
                ".edddddde",
                "cddcddcdd",
                ".ccccccce",
                "..c.c.c..",
            },
        } },
    },
}
