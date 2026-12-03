-- Graft: the Anglerfish's tentacle path (Spore Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from under the
-- tail (its root under the tail, at the tail socket; drawn under the body),
-- as on the plate: a violet strand with coral beads, acid spore pods
-- budding along it (the seeding), a magenta crackling tip. Matches the
-- plate and icon graft_anglerfish_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the pods swell in turn and
--           the tip crackles
-- Hand-drawn in Pixelorama: art/pxo/graft_anglerfish_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 8, frameH = 14,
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
            },
        } },
    },
}
