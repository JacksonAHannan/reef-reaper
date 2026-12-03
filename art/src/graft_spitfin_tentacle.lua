-- Graft: the Spitfin's tentacle path (Tentacle Tongue, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's tentacle grown as the Spitfin's tongue: it
-- curls up out of the maw between the needle teeth (grafts.lua: "flicks a
-- tentacle from your maw"), so it sits at the maw, not the tail, and is drawn
-- under the body, its root hidden in the throat. The Queen's language: a
-- violet strand (violet lit up and left, violet_dark below), coral beads and
-- a magenta tip that crackles. Matches the plate and icon
-- graft_spitfin_tentacle.
--   stage1  the tongue as grafted; 2 frames, the tip's sparks crackle
--   stage2  Oar Tongue (variant a, the wide sweep): the tip flattens into a
--           broad violet oar blade, lit up and left; 2 frames, it sweeps
--   stage3  Lure Tongue (variant b, it reels fish in): the tip swells into a
--           coral lure lit amber; 2 frames, the light pulses
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level):
--   stage1  a light hopping along the strand's coral beads, the magenta tip
--           and its crackle
--   stage2  the oar blade's veins and lit edge (violet_dark) as it swings
--   stage3  the lure's amber core, dim, then pulsing white-hot with its
--           spark
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_tentacle.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 8, frameH = 11,
    pivot = { 6, 10 },
    meta = { graft = "spitfin:tentacle", sockets = { "maw" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 180, 140 }, frames = {
            {
                ".....I..",
                "...hH.I.",
                "..hg....",
                ".sg.....",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
            {
                "....I...",
                "...hHI..",
                "..hg....",
                ".sg.....",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 200 }, frames = {
            {
                ".ihh....",
                "ihggg...",
                "hgffg...",
                "hgfg....",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
            {
                "..ihh...",
                ".ihggg..",
                ".hgffg..",
                "hgfgg...",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
        } },
        { name = "stage3", loop = true, particles = "the lure's spark", durations = { 300, 180 }, frames = {
            {
                "..sxs...",
                ".sxxxw..",
                ".rwxwv..",
                "..rvv...",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
            {
                "..xxs..x",
                ".sxxxw..",
                ".rxxwv..",
                "..rvv...",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the beads, the tip and its crackle are single lights", durations = { 180, 140 }, frames = {
            {
                ".....H..",
                "....G.H.",
                "........",
                "........",
                "........",
                "........",
                "..r.....",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "....H...",
                "....GH..",
                "........",
                ".r......",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the beads are single lights", durations = { 260, 200 }, frames = {
            {
                "..gg....",
                ".g......",
                "..gg....",
                "........",
                "........",
                "........",
                "..r.....",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "...gg...",
                "..g.....",
                "...gg...",
                "..g.....",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the beads and the lure's spark are single lights", durations = { 300, 180 }, frames = {
            {
                "...v....",
                "..vvu...",
                "..uvu...",
                "........",
                "........",
                "........",
                "..r.....",
                "........",
                "........",
                "........",
                "........",
            },
            {
                "..ww...v",
                "..wwwv..",
                "..wwvu..",
                "...uu...",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
        } },
    },
}
