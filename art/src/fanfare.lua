-- The fusion fanfare's light (main.lua ui.drawFusion): the rays wheeling
-- behind the evolved card and the waves rolling out from it, chained and
-- ringed from these pieces (effects.lua Effects.chainPieces and
-- Effects.ringPieces) and tinted through the rainbow by the code, added
-- with their baked halos. Light only: neutral steps (steel, haze, ivory)
-- so the tint carries the colour; the body frames are empty. Reference:
-- the prism light that runs along a comb jelly's rows
-- (art/reference/deep-sea/beroe-abyssicola_gok.jpg), here thrown out as
-- rays.
--   ray_n     a streak of light lying flat: an ivory core, haze either
--             side, steel at the ends and edges (3 px thick); ray_nne and
--             ray_ne lie at 22.5 and 45 degrees
--   wave_n    a piece of a wave's crest facing up (outward): haze and ivory
--             in turn along it, a fringe ahead and a steel wake behind;
--             wave_nne and wave_ne face 22.5 and 45 degrees
-- Frame 9x9, pivot (4,4) at the centre.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/fanfare.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=fanfare` (rows
-- copied unchanged; only this header, the pivot, the anim names and the
-- particles flags added). Never run `--pxo-only=fanfare` or `--pxo-force`.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        { name = "ray_n", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "ray_nne", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "ray_ne", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "wave_n", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "wave_nne", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "wave_ne", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "ray_n_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                "..55655..",
                ".5667665.",
                "..55655..",
                ".........",
                ".........",
                ".........",
            },
        } },
        { name = "ray_nne_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                "5.5......",
                ".66565...",
                "..56765..",
                "...56566.",
                "......5.5",
                ".........",
                ".........",
            },
        } },
        { name = "ray_ne_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                ".........",
                ".5.......",
                "..65.....",
                "..565....",
                "...576...",
                "....665..",
                ".....565.",
                "......55.",
                ".........",
            },
        } },
        { name = "wave_n_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                ".........",
                "...6.....",
                "667767766",
                "5.56.65.5",
                "..5...5..",
                ".........",
                ".........",
            },
        } },
        { name = "wave_nne_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                ".........",
                ".........",
                "6........",
                "567..6...",
                "..5767...",
                "...6.576.",
                "......5.6",
                "........5",
                ".........",
            },
        } },
        { name = "wave_ne_glow", particles = "the fringe and wake are single pixels", durations = { 167 }, frames = {
            {
                "6........",
                "56.......",
                "..7......",
                "..57.6...",
                "...66....",
                ".....7...",
                ".....57..",
                ".......6.",
                ".......56",
            },
        } },
    },
}
