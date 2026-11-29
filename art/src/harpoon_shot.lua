-- The Harpoon Eel's thrown harpoon (harpoon_shot): every Eel dash ends by
-- throwing its skull harpoon straight ahead along the dash. Clearly the
-- player's: ivory and bone with mint, no magenta. A heavier harpoon than the
-- sniper's barbed needle: an ivory shaft, a broad bone head (a spade point
-- with a mint glint, two barbs swept back past a notch), the Eel's mint
-- collar on the shaft (as on the lancer's skull harpoon) and a short mint wake
-- breaking into two bubbles behind. Lit on its left flank in every heading.
-- Headings S, SSW, SW, WSW, one frame each; the game turns them in 90-degree
-- steps (Sprites.heading) for the other twelve of sixteen directions. Frame
-- 15x15, pivot on the shaft at the centre; the code sets the hitbox itself
-- (the one here is a centred 5x5).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/harpoon_shot.pxo is the master. Derived
-- with `lovec art/tool --from-pxo=harpoon_shot` (rows copied unchanged; only
-- this header, the pivot, hitbox and heading list added). Never run
-- `--pxo-only` or `--pxo-force` on it.
return {
    frameW = 15, frameH = 15,
    pivot = { 7, 7 },
    hitbox = { x = 5, y = 5, w = 5, h = 5 },
    anims = {
        { name = "fly", headings = { "S", "SSW", "SW", "WSW" }, frames = {
            {
                "...............",
                "......b.b......",
                ".......c.......",
                ".......d.......",
                ".......e.......",
                ".......7.......",
                "......c6c......",
                ".......6.......",
                ".......7.......",
                ".....6.7.5.....",
                ".....7.6.5.....",
                ".....77665.....",
                "......7e5......",
                ".......7.......",
                "...............",
            },
            {
                "...............",
                "........b......",
                ".........cb....",
                ".........d.....",
                "........e......",
                "........7......",
                "......c6c......",
                ".......6.......",
                "....6..7.......",
                "....7.7........",
                "....776.5......",
                "....76655......",
                ".....e5........",
                ".....7.........",
                "...............",
            },
            {
                "...............",
                "...........b...",
                "............c..",
                "...........d.b.",
                "..........e....",
                ".......c.7.....",
                "........6......",
                ".......6.c.....",
                "....6.7........",
                "...7.6.........",
                "...76.5........",
                "...e65.........",
                "..7............",
                "...............",
                "...............",
            },
            {
                "...............",
                "...............",
                "...............",
                "...............",
                "............b..",
                "...........dc..",
                "...76...c7e..b.",
                "...7..766......",
                "..7767..c......",
                ".7e66..........",
                "...5555........",
                "...............",
                "...............",
                "...............",
                "...............",
            },
        } },
    },
}
