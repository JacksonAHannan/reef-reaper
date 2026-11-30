-- Lanternfish: a Lantern Shoal fish, a tiny schooling lanternfish (they come
-- six to eight at once). Seen from above, facing up (meta.faces): a pointed
-- snout, two big eyes, a fan tail.
--   body   a dark blue-green fish (glow_deep) rimmed glow_dark, with dim
--          glow photophores set in its flank rim (two pairs) and dim eyes
--   light  *_glow: the eyes and a row of photophores down each flank
--   idle   a tail wiggle, 3 frames (150 ms each): centre, left, right; the
--          photophores shimmer between the upper and lower pair
--   bright the flare before the school dives, 3 frames over 0.5 s
--          (160/170/170): the photophores and eyes flare up to ivory
-- Frame 9x9, pivot (4,4), hitbox 2,2 5x5.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/lanternfish.pxo is the master copy. This file
-- is derived from it with `lovec art/tool --from-pxo=lanternfish` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta, timing and the
-- loop/particles flags added). Never run `--pxo-only=lanternfish` or `--pxo-force`.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    hitbox = { x = 2, y = 2, w = 5, h = 5 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the snout tip is a single pixel", durations = { 150, 150, 150 }, frames = {
            {
                "....k....",
                "...kjk...",
                "..kljlk..",
                "..ljjjl..",
                "..kjjjk..",
                "...ljl...",
                "....k....",
                "...kkk...",
                "..kk.kk..",
            },
            {
                "....k....",
                "...kjk...",
                "..kljlk..",
                "..ljjjl..",
                "..kjjjk..",
                "...lkl...",
                "...k.....",
                "..kkk....",
                ".kk.kk...",
            },
            {
                "....k....",
                "...kjk...",
                "..kljlk..",
                "..ljjjl..",
                "..kjjjk..",
                "...lkl...",
                ".....k...",
                "....kkk..",
                "...kk.kk.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and photophores are single pixels", durations = { 150, 150, 150 }, frames = {
            {
                ".........",
                ".........",
                "...m.m...",
                "..l...l..",
                ".........",
                "...k.k...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                "...m.m...",
                "..k...k..",
                ".........",
                "...l.l...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                "...m.m...",
                "..l...l..",
                ".........",
                "...l.l...",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "bright", particles = "the snout tip is a single pixel", durations = { 160, 170, 170 }, frames = {
            {
                "....k....",
                "...kjk...",
                "..kmjmk..",
                "..mjjjm..",
                "..kjjjk..",
                "...mjm...",
                "....k....",
                "...kkk...",
                "..kk.kk..",
            },
            {
                "....k....",
                "...kjk...",
                "..kmjmk..",
                "..mjjjm..",
                "..ljjjl..",
                "...mkm...",
                "...k.....",
                "..kkk....",
                ".kk.kk...",
            },
            {
                "....k....",
                "...kjk...",
                "..kmjmk..",
                "..mjjjm..",
                "..ljjjl..",
                "...mkm...",
                ".....k...",
                "....kkk..",
                "...kk.kk.",
            },
        } },
        { name = "bright_glow", particles = "eyes and photophores are single pixels", durations = { 160, 170, 170 }, frames = {
            {
                ".........",
                ".........",
                "...n.n...",
                "..m...m..",
                ".........",
                "...m.m...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                ".........",
                "...7.7...",
                "..n...n..",
                "..m...m..",
                "...n.n...",
                ".........",
                ".........",
                ".........",
            },
            {
                ".........",
                "....m....",
                "...7.7...",
                "..7...7..",
                "..n...n..",
                "...7.7...",
                "....m....",
                ".........",
                ".........",
            },
        } },
    },
}
