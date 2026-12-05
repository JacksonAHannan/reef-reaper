-- A card's tier on its frame (the owner, 2026-12-05: the tier shown by a
-- family-coloured ornament on the card's frame, not on the plate): a clasp
-- set in the frame's bottom band, holding one, two or three photophores
-- for tiers I, II and III. Hand-drawn in Pixelorama; the master is
-- art/pxo/card_tiers.pxo. One drawing a tier, in a grey reference ramp
-- that the code maps to each family's gem steps (STYLE.md "Card frames by
-- family", "Tier ornaments"):
--   6 haze  -> glint (the photophores' cores)
--   5 steel -> lit   (the photophores' rims)
--   4 slate -> body  (the clasp's lit top edge)
--   3 rule  -> shadow (the clasp's fill)
-- 0 void (the outline) and 7 ivory (each light's spark) stay as drawn.
-- Each frame is 24x6, the clasp (8, 14 or 20 wide) centred on it, so its
-- anchor (the frame's centre, 12,3) at x + w/2, y + h - 9 centres it on the
-- card and lays rows 2-5 on the frame's 4-px bottom band; rows 0-1 rise 2
-- art px into the card.
return {
    frameW = 24, frameH = 6,
    anims = {
        { name = "tier", names = { "I", "II", "III" },
          darkEdges = "set into the frame's coloured band: the void outline parts it from the band, as the frames' own void lines do",
          frames = {
            {
                ".........000000.........",
                "........04455440........",
                "........04576530........",
                "........03566430........",
                "........03344330........",
                ".........000000.........",
            },
            {
                "......000000000000......",
                ".....04455444455440.....",
                ".....04576533576530.....",
                ".....03566433566430.....",
                ".....03344333344330.....",
                "......000000000000......",
            },
            {
                "...000000000000000000...",
                "..04455444455444455440..",
                "..04576533576533576530..",
                "..03566433566433566430..",
                "..03344333344333344330..",
                "...000000000000000000...",
            },
        } },
    },
}
