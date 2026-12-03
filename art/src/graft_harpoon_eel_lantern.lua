-- Graft: the Harpoon Eel's lantern path (Burst Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern on a violet stem bent
-- forward from the crest, up and right beside the harpoon (clear of its
-- barbs): violet glass lit amber, an amber_light core, rays (the burst).
-- Drawn over the body. Matches the plate and icon graft_harpoon_eel_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
-- Hand-drawn in Pixelorama: art/pxo/graft_harpoon_eel_lantern.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 10, frameH = 12,
    pivot = { 0, 11 },
    meta = { graft = "harpoon_eel:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                ".....w....",
                "..........",
                "...ihhh...",
                "..ixxxwg..",
                "..hxxwwg.w",
                "..hwwwvg..",
                "...gvgg...",
                ".....h....",
                "....h.....",
                "...h......",
                "..h.......",
                ".h........",
            },
            {
                "..w.....w.",
                "..........",
                "...ihhh...",
                "..ixxxxg..",
                "..hxxxwg..",
                "..hwwwvg..",
                "...gvgg...",
                ".....h..w.",
                "....h.....",
                "...h......",
                "..h.......",
                ".h........",
            },
        } },
    },
}
