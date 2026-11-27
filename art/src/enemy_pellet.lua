-- Enemy pellet: a coral orb with an ivory-hot core. Dangerous bullets should
-- draw attention, and blinking is the cheap way (Saint11 Bullets): it
-- alternates a cool rim frame and a hot frame. Round, so no rotation.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    hitbox = { x = 1, y = 1, w = 3, h = 3 },
    anims = {
        { name = "fly", loop = true, durations = { 90, 70 }, frames = {
            {
                ".rsr.",
                "rstsr",
                "st7ts",
                "rstsr",
                ".rsr.",
            },
            {
                ".sts.",
                "st7ts",
                "t777t",
                "st7ts",
                ".sts.",
            },
        } },
    },
}
