-- Health and chitin at the creature (2026-12-07, readiness A8): the two thin
-- bars over your creature's head (fx.drawChitinPips, Clarity.barPlace). One
-- sheet of 16x6 layers, every one at pivot 0,0, so they stack in place:
--   frame         the VOID backing with a 1 px rim and rounded corners; the
--                 chitin's trough (panel, row 1) over a VOID gap, the
--                 health's trough (rule, rows 3-4)
--   health        the health fill: ember over coral_mid (x 1-14, y 3-4)
--   chitin        the chitin fill in ivory (x 1-14, y 1)
--   chitin_spare  the same in mint while a spare layer waits
-- The code draws `frame` whole, then each fill clipped to its share. The
-- alpha, the hit flash, the low-health pulse and the critical coral stay in
-- code; the art has no alpha of its own. (Retires chitin_pips, which stays
-- in the build while tests/test_assets.lua requires it.)
-- HAND-DRAWN IN PIXELORAMA: art/pxo/creature_bars.pxo is the master copy;
-- this file is derived from it with `lovec art/tool --from-pxo=creature_bars`
-- (rows unchanged). Never run `--pxo-only=creature_bars` or `--pxo-force`.
return {
    frameW = 16, frameH = 6,
    pivot = { 0, 0 },
    anims = {
        { name = "frame", darkEdges = "the VOID backing keeps the bars readable over bright effects", frames = {
            {
                ".00000000000000.",
                "0111111111111110",
                "0000000000000000",
                "0333333333333330",
                "0333333333333330",
                ".00000000000000.",
            },
        } },
        { name = "health", frames = {
            {
                "................",
                "................",
                "................",
                ".SSSSSSSSSSSSSS.",
                ".rrrrrrrrrrrrrr.",
                "................",
            },
        } },
        { name = "chitin", frames = {
            {
                "................",
                ".77777777777777.",
                "................",
                "................",
                "................",
                "................",
            },
        } },
        { name = "chitin_spare", frames = {
            {
                "................",
                ".dddddddddddddd.",
                "................",
                "................",
                "................",
                "................",
            },
        } },
    },
}
