-- Graft: the Harpoon Eel's lantern path (Burst Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern on a violet stem bent
-- forward from the crest, up and right beside the harpoon (clear of its
-- barbs): violet glass lit amber, an amber_light core, rays (the burst).
-- Drawn over the body. Matches the plate and icon graft_harpoon_eel_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
--   stage2  Gulping Burst (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes right, forward of the harpoon.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Burst (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stem coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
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
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                "....ihhg..",
                "...ixxwwg.",
                "..ixxwwvg.",
                "..hxwf7h7.",
                "..hxvg....",
                "..hwvg.IH.",
                "..hwvf7h7h",
                "...gvwffg.",
                "....gggg..",
                "...h......",
                "..h.......",
                ".h........",
            },
            {
                "....ihhg..",
                "...ixxwwg.",
                "..ixxwwvg.",
                "..hxwf7h7.",
                "..hxvg....",
                "..hwv7h7h7",
                "...gwfHIfg",
                "....gfFFg.",
                "....gggg..",
                "...h......",
                "..h.......",
                ".h........",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                ".x........",
                "..w.......",
                "...7vhh...",
                "..ivxwfg..",
                "..hf7xvg..",
                "..hfv7wg..",
                "...ggv7...",
                "....hg.x..",
                "...gh.....",
                "...hg.....",
                "..gh......",
                ".hg.......",
            },
            {
                "..........",
                "..w.......",
                "...xvhh...",
                "..ivwwfg..",
                "..hfx7vg..",
                "..hfvxwg..",
                "...ggvx...",
                "....gh....",
                "...hg.....",
                "...gh.....",
                "..hg......",
                ".gh.......",
            },
        } },
    },
}
