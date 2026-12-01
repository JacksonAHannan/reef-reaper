-- Zone badges, 20x20: the deepest difficulty zone won, one emblem per zone of the
-- depth bar (art/STYLE.md "Zone badges"), drawn 1:1 on the roster slots, Collection cells and inspect lines (10-12 px radius).
-- Frames in zone order 0-4 (anim `zones`, named): sunlight, twilight,
-- midnight, abyssal, hadal. Each echoes its band in depth_zones, and its
-- silhouette grows more elaborate with depth, so shape reads besides colour:
--   sunlight  a plain round ring in ivory, sun glints slanting across it
--   twilight  a ring with four compass points, glow blue (#5AB4F5's nearest)
--   midnight  a comb jelly's lemon-shaped body in violet, prism comb plates
--             down both sides
--   abyssal   a coral ring of outward fangs, the amber esca set on top
--   hadal     an amber shield with rock spires, rivets and the trench's V
--             below the plate, the faintest blue glow at its floor
-- Every badge has a dark outline (void), so it reads on the card plates and
-- on the dark water, and a flat dark centre plate (panel) of 10x10 (rows and columns 5-14, corners rounded),
-- identical in all five, where the game prints the zone's initial. The plate
-- is meta.plate; the frame's own centre is the plate's centre (no pivot, so
-- the anchor is the frame centre).
-- References: the depth_zones bands, and art/reference/deep-sea/ (the comb
-- jellies, Melanocetus' fangs and esca); art/REFERENCES.md "zone_badges".
-- HAND-DRAWN IN PIXELORAMA: art/pxo/zone_badges_small.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=zone_badges_small` (rows copied
-- unchanged; only this header, the anim name, names, meta and flags added).
-- Never run `--pxo-only=zone_badges_small` or `--pxo-force`.
return {
    frameW = 20, frameH = 20,
    meta = { plate = { x = 5, y = 5, w = 10, h = 10 } },
    anims = {
        { name = "zones", darkEdges = "a badge has a dark outline so it reads on the card plates and the dark water", particles = "glints, prism comb plates, fang tips and rivets are single pixels", names = { "sunlight", "twilight", "midnight", "abyssal", "hadal" }, frames = {
            {
                "....................",
                "......00000000......",
                "....0077n77n8800....",
                "...0777n77n777880...",
                "..0777n66666688860..",
                "..0777611111178860..",
                ".077761111111178860.",
                ".077611111111117860.",
                ".077611111111117860.",
                ".087611111111117650.",
                ".087611111111117650.",
                ".086611111111117650.",
                ".086611111111117650.",
                ".086661111111176550.",
                "..0866611111176550..",
                "..0866677777765550..",
                "...06666666655550...",
                "....006665555500....",
                "......00000000......",
                "....................",
            },
            {
                ".........00.........",
                "........0nn0........",
                ".......00nn00.......",
                ".....00nnnnmm00.....",
                "....0nnllllllmm0....",
                "...0nnl111111mml0...",
                "...0nl11111111ml0...",
                "..0nl1111111111ml0..",
                ".00nl1111111111ml00.",
                "0mmml1111111111mlll0",
                "0mmml1111111111mlkk0",
                ".00ml1111111111nk00.",
                "..0ml1111111111nk0..",
                "...0ml11111111nk0...",
                "...0mll111111nlk0...",
                "....0llnnnnnnkk0....",
                ".....00lllkkk00.....",
                ".......00ll00.......",
                "........0kk0........",
                ".........00.........",
            },
            {
                ".........00.........",
                "........0ii0........",
                "......00iiih00......",
                ".....0iiiiihhh0.....",
                "....0Higggggghh0....",
                "...0iig111111hhC0...",
                "...0wg11111111hh0...",
                "..0ig1111111111hm0..",
                "..0Cg1111111111hh0..",
                "..0hg1111111111hl0..",
                "..0mg1111111111hf0..",
                "..0hg1111111111iH0..",
                "..0lg1111111111if0..",
                "...0hg11111111iS0...",
                "...0Hgg111111iff0...",
                "....0ggiiiiiifv0....",
                ".....0gggfffff0.....",
                "......00gfff00......",
                "........0ff0........",
                ".........00.........",
            },
            {
                "....................",
                ".........00.........",
                "...00..00xw00..00...",
                "...0700ttwvss0070...",
                "....0ttrrrrrrss0....",
                "...0ttr111111ssr0...",
                "...0tr11111111sr0...",
                "..0tr1111111111sr0..",
                ".00tr1111111111sr00.",
                "070sr1111111111sq060",
                "060sr1111111111sq060",
                ".00sr1111111111tq00.",
                "..0sr1111111111tq0..",
                "...0sr11111111tq0...",
                "...0srr111111trq0...",
                "....0rrttttttqq0....",
                "...0700rrrqqq0060...",
                "...00..000000..00...",
                "........0760........",
                ".........00.........",
            },
            {
                "...0..0..00..0..0...",
                "..0x00x00xx00w00w0..",
                ".0xxxxxxxxxxwwwwww0.",
                ".0xwwwwwwwwwwwwwvv0.",
                ".0xwuwwvvvvvvwwuwv0.",
                ".0xwwwv111111wwwvv0.",
                ".0xwwv11111111wwvv0.",
                ".0xwv1111111111wvv0.",
                ".0xwv1111111111wvv0.",
                ".0wwv1111111111wvu0.",
                ".0wwv1111111111wvu0.",
                ".0wvv1111111111xvu0.",
                ".0wvv1111111111xvu0.",
                ".0wvvv11111111xvuu0.",
                ".0wvvvv111111xxvuu0.",
                "..0vvvvxxxxxxvuuu0..",
                "...0vvvvvvuuuuuu0...",
                "....00vvvuuuuu00....",
                "......00ukku00......",
                "........0000........",
            },
        } },
    },
}
