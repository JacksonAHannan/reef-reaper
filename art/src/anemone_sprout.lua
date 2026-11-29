-- anemone_sprout: an ally, an item's companion of the creature.
-- A planted anemone (the Anemone Seed item): a mint column on a rooted disc, a
-- crown of tentacles. It stays put; idle sways the crown gently (3 frames, 300
-- ms); idle_glow lights the tentacle tips amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 13x13, pivot (6,6), hitbox 3,1 7x11.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/anemone_sprout.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=anemone_sprout` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=anemone_sprout` or `--pxo-force`.
return {
    frameW = 13, frameH = 13,
    pivot = { 6, 6 },
    hitbox = { x = 3, y = 1, w = 7, h = 11 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 300, 300, 300 }, frames = {
            {
                "...e.e.e.e...",
                "..e.d.d.d.e..",
                "...dd.d.dd...",
                "..d.ddddd.d..",
                "....dcdcd....",
                ".....ddd.....",
                ".....dcd.....",
                ".....ddc.....",
                ".....dcc.....",
                "....ccccc....",
                "...c7ccc7c...",
                "..ccccccccc..",
                "...bbbbbbb...",
            },
            {
                "....e.e.e.e..",
                "...e.d.d.d.e.",
                "....dd.d.dd..",
                "...d.ddddd.d.",
                "....dcdcd....",
                ".....ddd.....",
                ".....dcd.....",
                ".....ddc.....",
                ".....dcc.....",
                "....ccccc....",
                "...c7ccc7c...",
                "..ccccccccc..",
                "...bbbbbbb...",
            },
            {
                "..e.e.e.e....",
                ".e.d.d.d.e...",
                "..dd.d.dd....",
                ".d.ddddd.d...",
                "....dcdcd....",
                ".....ddd.....",
                ".....dcd.....",
                ".....ddc.....",
                ".....dcc.....",
                "....ccccc....",
                "...c7ccc7c...",
                "..ccccccccc..",
                "...bbbbbbb...",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 300, 300, 300 }, frames = {
            {
                "...x.x.x.x...",
                "..x.......x..",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
            },
            {
                "....x.x.x.x..",
                "...x.......x.",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
            },
            {
                "..x.x.x.x....",
                ".x.......x...",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
                ".............",
            },
        } },
    },
}
