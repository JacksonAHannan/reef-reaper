-- Graft: the Spitfin's lantern path (Lantern Glands, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's lantern grown from the crest: a violet stalk
-- leans up and left off the brow (clear of the maw's acid light and the
-- eyes) to a violet glass bulb lit amber, an amber_light core, rays round it.
-- Drawn over the body. Matches the plate and icon graft_spitfin_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle (the sides
--           and top, then the diagonals) and the core flares
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_lantern.pxo is the master;
-- this file is its --from-pxo import, rows unchanged.
return {
    frameW = 10, frameH = 12,
    pivot = { 9, 11 },
    meta = { graft = "spitfin:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....w.....",
                "..........",
                "...ihh....",
                "..ixxwg...",
                "w.hxwwg.w.",
                "..hwwvg...",
                "...ggg....",
                "....h.....",
                "....h.....",
                ".....h....",
                "......h...",
                ".......h..",
            },
            {
                "..........",
                ".w.....w..",
                "...ihh....",
                "..ixxxg...",
                "..hxxwg...",
                "..hwwvg...",
                "...ggg....",
                ".w..h..w..",
                "....h.....",
                ".....h....",
                "......h...",
                ".......h..",
            },
        } },
    },
}
