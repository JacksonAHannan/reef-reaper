-- The pools' fish (traits.lua Traits.poolFish, W79): with many pools the
-- fish are bucketed by cell, and each pool must find the same fish in the
-- same order as a scan of the whole list.
local Traits = require("traits")
local H = require("helpers")

-- A random school, some far off the world's edges.
local function school(seed, n)
    local rng = love.math.newRandomGenerator(seed)
    local list = {}
    for i = 1, n do
        list[i] = { cx = rng:random() * 2400 - 300, cy = rng:random() * 1500 - 200, id = i }
    end
    return list, rng
end

-- A run at wave 9 with its fish acted on by many pools of every kind.
local function pooledRun(bucketMin)
    local keep = Traits.POOL_BUCKET_MIN
    Traits.POOL_BUCKET_MIN = bucketMin
    local g = H.startAtWave(9, 23)
    H.run(g, 4)                                      -- (the school arrives)
    local rng = love.math.newRandomGenerator(5)
    local pools = g.trait.pools
    for i = 1, 60 do
        local a = g.aliens[(i * 7) % #g.aliens + 1]
        local kind = ({ "acid", "blood", "wake", "crush" })[i % 4 + 1]
        pools[#pools + 1] = { x = a.cx + rng:random(-30, 30), y = a.cy + rng:random(-30, 30), t = 2 + rng:random() * 3, life = 5,
            dps = 3, kind = kind, acid = kind == "acid" or nil, corrode = (i % 3 == 0) and 1 or nil,
            src = "rank:ACID", r = 20 + rng:random() * 60 }
    end
    H.run(g, 3)
    Traits.POOL_BUCKET_MIN = keep
    local out = { #g.aliens, g.run.kills, math.floor(g.score or 0) }
    for _, a in ipairs(g.aliens) do
        out[#out + 1] = string.format("%s %.9g %.9g %.9g %.9g", a.type, a.hp or 0, a.slowT or 0, a.cx, a.cy)
    end
    return table.concat(out, "|")
end

return {
    ["a pool's fish are every fish within its reach, in the list's order"] = function(t)
        for seed = 1, 20 do
            local aliens, rng = school(seed, 30 + seed * 10)
            Traits.bucketFish(aliens)
            for _ = 1, 25 do
                local x, y, r = rng:random() * 2000, rng:random() * 1200, 10 + rng:random() * 150
                local near, n = Traits.poolFish(aliens, x, y, r)
                -- Every fish within r is there, and they come in list order.
                local pos = {}
                for k = 1, n do pos[near[k]] = k end
                local last = 0
                for i, a in ipairs(aliens) do
                    local dx, dy = a.cx - x, a.cy - y
                    if dx * dx + dy * dy <= r * r then
                        t.ok(pos[a], string.format("seed %d: fish %d within %.0f px was missed", seed, i, r))
                    end
                end
                for k = 1, n do
                    t.ok(near[k].id > last, "the pool's fish keep the list's order")
                    last = near[k].id
                end
            end
        end
    end,
    ["a run's pools hurt the same fish with or without the cells"] = function(t)
        local plain = pooledRun(math.huge)
        local bucketed = pooledRun(1)
        t.ok(#plain > 40, "the run had fish")
        t.eq(bucketed, plain)
    end,
}
