-- The Torchfin's sweeping beam (attackers.lua Attackers.BEAM; drawn by main.lua
-- fx.drawAttackTells while e.sweep runs), in the pixel style (art/QUEUE.md
-- "Attack effects", the owner 2026-12-04: "more visually coherent with the rest
-- of the style of the game"). Hostile fire, so magenta with an ivory core; its
-- lethal edge ember (research/projectile-clarity.md R4). Hand-drawn in
-- Pixelorama: art/pxo/torchfin_beam.pxo is the master (layers body and glow);
-- this file is its --from-pxo import, rows unchanged. Reference: the
-- flashlight fish's light (the Torchfin's own organs, art/src/torchfin.lua) and
-- the boss lanes' tiles (art/src/boss_lane.lua).
--   segment   3 frames, looping (70, 60, 80): a piece of the beam along +x,
--             laid end to end every 16 art px (meta.tile) from the fish out to
--             Attackers.BEAM.LEN, turned by the beam's angle (a.beamAng). Rows
--             2-12 are the beam, 11 art px (33 px, the old 32 px ember glow):
--             an ember rim (lit dashes over ember_dark) outside, an ember_dark
--             sheath, a magenta body in rows 5-9 (15 px, the old 16; streaks of
--             magenta_mid and magenta_dark), an ivory core on row 7 broken by
--             magenta_light. The streaks and the core's breaks move 5 px along
--             +x a frame (16 over the loop), so the light pours outward; the rim
--             and the motes flicker in their own places. Any frame joins any
--             frame, and the band is symmetric, so a tile may take its own
--             phase (a hash of its index) or be flipped across the beam.
--   muzzle    3 frames, looping (80, 60, 90): the bloom where the beam leaves
--             the fish, its heart at (7, 7) (7 art px ahead of the pivot: the
--             Torchfin's snout when the pivot sits on its centre): a round
--             bloom (11-13 px) with an ivory heart, magenta_light and magenta
--             petals, an ember rim in clusters, a short throat back into the
--             fish and the beam leaving to the right; the middle frame is the
--             flash (the widest, with a corona of sparks), the last the
--             smallest. Its x 15 joins a segment's x 0, so lay the first
--             segment at x 16.
--   *_glow    the light (the core, the streaks, the lit rim clusters, the
--             motes), added at fx.light.glow with its baked halo.
-- Pivot (0, 7): the beam's centre line at the tile's left edge (the fish's
-- centre, a.cx, a.cy, for the muzzle). Body drawn opaque or a little
-- translucent (about 0.85, as the old body's alpha).
return {
    frameW = 16, frameH = 15,
    pivot = { 0, 7 },
    meta = { tile = { 16, 15 }, bloom = { 7, 7 } },
    anims = {
        { name = "segment", loop = true, darkEdges = "a tile: its cut ends join the next tile, its rim dim between lit dashes", durations = { 70, 60, 80 }, frames = {
            {
                "................",
                "................",
                "SSSS.SSS..SSSSS.",
                "RRSRRRRRRRRRSRRR",
                "RRFFFRRRRRFFFRRR",
                "GFFGGGGFFGGGGFFG",
                "HGGHHHGGGHHHHGGH",
                "7II77777I777777I",
                "HHGGGHHHHGGGHHHH",
                "GGGFFGGGGGFFGGGF",
                "RRRRRFFFRRRRRFFR",
                "RRRRRSRRRRRRRRSR",
                "SSS.SSSSSS.SSSSS",
                "................",
                "................",
            },
            {
                "................",
                "................",
                ".SSSSS.SSSS.SSSS",
                "RRRRSRRRRRRRRRSR",
                "FFRRRRRFFFRRRRRF",
                "GGFFGGFFGGGGFFGG",
                "HHGGHHGGHHHGGGHH",
                "7777I7II77777I77",
                "GHHHHHHGGGHHHHGG",
                "FGGGFGGGFFGGGGGF",
                "RRFFRRRRRRFFFRRR",
                "RRSRRRRRRRSRRRRR",
                "SSSSSS.SSS.SSSS.",
                "................",
                "................",
            },
            {
                "................",
                "................",
                "SS.SSSS.SSSSS.SS",
                "SRRRRRSRRRRRRRRS",
                "RRRRFFFRRRRRFFFR",
                "GFFGGGGFFGGFFGGG",
                "GGGHHHHGGHHGGHHH",
                "77I777777I7II777",
                "HHHGGGHHHHHHGGGH",
                "GGGGFFGGGFGGGFFG",
                "FFRRRRRFFRRRRRRF",
                "RRRRRRRSRRRRSRRR",
                "SSSS.SSSSS.SSSSS",
                "................",
                "................",
            },
        } },
        { name = "muzzle", loop = true, darkEdges = "the bloom's dim rim between lit clusters; the beam's cut end joins a tile", particles = "corona sparks are single pixels", durations = { 80, 60, 90 }, frames = {
            {
                "................",
                ".....SRSSR......",
                "...RSFFGFFRS..SS",
                "..SFFGHGHGFFS.RR",
                "..RFGHHIHHGFRRFR",
                ".RFGHIIIIIHGFGFG",
                ".SGHII777IIHGHHH",
                "HHGHI77777IHI777",
                ".SGHII777IIHGHHH",
                ".RFGHIIIIIHGFGFG",
                "..RFGHHIHHGFRRFR",
                "..SFFGHGHGFFS.SR",
                "...RSFFGFFRS..SS",
                ".....RSSRS......",
                "................",
            },
            {
                "......S..S......",
                "....SSRSSRS.....",
                "..SRSFGGGFRSS.SS",
                ".SFFGHHGHHGFFSRR",
                ".RFGHHIIIHHGFRFR",
                "SFGHIIIIIIIHGGFG",
                ".SGHI77777IHGHHH",
                "HHGHI77777I7I777",
                ".SGHI77777IHGHHH",
                "SFGHIIIIIIIHGGFG",
                ".RFGHHIIIHHGFRFR",
                ".SFFGHHGHHGFFSSR",
                "..SRSFGGGFRSS.SS",
                "....SRSSRSS.....",
                ".....S...S......",
            },
            {
                "................",
                "................",
                "....RSRRSR....SS",
                "...RFFGFGFR..RRR",
                "..RFGHGHGFRRRRFR",
                "..SGHHIHHGFGGGFG",
                "..FGHI7IHGGHHHHH",
                "HHGHI777IHH77777",
                "..FGHI7IHGGHHGHH",
                "..SGHHIHHGFGGGFG",
                "..RFGHGHGFRRRRFR",
                "...RFFGFGFR..RSR",
                "....RSRRSR....SS",
                "................",
                "................",
            },
        } },
        { name = "segment_glow", loop = true, darkEdges = "dim lights fade at their edges", particles = "motes and rim sparks are single pixels", durations = { 70, 60, 80 }, frames = {
            {
                "................",
                "................",
                ".TSS......STS...",
                "..S.........S...",
                "......I.........",
                "................",
                "...HHH....HHH...",
                "7..77777.777777.",
                ".....HHHH...HHH.",
                "................",
                "...........I....",
                ".....S..........",
                "....STS.....SS..",
                "................",
                "................",
            },
            {
                "................",
                "................",
                "..STS...STS.....",
                "....S.........S.",
                "...........I....",
                "................",
                "HH......HHH....H",
                "7777.7..77777.77",
                ".HHH......HHHH..",
                "................",
                "I...............",
                "..S.......S.....",
                "TS.....STS......",
                "................",
                "................",
            },
            {
                "................",
                "................",
                "S.......STS...ST",
                "S.....S........S",
                "I...............",
                "................",
                "....HHH......HHH",
                "77.777777.7..777",
                "HHH...HHH......H",
                "................",
                ".....I..........",
                ".......S....S...",
                "..TS...STS......",
                "................",
                "................",
            },
        } },
        { name = "muzzle_glow", loop = true, darkEdges = "dim lights fade at their edges", particles = "corona sparks are single pixels", durations = { 80, 60, 90 }, frames = {
            {
                "................",
                ".....S..SS......",
                "....S......S....",
                "......H.H.......",
                ".....HHI........",
                "....HII.........",
                "....II777.......",
                "HH..I77777I..777",
                "......777II.....",
                "........IIH.....",
                "........HH......",
                "............S.S.",
                "....S.........ST",
                "......SS........",
                "................",
            },
            {
                "......S..T......",
                "....S..SS.S.....",
                "..S.......S.....",
                ".....HH.HH......",
                "....HHIIIHH.....",
                "....IIIIIII.....",
                "....I77777I.....",
                "HHH.I77777I7I777",
                "....I77777I.....",
                ".....IIIII......",
                ".....H.I.H......",
                ".S..........SS..",
                "..ST.......S..ST",
                "....S..SS.......",
                ".....T...S......",
            },
            {
                "................",
                "................",
                ".....S..S.......",
                "................",
                ".....H.H........",
                "......I.........",
                ".....I7I........",
                "HH...777...77777",
                "......7.........",
                "......IHH.......",
                "................",
                "................",
                "........S.....ST",
                "................",
                "................",
            },
        } },
    },
}
