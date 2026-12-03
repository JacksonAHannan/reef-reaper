-- Graft: the Glass Medusa's tentacle path (Long Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from the
-- tentacle root (the tail socket, drawn under the body, so the Medusa's own
-- mint tentacles cross it): a violet strand, coral beads, swaying down past
-- the others to a magenta crackling tip. Matches the plate and icon
-- graft_glass_medusa_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the tip's sparks crackle
-- Hand-drawn in Pixelorama: art/pxo/graft_glass_medusa_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 6, frameH = 15,
    pivot = { 1, 0 },
    meta = { graft = "glass_medusa:tentacle", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 180, 140 }, frames = {
            {
                ".hg...",
                ".hg...",
                "..hg..",
                "..sg..",
                "..hg..",
                ".hg...",
                ".hg...",
                ".sg...",
                "..hg..",
                "..hg..",
                "...sg.",
                "...hg.",
                "..hg..",
                "..gH..",
                ".I..I.",
            },
            {
                ".hg...",
                ".hg...",
                "..hg..",
                "..sg..",
                "..hg..",
                ".hg...",
                ".hg...",
                ".sg...",
                "..hg..",
                "..hg..",
                "...sg.",
                "...hg.",
                "..hg..",
                "..gH..",
                "...I..",
            },
        } },
    },
}
