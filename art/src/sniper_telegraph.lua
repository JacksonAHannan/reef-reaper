-- Sniper telegraph line: a 1 px wide segment tiled along the aim line while
-- the Sniper charges. Dashed so it never reads as a bullet; the second
-- frame brightens and slides the dash (pulse).
return {
    frameW = 1, frameH = 4,
    pivot = { 0, 0 },
    anims = {
        { name = "pulse", loop = true, durations = { 110, 90 }, frames = {
            { "r", "r", ".", "." },
            { ".", "x", "w", "." },
        } },
    },
}
