-- Meat chunks: what a kill drops, a piece torn off the creature it came from,
-- so the meat says what was eaten. One animation per enemy type; its 3 frames
-- are static variants (named, not timed): the game keeps one per piece and
-- never cycles them.
--
-- Redrawn 2026-11-28 for the bioluminescent enemies: bell wedges, torn
-- lappets, comb-row strips, helmet shards, a dying ember organ, colony bells.
-- Raw and dark (ember_dark, coral_dark, coral_deep, glow_deep) with torn rims
-- in amber_dark for flesh and glow_dark for jelly; at most a pixel or three
-- of fading light, so meat never outshines a living enemy. 9x9 frames, pivot
-- (4,4), no hitbox (drawn at the centre). The tumbling `meat` entity stays as
-- the fallback.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        -- pinwheel: a wedge of the dark red bell with torn lappets, a lappet with a tentacle root, the stomach disk
        { name = "drone", names = { "bell_wedge", "lappet", "stomach" }, particles = "a dying light is a single pixel", frames = {
            {
                ".........",
                "...uuuu..",
                "..uqRRqu.",
                ".uqRRpRqu",
                ".uRRpRRqu",
                ".kqkqkqk.",
                "..u.u.ul.",
                ".........",
                ".........",
            },
            {
                ".........",
                "..uuu....",
                ".uqRqu...",
                ".kquRqk..",
                "..u.uuqu.",
                "....k.uk.",
                ".....k...",
                "......l..",
                ".........",
            },
            {
                ".........",
                "...uuu...",
                "..uRqRu..",
                ".uqRpRqu.",
                ".u11111u.",
                ".uRRqRRu.",
                "..uqRqu..",
                "...uku...",
                ".........",
            },
        } },
        -- prismjaw: a strip of clear body with a fading comb row, the red gut in a shred of jelly, a curve of the lip
        { name = "diver", names = { "comb_strip", "gut_sac", "lip" }, particles = "a dying light is a single pixel", frames = {
            {
                ".........",
                "..kkkk...",
                ".kjjkjk..",
                ".kjjCjjk.",
                "..kjmjjk.",
                "..kjkjk..",
                "...kjk...",
                "....k....",
                ".........",
            },
            {
                ".........",
                "...kkk...",
                "..kjRqk..",
                ".kjRqRqk.",
                ".kRqpqRk.",
                "..kqRqjk.",
                "...kjjk..",
                "....kk...",
                ".........",
            },
            {
                ".........",
                ".........",
                ".k.....k.",
                ".kk...kk.",
                "..kk.kk..",
                "..kjujk..",
                "...kkk...",
                "...l.....",
                ".........",
            },
        } },
        -- helmet: a shard of two plates and a seam, a cracked shard leaking light, a lappet with a thick tentacle root
        { name = "plated", names = { "helmet_shard", "cracked_shard", "lappet_root" }, particles = "a dying light is a single pixel", frames = {
            {
                ".........",
                "....u....",
                "...uRu...",
                "..uRqRu..",
                ".uRRqRRu.",
                ".uRqqqRu.",
                "..uuuuu..",
                ".........",
                ".........",
            },
            {
                ".........",
                "...uu....",
                "..uRRu...",
                ".uRm1Ru..",
                ".uR1mRRu.",
                "..uR1lRu.",
                "...uuuu..",
                ".........",
                ".........",
            },
            {
                ".........",
                "..uuu.uu.",
                ".uqRququ.",
                ".kquRuqk.",
                "..u.k.u..",
                "....k....",
                "....k....",
                "....l....",
                ".........",
            },
        } },
        -- ember loosejaw: the torn-out ember organ, dying; a loose jaw bone with fangs; a strip of black flank with photophores
        { name = "sniper", names = { "ember_organ", "jaw", "flank" }, particles = "a dying light is a single pixel", frames = {
            {
                ".........",
                "...uu....",
                "..uqRu...",
                ".uqRSRu..",
                ".uRSrRu..",
                "..uRRu...",
                "...uu.u..",
                ".......u.",
                ".........",
            },
            {
                ".........",
                ".5.......",
                ".65......",
                "..67.....",
                "..56.7...",
                "...56....",
                "....657..",
                ".....56..",
                ".........",
            },
            {
                ".........",
                "..kk.....",
                ".k11k....",
                ".k1l1k...",
                "..k111k..",
                "...k1l1k.",
                "....k11k.",
                ".....kk..",
                ".........",
            },
        } },
        -- colony: a swimming bell, the deflated float (dark magenta, one fading glint), a feeding polyp swollen with meat
        { name = "mothership", names = { "swim_bell", "float", "feeding_polyp" }, particles = "a dying light is a single pixel", frames = {
            {
                ".........",
                "..kkkk...",
                ".kjjjjk..",
                ".kjjkjk..",
                ".kjk.kk..",
                ".kk...k..",
                ".lk...kl.",
                ".........",
                ".........",
            },
            {
                ".........",
                "...gg....",
                "..gFFg...",
                ".gFGFFg..",
                ".gFFFFg..",
                "..gFFg...",
                "...gug...",
                "....u....",
                ".........",
            },
            {
                ".........",
                "....k....",
                "....k....",
                "...uqu...",
                "..uqrqu..",
                "..uRqRu..",
                "...uqu...",
                "....u....",
                ".........",
            },
        } },
    },
}
