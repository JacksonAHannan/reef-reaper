-- Graft: the Anglerfish's bell path (Lantern Bell, grafts.lua; art/QUEUE.md
-- job 13). A bell of glass rimmed in light over the back and tail, behind
-- the hitbox (riding the tail socket, drawn over the body), as on the
-- plate: violet_deep glass, an ivory and violet_light rim, a lantern's
-- amber light in the crown, lappets tipped with amber lights and threads of
-- light hanging. Matches the plate and icon graft_anglerfish_bell.
--   stage1  the bell as grafted; 2 frames, the crown's light swells and the
--           margin draws in, its lights trading places
-- Hand-drawn in Pixelorama: art/pxo/graft_anglerfish_bell.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 11, frameH = 9,
    pivot = { 5, 4 },
    meta = { graft = "anglerfish:bell", sockets = { "tail" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, durations = { 360, 240 }, frames = {
            {
                "...7777i...",
                "..7fwxwfi..",
                ".7ffvwvffi.",
                ".7fffffffi.",
                "7fffffffffi",
                "7fffffffffi",
                "i7w7i7w7i7i",
                ".w..i..w..i",
                ".i..w..i..w",
            },
            {
                "...7777i...",
                "..7fxxxfi..",
                ".7ffwxwffi.",
                ".7fffvfffi.",
                "7fffffffffi",
                "7fffffffffi",
                ".i7w7i7w7i.",
                ".i..w..i..w",
                ".w..i..w..i",
            },
        } },
    },
}
