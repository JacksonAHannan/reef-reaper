-- Graft: the Deepshell's lantern path (Pearl Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern arching forward from
-- the head, as on the plate: a violet stem up from the crest past the
-- antennae to a violet glass bulb lit amber, its glints pearl (ivory),
-- rays round it. Drawn over the body. Matches the plate and icon
-- graft_deepshell_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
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
    },
}
