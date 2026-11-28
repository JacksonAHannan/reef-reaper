-- Sniper ("lanternmaw"): formation anchor. Warps in (shared warp_in),
-- charges a visible telegraph, then fires an aimed bolt. A juvenile
-- angler-type predator in the 3/4 front view: a lumpy coral_dark head, tiny
-- amber_light eyes, a jowly underslung jaw full of long crooked ivory fangs,
-- and an illicium curling from the forehead to a lure that hangs in front of
-- the dark gullet. Static, upper-left light.
--
-- The lure is a 4x4 bead with cut corners (a 3x3 bead reads as a sparkle at
-- 3x) centred on (7.5, 7.5): the hitbox centre, where the game spawns the
-- bolt, so the shot leaves from the lure. The stalk stays inside the head's
-- outline: drawn out of it, it read as a bomb fuse or a bag handle.
--
-- Telegraph: the lure heats amber -> amber_light -> ivory over four frames
-- that get shorter (tension builds), the eyes kindle on the third, and on
-- the last the lower jaw pulls in a pixel (anticipation squashes opposite to
-- the action). Recoil: the jaw snaps shut over a blazing lure, kicked up a
-- pixel, then a longer settle with the jaw agape and the lure spent.
--
-- Grows up (Stage B) by the lure: a longer stalk and a bigger bead, more fangs.
-- Frame 15x15, pivot (7,7); contract unchanged.
return {
    frameW = 15, frameH = 15,
    pivot = { 7, 7 },
    hitbox = { x = 3, y = 3, w = 9, h = 9 },
    anims = {
        -- Breathing: the lure swells and the stalk sways.
        { name = "idle", loop = true, durations = { 600, 420 }, frames = {
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrsxqtqqqxqrr.",
                ".rsqqqqxwqqqqr.",
                ".rsqrsx7wvrsqr.",
                "rs7p7pwwvu7p7qr",
                "rq77pppvupp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrsxqstqqxqrr.",
                ".rsqqqqxxqqqqr.",
                ".rsqrsx7xwrsqr.",
                "rs7p7pwxwv7p7qr",
                "rq77pppwvpp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
        } },
        { name = "charge", durations = { 260, 220, 160, 120 }, frames = {
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrsxqtqqqxqrr.",
                ".rsqqqqxxqqqqr.",
                ".rsqrsx7xwrsqr.",
                "rs7p7pxxwv7p7qr",
                "rq77pppwvpp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrsxqtqqqxqrr.",
                ".rsqqqqx7qqqqr.",
                ".rsqrs7x77rsqr.",
                "rs7p7p777x7p7qr",
                "rq77pppxwpp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrstqtqqqtqrr.",
                ".rsqqqq77qqqqr.",
                ".rsqrs7777rsqr.",
                "rs7p7p77777p7qr",
                "rq77ppp77pp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrstqtqqqtqrr.",
                ".rsqqqq77qqqqr.",
                ".rsqrs7777rsqr.",
                "rs7p7p77777p7qr",
                "rq77p7p777p77pr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
                "...............",
            },
        } },
        -- Fire: one fast snap frame, then a longer settle.
        { name = "recoil", durations = { 60, 180 }, frames = {
            {
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrstqtqqqtqrr.",
                ".rsqqqq77qqqqr.",
                ".rsqrs7777rsqr.",
                "rq7p7p7p7p7p7qr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
                "...............",
                "...............",
                "...............",
            },
            {
                "...............",
                "......rrr......",
                "....rrsssrr....",
                "...rstqqqqqr...",
                "..rstqtqqqqqr..",
                ".rrsxqtqqqxqrr.",
                ".rsqqqqvuqqqqr.",
                ".rsqrsvwuqrsqr.",
                "rs7p7pvuuq7p7qr",
                "rq77pppuqpp77pr",
                "rqp7p7ppp7p7ppr",
                ".rqsrrrrrrrsqr.",
                "..rqqqqqqqqqr..",
                "...rrrrrrrrr...",
                "...............",
            },
        } },
    },
}
