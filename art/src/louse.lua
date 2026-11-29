-- louse: an ally, an item's companion of the creature.
-- A carrion louse (the Carrion Lice item): a pale segmented louse with a mint
-- stripe. idle scuttles its legs and twitches its feelers (3 frames, 90 ms);
-- idle_glow lights the eyes amber.
-- Allies read apart from the enemies: the player's own mint, ivory and amber
-- light, never the enemies' blue and magenta. Facing up like the fish
-- (meta.faces); the code turns it to its heading.
-- Frame 6x6, pivot (3,3), hitbox 1,1 4x4.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/louse.pxo is the master copy. This file is
-- derived from it with `lovec art/tool --from-pxo=louse` (rows copied
-- unchanged; only this header, the pivot, hitbox, meta and the loop/particles
-- flags added). Never run `--pxo-only=louse` or `--pxo-force`.
return {
    frameW = 6, frameH = 6,
    pivot = { 3, 3 },
    hitbox = { x = 1, y = 1, w = 4, h = 4 },
    meta = { faces = "up" },
    anims = {
        { name = "idle", loop = true, particles = "the tail fork's tips and antenna tips", durations = { 90, 90, 90 }, frames = {
            {
                ".6..6.",
                "..77..",
                "576655",
                ".6c65.",
                "566555",
                "..55..",
            },
            {
                ".6..6.",
                "..77..",
                ".7665.",
                "56c655",
                ".6655.",
                "..55..",
            },
            {
                "6....6",
                ".6776.",
                "576655",
                ".6c65.",
                "566555",
                "..55..",
            },
        } },
        { name = "idle_glow", loop = true, particles = "eyes and glints are single pixels", durations = { 90, 90, 90 }, frames = {
            {
                "......",
                "..xx..",
                "......",
                "......",
                "......",
                "......",
            },
            {
                "......",
                "..xx..",
                "......",
                "......",
                "......",
                "......",
            },
            {
                "......",
                "..xx..",
                "......",
                "......",
                "......",
                "......",
            },
        } },
    },
}
