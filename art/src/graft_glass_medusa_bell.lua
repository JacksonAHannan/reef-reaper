-- Graft: the Glass Medusa's bell path (Second Bell, grafts.lua;
-- art/QUEUE.md job 13). A second, larger bell of violet glass over the
-- Medusa's own, as on the plate: at the crest socket on its head, drawn
-- under the body, so the Medusa shows through and only the outer glass shows
-- (a violet rim lit up and left, a violet_light and magenta glint,
-- violet_deep glass), crowning its head, its margin at the Medusa's rim and
-- clear of its tentacles. (The owner, 2026-12-03: at the core socket its
-- margin hung across the tentacles and clipped as they swam.) Matches the
-- plate and icon graft_glass_medusa_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing
--   stage2  Plated Bell (variant a, the Rift Gulper's skull plate: it takes 2
--           hits): bone scutes armour the outer bell's crown (slate, lit haze
--           and steel edges); 2 frames, the glint slides across them and the
--           bell pulses
--   stage3  Snapping Bell (variant b, the gulper's jaw: it snaps as it
--           breaks): the margin turns to a jaw, steel corners and ivory fangs
--           for threads; 2 frames, it gapes, then snaps shut
-- Glow (<stage>_glow, the .pxo's layer glow, added over the overlay at the
-- music's glow level): the outer bell's rim light, violet_dark, where it
-- shows round the Medusa's own bell.
--   stage1  relaxed: the crown's rim from the upper left and the glints;
--           squeezed: the light runs down the rim to the margin's beads
--   stage2  the same below the scutes (the bone stays dark)
--   stage3  gaping as stage1; snapping, the whole margin blazes
-- Hand-drawn in Pixelorama: art/pxo/graft_glass_medusa_bell.pxo is the
-- master, its glow a second layer; this file is its --from-pxo import,
-- rows unchanged.
return {
    frameW = 17, frameH = 14,
    pivot = { 8, 6 },
    meta = { graft = "glass_medusa:bell", sockets = { "crest" }, layer = "under" },
    anims = {
        { name = "stage1", loop = true, particles = "the margin's threads are dotted", durations = { 360, 240 }, frames = {
            {
                ".....hhhhhg......",
                "...hhiiffffggg...",
                "..hiffffffffffg..",
                ".hIffffffffffffg.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "ihhihhhihhhihhhgi",
                ".g..g...g...g..g.",
                "..g...g...g...g..",
            },
            {
                ".....hhhhhg......",
                "...hhiiffffggg...",
                "..hiffffffffffg..",
                ".hIffffffffffffg.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                ".hffffffffffffffg",
                ".ihhihhihhhihhgi.",
                "..g..g...g...g...",
                ".g...g...g...g...",
            },
        } },
        { name = "stage2", loop = true, particles = "the margin's threads are dotted", durations = { 360, 240 }, frames = {
            {
                ".....666555......",
                "...66444444555...",
                "..5666666555555..",
                ".544444444444445.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "ihhihhhihhhihhhgi",
                ".g..g...g...g..g.",
                "..g...g...g...g..",
            },
            {
                ".....555666......",
                "...55444444666...",
                "..5555566665555..",
                ".544444444444445.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                ".hffffffffffffffg",
                ".ihhihhihhhihhgi.",
                "..g..g...g...g...",
                ".g...g...g...g...",
            },
        } },
        { name = "stage3", loop = true, durations = { 300, 120 }, frames = {
            {
                ".....hhhhhg......",
                "...hhiiffffggg...",
                "..hiffffffffffg..",
                ".hIffffffffffffg.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "57hihhhihhhihhh75",
                "7.7.7.7.7.7.7.7.7",
                "6...............6",
            },
            {
                ".....hhhhhg......",
                "...hhiiffffggg...",
                "..hiffffffffffg..",
                ".hIffffffffffffg.",
                "hiffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                "hfffffffffffffffg",
                ".hffffffffffffffg",
                "..5hihhihhhihhh5.",
                "..76767676767676.",
                ".................",
            },
        } },
        { name = "stage1_glow", loop = true, particles = "the margin's beads light one by one", durations = { 360, 240 }, frames = {
            {
                ".....gg..........",
                "...gg............",
                "..g..............",
                ".gg..............",
                "g................",
                "g................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
            },
            {
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                "g................",
                "g................",
                "g................",
                "g................",
                ".g...............",
                "..g..g..gg..gg...",
                ".................",
                ".................",
            },
        } },
        { name = "stage2_glow", loop = true, particles = "the margin's beads light one by one", durations = { 360, 240 }, frames = {
            {
                ".................",
                ".................",
                ".................",
                ".................",
                "g................",
                "g................",
                "g................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
            },
            {
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                "g................",
                "g................",
                "g................",
                ".g...............",
                "..g..g..gg..gg...",
                ".................",
                ".................",
            },
        } },
        { name = "stage3_glow", loop = true, particles = "the margin's beads light one by one", durations = { 300, 120 }, frames = {
            {
                ".....gg..........",
                "...gg............",
                "..g..............",
                ".gg..............",
                "g................",
                "g................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
            },
            {
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                ".................",
                "g................",
                "g................",
                "g................",
                "g................",
                ".g...............",
                "...g.gg.ggg.ggg..",
                ".................",
                ".................",
            },
        } },
    },
}
