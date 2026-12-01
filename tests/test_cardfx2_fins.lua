-- The card expansion's Fins (cardfx2.lua; research/card-expansion.md): what
-- your dash does or leaves.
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
    ["Nettle Wake: the dash leaves nettles that poison fish in them, 2 s"] = function(t)
        local g = with("nettle_wake", 1)
        CardFx.dashEnd(g, 100, 300, 300, 300)
        local a = fish(g, 200, 300)
        X.tick(g, DT)
        t.eq(a.venomStacks, 1)
        repeatFor(2.1, function(dt) X.tick(g, dt) end)
        t.eq(#g.cardfx2.trails, 0, "gone after 2 s")
    end,

    ["Venom Flare: fish near where a dash ends gain 2 stacks; III passes 1 on"] = function(t)
        local g = with("venom_flare", 3)
        local a, b = fish(g, 300, 300), fish(g, 440, 300)
        CardFx.dashEnd(g, 100, 300, 300, 300)
        t.eq(a.venomStacks, 2)
        t.eq(b.venomStacks, 1, "III: passed on to its neighbour")
    end,

    ["Corrosive Jet: a dash's start corrodes fish behind; III leaves a pool"] = function(t)
        local g = with("jet_spray", 3)
        local a = fish(g, 120, 300)
        local n = #g.trait.pools
        CardFx.onDash(g, 100, 300)
        t.eq(a.corrodeStacks, 3)
        t.eq(#g.trait.pools, n + 1)
    end,

    ["Melting Fins: dash bites corrode; III bites twice at 5 stacks"] = function(t)
        local g = with("melting_fins", 3)
        local a = fish(g, 300, 300, 100)
        CardFx.dashBit(g, a)
        t.eq(a.corrodeStacks, 3)
        t.eq(a.hp, 100, "no second bite below 5")
        Marks.corrode(g, a, 2)
        CardFx.dashBit(g, a)
        t.ok(a.hp < 100, "a bite at 5 stacks bites again")
    end,

    ["Spark Trail: sparks along the dash paralyse the fish that touch them, once"] = function(t)
        local g = with("spark_trail", 1)
        CardFx.dashEnd(g, 100, 300, 400, 300)
        t.eq(#g.cardfx2.sparks, 3)
        local a = fish(g, 150, 300)
        X.tick(g, DT)
        t.near(a.para, 0.5, 1e-9)
        t.eq(#g.cardfx2.sparks, 2, "that spark is spent")
    end,

    ["Storm Dash: arcs to the 3 fish nearest the path, for half"] = function(t)
        local g = with("storm_dash", 1)
        local list = {}
        for k = 1, 5 do list[k] = fish(g, 100 + k * 50, 330, 100) end
        local far = fish(g, 200, 500, 100)
        CardFx.dashEnd(g, 100, 300, 400, 300)
        local hit = 0
        for _, a in ipairs(list) do if a.hp < 100 then hit = hit + 1 end end
        t.eq(hit, 3)
        t.eq(far.hp, 100)
    end,

    ["Seed Pod: a pod at the dash's start hatches a hatchling; III bursts on a fish"] = function(t)
        local g = with("seed_pod", 1)
        CardFx.onDash(g, 300, 300)
        local before = g.arsenal and #g.arsenal.hatch or 0
        repeatFor(2.05, function(dt) X.tick(g, dt) end)
        t.eq(#g.arsenal.hatch, before + 1, "hatched after 2 s")
        Pool.upgrade(g, "seed_pod"); Pool.upgrade(g, "seed_pod")
        CardFx.onDash(g, 300, 300)
        fish(g, 305, 300)
        X.tick(g, DT)
        t.eq(spores(g), 3, "III: a fish bursts it into spores")
    end,

    ["Spawning Run: dash-bitten fish burst into spores; III turns the 3rd"] = function(t)
        local g = with("spawning_run", 3)
        CardFx.onDash(g, 0, 0)
        local a, b, c = fish(g, 100, 100, 100), fish(g, 200, 100, 100), fish(g, 300, 100, 100)
        CardFx.dashBit(g, a); CardFx.dashBit(g, b); CardFx.dashBit(g, c)
        t.ok(c.frenzy and not a.frenzy, "the 3rd turns")
        Traits.api().damageFish(g, a, 999)
        t.eq(spores(g), 3)
    end,

    ["Ink Trail: fish crossing the dash's ink can't aim; III wipes shots crossing it"] = function(t)
        local g = with("ink_trail", 3)
        CardFx.dashEnd(g, 100, 300, 300, 300)
        local a = fish(g, 200, 300)
        shot(g, 250, 300); shot(g, 250, 500)
        X.tick(g, DT)
        t.ok(Marks.inked(a))
        t.eq(enemyShots(g), 1, "III: the shot on the ink is wiped")
    end,

    ["Phantom Fins: shots pass through you a while after the dash"] = function(t)
        local g = with("phantom_fins", 2)
        g.player.dashSafe = 0
        CardFx.dashEnd(g, 100, 300, 300, 300)
        t.near(g.player.dashSafe, 0.5, 1e-9)
    end,

    ["Hunter's Lunge: a bite on a wounded fish gives back dash, once a dash; III adds to the chain"] = function(t)
        local g = with("hunters_lunge", 3)
        g.dashRegen = { 1.0 }
        CardFx.onDash(g, 0, 0)
        g.chain = 0
        CardFx.dashBit(g, fish(g, 100, 100, 50))
        t.near(g.dashRegen[1], 1.0, 1e-9, "a healthy fish: nothing")
        CardFx.dashBit(g, fish(g, 100, 100, 20, 50))
        t.ok(g.dashRegen[1] < 1.0, "a wounded one: dash back")
        t.eq(g.chain, 1, "III")
        local r = g.dashRegen[1]
        CardFx.dashBit(g, fish(g, 100, 100, 20, 50))
        t.near(g.dashRegen[1], r, 1e-9, "once a dash")
    end,

    ["Tearing Fins: dash bites bleed; III bites a bleeding fish twice"] = function(t)
        local g = with("tearing_fins", 3)
        local a = fish(g, 100, 100, 100)
        CardFx.dashBit(g, a)
        t.eq(a.bleedStacks, 3)
        t.eq(a.hp, 100)
        CardFx.dashBit(g, a)
        t.ok(a.hp < 100, "already bleeding: bitten twice")
    end,

    ["Pearl Bite: every 5th dash bite loads a shell; III's full load wipes shots"] = function(t)
        local g = with("pearl_bite", 1)
        g.shellCharges = 0
        for _ = 1, 5 do CardFx.dashBit(g, fish(g, 100, 100, 999)) end
        t.eq(g.shellCharges, 1)
        Pool.upgrade(g, "pearl_bite"); Pool.upgrade(g, "pearl_bite")
        g.shellCharges = 3
        shot(g, 310, 300)
        CardFx.onDash(g, 300, 300)
        X.tick(g, 0)
        t.eq(enemyShots(g), 0)
    end,

    ["Coral Wake: the dash's coral line blocks shots; III's blocks load shells"] = function(t)
        local g = with("coral_wake", 3)
        CardFx.dashEnd(g, 100, 300, 300, 300)
        g.shellCharges = 0
        for k = 1, 4 do shot(g, 100 + k * 40, 300) end
        shot(g, 200, 500)
        X.tick(g, DT)
        t.eq(enemyShots(g), 1, "the shots on the line are blocked")
        t.eq(g.shellCharges, 1, "III: 4 blocked load a shell")
    end,
}
