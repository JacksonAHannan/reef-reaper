-- The squid boss's feeding tentacles: one link of the long stalk (rigged
-- parts, see STYLE.md "Squid boss (rigged parts)"). Hand-drawn in Pixelorama:
-- art/pxo/boss_squid_tentacle.pxo is the master (layers body and glow); this
-- file is its --from-pxo import, rows unchanged. Each piece points along +x
-- from the pivot; the next joint is 10 px on (meta.link). The club at the
-- end is its own sheet, boss_squid_club (one frame size per sheet).
--   body    a thin crimson stalk, 3 px (coral_mid edges round coral_dark).
--   link    the stalk; its glow one dim photophore.
--   tell    lit magenta along its axis, brighter beads every 4 px.
--   strike  lit ember, the beads pale-hot.
--   stump   torn off: raw coral at the end.
return {
    frameW = 20, frameH = 12,
    pivot = { 2, 6 },
    meta = { link = 10 },
    anims = {
        { name = "link", loop = true, darkEdges = "a chain piece: its cut ends sit under the next link", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "rrrrrrrrrrrr........",
                "qqqqqqqqqqqq........",
                "rrrrrrrrrrrr........",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "tell", loop = true, darkEdges = "a chain piece: its cut ends sit under the next link", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "rrrrrrrrrrrr........",
                "qqqqqqqqqqqq........",
                "rrrrrrrrrrrr........",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "strike", loop = true, darkEdges = "a chain piece: its cut ends sit under the next link", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "rrrrrrrrrrrr........",
                "qqqqqqqqqqqq........",
                "rrrrrrrrrrrr........",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "stump", loop = true, darkEdges = "a chain piece: its cut ends sit under the next link", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "rrrrrrs.............",
                "qqqqqqts............",
                "rrrrrrs.............",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "link_glow", loop = true, particles = "single-pixel lights", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "......k.............",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "tell_glow", loop = true, particles = "single-pixel lights", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "GGGIGGGGIGGGI.......",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "strike_glow", loop = true, particles = "single-pixel lights", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "SSSTSSSSTSSST.......",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
        { name = "stump_glow", loop = true, particles = "single-pixel lights", durations = { 600 }, frames = {
            {
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
                "......u.............",
                "....................",
                "....................",
                "....................",
                "....................",
                "....................",
            },
        } },
    },
}
