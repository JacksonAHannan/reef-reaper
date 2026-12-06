-- App icon at 16 px (2026-12-06, art/QUEUE.md job 34): the two Rs of
-- `app_icon` (see its header), hand-drawn again at this size, never scaled,
-- for the exe's .ico at release. Not loaded by the game.
-- 16x16, one frame. Too small for the jelly behind a square, so the jelly is
-- the frame (2026-12-06, ART5): its outline is the icon's, a domed top with
-- the lit nub and a patch of coral dome, the lit band across the bottom,
-- the lappet fringe and four tentacle tips below. The Rs are redrawn 6x7
-- with 2 px strokes, solid (magenta_mid, the back one violet), the
-- up-facing edges light, side by side with 1 px of water between them.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/app_icon_16.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=app_icon_16` (rows
-- copied unchanged; only this header and the anim name added). Never run
-- `--pxo-only=app_icon_16` or `--pxo-force`.
return {
    frameW = 16, frameH = 16,
    anims = {
        { name = "icon", frames = {
            {
                "....kllmmllk....",
                "..llqqqqjjjjkk..",
                ".lpqqqqqjiiiiik.",
                "lpqqqqqqjhhjjhik",
                "ljjjjjjjjhhiihjk",
                "ljIIIIIjjhhjhhjk",
                "kjGGjjGIjhhjjhik",
                "kjGGIIGjjhhjjhhk",
                "kjGGjGGjjhhjjhhk",
                "kjGGjjGIjjjjjjjk",
                "kjGGjjGGjppppppk",
                "kjGGjjGGjppppppk",
                "kmnnnmmmmmmmmmmk",
                ".kmk.kmkkmk.kmk.",
                "..l...l..l...l..",
                "..k..k....k..k..",
            },
        } },
    },
}
