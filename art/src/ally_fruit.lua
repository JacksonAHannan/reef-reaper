-- ally_fruit: an ally, a companion of the creature (cardfx2.lua).
-- The Fruiting Body: an ivory bulb with mint spots on a haze stalk, a mint
-- foot (the code scales it as it swells). idle (4 frames): the spots
-- twinkle in turn and the stalk sways under the bulb; idle_glow rims the
-- bulb's lit side and its spots mint (the haze side and the foot stay
-- dark: mint added there reads cyan).
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 7x9, pivot (3,4).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_fruit.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_fruit` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_fruit` or `--pxo-force`.
return {
    frameW = 7, frameH = 9,
    pivot = { 3, 4 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..777..",
                ".7e7d7.",
                "7777776",
                "7d77766",
                ".67766.",
                "..666..",
                "...6...",
                "...6...",
                "..ccc..",
            },
            {
                "..777..",
                ".7e7d7.",
                "7777776",
                "7e77766",
                ".67766.",
                "..666..",
                "..6....",
                "...6...",
                "..ccc..",
            },
            {
                "..777..",
                ".7d7e7.",
                "7777776",
                "7e77766",
                ".67766.",
                "..666..",
                "...6...",
                "...6...",
                "..ccc..",
            },
            {
                "..777..",
                ".7d7e7.",
                "7777776",
                "7d77766",
                ".67766.",
                "..666..",
                "....6..",
                "...6...",
                "..ccc..",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "..eee..",
                ".ee.d..",
                "e......",
                "ed.....",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                "..eee..",
                ".ee.d..",
                "e......",
                "ee.....",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                "..eee..",
                ".ed.e..",
                "e......",
                "ee.....",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
            {
                "..eee..",
                ".ed.e..",
                "e......",
                "ed.....",
                ".......",
                ".......",
                ".......",
                ".......",
                ".......",
            },
        } },
    },
}
