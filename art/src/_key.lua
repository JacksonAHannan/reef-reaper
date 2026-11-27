-- Default char key shared by every source in art/src.
--
-- One character = one named color from art/palette.lua; "." is transparent.
-- Within each hue family a later character is a lighter step, so a grid can
-- be read as a value map: digits are the neutral ramp, a-e mint, f-i violet,
-- p-t coral, u-x amber. A source may add or override entries in its own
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
}
