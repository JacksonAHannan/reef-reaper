-- Meat chunks: what a kill actually drops. Each piece is torn off the fish
-- it came from, so the meat says what was eaten. One animation per enemy
-- type; its 3 frames are static variants, not an animation: the game keeps
-- one variant per piece (from its random phase) and never cycles them, so
-- the frames are labelled with names instead of durations.
--
-- Raw and dark, not cartoony: coral_dark and coral_deep wet interiors, torn
-- rims in coral_mid and amber_dark (the darkest reds that pass the edge
-- rule), only a pixel or two of coral as a wet glint, bone in ivory, haze and
-- steel. Silhouettes are ragged and irregular; each keeps its species' tell.
--
-- 9x9 frames, pivot (4,4), no hitbox: the game draws them at the centre.
-- The tumbling `meat` entity stays as the fallback.
return {
    frameW = 9, frameH = 9,
    pivot = { 4, 4 },
    anims = {
        -- gnasher: a lower-jaw arc with its zigzag teeth, a corner fang on a scrap of lip, a flank with the amber_light eye
        { name = "drone", names = { "jaw_arc", "corner_fang", "eye_flank" }, frames = {
            {
                ".........",
                "..7.7.7..",
                ".r7r7r7s.",
                "rsrsssssr",
                "uqqrqqrqu",
                "uqpqqpqqr",
                ".uquqpqu.",
                "..u.uuu..",
                ".........",
            },
            {
                ".........",
                ".7.......",
                ".77r.....",
                ".7rsr....",
                "..rssru..",
                "..uqqqr..",
                "...uqpqu.",
                "....uqqr.",
                ".....uu..",
            },
            {
                ".........",
                "...rr....",
                "..rssr.r.",
                ".rsxsrrsr",
                ".rssqqqr.",
                "..rqpqqu.",
                "..uqqpu..",
                "...uuu...",
                ".........",
            },
        } },
        -- lancer: a beak segment with needle teeth, a blade fin torn at the root, a ridge chunk with the red eye
        { name = "diver", names = { "beak", "blade_fin", "ridge_eye" }, frames = {
            {
                "....7....",
                "...7uv7..",
                "....vw...",
                "...7uv7..",
                "....vwu..",
                "...uqqu..",
                "...uqpqu.",
                "....uuu..",
                ".........",
            },
            {
                ".........",
                ".v.......",
                ".vu......",
                "..vu.....",
                "..vwu....",
                "...vwu...",
                "...uqqu..",
                "....uqpu.",
                ".....uu..",
            },
            {
                ".........",
                "...vwu...",
                "..uvwxu..",
                "..vrwxv..",
                "..vwwxvu.",
                "..uqqqqu.",
                ".uqpupqu.",
                "..uu.uu..",
                ".........",
            },
        } },
        -- bonehelm: a bone plate over raw flesh, the shard with the eye socket, a cracked angular shard
        { name = "plated", names = { "plate_shard", "eye_socket", "cracked_shard" }, frames = {
            {
                ".........",
                ".7777....",
                ".76665...",
                ".7664655.",
                ".766665..",
                ".r5555r..",
                ".uqqpqur.",
                "..uquu...",
                "...u.....",
            },
            {
                ".........",
                "..777....",
                ".7665....",
                ".7rp65...",
                ".7pp65...",
                "..5555...",
                "..rqqr...",
                "...uuu...",
                ".........",
            },
            {
                ".........",
                ".....7...",
                "....765..",
                "...7645..",
                "..76465..",
                ".766455..",
                ".r5555r..",
                "..uquqqu.",
                "...u.uu..",
            },
        } },
        -- lanternmaw: the severed lure (dimmed) on a torn stalk, a crooked fang in its gum, a jowl with fangs
        { name = "sniper", names = { "lure", "fang", "jowl" }, frames = {
            {
                ".........",
                "...wv....",
                "..wx7u...",
                "..vwvu...",
                "...vu....",
                "....r....",
                "....rr...",
                "...uupu..",
                "...u.u...",
            },
            {
                "...7.....",
                "...7.....",
                "...77....",
                "....7....",
                "...r7r...",
                "..rqqqr..",
                "..uqpqu..",
                "...uuu...",
                ".........",
            },
            {
                ".........",
                ".r.7..7..",
                ".rr7rr7r.",
                "rqqrqqqqr",
                "uqpqqpqqu",
                ".uquqqqu.",
                "..u.uuu..",
                ".........",
                ".........",
            },
        } },
        -- gulper: a curled pouch strip with needle teeth, the whip tail tip with its light, a torn belly flap with a bone
        { name = "mothership", names = { "pouch_strip", "tail_tip", "belly_flap" }, frames = {
            {
                ".........",
                "7.7.7....",
                "7.7.7.7..",
                "rsrsrs7..",
                "uqqqqrrs.",
                ".uqpqqqr.",
                "..uuqpqu.",
                "....uuqr.",
                ".....uu..",
            },
            {
                ".........",
                ".........",
                "......xw.",
                ".....rw..",
                "....rr...",
                "..urr....",
                ".uqqr....",
                ".uqpu....",
                "..uu.....",
            },
            {
                ".........",
                "..t.tt...",
                ".tt7tst..",
                ".t67sqt..",
                ".ts7qqr..",
                "..rqpqr..",
                ".uquuu.r.",
                "..u..uu..",
                ".........",
            },
        } },
    },
}
