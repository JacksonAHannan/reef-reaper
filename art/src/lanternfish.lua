-- Lanternfish: a Lantern Shoal fish, a tiny schooling lanternfish (they come
-- six to eight at once). Seen from above, facing up (meta.faces): a pointed
-- snout, two big eyes, a fan tail.
--   body   a dark blue-green fish (glow_deep) rimmed glow_dark; its eye and
--          photophore sockets glow_dark at rest (were glow_mid until job 10)
--   light  *_glow (redrawn 2026-12-01, art/QUEUE.md job 10, about 40% of the
--          body): the eyes, the snout tip, two photophore pairs and a flank
--          line down each side, the tail root and fin rays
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
    -- (tentacles: trailing light from its tail and fins, code-drawn like the
    -- jellies' tentacles: the owner, 2026-12-01, "Standardize the lighting and
    -- effects for all enemies")
    meta = { faces = "up", tentacles = { { x = 2, y = 8, n = 4, spacing = 2, ramp = "glow", width = 1 }, { x = 6, y = 8, n = 4, spacing = 2, ramp = "glow", width = 1 } } },
    anims = {
        { name = "idle", loop = true, particles = "the snout tip is a single pixel", durations = { 150, 150, 150 }, frames = {
            {
                "....k....",
                "...kjk...",
                "..kkjkk..",
                "..kjjjk..",
                "..kjjjk..",
                "...kjk...",
                "....k....",
                "...kkk...",
                "..kk.kk..",
            },
            {
                "....k....",
                "...kjk...",
                "..kkjkk..",
                "..kjjjk..",
                "..kjjjk..",
                "...kkk...",
                "...k.....",
                "..kkk....",
                ".kk.kk...",
            },
            {
                "....k....",
                "...kjk...",
                "..kkjkk..",
                "..kjjjk..",
                "..kjjjk..",
                "...kkk...",
                ".....k...",
                "....kkk..",
                "...kk.kk.",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and photophores are single pixels", durations = { 150, 150, 150 }, frames = {
            {
                "....l....",
                ".........",
                "...m.m...",
                "..l...l..",
                "..k...k..",
                "...l.l...",
                "....k....",
                "...k.k...",
                ".........",
            },
            {
                "....l....",
                ".........",
                "...m.m...",
                "..k...k..",
                "..l...l..",
                "...l.l...",
                "...k.....",
                "..k.k....",
                ".........",
            },
            {
                "....l....",
                ".........",
                "...m.m...",
                "..l...l..",
                "..k...k..",
                "...k.k...",
                ".....k...",
                "....k.k..",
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
                "....m....",
                "...k.k...",
                "...n.n...",
                "..m...m..",
                "..l...l..",
                "...m.m...",
                "....l....",
                "...k.k...",
                ".........",
            },
            {
                "....m....",
                "...l.l...",
                "...7.7...",
                "..n...n..",
                "..m...m..",
                "...n.n...",
                "...l.....",
                "..k.k....",
                ".........",
            },
            {
                "....m....",
                "...m.m...",
                "...7.7...",
                "..7...7..",
                "..n...n..",
                "...7.7...",
                ".....m...",
                "....l.l..",
                ".........",
            },
        } },
    },
}
