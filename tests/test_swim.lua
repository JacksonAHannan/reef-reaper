local Swim = require("swim")

local UP = -math.pi / 2

local function linkLen(c, i)
    local dx, dy = c.x[i] - c.x[i - 1], c.y[i] - c.y[i - 1]
    return math.sqrt(dx * dx + dy * dy)
end

return {
    ["wrap keeps angles in (-pi, pi]"] = function(t)
        t.near(Swim.wrap(3 * math.pi), math.pi, 1e-9)
        t.near(Swim.wrap(-3 * math.pi / 2), math.pi / 2, 1e-9)
        t.near(Swim.wrap(0.5), 0.5, 1e-12)
    end,

    ["a new spine hangs straight back from its head"] = function(t)
        local c = Swim.new(6, 10, 0.5, 100, 200, UP)
        t.near(c.x[6], 100, 1e-9)
        t.near(c.y[6], 250, 1e-9, "the tail is 5 links below a head facing up")
    end,

    ["links keep their length and bend no more than the limit, however the head moves"] = function(t)
        local c = Swim.new(8, 12, 0.45, 0, 0, UP)
        local hx, hy, ang = 0, 0, UP
        for step = 1, 400 do
            -- A wild path: circles, reversals and jumps.
            ang = ang + math.sin(step * 0.37) * 0.9
            hx = hx + math.cos(ang) * 9 + ((step % 50 == 0) and 40 or 0)
            hy = hy + math.sin(ang) * 9
            Swim.resolve(c, hx, hy, ang, 1 / 60, 2)
            for i = 2, c.n do
                t.near(linkLen(c, i), 12, 1e-6, "link " .. i)
                t.ok(math.abs(Swim.wrap(c.ang[i] - c.ang[i - 1])) <= 0.45 + 1e-9, "bend at " .. i)
            end
        end
    end,

    ["a head swimming straight ahead keeps the body straight"] = function(t)
        local c = Swim.new(6, 10, 0.5, 0, 0, UP)
        for step = 1, 30 do Swim.resolve(c, 0, -step * 4, UP, 1 / 60, 0) end
        for i = 1, c.n do t.near(c.x[i], 0, 1e-9, "joint " .. i .. " stays on the line") end
    end,

    ["turning the head curls the body, and it relaxes straight again"] = function(t)
        local c = Swim.new(6, 10, 0.5, 0, 0, UP)
        -- Swing the head right while barely moving: the tail lags into a C.
        local ang = UP
        for _ = 1, 10 do
            ang = Swim.turnToward(ang, 0, 0.12)
            Swim.resolve(c, 0, 0, ang, 1 / 60, 0)
        end
        local curl = math.abs(Swim.wrap(c.ang[c.n] - c.ang[1]))
        t.ok(curl > 0.5, "the tail lags behind the head's turn")
        -- Hold the head still and let it settle.
        for _ = 1, 240 do Swim.resolve(c, 0, 0, ang, 1 / 60, 4) end
        t.ok(math.abs(Swim.wrap(c.ang[c.n] - c.ang[1])) < 0.05, "and it straightens out at rest")
    end,

    ["a strafing creature stays upright, its tail trailing a little"] = function(t)
        local c = Swim.new(6, 16, 0.5, 0, 0, UP)
        local x = 0
        for _ = 1, 120 do                       -- 2 s strafing right at 340 px/s
            local dx = 340 / 60
            x = x + dx
            Swim.translate(c, dx, 0, 0.1)         -- the rig's values (main.lua fx.stepRig)
            Swim.resolve(c, x, 0, UP, 1 / 60, 12)
        end
        local tailAngle = math.abs(Swim.wrap(c.ang[c.n] - UP))
        t.ok(tailAngle > 0.05, "the tail trails the strafe")
        t.ok(tailAngle < 0.6, "but the body does not lie down sideways")
        -- Without the split (pure follow-the-leader) it would lie down.
        local d = Swim.new(6, 16, 0.5, 0, 0, UP)
        x = 0
        for _ = 1, 120 do x = x + 340 / 60; Swim.resolve(d, x, 0, UP, 1 / 60, 12) end
        t.ok(math.abs(Swim.wrap(d.ang[d.n] - UP)) > 1.0, "the plain chain curls sideways")
    end,

    ["turnToward never overshoots and takes the short way round"] = function(t)
        t.near(Swim.turnToward(0, 1, 0.3), 0.3, 1e-12)
        t.near(Swim.turnToward(0, 0.1, 0.3), 0.1, 1e-12)
        -- From 3 to -3 the short way is +0.283 rad, across the pi seam.
        t.near(Swim.turnToward(3, -3, 0.1), 3.1, 1e-9, "clamped, heading across the seam")
        t.near(Swim.wrap(Swim.turnToward(3, -3, 0.5)), -3, 1e-9, "and arriving when within a step")
    end,

    ["the fish wave is small at the head and largest at the tail"] = function(t)
        t.near(Swim.envelope("fish", 0), 1.4 * 0.02, 1e-12)
        t.near(Swim.envelope("fish", 1), 1.4 * 0.10, 1e-12)
        t.ok(Swim.envelope("fish", 0.25) < Swim.envelope("fish", 0), "a node behind the head barely moves")
        t.ok(Swim.envelope("eel", 0.5) > Swim.envelope("fish", 0.5), "an eel swings along its whole length")
    end,

    ["the wave travels from head to tail"] = function(t)
        local c = Swim.new(9, 5, 0.5, 0, 0, UP)
        -- Where joint 3 is now, joint 4 is a moment later.
        local now3 = Swim.offset(c, 3, "eel", 40, 1) / Swim.envelope("eel", 2 / 8)
        local lambdaPhase = 2 * math.pi * (1 / 8) / Swim.LAMBDA.eel
        Swim.advance(c, lambdaPhase / (2 * math.pi * 2), 2)
        local later4 = Swim.offset(c, 4, "eel", 40, 1) / Swim.envelope("eel", 3 / 8)
        t.near(later4, now3, 1e-9)
    end,
}
