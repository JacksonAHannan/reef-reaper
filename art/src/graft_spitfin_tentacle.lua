-- Graft: the Spitfin's tentacle path (Tentacle Tongue, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's tentacle grown as the Spitfin's tongue: it
-- curls up out of the maw between the needle teeth (grafts.lua: "flicks a
-- tentacle from your maw"), so it sits at the maw, not the tail, and is drawn
-- under the body, its root hidden in the throat. The Queen's language: a
-- violet strand (violet lit up and left, violet_dark below), coral beads and
-- a magenta tip that crackles. Matches the plate and icon
-- graft_spitfin_tentacle.
--   stage1  the tongue as grafted; 2 frames, the tip's sparks crackle
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 8, frameH = 11,
    pivot = { 6, 10 },
    meta = { graft = "spitfin:tentacle", sockets = { "maw" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 180, 140 }, frames = {
            {
                ".....I..",
                "...hH.I.",
                "..hg....",
                ".sg.....",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
            {
                "....I...",
                "...hHI..",
                "..hg....",
                ".sg.....",
                ".hg.....",
                ".hg.....",
                "..sg....",
                "...hg...",
                "....hg..",
                ".....hg.",
                ".....gg.",
            },
        } },
    },
}
