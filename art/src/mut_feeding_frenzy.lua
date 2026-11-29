-- Mutation: feeding_frenzy (Feeding Frenzy). Hooked ivory mandibles grow at
-- the corners of the maw, curling inward across it, bloodied, gnashing
-- faster as the frenzy grows.
-- Attaches at maw, drawn over the body. stage1 = 1-2 stacks, stage2 = 3-4,
-- stage3 = 5.
--   stage1  a small hook at each corner of the maw
--   stage2  longer mandibles curling in, blood on their tips
--   stage3  big mandibles gnashing shut and open, blood flecking off
-- Low and wide: tall hooks read as horns or ears on the Glass Medusa.
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 13, frameH = 4,
    pivot = { 6, 1 },
    meta = { upgrade = "feeding_frenzy", sockets = { "maw" }, layer = "over" },
    anims = {
        { name = "stage1", particles = "blood flecks are single pixels", frames = {
            {
                ".............",
                "...7.....7...",
                "...67...76...",
                ".............",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 220 }, particles = "blood flecks are single pixels", frames = {
            {
                "..s.......s..",
                "..77.....77..",
                "..6.7...7.6..",
                "...6.....6...",
            },
            {
                "..s.......s..",
                "..77.....77..",
                "..6..7.7..6..",
                "...6.....6...",
            },
        } },
        { name = "stage3", loop = true, durations = { 110, 90 }, particles = "blood flecks are single pixels", frames = {
            {
                ".s.........s.",
                ".777.....777.",
                ".6..7...7..6.",
                "..66.....66..",
            },
            {
                "s...........s",
                ".777.....777.",
                ".6...7.7...6.",
                "..66.....66..",
            },
        } },
    },
}
