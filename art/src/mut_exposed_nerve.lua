-- Mutation: exposed_nerve (Exposed Nerve). A tear in the skin of the head
-- bares a glowing nerve knot that twitches and sparks.
-- Attaches at crest, drawn over the body. stage1 = 1-2 stacks, stage2 = 3-4,
-- stage3 = 5.
--   stage1  a torn patch with the nerve knot showing
--   stage2  nerve fibres crawl out over the skin, sparking
--   stage3  the knot blazes and arcs crackle off the fibres
-- Kept low and knotted: tall branches read as antlers.
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 9, frameH = 6,
    pivot = { 4, 4 },
    meta = { upgrade = "exposed_nerve", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", particles = "sparks are single pixels", frames = {
            {
                ".........",
                ".........",
                ".........",
                "...rsr...",
                "..re7er..",
                "...rsr...",
            },
        } },
        { name = "stage2", loop = true, durations = { 260, 120 }, particles = "sparks are single pixels", frames = {
            {
                ".........",
                ".........",
                "..e...e..",
                ".d.rsr.d.",
                ".dre7erd.",
                "...rsr...",
            },
            {
                ".........",
                "..7......",
                "..e...e..",
                ".d.rsr.d.",
                ".dre7erd.",
                "...rsr...",
            },
        } },
        { name = "stage3", loop = true, durations = { 160, 90 }, particles = "sparks are single pixels", frames = {
            {
                ".7.....e.",
                "..e...e..",
                ".d.rsr.d.",
                "edre7erde",
                ".dre7erd.",
                "...rsr...",
            },
            {
                "...7.....",
                "e.e...e.7",
                ".d.rsr.d.",
                "edr777rde",
                ".dre7erd.",
                "...rsr...",
            },
        } },
    },
}
