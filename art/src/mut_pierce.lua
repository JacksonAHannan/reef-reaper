-- Mutation: pierce (Barbed Spines). A barbed lance grows from the acid gland.
-- Attaches at maw, drawn over the body. stage1 = tier I (globs pass 1 more fish,
-- one barb pair), stage2 = tier II (2 more, two pairs), stage3 = tier III (every
-- fish, corroding each): a hooked acid head on the lance, the acid running back
-- over the barbs in turn. Stages 1-2 came from art/tool/drafting/mutgen; stage 3
-- is hand-drawn (art/pxo/mut_pierce.pxo).
return {
    frameW = 5, frameH = 10,
    pivot = { 2, 9 },
    meta = { upgrade = "pierce", sockets = { "maw" }, layer = "over" },
    anims = {
        { name = "stage1", frames = {
            {
                ".....",
                ".....",
                ".....",
                ".....",
                "..7..",
                "..e..",
                ".ded.",
                "..d..",
                "..c..",
                "..c..",
            },
        } },
        { name = "stage2", frames = {
            {
                ".....",
                ".....",
                "..7..",
                "..e..",
                ".ded.",
                "..d..",
                ".ded.",
                "..d..",
                "..c..",
                "..c..",
            },
        } },
        { name = "stage3", loop = true, durations = { 150, 130, 130 }, frames = {
            {
                "..7..",
                ".CeC.",
                "C.d.C",
                "..d..",
                ".ded.",
                "..d..",
                ".ded.",
                "..d..",
                "..c..",
                "..c..",
            },
            {
                "..7..",
                ".BeB.",
                "B.d.B",
                "..C..",
                ".CdC.",
                "..d..",
                ".ded.",
                "..d..",
                "..c..",
                "..c..",
            },
            {
                "..e..",
                ".BeB.",
                "B.d.B",
                "..d..",
                ".ded.",
                "..C..",
                ".CdC.",
                "..d..",
                "..c..",
                "..c..",
            },
        } },
    },
}
