-- Graft: the Anglerfish's bell path (Lantern Bell, grafts.lua; art/QUEUE.md
-- (On the head since 2026-12-03, the owner: "The bell should be at the top for all
-- creatures": the maw socket, drawn under the body. The placement words below
-- are the first draw's; art/STYLE.md "Graft overlays" has where it sits now.)
-- job 13). A bell of glass rimmed in light over the back and tail, behind
-- the hitbox (riding the tail socket, drawn over the body), as on the
-- plate: violet_deep glass, an ivory and violet_light rim, a lantern's
-- amber light in the crown, lappets tipped with amber lights and threads of
-- light hanging. Matches the plate and icon graft_anglerfish_bell.
--   stage1  the bell as grafted; 2 frames, the crown's light swells and the
--           margin draws in, its lights trading places
--   stage2  Plated Lantern Bell (variant a, the Rift Gulper's skull plate: it
--           takes 2 hits): a band of bone scutes armours the bell under its
--           amber crown (slate, lit haze and steel); 2 frames, the glint
--           slides across them and the bell pulses
--   stage3  Snapping Lantern Bell (variant b, the gulper's jaw: it snaps as it
--           breaks): the margin turns to a jaw, steel corners and ivory fangs
--           for the lit lappets; 2 frames, it gapes, then snaps shut
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): its amber, as its own lure's: amber_dark to amber.
--   stage1  relaxed: the crown's amber and the lappets' tips dim; squeezed:
--           the crown flares white-hot down into the glass and the tips
--           blaze
--   stage2  the crown above the scutes and the tips
--   stage3  gaping as stage1's crown and lappets; snapping, the crown
--           flares and the two lappets between the fangs blaze
-- Hand-drawn in Pixelorama: art/pxo/graft_anglerfish_bell.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 11, frameH = 9,
    pivot = { 5, 7 },
    meta = { graft = "anglerfish:bell", sockets = { "maw" }, layer = "under" },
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
        { name = "stage2", loop = true, durations = { 360, 240 }, frames = {
            {
                "...7777i...",
                "..7fwxwfi..",
                ".566665555.",
                ".544444445.",
                "7fffffffffi",
                "7fffffffffi",
                "i7w7i7w7i7i",
                ".w..i..w..i",
                ".i..w..i..w",
            },
            {
                "...7777i...",
                "..7fxxxfi..",
                ".555566655.",
                ".544444445.",
                "7fffffffffi",
                "7fffffffffi",
                ".i7w7i7w7i.",
                ".i..w..i..w",
                ".w..i..w..i",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                "...7777i...",
                "..7fwxwfi..",
                ".7ffvwvffi.",
                ".7fffffffi.",
                "7fffffffffi",
                "5fffffffff5",
                "57w7i7w7i75",
                "7.7.7.7.7.7",
                "6.........6",
            },
            {
                "...7777i...",
                "..7fxxxfi..",
                ".7ffwxwffi.",
                ".7fffvfffi.",
                "7fffffffffi",
                ".5fffffff5.",
                "..57w7w75..",
                "..7676767..",
                "...........",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the lappets' amber tips are single lights", durations = { 360, 240 }, frames = {
            {
                "...........",
                "....vwv....",
                "....uvu....",
                "...........",
                "...........",
                "...........",
                "..v...v....",
                ".u.....u...",
                "....u.....u",
            },
            {
                "...........",
                "....www....",
                "....vwv....",
                ".....u.....",
                "...........",
                "...........",
                "...w...w...",
                "....v.....v",
                ".v.....v...",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the lappets' amber tips are single lights", durations = { 360, 240 }, frames = {
            {
                "...........",
                "....vwv....",
                "...........",
                "...........",
                "...........",
                "...........",
                "..v...v....",
                ".u.....u...",
                "....u.....u",
            },
            {
                "...........",
                "....www....",
                "...........",
                "...........",
                "...........",
                "...........",
                "...w...w...",
                "....v.....v",
                ".v.....v...",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the lappets' amber tips are single lights", durations = { 300, 120 }, frames = {
            {
                "...........",
                "....vwv....",
                "....uvu....",
                "...........",
                "...........",
                "...........",
                "..v...v....",
                "...........",
                "...........",
            },
            {
                "...........",
                "....www....",
                "....vwv....",
                ".....u.....",
                "...........",
                "...........",
                "....w.w....",
                "...........",
                "...........",
            },
        } },
    },
}
