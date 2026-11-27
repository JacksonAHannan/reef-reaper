-- Pierce shot: a needle lance. Narrow head with a single barb row and a long
-- tail, so it reads as "goes through" rather than "hits hard".
return {
    frameW = 3, frameH = 11,
    pivot = { 1, 4 },
    hitbox = { x = 0, y = 0, w = 3, h = 8 },
    anims = {
        { name = "fly", frames = {
            {
                ".7.",
                ".7.",
                "e7e",
                "d7d",
                ".7.",
                ".e.",
                ".e.",
                ".d.",
                ".d.",
                ".c.",
                ".b.",
            },
        } },
    },
}
