-- A cloud's lobes in painter's order (fx_world.lua fx.cloudKey, W79): one
-- number per lobe, sorted, must give the order the old comparator gave (the
-- ring top to bottom, then the core top to bottom, ties by place).
require("fx_world")
local fx = require("app").fx

-- The old comparator, as it was.
local function before(list, ring)
    return function(i, j)
        local ci, cj = i > ring, j > ring
        if ci ~= cj then return cj end
        if list[i].y ~= list[j].y then return list[i].y < list[j].y end
        return i < j
    end
end

return {
    ["a cloud's lobes sort by key as they did by comparator"] = function(t)
        local rng = love.math.newRandomGenerator(79)
        for case = 1, 200 do
            local n = rng:random(9, 120)
            local ring = rng:random(8, n - 1)
            local reach = (case % 3 == 0) and 3 or 400   -- (many ties, or few)
            local list = {}
            for i = 1, n do list[i] = { y = rng:random(-reach, reach) } end
            local want = {}
            for i = 1, n do want[i] = i end
            table.sort(want, before(list, ring))
            local got = {}
            for i = 1, n do got[i] = fx.cloudKey(i, list[i].y, ring) end
            table.sort(got)
            for i = 1, n do got[i] = got[i] % 4096 end
            t.eq(table.concat(got, " "), table.concat(want, " "), "case " .. case)
        end
    end,
}
