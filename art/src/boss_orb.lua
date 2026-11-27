-- Boss orb: a large, slow coral orb. Pulses hot-bright-cool so it pulls the
-- eye even in a crowded screen.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 1, y = 1, w = 5, h = 5 },
    anims = {
        { name = "fly", loop = true, durations = { 100, 80, 120 }, frames = {
            {
                "..rsr..",
                ".rstsr.",
                "rst7tsr",
                "st777ts",
                "rst7tsr",
                ".rstsr.",
                "..rsr..",
            },
            {
                "..sts..",
                ".st7ts.",
                "st777ts",
                "t77777t",
                "st777ts",
                ".st7ts.",
                "..sts..",
            },
            {
                "..rrr..",
                ".rsssr.",
                "rsstssr",
                "rst7tsr",
                "rsstssr",
                ".rsssr.",
                "..rrr..",
            },
        } },
    },
}
