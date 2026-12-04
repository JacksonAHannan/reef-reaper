-- A direction mark for the attack warnings (main.lua fx.drawAttackTells and
-- fx.drawNewTells: the dashes that crawl the way an attack moves), in the
-- pixel style (art/QUEUE.md "Attack effects", the owner 2026-12-04).
-- Hand-drawn in Pixelorama: art/pxo/tell_chevron.pxo is the master (one
-- layer); this file is its --from-pxo import, rows unchanged.
--   mark   2 frames, looping (180, 120): a chevron pointing along +x, its arms
--          two pixels thick, ivory on the leading edge, haze behind, steel at
--          the arms' trailing tips; the second frame is the pulse, all ivory
--          but the tips. Drawn in the neutral steps so the code tints it:
--          ember where the attack hits, amber once its aim is locked (the
--          recolour multiplies, so ivory gives the tint itself).
-- Pivot (2, 2): the centre. Turn it to the attack's direction (+x is the way
-- it moves) and lay it along the warning's edge or arcs, a few art px apart,
-- crawling as the dashes do.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    anims = {
        { name = "mark", loop = true, durations = { 180, 120 }, frames = {
            {
                "56...",
                ".67..",
                "..677",
                ".67..",
                "56...",
            },
            {
                "67...",
                ".77..",
                "..777",
                ".77..",
                "67...",
            },
        } },
    },
}
