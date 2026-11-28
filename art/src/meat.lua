-- Meat pickup: what kills drop, and what the creature eats to grow (it
-- replaces the scrap nut). A torn chunk of raw flesh with a bone end jutting
-- out: coral_mid flesh, a lit coral/coral_light rim, a coral_light fat streak
-- and coral_dark fibres, the bone in ivory and haze.
--
-- Tumble: it sinks turning 90 degrees clockwise per frame. The fat and fibre
-- marks turn with the chunk, but the rim light is recomputed each frame, so
-- it stays upper-left like every static sprite. The bone-up pose holds a
-- little longer. Same 7x7 frame, pivot and hitbox as scrap.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 0, y = 0, w = 7, h = 7 },
    anims = {
        { name = "tumble", loop = true, durations = { 150, 110, 130, 110 }, frames = {
            {
                ".....77",
                ".....67",
                ".tsss6.",
                "tssqss.",
                "ssqtrr.",
                ".ssqrr.",
                "..srr..",
            },
            {
                "..ts...",
                ".tsss..",
                "tsqrr..",
                "sqtqr..",
                "ssrrr..",
                ".srr667",
                ".....77",
            },
            {
                "..tss..",
                ".tsqss.",
                ".sstqss",
                ".ssqrrr",
                ".6srrr.",
                "76.....",
                "77.....",
            },
            {
                "77.....",
                "766tss.",
                "..tssss",
                "..sqtqr",
                "..ssqrr",
                "..ssrr.",
                "...sr..",
            },
        } },
    },
}
