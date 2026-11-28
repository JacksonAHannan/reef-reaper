-- Level pips for mutation cards (5 stacks): a bone socket each.
--   empty   a hollow socket (haze and steel rim, VOID inside)
--   filled  a glowing mint organ bead in the socket (the creature's own)
--   next    the socket the next pick fills: a mint ring that pulses
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    anims = {
        { name = "empty", frames = {
            {
                "..666..",
                ".6p0p5.",
                "6p000p5",
                "6000005",
                "6p000p5",
                ".5p0p5.",
                "..555..",
            },
        } },
        { name = "filled", frames = {
            {
                "..666..",
                ".6ede5.",
                "6e7ddc5",
                "6dddcc5",
                "6ddccb5",
                ".5cbb5.",
                "..555..",
            },
        } },
        { name = "next", loop = true, durations = { 300, 200 }, frames = {
            {
                "..666..",
                ".6d0d5.",
                "6d000d5",
                "6000005",
                "6d000d5",
                ".5d0d5.",
                "..555..",
            },
            {
                "..666..",
                ".6e0e5.",
                "6e000e5",
                "600e005",
                "6e000e5",
                ".5e0e5.",
                "..555..",
            },
        } },
    },
}
