-- Graft: the Moray's bell path (Barnacle Bell, grafts.lua; art/QUEUE.md
-- (On the head since 2026-12-03, the owner: "The bell should be at the top for all
-- creatures": the maw socket, drawn under the body. The placement words below
-- are the first draw's; art/STYLE.md "Graft overlays" has where it sits now.)
-- job 13). Its bell is barnacles: three grown on the back behind the hitbox
-- (at the core socket, drawn over the body), apart so each reads: cones of
-- shell (ivory lit, haze, steel) round violet glass opercula, the newest a
-- small bud with an ivory spark, as on the plate. Matches the plate and
-- icon graft_moray_bell.
--   stage1  the barnacles as grafted; 2 frames, the bud's spark winks
--   stage2  Plated Barnacles (variant a, the Rift Gulper's skull plate: up to
--           4): four barnacles, their opercula turned to bone lids (haze,
--           steel, slate), the newest still a violet bud; 2 frames, the lids'
--           glints shift and the bud sparks
--   stage3  Snapping Barnacles (variant b, the gulper's jaw: spent in one
--           bite): three, their opercula gaping on ivory fangs, then snapping
--           shut
-- The frame grew two rows at the bottom for the fourth barnacle (the
-- pivot is unchanged).
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): violet_dark light in the opercula's glass, passing
-- from barnacle to barnacle (the shell stays dark).
--   stage1  the big barnacle's glass and the bud, then the second's
--   stage2  light leaking from under the bone lids, the first and third,
--           then the second; the bud
--   stage3  gaping, the two throats lit with the glass; shut, as stage1's
--           second frame
-- Hand-drawn in Pixelorama: art/pxo/graft_moray_bell.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 9, frameH = 14,
    pivot = { 4, 12 },
    meta = { graft = "moray:bell", sockets = { "maw" }, layer = "under" },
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
                ".........",
                ".........",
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
                ".........",
                ".........",
            },
        } },
        { name = "stage2", loop = true, durations = { 400, 200 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".766.....",
                "76565....",
                "64455.76.",
                ".555.7655",
                ".....6445",
                "..76..55.",
                ".7655....",
                ".6445.7..",
                "..55.6i5.",
                "......5..",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".766.....",
                "75665....",
                "64455.76.",
                ".555.7565",
                ".....6445",
                "..76..55.",
                ".7565....",
                ".6445....",
                "..55.6i5.",
                ".....75..",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                "7.7.7....",
                "76g65....",
                "7hih5.7.7",
                "6ggh5.7g6",
                ".555.7ih5",
                ".....6gh5",
                "...7..55.",
                "..6i5....",
                "...5.....",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".767.....",
                "7hih5....",
                "6ggh5.77.",
                ".555.7ih5",
                ".....6gh5",
                "......55.",
                "..6i5....",
                ".75......",
                ".........",
                ".........",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "a lit operculum and the bud's spark are single pixels", durations = { 400, 200 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".ggg.....",
                ".gg......",
                "......g..",
                ".........",
                ".........",
                "...g.....",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                "..g......",
                ".........",
                "......gg.",
                "......gg.",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the bud's light is a single pixel", durations = { 400, 200 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                "..gg.....",
                ".........",
                ".........",
                ".........",
                ".........",
                "..gg.....",
                "......g..",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                "......gg.",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "a lit operculum and the bud's spark are single pixels", durations = { 300, 120 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                "..g......",
                ".ggg.....",
                ".gg....g.",
                "......g..",
                ".........",
                ".........",
                "...g.....",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                "..g......",
                ".........",
                "......gg.",
                "......gg.",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
    },
}
