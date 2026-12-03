-- The gulper boss's outer jaw bone, from the joint to the tip: the bone that
-- kills in the lash (rigged parts, see STYLE.md "Gulper boss (rigged
-- parts)" and research/gulper-rework.md section 6). Hand-drawn in
-- Pixelorama: art/pxo/boss_gulper_jaw2.pxo is the master (layers body and
-- glow); this file is its --from-pxo import, rows unchanged. References:
-- art/REFERENCES.md `boss_gulper_*`.
-- Drawn along +x: the joint's socket at the pivot (2, 5), the bone 34 px to
-- the tip at (36, 5); the code stretches it (Gulper.T.jaw.bone2 = 34) and
-- squeezes it to 70% when shut, so its teeth are 2 px wide and 4 px apart.
--   body   a bone tapering from 3 px to a 2 px blade and a pale tip: a steel
--          upper edge with haze glints, a slate core, a glow_dark lower
--          edge, and seven tiny recurved teeth (haze, ivory points) along
--          the upper edge.
--   light  *_glow: the pin and the tip at rest.
--   idle   1 frame.
--   tell   2 frames, held on the last: the edge flares magenta, the teeth
--          magenta_light (the wind-up).
--   lit    2 frames, looping (the lash): the whole bone heats ember (the
--          body ember and ember_dark, the glow ember to ember_light), the
--          teeth white-hot.
return {
    frameW = 38, frameH = 10,
    pivot = { 2, 5 },
    meta = { anchors = { idle = { { joint = { 2, 5 }, tip = { 36, 5 } } } } },
    anims = {
        { name = "idle", loop = true, durations = { 600 }, frames = {
            {
                "......................................",
                "......................................",
                ".......7...7...7...7...7...7...7......",
                ".55...66..66..66..66..66..66..66......",
                "56455555565555555655555556555555555...",
                "54g44444444444444444444kkkkkkkkkkkk56.",
                "544kkkkkkkkkkkkkkkkkkkk...............",
                ".kk...................................",
                "......................................",
                "......................................",
            },
        } },
        { name = "tell", loop = false, durations = { 220, 380 }, frames = {
            {
                "......................................",
                "......................................",
                ".......7...7...7...7...7...7...7......",
                ".55...66..66..66..66..66..66..66......",
                "56455555565555555655555556555555555...",
                "54g44444444444444444444kkkkkkkkkkkk56.",
                "544kkkkkkkkkkkkkkkkkkkk...............",
                ".kk...................................",
                "......................................",
                "......................................",
            },
            {
                "......................................",
                "......................................",
                ".......7...7...7...7...7...7...7......",
                ".55...66..66..66..66..66..66..66......",
                "56455555565555555655555556555555555...",
                "54g44444444444444444444kkkkkkkkkkkk56.",
                "544kkkkkkkkkkkkkkkkkkkk...............",
                ".kk...................................",
                "......................................",
                "......................................",
            },
        } },
        { name = "lit", loop = true, durations = { 70, 70 }, frames = {
            {
                "......................................",
                "......................................",
                ".......7...7...7...7...7...7...7......",
                ".SS...TT..TT..TT..TT..TT..TT..TT......",
                "STRSSSSSSTSSSSSSSTSSSSSSSTSSSSSSSSS...",
                "SRgRRRRRRRRRRRRRRRRRRRRSSSSSSSSSSSSST.",
                "SRRSSSSSSSSSSSSSSSSSSSS...............",
                ".SS...................................",
                "......................................",
                "......................................",
            },
            {
                "......................................",
                "......................................",
                ".......7...7...7...7...7...7...7......",
                ".SS...TT..TT..TT..TT..TT..TT..TT......",
                "STRSSSSSSTSSSSSSSTSSSSSSSTSSSSSSSSS...",
                "SRgRRRRRRRRRRRRRRRRRRRRSSSSSSSSSSSSST.",
                "SRRSSSSSSSSSSSSSSSSSSSS...............",
                ".SS...................................",
                "......................................",
                "......................................",
            },
        } },
        { name = "idle_glow", loop = true, particles = "a single-pixel pin", durations = { 600 }, frames = {
            {
                "......................................",
                "......................................",
                "......................................",
                "......................................",
                "......................................",
                "..g................................gg.",
                "......................................",
                "......................................",
                "......................................",
                "......................................",
            },
        } },
        { name = "tell_glow", loop = false, particles = "a single-pixel pin", durations = { 220, 380 }, frames = {
            {
                "......................................",
                "......................................",
                ".......H...H...H...H...H...H...H......",
                ".GG...HH..HH..HH..HH..HH..HH..HH......",
                "G..GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG...",
                "..G................................HH.",
                "......................................",
                "......................................",
                "......................................",
                "......................................",
            },
            {
                "......................................",
                "......................................",
                ".......I...I...I...I...I...I...I......",
                ".HH...II..II..II..II..II..II..II......",
                "H..HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH...",
                "..I................................II.",
                "......................................",
                "......................................",
                "......................................",
                "......................................",
            },
        } },
        { name = "lit_glow", loop = true, particles = "a single-pixel pin", durations = { 70, 70 }, frames = {
            {
                "......................................",
                "......................................",
                ".......T...T...T...T...T...T...T......",
                ".SS...TT..TT..TT..TT..TT..TT..TT......",
                "S..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS...",
                "..T.SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSTT.",
                "....SSSSSSSSSSSSSSSSSSS...............",
                "......................................",
                "......................................",
                "......................................",
            },
            {
                "......................................",
                "......................................",
                ".......S...S...S...S...S...S...S......",
                ".TT...SS..SS..SS..SS..SS..SS..SS......",
                "T..TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT...",
                "..S.SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS.",
                "....SSSSSSSSSSSSSSSSSSS...............",
                "......................................",
                "......................................",
                "......................................",
            },
        } },
    },
}
