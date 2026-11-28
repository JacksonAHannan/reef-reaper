-- Diver ("lancer"): dives often, with a visible wind-up first. A juvenile
-- needle-jawed hunter (barracuda and viperfish energy): a slim amber torpedo
-- with blade-like swept pectorals, a forked tail, red eyes and a long beak
-- whose needle teeth jut out past the lips even when it is shut.
--
-- Darker than the other amber things on screen: amber_dark rims and
-- amber_mid flanks, with amber/amber_light only on the spine ridge. The jaw
-- reads in the 3/4 view the Reef cast shares: open, it is a dark gullet
-- (coral_deep) lined on both sides by ivory fangs.
--
-- Shading is overhead (symmetric ridge, darker rim), so the heading frames
-- survive 90-degree rotation. SW is symmetric about the SW diagonal; WSW is
-- SSW reflected across it.
--
-- Grows up (Stage B) by the beak: longer, with more and longer needle teeth.
-- Frame 15x15, pivot on the ridge; contract unchanged.
return {
    frameW = 15, frameH = 15,
    pivot = { 7, 7 },
    hitbox = { x = 3, y = 3, w = 9, h = 9 },
    anims = {
        -- Formation: a slow fin beat with the beak shut. The downstroke is
        -- shorter than the glide (uneven hold).
        { name = "idle", loop = true, durations = { 380, 220 }, frames = {
            {
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......vwv......",
                "......uxu......",
                ".....uvxvu.....",
                ".....vwxwv.....",
                ".u..uvwxwvu..u.",
                ".uv.vwwxwwv.vu.",
                "..uvvwwxwwvvu..",
                "...uvrwxwrvu...",
                "....uvwxwvu....",
                ".....7vxv7.....",
                "......vxv......",
                ".....7uxu7.....",
                "......7v7......",
            },
            {
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......vwv......",
                "......uxu......",
                ".....uvxvu.....",
                ".....vwxwv.....",
                "....uvwxwvu....",
                ".u..vwwxwwv..u.",
                ".uvvvwwxwwvvvu.",
                "..uuvrwxwrvuu..",
                "....uvwxwvu....",
                ".....7vxv7.....",
                "......vxv......",
                ".....7uxu7.....",
                "......7v7......",
            },
        } },
        -- Wind-up: the jaw gapes before the lunge. Gather (pulls back 1 px,
        -- the beak parts, the eyes kindle), hold the squash longest with the
        -- maw gaping wide so the player can read it, then a short stretch
        -- frame with the jaw still open just before the swoop. (Cooper: enemy
        -- telegraphs want long anticipation; Saint11: prepare opposite to
        -- the action.)
        { name = "windup", durations = { 100, 240, 60 }, frames = {
            {
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......uxu......",
                ".....uvxvu.....",
                ".....vwxwv.....",
                ".u..uvwxwvu..u.",
                ".uv.vwwxwwv.vu.",
                "..uvvwwxwwvvu..",
                "...uvswxwsvu...",
                "....uvwxwvu....",
                ".....uvpvu.....",
                ".....7upu7.....",
                "......7p7......",
                "......u7u......",
                "...............",
            },
            {
                "...............",
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......uxu......",
                ".u...uvxvu...u.",
                ".uv.uvwxwvu.vu.",
                "..uvvwwxwwvvu..",
                "..uvvwwxwwvvu..",
                "..uvvtwxwtvvu..",
                "...uvwwxwwvu...",
                "...u7ppppp7u...",
                "...u7p7p7p7u...",
                "....u7ppp7u....",
                ".....u7p7u.....",
                "......uuu......",
            },
            {
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......uxu......",
                "......uxu......",
                ".....uvxvu.....",
                ".....vwxwv.....",
                "....uvwxwvu....",
                ".u.uvwwxwwvu.u.",
                ".uvvvtwxwtvvvu.",
                "..uuvwwxwwvuu..",
                "....u7ppp7u....",
                ".....7ppp7.....",
                ".....u7p7u.....",
                "......7p7......",
                "......u7u......",
            },
        } },
        -- Flight headings: the lunge, jaws open and fins swept. S, SSW, SW, WSW.
        { name = "flight", headings = { "S", "SSW", "SW", "WSW" }, frames = {
            {
                "....uvv.vvu....",
                ".....uvuvu.....",
                "......vwv......",
                "......uxu......",
                ".....uvxvu.....",
                ".....vwxwv.....",
                "....uvwxwvu....",
                ".u.uvwwxwwvu.u.",
                ".uvvvrwxwrvvvu.",
                "..uuvwwxwwvuu..",
                "....u7ppp7u....",
                ".....7ppp7.....",
                ".....u7p7u.....",
                "......7p7......",
                "......u7u......",
            },
            {
                "........uv.....",
                ".......uvu.vv..",
                "........vwvuu..",
                "........uxv....",
                "......vvxvu....",
                ".u.uuuvwxvu....",
                ".uvvvwwxwwv....",
                "..uuvrwxwvu....",
                "...vwwwxwwv....",
                "...u7pxwrvvuu..",
                "....7pppwvuvu..",
                "...u7pp77u.u...",
                "....7p7u.......",
                "...u7p7........",
                ".....u.........",
            },
            {
                "..........u....",
                "..........vv...",
                "..........uv...",
                "...u....uuvvvv.",
                "..uvuuuvvvxvuvu",
                "..uvvvvwwxvu...",
                "..uvvrwwxwvu...",
                "...uwwwxwwv....",
                "...u7wxwwvu....",
                "..u7ppwwrvu....",
                "..7ppp7wvvu....",
                "..upp7uuvvvu...",
                "..7u7u..uuu....",
                "...............",
                "...............",
            },
            {
                "...............",
                "...............",
                "....uu......uv.",
                "...uvu......uv.",
                "....uvvuvuuvv..",
                "...uvvwvwvvxwuv",
                "...7wrwwwxxuvvu",
                "..u7pwxxxwv..u.",
                ".77ppxwwwvv....",
                "upppppwrwu.....",
                ".77777wvvu.....",
                ".u.u.uvuvu.....",
                ".......uv......",
                "........uu.....",
                "...............",
            },
        } },
    },
}
