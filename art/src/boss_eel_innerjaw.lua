-- The eel boss's second jaw, the pharyngeal jaw shot out of the maw (rigged
-- parts, see STYLE.md "Eel boss (rigged parts)"). Hand-drawn in Pixelorama:
-- art/pxo/boss_eel_innerjaw.pxo is the master (layers body and glow); this
-- file is its --from-pxo import, rows unchanged. Points along +x from the
-- pivot (the stalk's root). References: art/REFERENCES.md
-- `boss_eel_innerjaw` (the moray's pharyngeal jaw).
--   body    a thin pale stalk (haze, bone_warm, steel, ribbed) into a dark
--           throat, two fleshy coral jaws gaping, hooked at their tips, with
--           ivory teeth raked into the gape.
--   bite    2 frames, looping: the teeth lit ember, their tips flickering
--           pale.
return {
    frameW = 28, frameH = 14,
    pivot = { 0, 7 },
    meta = { anchors = { bite = { { gape = { 22, 7 } }, { gape = { 22, 7 } } } } },
    anims = {
        { name = "bite", loop = true, durations = { 80, 80 }, frames = {
            {
                "............................",
                "....................sssss...",
                "................ssssqqqqqss.",
                "...............sqqqqqqqqqqqs",
                "...............rqqqqrrrrrrrr",
                "..............6qrrrr7..7...7",
                "66666666666666prp7..7..7....",
                "88858858858858ppp7.7........",
                "55555555555555prr..7..7..7..",
                "..............5qrrrr..7..7.7",
                "...............rqqqqrrrrrrrr",
                "...............rqqqqqqqqqqqr",
                "................rrrrqqqqqrr.",
                "....................rrrrr...",
            },
            {
                "............................",
                "....................sssss...",
                "................ssssqqqqqss.",
                "...............sqqqqqqqqqqqs",
                "...............rqqqqrrrrrrrr",
                "..............6qrrrr7..7...7",
                "66666666666666prp7..7..7....",
                "88858858858858ppp7.7........",
                "55555555555555prr..7..7..7..",
                "..............5qrrrr..7..7.7",
                "...............rqqqqrrrrrrrr",
                "...............rqqqqqqqqqqqr",
                "................rrrrqqqqqrr.",
                "....................rrrrr...",
            },
        } },
        { name = "bite_glow", loop = true, particles = "single-pixel teeth", durations = { 80, 80 }, frames = {
            {
                "............................",
                "............................",
                "............................",
                "............................",
                "............................",
                "....................S..S...S",
                ".................S..S..S....",
                ".................S.S........",
                "...................S..S..S..",
                "......................S..S.S",
                "............................",
                "............................",
                "............................",
                "............................",
            },
            {
                "............................",
                "............................",
                "............................",
                "............................",
                "............................",
                "....................S..S...T",
                ".................S..T..T....",
                ".................T.T........",
                "...................S..T..T..",
                "......................S..S.T",
                "............................",
                "............................",
                "............................",
                "............................",
            },
        } },
    },
}
