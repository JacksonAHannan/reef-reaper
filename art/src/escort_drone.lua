-- Escort Drone: helper that orbits the player and fires. Player family:
-- a small satellite (canopy core between two mint panels, cannon nub up).
-- Idle: the core and the cannon light blink together, panels catch the
-- light on the bright frame (light moves, shape stays: Saint11 <1px).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 2, y = 2, w = 5, h = 5 },
    anims = {
        { name = "idle", loop = true, durations = { 320, 180 }, frames = {
            {
                "....e....",
                "....d....",
                "...ede...",
                "ec.d7c.dc",
                "dcedadcdb",
                "cb.dcc.cb",
                "...cbc...",
                "....5....",
                ".........",
            },
            {
                "....7....",
                "....e....",
                "...e7e...",
                "ee.e7d.ec",
                "ddedadcdc",
                "cb.dcc.cb",
                "...cbc...",
                "....5....",
                ".........",
            },
        } },
    },
}
