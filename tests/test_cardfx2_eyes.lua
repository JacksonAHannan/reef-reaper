-- The card expansion's Eyes (cardfx2.lua; research/card-expansion.md):
-- payoffs (they multiply) and stances (they add to the general sum).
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
local function at(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end

return {
    ["Necrotic Eye: poisoned fish below a quarter die; III spreads half their stacks"] = function(t)
        local g = with("necrotic_eye", 1)
        local a, b = fish(g, 300, 200, 10, 50), fish(g, 400, 200, 10, 50)
        Marks.poison(g, a, 4)
        X.tick(g, DT)
        t.ok(a.dead, "poisoned at a fifth: dead")
        t.ok(not b.dead, "clean: kept")
        Pool.upgrade(g, "necrotic_eye"); Pool.upgrade(g, "necrotic_eye")
        local c, d = fish(g, 300, 300, 15, 50), fish(g, 340, 300, 50)
        Marks.poison(g, c, 4)
        X.tick(g, DT)
        t.ok(c.dead, "below a third from II")
        t.eq(d.venomStacks, 2, "III: half its 4 stacks spread")
    end,

    ["Lurking Eye: kept still, hits add a poison stack; III's poison lasts longer"] = function(t)
        local g = with("lurking_eye", 1)
        local a = fish(g, 300, 200)
        g.trait.still = 0
        CardFx.onHit(g, a, 1)
        t.eq(a.venomStacks, nil)
        g.trait.still = 1.2
        CardFx.onHit(g, a, 1)
        t.eq(a.venomStacks, 1)
        Pool.upgrade(g, "lurking_eye"); Pool.upgrade(g, "lurking_eye")
        t.near(CardFx.poisonTime(g, 4), 6, 1e-9, "III: 2 s longer")
    end,

    ["Weak Point: the first hit on an elite or big fish corrodes it"] = function(t)
        local g = with("weak_point", 1)
        local small, big = fish(g, 300, 200, 1), fish(g, 400, 200, 20)
        CardFx.onHit(g, small, 0.1)
        t.eq(small.corrodeStacks, nil, "a small fish: nothing")
        CardFx.onHit(g, big, 1)
        t.eq(big.corrodeStacks, 3)
        CardFx.onHit(g, big, 1)
        t.eq(big.corrodeStacks, 3, "only the first hit")
    end,

    ["Etcher's Eye: 10% a corroded fish, up to 40%"] = function(t)
        local g = with("etchers_eye", 1)
        for k = 1, 6 do Marks.corrode(g, fish(g, 100 * k, 200), 1) end
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0.4, 1e-9)
    end,

    ["Flash Eye: the first hit after a dash paralyses; III arcs"] = function(t)
        local g = with("flash_eye", 3)
        local a, b = fish(g, 300, 200), fish(g, 360, 200, 100)
        CardFx.onHit(g, a, 2)
        t.eq(a.para, nil, "no dash yet")
        CardFx.onDash(g, 0, 0)
        CardFx.onHit(g, a, 2)
        t.near(a.para, 1.5, 1e-9)
        t.ok(b.hp < 100, "III arcs")
        a.para = nil
        CardFx.onHit(g, a, 2)
        t.eq(a.para, nil, "only the first hit")
    end,

    ["Eye of the Storm: 10% a paralysed fish; III's paralysis lasts longer"] = function(t)
        local g = with("storm_eye", 3)
        local a, b = fish(g, 300, 200), fish(g, 400, 200)
        Marks.paralyse(g, a, 1)
        t.near(a.para, 1.5, 1e-9, "III: 0.5 s longer")
        Marks.paralyse(g, b, 1)
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0.2, 1e-9)
    end,

    ["Hive Eye: 10% for each of your brood"] = function(t)
        local g = with("hive_eye", 1)
        fish(g, 300, 100)
        CardFx.spores(g, 300, 400, 3, "test")
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0.3, 1e-9)
    end,

    ["Puppeteer's Eye: turned fish bite harder; III's kills turn the next"] = function(t)
        local g = with("puppeteer_eye", 1)
        local biter, prey = fish(g, 300, 200), fish(g, 320, 200)
        biter.frenzy = 6                                       -- (it is turned)
        local base = Marks.TURN_BITE * g.stats.damage * Traits.damageMul(g)
        t.near(Marks.turnBite(g, biter, prey), base * 1.5, 1e-6)
        Pool.upgrade(g, "puppeteer_eye"); Pool.upgrade(g, "puppeteer_eye")
        local next = fish(g, 360, 200)
        Marks.turnBite(g, biter, prey)
        Traits.api().damageFish(g, prey, 999)
        t.ok(next.frenzy, "III: the fish nearest the kill turns")
    end,

    ["Far Sight: far fish take 20% more; III inks them"] = function(t)
        local g = with("far_sight", 1)
        local x, y = at(g)
        t.near(X.hitMul(g, fish(g, x, y - 100)), 1, 1e-9)
        t.near(X.hitMul(g, fish(g, x, y - 400)), 1.2, 1e-9)
    end,

    ["Calm Eye: no shot near you, +20%; III adds tempo"] = function(t)
        local g = with("calm_eye", 3)
        local x, y = at(g)
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0.3, 1e-9)
        t.near(X.tempo(g), 1.2, 1e-9)
        g.bullets[#g.bullets + 1] = { x = x, y = y - 80, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        X.tick(g, DT)
        t.near(X.attackBonus(g), 0, 1e-9, "a shot close: no bonus")
    end,

    ["Chain Focus: 10% for every 5 in the chain, capped"] = function(t)
        local g = with("chain_focus", 1)
        g.chain = 12
        t.near(X.attackBonus(g), 0.2, 1e-9)
        g.chain = 99
        t.near(X.attackBonus(g), 0.3, 1e-9)
    end,

    ["Killer's Eye: fish below a third take 40% more; III's kills give back dash"] = function(t)
        local g = with("killers_eye", 3)
        local a = fish(g, 300, 200, 10, 50)
        t.near(X.hitMul(g, a), 1.6, 1e-9)
        t.near(X.hitMul(g, fish(g, 300, 300, 40, 50)), 1, 1e-9)
        g.dashRegen = { 1.0 }
        Traits.api().damageFish(g, a, 999)
        t.ok(g.dashRegen[1] < 1.0)
    end,

    ["Pearl Eye: 10% a loaded shell; III's last shell wipes shots"] = function(t)
        local g = with("pearl_eye", 3)
        g.shellCharges = 2
        t.near(X.attackBonus(g), 0.4, 1e-9)
        X.tick(g, DT)
        local x, y = at(g)
        g.bullets[#g.bullets + 1] = { x = x + 50, y = y, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        g.shellCharges = 0
        X.tick(g, DT)
        X.tick(g, DT)
        t.eq(#g.bullets, 0)
    end,

    ["Bastion: kept still, shots reaching you are swallowed into shells"] = function(t)
        local g = with("bastion_eye", 1)
        local x, y = at(g)
        g.shellCharges = 0
        g.trait.still = 2
        for k = 1, 4 do
            g.bullets[#g.bullets + 1] = { x = x + 20, y = y, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
            X.tick(g, DT)
        end
        t.eq(#g.bullets, 0)
        t.eq(g.shellCharges, 1)
    end,
}
