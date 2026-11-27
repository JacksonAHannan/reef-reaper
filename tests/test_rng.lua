local RNG = require("rng")

return {
    ["same seed gives the same sequence"] = function(t)
        local a, b = RNG.new(12345), RNG.new(12345)
        for i = 1, 200 do
            t.eq(a:random(), b:random(), "draw " .. i)
        end
    end,

    ["different seeds diverge"] = function(t)
        local a, b = RNG.new(1), RNG.new(2)
        local same = 0
        for _ = 1, 50 do
            if a:random() == b:random() then same = same + 1 end
        end
        t.ok(same < 50, "seeds 1 and 2 produced identical streams")
    end,

    ["random() stays in [0, 1)"] = function(t)
        local r = RNG.new(7)
        for _ = 1, 5000 do
            local v = r:random()
            t.ok(v >= 0 and v < 1, "out of range: " .. v)
        end
    end,

    ["random(n) covers 1..n and nothing else"] = function(t)
        local r = RNG.new(99)
        local seen = {}
        for _ = 1, 4000 do
            local v = r:random(6)
            t.ok(v >= 1 and v <= 6 and v == math.floor(v), "bad value " .. v)
            seen[v] = true
        end
        for face = 1, 6 do t.ok(seen[face], "never rolled " .. face) end
    end,

    ["random(m, n) is inclusive"] = function(t)
        local r = RNG.new(3)
        local lo, hi = math.huge, -math.huge
        for _ = 1, 4000 do
            local v = r:random(-2, 2)
            if v < lo then lo = v end
            if v > hi then hi = v end
        end
        t.eq(lo, -2)
        t.eq(hi, 2)
    end,

    ["empty interval errors"] = function(t)
        t.errors(function() RNG.new(1):random(5, 4) end, "empty interval")
    end,

    ["zero and negative seeds still work"] = function(t)
        for _, seed in ipairs({ 0, -1, 2147483647, 1e12 }) do
            local v = RNG.new(seed):random()
            t.ok(v >= 0 and v < 1, "seed " .. seed .. " gave " .. tostring(v))
        end
    end,
}
