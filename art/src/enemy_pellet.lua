-- Enemy shot (enemy_pellet): a glob of venom, not energy. A glossy droplet
-- with an ivory wet glint and a dark belly. It blinks between a hot frame
-- (the glint) and a cool one (the membrane wobbles) so it stays the most
-- visible thing on a busy screen. Same frame, pivot, hitbox, timing.
-- Magenta (2026-12-05, research/projectile-clarity.md R4, art/QUEUE.md job
-- 6): hostile fire is magenta, so the body is magenta_mid rim, magenta fill,
-- magenta_light hot spot and a magenta_dark belly, never the coral of the
-- meat it used to share. Each step keeps the old one's value (the code's
-- recolor tint works by brightness, so tinted shots look as before; the
-- untinted fallback and the sprite itself now read as hostile fire).
-- HAND-DRAWN IN PIXELORAMA: art/pxo/enemy_pellet.pxo is the master copy.
-- This file is derived from it with `lovec art/tool --from-pxo=enemy_pellet`
-- (rows copied unchanged; only this header, the pivot, hitbox and the loop
-- flag added). Never run `--pxo-only=enemy_pellet` or `--pxo-force`.
return {
    frameW = 5, frameH = 5,
    pivot = { 2, 2 },
    hitbox = { x = 1, y = 1, w = 3, h = 3 },
    anims = {
        { name = "fly", loop = true, durations = { 90, 70 }, frames = {
            {
                ".GHG.",
                "GI7HG",
                "GHHHG",
                "GHFFG",
                ".GGG.",
            },
            {
                ".GGG.",
                "GHIHG",
                "GHHHG",
                "GFHFG",
                ".GGG.",
            },
        } },
    },
}
