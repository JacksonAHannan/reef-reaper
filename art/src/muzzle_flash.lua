-- Spit puff at the maw on every shot (muzzle_flash): no fire. A small acid
-- puff (mint_light, mint) bursts from the maw, opens into bubbles and fades
-- through mint_mid and mint_dark. Round, no star points. Timing as before
-- (130 ms). Pivot (3,4) at the maw.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 4 },
    anims = {
        { name = "flash", durations = { 30, 40, 60 }, particles = "acid bubbles are single pixels", frames = {
            {
                ".......",
                ".......",
                "..ded..",
                ".dedd..",
                "..dcd..",
                "...c...",
                ".......",
            },
            {
                "..e....",
                ".e.e...",
                ".deedc.",
                ".cddc..",
                "..ccb..",
                ".......",
                ".......",
            },
            {
                "...e...",
                ".c...d.",
                "..c.c..",
                ".b.cb..",
                ".......",
                ".......",
                ".......",
            },
        } },
    },
}
