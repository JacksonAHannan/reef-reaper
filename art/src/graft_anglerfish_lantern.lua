-- Graft: the Anglerfish's lantern path (Twin Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern twinned with the esca,
-- as on the plate: a second stem from the snout leaning up and left beside
-- the esca's own to a violet glass bulb lit amber, rays round it. Placed at
-- the maw socket (the snout, the esca's root) rather than the crest: the
-- Anglerfish's crest sits behind the gape, mid-body. Drawn over the body.
-- Matches the plate and icon graft_anglerfish_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
--   stage2  Gulping Lantern (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left, away from the esca.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Lantern (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stem coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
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
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                "....ihg...",
                "...ixxwg..",
                "..ixxwwvg.",
                "..h7h7fvg.",
                ".....gxvg.",
                ".HI..gwvg.",
                "h7h7h7fvg.",
                ".gffwwvg..",
                "..gggg....",
                "......h...",
                ".......hh.",
            },
            {
                "....ihg...",
                "...ixxwg..",
                "..ixxwwvg.",
                "..h7h7fvg.",
                ".....gxvg.",
                ".h7h7h7vg.",
                ".gfIHfwg..",
                "..gFFfg...",
                "...ggg....",
                "......h...",
                ".......hh.",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                ".......x..",
                "......w...",
                "...ihv7...",
                "..ifvwxg..",
                "..hvw7vg..",
                "..hw7vfg..",
                "...7vgg...",
                "..x.hg....",
                "....gh....",
                ".....hg...",
                "......ghh.",
            },
            {
                "..........",
                "......x...",
                "...ihv7...",
                "..ifvxwg..",
                "..hvx7vg..",
                "..hx7vfg..",
                "...xvgg...",
                "....gh....",
                "....hg....",
                ".....gh...",
                "......hgg.",
            },
        } },
    },
}
