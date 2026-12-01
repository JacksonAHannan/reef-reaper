-- The chains the big bosses' moving parts are built from (rig.lua).
local Rig = require("rig")

local function lengthsHold(t, c, eps)
    for i = 2, c.n do
        local d = math.sqrt((c.x[i] - c.x[i - 1]) ^ 2 + (c.y[i] - c.y[i - 1]) ^ 2)
        t.near(d, c.len, eps or 1e-6, "segment " .. (i - 1))
    end
end

return {
    ["a chain starts straight along its angle"] = function(t)
        local c = Rig.chain(5, 10, 100, 50, math.pi / 2)
        t.near(c.x[5], 100, 1e-9); t.near(c.y[5], 90, 1e-9, "four segments down")
        lengthsHold(t, c)
    end,

    ["following: the root leads and the body trails at its length"] = function(t)
        local c = Rig.chain(8, 12, 0, 0, 0)
        for k = 1, 60 do Rig.follow(c, k * 4, math.sin(k / 6) * 30) end
        t.near(c.x[1], 240, 1e-9, "the root where it was led")
        lengthsHold(t, c)
        t.ok(c.x[8] < c.x[1], "the tail trails behind")
    end,

    ["swinging: the root stays pinned and the chain settles to its pose"] = function(t)
        local c = Rig.chain(6, 10, 0, 0, 0)
        local pose = { 0.2, 0.2, 0.2, 0.2, 0.2 }
        for _ = 1, 400 do Rig.swing(c, 1 / 120, 0, 0, 0, pose, 0.35, 0.9) end
        t.near(c.x[1], 0, 1e-9); t.near(c.y[1], 0, 1e-9)
        lengthsHold(t, c)
        local a = math.atan2(c.y[6] - c.y[5], c.x[6] - c.x[5])
        t.near(a, 1.0, 0.05, "the last segment turned by the bends' sum")
    end,

    ["a sweep whips: the tip trails the root, then carries on past it and snaps back"] = function(t)
        local c = Rig.chain(20, 14, 0, 0, 0)
        local dt = 1 / 120
        for _ = 1, 240 do Rig.swing(c, dt, 0, 0, -1.2, nil, 0.5, 0.9) end   -- held back
        local sweep, time = 2.4, 0.4
        local steps = math.floor(time / dt)
        local function tipAngle() return math.atan2(c.y[c.n] - c.y[c.n - 1], c.x[c.n] - c.x[c.n - 1]) end
        local trail, past = 0, -math.huge
        for s = 1, steps + 90 do
            local u = math.min(1, s / steps)
            local root = -1.2 + sweep * u * u
            Rig.swing(c, dt, 0, 0, root, nil, 0.5, 0.9)
            if s == math.floor(steps * 0.8) then trail = root - tipAngle() end
            if s > steps then past = math.max(past, tipAngle() - root) end
        end
        t.ok(trail > 0.2, "mid-sweep the tip trails by " .. string.format("%.2f", trail) .. " rad")
        t.ok(past > 0.05, "then overshoots the root's stop by " .. string.format("%.2f", past) .. " rad")
        t.near(tipAngle(), 1.2, 0.05, "and settles")
        lengthsHold(t, c)
    end,

    ["a box touches the chain where a capsule round a segment reaches it"] = function(t)
        local c = Rig.chain(4, 20, 0, 0, 0)                               -- (0,0) to (60,0)
        t.eq(Rig.hits(c, 25, 5, 10, 10, 6), 2, "within 6 px of the second segment")
        t.eq(Rig.hits(c, 25, 9, 10, 10, 6), nil, "9 px off: clear")
        t.eq(Rig.hits(c, 25, 9, 10, 10, function(i) return 10 end), 2, "thicker there")
        t.eq(Rig.hits(c, -5, -5, 70, 10, 1), 1, "a box across it")
    end,
}
