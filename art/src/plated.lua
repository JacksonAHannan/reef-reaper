-- Plated ("bonehelm"): 3 HP formation anchor. Never dives; warps in at its
-- slot (shared warp_in effect). A juvenile placoderm-like predator: a raw
-- coral trunk and forked tail behind a heavy helmet of bone plates.
--
-- The armour is bone, drawn with the neutral ramp (ivory lit edge, haze face,
-- steel shadow, slate seams), so it reads as bone rather than shell and never
-- as the old amber shellback. Static, so it takes the full upper-left light:
-- the helmet is bevelled (ivory top-left, steel bottom-right) with an ivory
-- crest down the middle. Seams run from the crest down into the eye sockets,
-- so the helmet scowls; the red eyes sit deep in coral_deep sockets. The
-- jaw is ivory teeth around a dark gullet.
--
-- Damage reads by shape and by flesh: cracked splits the plates along the
-- seams with coral_dark fractures that bleed coral_mid where they meet; broken
-- sheds the whole left cheek plate (a jagged steel edge stays), exposing raw
-- flesh (coral_light, coral, coral_mid, coral_dark), the bare eye and gum.
--
-- Grows up (Stage B) by armour: more plates, a heavier crest, spines.
-- Frame 15x13, pivot (7,6), hitbox (1,1,13,11): contract unchanged.
return {
    frameW = 15, frameH = 13,
    pivot = { 7, 6 },
    hitbox = { x = 1, y = 1, w = 13, h = 11 },
    anims = {
        -- Idle: a long hold with the jaw agape, then a shorter bite: the
        -- teeth clench and the tail fans out.
        { name = "idle_intact", loop = true, durations = { 520, 340 }, frames = {
            {
                "....rrr.rrr....",
                ".....rsrsr.....",
                "...rrstttsrr...",
                "..r6777777665..",
                ".r67646764665r.",
                ".67646676646655",
                "676466676664655",
                "67rp6667666pr55",
                ".67666676666655",
                "..676667666655.",
                "...57p7p7p7p5..",
                "....5ppppppp5..",
                ".....5757575...",
            },
            {
                "...rrr...rrr...",
                "....rsr.rsr....",
                "...rrstttsrr...",
                "..r6777777665..",
                ".r67646764665r.",
                ".67646676646655",
                "676466676664655",
                "67rp6667666pr55",
                ".67666676666655",
                "..676667666655.",
                "...57p7p7p7p5..",
                "....57p7p7p75..",
                ".....5555555...",
            },
        } },
        { name = "idle_cracked", loop = true, durations = { 520, 340 }, frames = {
            {
                "....rrr.rrr....",
                ".....rsrsr.....",
                "...rrstttsrr...",
                "..r677q777665..",
                ".r6764q764q65r.",
                ".676466q664q655",
                "676466r76664r55",
                "67rp6q67666pr55",
                ".6766q6766q6655",
                "..67q6676q6655.",
                "...57p7p7p7p5..",
                "....5ppppppp5..",
                ".....5757575...",
            },
            {
                "...rrr...rrr...",
                "....rsr.rsr....",
                "...rrstttsrr...",
                "..r677q777665..",
                ".r6764q764q65r.",
                ".676466q664q655",
                "676466r76664r55",
                "67rp6q67666pr55",
                ".6766q6766q6655",
                "..67q6676q6655.",
                "...57p7p7p7p5..",
                "....57p7p7p75..",
                ".....5555555...",
            },
        } },
        { name = "idle_broken", loop = true, durations = { 520, 340 }, frames = {
            {
                "....rrr.rrr....",
                ".....rsrsr.....",
                "...rrstttsrr...",
                "..rst57777665..",
                ".rstts5766665r.",
                ".sttqsr56q66655",
                "sttsqrs57666r55",
                "strprsq5666pr55",
                ".rtsqsr57646655",
                "..rssr57666q55.",
                "...r7p7p7p7p5..",
                "....rppppppp5..",
                ".....r757575...",
            },
            {
                "...rrr...rrr...",
                "....rsr.rsr....",
                "...rrstttsrr...",
                "..rst57777665..",
                ".rstts5766665r.",
                ".sttqsr56q66655",
                "sttsqrs57666r55",
                "strprsq5666pr55",
                ".rtsqsr57646655",
                "..rssr57666q55.",
                "...r7p7p7p7p5..",
                "....r7p7p7p75..",
                ".....r555555...",
            },
        } },
    },
}
