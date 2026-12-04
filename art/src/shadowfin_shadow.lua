-- The Shadowfin's shadow under the creature as it rises (main.lua
-- fx.drawAttackTells, a.state == "lurking"; it replaces the VOID ellipse), in
-- the pixel style (art/QUEUE.md "Attack effects", the owner 2026-12-04).
-- Hand-drawn in Pixelorama: art/pxo/shadowfin_shadow.pxo is the master (one
-- layer, body); this file is its --from-pxo import, rows unchanged. Reference:
-- the Shadowfin itself (a pelagic stingray, art/src/shadowfin.lua): its
-- shadow is its silhouette, wings spread, facing up.
--   grow   4 frames, picked by progress, not the clock: frame = min(4, 1 +
--          floor(4 * k)), k = 1 - a.tell / a.tellTotal (nominal 250 each). The
--          fish rises, so its shadow grows and sharpens: a soft dithered blob
--          (9x5), a wider blob (13x7), the ray's shape coming through (19x11),
--          then the ray itself at full size (23x14: the old ellipse's 68 x 42
--          px): a rounded front, wings swept to their tips, a concave trailing
--          edge and the tail. Void throughout (the only step darker than the
--          water), with a checker-dithered rim; no light, so no _glow.
-- Pivot (11, 6): the disc's centre, on the strike spot (a.spotX, a.spotY).
-- Draw it translucent at the old shadow's alpha (0.3 + 0.4 k), under the
-- warning's ember ring.
return {
    frameW = 23, frameH = 14,
    pivot = { 11, 6 },
    anims = {
        { name = "grow", loop = false, darkEdges = "a shadow on the water: dark by nature", particles = "the dithered rim is single pixels", durations = { 250, 250, 250, 250 }, frames = {
            {
                ".......................",
                ".......................",
                ".......................",
                ".......................",
                ".......................",
                ".........0.0.0.........",
                "........0.000.0........",
                ".......0.00000.0.......",
                "........0.000.0........",
                ".........0.0.0.........",
                ".......................",
                ".......................",
                ".......................",
                ".......................",
            },
            {
                ".......................",
                ".......................",
                ".......................",
                "..........0.0..........",
                ".......0.0.0.0.0.......",
                "......0.0000000.0......",
                ".....0.000000000.0.....",
                "......0.0000000.0......",
                ".......0.0.0.0.0.......",
                "..........0.0..........",
                ".......................",
                ".......................",
                ".......................",
                ".......................",
            },
            {
                ".......................",
                ".........0.0.0.........",
                "........0.000.0........",
                ".....0.000000000.0.....",
                "....1.00000000000.1....",
                "...0.0000000000000.0...",
                "..0.000000000000000.0..",
                "...0.0000000000000.0...",
                "......0.0000000.0......",
                ".........0.0.0.........",
                "..........0.0..........",
                "...........1...........",
                ".......................",
                ".......................",
            },
            {
                "..........0.0..........",
                ".......0.00000.0.......",
                "....0.00000000000.0....",
                "...00000000000000000...",
                "..1000000000000000001..",
                ".100000000000000000001.",
                "00000000000000000000000",
                ".0.00000000000000000.0.",
                "....0.00000000000.0....",
                ".......000000000.......",
                "........0.000.0........",
                "...........0...........",
                "...........0...........",
                "...........1...........",
            },
        } },
    },
}
