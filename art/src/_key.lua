-- Default char key shared by every source in art/src.
--
-- One character = one named color from art/palette.lua; "." is transparent.
-- Within each hue family a later character is a lighter step, so a grid can
-- be read as a value map: digits are the neutral ramp, a-e mint, f-i violet,
-- p-t coral, u-x amber; j-n glow, F-I magenta, A-C acid, R-T ember; the
-- card-art steps (2026-11-30) sit beside their families: 9 shaft (between
-- bg 2 and rule 3), 8 bone_warm (between haze 6 and ivory 7), @ acid_deep
-- (before A, as in ASCII). A source may add or override entries in its own
-- `key` table, but the shared key keeps every sprite speaking one language.

return {
    ["0"] = "void",
    ["1"] = "panel",
    ["2"] = "bg",
    ["3"] = "rule",
    ["4"] = "slate",
    ["5"] = "steel",
    ["6"] = "haze",
    ["7"] = "ivory",

    a = "mint_deep",
    b = "mint_dark",
    c = "mint_mid",
    d = "mint",
    e = "mint_light",

    f = "violet_deep",
    g = "violet_dark",
    h = "violet",
    i = "violet_light",

    p = "coral_deep",
    q = "coral_dark",
    r = "coral_mid",
    s = "coral",
    t = "coral_light",

    u = "amber_dark",
    v = "amber_mid",
    w = "amber",
    x = "amber_light",

    -- bioluminescence (2026-11-28): lower case continues the ramps (j-n glow,
    -- after f-i violet); upper case mirrors a lower-case family
    j = "glow_deep",
    k = "glow_dark",
    l = "glow_mid",
    m = "glow",
    n = "glow_light",

    F = "magenta_dark",   -- F-I magenta, like f-i violet
    G = "magenta_mid",
    H = "magenta",
    I = "magenta_light",

    A = "acid_dark",      -- A-C acid
    B = "acid_mid",
    C = "acid",

    R = "ember_dark",     -- R-T ember, like r-t coral
    S = "ember",
    T = "ember_light",

    -- card-art steps (2026-11-30, the owner approved): each sits beside its
    -- family, out of strict character order
    ["9"] = "shaft",      -- light shafts: between bg (2) and rule (3)
    ["8"] = "bone_warm",  -- the emblems' warm bone: between haze (6) and ivory (7)
    ["@"] = "acid_deep",  -- acid's shadow: before A (acid_dark), as in ASCII
}
