-- Graft: the Glass Medusa's tentacle path (Long Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from the
-- tentacle root (the tail socket, drawn under the body, so the Medusa's own
-- mint tentacles cross it): a violet strand, coral beads, swaying down past
-- the others to a magenta crackling tip. Matches the plate and icon
-- graft_glass_medusa_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the tip's sparks crackle
--   stage2  Oar Tentacle (variant a, the sweep all round): the end flattens
--           into a broad oar blade; 2 frames, it sweeps
--   stage3  Lure Tentacle (variant b, its tip glows behind you): the tip
--           swells into a coral lure lit amber; 2 frames, it pulses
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
        { name = "stage2", loop = true, durations = { 260, 140 }, frames = {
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
                "..hhg.",
                ".higgh",
                ".hgfgg",
                ".hgfg.",
                "..ggg.",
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
                "...hhg",
                "..higg",
                ".hgfgg",
                "hgffg.",
                ".ggg..",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 140 }, frames = {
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
                "..hsx.",
                "..sxxw",
                "..rwwv",
                "...rv.",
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
                "..hg.x",
                "...sg.",
                "..hxx.",
                "..sxxx",
                "..rxwv",
                "...rv.",
            },
        } },
    },
}
