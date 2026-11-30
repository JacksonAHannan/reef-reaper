local Waves = require("waves")

local function countTypes(spec)
    local n = {}
    for _, s in ipairs(spec.slots) do n[s.type] = (n[s.type] or 0) + 1 end
    return n
end

return {
    ["wave 1 is a gentle all-drone formation"] = function(t)
        local spec = Waves.build(1)
        local n = countTypes(spec)
        t.eq(#spec.slots, 24)
        t.eq(n.drone, 24)
        t.eq(spec.budget, math.floor(30 * Waves.PRESSURE.BUDGET + 0.5), "30 fish, times the swarm's pressure")
        t.ok(not spec.mothership and not spec.snipe, "no mothership or snipers yet")
    end,

    ["enemy types arrive in order"] = function(t)
        t.ok(countTypes(Waves.build(2)).diver, "divers by wave 2")
        t.ok(countTypes(Waves.build(3)).plated, "plated by wave 3")
        t.ok(countTypes(Waves.build(4)).sniper and Waves.build(4).snipe, "snipers by wave 4")
        t.ok(Waves.build(3).mothership, "motherships from wave 3")
    end,

    ["waves swell with depth, past 240 fish by wave 12"] = function(t)
        local last = 0
        for n = 1, 12 do
            local spec = Waves.build(n)
            t.ok(spec.budget >= last, "budget shrank at wave " .. n)
            t.ok(spec.budget >= #spec.slots, "budget below slot count at wave " .. n)
            last = spec.budget
        end
        t.eq(Waves.build(12).budget, math.floor(120 * 1.44 * 1.44 * Waves.PRESSURE.BUDGET + 0.5),
            "120 times the Abyss scale squared, times the swarm's pressure")
        t.ok(#Waves.build(9).slots > 1.3 * #Waves.build(4).slots, "deeper formations hold far more fish")
        t.ok(Waves.build(15).budget > 120, "keeps growing past wave 12")
        t.ok(Waves.build(15).dive < Waves.build(12).dive, "and keeps speeding up")
    end,

    ["each depth is a larger world"] = function(t)
        t.eq(Waves.scale(1), 1); t.eq(Waves.scale(4), 1)
        t.eq(Waves.scale(5), Waves.WORLD_SCALE[2]); t.eq(Waves.scale(12), Waves.WORLD_SCALE[3])
        t.ok(Waves.WORLD_SCALE[2] > 1 and Waves.WORLD_SCALE[3] > Waves.WORLD_SCALE[2])
    end,

    ["the run descends a sector every four waves"] = function(t)
        local expect = { 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3 }
        for n, s in ipairs(expect) do t.eq(Waves.sector(n), s, "wave " .. n) end
        t.eq(Waves.SECTORS[Waves.sector(1)], "shallows")
        t.eq(Waves.SECTORS[Waves.sector(12)], "abyss")
    end,

    ["slots are unique and sit above the player's zone"] = function(t)
        for n = 1, 14 do
            local seen = {}
            for _, s in ipairs(Waves.build(n).slots) do
                local key = s.x0 .. "," .. s.y0
                t.ok(not seen[key], "duplicate slot in wave " .. n)
                seen[key] = true
                -- The world (zone, formation top, width) scales with depth.
                local k = Waves.scale(n)
                t.ok(Waves.TOP * k + s.y0 * 1.05 + 20 < 400 * k, "slot too low in wave " .. n)
                t.ok(math.abs(s.x0) * 1.06 + 28 + 24 < 480 * k, "slot too wide in wave " .. n)
            end
        end
    end,
}
