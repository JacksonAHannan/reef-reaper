-- Coiler elder's body (form 3, the Deep Dark on; art/QUEUE.md job 33,
-- readiness A2): coiler_body old, to go with coiler_elder's crowned, scarred
-- head:
--   segment  4 frames (120, 100, 140, 100), looping: the base's ring with the
--            krait's banding aged, the wine-red band grown a row broader
--            toward the tail, and a slate scar nicked into the translucent
--            band above it. Its light (segment_glow) is an elder's, little:
--            two flank pixels at rest, the rim glow_dark as the light passes,
--            the flanks glow_mid at its peak; one dim light running down the
--            coil, as the head's runs down its chevron
--   tail     1 frame: the last piece, scarred, the band broad, tapering to a
--            tip lit only glow_mid
-- Same contract as coiler_body: frame 5x8, pivot (2,2) at the ring's centre,
-- meta.faces "up", meta.link 4. fx_enemies.lua (fx.coilBody) draws it for an elder
-- Coiler.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/coiler_body_elder.pxo is the master copy
-- (layers body and glow). This file is derived from it with
-- `lovec art/tool --from-pxo=coiler_body_elder` (rows copied unchanged; only
-- this header, the pivot, meta, the anim names and the loop flags added).
-- Never run `--pxo-only=coiler_body_elder` or `--pxo-force`.
return {
    frameW = 5, frameH = 8,
    pivot = { 2, 2 },
    meta = { faces = "up", link = 4 },
    anims = {
        { name = "segment", loop = true, durations = { 120, 100, 140, 100 }, frames = {
            {
                ".kkk.",
                "kj4jk",
                "kpqpk",
                "kpppk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kj4jk",
                "kpqpk",
                "kpppk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kj4jk",
                "kpqpk",
                "kpppk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "kj4jk",
                "kpqpk",
                "kpppk",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "tail", loop = false, durations = { 167 }, frames = {
            {
                ".kkk.",
                "kj4jk",
                "kpqpk",
                ".kpk.",
                ".kjk.",
                ".kqk.",
                "..k..",
                "..k..",
            },
        } },
        { name = "segment_glow", loop = true, particles = "an elder's light: two flank pixels at rest", durations = { 120, 100, 140, 100 }, frames = {
            {
                ".....",
                ".....",
                "k...k",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
            },
            {
                ".k.k.",
                "k...k",
                "k...k",
                "k...k",
                ".k.k.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".kkk.",
                "k...k",
                "l...l",
                "k...k",
                ".kkk.",
                ".....",
                ".....",
                ".....",
            },
            {
                ".k.k.",
                "k...k",
                "k...k",
                "k...k",
                ".k.k.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "tail_glow", loop = false, particles = "an elder's light: two flank pixels", durations = { 167 }, frames = {
            {
                ".....",
                ".....",
                "k...k",
                ".....",
                ".....",
                ".....",
                "..k..",
                "..l..",
            },
        } },
    },
}
