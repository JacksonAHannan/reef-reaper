-- Graft: the Harpoon Eel's bell path (Murk Bell, grafts.lua; art/QUEUE.md
-- job 13). A murk bell of smoky violet glass over the back, behind the
-- hitbox, riding the tail socket and flaring past the eel's flanks: a
-- violet rim lit up and left, a violet_light glint, violet_deep glass
-- clouded with murk, a lit margin (violet_light corners) and threads swaying
-- behind. Drawn over the body. Matches the plate and icon
-- graft_harpoon_eel_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing
--   stage2  Plated Murk Bell (variant a, the Rift Gulper's skull plate: it
--           takes 2 hits): two bone scutes armour the crown (slate, lit haze
--           and steel edges); 2 frames, the glint slides across them and the
--           bell pulses
--   stage3  Snapping Murk Bell (variant b, the gulper's jaw: it snaps as it
--           breaks): the margin turns to a jaw, steel corners and ivory fangs
--           for threads; 2 frames, it gapes, then snaps shut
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
        { name = "stage2", loop = true, durations = { 360, 240 }, frames = {
            {
                "...66655...",
                "..6444445..",
                ".566665555.",
                ".544444445.",
                "hgffgfffffg",
                "hfffffgfffg",
                "iihghghghgi",
                ".g..g..g..g",
                "..g..g..g..",
            },
            {
                "...55665...",
                "..5444446..",
                ".555566655.",
                ".544444445.",
                "hgffgfffffg",
                "hfffffgfffg",
                ".ihghghghi.",
                ".g..g..g..g",
                "g..g..g..g.",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                "...hhhhg...",
                "..hiifffg..",
                ".hiffffffg.",
                ".hfgfffggg.",
                "hgffgfffffg",
                "5fffffgfff5",
                "57hghghgh75",
                "7.7.7.7.7.7",
                "6.........6",
            },
            {
                "...hhhhg...",
                "..hiifffg..",
                ".hiffffffg.",
                ".hfgfffggg.",
                "hgffgfffffg",
                ".5fffgfff5.",
                "..57hgh75..",
                "..7676767..",
                "...........",
            },
        } },
    },
}
