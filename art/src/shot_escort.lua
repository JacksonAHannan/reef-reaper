-- Escort Drone shot: a 1 px tracer, clearly lighter than the ship's shots.
return {
    frameW = 1, frameH = 5,
    pivot = { 0, 1 },
    hitbox = { x = 0, y = 0, w = 1, h = 4 },
    anims = {
        { name = "fly", frames = {
            { "7", "7", "e", "d", "c" },
        } },
    },
}
