-- ally_turtle: an ally, a companion of the creature (cardfx2.lua).
-- The Sea Turtle: an amber-plated mint shell, mint head and flippers.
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
        { name = "idle", loop = true, durations = { 167 }, frames = {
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
        } },
    },
}
