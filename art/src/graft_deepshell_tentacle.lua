-- Graft: the Deepshell's tentacle path (Shell Tentacle, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's tentacle grown from the tail
-- fan (its root under the fan, at the tail socket; drawn under the body):
-- a violet strand swelling round a swallowed magenta shot (the shots it
-- touches are swallowed, as on the plate), a coral bead, a magenta
-- crackling tip. Matches the plate and icon graft_deepshell_tentacle.
--   stage1  the tentacle as grafted; 2 frames, the swallowed shot churns
--           and the tip crackles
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
    },
}
