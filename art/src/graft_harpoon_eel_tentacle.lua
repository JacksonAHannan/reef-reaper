-- Graft: the Harpoon Eel's tentacle path (Lashing Burst, grafts.lua;
-- art/QUEUE.md job 13). The body runs on at the tail into the Lantern
-- Queen's tentacle at a coral seam, as on the plate: its root under the tail
-- (drawn under the body, at the tail socket), then a violet strand (violet
-- lit, violet_dark below) with coral beads trailing out to the right, an
-- ember barb (the bleed) and a magenta crackling tip. Matches the plate and
-- icon graft_harpoon_eel_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the tip's spark jumps
--   stage2  Oar Lash (variant a, the sweep all round): the tip flattens into
--           a broad oar blade; 2 frames, it swings
--   stage3  Lure Harpoon (variant b, struck fish glow and draw others): the
--           barb swells into a coral lure lit amber; 2 frames, it pulses
-- Hand-drawn in Pixelorama: art/pxo/graft_harpoon_eel_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 12, frameH = 14,
    pivot = { 5, 0 },
    meta = { graft = "harpoon_eel:tentacle", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 180, 140 }, frames = {
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hg....",
                ".......sg.S.",
                "........hgH.",
                "..........I.",
                "............",
            },
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hg..I.",
                ".......sg.S.",
                "........hgH.",
                "............",
                "............",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 140 }, frames = {
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hgih..",
                "......hgfgh.",
                ".......hffg.",
                "........ggg.",
                "............",
            },
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hhi...",
                ".....hgfgh..",
                ".....hgffg..",
                "......gggg..",
                "............",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 140 }, frames = {
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hg....",
                ".......hgsx.",
                ".......gsxxw",
                "........rwwv",
                ".........rv.",
            },
            {
                "....gg......",
                "....gg......",
                "....gg......",
                "....rs......",
                "...rss......",
                "....hg......",
                ".....hg.....",
                ".....sg.....",
                "......hg....",
                "......hg...x",
                ".......hgxx.",
                ".......gsxxx",
                "........rxwv",
                ".........rv.",
            },
        } },
    },
}
