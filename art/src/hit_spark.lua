-- Non-lethal hit (hit_spark): no spark. A small spurt of blood where the glob
-- struck: a splat, droplets thrown out, a puff that thins in the water and
-- drops that sink. Dark reds, one coral pixel for legibility. Timing as
-- before (210 ms).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        { name = "spark", durations = { 30, 40, 60, 80 }, particles = "blood droplets are single pixels", darkEdges = "blood and ink thin into the water at the cloud's edge", frames = {
            {
                ".........",
                ".........",
                ".........",
                "....r....",
                "...rsr...",
                "....rq...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                "...r.....",
                ".....r...",
                "...rrq...",
                "..rqpqr..",
                "...qrq...",
                "....r....",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                "..q...r..",
                "...qpq...",
                "..qpqpq..",
                "...pqp...",
                "..r...q..",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                "...p.p...",
                "..p.pq...",
                "...p.p...",
                ".........",
                "..r...p..",
                ".........",
            },
        } },
    },
}
