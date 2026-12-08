-- ally_puffer: an ally, a companion of the creature (cardfx2.lua).
-- The Pufferfish: idle a small amber puffer with void eyes and mint fins;
-- puff blown round, ivory spines out (while g.puffer.puff > 0).
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up (meta.faces).
-- Frame 11x11, pivot (5,5).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/ally_puffer.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=ally_puffer` (rows copied
-- unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=ally_puffer` or `--pxo-force`.
return {
    frameW = 11, frameH = 11,
    pivot = { 5, 5 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, durations = { 167 }, frames = {
            {
                "...........",
                "...........",
                "....www....",
                "...w0w0w...",
                "..dwwwwwd..",
                "...wxxxw...",
                "...vxxxv...",
                "....vvv....",
                ".....d.....",
                "....d.d....",
                "...........",
            },
        } },
        { name = "puff", durations = { 167 }, frames = {
            {
                ".....7.....",
                "..7.www.7..",
                "...wwwww...",
                ".7wx0w0xw7.",
                "..wwwwwww..",
                "7wwxxxxxww7",
                "..wxxxxxw..",
                ".7wwxxxww7.",
                "...vwwwv...",
                "..7.vvv.7..",
                ".....d.....",
            },
        } },
    },
}
