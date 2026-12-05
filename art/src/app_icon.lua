-- App icon (2026-12-05, art/QUEUE.md job 30): the game's window and taskbar
-- icon, loaded by main.lua with love.window.setIcon from
-- assets/sprites/app_icon.png. The Spitfin, the starting creature, seen from
-- above as the game shows it, its head filling a rounded square of deep water
-- (glow_deep, a glow_dark rim) so it reads on light and dark taskbars alike:
-- violet flesh lit mint on the left, its gaping maw ringed with great ivory
-- fangs, the acid glow deep in its throat, three violet eyes down each side,
-- paddle pectorals; its body runs off the bottom edge. One bold silhouette and
-- few colours, so it still reads when Windows shrinks it to 16 px.
-- 32x32, one frame.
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
                ".kjjjjjjjjjjcddddddcjjjjjjjjjjk.",
                "kjjjjjjjjcdhhhhhhhhhhdcjjjjjjjjk",
                "kjjjjjjcdhhg00000000gghbbjjjjjjk",
                "kjjjjjchhg000660006600ggfbjjjjjk",
                "kjjjjchgg06606700076066ggfbjjjjk",
                "kjjjchgg0067007000700760gffbjjjk",
                "kjjjchg060070b7bbb7007060ffbjjjk",
                "kjjjcih07007bbccccbb70070hibjjjk",
                "kjjjchf0000bbcddddcbb0000fhbjjjk",
                "kjjjchg0000bbcdeedcbb0000ffbjjjk",
                "kjjjchg007007bccccb700700ffbjjjk",
                "kjjjcihg060670bb7b076060ghibjjjk",
                "kjjjchfgg00660067006600ggfhbjjjk",
                "kjjjchggggg0000660000ggggffbjjjk",
                "kjjjchgggggggggggggggggggffbjjjk",
                "kjjjchihgggggggggggggggghifbjjjk",
                "kjjjjchfggggggggggggggggfhbjjjjk",
                "kjjjjchgggggggggggggggggffbjjjjk",
                "kjcdcjchgggggggggggggggffbjbcbjk",
                "kcdcbjchggggggggggggggfffbjbcbbk",
                "kcbbbjjchgggggggggggggffbjjbbbck",
                "kjcbbjjchggggggggggggfffbjjbbcjk",
                "kjjbjjjjchggggggggggggffbjjjbjjk",
                "kjjjjjjjchgggggfggggfffbjjjjjjjk",
                "kjjjjjjjjchggggggfgggffbjjjjjjjk",
                "kjjjjjjjjchgggfggggfgfbjjjjjjjjk",
                "kjjjjjjjjchggggggggfffbjjjjjjjjk",
                "kjjjjjjjjchggfgggggfffbjjjjjjjjk",
                "kjjjjjjjjchgggggfggfffbjjjjjjjjk",
                ".kjjjjjjjchggggggggfffbjjjjjjjk.",
                "..kkkkkkkchgggggggggggbkkkkkkk..",
            },
        } },
    },
}
