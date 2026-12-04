-- The crack in the seabed where a Riftworm will strike up (main.lua
-- fx.drawNewTells, a.state == "rifttell"; it replaces fx.tellCrack), in the
-- pixel style (art/QUEUE.md "Attack effects", the owner 2026-12-04). Hand-drawn
-- in Pixelorama: art/pxo/rift_crack.pxo is the master (layers body and glow);
-- this file is its --from-pxo import, rows unchanged. Reference: the
-- Riftworm's own sediment and burrow (art/src/riftworm.lua).
--   tell    3 frames, looping (100, 80, 110): a jagged seam zigzagging across
--           24 art px (72 px) on rows 2-4, ember along it and amber to
--           amber_light where it is hottest, between an amber_dark upper lip
--           and an ember_dark lower lip, slate and steel crumbs of sediment at
--           its ends, sparks rising above it (rows 0-1). The seam stays put;
--           its hot clusters jump along it frame to frame (never in order) and
--           the sparks move.
--   *_glow  the light (the hot clusters and the sparks), added at
--           fx.light.glow with its baked halo.
-- Pivot (12, 4): the seam at the worm's foot (a.cx, a.cy + a.h / 2), where
-- the old crack sat. Draw it over the column's warning at the warning's edge
-- alpha, as the old crack was.
return {
    frameW = 24, frameH = 6,
    pivot = { 12, 4 },
    anims = {
        { name = "tell", loop = true, darkEdges = "the crack's dark lips and sediment crumbs on the seabed", particles = "sparks and crumbs are single pixels", durations = { 100, 80, 110 }, frames = {
            {
                "...........w.....S......",
                "......S.uu......u.......",
                ".4u.u..uSvuuu.u.wuu..u5.",
                ".uSSvuuvRSwxwuSvRvSuuSS4",
                "RSRRRvwR..vwwvRR.RRSvRRR",
                ".R...RR.....RR.4...RR...",
            },
            {
                "....w...............S...",
                "........uu....S.u.......",
                ".4u.u..uSSuuu.u.vuu..u5.",
                ".uSvwuuSRSvSvuxwRSSuuvS4",
                "RSRRRxvR..vSSwRR.RRvwRRR",
                ".R...RR.....RR.4...RR...",
            },
            {
                "..S...........w.........",
                "........uu......u..S....",
                ".4u.u..uwxuuu.u.vuu..u5.",
                ".uwvSuuvRwwvSuSSRwwuuSv4",
                "RvRRRSSR..SSvSRR.RRvSRRR",
                ".R...RR.....RR.4...RR...",
            },
        } },
        { name = "tell_glow", loop = true, darkEdges = "dim lights fade at their edges", particles = "sparks and hot points are single pixels", durations = { 100, 80, 110 }, frames = {
            {
                "...........w.....S......",
                "......S.................",
                ".........v......w.......",
                "....v..v..wxw..v.v......",
                ".....vw...vwwv......v...",
                "........................",
            },
            {
                "....w...............S...",
                "..............S.........",
                "........SS......v.......",
                "...vw.....v.v.xw.....v..",
                ".....xv......w.....vw...",
                "........................",
            },
            {
                "..S...........w.........",
                "...................S....",
                "........wx......v.......",
                "..wv...v.wwv.....ww...v.",
                ".v..........v......v....",
                "........................",
            },
        } },
    },
}
