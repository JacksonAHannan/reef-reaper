-- Heavy Rounds shot: a fat slug, wider and brighter than the basic shot, so
-- the extra damage reads at a glance.
return {
    frameW = 5, frameH = 9,
    pivot = { 2, 4 },
    hitbox = { x = 0, y = 0, w = 5, h = 7 },
    anims = {
        { name = "fly", frames = {
            {
                "..7..",
                ".e7e.",
                "e777e",
                "e777e",
                "de7ed",
                ".ded.",
                ".dcd.",
                "..c..",
                "..b..",
            },
        } },
    },
}
