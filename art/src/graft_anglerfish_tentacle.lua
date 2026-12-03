-- Graft: the Anglerfish's tentacle path (Spore Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from under the
-- tail (its root under the tail, at the tail socket; drawn under the body),
-- as on the plate: a violet strand with coral beads, acid spore pods
-- budding along it (the seeding), a magenta crackling tip. Matches the
-- plate and icon graft_anglerfish_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the pods swell in turn and
--           the tip crackles
--   stage2  Oar Tentacle (variant a, the sweep all round): the tip flattens
--           into a broad oar blade, a pod at its edge; 2 frames, it sweeps
--   stage3  Lure Tentacle (variant b, fish drift toward you): the tip swells
--           into a coral lure lit amber, an esca of its own; 2 frames, it
--           pulses
-- Hand-drawn in Pixelorama: art/pxo/graft_anglerfish_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 8, frameH = 15,
    pivot = { 3, 0 },
    meta = { graft = "anglerfish:tentacle", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 240, 180 }, frames = {
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Bhg..",
                "....sg..",
                "...hg...",
                "..hgC...",
                "..hgB...",
                "...sg...",
                "....hg..",
                "....hg.C",
                ".....Hg.",
                "....I..I",
                "........",
            },
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Chg..",
                "....sg..",
                "...hg...",
                "..hgB...",
                "..hgC...",
                "...sg...",
                "....hg..",
                "....hg..",
                ".....HgC",
                "......I.",
                "........",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 180 }, frames = {
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Bhg..",
                "....sg..",
                "...hg...",
                "..hgC...",
                "..hgB...",
                "...sg...",
                "...hhgC.",
                "..higgh.",
                "..hgfgg.",
                "...ggg..",
                "........",
            },
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Chg..",
                "....sg..",
                "...hg...",
                "..hgB...",
                "..hgC...",
                "...sg...",
                "....hhg.",
                "...higgh",
                "..hgfggC",
                "..ggg...",
                "........",
            },
        } },
        { name = "stage3", loop = true, particles = "the lure's spark", durations = { 300, 180 }, frames = {
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Bhg..",
                "....sg..",
                "...hg...",
                "..hgC...",
                "..hgB...",
                "...sg...",
                "....hg..",
                "....sx..",
                "...sxxw.",
                "...rwwv.",
                "....rv..",
            },
            {
                "...gg...",
                "...gg...",
                "...hg...",
                "....hg..",
                "...Chg..",
                "....sg..",
                "...hg...",
                "..hgB...",
                "..hgC...",
                "...sg...",
                "....hg.x",
                "....xx..",
                "...sxxx.",
                "...rxwv.",
                "....rv..",
            },
        } },
    },
}
