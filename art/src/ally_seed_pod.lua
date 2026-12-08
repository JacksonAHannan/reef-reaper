-- ally_seed_pod: an ally, a companion of the creature (cardfx2.lua).
-- The Seed Pod: an amber seed with a mint sprout (the code scales it as it
-- swells). idle (4 frames) sways the sprout; idle_glow rims the pod amber,
-- fills it faintly amber_dark (so in the Deep Dark it reads by its colour,
-- job 47's follow-up) and lights the sprout mint.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 7x7, pivot (3,3).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_seed_pod.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_seed_pod` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_seed_pod` or `--pxo-force`.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "...e...",
                "..xdx..",
                ".xwwwx.",
                "xwxwwwv",
                "xwwwwwv",
                ".vwwwv.",
                "..vvv..",
            },
            {
                "..e....",
                "..xdx..",
                ".xwwwx.",
                "xwxwwwv",
                "xwwwwwv",
                ".vwwwv.",
                "..vvv..",
            },
            {
                "...e...",
                "..xdx..",
                ".xwwwx.",
                "xwxwwwv",
                "xwwwwwv",
                ".vwwwv.",
                "..vvv..",
            },
            {
                "....e..",
                "..xdx..",
                ".xwwwx.",
                "xwxwwwv",
                "xwwwwwv",
                ".vwwwv.",
                "..vvv..",
            },
        } },
        { name = "idle_glow", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "...e...",
                "..xex..",
                ".xuuux.",
                "xuxuuuv",
                "xuuuuuv",
                ".vuuuv.",
                "..vvv..",
            },
            {
                "..e....",
                "..xex..",
                ".xuuux.",
                "xuxuuuv",
                "xuuuuuv",
                ".vuuuv.",
                "..vvv..",
            },
            {
                "...e...",
                "..xex..",
                ".xuuux.",
                "xuxuuuv",
                "xuuuuuv",
                ".vuuuv.",
                "..vvv..",
            },
            {
                "....e..",
                "..xex..",
                ".xuuux.",
                "xuxuuuv",
                "xuuuuuv",
                ".vuuuv.",
                "..vvv..",
            },
        } },
    },
}
