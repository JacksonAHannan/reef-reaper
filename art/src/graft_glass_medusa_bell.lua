-- Graft: the Glass Medusa's bell path (Second Bell, grafts.lua;
-- art/QUEUE.md job 13). A second, larger bell of violet glass over the
-- Medusa's own, as on the plate: at the core socket, drawn under the body,
-- so the Medusa shows through and only the outer glass shows (a violet rim
-- lit up and left, a violet_light and magenta glint, violet_deep glass),
-- its lit margin two rows below the Medusa's rim, across its tentacles, and
-- threads swaying. Matches the plate and icon graft_glass_medusa_bell.
--   stage1  the bell as grafted; 2 frames, a pulse: the margin draws in and
--           the threads swing
-- Hand-drawn in Pixelorama: art/pxo/graft_glass_medusa_bell.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 17, frameH = 14,
    pivot = { 8, 6 },
    meta = { graft = "glass_medusa:bell", sockets = { "core" }, layer = "under" },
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
    },
}
