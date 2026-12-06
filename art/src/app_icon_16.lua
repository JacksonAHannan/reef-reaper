-- App icon at 16 px (2026-12-05, art/QUEUE.md job 34): the neon R of
-- `app_icon` (see its header), hand-drawn again at this size, never scaled,
-- for the exe's .ico at release. Not loaded by the game.
-- 16x16, one frame: the tube 2 px, a 1 px gap between strokes, one colour
-- a band (no core) so Windows' smallest icon stays crisp.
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
                "kjjjjmmmmmmjjjjk",
                "kjjjmmmmmmmmjjjk",
                "kjjjmmjjjjmmjjjk",
                "kjjjmmjjjjmmjjjk",
                "kjjjhhjjjjhhjjjk",
                "kjjjhhhhhhhhjjjk",
                "kjjjhhhhhhhjjjjk",
                "kjjjHHjHHjjjjjjk",
                "kjjjHHjjHHjjjjjk",
                "kjjjHHjjjHHjjjjk",
                "kjjjHHjjjjHHjjjk",
                "kjjjHHjjjjHHjjjk",
                "kjjjjjjjjjjjjjjk",
                ".kkkkkkkkkkkkkk.",
            },
        } },
    },
}
