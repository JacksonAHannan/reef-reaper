-- Mutation: razor_fins (Razor Fins). A fin runs back down the flank, slanting
-- in with the body, its outer edge serrated with ivory razor teeth; the cut
-- reaches further.
-- Attaches at fin_l (mirrored at fin_r), drawn under the body. stage1 = tier I,
-- stage2 = tier II, stage3 = tier III.
--   stage1  a short fin with two razor teeth (cuts within 40 px)
--   stage2  a longer fin, three teeth down its edge (55 px)
--   stage3  tier III (the dash bites; a bite kill gives back a quarter of a
--           dash): the teeth hooked into fangs with bloodied tips, blood at
--           the fin's end; a pulse of blood runs up the fin's seam to its
--           root, where the fin and the middle fang flash
-- It hugs the flank: a fin splayed out and down reads as a leg.
-- Hand-drawn: stages 1-2 in art/src (2026-11-28), stage 3 in Pixelorama
-- (art/pxo/mut_razor_fins.pxo).
-- Glow (<stage>_glow, the .pxo's layer glow, hand-drawn there and added over
-- the overlay at the music's glow level): little light, the teeth unlit.
--   stage1-2  the fin's lit edge at its root
--   stage3    the edge, the pulse of blood lit as it runs up the seam, then
--             the root and the middle fang's tip flashing white
return {
    frameW = 6, frameH = 10,
    pivot = { 5, 0 },
    meta = { upgrade = "razor_fins", sockets = { "fin_l" }, layer = "under" },
    anims = {
        { name = "stage1", particles = "blood drops are single pixels", frames = {
            {
                "...ed.",
                "..7edc",
                "...edc",
                "..7dc.",
                "...cc.",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage2", particles = "blood drops are single pixels", frames = {
            {
                "..eed.",
                ".7eddc",
                "..eddc",
                ".7edc.",
                "..edc.",
                "..7dc.",
                "...cc.",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage3", loop = true, particles = "blood drops and the fangs' bloodied tips are single pixels", durations = { 140, 120, 120, 200 }, frames = {
            {
                "..eed.",
                ".7eddc",
                "s.eddc",
                ".7edc.",
                "s.edc.",
                ".7edc.",
                "s.esc.",
                "...dc.",
                "...r..",
                "......",
            },
            {
                "..eed.",
                ".7eddc",
                "s.eddc",
                ".7edc.",
                "s.esc.",
                ".7edc.",
                "s.edc.",
                "...dc.",
                "...r..",
                "......",
            },
            {
                "..eed.",
                ".7eddc",
                "s.esdc",
                ".7edc.",
                "s.edc.",
                ".7edc.",
                "s.edc.",
                "...dc.",
                "...r..",
                "......",
            },
            {
                "..etd.",
                ".7eddc",
                "s.eddc",
                ".7edc.",
                "t.edc.",
                ".7edc.",
                "s.edc.",
                "...dc.",
                "...r..",
                "......",
            },
        } },
        { name = "stage1_glow", frames = {
            {
                "...b..",
                "...b..",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage2_glow", frames = {
            {
                "..bb..",
                "..b...",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the pulse of blood and the fang's flash are single lights", durations = { 140, 120, 120, 200 }, frames = {
            {
                "..bb..",
                "..b...",
                "......",
                "......",
                "......",
                "......",
                "...r..",
                "......",
                "......",
                "......",
            },
            {
                "..bb..",
                "..b...",
                "......",
                "......",
                "...r..",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
            {
                "..bb..",
                "..b...",
                "...r..",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
            {
                "..crc.",
                "..c...",
                "......",
                "......",
                "r.....",
                "......",
                "......",
                "......",
                "......",
                "......",
            },
        } },
    },
}
