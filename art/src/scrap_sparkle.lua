-- Scrap-collect sparkle (9x9): an amber twinkle where a scrap piece is
-- picked up. Pops big on the second frame, then turns into a sparse X and
-- two fading motes (ease-out).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        { name = "sparkle", durations = { 40, 60, 80, 110 }, particles = true, frames = {
            {
                ".........",
                ".........",
                "....x....",
                "....x....",
                "..xx7xx..",
                "....x....",
                "....x....",
                ".........",
                ".........",
            },
            {
                "....w....",
                "....w....",
                "....x....",
                "...xxx...",
                "wwxx7xxww",
                "...xxx...",
                "....x....",
                "....w....",
                "....w....",
            },
            {
                ".........",
                ".w.....w.",
                "..w...w..",
                ".........",
                "....x....",
                ".........",
                "..w...w..",
                ".w.....w.",
                ".........",
            },
            {
                ".........",
                "......v..",
                ".w.......",
                ".........",
                ".........",
                ".........",
                ".......v.",
                ".........",
                ".........",
            },
        } },
    },
}
