-- Graft: the Harpoon Eel's bell path (Murk Bell, grafts.lua; art/QUEUE.md
-- job 13). A murk bell of smoky violet glass over the back, behind the
-- hitbox, riding the tail socket and flaring past the eel's flanks: a
-- violet rim lit up and left, a violet_light glint, violet_deep glass
-- clouded with murk, a lit margin (violet_light corners) and threads swaying
-- behind. Drawn over the body. Matches the plate and icon
-- graft_harpoon_eel_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing
-- Hand-drawn in Pixelorama: art/pxo/graft_harpoon_eel_bell.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 11, frameH = 9,
    pivot = { 5, 5 },
    meta = { graft = "harpoon_eel:bell", sockets = { "tail" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, durations = { 360, 240 }, frames = {
            {
                "...hhhhg...",
                "..hiifffg..",
                ".hiffffffg.",
                ".hfgfffggg.",
                "hgffgfffffg",
                "hfffffgfffg",
                "iihghghghgi",
                ".g..g..g..g",
                "..g..g..g..",
            },
            {
                "...hhhhg...",
                "..hiifffg..",
                ".hiffffffg.",
                ".hfgfffggg.",
                "hgffgfffffg",
                "hfffffgfffg",
                ".ihghghghi.",
                ".g..g..g..g",
                "g..g..g..g.",
            },
        } },
    },
}
