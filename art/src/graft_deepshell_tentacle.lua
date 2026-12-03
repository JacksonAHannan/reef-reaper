-- Graft: the Deepshell's tentacle path (Shell Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from the tail
-- fan (its root under the fan, at the tail socket; drawn under the body):
-- a violet strand swelling round a swallowed magenta shot (the shots it
-- touches are swallowed, as on the plate), a coral bead, a magenta
-- crackling tip. Matches the plate and icon graft_deepshell_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the swallowed shot churns
--           and the tip crackles
--   stage2  Oar Tentacle (variant a, the sweep all round): the tip flattens
--           into a broad oar blade; 2 frames, it sweeps
--   stage3  Lure Tentacle (variant b, swallowed shots load shells): the
--           swelling holds a pearl (ivory, haze, steel, a glow_light
--           orient) and the tip a coral lure lit amber; 2 frames, the
--           pearl turns and the lure pulses
-- Hand-drawn in Pixelorama: art/pxo/graft_deepshell_tentacle.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 8, frameH = 15,
    pivot = { 2, 0 },
    meta = { graft = "deepshell:tentacle", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, durations = { 200, 160 }, frames = {
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..hGHg..",
                "..hFGg..",
                "...gg...",
                "...sg...",
                "....hg..",
                "....hg..",
                "...Hg...",
                "..I..I..",
            },
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..hHGg..",
                "..hGFg..",
                "...gg...",
                "...sg...",
                "....hg..",
                "....hg..",
                "...Hg...",
                "...I....",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 160 }, frames = {
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..hGHg..",
                "..hFGg..",
                "...gg...",
                "...sg...",
                "...hhg..",
                "..higgh.",
                "..hgfgg.",
                "...ggg..",
            },
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..hHGg..",
                "..hGFg..",
                "...gg...",
                "...sg...",
                "....hhg.",
                "...higgh",
                "..hgfgg.",
                "..ggg...",
            },
        } },
        { name = "stage3", loop = true, particles = "the lure's spark", durations = { 300, 160 }, frames = {
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..h7ng..",
                "..h65g..",
                "...gg...",
                "...sg...",
                "...hsx..",
                "...sxxw.",
                "...rwwv.",
                "....rv..",
            },
            {
                "..gg....",
                "..gg....",
                "..gg....",
                "..hg....",
                "..hg....",
                "...hg...",
                "..hhgg..",
                "..hn7g..",
                "..h56g..",
                "...gg...",
                "...sg..x",
                "...hxx..",
                "...sxxx.",
                "...rxwv.",
                "....rv..",
            },
        } },
    },
}
