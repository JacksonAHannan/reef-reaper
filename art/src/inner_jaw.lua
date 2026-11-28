-- Inner jaw (the Bomb): a second set of jaws that the creature launches out
-- of its own maw on a muscular stalk, straight up. It devours every fish where
-- it strikes, then snaps back. Built on the moray eel's pharyngeal jaws (a
-- second jaw that shoots out of the throat), as an original design.
--
-- Faces north. It is the creature's inner flesh, not a new animal: gum and
-- flesh in the coral ramp (coral_light lips, coral gums, coral_dark muscle
-- pockets), the Spitfin's violet as veins, ivory hook teeth recurved back into
-- a coral_deep throat. Two real jaws (a far upper jaw and a near lower jaw)
-- around an oval gape, on a ribbed neck that tapers into the 3 px stalk;
-- fleshy and broad, with no tube, no metal and no head of its own.
--
-- Pivot (7,14) is the base centre where the stalk attaches; the bottom rows
-- carry the same columns as the jaw_tether tile, so tiles stacked below
-- continue the stalk. No hitbox: the devour area is the game's.
return {
    frameW = 15, frameH = 15,
    pivot = { 7, 14 },
    anims = {
        -- In flight, jaws gaping: the hooks flare and the gape stretches on
        -- the second beat.
        { name = "strike", loop = true, durations = { 90, 70 }, frames = {
            {
                "...............",
                "....rtttttr....",
                "..rt7r7t7r7tr..",
                ".rt7p7ppp7p7sr.",
                ".t7ppppppppp7r.",
                ".tpp7ppppp7ppr.",
                ".ts7p7p7p7p7sr.",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
            {
                "...7.......7...",
                "..7rtttttttr7..",
                ".rt7r7t7t7r7tr.",
                "rt7p7ppppp7p7sr",
                "t7ppppppppppp7r",
                ".tpp7ppppp7ppr.",
                ".ts7p7p7p7p7sr.",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
        } },
        -- At impact, once: stretch the gape to its limit, slam shut (teeth
        -- interlock, the flesh squashes wide), hold the bite longest while
        -- blood sprays out of the sides, then go slack before the stalk
        -- reels it back. (Slynyrd: hold the hit frame longest.)
        { name = "snap", particles = "blood spray droplets", durations = { 60, 40, 150, 110 }, frames = {
            {
                "..7.........7..",
                ".7rtttttttttr7.",
                "rt7r7t7t7t7r7tr",
                "t7p7ppppppp7p7r",
                "tppppppppppppps",
                "rppp7ppppp7pppr",
                ".tp7p7p7p7p7pr.",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
            {
                "...............",
                "...............",
                "...............",
                "...rrtttttrr...",
                "rrtt7t7t7t7ttrr",
                "tsrp7p7p7p7prst",
                "rtssssqqqsssstr",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
            {
                "...............",
                "...............",
                "r.............r",
                ".r.rrtttttrr.r.",
                "r.tt7t7t7t7tt.r",
                "tsrp7p7p7p7prst",
                ".tssssqqqssss..",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
            {
                "...............",
                "...............",
                "...rrtttttrr...",
                "..rt7r7t7r7tr..",
                ".tsp7ppppp7psr.",
                ".tsrp7p7p7prs..",
                ".rtssqsssqssr..",
                "..tssqqqqqssr..",
                "..tsrgssssrsr..",
                "...tssgssqsr...",
                "....tsrsgsr....",
                ".....tsgsr.....",
                "......tsr......",
                "......sgr......",
                "......tsr......",
            },
        } },
    },
}
