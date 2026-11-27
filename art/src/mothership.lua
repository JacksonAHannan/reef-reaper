-- Mothership ("reef barge"): crosses the top of the screen and drops a scrap
-- jackpot. A whale-like carrier seen from above, head left (moving left);
-- mirror it to fly right. Three amber cargo pods ride on its back (the
-- jackpot), bioluminescent running lights chase head-to-tail along both
-- flanks, and a crescent fluke closes the silhouette. Upper-left light.
-- Frame 24x10.
return {
    frameW = 24, frameH = 10,
    pivot = { 11, 5 },
    hitbox = { x = 0, y = 2, w = 22, h = 6 },
    anims = {
        -- Running lights: one lit light per group walks backwards along the
        -- flank; the step that lands on the head holds a little longer so
        -- the loop has a beat.
        { name = "fly", loop = true, durations = { 180, 120, 120 }, frames = {
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...ttttssssssssr....tsr.",
                ".tt7tsxsqsrssqssssr.sr..",
                "ttssssxwssxwssxwsssrrs..",
                "tssssswvsswvsswvsssrrs..",
                ".rs7rrxrrqrrrqrrrrrr.sr.",
                "...rrrrrrrrrrrrrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...ttttssssssssr....tsr.",
                ".tt7tsqsxsrssqssssr.sr..",
                "ttssssxwssxwssxwsssrrs..",
                "tssssswvsswvsswvsssrrs..",
                ".rs7rrqrrxrrrqrrrrrr.sr.",
                "...rrrrrrrrrrrrrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...ttttssssssssr....tsr.",
                ".tt7tsqsqsrssxssssr.sr..",
                "ttssssxwssxwssxwsssrrs..",
                "tssssswvsswvsswvsssrrs..",
                ".rs7rrqrrqrrrxrrrrrr.sr.",
                "...rrrrrrrrrrrrrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
        } },
    },
}
