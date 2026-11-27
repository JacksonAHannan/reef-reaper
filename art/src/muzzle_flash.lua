-- Muzzle flash (7x7): at the ship's nose for each shot. Tells the player
-- where the bullet starts (Saint11 Bullets). Points up; ivory burst, then a
-- cooling mint cross, then a puff. Very fast in, slower out.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 4 },
    anims = {
        { name = "flash", durations = { 30, 40, 60 }, particles = true, frames = {
            {
                "...7...",
                "...7...",
                "..e7e..",
                "e77777e",
                "..e7e..",
                "...e...",
                ".......",
            },
            {
                ".......",
                "...e...",
                "...7...",
                ".de7ed.",
                "..ded..",
                ".......",
                ".......",
            },
            {
                ".......",
                ".......",
                "...d...",
                "..d.d..",
                "...c...",
                ".......",
                ".......",
            },
        } },
    },
}
