-- Escort Drone ("Lumen Remora"): a small symbiote fish that rides with the
-- creature, orbits it and spits its own acid (shot_escort). Player family:
-- a glowing spitter tip, a lit core in a dark translucent body, side fins
-- and a forked tail. Idle: the glow pulses and the fins flap (light and a
-- 1 px fin beat; the silhouette barely changes, Saint11 <1px movement).
-- Same frame, pivot and hitbox as before (contract unchanged).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 2, y = 2, w = 5, h = 5 },
    anims = {
        { name = "idle", loop = true, durations = { 320, 180 }, frames = {
            {
                "....7....",
                "...ede...",
                "..edadc..",
                ".eda7adc.",
                "ee.dad.cc",
                ".e.ddc.c.",
                "...dcd...",
                "..c...c..",
                ".........",
            },
            {
                "....e....",
                "...ede...",
                "..edadc..",
                ".edaeadc.",
                ".e.dad.c.",
                "e..ddc..c",
                "...dcd...",
                "..c...c..",
                ".........",
            },
        } },
    },
}
