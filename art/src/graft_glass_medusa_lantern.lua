-- Graft: the Glass Medusa's lantern path (Queen's Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern grown in the crown of
-- the bell, as on the plate: a violet glass bulb lit amber half sunk in the
-- apex (the crest socket, drawn over), its light leaking amber into the
-- glass below, rays above. The Medusa's crest is inside its hitbox, so the
-- lantern's base covers the hitbox's top two rows (5 px). Matches the plate
-- and icon graft_glass_medusa_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           light in the glass flares
--   stage2  Gulping Lantern (variant a, the Rift Gulper's maw: it swallows
--           shots): the lantern swells into a gulper's head, the lit
--           glass its upper jaw over a long toothed lower jaw and a
--           violet_deep pouch; it gapes left.
--           2 frames: it gapes on a magenta enemy shot, then shuts
--           on it, the shot glowing in the pouch
--   stage3  Rift Lantern (variant b, the gulper's coils: the overcharge
--           lasts): the glass split by a white-hot rift, rays from its
--           ends, its base in the apex a coiled collar. 2 frames:
--           the rift flares and dims and the coil's light turns
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): one step of light over the lit parts, hottest at the
-- core (amber over amber_light goes white-hot).
--   stage1  at rest the core, the glass above it and the light leaking down
--           into the Medusa's glass; on the flare the whole bulb and the
--           leak below it; the rays
--   stage2  the lit upper jaw, the throat and the shot as it gapes; shut,
--           the shot lights the pouch magenta; the leak below
--   stage3  the rift white-hot with its amber spill and the rays, then dim;
--           the coiled collar's lit side, trading with the frames
-- Hand-drawn in Pixelorama: art/pxo/graft_glass_medusa_lantern.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 9, frameH = 8,
    pivot = { 4, 6 },
    meta = { graft = "glass_medusa:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....w....",
                ".w.....w.",
                "...ihh...",
                "..ixxwg..",
                "w.hxxwg.w",
                "..hwwvg..",
                "...gvg...",
                "...uvu...",
            },
            {
                ".........",
                "....w....",
                "...ihh...",
                "..ixxxg..",
                "..hxxwg..",
                "w.hwwvg.w",
                "...gvg...",
                "...vxv...",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 200 }, frames = {
            {
                "...ihhg..",
                "..ixxwvg.",
                "..h7h7fg.",
                ".....gxg.",
                ".HI..gwg.",
                "h7h7h7fg.",
                ".gffwvg..",
                "..guvu...",
            },
            {
                "...ihhg..",
                "..ixxwvg.",
                "..h7h7fg.",
                ".....gxg.",
                ".h7h7h7g.",
                ".gfIHfg..",
                "..gFFwg..",
                "..guvu...",
            },
        } },
        { name = "stage3", loop = true, durations = { 180, 140 }, frames = {
            {
                "......x..",
                ".....w...",
                "...ihv7..",
                "..ifvwxg.",
                "..hvw7vg.",
                "..hw7vfg.",
                "..h7hgh..",
                "..ghghg..",
            },
            {
                ".........",
                ".....x...",
                "...ihv7..",
                "..ifvxwg.",
                "..hvx7vg.",
                "..hx7vfg.",
                "..gxghg..",
                "..hghgh..",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....v....",
                ".v.....v.",
                "....g....",
                "...wvu...",
                "v..vv...v",
                "...u.....",
                "....u....",
                "....u....",
            },
            {
                ".........",
                "....v....",
                "....gg...",
                "...wwv...",
                "...wvu...",
                "v..uuu..v",
                "....u....",
                "...uvu...",
            },
        } },
        { name = "stage2_glow", loop = true, darkEdges = "the pouch's dim magenta lies on the glass, never on the water", durations = { 300, 200 }, frames = {
            {
                "....g....",
                "...wvu...",
                ".........",
                "......w..",
                ".GH...v..",
                ".........",
                "....u....",
                "....u....",
            },
            {
                ".........",
                "...vu....",
                ".........",
                ".........",
                ".........",
                "..FHGF...",
                "...FFu...",
                "....u....",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the rays and the collar's lights are single pixels", durations = { 180, 140 }, frames = {
            {
                "......v..",
                ".....v...",
                ".....uw..",
                "....uvw..",
                "...uvw...",
                "...vwu...",
                "..gw.....",
                "...g.....",
            },
            {
                ".........",
                ".....v...",
                "......v..",
                ".....vu..",
                "....vv...",
                "...vv....",
                "...u.g...",
                "......g..",
            },
        } },
    },
}
