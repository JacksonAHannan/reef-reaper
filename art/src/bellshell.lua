-- Bellshell: the warden (attackers.lua). It sits in a formation slot and
-- every fish within 90 px of it takes half damage while it lives (a ring
-- shows the ward, code-drawn): kill the bell first. A chambered nautilus,
-- facing up (meta.faces): the coiled shell above, the hood and its eyes
-- below, a fringe of tentacles hanging from under the hood.
--   body   a dark red shell (coral_dark with coral_deep tiger stripes) in a
--          glow_dark rim, the inner whorl ringed by a glow_dark suture
--          round a violet_deep and shaft umbilicus, an amber_dark hood with
--          panel eyes, four tentacle stubs
--   light  *_glow (the jellies' bar, about 40% of the body): the ward as a
--          pulse of light travelling outward, a stage a frame: the
--          siphuncle at the centre of the coil blazes, then the suture
--          ring, then the tiger stripes, then the shell's rim; the rim
--          lit from the upper left, violet eyes, the stub tips
--   idle   4 frames (167 ms each, Pixelorama's default): the stubs sway
--          (rest, out, rest, in) under the outward pulse
--   (tentacles: five from under the hood, code-drawn like the jellies'
--          tentacles; there is no attack animation: its ward is passive)
-- Frame 16x14, pivot (8,7), hitbox 2,1 12x12: the gameplay box (game.lua
-- ENEMY_TYPES bellshell, 36x36) at 3x, centred on the shell and hood.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/bellshell.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=bellshell` (rows
-- copied unchanged; only this header, the pivot, hitbox, meta and the
-- loop/particles flags added). Never run `--pxo-only=bellshell` or
-- `--pxo-force`.
return {
    frameW = 16, frameH = 14,
    pivot = { 8, 7 },
    hitbox = { x = 2, y = 1, w = 12, h = 12 },
    meta = { faces = "up", tentacles = { { x = 4, y = 12, n = 4, spacing = 2, ramp = "glow", width = 1 }, { x = 6, y = 12, n = 5, spacing = 2, ramp = "glow", width = 1 }, { x = 7, y = 11, n = 6, spacing = 2, ramp = "glow", width = 2 }, { x = 9, y = 12, n = 5, spacing = 2, ramp = "glow", width = 1 }, { x = 11, y = 12, n = 4, spacing = 2, ramp = "glow", width = 1 } } },
    anims = {
        { name = "idle", loop = true, particles = "tentacle stubs are single pixels", durations = { 167, 167, 167, 167 }, frames = {
            {
                "................",
                "......kkkk......",
                "....kkqpqqkk....",
                "...kqpqqqqpqk...",
                "..kqqpqqqqpqqk..",
                ".kqpqqkkkkqqpqk.",
                ".kqqqkpffpkqqqk.",
                ".kpqqkf99fkqqpk.",
                ".kqqpqkkkkpqqqk.",
                "..kqpqqqqqqpqk..",
                "..kuuuuuuuuuuk..",
                "...u1uuuuuu1u...",
                "....k.k..k.k....",
                "................",
            },
            {
                "................",
                "......kkkk......",
                "....kkqpqqkk....",
                "...kqpqqqqpqk...",
                "..kqqpqqqqpqqk..",
                ".kqpqqkkkkqqpqk.",
                ".kqqqkpffpkqqqk.",
                ".kpqqkf99fkqqpk.",
                ".kqqpqkkkkpqqqk.",
                "..kqpqqqqqqpqk..",
                "..kuuuuuuuuuuk..",
                "...u1uuuuuu1u...",
                "....kk....kk....",
                "................",
            },
            {
                "................",
                "......kkkk......",
                "....kkqpqqkk....",
                "...kqpqqqqpqk...",
                "..kqqpqqqqpqqk..",
                ".kqpqqkkkkqqpqk.",
                ".kqqqkpffpkqqqk.",
                ".kpqqkf99fkqqpk.",
                ".kqqpqkkkkpqqqk.",
                "..kqpqqqqqqpqk..",
                "..kuuuuuuuuuuk..",
                "...u1uuuuuu1u...",
                "....k.k..k.k....",
                "................",
            },
            {
                "................",
                "......kkkk......",
                "....kkqpqqkk....",
                "...kqpqqqqpqk...",
                "..kqqpqqqqpqqk..",
                ".kqpqqkkkkqqpqk.",
                ".kqqqkpffpkqqqk.",
                ".kpqqkf99fkqqpk.",
                ".kqqpqkkkkpqqqk.",
                "..kqpqqqqqqpqk..",
                "..kuuuuuuuuuuk..",
                "...u1uuuuuu1u...",
                "....k..kk..k....",
                "................",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and stub tips are single pixels", durations = { 167, 167, 167, 167 }, frames = {
            {
                "................",
                "......mmlk......",
                "....lm.k..kk....",
                "...l.k....k.k...",
                "..l..k....k..k..",
                ".l....llll....k.",
                ".l...l....l...k.",
                ".k...l.nn.l...k.",
                ".k....llll....k.",
                "..k.k......k.k..",
                "..k..........k..",
                "....h......h....",
                "....l.l..l.l....",
                "................",
            },
            {
                "................",
                "......mmlk......",
                "....lm.k..kk....",
                "...l.k....k.k...",
                "..l..k....k..k..",
                ".l....mmmm....k.",
                ".l...m....m...k.",
                ".k...m.ll.m...k.",
                ".k....mmmm....k.",
                "..k.k......k.k..",
                "..k..........k..",
                "....h......h....",
                "....lk....kl....",
                "................",
            },
            {
                "................",
                "......mmlk......",
                "....lm.l..kk....",
                "...l.m....m.k...",
                "..l..m....m..k..",
                ".l....kkkk....k.",
                ".l...k....k...k.",
                ".k...k.kk.k...k.",
                ".k....kkkk....k.",
                "..k.m......m.k..",
                "..k..........k..",
                "....h......h....",
                "....l.l..l.l....",
                "................",
            },
            {
                "................",
                "......nnmm......",
                "....mn.k..mm....",
                "...m.k....k.m...",
                "..m..k....k..m..",
                ".m....kkkk....m.",
                ".m...k....k...m.",
                ".m...k.ll.k...m.",
                ".m....kkkk....m.",
                "..m.k......k.m..",
                "..l..........l..",
                "....h......h....",
                "....l..ll..l....",
                "................",
            },
        } },
    },
}
