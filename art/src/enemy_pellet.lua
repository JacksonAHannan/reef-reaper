-- Enemy shot (enemy_pellet): a glob of venom, not energy. A glossy coral
-- droplet with an ivory wet glint and a coral_dark belly. It blinks between
-- a hot frame (the glint) and a cool one (the membrane wobbles) so it stays
-- the most visible thing on a busy screen. Same frame, pivot, hitbox, timing.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    hitbox = { x = 1, y = 1, w = 3, h = 3 },
    anims = {
        { name = "fly", loop = true, durations = { 90, 70 }, frames = {
            {
                ".rsr.",
                "rt7sr",
                "rsssr",
                "rsqqr",
                ".rrr.",
            },
            {
                ".rrr.",
                "rstsr",
                "rsssr",
                "rqsqr",
                ".rrr.",
            },
        } },
    },
}
