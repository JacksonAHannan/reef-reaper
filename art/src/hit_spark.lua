-- Hit spark (9x9): a player shot striking an enemy that survives. Ivory and
-- amber, sharp angles, no noise: a cross star, a wider star with a hollow
-- centre, then shrapnel flying out and cooling (Saint11 Impact/Explosions).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        { name = "spark", durations = { 30, 40, 60, 80 }, particles = true, frames = {
            {
                ".........",
                "....7....",
                "..x.7.x..",
                "...x7x...",
                ".7777777.",
                "...x7x...",
                "..x.7.x..",
                "....7....",
                ".........",
            },
            {
                "....x....",
                ".w..x..w.",
                "..w...w..",
                ".........",
                "xx.....xx",
                ".........",
                "..w...w..",
                ".w..x..w.",
                "....x....",
            },
            {
                ".v.....w.",
                ".........",
                ".........",
                ".........",
                "w.......v",
                ".........",
                ".........",
                ".........",
                ".w..v..v.",
            },
            {
                ".........",
                "u......u.",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".u.....u.",
                ".........",
            },
        } },
    },
}
