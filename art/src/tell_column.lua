-- A sweeping column's wall (Swarm.COLUMNS; art/QUEUE.md job 45): where a
-- column of the formation will cross, told before it starts (until now by
-- its whoosh alone). Coral, an enemy's tell: a chevron at each end pointing
-- the way it crosses (+x; the code flips it for a column leaving the right
-- wall), coral_light tips, and between them a coral line with a coral_mid
-- trail. 7x12, pivot (0, 0); a nine-slice of top 3 and bottom 3, the middle
-- six rows (all alike) stretched from the formation's top to the
-- creature's floor (fx_enemies.lua, fx_events.lua `sweepwarn`).
--   wall   3 frames (167 each), looping: the chevrons and the line step
--          2 px along +x each frame, sweeping the way the column will
-- HAND-DRAWN IN PIXELORAMA: art/pxo/tell_column.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=tell_column` (rows
-- copied unchanged; only this header, the pivot, meta and the loop/particles
-- flags added). Never run `--pxo-only=tell_column` or `--pxo-force`.
return {
    frameW = 7, frameH = 12,
    pivot = { 0, 0 },
    meta = { nineSlice = { left = 0, right = 0, top = 3, bottom = 3 } },
    anims = {
        { name = "wall", loop = true, particles = "the chevrons' tips are single pixels", durations = { 167, 167, 167 }, frames = {
            {
                ".s.....",
                "..t....",
                ".s.....",
                ".rs....",
                ".rs....",
                ".rs....",
                ".rs....",
                ".rs....",
                ".rs....",
                ".s.....",
                "..t....",
                ".s.....",
            },
            {
                "...s...",
                "....t..",
                "...s...",
                "...rs..",
                "...rs..",
                "...rs..",
                "...rs..",
                "...rs..",
                "...rs..",
                "...s...",
                "....t..",
                "...s...",
            },
            {
                ".....s.",
                "......t",
                ".....s.",
                ".....rs",
                ".....rs",
                ".....rs",
                ".....rs",
                ".....rs",
                ".....rs",
                ".....s.",
                "......t",
                ".....s.",
            },
        } },
    },
}
