-- Chitin at the creature (2026-12-05, readiness A6; W9's readability
-- prototype, clarity.lua): one pip a chitin layer, in a row over the
-- creature's head. A small domed plate like the HUD's chitin icon, in a
-- VOID rim so it reads over any effect.
--   full       a whole plate: mint, its glint top-left
--   empty      the plate's socket: a haze and steel outline round VOID
--   crack      the layer just lost: an ivory flash split by a coral crack,
--              the plate in two, then the socket with coral flecks where it
--              broke (300 ms a frame: Clarity.CRACK is 0.9 s)
--   empty_low  the socket in coral: no chitin left, the next hit ends the run
-- The code sets the alpha (faint at rest, lit after a hit or a mend) and
-- the pulse of the last plate; the art has no alpha of its own.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/chitin_pips.pxo is the master copy;
-- this file is derived from it with `lovec art/tool --from-pxo=chitin_pips`
-- (rows unchanged). Never run `--pxo-only=chitin_pips` or `--pxo-force`.
return {
    frameW = 5, frameH = 6,
    pivot = { 2, 2 },
    anims = {
        { name = "full", darkEdges = "the VOID rim keeps it readable over bright effects", frames = {
            {
                ".000.",
                "07ed0",
                "0edc0",
                "0dcb0",
                ".0b0.",
                "..0..",
            },
        } },
        { name = "empty", darkEdges = "the VOID rim keeps it readable over bright effects", frames = {
            {
                ".000.",
                "06650",
                "06050",
                "05050",
                ".050.",
                "..0..",
            },
        } },
        { name = "crack", darkEdges = "the VOID rim keeps it readable over bright effects", loop = false, durations = { 300, 300, 300 }, frames = {
            {
                ".000.",
                "077s0",
                "07s70",
                "0s770",
                ".070.",
                "..0..",
            },
            {
                ".000.",
                "0es00",
                "0s0d0",
                "00dc0",
                ".0c0.",
                "..0..",
            },
            {
                ".000.",
                "066q0",
                "0q050",
                "05050",
                ".050.",
                "..0..",
            },
        } },
        { name = "empty_low", darkEdges = "the VOID rim keeps it readable over bright effects", frames = {
            {
                ".000.",
                "0ssr0",
                "0s0r0",
                "0r0r0",
                ".0r0.",
                "..0..",
            },
        } },
    },
}
