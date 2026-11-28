local Sprites = require("sprites")

local Q = math.pi / 2

return {
    ["headings map velocity to the drawn frame and a quarter turn"] = function(t)
        local cases = {
            { 0, 1, 1, 0 },          -- south: frame S, no turn
            { -1, 0, 1, Q },         -- west: S turned once
            { 0, -1, 1, 2 * Q },     -- north
            { 1, 0, 1, 3 * Q },      -- east
            { -0.383, 0.924, 2, 0 }, -- south-south-west: frame SSW
            { -0.707, 0.707, 3, 0 }, -- south-west: frame SW
            { -0.924, 0.383, 4, 0 }, -- west-south-west: frame WSW
            { 0.707, 0.707, 3, 3 * Q },  -- south-east: SW turned three times
        }
        for _, c in ipairs(cases) do
            local frame, rot = Sprites.heading(c[1], c[2])
            t.eq(frame, c[3], string.format("frame for (%g, %g)", c[1], c[2]))
            t.near(rot, c[4], 1e-9, string.format("turn for (%g, %g)", c[1], c[2]))
        end
    end,

    ["a stationary flyer faces south"] = function(t)
        local frame, rot = Sprites.heading(0, 0)
        t.eq(frame, 1); t.eq(rot, 0)
    end,
}
