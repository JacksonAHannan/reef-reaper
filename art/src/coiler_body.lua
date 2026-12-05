-- The Coiler's body (art/src/coiler.lua is its head): the pieces the code lays
-- round the ring behind the head, turning each along it, like the head facing
-- up (toward the head) in the art (meta.faces).
--   segment  4 frames (120, 100, 140, 100), looping: one ring of the krait's
--            body, a round piece 5 px across: a translucent band (glow_deep
--            in a glow_dark rim) either side of a wine-red band (coral_deep,
--            coral_dark crown). Its light (segment_glow) strobes: the rim dim,
--            rising, at its peak with the bands lit blue-white, falling. Give
--            each piece its own phase (its index along the body) so the light
--            runs down the coil; meta.link is the spacing, 4 art px (12 px)
--   tail     1 frame: the last piece, the same ring tapering to a lit tip
--            (glow_light), drawn after the last segment
-- Frame 5x8, pivot (2,2): the ring's centre in both (the tail's taper runs
-- on to row 7, away from the head).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/coiler_body.pxo is the master copy (layers
-- body and glow). This file is derived from it with
-- `lovec art/tool --from-pxo=coiler_body` (rows copied unchanged; only this
-- header, the pivot, meta, the anim names and the loop/particles flags added).
-- Never run `--pxo-only=coiler_body` or `--pxo-force`.
return {
    frameW = 5, frameH = 8,
    pivot = { 2, 2 },
    meta = { faces = "up", link = 4 },
    anims = {
        { name = "segment", loop = true, durations = { 120, 100, 140, 100 }, frames = {
            {
                ".kkk.",
                "kjjjk",
                "kpqpk",
                "kjjjk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjjjk",
                "kpqpk",
                "kjjjk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjjjk",
                "kpqpk",
                "kjjjk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjjjk",
                "kpqpk",
                "kjjjk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "segment_glow", loop = true, durations = { 120, 100, 140, 100 }, frames = {
            {
                ".kkk.",
                "k...k",
                "k...k",
                "k...k",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".lll.",
                "l.k.l",
                "l...l",
                "l.k.l",
                ".lll.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".mmm.",
                "mlnlm",
                "m...m",
                "mlnlm",
                ".mmm.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".lll.",
                "l.k.l",
                "l...l",
                "l.k.l",
                ".lll.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "tail", loop = false, durations = { 167 }, frames = {
            {
                ".kkk.",
                "kjjjk",
                "kpqpk",
                ".kjk.",
                ".kjk.",
                ".kqk.",
                "..k..",
                "..k..",
            },
        } },
        { name = "tail_glow", loop = false, durations = { 167 }, frames = {
            {
                ".lll.",
                "l.k.l",
                "l...l",
                ".l.l.",
                ".l.l.",
                ".l.l.",
                "..m..",
                "..n..",
            },
        } },
    },
}
