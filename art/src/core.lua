-- Core pickup: the meta currency. A violet crystal (violet is reserved for
-- Cores and the epic rarity), faceted light upper-left / dark lower-right.
-- Pulse: the inner light swells to an ivory cross, then settles; the
-- resting frame holds longest.
return {
    frameW = 7, frameH = 7,
    pivot = { 3, 3 },
    hitbox = { x = 1, y = 0, w = 5, h = 7 },
    anims = {
        { name = "pulse", loop = true, durations = { 240, 100, 90, 160 }, frames = {
            {
                "...i...",
                "..iih..",
                ".iihhg.",
                "iihhhgg",
                ".hhhgg.",
                "..hgg..",
                "...g...",
            },
            {
                "...i...",
                "..iih..",
                ".iiihg.",
                "iih7hgg",
                ".hhihg.",
                "..hgg..",
                "...g...",
            },
            {
                "...7...",
                "..i7i..",
                ".ii7ig.",
                "i77777g",
                ".ii7ig.",
                "..h7g..",
                "...g...",
            },
            {
                "...i...",
                "..iih..",
                ".iih7g.",
                "iihhhgg",
                ".hhhgg.",
                "..hgg..",
                "...g...",
            },
        } },
    },
}
