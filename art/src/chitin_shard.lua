-- Chitin shard pickup: the rare drop that restores one chitin layer (the
-- shield). A hard, glossy plate broken off a carapace: the creature's own
-- mint (it is armour for the player, never enemy coral and never the violet
-- Core crystal), domed and bevelled with a lit mint_light rim on the upper
-- left and its thickness showing in mint_mid and mint_dark on the lower
-- right, plus a chipped corner. The outline never uses mint_dark, which is
-- the Shallows water colour.
--
-- Pulse: an ivory glint sweeps down across the dome and the rim flares at
-- the peak, then a long rest: it reads as a prize. The game adds its own
-- soft mint ring around it.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 1, y = 1, w = 7, h = 7 },
    anims = {
        { name = "pulse", loop = true, durations = { 220, 80, 120, 260 }, frames = {
            {
                "..eeeee..",
                ".e77ddde.",
                "e7dddddce",
                "e7ddddcbc",
                "eddddcbe.",
                "edddcce..",
                ".edccdc..",
                "..ecbc...",
                "...ec....",
            },
            {
                "..eeeee..",
                ".eddddde.",
                "edd77ddce",
                "ed77ddcbc",
                "ed7ddcbe.",
                "edddcce..",
                ".edccdc..",
                "..ecbc...",
                "...ec....",
            },
            {
                "..7e7e7..",
                ".7ddddd7.",
                "7ddddddc7",
                "eddd77cbc",
                "7dd77cbe.",
                "edd7cce..",
                ".edccdc..",
                "..ecbc...",
                "...ec....",
            },
            {
                "..eeeee..",
                ".e7dddde.",
                "e7dddddce",
                "edddddcbc",
                "eddddcbe.",
                "edddcce..",
                ".edccdc..",
                "..ecbc...",
                "...ec....",
            },
        } },
    },
}
