-- Focus marker: a small jaw pointing right that bites at the selected card or
-- button. Coral gums, ivory teeth. Pivot (10,4) is the jaw's tip: put it
-- just left of the target and mirror it to point left. `point` loops: the
-- jaw hangs open, closes halfway and snaps shut, then opens again.
return {
    frameW = 11, frameH = 9,
    pivot = { 10, 4 },
    anims = {
        { name = "point", loop = true, durations = { 260, 80, 140 }, particles = "tooth tips are single pixels", frames = {
            {
                "...rrrrrr..",
                ".rrsssssst.",
                "rss7.7.7.7.",
                "rs.........",
                "rr.........",
                "rs.........",
                "rss7.7.7.7.",
                ".rrsssssst.",
                "...rrrrrr..",
            },
            {
                "...........",
                "...rrrrrr..",
                ".rrsssssst.",
                "rss7.7.7.7.",
                "rr.........",
                "rss7.7.7.7.",
                ".rrsssssst.",
                "...rrrrrr..",
                "...........",
            },
            {
                "...........",
                "...........",
                "...rrrrrr..",
                ".rrsssssst.",
                "rss7r7r7r7.",
                ".rrsssssst.",
                "...rrrrrr..",
                "...........",
                "...........",
            },
        } },
    },
}
