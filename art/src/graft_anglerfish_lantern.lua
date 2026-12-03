-- Graft: the Anglerfish's lantern path (Twin Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern twinned with the esca,
-- as on the plate: a second stem from the snout leaning up and left beside
-- the esca's own to a violet glass bulb lit amber, rays round it. Placed at
-- the maw socket (the snout, the esca's root) rather than the crest: the
-- Anglerfish's crest sits behind the gape, mid-body. Drawn over the body.
-- Matches the plate and icon graft_anglerfish_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
-- Hand-drawn in Pixelorama: art/pxo/graft_anglerfish_lantern.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 10, frameH = 11,
    pivot = { 9, 10 },
    meta = { graft = "anglerfish:lantern", sockets = { "maw" }, layer = "over" },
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
                ".....h....",
                "......h...",
                ".......hh.",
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
                ".....h....",
                "......h...",
                ".......hh.",
            },
        } },
    },
}
