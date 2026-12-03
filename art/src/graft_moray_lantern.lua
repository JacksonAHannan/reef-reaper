-- Graft: the Moray's lantern path (Lantern Jaw, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's lantern on a stem swept back from the neck,
-- as on the plate: the stem runs from the crest under the body (drawn
-- under) and out of the left flank, curving back to a violet glass bulb lit
-- amber hanging beside the neck, rays round it. Matches the plate and icon
-- graft_moray_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
-- Hand-drawn in Pixelorama: art/pxo/graft_moray_lantern.pxo is the master;
-- this file is its --from-pxo import, rows unchanged.
return {
    frameW = 12, frameH = 12,
    pivot = { 11, 0 },
    meta = { graft = "moray:lantern", sockets = { "crest" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                ".......ggggg",
                "......g.....",
                ".....h......",
                "....h.......",
                "w..h........",
                "..ihh.......",
                ".ixxwg......",
                ".hxwwg......",
                ".hwwvg......",
                "..ggg.......",
                "............",
                "...w........",
            },
            {
                ".......ggggg",
                "......g.....",
                ".....h......",
                "....h.......",
                "...h..w.....",
                "..ihh.......",
                ".ixxxg......",
                ".hxxwg......",
                ".hwwvg......",
                "..ggg.......",
                "w...........",
                "............",
            },
        } },
    },
}
