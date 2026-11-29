-- Mutation: adrenal_core (Adrenal Core). Two amber adrenal glands swell on the
-- flanks either side of the core (outside the hitbox) and beat; red veins
-- run from them, and the beat quickens with the stacks.
-- Attaches at core, drawn over the body. stage1 = 1-2 stacks, stage2 = 3-4,
-- stage3 = 5.
--   stage1  two small glands, beating
--   stage2  bigger glands, veins running up and down from them
--   stage3  swollen glands, veins to the shoulders and tail, a hard
--           two-beat pulse
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 15, frameH = 9,
    pivot = { 7, 4 },
    meta = { upgrade = "adrenal_core", sockets = { "core" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, durations = { 260, 200 }, particles = "vein flecks are single pixels", frames = {
            {
                "...............",
                "...............",
                "...............",
                ".xw.........xw.",
                "xwvu.......xwvu",
                ".vu.........vu.",
                "...............",
                "...............",
                "...............",
            },
            {
                "...............",
                "...............",
                "...............",
                ".wv.........wv.",
                "wvuu.......wvuu",
                ".uu.........uu.",
                "...............",
                "...............",
                "...............",
            },
        } },
        { name = "stage2", loop = true, durations = { 200, 160 }, particles = "vein flecks are single pixels", frames = {
            {
                "...............",
                "r.............r",
                ".r...........r.",
                ".xw.........xw.",
                "xwwv.......xwwv",
                "wvvu.......wvvu",
                ".vu.........vu.",
                "r.............r",
                "...............",
            },
            {
                "...............",
                "r.............r",
                ".r...........r.",
                ".wv.........wv.",
                "wvvu.......wvvu",
                "vvuu.......vvuu",
                ".uu.........uu.",
                "r.............r",
                "...............",
            },
        } },
        { name = "stage3", loop = true, durations = { 140, 110 }, particles = "vein flecks are single pixels", frames = {
            {
                "r.............r",
                ".r...........r.",
                ".xx.........xx.",
                "xwwv.......xwwv",
                "xwwv.......xwwv",
                "wvvu.......wvvu",
                ".vu.........vu.",
                ".r...........r.",
                "r.............r",
            },
            {
                "s.............s",
                ".r...........r.",
                ".xw.........xw.",
                "xwvv.......xwvv",
                "wvvu.......wvvu",
                "vvuu.......vvuu",
                ".uu.........uu.",
                ".s...........s.",
                "r.............r",
            },
        } },
    },
}
