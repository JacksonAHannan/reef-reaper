-- Mutation: venom_glands (Venom Glands). Acid-green venom glands bulge from the
-- flank and feed the body through a bone duct; venom beads and drips.
-- Attaches at gill_l (mirrored at gill_r), drawn over the body. stage1 = 1-2
-- stacks, stage2 = 3-4, stage3 = 5.
--   stage1  one round gland on its duct, a bead at its foot
--   stage2  two glands, the lower one dripping
--   stage3  a cluster of three swollen glands, venom running off in turn
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 8, frameH = 9,
    pivot = { 7, 3 },
    meta = { upgrade = "venom_glands", sockets = { "gill_l" }, layer = "over" },
    anims = {
        { name = "stage1", particles = "venom drips are single pixels", frames = {
            {
                "........",
                "........",
                "....CC..",
                "...CBB7.",
                "...BBA67",
                "....AA..",
                ".....C..",
                "........",
                "........",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 200 }, particles = "venom drips are single pixels", frames = {
            {
                "........",
                "..CC....",
                ".CBB7...",
                ".BBA.CC.",
                "..AA6BB7",
                "...CBBA6",
                "....AA..",
                ".....C..",
                "........",
            },
            {
                "........",
                "..CC....",
                ".CBB7...",
                ".BBA.CC.",
                "..AA6BB7",
                "...CBBA6",
                "....AA..",
                "........",
                ".....C..",
            },
        } },
        { name = "stage3", loop = true, durations = { 220, 180, 200 }, particles = "venom drips are single pixels", frames = {
            {
                ".CC.....",
                "CBB7.CC.",
                "BBAA.BB7",
                ".AA.CBA6",
                "..CCBAA7",
                ".CBB7A..",
                ".BBAA...",
                "..AA....",
                "..C.....",
            },
            {
                ".CC.....",
                "CBB7.CC.",
                "BBAA.BB7",
                ".AA.CBA6",
                "..CCBAA7",
                ".CBB7A..",
                ".BBAA...",
                "..AA..C.",
                "........",
            },
            {
                ".CC.....",
                "CBB7.CC.",
                "BBAA.BB7",
                ".AAC.BA6",
                "..CCBAA7",
                ".CBB7A..",
                ".BBAA...",
                "..AA....",
                "........",
            },
        } },
    },
}
