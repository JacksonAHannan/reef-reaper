-- The card expansion's Hide (cardfx2.lua; research/card-expansion.md): what
-- happens when your chitin cracks.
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
local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end

return {
    ["Weeping Hide: after a crack, fish near you gain poison every 0.5 s"] = function(t)
        local g = with("weeping_hide", 1)
        local x, y = at(g)
        local a = fish(g, x + 50, y)
        X.tick(g, DT)
        CardFx.onCrack(g)
        repeatFor(1.02, function(dt) X.tick(g, dt) end)
        t.ok((a.venomStacks or 0) >= 2)
    end,

    ["Puffer Hide: after a crack, fish touching you are poisoned and hit"] = function(t)
        local g = with("puffer_hide", 1)
        local x, y = at(g)
        local a = fish(g, x + 20, y, 100)
        CardFx.onCrack(g)
        X.tick(g, DT)
        t.eq(a.venomStacks, 4)
        t.ok(a.hp < 100)
    end,

    ["Acid Blood: a crack leaves an acid pool"] = function(t)
        local g = with("acid_blood", 1)
        local n = #g.trait.pools
        CardFx.onCrack(g)
        t.eq(#g.trait.pools, n + 1)
    end,

    ["Seeping Hide: below full health, hits corrode more"] = function(t)
        local g = with("seeping_hide", 1)
        local a = fish(g, 300, 200)
        g.hp, g.chitin = g.stats.hpMax, 0
        CardFx.onHit(g, a, 1)
        t.eq(a.corrodeStacks, nil, "no chitin, full health: nothing")
        g.hp = g.stats.hpMax - 1
        CardFx.onHit(g, a, 1)
        t.eq(a.corrodeStacks, 1)
    end,

    ["Charged Hide: after a crack, hits arc"] = function(t)
        local g = with("charged_hide", 1)
        local a, b = fish(g, 300, 200), fish(g, 360, 200, 100)
        X.tick(g, DT)
        CardFx.onHit(g, a, 4)
        t.eq(b.hp, 100)
        CardFx.onCrack(g)
        CardFx.onHit(g, a, 4)
        t.ok(b.hp < 100)
    end,

    ["Lightning Rod: a crack strikes the 5 fish nearest you"] = function(t)
        local g = with("lightning_rod", 1)
        local x, y = at(g)
        local list = {}
        for k = 1, 7 do list[k] = fish(g, x + k * 40, y - 100, 100) end
        CardFx.onCrack(g)
        local hit = 0
        for _, a in ipairs(list) do if a.hp < 100 then hit = hit + 1 end end
        t.eq(hit, 5)
    end,

    ["Mould Hide: below full health, a spore every 2 s"] = function(t)
        local g = with("mould_hide", 1)
        fish(g, 300, 100)
        g.hp = g.stats.hpMax - 1
        repeatFor(2.05, function(dt) X.tick(g, dt) end)
        t.eq(spores(g), 1)
    end,

    ["Mindspore Hide: a crack turns the fish nearest you"] = function(t)
        local g = with("mindspore_hide", 1)
        local x, y = at(g)
        local list = {}
        for k = 1, 4 do list[k] = fish(g, x + k * 40, y - 100) end
        CardFx.onCrack(g)
        local turned = 0
        for _, a in ipairs(list) do if a.frenzy then turned = turned + 1 end end
        t.eq(turned, 3)
    end,

    ["Smoke Screen: a crack inks every fish"] = function(t)
        local g = with("smoke_screen", 3)
        local a = fish(g, 100, 100)
        CardFx.onCrack(g)
        t.ok(Marks.inked(a))
        t.ok((a.slowT or 0) > 0, "III slows")
    end,

    ["Escape Reflex: a crack gives back a dash; III's next dash leaves wiping ink"] = function(t)
        local g = with("escape_reflex", 3)
        g.dashRegen = { g.stats.dashCooldown, g.stats.dashCooldown }
        CardFx.onCrack(g)
        t.near(g.dashRegen[1] + g.dashRegen[2], 0, 1e-9, "two back at III")
        CardFx.dashEnd(g, 100, 300, 300, 300)
        t.ok(g.cardfx2.trails[1].wipeShots, "the ink wipes shots")
    end,

    ["Blood Rage: +30% for a while after a crack"] = function(t)
        local g = with("blood_rage", 1)
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0, 1e-9)
        CardFx.onCrack(g)
        t.near(X.attackBonus(g), 0.3, 1e-9)
        repeatFor(5.1, function(dt) X.tick(g, dt) end)
        t.near(X.attackBonus(g), 0, 1e-9, "over after 5 s")
    end,

    ["Vengeful Hide: after a crack, 3 dash bites hit three times as hard"] = function(t)
        local g = with("vengeful_hide", 1)
        local a = fish(g, 300, 200, 999)
        CardFx.dashBit(g, a)
        t.eq(a.hp, 999)
        CardFx.onCrack(g)
        for _ = 1, 4 do CardFx.dashBit(g, a) end
        t.eq(g.cardfx2.vengeful, 0, "3 bites spent")
        t.ok(a.hp < 999)
    end,

    ["Shed Skin: a crack loads 2 shells"] = function(t)
        local g = with("shed_skin", 1)
        g.shellCharges = 0
        CardFx.onCrack(g)
        t.eq(g.shellCharges, 2)
    end,

    ["Gulping Hide: every 3 shots a crack wipes load a shell; III wipes farther"] = function(t)
        local g = with("gulping_hide", 1)
        g.shellCharges = 0
        g.crackWiped = 6
        CardFx.onCrack(g)
        t.eq(g.shellCharges, 2)
        Pool.upgrade(g, "gulping_hide"); Pool.upgrade(g, "gulping_hide")
        t.eq(CardFx.crackReach(g), 2)
    end,
}
