-- The support fish (the design review, batch 6; research/review-combat.md
-- I7; attackers.lua): the Bellshell wards the fish around it, the Pilferer
-- steals meat and gives it back doubled if caught, the Brooder lays fry.
local Game = require("game")
local Waves = require("waves")
local Attackers = require("attackers")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function quiet(wave)
    local g = H.startAtWave(wave or 1)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.pulses = {}                                            -- a staged scene: no flank swims in
    g.player.invulnerable = 99
    return g
end

local function fish(g, kind, cx, cy, hp, state)
    local a = { type = kind, hp = hp or 10, w = 33, h = 30, state = state or "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function meat(g, n, x, y)
    for i = 1, n do
        g.pickups[#g.pickups + 1] = { kind = "meat", cx = x + i * 4, cy = y, vx = 0, vy = 0, t = 0, phase = 0 }
    end
end

local function countMeat(g)
    local n = 0
    for _, k in ipairs(g.pickups) do if k.kind == "meat" then n = n + 1 end end
    return n
end

return {
    ["the support fish arrive by wave: the Pilferer at 4, the Bellshell at 6, the Brooder at 8"] = function(t)
        local function has(n, kind)
            for _, s in ipairs(Waves.build(n).slots) do if s.type == kind then return true end end
            return false
        end
        t.ok(not Waves.build(3).pilfer and Waves.build(4).pilfer, "Pilferers from wave 4")
        t.ok(not has(5, "bellshell") and has(6, "bellshell"), "Bellshells from wave 6")
        t.ok(not has(7, "brooder") and has(8, "brooder") and Waves.build(8).brood, "Brooders from wave 8")
        t.eq(Game.fishName("pilferer"), "Pilferer")
    end,

    ["a Bellshell wards the fish around it: they take half, until it dies"] = function(t)
        local g = quiet(6)
        local bell = fish(g, "bellshell", 300, 200, 50)
        local near = fish(g, "drone", 300 + Attackers.WARD.RADIUS - 10, 200, 50)
        local far = fish(g, "drone", 300 + Attackers.WARD.RADIUS + 60, 200, 50)
        g:update(DT, {})
        t.ok(near.warded and not far.warded, "the ring wards the near one only")
        t.ok(not bell.warded, "not itself")
        t.near(Traits.hitMul(g, near) / Traits.hitMul(g, far), Attackers.WARD.TAKEN, 1e-9, "half")
        for i, a in ipairs(g.aliens) do if a == bell then table.remove(g.aliens, i) break end end
        g:update(DT, {})
        t.ok(not near.warded, "the bell gone, the ward goes")
    end,

    ["a Pilferer swims to the meat, grabs it and swims off with it"] = function(t)
        local g = quiet(4)
        g.fireCooldown = math.huge                -- (the creature holds its fire: this is the thief's escape)
        meat(g, 6, 400, 450)
        local e = Attackers.pilfer(g)
        t.ok(e and e.state == "pilfering", "it came")
        local grabbed = false
        for _ = 1, math.ceil(5 / DT) do
            g:update(DT, {})
            if e.state == "fleeing" then grabbed = true; break end
        end
        t.ok(grabbed, "it grabbed")
        t.eq(e.loot, 6, "all six")
        t.eq(countMeat(g), 0, "gone from the water")
        local gone = false
        for _ = 1, math.ceil(6 / DT) do
            g:update(DT, {})
            if not H.contains(g.aliens, e) then gone = true; break end
        end
        t.ok(gone, "it got away")
        t.eq(countMeat(g), 0, "and the meat is lost")
    end,

    ["a Pilferer caught gives the meat back doubled"] = function(t)
        local g = quiet(4)
        g.fireCooldown = math.huge                      -- (the spit would shoot it down on its way in: the base buff's quicker spit did)
        meat(g, 4, 400, 450)
        local e = Attackers.pilfer(g)
        for _ = 1, math.ceil(5 / DT) do
            g:update(DT, {})
            if e.state == "fleeing" then break end
        end
        t.eq(e.loot, 4)
        g.chain = 0
        e.hp = 0
        g:update(DT, {})
        t.ok(not H.contains(g.aliens, e), "caught")
        t.ok(countMeat(g) >= 1 + 2 * 4, "its meat and the loot doubled: " .. countMeat(g))
    end,

    ["no Pilferer comes while there is little meat to take"] = function(t)
        local g = quiet(4)
        meat(g, Attackers.PILFER.MIN_MEAT - 1, 400, 450)
        t.eq(Attackers.pilfer(g), nil)
    end,

    ["a Brooder swells, then lays fry, and the brood stays capped"] = function(t)
        local g = quiet(8)
        local b = fish(g, "brooder", 300, 200, 50, "formation")
        b.slot = { zone = "top", row = 1, col = 1, x0 = 0, y0 = 0 }
        g.broodTimer = 0
        g:update(DT, {})
        t.ok(b.swellT, "it swells first")
        H.run(g, Attackers.BROOD.SWELL + DT)
        local fry = 0
        for _, a in ipairs(g.aliens) do if a.type == "fry" then fry = fry + 1 end end
        t.eq(fry, Attackers.BROOD.N, "then lays " .. Attackers.BROOD.N)
        for _ = 1, Attackers.BROOD.CAP do fish(g, "fry", 100, 100, 1) end
        b.swellT = DT
        local before = #g.aliens
        g:update(DT, {})
        t.ok(#g.aliens <= before, "no more past the cap")
    end,
}
