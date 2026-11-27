-- Orbit Defender palette (26 colors).
--
-- Source of truth for every sprite: art sources name these colors through the
-- char key in art/src/_key.lua, and the build tool refuses any other color.
-- Ramps are hue-shifted: shadows lean blue/violet, highlights lean warm
-- (Slynyrd, Pixelblog 1). Anchor colors from the original game are marked.
--
-- edgeMinContrast: an opaque pixel that touches transparency (a silhouette
-- edge) must have at least this WCAG contrast ratio against BG #101629, so no
-- sprite edge sinks into the play-field. Darker colors are interior-only
-- (seams, sockets, cavities). The build tool enforces this.

local P = {}

P.edgeMinContrast = 2.3

-- Ordered dark -> light inside each ramp; ramps in display order.
P.order = {
    -- navy / neutral (UI, metal, hulls)
    "void", "panel", "bg", "rule", "slate", "steel", "haze", "ivory",
    -- mint: player family
    "mint_deep", "mint_dark", "mint_mid", "mint", "mint_light",
    -- coral: enemy family (primary)
    "coral_deep", "coral_dark", "coral_mid", "coral", "coral_light",
    -- amber: enemy family (secondary), rewards, scrap
    "amber_dark", "amber_mid", "amber", "amber_light",
    -- violet: new accent for Cores and the epic rarity
    "violet_deep", "violet_dark", "violet", "violet_light",
}

P.hex = {
    void         = "#060910", -- anchor VOID (letterbox)
    panel        = "#0E1324", -- anchor PANEL
    bg           = "#101629", -- anchor BG (play-field)
    rule         = "#252F4A", -- anchor RULE
    slate        = "#3B4569",
    steel        = "#66719A",
    haze         = "#A3ABC6",
    ivory        = "#EDF0DF", -- anchor IVORY

    mint_deep    = "#183A55",
    mint_dark    = "#1E6A71",
    mint_mid     = "#36A68A",
    mint         = "#80E0A2", -- anchor MINT
    mint_light   = "#CFF5A6",

    coral_deep   = "#3D1A47",
    coral_dark   = "#79264F",
    coral_mid    = "#C63F5B",
    coral        = "#FF847C", -- anchor CORAL
    coral_light  = "#FFC7A1",

    amber_dark   = "#94453B",
    amber_mid    = "#D47F42",
    amber        = "#F1C66A", -- anchor AMBER
    amber_light  = "#FDF0A6",

    violet_deep  = "#2C2466",
    violet_dark  = "#5A3FB0",
    violet       = "#9D7FF2",
    violet_light = "#E9CCFA",
}

P.ramps = {
    { name = "navy",   colors = { "void", "panel", "bg", "rule", "slate", "steel", "haze", "ivory" } },
    { name = "mint",   colors = { "mint_deep", "mint_dark", "mint_mid", "mint", "mint_light" } },
    { name = "coral",  colors = { "coral_deep", "coral_dark", "coral_mid", "coral", "coral_light" } },
    { name = "amber",  colors = { "amber_dark", "amber_mid", "amber", "amber_light" } },
    { name = "violet", colors = { "violet_deep", "violet_dark", "violet", "violet_light" } },
}

return P
