-- Orbit Defender / Reef Reaper palette (44 colors: the original 26, the
-- bioluminescent glow ramps added 2026-11-28 for the psychedelic enemies, and
-- three card-art steps added 2026-11-30 with the owner's approval: shaft,
-- acid_deep and bone_warm).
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
    -- bone: the warm mid-tone of the card emblems' bone (2026-11-30)
    "bone_warm",
    -- mint: player family
    "mint_deep", "mint_dark", "mint_mid", "mint", "mint_light",
    -- coral: enemy family (primary)
    "coral_deep", "coral_dark", "coral_mid", "coral", "coral_light",
    -- amber: enemy family (secondary), rewards, scrap
    "amber_dark", "amber_mid", "amber", "amber_light",
    -- violet: new accent for Cores and the epic rarity
    "violet_deep", "violet_dark", "violet", "violet_light",
    -- bioluminescence (enemy light; see STYLE.md "Bioluminescent enemies").
    -- glow is home (deep-sea cyan-blue, bluer than the player's mint);
    -- magenta, acid and ember are signals; nothing here is brighter than
    -- ivory, so the player's globs stay the brightest small things.
    "shaft", "glow_deep", "glow_dark", "glow_mid", "glow", "glow_light",
    "magenta_dark", "magenta_mid", "magenta", "magenta_light",
    "acid_deep", "acid_dark", "acid_mid", "acid",
    "ember_dark", "ember", "ember_light",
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

    bone_warm    = "#D9D2BC", -- card art: warm bone between haze and ivory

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

    shaft         = "#12223F", -- interior only; card art: light shafts, a step between bg and glow_deep
    glow_deep     = "#0A2E5C", -- interior only
    glow_dark     = "#0F5A99",
    glow_mid      = "#1FA0E6",
    glow          = "#4FD8FF",
    glow_light    = "#A8E6FF", -- lowered from the research's #D2F8FF to stay below ivory

    magenta_dark  = "#7A1A7E", -- interior only
    magenta_mid   = "#D63BD0",
    magenta       = "#FF5FE0",
    magenta_light = "#FFB8F0",

    acid_deep     = "#183A2A", -- interior only; card art: the shadow of acid and teal flesh
    acid_dark     = "#2E6A1E",
    acid_mid      = "#5FC22A",
    acid          = "#9BFF3C", -- no lighter step: acid is already near ivory's brightness

    ember_dark    = "#7A0F22", -- interior only
    ember         = "#FF2E3F", -- the only red light: danger
    ember_light   = "#FFC4CC",
}

P.ramps = {
    { name = "navy",   colors = { "void", "panel", "bg", "rule", "slate", "steel", "haze", "ivory" } },
    { name = "mint",   colors = { "mint_deep", "mint_dark", "mint_mid", "mint", "mint_light" } },
    { name = "coral",  colors = { "coral_deep", "coral_dark", "coral_mid", "coral", "coral_light" } },
    { name = "amber",  colors = { "amber_dark", "amber_mid", "amber", "amber_light" } },
    { name = "violet", colors = { "violet_deep", "violet_dark", "violet", "violet_light" } },
    { name = "glow",    colors = { "shaft", "glow_deep", "glow_dark", "glow_mid", "glow", "glow_light" } },
    { name = "magenta", colors = { "magenta_dark", "magenta_mid", "magenta", "magenta_light" } },
    { name = "acid",    colors = { "acid_deep", "acid_dark", "acid_mid", "acid" } },
    { name = "ember",   colors = { "ember_dark", "ember", "ember_light" } },
    -- bone: the card emblems' warm bone ramp (shared colours plus bone_warm)
    { name = "bone",    colors = { "slate", "steel", "haze", "bone_warm", "ivory" } },
    -- prism: the comb-row hue ladder, all shared colours (no new entries)
    { name = "prism",   colors = { "ember", "amber_mid", "amber", "acid", "glow", "glow_mid", "violet", "magenta" } },
}

return P
