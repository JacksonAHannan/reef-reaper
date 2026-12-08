-- HUD bar (three-slice: nineSlice with top and bottom 0, so
-- Sprites:drawNineSlice stretches only the middle columns). 12x7, 4 px caps.
--   frame      a hollow bone tube: ivory-lit top, steel underside, a VOID
--              trough with coral_deep corners
--   fill_meat  the growth bar's raw flesh (coral, coral_mid, coral_dark)
--   fill_jaw   the Jaw charge as bone (ivory, haze, steel)
--   fill_health  your health: ember lit pink on top, ember_dark beneath
--   fill_chitin  your chitin layers: mint lit pale on top, mint_dark beneath
-- Draw `frame` at the full width, then a fill over it at the filled width
-- (at least 8 art px, so both of its rounded caps fit). The fill's caps sit
-- inside the trough.
return {
    frameW = 12, frameH = 7,
    meta = { nineSlice = { left = 4, right = 4, top = 0, bottom = 0 } },
    anims = {
        { name = "frame", frames = {
            {
                "..77777777..",
                ".7p000000p5.",
                "7p00000000p5",
                "700000000005",
                "6p00000000p5",
                ".6p000000p5.",
                "..55555555..",
            },
        } },
        { name = "fill_meat", darkEdges = "drawn inside the bar frame", frames = {
            {
                "............",
                "...ssssss...",
                "..srrrrrrs..",
                ".srrrrrrrrr.",
                "..rqqqqqqr..",
                "...qqqqqq...",
                "............",
            },
        } },
        { name = "fill_jaw", frames = {
            {
                "............",
                "...777777...",
                "..76666667..",
                ".6666666666.",
                "..56666665..",
                "...555555...",
                "............",
            },
        } },
        { name = "fill_health", darkEdges = "drawn inside the bar frame", frames = {
            {
                "............",
                "...TTTTTT...",
                "..TSSSSSST..",
                ".TSSSSSSSSS.",
                "..SRRRRRRS..",
                "...RRRRRR...",
                "............",
            },
        } },
        { name = "fill_chitin", frames = {
            {
                "............",
                "...eeeeee...",
                "..edddddde..",
                ".eddddddddd.",
                "..cbbbbbbc..",
                "...bbbbbb...",
                "............",
            },
        } },
    },
}
