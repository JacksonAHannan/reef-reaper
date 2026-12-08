-- The beat's volley tell (beat.lua; art/QUEUE.md job 45): softer than the
-- sniper's coral dashes (sniper_telegraph), a small coral chevron pointing
-- the way the volley will fly, its tip coral_light. 3x6, pivot (1, 0), the
-- long axis pointing south (+y); tiled along a volleying fish's aim line
-- every 12 px (fx_enemies.lua drawTelegraphs, a.volley), turned to it.
--   pulse  2 frames (167 each), looping: the chevron steps 2 px down the
--          tile, so the line seems to stream toward where it will land
-- HAND-DRAWN IN PIXELORAMA: art/pxo/tell_volley.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=tell_volley`
-- (rows copied unchanged; only this header, the pivot and the loop/particles
-- flags added). Never run `--pxo-only=tell_volley` or `--pxo-force`.
return {
    frameW = 3, frameH = 6,
    pivot = { 1, 0 },
    anims = {
        { name = "pulse", loop = true, particles = "the chevron's tip is one pixel", durations = { 167, 167 }, frames = {
            {
                "s.s",
                ".t.",
                "...",
                "...",
                "...",
                "...",
            },
            {
                "...",
                "...",
                "s.s",
                ".t.",
                "...",
                "...",
            },
        } },
    },
}
