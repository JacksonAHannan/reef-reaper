-- ally_egg: an ally, a companion of the creature (cardfx2.lua).
-- The Egg Clutch: an amber egg with a mint embryo inside (drawn at 0.25
-- alpha while it regrows). idle (4 frames): the embryo wriggles side to
-- side; idle_glow rims the shell mint, palest up and left, and lights the
-- embryo.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 5x5, pivot (2,2).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_egg.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_egg` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_egg` or `--pxo-force`.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                ".xxx.",
                "xwwwx",
                "xwdwv",
                "vwwwv",
                ".vvv.",
            },
            {
                ".xxx.",
                "xwwwx",
                "xwwdv",
                "vwwwv",
                ".vvv.",
            },
            {
                ".xxx.",
                "xwwwx",
                "xwdwv",
                "vwwwv",
                ".vvv.",
            },
            {
                ".xxx.",
                "xwwwx",
                "xdwwv",
                "vwwwv",
                ".vvv.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "the embryo is one lit pixel", durations = { 167, 167, 167, 167 }, frames = {
            {
                ".eee.",
                "e...d",
                "e.e.d",
                "d...d",
                ".ddd.",
            },
            {
                ".eee.",
                "e...d",
                "e..ed",
                "d...d",
                ".ddd.",
            },
            {
                ".eee.",
                "e...d",
                "e.e.d",
                "d...d",
                ".ddd.",
            },
            {
                ".eee.",
                "e...d",
                "ee..d",
                "d...d",
                ".ddd.",
            },
        } },
    },
}
