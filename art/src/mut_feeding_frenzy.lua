-- Mutation: feeding_frenzy (Feeding Frenzy). Hooked ivory mandibles grow at
-- the corners of the maw, curling inward across it, bloodied.
-- Attaches at maw, drawn over the body. stage1 = tier I, stage2 = tier II,
-- stage3 = tier III.
--   stage1  a small hook at each corner of the maw
--   stage2  longer mandibles curling in, blood on their tips
--   stage3  tier III (each meat eaten gives tempo): big mandibles holding a
--           torn morsel of meat (coral, as the meat pickup) at the maw, then
--           biting it, gulping it and snapping again, the chomp quickening
--           frame by frame (180, 120, 90, 70 ms) as the tempo builds
-- Low and wide: tall hooks read as horns or ears on the Glass Medusa. The
-- morsel keeps to the row ahead of the maw (the Deepshell's hitbox starts at
-- its mouthparts).
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_feeding_frenzy.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level): bone and blood give no light, so
-- stages 1-2 have none; stage3_glow is the torn morsel's dying light (as the
-- meat chunks' own), lit as it is held, a last spark as it is bitten, gone
-- once gulped.
return {
    frameW = 13, frameH = 4,
    pivot = { 6, 1 },
    meta = { upgrade = "feeding_frenzy", sockets = { "maw" }, layer = "over" },
    anims = {
        { name = "stage1", particles = "blood flecks are single pixels", frames = {
            {
                ".............",
                "...7.....7...",
                "...67...76...",
                ".............",
            },
        } },
        { name = "stage2", loop = true, durations = { 300, 220 }, particles = "blood flecks are single pixels", frames = {
            {
                "..s.......s..",
                "..77.....77..",
                "..6.7...7.6..",
                "...6.....6...",
            },
            {
                "..s.......s..",
                "..77.....77..",
                "..6..7.7..6..",
                "...6.....6...",
            },
        } },
        { name = "stage3", loop = true, particles = "blood flecks and the morsel's bits are single pixels", durations = { 180, 120, 90, 70 }, frames = {
            {
                ".s...tss...s.",
                ".777..r..777.",
                ".6..7...7..6.",
                "..66.....66..",
            },
            {
                ".s....t....s.",
                ".777.....777.",
                ".6...7.7...6.",
                "..66.....66..",
            },
            {
                "s...........s",
                ".777.....777.",
                ".6..s...s..6.",
                "..66.....66..",
            },
            {
                ".s.........s.",
                ".777.....777.",
                ".6...7.7...6.",
                "..66.....66..",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the morsel's last light is a single pixel", durations = { 180, 120, 90, 70 }, frames = {
            {
                "......r......",
                "......r......",
                ".............",
                ".............",
            },
            {
                "......r......",
                ".............",
                ".............",
                ".............",
            },
            {
                ".............",
                ".............",
                ".............",
                ".............",
            },
            {
                ".............",
                ".............",
                ".............",
                ".............",
            },
        } },
    },
}
