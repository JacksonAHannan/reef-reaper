-- Coiler adult's body (form 2, the Twilight on; art/QUEUE.md job 33, readiness
-- A2): coiler_body grown, to go with coiler_adult's head (more chevrons):
--   segment  4 frames (120, 100, 140, 100), looping: the base's ring (a
--            translucent band, glow_deep in a glow_dark rim, either side of
--            the wine-red band) with a chevron in magenta_dark across it,
--            pointing at the head like the head's own (its tip above the
--            band, its arms below). Its light (segment_glow) strobes as the
--            base's: the rim dim, rising, at its peak, falling; the chevron
--            flares magenta at the peak and fades magenta_mid after, as the
--            head's do, so a magenta pulse runs down the coil with the blue
--   tail     1 frame: the last piece, the chevron's tip above the band and a
--            second on the taper; a magenta spark before the lit tip
-- Same contract as coiler_body: frame 5x8, pivot (2,2) at the ring's centre,
-- meta.faces "up", meta.link 4. fx_enemies.lua (fx.coilBody) draws it for an adult
-- or elder Coiler (the elder's own when coiler_body_elder is drawn).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/coiler_body_adult.pxo is the master copy
-- (layers body and glow). This file is derived from it with
-- `lovec art/tool --from-pxo=coiler_body_adult` (rows copied unchanged; only
-- this header, the pivot, meta, the anim names and the loop flags added).
-- Never run `--pxo-only=coiler_body_adult` or `--pxo-force`.
return {
    frameW = 5, frameH = 8,
    pivot = { 2, 2 },
    meta = { faces = "up", link = 4 },
    anims = {
        { name = "segment", loop = true, durations = { 120, 100, 140, 100 }, frames = {
            {
                ".kkk.",
                "kjFjk",
                "kpqpk",
                "kFjFk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjFjk",
                "kpqpk",
                "kFjFk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjFjk",
                "kpqpk",
                "kFjFk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kjFjk",
                "kpqpk",
                "kFjFk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "tail", loop = false, durations = { 167 }, frames = {
            {
                ".kkk.",
                "kjFjk",
                "kpqpk",
                ".kFk.",
                ".kjk.",
                ".kqk.",
                "..k..",
                "..k..",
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
                "mlHlm",
                "m...m",
                "mHnHm",
                ".mmm.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".lll.",
                "l.G.l",
                "l...l",
                "lGkGl",
                ".lll.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "tail_glow", loop = false, durations = { 167 }, frames = {
            {
                ".lll.",
                "l.G.l",
                "l...l",
                ".lGl.",
                ".l.l.",
                ".l.l.",
                "..H..",
                "..n..",
            },
        } },
    },
}
