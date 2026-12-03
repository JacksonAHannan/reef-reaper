-- Graft: the Spitfin's lantern path (Lantern Glands, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's lantern grown from the crest: a violet stalk
-- leans up and left off the brow (clear of the maw's acid light and the
-- eyes) to a violet glass bulb lit amber, an amber_light core, rays round it.
-- Drawn over the body. Matches the plate and icon graft_spitfin_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle (the sides
--           and top, then the diagonals) and the core flares
--   stage2  Gulping Glands (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left, away from the head.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Glands (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stalk coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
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
                ".....h....",
                "......h...",
                ".......h..",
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
                ".....h....",
                "......h...",
                ".......h..",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                ".......x..",
                "......w...",
                "...igv7...",
                "..ifvwxg..",
                "..hvw7vg..",
                "..hw7vfg..",
                "...7vgg...",
                "..x.hg....",
                "....gh....",
                "....hg....",
                ".....gh...",
                "......hg..",
            },
            {
                "..........",
                "......x...",
                "...igv7...",
                "..ifvxwg..",
                "..hvx7vg..",
                "..hx7vfg..",
                "...xvgg...",
                "....gh....",
                "....hg....",
                "....gh....",
                ".....hg...",
                "......gh..",
            },
        } },
    },
}
