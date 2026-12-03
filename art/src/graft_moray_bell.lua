-- Graft: the Moray's bell path (Barnacle Bell, grafts.lua; art/QUEUE.md
-- job 13). Its bell is barnacles: three grown on the back behind the hitbox
-- (at the core socket, drawn over the body), apart so each reads: cones of
-- shell (ivory lit, haze, steel) round violet glass opercula, the newest a
-- small bud with an ivory spark, as on the plate. Matches the plate and
-- icon graft_moray_bell.
--   stage1  the barnacles as grafted; 2 frames, the bud's spark winks
-- Hand-drawn in Pixelorama: art/pxo/graft_moray_bell.pxo is the master;
-- this file is its --from-pxo import, rows unchanged.
return {
    frameW = 9, frameH = 12,
    pivot = { 4, 0 },
    meta = { graft = "moray:bell", sockets = { "core" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, durations = { 400, 200 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".766.....",
                "7hih5....",
                "6ggh5.76.",
                ".555.7ih5",
                ".....6gh5",
                "...7..55.",
                "..6i5....",
                "...5.....",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".766.....",
                "7hih5....",
                "6ggh5.76.",
                ".555.7ih5",
                ".....6gh5",
                "......55.",
                "..6i5....",
                ".75......",
            },
        } },
    },
}
