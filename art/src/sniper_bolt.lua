-- The lanternmaw's shot (sniper_bolt): a barbed bone needle, not a fire bolt.
-- Ivory tip, haze shaft, a steel base with two barbs, and a short coral_mid
-- blood trail behind it. Headings S, SSW, SW, WSW (rotate in 90-degree steps
-- for the rest); WSW is SSW reflected across the SW diagonal and SW is
-- symmetric about it. Same frame, pivot and hitbox.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 3, y = 3, w = 3, h = 3 },
    anims = {
        { name = "fly", headings = { "S", "SSW", "SW", "WSW" }, frames = {
            {
                ".........",
                "....r....",
                "....r....",
                "...656...",
                "....6....",
                "....7....",
                "....7....",
                "....7....",
                ".........",
            },
            {
                ".........",
                ".....r...",
                ".....r...",
                "...656...",
                "....6....",
                "....7....",
                "...7.....",
                "...7.....",
                ".........",
            },
            {
                ".........",
                ".......r.",
                "....6.r..",
                ".....5...",
                "....6.6..",
                "...7.....",
                "..7......",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                ".........",
                ".....6rr.",
                "...765...",
                ".77..6...",
                ".........",
                ".........",
                ".........",
            },
        } },
    },
}
