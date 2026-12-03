-- Mutation: venom_glands (Venom Glands). Acid-green venom glands bulge from the
-- flank and feed the body through a bone duct; venom beads and drips.
-- Attaches at gill_l (mirrored at gill_r), drawn over the body. stage1 = tier I,
-- stage2 = tier II, stage3 = tier III.
--   stage1  one round gland on its duct, a bead at its foot
--   stage2  two glands, the lower one dripping (the poison lasts longer)
--   stage3  tier III (a fish at 8 stacks spills 2 onto fish near it): the two
--           glands swollen full, the upper one brimming at its pore, then
--           spilling: the bead bursts into two drops flying apart, and it
--           refills
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_venom_glands.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level): the venom, never the bone duct.
--   stage1-2  each gland's core hot, its acid a step up round it, the drip
--             lit as it falls (the lower core dimming once it drops)
--   stage3    the upper gland blazing at its pore as it brims, the pore
--             as it spills, the two drops as they fly, the gland dim as it
--             refills; the lower gland steady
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
        { name = "stage3", loop = true, particles = "venom drips and the spill's two drops are single pixels", durations = { 240, 180, 160, 220 }, frames = {
            {
                "..7C....",
                ".CBBC...",
                "CBBBB7..",
                "BBBAA.CC",
                ".BAA.CB7",
                "..AA6BBA",
                "...CBBA6",
                "....AA..",
                "........",
            },
            {
                "..CC....",
                ".CB7C...",
                "CBBBB7..",
                "BBBAA.CC",
                ".BAA.CB7",
                "..AA6BBA",
                "...CBBA6",
                "....AA..",
                ".....C..",
            },
            {
                "C...C...",
                ".CB.....",
                "CBBAB7..",
                "BBBAA.CC",
                ".BAA.CB7",
                "..AA6BBA",
                "...CBBA6",
                "....AA..",
                "........",
            },
            {
                "........",
                ".CBC....",
                "CBBBB7..",
                "BBAAA.CC",
                ".BAA.CB7",
                "..AA6BBA",
                "...CBBA6",
                "....AA..",
                "........",
            },
        } },
        { name = "stage1_glow", particles = "the drip is a single light", frames = {
            {
                "........",
                "........",
                "....AA..",
                "...ABA..",
                "...AA...",
                "........",
                ".....A..",
                "........",
                "........",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the drip is a single light", durations = { 260, 200 }, frames = {
            {
                "........",
                "..AA....",
                ".ABA....",
                ".AA..AA.",
                ".....BA.",
                "...ABA..",
                "........",
                ".....A..",
                "........",
            },
            {
                "........",
                "..AA....",
                ".ABA....",
                ".AA..AA.",
                ".....AA.",
                "...AAA..",
                "........",
                "........",
                ".....A..",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the drip and the spill's drops are single lights", durations = { 240, 180, 160, 220 }, frames = {
            {
                "...B....",
                ".ABBA...",
                ".ABAA...",
                ".AA...A.",
                "......A.",
                ".....BA.",
                "....AA..",
                "........",
                "........",
            },
            {
                "..BB....",
                ".AB.A...",
                ".AAA....",
                "......A.",
                "......A.",
                ".....BA.",
                "....AA..",
                "........",
                ".....A..",
            },
            {
                "B...B...",
                ".A......",
                ".AA.....",
                "......A.",
                "......A.",
                ".....BA.",
                "....AA..",
                "........",
                "........",
            },
            {
                "........",
                "..A.....",
                ".AAA....",
                "......A.",
                "......A.",
                ".....BA.",
                "....AA..",
                "........",
                "........",
            },
        } },
    },
}
