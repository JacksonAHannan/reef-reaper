-- ally_cookiecutter: an ally, a companion of the creature (cardfx2.lua).
-- The Cookiecutter: a small haze shark seen from above, void eyes, its belly
-- lit mint_light. idle (4 frames) flicks the tail left and right, the
-- pectoral fins sweeping back on each flick; idle_glow lights the belly
-- collar and tail mint and the eyes amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 7x5, pivot (3,2).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_cookiecutter.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_cookiecutter` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_cookiecutter` or `--pxo-force`.
return {
    frameW = 7, frameH = 5,
    pivot = { 3, 2 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..666..",
                ".60606.",
                "67eee76",
                "..6e6..",
                "..6.6..",
            },
            {
                "..666..",
                ".60606.",
                ".7eee7.",
                "6.6e6.6",
                ".6.6...",
            },
            {
                "..666..",
                ".60606.",
                "67eee76",
                "..6e6..",
                "..6.6..",
            },
            {
                "..666..",
                ".60606.",
                ".7eee7.",
                "6.6e6.6",
                "...6.6.",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                ".......",
                "..x.x..",
                ".deeed.",
                "..ded..",
                "..d.d..",
            },
            {
                ".......",
                "..x.x..",
                ".deeed.",
                "..ded..",
                ".d.d...",
            },
            {
                ".......",
                "..x.x..",
                ".deeed.",
                "..ded..",
                "..d.d..",
            },
            {
                ".......",
                "..x.x..",
                ".deeed.",
                "..ded..",
                "...d.d.",
            },
        } },
    },
}
