-- Plated ("shellback"): 3 HP formation anchor. Never dives; warps in at its
-- slot (shared warp_in effect). Static, so it takes the full upper-left
-- light: each amber plate is bevelled (light top-left edge, dark
-- bottom-right) with amber_dark seams (Saint11 Metals: bevels and lines of
-- light read as hard armour). The pattern evolves the third original grid.
--
-- Damage reads by shape, not only colour: cracks cut the plates, then the
-- left plate and a chunk of the centre plate are gone, exposing the coral
-- body and a hot core.
return {
    frameW = 15, frameH = 13,
    pivot = { 7, 6 },
    hitbox = { x = 1, y = 1, w = 13, h = 11 },
    anims = {
        -- Idle: the head pulls in and the front flippers lift (shorter
        -- frame), then a long rest.
        { name = "idle_intact", loop = true, durations = { 520, 340 }, frames = {
            {
                "...............",
                ".ss..uxxwu..ss.",
                "..xxuxxwwvuwv..",
                ".xwwuxwwwvuwwv.",
                ".xwwuxwwwvuwwv.",
                ".wwwuwwwwvuwvv.",
                ".wwvuwwwvvuvvu.",
                "rs.vuvvvvvuv.sr",
                ".s.uuuuuuuuu.s.",
                ".....rsssr.....",
                ".....sxsxs.....",
                "......rsr......",
                "...............",
            },
            {
                "...............",
                ".ss..uxxwu..ss.",
                "..xxuxxwwvuwv..",
                ".xwwuxwwwvuwwv.",
                ".xwwuxwwwvuwwv.",
                ".wwwuwwwwvuwvv.",
                "rwwvuwwwvvuvvur",
                "sr.vuvvvvvuv.rs",
                "...uuuuuuuuu...",
                ".....rsxsxr....",
                "......rsr......",
                "...............",
                "...............",
            },
        } },
        { name = "idle_cracked", loop = true, durations = { 520, 340 }, frames = {
            {
                "...............",
                ".ss..uxrwu..ss.",
                "...xuxxrwvuwv..",
                "..wwuxrwwvuwrv.",
                ".xwwuxrwwvurwv.",
                ".wwwuwwrwvuwvv.",
                ".wwvuwwwvvuvvu.",
                "rs.vuvvvvvuv.sr",
                ".s.uuuuuuuuu.s.",
                ".....rsssr.....",
                ".....sxsxs.....",
                "......rsr......",
                "...............",
            },
            {
                "...............",
                ".ss..uxrwu..ss.",
                "...xuxxrwvuwv..",
                "..wwuxrwwvuwrv.",
                ".xwwuxrwwvurwv.",
                ".wwwuwwrwvuwvv.",
                "rwwvuwwwvvuvvur",
                "sr.vuvvvvvuv.rs",
                "...uuuuuuuuu...",
                ".....rsxsxr....",
                "......rsr......",
                "...............",
                "...............",
            },
        } },
        { name = "idle_broken", loop = true, durations = { 520, 340 }, frames = {
            {
                "...............",
                ".ss.......u.ss.",
                "..rs.rruwvuwv..",
                ".rsqrsquwvuwwv.",
                ".sqtqsquvvuwuv.",
                ".sq7tqsuuvuuvv.",
                ".rrtqrsuvvuvvu.",
                "rs.rqrrvvvuv.sr",
                ".s.rrruuuuuu.s.",
                ".....rsssr.....",
                ".....txtxt.....",
                "......rsr......",
                "...............",
            },
            {
                "...............",
                ".ss.......u.ss.",
                "..rs.rruwvuwv..",
                ".rsqrsquwvuwwv.",
                ".sqtqsquvvuwuv.",
                ".sqt7qsuuvuuvv.",
                "rrrtqrsuvvuvvur",
                "sr.rqrrvvvuv.rs",
                "...rrruuuuuu...",
                ".....txtxtr....",
                "......rsr......",
                "...............",
                "...............",
            },
        } },
    },
}
