-- The card expansion's Crest (cardfx2.lua; research/card-expansion.md):
-- keystones that change a rule.
local CardFx = require("cardfx")
local X = require("cardfx2")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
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
local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end

return {
    ["Blight: poison stacks to 20"] = function(t)
        local g = with("blight", 1)
        local a = fish(g, 300, 200, 999)
        Marks.poison(g, a, 25)
        t.eq(a.venomStacks, 20)
    end,

    ["Toxic Bloom: a fish reaching 8 stacks bursts, poisoning those near"] = function(t)
        local g = with("toxic_bloom", 1)
        local a, b = fish(g, 300, 200, 999), fish(g, 350, 200)
        Marks.poison(g, a, 8)
        X.tick(g, DT)
        t.ok(a.hp < 999, "its poison all at once")
        t.eq(a.venomStacks, nil, "its own stacks spent")
        t.eq(b.venomStacks, 4)
    end,

    ["Deep Corrosion: corrode stacks to 10; II lasts 6 s"] = function(t)
        local g = with("deep_corrosion", 2)
        local a = fish(g, 300, 200)
        Marks.corrode(g, a, 12)
        t.eq(a.corrodeStacks, 10)
        t.near(a.corrodeT, 6, 1e-9)
    end,

    ["Meltwater: every kill leaves an acid pool"] = function(t)
        local g = with("meltwater", 1)
        local n = #g.trait.pools
        Traits.api().damageFish(g, fish(g, 300, 200, 1), 99)
        t.eq(#g.trait.pools, n + 1)
    end,

    ["Thunderclap: every 10th hit strikes triple and arcs"] = function(t)
        local g = with("thunderclap", 1)
        local a, b = fish(g, 300, 200, 999), fish(g, 360, 200, 100)
        for _ = 1, 9 do CardFx.onHit(g, a, 1) end
        t.eq(b.hp, 100)
        CardFx.onHit(g, a, 1)
        t.ok(b.hp < 100, "the 10th arcs")
    end,

    ["Galvanic: every hit paralyses"] = function(t)
        local g = with("galvanic", 1)
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1)
        t.near(a.para, 0.2, 1e-9)
    end,

    ["Spore Queen: every kill releases a spore"] = function(t)
        local g = with("spore_queen", 1)
        fish(g, 500, 100)
        Traits.api().damageFish(g, fish(g, 300, 200, 1), 99)
        t.eq(spores(g), 1)
    end,

    ["Puppet Master: turned fish stay turned; II turns every 6th hit"] = function(t)
        local g = with("puppet_master", 2)
        local a = fish(g, 300, 200, 999)
        for _ = 1, 6 do CardFx.onHit(g, a, 0.01) end
        t.ok(a.frenzy, "turned at the 6th hit")
        a.frenzy = 0.01
        X.tick(g, DT)
        t.ok(a.frenzy >= 1, "it doesn't wear off")
    end,

    ["Blackwater: enemy shots fly at 70% speed, once"] = function(t)
        local g = with("blackwater", 1)
        g.bullets[#g.bullets + 1] = { x = 300, y = 100, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 300 }
        X.tick(g, DT)
        X.tick(g, DT)
        t.near(g.bullets[1].vy, 210, 1e-6)
    end,

    ["Smoke Body: fish aim where you were 0.4 s ago"] = function(t)
        local g = with("smoke_body", 1)
        local p = g.player
        local x0, y0 = at(g)
        repeatFor(0.5, function(dt) X.tick(g, dt) end)
        p.x = p.x + 200
        repeatFor(0.2, function(dt) X.tick(g, dt) end)
        local tx, ty = CardFx.aimAt(g, x0 + 200, y0)
        t.near(tx, x0, 1e-6, "where you were, not where you are")
    end,

    ["Apex Predator: dash bites kill fish below half health"] = function(t)
        local g = with("apex_predator", 1)
        local a, b = fish(g, 300, 200, 20, 50), fish(g, 400, 200, 40, 50)
        CardFx.dashBit(g, a)
        CardFx.dashBit(g, b)
        t.ok(a.dead and not b.dead)
    end,

    ["Bloodlust: +10% tempo for every 10 in the chain"] = function(t)
        local g = with("frenzied_blood", 1)
        g.chain = 25
        t.near(X.tempo(g), 1.2, 1e-9)
    end,

    ["Pearl Cannon: a shell every 4 s"] = function(t)
        local g = with("pearl_cannon", 1)
        g.shellCharges = 0
        repeatFor(4.05, function(dt) X.tick(g, dt) end)
        t.eq(g.shellCharges, 1)
    end,

    -- (W73, the owner's pick, 2026-12-08: "+30/50 max health and slower,
    -- instead of extra chitin".)
    ["Turtle Shell: 30 more max health (50 from II), no chitin, slower"] = function(t)
        local g = H.started(1)
        local most, chitin, speed = g.stats.hpMax, g.stats.chitinMax, g.stats.moveSpeed
        Pool.take(g, "turtle_shell")
        Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, most + 30)
        t.eq(g.hp, g.stats.hpMax, "the new health arrives filled")
        t.eq(g.stats.chitinMax, chitin, "no chitin")
        t.near(g.stats.moveSpeed, speed * 0.8, 1e-6)
        Pool.upgrade(g, "turtle_shell"); Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, most + 50, "II")
        Pool.upgrade(g, "turtle_shell"); Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, most + 50, "III")
    end,
}
