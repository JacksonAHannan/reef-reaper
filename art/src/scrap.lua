-- Scrap pickup: an amber hex nut (rewards are amber) dropped by kills.
-- Spins about its vertical axis: the face narrows 7 -> 5 -> 3 -> 1 px and
-- returns with the light on the other side, so the reflection moves with
-- the angle (Saint11 Metals). The full face holds longest, as a glint beat.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 0, y = 0, w = 7, h = 7 },
    anims = {
        { name = "spin", loop = true, durations = { 150, 70, 60, 50, 60, 70 }, frames = {
            {
                "..xww..",
                ".xwwwv.",
                "xwwuwvu",
                "xwuuuvu",
                "xwwuwvu",
                ".wwvvu.",
                "..vuu..",
            },
            {
                "..xw...",
                ".xwwvu.",
                ".xwuvu.",
                ".xuuvu.",
                ".xwuvu.",
                ".wwvvu.",
                "..vu...",
            },
            {
                "...x...",
                "..xwv..",
                "..xuv..",
                "..xuu..",
                "..xuv..",
                "..wvu..",
                "...u...",
            },
            {
                "...x...",
                "...w...",
                "...w...",
                "...w...",
                "...v...",
                "...v...",
                "...u...",
            },
            {
                "...x...",
                "..vwx..",
                "..vux..",
                "..uux..",
                "..vux..",
                "..uvw..",
                "...u...",
            },
            {
                "...wx..",
                ".uvwwx.",
                ".uvuwx.",
                ".uvuux.",
                ".uvuwx.",
                ".uvvww.",
                "...uv..",
            },
        } },
    },
}
