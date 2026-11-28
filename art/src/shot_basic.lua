-- Player basic shot: a glob of glowing acid spat from the creature's maw.
-- Round ivory-hot head (the highest-contrast thing on screen), mint skin,
-- a short drip and one trailing droplet. Same frame, pivot and hitbox as
-- before (contract unchanged).
return {
    frameW = 3, frameH = 7,
    pivot = { 1, 3 },
    hitbox = { x = 0, y = 0, w = 3, h = 6 },
    anims = {
        { name = "fly", particles = "trailing acid droplet", frames = {
            {
                ".e.",
                "e7e",
                "e7e",
                "ded",
                ".d.",
                "...",
                ".c.",
            },
        } },
    },
}
