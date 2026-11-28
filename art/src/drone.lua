-- Drone ("gnasher"): the basic enemy, a juvenile predator fry that is mostly
-- jaw. Flies in on paths and dives sometimes.
--
-- Top-down, head along the heading (S in formation): a round head that is
-- nearly all mouth, a short body and a forked tail trailing behind. The gape
-- is drawn as the 3/4 view the whole Reef cast uses: ivory teeth on both
-- jaws around a dark gullet (coral_deep), heavier fangs at the jaw corners,
-- hot amber_light eyes under a coral_dark brow so it scowls. Raw-flesh coral
-- body with a coral_light ridge down the spine.
--
-- Shading is overhead (symmetric ridge, darker rim all round), so the 90-degree
-- rotations of the heading frames keep their lighting. SW is symmetric about
-- the SW diagonal; WSW is SSW reflected across it. Teeth alternate along each
-- tilted jaw line in SSW/SW (sampled teeth merged into solid bars).
--
-- Grows up (Stage B) by the jaw: longer corner fangs, more teeth, wider gape.
-- Frame 15x15, pivot at the head centre; contract unchanged.
return {
    frameW = 15, frameH = 15,
    pivot = { 7, 7 },
    hitbox = { x = 3, y = 3, w = 9, h = 9 },
    anims = {
        -- Formation gnash: the gape holds (relaxed), then the jaws snap shut
        -- fast, the body lunging 1 px forward with the fins flared and the
        -- teeth interlocking.
        { name = "idle", loop = true, durations = { 460, 240 }, frames = {
            {
                "....rrr.rrr....",
                ".....rsrsr.....",
                "......rsr......",
                "......rtr......",
                ".....rstsr.....",
                "....rrstsrr....",
                "..r.rsstssr.r..",
                ".rrsqsstssqsrr.",
                ".rsxssstsssxsr.",
                ".rsssssssssssr.",
                ".rs77p7p7p77sr.",
                "..r7ppppppp7r..",
                "..rp7p7p7p7pr..",
                "...rsssssssr...",
                ".....rrrrr.....",
            },
            {
                "...............",
                "....rrr.rrr....",
                ".....rsrsr.....",
                "......rsr......",
                "......rtr......",
                ".....rstsr.....",
                "....rrstsrr....",
                ".r..rsstssr..r.",
                ".rrsqsstssqsrr.",
                ".rsxssstsssxsr.",
                ".rsssssssssssr.",
                ".rs77p7p7p77sr.",
                "..r7p7p7p7p7r..",
                "...rsssssssr...",
                ".....rrrrr.....",
            },
        } },
        -- Flight headings: nose S, SSW, SW, WSW (clockwise from S), jaws wide.
        { name = "flight", headings = { "S", "SSW", "SW", "WSW" }, frames = {
            {
                "....rrr.rrr....",
                ".....rsrsr.....",
                "......rsr......",
                "......rtr......",
                ".....rstsr.....",
                "....rrstsrr....",
                "..r.rsstssr.r..",
                ".rrsqsstssqsrr.",
                ".rsxssstsssxsr.",
                ".rsssssssssssr.",
                ".rs77p7p7p77sr.",
                "..r7ppppppp7r..",
                "..rp7p7p7p7pr..",
                "...rsssssssr...",
                ".....rrrrr.....",
            },
            {
                "........rr.....",
                ".......rsr.rr..",
                "........rssrr..",
                "........rtr....",
                "...r.rrstsr....",
                ".rrsrrsstsr....",
                ".rsxqsstssrr...",
                "rrssssstssr....",
                "rs7sssstssqrr..",
                "rp77p7ssssxsrr.",
                "rp7pppp7ssssr..",
                ".rsp7pppp77sr..",
                "..rssp7pp7sr...",
                "..rrrsss7rr....",
                ".....rrrr......",
            },
            {
                "..........rr...",
                "..........rr...",
                "..........rs...",
                "..rrr.rrrrrssrr",
                ".rrssrsssstrrrr",
                ".rsxqsssstsr...",
                "r77ssssstssr...",
                "rpppssstsssr...",
                "r7pp7stssssr...",
                ".rppppssssr....",
                ".rs7pp7ssqsr...",
                ".rss7pppsxsr...",
                "..rssppp7srr...",
                "...rrr7p7rr....",
                "......rrr......",
            },
            {
                "...............",
                ".....r.........",
                "...rrrr.....rr.",
                "..rsssr.r...rr.",
                ".rs7sxqrrrrrs..",
                ".r77ssssssstsrr",
                "r7ppsssssttrrsr",
                "rspp7stttss..r.",
                "rs7ppsssssr....",
                "rsppp7sssrr....",
                ".rs7ppssqr.....",
                ".rspp7ssxsr....",
                ".rrs777ssr.....",
                "...rppsrrr.....",
                "....rrrr.......",
            },
        } },
    },
}
