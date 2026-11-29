-- Mutation: plated_hide (Plated Hide). Bony scales armour the shoulder and
-- run down the flank over the body's edge, an acid sheen on their faces.
-- Attaches at spine_l (mirrored at spine_r), drawn over the body. stage1 = 1-2
-- stacks, stage2 = 3-4, stage3 = 5.
--   stage1  two overlapping scales on the shoulder
--   stage2  a column of three scales down the flank
--   stage3  the scales grow spiked, the sheen running down them
-- Narrow and hugging the body: scales sticking out sideways read as wings.
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 5, frameH = 10,
    pivot = { 4, 1 },
    meta = { upgrade = "plated_hide", sockets = { "spine_l" }, layer = "over" },
    anims = {
        { name = "stage1", frames = {
            {
                ".....",
                "..766",
                ".7e65",
                ".7665",
                "..766",
                ".7655",
                "..55.",
                ".....",
                ".....",
                ".....",
            },
        } },
        { name = "stage2", frames = {
            {
                ".....",
                "..766",
                ".7e65",
                ".7665",
                "..766",
                ".7655",
                ".7665",
                "..766",
                ".7e65",
                "..55.",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 300 }, frames = {
            {
                "...7.",
                "..766",
                "77e65",
                ".7665",
                "..766",
                "77655",
                ".7665",
                "..766",
                "77e65",
                "..55.",
            },
            {
                "...7.",
                "..766",
                "77665",
                ".7e65",
                "..766",
                "77655",
                ".7e65",
                "..766",
                "77665",
                "..55.",
            },
        } },
    },
}
