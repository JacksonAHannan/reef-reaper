-- Upgrade card frames, one 9-slice per rarity (16x16 each: 6 px corners,
-- 4 px tiling edges, 4 px tiling centre). Rarity is never colour alone: the
-- corner shape differs (Saint11 UI 9-Slice: corners carry the detail, edges
-- stay simple and tile).
--   common    square corners, double steel rule
--   rare      chamfered corners with a rivet, mint
--   epic      double violet border with diamond studs on the corners
--   keystone  heavy amber border with a star burst on each corner
return {
    frameW = 16, frameH = 16,
    meta = { nineSlice = { left = 6, right = 6, top = 6, bottom = 6 } },
    anims = {
        { name = "common", frames = {
            {
                "5555555555555555",
                "5111111111111115",
                "5133333333333315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5131111111111315",
                "5133333333333315",
                "5111111111111115",
                "5555555555555555",
            },
        } },
        { name = "rare", frames = {
            {
                "...bbbbbbbbbb...",
                "..bccccccccccb..",
                ".bc1111111111cb.",
                "bc111111111111cb",
                "bc11e111111e11cb",
                "bc111111111111cb",
                "bc111111111111cb",
                "bc111111111111cb",
                "bc111111111111cb",
                "bc111111111111cb",
                "bc111111111111cb",
                "bc11e111111e11cb",
                "bc111111111111cb",
                ".bc1111111111cb.",
                "..bccccccccccb..",
                "...bbbbbbbbbb...",
            },
        } },
        { name = "epic", frames = {
            {
                "..i..........i..",
                ".ihg........ghi.",
                "ihggggggggggggfi",
                ".gg1111111111gg.",
                "..g1hhhhhhhh1g..",
                "..g1h111111h1g..",
                "..g1h111111h1g..",
                "..g1h111111h1g..",
                "..g1h111111h1g..",
                "..g1h111111h1g..",
                "..g1h111111h1g..",
                "..g1hhhhhhhh1g..",
                ".gg1111111111gg.",
                "ihggggggggggggfi",
                ".ihg........ghi.",
                "..i..........i..",
            },
        } },
        { name = "keystone", frames = {
            {
                "x..............x",
                ".7w..........w7.",
                ".wwwwwwwwwwwwwv.",
                "..wvvvvvvvvvvu..",
                "..wv11111111vu..",
                "..wv1x1111x1vu..",
                "..wv11111111vu..",
                "..wv11111111vu..",
                "..wv11111111vu..",
                "..wv11111111vu..",
                "..wv1x1111x1vu..",
                "..wv11111111vu..",
                "..wvvvvvvvvvvu..",
                ".wuuuuuuuuuuuuu.",
                ".7w..........w7.",
                "x..............x",
            },
        } },
    },
}
