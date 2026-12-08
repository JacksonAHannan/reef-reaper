-- ally_turtle: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Turtle: an amber-plated mint shell, mint head and flippers. idle
-- (4 frames) strokes the front flippers forward, out, back, out; idle_glow
-- lights the flippers, head and shell rim mint, the eyes and centre plate
-- amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 9x9, pivot (4,4).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_turtle.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_turtle` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_turtle` or `--pxo-force`.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167, 167, 167, 167 }, frames = {
            {
                "....d....",
                "...ded...",
                "dd.ccc.dd",
                ".dcwvwcd.",
                "..cvwvc..",
                "..cwvwc..",
                ".dccwccd.",
                "d..ccc..d",
                "....c....",
            },
            {
                "....d....",
                "...ded...",
                "...ccc...",
                "ddcwvwcdd",
                "..cvwvc..",
                "..cwvwc..",
                ".dccwccd.",
                "d..ccc..d",
                "....c....",
            },
            {
                "....d....",
                "...ded...",
                "...ccc...",
                ".dcwvwcd.",
                "d.cvwvc.d",
                "..cwvwc..",
                ".dccwccd.",
                ".d.ccc.d.",
                "....c....",
            },
            {
                "....d....",
                "...ded...",
                "...ccc...",
                "ddcwvwcdd",
                "..cvwvc..",
                "..cwvwc..",
                ".dccwccd.",
                "d..ccc..d",
                "....c....",
            },
        } },
        { name = "idle_glow", loop = true, particles = "the eyes, the centre plate and the snout are single lit pixels", durations = { 167, 167, 167, 167 }, frames = {
            {
                "....e....",
                "...x.x...",
                "ee.ddd.ee",
                "..d...d..",
                "..d.x.d..",
                "..d...d..",
                "..c...c..",
                "d..ccc..d",
                "....c....",
            },
            {
                "....e....",
                "...x.x...",
                "...ddd...",
                "eed...dee",
                "..d.x.d..",
                "..d...d..",
                "..c...c..",
                "d..ccc..d",
                "....c....",
            },
            {
                "....e....",
                "...x.x...",
                "...ddd...",
                ".ed...de.",
                "e.d.x.d.e",
                "..d...d..",
                "..c...c..",
                ".d.ccc.d.",
                "....c....",
            },
            {
                "....e....",
                "...x.x...",
                "...ddd...",
                "eed...dee",
                "..d.x.d..",
                "..d...d..",
                "..c...c..",
                "d..ccc..d",
                "....c....",
            },
        } },
    },
}
