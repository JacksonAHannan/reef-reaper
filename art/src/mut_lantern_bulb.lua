-- Mutation: lantern_bulb (Lantern Bulb). Violet glass bulbs, lit amber, hang
-- off the tail on flesh stalks: the nest the circling lures come from.
-- Attaches at tail, drawn under the body. stage1 = tier I, stage2 = tier II,
-- stage3 = tier III.
--   stage1  one bulb on a short stalk
--   stage2  a second, smaller bulb on its own stalk, off to one side
--           (a mirrored pair reads as legs)
--   stage3  tier III (a fish a lure kills bursts into a spore): the two
--           bulbs flickering, and below the big one a spore pod (acid,
--           amber_light spores) on a flesh stalk that ripens, bursts into
--           spores and buds again
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_lantern_bulb.pxo).
return {
    frameW = 8, frameH = 10,
    pivot = { 3, 0 },
    meta = { upgrade = "lantern_bulb", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", frames = {
            {
                "...s....",
                "...r....",
                "..hih...",
                ".hwxwg..",
                ".hwwvg..",
                "..ggg...",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage2", frames = {
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "......g.",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage3", loop = true, particles = "the burst's spores are single pixels", durations = { 260, 140, 120, 220 }, frames = {
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "...r..g.",
                "..CxB...",
                ".CBBA...",
                "..BA....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hxxwgr.",
                ".hwwvghi",
                "..ggg.xg",
                "...r..g.",
                "..xCx...",
                ".CCxB...",
                "..BA....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwxvghi",
                "..ggg.wg",
                ".x.r..g.",
                "..A.A...",
                "x.BAA.x.",
                "..x.....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "...r..g.",
                "...B....",
                "..BA....",
                "........",
            },
        } },
    },
}
