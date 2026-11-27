-- Sniper bolt: the aimed shot. Amber and ivory so it stands apart from the
-- coral pellets; elongated along travel with the hottest pixel leading and
-- a dark trailing tip. Aimed in any direction, so it uses the same 4-heading
-- scheme as the flyers (rotate by 90-degree steps for the other 12).
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 3, y = 3, w = 3, h = 3 },
    anims = {
        { name = "fly", headings = { "S", "SSW", "SW", "WSW" }, frames = {
            {
                ".........",
                "....u....",
                "....v....",
                "...vwv...",
                "...wxw...",
                "...x7x...",
                "...x7x...",
                "....7....",
                ".........",
            },
            {
                ".........",
                ".....u...",
                ".....v...",
                "....wv...",
                "...xxw...",
                "...x7x...",
                "..x7x....",
                "...7.....",
                ".........",
            },
            {
                ".........",
                ".......u.",
                "......v..",
                "....ww...",
                "...xxw...",
                "..x7x....",
                "..7x.....",
                ".7.......",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                "...xwvvu.",
                "..x7xw...",
                ".77xx....",
                "..x......",
                ".........",
                ".........",
            },
        } },
    },
}
