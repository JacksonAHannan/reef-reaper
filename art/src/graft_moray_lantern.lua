-- Graft: the Moray's lantern path (Lantern Jaw, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's lantern on a stem swept back from the neck,
-- as on the plate: the stem runs from the crest under the body (drawn
-- under) and out of the left flank, curving back to a violet glass bulb lit
-- amber hanging beside the neck, rays round it. Matches the plate and icon
-- graft_moray_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           core flares
--   stage2  Gulping Jaw (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left, out from the flank.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Jaw (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stem coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
-- The frame grew two columns on the left for the gulper's jaw (pivot 11,0
-- became 13,0; stage1 sits where it did).
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): one step of light over the lit parts, hottest at the
-- core (amber over amber_light goes white-hot).
--   stage1  at rest the core and the glass above it; on the flare the whole
--           inside of the bulb and its top glass; the rays
--   stage2  the lit upper jaw, the throat and the shot as it gapes; shut,
--           the upper jaw dims and the shot lights the pouch magenta
--   stage3  the rift white-hot with its amber spill and the rays, then dim;
--           the coil's lit side, trading with the frames
-- Hand-drawn in Pixelorama: art/pxo/graft_moray_lantern.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 14, frameH = 12,
    pivot = { 13, 0 },
    meta = { graft = "moray:lantern", sockets = { "crest" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                ".........ggggg",
                "........g.....",
                ".......h......",
                "......h.......",
                "..w..h........",
                "....ihh.......",
                "...ixxwg......",
                "...hxwwg......",
                "...hwwvg......",
                "....ggg.......",
                "..............",
                ".....w........",
            },
            {
                ".........ggggg",
                "........g.....",
                ".......h......",
                "......h.......",
                ".....h..w.....",
                "....ihh.......",
                "...ixxxg......",
                "...hxxwg......",
                "...hwwvg......",
                "....ggg.......",
                "..w...........",
                "..............",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                ".........ggggg",
                "........g.....",
                ".......h......",
                "....ihgh......",
                "...ixxwg......",
                "..ixxwvg......",
                "..h7h7fg......",
                ".....gxg......",
                ".HI..gwg......",
                "h7h7h7fg......",
                ".gffwvg.......",
                "..gggg........",
            },
            {
                ".........ggggg",
                "........g.....",
                ".......h......",
                "....ihgh......",
                "...ixxwg......",
                "..ixxwvg......",
                "..h7h7fg......",
                ".....gxg......",
                ".h7h7h7g......",
                ".gfIHfg.......",
                "..gFFg........",
                "...gg.........",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                ".........ggggg",
                "........hg....",
                ".......gh.....",
                "......hg......",
                "....x7gh......",
                "..ihv7g.......",
                ".ifvwxg.......",
                ".hvw7vg.......",
                ".hw7vfg.......",
                "..7vgg........",
                ".x............",
                "..............",
            },
            {
                ".........ggggg",
                "........gh....",
                ".......hg.....",
                "......gh......",
                ".....xhg......",
                "..ihvxg.......",
                ".ifvxwg.......",
                ".hvx7vg.......",
                ".hwxvfg.......",
                "..xvgg........",
                "..............",
                "..............",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "..............",
                "..............",
                "..............",
                "..............",
                "..v...........",
                ".....g........",
                "....wvu.......",
                "....vu........",
                "....u.........",
                "..............",
                "..............",
                ".....v........",
            },
            {
                "..............",
                "..............",
                "..............",
                "..............",
                "........v.....",
                ".....gg.......",
                "....wwv.......",
                "....wvu.......",
                "....uuu.......",
                "..............",
                "..v...........",
                "..............",
            },
        } },
        { name = "stage2_glow", loop = true, darkEdges = "the pouch's dim magenta lies on the glass, never on the water", durations = { 300, 200 }, frames = {
            {
                "..............",
                "..............",
                "..............",
                "..............",
                "....wvu.......",
                "...wvu........",
                "..............",
                "......w.......",
                ".GH...v.......",
                "..............",
                "....uu........",
                "..............",
            },
            {
                "..............",
                "..............",
                "..............",
                "..............",
                "....vu........",
                "...vu.........",
                "..............",
                "..............",
                "..............",
                "..FHGF........",
                "...FF.........",
                "..............",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the rays and the coil's lights are single pixels", durations = { 180, 140 }, frames = {
            {
                "..............",
                "........g.....",
                "........g.....",
                "......g.......",
                "....vw.g......",
                "....uw........",
                "...uvw........",
                "..uvwu........",
                "..vwu.........",
                "..wu..........",
                ".v............",
                "..............",
            },
            {
                "..............",
                ".........g....",
                ".......g......",
                ".......g......",
                ".....vg.......",
                ".....v........",
                "....vu........",
                "...vv.........",
                "...u..........",
                "..u...........",
                "..............",
                "..............",
            },
        } },
    },
}
