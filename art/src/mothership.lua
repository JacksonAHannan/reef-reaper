-- Mothership ("reef barge"): crosses the top of the screen and drops a scrap
-- jackpot. A whale-like carrier seen from above, head left (moving left);
-- mirror it to fly right. Three amber egg sacs ride along its spine (the
-- jackpot): each is a rounded 3x4 form lit from the upper left, with an
-- amber_dark rim and a hard projected shadow (coral_dark) on the coral back,
-- so it reads as a sac sitting on the body rather than a spot painted on it
-- (Saint11 Shading: projected shadow, hard edge). Bioluminescent running
-- lights chase head-to-tail along both flank edges, and a crescent fluke
-- closes the silhouette. Upper-left light. Frame 24x10.
return {
    frameW = 24, frameH = 10,
    pivot = { 11, 5 },
    hitbox = { x = 0, y = 2, w = 22, h = 6 },
    anims = {
        -- Running lights: one lit light per flank walks backwards along the
        -- edge; the step that lands at the head holds a little longer so the
        -- loop has a beat.
        { name = "fly", loop = true, durations = { 180, 120, 120 }, frames = {
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...txtsssrssssrr....tsr.",
                ".tt7txxwssxxwssxxwr.sr..",
                "ttsssxwvssxwvssxwvsrrs..",
                "tsssswvuqswvuqswvuqrrs..",
                ".rs7rruqrrruqrrrurrr.sr.",
                "...rxrrrrrrrrrrrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...trtsssxssssrr....tsr.",
                ".tt7txxwssxxwssxxwr.sr..",
                "ttsssxwvssxwvssxwvsrrs..",
                "tsssswvuqswvuqswvuqrrs..",
                ".rs7rruqrrruqrrrurrr.sr.",
                "...rrrrrrxrrrrrrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
            {
                "........tsr.............",
                ".......ttssr.........tsr",
                "...trtsssrssssxr....tsr.",
                ".tt7txxwssxxwssxxwr.sr..",
                "ttsssxwvssxwvssxwvsrrs..",
                "tsssswvuqswvuqswvuqrrs..",
                ".rs7rruqrrruqrrrurrr.sr.",
                "...rrrrrrrrrrrxrr....srr",
                ".......rrrrr..........rr",
                "........rrr.............",
            },
        } },
    },
}
