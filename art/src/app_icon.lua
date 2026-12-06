-- App icon (2026-12-05, art/QUEUE.md job 34, the owner's pick: the neon R):
-- the game's window and taskbar icon, loaded by main.lua with
-- love.window.setIcon from assets/sprites/app_icon.png, and at release the
-- exe's icon and the store client's. One letter R in the title logo's neon
-- tubes (sheet `logo`: its R's strokes, a stem, a square bowl with its outer
-- corners cut, and a leg that runs down at 45 degrees and turns down into a
-- foot), lit top to bottom in the logo's blue and violet and then pink
-- (glow, violet, magenta), each tube with a pale core; on a rounded square
-- of deep water (glow_deep, a glow_dark rim, the corners transparent) so it
-- reads on light and dark taskbars alike. Hand-drawn at each size, never
-- scaled: app_icon_16, app_icon (this one), app_icon_48 and the master
-- app_icon_64 (the .ico's 256 px entry is it at 4x, nearest). The Spitfin
-- maw icon this replaces (job 30) is kept as art/pxo/app_icon_maw.pxo.
-- 32x32, one frame: the tube 5 px (a dark edge, body, core, body, dark edge),
-- the leg 7, a 1 px rim.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/app_icon.pxo is the master copy. This file
-- is derived from it with `lovec art/tool --from-pxo=app_icon` (rows copied
-- unchanged; only this header and the anim name added). Never run
-- `--pxo-only=app_icon` or `--pxo-force`.
return {
    frameW = 32, frameH = 32,
    anims = {
        { name = "icon", frames = {
            {
                "..kkkkkkkkkkkkkkkkkkkkkkkkkkkk..",
                ".kjjjjjjjjjjjjjjjjjjjjjjjjjjjjk.",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjkkkkkkkkkkkkkkkkkjjjjjjjk",
                "kjjjjjklllllllllllllllllkjjjjjjk",
                "kjjjjjklnnnnnnnnnnnnnnnnlkjjjjjk",
                "kjjjjjklnllllllllllllllnlkjjjjjk",
                "kjjjjjklnlkkkkkkkkkkkklnlkjjjjjk",
                "kjjjjjklnlkjjjjjjjjjjklnlkjjjjjk",
                "kjjjjjklnlkjjjjjjjjjjklnlkjjjjjk",
                "kjjjjjklnlkjjjjjjjjjjklnlkjjjjjk",
                "kjjjjjghihgjjjjjjjjjjghihgjjjjjk",
                "kjjjjjghihgjjjjjjjjjjghihgjjjjjk",
                "kjjjjjghihgjjjjjjjjjjghihgjjjjjk",
                "kjjjjjghihgggggggggggghihgjjjjjk",
                "kjjjjjghihhhhhhhhhhhhhhihgjjjjjk",
                "kjjjjjghiiiiiiiiiiiiiiiihgjjjjjk",
                "kjjjjjghihhhhhhhhihhhhhhgjjjjjjk",
                "kjjjjjghihggggghhihhggggjjjjjjjk",
                "kjjjjjGHIHGjjjGHHIHHGjjjjjjjjjjk",
                "kjjjjjGHIHGjjjjGHHIHHGjjjjjjjjjk",
                "kjjjjjGHIHGjjjjjGHHIHHGjjjjjjjjk",
                "kjjjjjGHIHGjjjjjjGHHIHHGjjjjjjjk",
                "kjjjjjGHIHGjjjjjjjGHHIHHGjjjjjjk",
                "kjjjjjGHIHGjjjjjjjjGHHIHHGjjjjjk",
                "kjjjjjGHIHGjjjjjjjjjjGHIHGjjjjjk",
                "kjjjjjjGGGjjjjjjjjjjjjGGGjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                ".kjjjjjjjjjjjjjjjjjjjjjjjjjjjjk.",
                "..kkkkkkkkkkkkkkkkkkkkkkkkkkkk..",
            },
        } },
    },
}
