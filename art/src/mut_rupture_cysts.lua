-- Mutation: rupture_cysts (Rupture Cysts). Flesh cysts climb the flank from
-- the rear; the top one swells, glows and ruptures in a puff of spores.
-- Attaches at fin_l (mirrored at fin_r), drawn over the body. stage1 = 1-2
-- stacks, stage2 = 3-4, stage3 = 5.
--   stage1  one round cyst
--   stage2  a second cyst above it, swelling mint, ready to burst
--   stage3  three cysts; the mint one ruptures and puffs spores, then
--           swells again
-- They climb the flank: blobs at the bottom corners read as feet.
-- Hand-drawn (2026-11-28); art/src is the master copy.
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
        { name = "stage3", loop = true, durations = { 300, 120, 260 }, particles = "spores are single pixels", frames = {
            {
                "....ed..",
                "...eddc.",
                "...ddcc.",
                ".ts.cc..",
                "tssr....",
                "ssrrts..",
                ".rrtssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "e.....d.",
                "...7....",
                ".e....e.",
                ".tsd....",
                "tssr..e.",
                "ssrrts..",
                ".rrtssr.",
                "...ssrr.",
                "....rr..",
            },
            {
                "........",
                "........",
                "....ed..",
                ".ts.dc..",
                "tssr....",
                "ssrrts..",
                ".rrtssr.",
                "...ssrr.",
                "....rr..",
            },
        } },
    },
}
