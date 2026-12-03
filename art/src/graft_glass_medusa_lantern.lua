-- Graft: the Glass Medusa's lantern path (Queen's Lantern, grafts.lua;
-- art/QUEUE.md job 13). The Lantern Queen's lantern grown in the crown of
-- the bell, as on the plate: a violet glass bulb lit amber half sunk in the
-- apex (the crest socket, drawn over), its light leaking amber into the
-- glass below, rays above. The Medusa's crest is inside its hitbox, so the
-- lantern's base covers the hitbox's top two rows (5 px). Matches the plate
-- and icon graft_glass_medusa_lantern.
--   stage1  the lantern as grafted; 2 frames, the rays twinkle and the
--           light in the glass flares
-- Hand-drawn in Pixelorama: art/pxo/graft_glass_medusa_lantern.pxo is the
-- master; this file is its --from-pxo import, rows unchanged.
return {
    frameW = 9, frameH = 8,
    pivot = { 4, 6 },
    meta = { graft = "glass_medusa:lantern", sockets = { "crest" }, layer = "over" },
    anims = {
        { name = "stage1", loop = true, particles = "the rays twinkle as single pixels", durations = { 220, 160 }, frames = {
            {
                "....w....",
                ".w.....w.",
                "...ihh...",
                "..ixxwg..",
                "w.hxxwg.w",
                "..hwwvg..",
                "...gvg...",
                "...uvu...",
            },
            {
                ".........",
                "....w....",
                "...ihh...",
                "..ixxxg..",
                "..hxxwg..",
                "w.hwwvg.w",
                "...gvg...",
                "...vxv...",
            },
        } },
    },
}
