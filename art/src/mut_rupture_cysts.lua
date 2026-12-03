-- Mutation: rupture_cysts (Rupture Cysts). Flesh cysts climb the flank from
-- the rear; the top one swells, glows and ruptures.
-- Attaches at fin_l (mirrored at fin_r), drawn over the body. stage1 = tier I,
-- stage2 = tier II, stage3 = tier III.
--   stage1  one round cyst
--   stage2  a second cyst above it, swelling mint, ready to burst
--   stage3  tier III (each rupture throws 3 hunting spores): the top cyst a
--           spore pod (acid) studded with three amber_light spores; it
--           swells, ruptures and throws the three out, each with a trail,
--           curving off as they hunt, and buds again. Kept off the Moray's
--           hitbox (nothing in the frame's right column).
-- They climb the flank: blobs at the bottom corners read as feet.
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_rupture_cysts.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level): the flesh cysts give no light, so
-- stage1 has none.
--   stage2  the mint cyst glowing from its core, then wider as it swells
--   stage3  the pod's core and its spores lit, the whole pod blazing and
--           the spores white-hot, then the thrown spores and their trails,
--           dimming as they curve off, and the new bud
return {
    frameW = 8, frameH = 9,
    pivot = { 7, 8 },
    meta = { upgrade = "rupture_cysts", sockets = { "fin_l" }, layer = "over" },
    anims = {
        { name = "stage1", particles = "spores are single pixels", frames = {
            {
                "........",
                "........",
                "........",
                "........",
                "........",
                "....ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 160 }, particles = "spores are single pixels", frames = {
            {
                "........",
                "....ed..",
                "...eddc.",
                "...ddcc.",
                "....cc..",
                "....ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "........",
                "....e7..",
                "...e7dc.",
                "...ddcc.",
                "....cc..",
                "....ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
        } },
        { name = "stage3", loop = true, particles = "the three spores and their trails are single pixels", durations = { 300, 140, 110, 200 }, frames = {
            {
                ".....x..",
                "....CB..",
                "..xCCBA.",
                "...BBAA.",
                "...xAA..",
                "....ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "....Cx..",
                "...CCCB.",
                "..xCCBA.",
                "...BBAA.",
                "...xAA..",
                "....ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "......x.",
                "x....B..",
                ".B.B.A..",
                "...BAA..",
                "..B.AA..",
                ".x..ts..",
                "...tssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "....xB..",
                "........",
                "B.......",
                "x...CB..",
                "....AA..",
                ".B..ts..",
                "x..tssr.",
                "...ssrr.",
                "....rr..",
            },
        } },
        { name = "stage2_glow", loop = true, durations = { 300, 160 }, frames = {
            {
                "........",
                "........",
                "....b...",
                "....b...",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "........",
                "........",
                "...b.b..",
                "...bc...",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the hunting spores and the new bud are single lights", durations = { 300, 140, 110, 200 }, frames = {
            {
                ".....u..",
                "....A...",
                "..uAB...",
                "....A...",
                "...u....",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "....Aw..",
                "...ABAA.",
                "..wBBA..",
                "...AA...",
                "...w....",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "......v.",
                "v....A..",
                ".A.A....",
                "...A....",
                "..A.....",
                ".v......",
                "........",
                "........",
                "........",
            },
            {
                "....uA..",
                "........",
                "A.......",
                "u...A...",
                "........",
                ".A......",
                "u.......",
                "........",
                "........",
            },
        } },
    },
}
