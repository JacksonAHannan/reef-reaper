-- Player basic shot. Ivory core (highest contrast on screen), mint edges
-- cooling to the tail; elongated along its travel (up).
return {
    frameW = 3, frameH = 7,
    pivot = { 1, 3 },
    hitbox = { x = 0, y = 0, w = 3, h = 6 },
    anims = {
        { name = "fly", frames = {
            {
                ".7.",
                "e7e",
                "e7e",
                "d7d",
                "ded",
                ".d.",
                ".c.",
            },
        } },
    },
}
