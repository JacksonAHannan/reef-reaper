-- Mothership ("gulper"): crosses the top of the screen and, shot down,
-- drops a meat jackpot. A big gulper-eel-like predator, drawn facing left
-- (moving left); the game mirrors it to fly right. Upper-left light.
--
-- Silhouette, left to right: a huge pouch mouth opened like a "<", its rim
-- lined with ivory needle teeth around a coral_deep gullet; a small
-- amber_light eye at the jaw hinge; a coral_mid body lit along the back; a
-- belly stretched pale (coral_light) over what it already ate, a bone and
-- raw chunks showing through (the jackpot, read as forms with light on top
-- and dark under-edges, not as spots); then a 1 px whip tail.
--
-- Fly loop: a wave runs down the whip and the bioluminescent tip pulses
-- (amber_light, amber, coral_light); the first beat holds a little longer.
-- Frame 24x10, pivot (11,5), hitbox (0,2,22,6): contract unchanged.
return {
    frameW = 24, frameH = 10,
    pivot = { 11, 5 },
    hitbox = { x = 0, y = 2, w = 22, h = 6 },
    anims = {
        { name = "fly", loop = true, durations = { 180, 120, 120 }, frames = {
            {
                "........................",
                "tst.......tttt..........",
                "r7sst...ttsssstt........",
                "7pp7ssttssrrrrsstt......",
                "rpppp7sxrrrrrrrrsst..rr.",
                "rppp7prrrt7ttttrrqrrr..x",
                "7p7rrrqqrs7667rrqr......",
                "rrrrrrrrqrqrs7qqr.......",
                "rrr.....rrttttrr........",
                "..........rrrr..........",
            },
            {
                "........................",
                "tst.......tttt..........",
                "r7sst...ttsssstt........",
                "7pp7ssttssrrrrsstt......",
                "rpppp7sxrrrrrrrrsst.....",
                "rppp7prrrt7ttttrrqrr..rw",
                "7p7rrrqqrs7667rrqr..rr..",
                "rrrrrrrrqrqrs7qqr.......",
                "rrr.....rrttttrr........",
                "..........rrrr..........",
            },
            {
                "........................",
                "tst.......tttt..........",
                "r7sst...ttsssstt........",
                "7pp7ssttssrrrrsstt......",
                "rpppp7sxrrrrrrrrsstr....",
                "rppp7prrrt7ttttrrqr.rr..",
                "7p7rrrqqrs7667rrqr....rt",
                "rrrrrrrrqrqrs7qqr.......",
                "rrr.....rrttttrr........",
                "..........rrrr..........",
            },
        } },
    },
}
