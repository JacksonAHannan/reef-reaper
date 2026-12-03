-- Graft: the Moray's tentacle path (Stinging Jaw, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's tentacle grown from the tail fin (its root
-- under the tail, at the tail socket; drawn under the body): a violet strand
-- with coral beads sweeping down and left, ending in a coral sting with
-- ivory teeth (the plate's stings at the Jaw's teeth: the bleed). Matches
-- the plate and icon graft_moray_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the toothed tip snaps open
--   stage2  Oar Jaw (variant a, the Jaw swings back): the tip flattens into a
--           broad oar blade edged with ivory teeth; 2 frames, it swings
--   stage3  Lure Jaw (variant b, a struck spot glows and draws fish): the
--           sting swells into a coral lure lit amber, its teeth snapping;
--           2 frames, it pulses
-- Hand-drawn in Pixelorama: art/pxo/graft_moray_tentacle.pxo is the master;
-- this file is its --from-pxo import, rows unchanged.
return {
    frameW = 8, frameH = 13,
    pivot = { 4, 0 },
    meta = { graft = "moray:tentacle", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 300, 120 }, frames = {
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg.....",
                ".sh.....",
                "rss.....",
                ".sr7....",
                "..77....",
            },
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg.....",
                ".sh.....",
                "rss.....",
                ".sr.7...",
                "..7.7...",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 120 }, frames = {
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg.....",
                "hhgh....",
                "hgfgh...",
                "hgffg7..",
                ".7g7g...",
            },
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg.....",
                ".hhgh...",
                ".hgfgh..",
                ".hgffg7.",
                "..7g7g..",
            },
        } },
        { name = "stage3", loop = true, particles = "the lure's spark", durations = { 300, 120 }, frames = {
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg.....",
                ".sx.....",
                "sxxw....",
                "rwwv7...",
                ".rv.77..",
            },
            {
                "....gg..",
                "....gg..",
                "....gg..",
                "....hg..",
                "...hg...",
                "..sg....",
                "..hg....",
                ".hg.....",
                ".hg...x.",
                ".xx.....",
                "sxxx....",
                "rxwv.7..",
                ".rv..77.",
            },
        } },
    },
}
