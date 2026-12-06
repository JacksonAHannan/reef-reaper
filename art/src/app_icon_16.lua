-- App icon at 16 px (2026-12-06, art/QUEUE.md job 34): the two Rs of
-- `app_icon` (see its header), hand-drawn again at this size, never scaled,
-- for the exe's .ico at release. Not loaded by the game.
-- 16x16, one frame: each R 6x9 with 2 px strokes, solid (magenta_mid, the
-- back one violet), the up-facing edges light; side by side, the front R's
-- bowl biting 1 px of water out of the back R's stem, so both stems stay
-- whole enough to read as letters in Windows' smallest icon.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/app_icon_16.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=app_icon_16` (rows
-- copied unchanged; only this header and the anim name added). Never run
-- `--pxo-only=app_icon_16` or `--pxo-force`.
return {
    frameW = 16, frameH = 16,
    anims = {
        { name = "icon", frames = {
            {
                ".kkkkkkkkkkkkkk.",
                "kjjjjjjjjjjjjjjk",
                "kjjjjjjjiiiiijjk",
                "kjjjjjjjhhjjhijk",
                "kjjjjjjjhhjjhhjk",
                "kjIIIIIjhhiihjjk",
                "kjGGjjGIjhhhhjjk",
                "kjGGjjGGjhjhhjjk",
                "kjGGIIGjhhjjhijk",
                "kjGGGGGjhhjjhhjk",
                "kjGGjGGjhhjjhhjk",
                "kjGGjjGIjjjjjjjk",
                "kjGGjjGGjjjjjjjk",
                "kjGGjjGGjjjjjjjk",
                "kjjjjjjjjjjjjjjk",
                ".kkkkkkkkkkkkkk.",
            },
        } },
    },
}
