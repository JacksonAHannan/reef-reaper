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

    ["a mutation's pivot pixel lands on the ship's socket pixel"] = function(t)
        local s = Sprites.SCALE
        -- Host 23 px wide drawn at (100, 50); socket (11, 0); mutation 5 wide, pivot (2, 9).
        local x, y, flip = Sprites.attach(100, 50, 23, false, 11, 0, 5, 2, 9, false)
        t.eq(x, 100 + 9 * s); t.eq(y, 50 - 9 * s); t.eq(flip, false)
        -- The pivot pixel's screen position equals the socket pixel's.
        t.eq(x + 2 * s, 100 + 11 * s); t.eq(y + 9 * s, 50 + 0 * s)
    end,

    ["a left mutation mirrors onto the right socket"] = function(t)
        local s = Sprites.SCALE
        -- Right socket (16, 9); mutation 7 wide, pivot (6, 5): mirrored, the
        -- pivot column becomes 7 - 1 - 6 = 0.
        local x, y, flip = Sprites.attach(100, 50, 23, false, 16, 9, 7, 6, 5, true)
        t.eq(flip, true)
        t.eq(x, 100 + 16 * s); t.eq(y, 50 + 4 * s)
    end,

    ["a mirrored ship carries its mutations mirrored"] = function(t)
        local s = Sprites.SCALE
        -- Banking right mirrors the 23 px ship: socket column 6 shows at 16.
        local x, _, flip = Sprites.attach(100, 50, 23, true, 6, 9, 7, 6, 5, false)
        t.eq(flip, true)
        t.eq(x + (7 - 1 - 6) * s, 100 + 16 * s, "the pivot follows the mirrored socket")
        local _, _, flip2 = Sprites.attach(100, 50, 23, true, 16, 9, 7, 6, 5, true)
        t.eq(flip2, false, "the right-hand copy flips back")
    end,
}
