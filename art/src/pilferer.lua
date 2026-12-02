-- Pilferer: the meat thief (attackers.lua). When meat lies in the water, one
-- swims in to the thickest of it, grabs up to six pieces and flees up and
-- out: kill it and the meat comes back doubled. A firefly squid (Watasenia
-- scintillans: a small squid strewn with photophores, three big lights on
-- its arm tips), facing up (meta.faces), arms first, so the code turns it
-- to its heading as it darts in and flees; it has no flight animation, so
-- it swims in its idle.
--   body   a dark mantle (glow_deep) in a glow_dark rim with a dark red core
--          (coral_dark, ember_dark), fins either side of the mantle, panel
--          eyes, the arms bunched forward in a cone (coral_dark flesh)
--   light  *_glow (the jellies' bar, about 38% of the body): the arm-tip
--          lights blazing glow_light, photophore dots strewn over the
--          mantle twinkling in two sets, violet eyes, the rim from the
--          upper left, the fin edges and the mantle tip
--   idle   3 frames (167 ms each, Pixelorama's default): rest, the fins
--          beat up, the arms flare
--   (tentacles: code-drawn trailing light from the fins and the mantle
--          tip, like the jellies' tentacles)
-- Frame 11x13, pivot (5,6), hitbox 1,2 9x8: the gameplay box (game.lua
-- ENEMY_TYPES pilferer, 27x24) at 3x, centred on the head and mantle.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/pilferer.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=pilferer` (rows
-- copied unchanged; only this header, the pivot, hitbox, meta and the
-- loop/particles flags added). Never run `--pxo-only=pilferer` or
-- `--pxo-force`.
return {
    frameW = 11, frameH = 13,
    pivot = { 5, 6 },
    hitbox = { x = 1, y = 2, w = 9, h = 8 },
    meta = { faces = "up", tentacles = { { x = 0, y = 8, n = 3, spacing = 2, ramp = "glow", width = 1 }, { x = 5, y = 12, n = 4, spacing = 2, ramp = "glow", width = 1 }, { x = 10, y = 8, n = 3, spacing = 2, ramp = "glow", width = 1 } } },
    anims = {
        { name = "idle", loop = true, particles = "arm and mantle tips are single pixels", durations = { 167, 167, 167 }, frames = {
            {
                ".....k.....",
                "....kjk....",
                "...kjqjk...",
                "...kqjqk...",
                "..k1jjj1k..",
                "..kjjjjjk..",
                ".kkjqqqjkk.",
                "kjkjqRqjkjk",
                "kjkjqqqjkjk",
                ".kkjjqjjkk.",
                "...kjjjk...",
                "....kjk....",
                ".....k.....",
            },
            {
                ".....k.....",
                "....kjk....",
                "...kjqjk...",
                "...kqjqk...",
                "..k1jjj1k..",
                "..kjjjjjk..",
                "kkkjqqqjkkk",
                "kjkjqRqjkjk",
                ".kkjqqqjkk.",
                "..kjjqjjk..",
                "...kjjjk...",
                "....kjk....",
                ".....k.....",
            },
            {
                "....k.k....",
                "....kkk....",
                "...kjqjk...",
                "...kqjqk...",
                "..k1jjj1k..",
                "..kjjjjjk..",
                ".kkjqqqjkk.",
                "kjkjqRqjkjk",
                "kjkjqqqjkjk",
                ".kkjjqjjkk.",
                "...kjjjk...",
                "....kjk....",
                ".....k.....",
            },
        } },
        { name = "idle_glow", loop = true, particles = "photophores are single pixels", durations = { 167, 167, 167 }, frames = {
            {
                ".....n.....",
                "....m.m....",
                "...l...k...",
                "...k...k...",
                "..lh...hk..",
                "..k.klk.k..",
                ".k.......k.",
                "l..m...m..k",
                "k.........l",
                "....l.l....",
                ".....l.....",
                "....k.k....",
                ".....m.....",
            },
            {
                ".....m.....",
                "....l.l....",
                "...l...k...",
                "...k...k...",
                "..lh...hk..",
                "..k.klk.k..",
                "l.........k",
                "k..l...l..l",
                ".k.......k.",
                "....m.m....",
                ".....m.....",
                "....k.k....",
                ".....m.....",
            },
            {
                "....n.n....",
                ".....m.....",
                "...l...k...",
                "...k...k...",
                "..lh...hk..",
                "..k.klk.k..",
                ".k.......k.",
                "l..m...m..k",
                "k.........l",
                "....l.l....",
                ".....l.....",
                "....k.k....",
                ".....m.....",
            },
        } },
    },
}
