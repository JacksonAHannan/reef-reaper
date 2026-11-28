-- Jaw tether: the muscular stalk between the creature's maw and the launched
-- inner_jaw. One 3x4 tile, repeated by the game from the maw up to the jaw;
-- the pivot is the bottom-centre pixel, so each tile grows up from its point.
-- The pattern repeats every 4 rows, so stacked tiles join
-- seamlessly. Lit coral_light/coral striations on the left, coral_mid on the
-- right, a violet vein winding through (the Spitfin's vein colour). Every
-- colour passes the edge rule, because the tile's top and bottom rows meet
-- the frame border.
return {
    frameW = 3, frameH = 4,
    pivot = { 1, 3 },
    anims = {
        { name = "tile", frames = {
            {
                "tsr",
                "sgr",
                "tsr",
                "srr",
            },
        } },
    },
}
