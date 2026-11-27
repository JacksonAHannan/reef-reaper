-- Spread pellet: short and nearly round, so it still reads when the side
-- pellets fly at an angle without rotating the sprite.
return {
    frameW = 3, frameH = 4,
    pivot = { 1, 1 },
    hitbox = { x = 0, y = 0, w = 3, h = 3 },
    anims = {
        { name = "fly", frames = {
            {
                ".e.",
                "e7e",
                "d7d",
                ".c.",
            },
        } },
    },
}
