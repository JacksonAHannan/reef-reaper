-- Graft: the Spitfin's lantern path (Lantern Glands, grafts.lua; art/QUEUE.md
-- job 13). The Lantern Queen's lantern grown from the crest: a violet stalk
-- leans up and left off the brow (clear of the maw's acid light and the
-- eyes) to a violet glass bulb lit amber, an amber_light core, rays round it.
-- Drawn over the body. Matches the plate and icon graft_spitfin_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle (the sides
--           and top, then the diagonals) and the core flares
--   stage2  Gulping Glands (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left, away from the head.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Glands (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, the stalk coiled. 2 frames: the rift flares and dims
--           and the coil's light turns
-- Glow (<stage>_glow, the .pxo's layer "glow", added over the overlay at
-- the music's glow level): one step of light over the lit parts, hottest at
-- the core (amber over amber_light goes white-hot).
--   stage1  at rest the core and the glass above it; on the flare the whole
--           inside of the bulb and its top glass; the rays
--   stage2  the lit upper jaw, the throat and the shot as it gapes; shut,
--           the upper jaw dims and the shot lights the pouch magenta
--   stage3  the rift white-hot with its amber spill and the rays, then dim;
--           the coil's lit side, trading with the frames
-- Hand-drawn in Pixelorama: art/pxo/graft_spitfin_lantern.pxo (layers body
-- and glow) is the master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 10, frameH = 12,
    pivot = { 9, 11 },
    meta = { graft = "spitfin:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....w.....",
                "..........",
                "...ihh....",
                "..ixxwg...",
                "w.hxwwg.w.",
                "..hwwvg...",
                "...ggg....",
                "....h.....",
                "....h.....",
                ".....h....",
                "......h...",
                ".......h..",
            },
            {
                "..........",
                ".w.....w..",
                "...ihh....",
                "..ixxxg...",
                "..hxxwg...",
                "..hwwvg...",
                "...ggg....",
                ".w..h..w..",
                "....h.....",
                ".....h....",
                "......h...",
                ".......h..",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                "....ihg...",
                "...ixxwg..",
                "..ixxwwvg.",
                "..h7h7fvg.",
                ".....gxvg.",
                ".HI..gwvg.",
                "h7h7h7fvg.",
                ".gffwwvg..",
                "..gggg....",
                ".....h....",
                "......h...",
                ".......h..",
            },
            {
                "....ihg...",
                "...ixxwg..",
                "..ixxwwvg.",
                "..h7h7fvg.",
                ".....gxvg.",
                ".h7h7h7vg.",
                ".gfIHfwg..",
                "..gFFfg...",
                "...ggg....",
                ".....h....",
                "......h...",
                ".......h..",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                ".......x..",
                "......w...",
                "...igv7...",
                "..ifvwxg..",
                "..hvw7vg..",
                "..hw7vfg..",
                "...7vgg...",
                "..x.hg....",
                "....gh....",
                "....hg....",
                ".....gh...",
                "......hg..",
            },
            {
                "..........",
                "......x...",
                "...igv7...",
                "..ifvxwg..",
                "..hvx7vg..",
                "..hx7vfg..",
                "...xvgg...",
                "....gh....",
                "....hg....",
                "....gh....",
                ".....hg...",
                "......gh..",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....v.....",
                "..........",
                "....g.....",
                "...wvu....",
                "v..vu...v.",
                "...u......",
                "..........",
                "..........",
                "..........",
                "..........",
                "..........",
                "..........",
            },
            {
                "..........",
                ".v.....v..",
                "....gg....",
                "...wwv....",
                "...wvu....",
                "...uuu....",
                "..........",
                ".v.....v..",
                "..........",
                "..........",
                "..........",
                "..........",
            },
        } },
        { name = "stage2_glow", loop = true, darkEdges = "the pouch's dim magenta lies on the glass, never on the water", durations = { 300, 200 }, frames = {
            {
                "..........",
                "....wvu...",
                "...wvuu...",
                "..........",
                "......w...",
                ".GH...v...",
                "..........",
                "....uu....",
                "..........",
                "..........",
                "..........",
                "..........",
            },
            {
                "..........",
                "....vu....",
                "...vu.....",
                "..........",
                "..........",
                "..........",
                "..FHGF....",
                "...FF.....",
                "..........",
                "..........",
                "..........",
                "..........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the rays and the coil's lights are single pixels", durations = { 180, 140 }, frames = {
            {
                ".......v..",
                "......v...",
                ".....uw...",
                "....uvw...",
                "...uvw....",
                "...vwu....",
                "...w......",
                "..v.g.....",
                ".....g....",
                "....g.....",
                "......g...",
                "......g...",
            },
            {
                "..........",
                "......v...",
                "......v...",
                ".....vu...",
                "....vv....",
                "...vv.....",
                "...u......",
                ".....g....",
                "....g.....",
                ".....g....",
                ".....g....",
                "..........",
            },
        } },
    },
}
