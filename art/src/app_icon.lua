-- App icon (2026-12-06, art/QUEUE.md job 34, the owner: "have two
-- overlapping Rs that are colored the same as in the start screen when
-- they're lit up"): the game's window and taskbar icon, loaded by main.lua
-- with love.window.setIcon from assets/sprites/app_icon.png, and at release
-- the exe's icon and the store client's. The title's initials, two of the
-- logo's R (sheet `logo`: a stem, a square bowl with its outer corners cut,
-- a leg that runs down at 45 degrees and turns down into a foot), each in
-- the title's lit colours as the start screen shows them (drip_glow's
-- letters through the living-light hue drift and the beat): REEF's R in
-- front, lower left, in the drift's magenta (magenta_dark fill, magenta_mid
-- rim, magenta_light on the edges that face up); REAPER's R, the one the
-- lure lights, behind, upper right, in violet (violet_dark fill, violet rim,
-- violet_light up-facing edges). A ring of water cuts the front R out of
-- the back one. On the rounded square of deep water (glow_deep, a glow_dark
-- rim, the corners transparent) so it reads on light and dark taskbars.
-- Hand-drawn at each size, never scaled: app_icon_16, app_icon (this one),
-- app_icon_48 and the master app_icon_64 (the .ico's 256 px entry is it at
-- 4x, nearest). Job 34's single neon R is in git history (to 2026-12-05);
-- job 30's Spitfin maw is kept as art/pxo/app_icon_maw.pxo.
-- 32x32, one frame: each R 12x16, the stroke 4 px (rim, two fill, rim), the
-- water cut 1 px, a 1 px square rim.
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
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjiiiiiiiijjjjjjjjjk",
                "kjjjjjjjjjjjjiggggggggijjjjjjjjk",
                "kjjjjjjjjjjjjhgggggggggijjjjjjjk",
                "kjjjjjjjjjjjjhggghhhhgggijjjjjjk",
                "kjjjjjjjjjjjjhgghjjjjhgghjjjjjjk",
                "kjjjjjjjjjjjjjjghjjjjhgghjjjjjjk",
                "kjjjjjjIIIIIIIIjhjjjjhgghjjjjjjk",
                "kjjjjjIFFFFFFFFIjiiiiggghjjjjjjk",
                "kjjjjjGFFFFFFFFFIjgggggghjjjjjjk",
                "kjjjjjGFFFGGGGFFFIjgggghjjjjjjjk",
                "kjjjjjGFFGjjjjGFFGjggghjjjjjjjjk",
                "kjjjjjGFFGjjjjGFFGjgghjjjjjjjjjk",
                "kjjjjjGFFGjjjjGFFGjhggijjjjjjjjk",
                "kjjjjjGFFFIIIIFFFGjjhggijjjjjjjk",
                "kjjjjjGFFFFFFFFFFGjjjhggijjjjjjk",
                "kjjjjjGFFFFFFFFFGjjjjhhhhjjjjjjk",
                "kjjjjjGFFFGFFFFGjjjjjjjjjjjjjjjk",
                "kjjjjjGFFGjGFFGjjjjjjjjjjjjjjjjk",
                "kjjjjjGFFGjjGFFIjjjjjjjjjjjjjjjk",
                "kjjjjjGFFGjjjGFFIjjjjjjjjjjjjjjk",
                "kjjjjjGFFGjjjjGFFIjjjjjjjjjjjjjk",
                "kjjjjjjGGjjjjjGGGGjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                "kjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjk",
                ".kjjjjjjjjjjjjjjjjjjjjjjjjjjjjk.",
                "..kkkkkkkkkkkkkkkkkkkkkkkkkkkk..",
            },
        } },
    },
}
