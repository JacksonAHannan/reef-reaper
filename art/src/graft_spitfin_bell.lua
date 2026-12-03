-- Graft: the Spitfin's bell path (Ink Bell, grafts.lua; art/QUEUE.md job 13).
-- (On the head since 2026-12-03, the owner: "The bell should be at the top for all
-- creatures": the crest socket, drawn under the body. The placement words below
-- are the first draw's; art/STYLE.md "Graft overlays" has where it sits now.)
-- A bell of ink-blue glass grown over the back, behind the hitbox, riding the
-- tail's root (the tail socket): seen as the creature's own medusa is, apex
-- forward, a lit rim (glow up and left, glow_mid right), a glow_light glint,
-- dark glass inside, the margin's ivory corners and threads swaying behind.
-- Drawn over the body. Matches the plate and icon graft_spitfin_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing the other way
--   stage2  Plated Ink Bell (variant a, the Rift Gulper's skull plate: it
--           takes 2 hits): two bone scutes armour the crown (slate, lit haze
--           and steel edges); 2 frames, the glint slides across them and the
--           bell pulses
--   stage3  Snapping Ink Bell (variant b, the gulper's jaw: it snaps as it
--           breaks): the margin turns to a jaw, steel corners and ivory fangs
--           for threads; 2 frames, it gapes, then snaps shut
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): the bell's pulse as light, glow_dark to glow_mid.
--   stage1  relaxed: the rim lit from the upper left, the glint, three
--           canals dim from the apex; squeezed: the light runs down the
--           canals to the margin, which blazes
--   stage2  the same in the glass under the scutes (the bone stays dark)
--   stage3  gaping as stage1; snapping, the canals blaze down to the
--           margin's flesh between the fangs
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_bell.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 11, frameH = 9,
    pivot = { 5, 7 },
    meta = { graft = "spitfin:bell", sockets = { "crest" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 360, 240 }, frames = {
            {
                "...mmmml...",
                "..mnnkkkl..",
                ".mnlkkkjjl.",
                ".mklkkjjjl.",
                ".mklkkjjjl.",
                ".mkkkjjjjl.",
                "7mmlmlmlll7",
                ".l..l...l..",
                "l..l...l...",
            },
            {
                "...mmmml...",
                "..mnnkkkl..",
                ".mnlkkkjjl.",
                ".mklkkjjjl.",
                ".mklkkjjjl.",
                ".mkkkjjjjl.",
                ".7mlmlmll7.",
                "..l...l..l.",
                "...l...l..l",
            },
        } },
        { name = "stage2", loop = true, durations = { 360, 240 }, frames = {
            {
                "...66655...",
                "..6444445..",
                ".566665555.",
                ".544444445.",
                ".mklkkjjjl.",
                ".mkkkjjjjl.",
                "7mmlmlmlll7",
                ".l..l...l..",
                "l..l...l...",
            },
            {
                "...55665...",
                "..5444446..",
                ".555566655.",
                ".544444445.",
                ".mklkkjjjl.",
                ".mkkkjjjjl.",
                ".7mlmlmll7.",
                "..l...l..l.",
                "...l...l..l",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                "...mmmml...",
                "..mnnkkkl..",
                ".mnlkkkjjl.",
                ".mklkkjjjl.",
                ".mklkkjjjl.",
                "5mkkkjjjjl5",
                "57mlmlmll75",
                "7.7.7.7.7.7",
                "6.........6",
            },
            {
                "...mmmml...",
                "..mnnkkkl..",
                ".mnlkkkjjl.",
                ".mklkkjjjl.",
                ".mklkkjjjl.",
                ".5kkkjjjj5.",
                "..57l7l75..",
                "..7676767..",
                "...........",
            },
        } },
        { name = "stage1_glow", loop = true, durations = { 360, 240 }, frames = {
            {
                "...kk......",
                "..kll......",
                ".klk.k.....",
                ".k.k.k.k...",
                ".k.k.k.k...",
                "...........",
                "...........",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                ".k.k.k.k...",
                ".k.l.l.l...",
                ".k.l.l.l...",
                ".k.l.l.l...",
                "..lklklk...",
                "...........",
                "...........",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the canals' lights are single pixels at rest", durations = { 360, 240 }, frames = {
            {
                "...........",
                "...........",
                "...........",
                "...........",
                ".k.k.k.k...",
                ".k.........",
                "...........",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...........",
                "...........",
                ".k.l.l.l...",
                ".k.l.l.l...",
                "..lklklk...",
                "...........",
                "...........",
            },
        } },
        { name = "stage3_glow", loop = true, durations = { 300, 120 }, frames = {
            {
                "...kk......",
                "..kll......",
                ".klk.k.....",
                ".k.k.k.k...",
                ".k.k.k.k...",
                "...........",
                "...........",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                ".k.k.k.k...",
                ".k.l.l.l...",
                ".k.l.l.l...",
                "...l.l.l...",
                "....l.l....",
                "...........",
                "...........",
            },
        } },
    },
}
