-- Eating meat (scrap_sparkle; name kept for the code): a bite. Two ivory jaw
-- rows open over the morsel, snap shut, and a puff of blood mist thins away.
-- No sparkle. Timing as before (290 ms).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        { name = "sparkle", durations = { 40, 60, 80, 110 }, particles = "mist and droplets are single pixels", darkEdges = "blood mist thins into the water", frames = {
            {
                ".........",
                ".7.7.7...",
                ".rrrrr...",
                ".........",
                ".........",
                ".........",
                ".rrrrr...",
                ".7.7.7...",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".r7r7r...",
                ".7r7r7...",
                ".........",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                "...q.....",
                "..qrq.r..",
                ".qrrrq...",
                "..qrqq...",
                "...q.p...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                "..p.q....",
                "...p..p..",
                ".p.q.....",
                "...p.....",
                ".........",
                ".........",
                ".........",
            },
        } },
    },
}
