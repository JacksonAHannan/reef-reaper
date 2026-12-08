-- The card expansion's Gills (cardfx2.lua; research/card-expansion.md): what
-- circles or surrounds you.
local CardFx = require("cardfx")
local X = require("cardfx2")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp, max)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = max or a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end
local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end
local function repeatFor(seconds, fn)
    for _ = 1, math.floor(seconds / DT + 0.5) do fn(DT) end
end
local function at(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end
local function shot(g, x, y)
    g.bullets[#g.bullets + 1] = { x = x - 4.5, y = y - 4.5, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
end
local function enemyShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end
local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end

return {
    ["Sea Urchin: fish it touches gain 2 stacks, not every tick"] = function(t)
        local g = with("urchin", 2)
        X.tick(g, DT)
        t.eq(#g.cardfx2.gills.urchin, 2, "two at II")
        local u = g.cardfx2.gills.urchin[1]
        local a = fish(g, u.x, u.y)
        X.tick(g, 0)
        t.eq(a.venomStacks, 2)
        X.tick(g, 0)
        t.eq(a.venomStacks, 2, "a pause between touches")
    end,

    ["Pufferfish: every 4 s it puffs venom round itself; III hits the poisoned"] = function(t)
        local g = with("pufferfish", 3)
        local x, y = at(g)
        local a = fish(g, x, y, 100)                     -- (the puffer circles 58 px out; its puff reaches 80)
        Marks.poison(g, a, 1)
        repeatFor(3.05, function(dt) X.tick(g, dt) end)
        t.ok(a.venomStacks >= 3, "puffed: 2 more")
        t.ok(a.hp < 100, "III: a poisoned fish takes a hit")
    end,

    ["Acid Mist: fish near you corrode a stack a second"] = function(t)
        local g = with("acid_mist", 1)
        local x, y = at(g)
        local a, far = fish(g, x + 50, y), fish(g, x + 200, y)
        repeatFor(1.02, function(dt) X.tick(g, dt) end)
        t.eq(a.corrodeStacks, 1)
        t.eq(far.corrodeStacks, nil)
    end,

    ["Sea Cucumber: acid pools on the thickest school"] = function(t)
        local g = with("sea_cucumber", 1)
        local x, y = at(g)
        fish(g, x + 100, y - 100); fish(g, x + 130, y - 100); fish(g, x + 110, y - 130)
        local n = #g.trait.pools
        repeatFor(5.05, function(dt) X.tick(g, dt) end)
        t.eq(#g.trait.pools, n + 1)
    end,

    ["Firefly Squid: zaps the nearest fish; III paralyses"] = function(t)
        local g = with("firefly_squid", 3)
        local x, y = at(g)
        local a = fish(g, x, y - 100, 100)
        repeatFor(1.55, function(dt) X.tick(g, dt) end)
        t.ok(a.hp < 100, "zapped")
        t.ok((a.para or 0) > 0, "III paralyses")
    end,

    ["Comb Ring: a fish crossing in is paralysed, not again for 3 s"] = function(t)
        local g = with("light_ring", 1)
        local x, y = at(g)
        local a = fish(g, x, y - 120)
        X.tick(g, DT)
        t.eq(a.para, nil, "outside")
        a.cy = y - 60
        X.tick(g, DT)
        t.near(a.para, 0.5, 1e-9, "crossing in")
        a.para, a.cy = nil, y - 120
        X.tick(g, DT)
        a.cy = y - 60
        X.tick(g, DT)
        t.eq(a.para, nil, "not again so soon")
    end,

    ["Polyp Ring: polyps grow; a fish bursts one into spores"] = function(t)
        local g = with("polyp_ring", 1)
        repeatFor(4.05, function(dt) X.tick(g, dt) end)
        local pr = g.cardfx2.gills.polyps
        t.eq(#pr.list, 1)
        fish(g, pr.list[1].x, pr.list[1].y)
        X.tick(g, 0)
        t.eq(#pr.list, 0)
        t.eq(spores(g), 2)
    end,

    ["Egg Clutch: a fish touching an egg hatches it; it regrows"] = function(t)
        local g = with("egg_clutch", 1)
        X.tick(g, DT)
        local e = g.cardfx2.gills.eggs[1]
        local before = g.arsenal and #g.arsenal.hatch or 0
        local a = fish(g, e.x, e.y)
        X.tick(g, 0)
        t.eq(#g.arsenal.hatch, before + 1)
        t.ok(e.regrow > 0, "regrowing")
    end,

    ["Ink Halo: fish near you can't aim; III slows them"] = function(t)
        local g = with("ink_halo", 3)
        local x, y = at(g)
        local a = fish(g, x + 80, y)
        X.tick(g, DT)
        t.ok(Marks.inked(a))
        t.ok((a.slowT or 0) > 0)
    end,

    -- (A cloud since the owner's Ink rework, 2026-12-04: it took over from
    -- the wipe; ink.lua takes the shots in it.)
    ["Sea Hare: every 5 s it squirts an ink cloud; the shots in it become yours"] = function(t)
        local g = with("sea_hare", 1)
        repeatFor(4.9, function(dt) X.tick(g, dt) end)
        t.eq(#(g.inkClouds or {}), 0, "not yet")
        repeatFor(0.2, function(dt) X.tick(g, dt) end)
        t.eq(#g.inkClouds, 1, "a cloud at the hare")
        local h = g.cardfx2.gills.hare
        local prey = fish(g, h.x + 250, h.y)
        shot(g, h.x + 30, h.y)
        require("ink").update(g, DT)
        t.eq(enemyShots(g), 0, "taken")
        local mine = g.bullets[#g.bullets]
        t.ok(mine and mine.owner == "player" and mine.vx > 0, "yours, at the fish")
        t.ok(prey)
    end,

    ["Lampreys: latch onto fish near you and drain them; III bleeds"] = function(t)
        local g = with("lampreys", 3)
        local x, y = at(g)
        local a, b = fish(g, x + 60, y, 100), fish(g, x - 60, y, 100)
        repeatFor(1, function(dt) X.tick(g, dt) end)
        t.ok(a.hp < 100 and b.hp < 100, "each its own fish")
        t.ok(a.bleed, "III: bleeding")
    end,

    -- (W68: 0.3x -> 0.5x your damage a second.)
    ["Lampreys: a latched lamprey drains 0.5x your damage a second"] = function(t)
        local g = with("lampreys", 1)
        local x, y = at(g)
        local a = fish(g, x + 60, y, 500)
        local want = g.stats.damage * require("traits").damageMul(g) * 0.5 * require("traits").hitMul(g, a)
        X.tick(g, DT)                                   -- (it latches on)
        repeatFor(1, function(dt) X.tick(g, dt) end)
        t.near(500 - a.hp, want, 1e-6, "half your damage over a second")
        t.ok(not a.bleed, "I: no bleed")
    end,

    -- (W65: it bit a tenth of a fish's health; now 2x your damage, a boss
    -- part too.)
    ["Cookiecutter: bites the nearest fish for 2x your damage every 2 s; III bleeds"] = function(t)
        local g = with("cookiecutter", 1)
        local x, y = at(g)
        local a = fish(g, x, y - 60, 200)
        local want = g.stats.damage * require("traits").damageMul(g) * 2 * require("traits").hitMul(g, a)
        repeatFor(2.02, function(dt) X.tick(g, dt) end)
        t.near(200 - a.hp, want, 1e-6, "2x your damage, whatever the fish's health")
        local big = fish(g, x, y - 60, 5000)
        a.cx = 9999
        repeatFor(2.02, function(dt) X.tick(g, dt) end)
        t.near(5000 - big.hp, want, 1e-6, "on a big fish the same: not a tenth")
        g = with("cookiecutter", 3)
        x, y = at(g)
        a = fish(g, x, y - 60, 200)
        repeatFor(1.52, function(dt) X.tick(g, dt) end)
        t.ok(a.hp < 200 and a.bleed, "III: every 1.5 s, and it bleeds")
    end,

    ["Pearl Orbit: swallows shots it touches; every 4 a shell"] = function(t)
        local g = with("pearl_orbit", 1)
        g.shellCharges = 0
        for _ = 1, 4 do
            X.tick(g, DT)
            local pe = g.cardfx2.gills.pearls[1]
            shot(g, pe.x, pe.y)
            X.tick(g, 0)
        end
        t.eq(enemyShots(g), 0)
        t.eq(g.shellCharges, 1)
    end,

    ["Sea Turtle: takes a crack once a wave; III shoves fish away"] = function(t)
        local g = with("sea_turtle", 3)
        local x, y = at(g)
        local a = fish(g, x, y - 100)
        t.ok(CardFx.guard(g), "the first hit")
        t.ok(a.cy < y - 100, "III: shoved away")
        g.player.invulnerable = 0
        t.ok(CardFx.guard(g), "two at III")
        g.player.invulnerable = 0
        t.ok(not CardFx.guard(g), "then no more this wave")
    end,
}
