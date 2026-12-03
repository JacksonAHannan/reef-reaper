-- Graft: the Deepshell's lantern path (Pearl Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern arching forward from
-- the head, as on the plate: a violet stem up from the crest past the
-- antennae to a violet glass bulb lit amber, its glints pearl (ivory),
-- rays round it. Drawn over the body. Matches the plate and icon
-- graft_deepshell_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
--   stage2  Gulping Lantern (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left; pearl glints and teeth.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Lantern (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stem coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
-- Hand-drawn in Pixelorama: art/pxo/graft_deepshell_lantern.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 9, frameH = 11,
    pivot = { 5, 10 },
    meta = { graft = "deepshell:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....w....",
                ".........",
                "...7hh...",
                "..7xxwg..",
                "w.hxwwg.w",
                "..hwwvg..",
                "...ggg...",
                "....h....",
                "....h....",
                ".....h...",
                ".....h...",
            },
            {
                ".........",
                ".w.....w.",
                "...7hh...",
                "..7xxxg..",
                "..hxxwg..",
                "..hwwvg..",
                "...ggg...",
                ".w..h..w.",
                "....h....",
                ".....h...",
                ".....h...",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                "....7hg..",
                "...7xxwg.",
                "..7xxwwvg",
                "..h7h7fvg",
                ".....gxvg",
                ".HI..gwvg",
                "h7h7h7fvg",
                ".gffwwvg.",
                "..gggg...",
                "....h....",
                ".....h...",
            },
            {
                "....7hg..",
                "...7xxwg.",
                "..7xxwwvg",
                "..h7h7fvg",
                ".....gxvg",
                ".h7h7h7vg",
                ".gfIHfwg.",
                "..gFFfg..",
                "...ggg...",
                "....h....",
                ".....h...",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                "......x..",
                ".....w...",
                "...77v7..",
                "..7fvwxg.",
                "..hvw7vg.",
                "..hw7vfg.",
                "...7vgg..",
                "..x.hg...",
                "....gh...",
                "....hg...",
                ".....gh..",
            },
            {
                ".........",
                ".....x...",
                "...77v7..",
                "..7fvxwg.",
                "..hvx7vg.",
                "..hx7vfg.",
                "...xvgg..",
                "....gh...",
                "....hg...",
                "....gh...",
                ".....hg..",
            },
        } },
    },
}
