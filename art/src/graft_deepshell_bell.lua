-- Graft: the Deepshell's bell path (Nacre Bell, grafts.lua; art/QUEUE.md
-- (On the head since 2026-12-03, the owner: "The bell should be at the top for all
-- creatures"; then "The Nacre bell should also go on top of the creatures head like
-- a hat": the crest socket, drawn over the body, its margin on the head. The
-- placement words below are the first draw's; art/STYLE.md "Graft overlays" has
-- where it sits now.)
-- job 13). A nacre bell grown over the back behind the hitbox (riding the
-- tail socket, drawn over the body), as on the plate: pale glass (steel,
-- haze) rimmed in ivory, three loaded pearls in its crown, meridians beaded
-- with the pink and blue orient (coral_light, glow_light), the margin
-- swinging low at the sides into lappets. Matches the plate and icon
-- graft_deepshell_bell.
--   stage1  the bell as grafted; 2 frames, the orient shifts along the
--           meridians and the margin draws in
--   stage2  Plated Nacre Bell (variant a, the Rift Gulper's skull plate: it
--           takes 2 hits): two slate scutes armour the nacre crown, edged
--           ivory and haze; 2 frames, the glint slides across them and the
--           bell pulses
--   stage3  Snapping Nacre Bell (variant b, the gulper's jaw: it snaps as it
--           breaks): the pearled margin turns to a jaw, steel corners and
--           ivory fangs for threads; 2 frames, it gapes, then snaps shut
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): the nacre's orient shimmering, not a glow of its
-- own: the pearls' pink and blue lit as they trade sides, and the pink
-- flashing from margin bead to margin bead (coral_mid, glow_dark to
-- glow_mid; the shell itself stays unlit).
--   stage1  the pearls and the beads
--   stage2  the beads only, under the scutes
--   stage3  the pearls, and the beads between the fangs
-- Hand-drawn in Pixelorama: art/pxo/graft_deepshell_bell.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 11, frameH = 8,
    pivot = { 5, 7 },
    meta = { graft = "deepshell:bell", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, durations = { 360, 240 }, frames = {
            {
                "...77776...",
                "..7676765..",
                ".76t55n556.",
                ".65s55m556.",
                "76555555556",
                "6t5n5t5n5t6",
                "7.6..6..6.7",
                ".6..6..6..6",
            },
            {
                "...77776...",
                "..7676765..",
                ".76n55t556.",
                ".65m55s556.",
                "76555555556",
                "6n5t5n5t5n6",
                ".76..6..67.",
                "..6..6..6..",
            },
        } },
        { name = "stage2", loop = true, durations = { 360, 240 }, frames = {
            {
                "...77766...",
                "..7444446..",
                ".777766666.",
                ".744444446.",
                "76555555556",
                "6t5n5t5n5t6",
                "7.6..6..6.7",
                ".6..6..6..6",
            },
            {
                "...66777...",
                "..6444447..",
                ".666677776.",
                ".744444446.",
                "76555555556",
                "6n5t5n5t5n6",
                ".76..6..67.",
                "..6..6..6..",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                "...77776...",
                "..7676765..",
                ".76t55n556.",
                ".65s55m556.",
                "76555555556",
                "57t5n5t5n75",
                "7.7.7.7.7.7",
                "6.........6",
            },
            {
                "...77776...",
                "..7676765..",
                ".76n55t556.",
                ".65m55s556.",
                "76555555556",
                ".5n5t5n5t5.",
                "..7676767..",
                "...........",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the orient flashes bead by bead", durations = { 360, 240 }, frames = {
            {
                "...........",
                "...........",
                "...r..k....",
                "...r..l....",
                "...........",
                ".r...r...r.",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...k..r....",
                "...l..r....",
                "...........",
                "...r...r...",
                "...........",
                "...........",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the orient flashes bead by bead", durations = { 360, 240 }, frames = {
            {
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                ".r...r...r.",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                "...r...r...",
                "...........",
                "...........",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the orient flashes bead by bead", durations = { 300, 120 }, frames = {
            {
                "...........",
                "...........",
                "...r..k....",
                "...r..l....",
                "...........",
                "..r...r....",
                "...........",
                "...........",
            },
            {
                "...........",
                "...........",
                "...k..r....",
                "...l..r....",
                "...........",
                "....r...r..",
                "...........",
                "...........",
            },
        } },
    },
}
