-- Graft: the Spitfin's bell path (Ink Bell, grafts.lua; art/QUEUE.md job 13).
-- A bell of ink-blue glass grown over the back, behind the hitbox, riding the
-- tail's root (the tail socket): seen as the creature's own medusa is, apex
-- forward, a lit rim (glow up and left, glow_mid right), a glow_light glint,
-- dark glass inside, the margin's ivory corners and threads swaying behind.
-- Drawn over the body. Matches the plate and icon graft_spitfin_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing the other way
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_bell.pxo is the master;
-- this file is its --from-pxo import, rows unchanged.
return {
    frameW = 11, frameH = 9,
    pivot = { 5, 2 },
    meta = { graft = "spitfin:bell", sockets = { "tail" }, layer = "over" },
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
    },
}
