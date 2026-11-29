-- Mutation: lantern_bulb (Lantern Bulb). Violet glass bulbs, lit amber, hang
-- off the tail on flesh stalks: the nest the circling lures come from.
-- Attaches at tail, drawn under the body. stage1 = 1-2 stacks, stage2 = 3-4,
-- stage3 = 5.
--   stage1  one bulb on a short stalk
--   stage2  a second, smaller bulb on its own stalk, off to one side
--           (a mirrored pair reads as legs)
--   stage3  three bulbs of different sizes, their light flickering unevenly
-- Hand-drawn (2026-11-28); art/src is the master copy.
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
        { name = "stage3", loop = true, durations = { 260, 140, 220 }, frames = {
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..gggrxg",
                "...r..g.",
                "..hih...",
                "..wxg...",
                "...g....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hxxwgr.",
                ".hwwvghi",
                "..gggrwg",
                "...r..g.",
                "..hih...",
                "..wwg...",
                "...g....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwxvghi",
                "..gggrwg",
                "...r..g.",
                "..hih...",
                "..xxg...",
                "...g....",
            },
        } },
    },
}
