-- Mutation: lantern_bulb (Lantern Bulb). Violet glass bulbs, lit amber, hang
-- off the tail on flesh stalks: the nest the circling lures come from.
-- Attaches at tail, drawn under the body. stage1 = tier I, stage2 = tier II,
-- stage3 = tier III.
--   stage1  one bulb on a short stalk
--   stage2  a second, smaller bulb on its own stalk, off to one side
--           (a mirrored pair reads as legs)
--   stage3  tier III (a fish a lure kills bursts into a spore): the two
--           bulbs flickering, and below the big one a spore pod (acid,
--           amber_light spores) on a flesh stalk that ripens, bursts into
--           spores and buds again
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_lantern_bulb.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level):
--   stage1-2  the bulb's core white-hot, its amber a step up round it; the
--             small bulb's light
--   stage3    the bulbs at rest and the ripening pod's core; then the flare,
--             both bulbs whole and their glass lit violet, the ripe pod and
--             its spores; the burst's spores flying; the new bud
return {
    frameW = 8, frameH = 10,
    pivot = { 3, 0 },
    meta = { upgrade = "lantern_bulb", sockets = { "tail" }, layer = "under" },
    anims = {
        { name = "stage1", frames = {
            {
                "...s....",
                "...r....",
                "..hih...",
                ".hwxwg..",
                ".hwwvg..",
                "..ggg...",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage2", frames = {
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "......g.",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage3", loop = true, particles = "the burst's spores are single pixels", durations = { 260, 140, 120, 220 }, frames = {
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "...r..g.",
                "..CxB...",
                ".CBBA...",
                "..BA....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hxxwgr.",
                ".hwwvghi",
                "..ggg.xg",
                "...r..g.",
                "..xCx...",
                ".CCxB...",
                "..BA....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwxvghi",
                "..ggg.wg",
                ".x.r..g.",
                "..A.A...",
                "x.BAA.x.",
                "..x.....",
            },
            {
                "...s....",
                "...rr...",
                "..hihr..",
                ".hwxwgr.",
                ".hwwvghi",
                "..ggg.wg",
                "...r..g.",
                "...B....",
                "..BA....",
                "........",
            },
        } },
        { name = "stage1_glow", frames = {
            {
                "........",
                "........",
                "........",
                "..uwu...",
                "..uu....",
                "........",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage2_glow", particles = "the small bulb's light is a single pixel", frames = {
            {
                "........",
                "........",
                "........",
                "..uwu...",
                "..uu....",
                "......u.",
                "........",
                "........",
                "........",
                "........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the small bulb's light, the burst's spores and the bud are single lights", durations = { 260, 140, 120, 220 }, frames = {
            {
                "........",
                "........",
                "........",
                "..uwu...",
                "..uu....",
                "......u.",
                "........",
                "...u....",
                "..AA....",
                "........",
            },
            {
                "........",
                "........",
                "..g.g...",
                ".gwwug..",
                ".guuugg.",
                "......w.",
                "........",
                "..uAu...",
                ".AAuA...",
                "..A.....",
            },
            {
                "........",
                "........",
                "........",
                "..uwu...",
                "..uw....",
                "......u.",
                ".v......",
                "........",
                "v.A...v.",
                "..v.....",
            },
            {
                "........",
                "........",
                "........",
                "..uwu...",
                "..uu....",
                "......u.",
                "........",
                "...A....",
                "........",
                "........",
            },
        } },
    },
}
