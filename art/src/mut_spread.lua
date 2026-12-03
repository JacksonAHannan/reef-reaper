-- Mutation: spread (Spore Sacs). Fanned gill vents; more vents at tier II.
-- Attaches at gill_l (mirrored at gill_r), drawn under the body. stage1 = tier I
-- (a 3-way fan), stage2 = tier II (a 5-way fan), stage3 = tier III (a 5-way fan,
-- a fan kill bursts into a spore): a spore sac (acid, an amber_light glint) swells
-- in the vents, blazes, bursts in a puff of spores through them and regrows.
-- Stages 1-2 came from art/tool/drafting/mutgen; stage 3 is hand-drawn
-- (art/pxo/mut_spread.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level):
--   stage1-2  the vent mouths white-hot, a step down each vent
--   stage3    the vent mouths; the sac's core lit, then the whole sac
--             blazing, then only the flung spores, then the new bud's core
return {
    frameW = 7, frameH = 6,
    pivot = { 6, 5 },
    meta = { upgrade = "spread", sockets = { "gill_l" }, layer = "under" },
    anims = {
        { name = "stage1", particles = "fan tips are separate vents", frames = {
            {
                ".......",
                ".......",
                "..e....",
                "...e.e.",
                "....ed.",
                "..eddde",
            },
        } },
        { name = "stage2", particles = "fan tips are separate vents", frames = {
            {
                ".......",
                "e..e...",
                ".d..d..",
                "..d.dd.",
                "e..ddd.",
                ".ccdddd",
            },
        } },
        { name = "stage3", loop = true, particles = "the vent tips and the burst's spores are single specks", durations = { 240, 160, 140, 220 }, frames = {
            {
                "e..e...",
                ".d.d.d.",
                "..BCd..",
                "eBxCBd.",
                ".BCBAdd",
                "..AAddd",
            },
            {
                "e..e...",
                ".d.d.d.",
                "..CCd..",
                "eCxxCd.",
                ".BCCBdd",
                "..BAddd",
            },
            {
                "C..x.C.",
                ".e.e.d.",
                "x.ABd..",
                ".AABAd.",
                "CAAAAdd",
                "..AAddd",
            },
            {
                "e..e...",
                ".d.d.d.",
                "..ABd..",
                "eABCBd.",
                ".ABBAdd",
                "..AAddd",
            },
        } },
        { name = "stage1_glow", frames = {
            {
                ".......",
                ".......",
                "..c....",
                "...b.c.",
                ".....b.",
                "......c",
            },
        } },
        { name = "stage2_glow", particles = "the vent mouths are single lights", frames = {
            {
                ".......",
                "c..c...",
                ".b..b..",
                ".......",
                "c......",
                ".......",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the vent mouths and the burst's spores are single lights", durations = { 240, 160, 140, 220 }, frames = {
            {
                "b..b...",
                ".......",
                "...A...",
                "b.BBA..",
                "..A....",
                ".......",
            },
            {
                "b..b...",
                ".......",
                "..BB...",
                "bBBBB..",
                ".ABBA..",
                "..A....",
            },
            {
                "B..A.B.",
                ".......",
                "A..A...",
                ".......",
                "B......",
                ".......",
            },
            {
                "b..b...",
                ".......",
                ".......",
                "b.AB...",
                ".......",
                ".......",
            },
        } },
    },
}
