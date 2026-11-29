-- Mutation: razor_fins (Razor Fins). A fin runs back down the flank, slanting
-- in with the body, its outer edge serrated with ivory razor teeth; the bite
-- reaches further.
-- Attaches at fin_l (mirrored at fin_r), drawn under the body. stage1 = 1-2
-- stacks, stage2 = 3-4, stage3 = 5.
--   stage1  a short fin with two razor teeth
--   stage2  a longer fin, three teeth down its edge
--   stage3  a long razor fin, four teeth, blood at its tip; the lit tooth
--           runs front to back
-- It hugs the flank: a fin splayed out and down reads as a leg.
-- Hand-drawn (2026-11-28); art/src is the master copy.
return {
    frameW = 6, frameH = 10,
    pivot = { 5, 0 },
    meta = { upgrade = "razor_fins", sockets = { "fin_l" }, layer = "under" },
    anims = {
        { name = "stage1", particles = "blood drops are single pixels", frames = {
            {
                "...ed.",
                "..7edc",
                "...edc",
                "..7dc.",
                "...cc.",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage2", particles = "blood drops are single pixels", frames = {
            {
                "..eed.",
                ".7eddc",
                "..eddc",
                ".7edc.",
                "..edc.",
                "..7dc.",
                "...cc.",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage3", loop = true, durations = { 140, 110, 140 }, particles = "blood drops are single pixels", frames = {
            {
                "..eed.",
                ".7eddc",
                "..eddc",
                ".7edc.",
                "..edc.",
                "..7dc.",
                "...dc.",
                "..7dc.",
                "...sc.",
                "...r..",
            },
            {
                "..eed.",
                ".eeddc",
                "..eddc",
                ".7edc.",
                "..e7c.",
                "..7dc.",
                "...dc.",
                "..7dc.",
                "...sc.",
                "...r..",
            },
            {
                "..eed.",
                ".eeddc",
                "..eddc",
                ".7edc.",
                "..edc.",
                "..7dc.",
                "...7c.",
                "..7dc.",
                "...sc.",
                "...r..",
            },
        } },
    },
}
