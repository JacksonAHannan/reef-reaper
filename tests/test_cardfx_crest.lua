-- The Crest's keystones (cardfx.lua, keystones.lua; the card set, phase D,
-- D10): one a run, each changing a rule.
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Keystones = require("keystones")
local Body = require("body")
local Shop = require("shop")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.pickups, g.budgetLeft = {}, {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function crest(fn) fn() end   -- (every part is on the new cards)

return {
    ["Pestilence: poison never wears off; II stacks 2 higher; III passes a dying fish's stacks on"] = function(t)
        crest(function()
            local g = with("pestilence", 1)
            local a = fish(g, 300, 150, 5000)
            Game.poison(g, a)
            H.run(g, 6)
            t.ok(a.venom and a.venom > 0, "still poisoned after 6 s (it lasts 4 s)")
            t.ok(a.hp < 5000)
            t.eq(CardFx.venomCap(with("pestilence", 2)), 2)
            local g3 = with("pestilence", 3)
            local d, n = fish(g3, 300, 200, 500), fish(g3, 400, 200, 500)
            d.venomStacks, d.venom, d.dead = 7, 3, true
            CardFx.crestKill(g3, d)
            t.eq(n.venomStacks, 7)
        end)
    end,

    ["Skewer: the attack passes through every fish, splashing half (80% from II); III corrodes what it touches"] = function(t)
        crest(function()
            local g = with("skewer", 1)
            t.ok(g.weapon.skewer, "the splash")
            t.ok(g.stats.globPierce >= 1000, "through every fish")
            t.near(CardFx.skewerShare(g), 0.5, 1e-9)
            t.near(CardFx.skewerShare(with("skewer", 2)), 0.8, 1e-9)
            local g3 = with("skewer", 3)
            local a = fish(g3, 300, 200, 500)
            CardFx.onHit(g3, a, 1, "attack")
            t.eq(a.corrodeStacks, 1)
            t.ok(not require("cards").forCreature("skewer", "anglerfish"), "not the Anglerfish's")
            -- Its splash is its own on the damage screen.
            local s = with("skewer", 2)
            local hit, beside = fish(s, 300, 150, 500), fish(s, 330, 150, 500)
            s.bullets = { { x = hit.cx - 2, y = hit.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0, damage = 5,
                hits = {}, pierce = 1000 } }
            s:update(DT, {})
            t.ok(beside.hp < 500, "splashed")
            t.ok(((s.run.damage or {}).skewer or 0) > 0, "credited to Skewer")
        end)
    end,

    ["Stilling Light: a paralysed fish stays so until hit; that hit doubles (triples from II); III paralyses the nearest"] = function(t)
        crest(function()
            local g = with("stilling_light", 1)
            local a = fish(g, 300, 150, 500)
            a.para = 0.5
            H.run(g, 2)
            t.ok((a.para or 0) > 0, "still held")
            t.near(CardFx.hitMul(g, a), 2, 1e-9, "the hit doubles")
            t.eq(a.para, nil, "and frees it")
            t.near(CardFx.hitMul(g, a), 1, 1e-9)
            local g3 = with("stilling_light", 3)
            local b, c = fish(g3, 300, 200, 500), fish(g3, 350, 200, 500)
            b.para = 1
            t.near(CardFx.hitMul(g3, b), 3, 1e-9)
            t.ok((c.para or 0) > 0, "III: the nearest")
        end)
    end,

    ["Thrall: 10% (15% from II, and III); a thrall's own kill rises only at III"] = function(t)
        crest(function()
            t.near(Keystones.T.thrall.chance[3], 0.15, 1e-9)
            local g = with("thrall", 2)
            g.rng = { random = function() return 0 end }
            g.thrallKill = true
            Keystones.onKill(g, fish(g, 300, 200, 1))
            t.eq(#((g.keystone or {}).rise or {}), 0, "II: no")
            local g3 = with("thrall", 3)
            g3.rng = { random = function() return 0 end }
            g3.thrallKill = true
            Keystones.onKill(g3, fish(g3, 300, 200, 1))
            t.eq(#g3.keystone.rise, 1, "III: yes")
            -- A thrall's bites are its own on the damage screen.
            g3.thrallKill = nil
            Keystones.tick(g3, DT)                          -- (it rises)
            local h = g3.keystone.thralls[1]
            local prey = fish(g3, h.x, h.y, 500)
            Keystones.tick(g3, DT)
            t.ok(prey.hp < 500 and ((g3.run.damage or {}).thrall or 0) > 0, "bitten, credited to Thrall")
        end)
    end,

    ["Undertow: 70 px every 0.6 s (85, 0.45 from II, and III); III's turned shots ink"] = function(t)
        crest(function()
            t.eq(Keystones.T.undertow.r[3], 85)
            t.near(Keystones.T.undertow.every[3], 0.45, 1e-9)
            local g = with("undertow", 3)
            local px, py = center(g)
            g.bullets = { { x = px - 3, y = py - 40, w = 6, h = 6, owner = "alien", vx = 0, vy = 200 } }
            Keystones.tick(g, DT)
            local turned
            for _, b in ipairs(g.bullets) do if b.src == "undertow" then turned = b end end
            t.ok(turned and turned.inkHit, "turned, inking")
            local a = fish(g, 300, 200, 500)
            CardFx.onHit(g, a, 1, "attack", turned)
            t.ok((a.inkT or 0) > 0)
        end)
    end,

    ["Living Jaw: every 12 s (9 from II, and III); III's kills add 2 each to the chain"] = function(t)
        crest(function()
            t.eq(Keystones.T.living_jaw.every[3], 9)
            local g = with("living_jaw", 3, "moray")
            g.chain = 3
            g.livingJawKill = true
            CardFx.crestKill(g, fish(g, 300, 200, 1))
            g.livingJawKill = nil
            t.eq(g.chain, 5)
        end)
    end,

    ["Endless Hunger: the chain never times out; II's meat steps come a fifth sooner; III heals every 25"] = function(t)
        crest(function()
            local g = with("endless_hunger", 1)
            g.chain, g.chainTimer = 6, 0.1
            H.run(g, 3)
            t.eq(g.chain, 6, "no time-out")
            t.near(CardFx.chainSteps(with("endless_hunger", 2), 12), 15, 1e-9, "12 counts as 15")
            local g3 = with("endless_hunger", 3)
            g3.hp = 10
            g3.chain = 25
            CardFx.crestKill(g3, fish(g3, 300, 200, 1))
            t.eq(g3.hp, 10 + require("health").of(g3, require("health").HEAL))
        end)
    end,

    ["the chain's meat bonus stops at x1.5 (the owner's answer 9; x2 until 2026-12-01)"] = function(t)
        local function meatFrom(chain)
            local g = H.started(1)
            H.calm(g)
            g.aliens, g.bullets, g.pickups = {}, {}, {}
            g.fireCooldown = math.huge
            local a = fish(g, 300, 150, 0.01)
            g.chain, g.chainTimer = chain, 5
            g.bullets = { { x = a.cx - 2, y = a.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0, damage = 5, hits = {} } }
            g:update(DT, {})
            local n = 0
            for _, k in ipairs(g.pickups) do if k.kind == "meat" then n = n + 1 end end
            return n
        end
        local base, at5, at15, at30 = meatFrom(0), meatFrom(5), meatFrom(15), meatFrom(30)
        t.ok(at5 > base, "the bonus pays")
        t.eq(at15, at5, "x1.5 at most: a chain of 15 (x2) pays as x1.5")
        t.eq(at30, at5, "and a chain of 30 (x3)")
    end,

    ["Meat Shield: a hit takes purse meat (less from II) instead of chitin; III swallows the shots near"] = function(t)
        crest(function()
            local g = with("meat_shield", 1)
            local cost = Keystones.shieldCost(1, g.wave)
            g.purse, g.xp = cost + 5, 100
            t.ok(Keystones.meatShield(g), "taken")
            t.eq(g.purse, 5, "from the purse")
            t.eq(g.xp, 100, "not growth")
            t.ok(not Keystones.meatShield(g), "too little left")
            local g3 = with("meat_shield", 3)
            local px, py = center(g3)
            g3.purse = 500
            g3.bullets = { { x = px + 50, y = py, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 } }
            Keystones.meatShield(g3)
            t.eq(g3.purse, 500 - Keystones.shieldCost(3, g3.wave))
            t.eq(#g3.bullets, 0, "III swallows")
        end)
    end,

    ["Meat Shield's cost grows with the fish scale the shop prices by, and its card says what it is"] = function(t)
        local Shop = require("shop")
        for _, w in ipairs({ 1, 4, 9, 12 }) do
            t.eq(Keystones.shieldCost(1, w), math.floor(15 * Shop.fishScale(w) + 0.5), "I, wave " .. w)
            t.eq(Keystones.shieldCost(2, w), math.floor(10 * Shop.fishScale(w) + 0.5), "II, wave " .. w)
        end
        t.ok(Keystones.shieldCost(1, 1) > 2 * 15, "wave 1's waves hold over twice the fish (four times before waves 1-4 were halved, 2026-12-06)")
        local on = Shop.FISH_PRICES
        Shop.FISH_PRICES = false
        local plain = Keystones.shieldCost(1, 9)
        Shop.FISH_PRICES = on
        t.eq(plain, 15, "prices by depth alone: the old cost")
        for tier = 1, 3 do
            for _, w in ipairs({ 1, 12 }) do
                t.ok(Pool.text("meat_shield", nil, tier):find(Keystones.shieldCost(tier, w) .. " ", 1, true),
                    "tier " .. tier .. "'s text names wave " .. w .. "'s cost, " .. Keystones.shieldCost(tier, w))
            end
        end
        crest(function()
            local g = with("meat_shield", 1)
            g.wave, g.purse = 9, 1000
            Keystones.meatShield(g)
            t.eq(g.purse, 1000 - Keystones.shieldCost(1, 9), "taken at the wave's cost")
        end)
    end,

    -- (W73, the owner's pick, 2026-12-08: "rams die while you're above half
    -- health"; I above three quarters.)
    ["Thornback: above 3/4 health (half from II) a fish that rams you dies without hurting you; III's burst into spines"] = function(t)
        crest(function()
            local function ram(g)
                g.player.invulnerable, g.player.dashSafe = 0, 0
                local a = fish(g, g.player.x + g.player.w / 2, g.player.y + g.player.h / 2, 500)
                g:update(DT, {})
                return a
            end
            local g = with("thornback", 1)
            g.chitin = 0
            g.hp = math.floor(g.stats.hpMax * 0.75) + 1
            local hp = g.hp
            local a = ram(g)
            t.ok(a.dead, "it died")
            t.eq(g.hp, hp, "above 3/4, the chitin broken: no hurt")
            local g1 = with("thornback", 1)
            g1.chitin = 20
            g1.hp = math.floor(g1.stats.hpMax * 0.75)
            ram(g1)
            t.ok(g1.chitin < 20, "at 3/4 at I: it hits you")
            local g2 = with("thornback", 2)
            g2.chitin = 0
            g2.hp = math.floor(g2.stats.hpMax * 0.5) + 1
            hp = g2.hp
            ram(g2)
            t.eq(g2.hp, hp, "II: above half")
            local g3 = with("thornback", 3)
            g3.hp = math.floor(g3.stats.hpMax * 0.5)
            g3.chitin = 20
            ram(g3)
            t.ok(g3.chitin < 20, "III: at half, it hits you")
            local s = with("thornback", 3)
            s.chitin = 0
            ram(s)
            local n = 0
            for _, b in ipairs(s.bullets) do if b.src == "thornback" then n = n + 1 end end
            t.eq(n, 6, "6 spines")
        end)
    end,

    ["Twin Maws: a third Maw (a fourth at III); II halves Maw upgrades"] = function(t)
        crest(function()
            t.eq(Body.capacity(with("twin_cannons", 1), "MAW"), 3)
            t.eq(Body.capacity(with("twin_cannons", 3), "MAW"), 4)
            local g = with("twin_cannons", 2)
            Pool.take(g, "caustic_spit")
            local plain = with("caustic_spit", 1)
            -- (the price at the wave's factor, shop.lua, then halved)
            local function cost(s, mul)
                return math.floor(Shop.PRICE[Pool.rarity("caustic_spit")] * Shop.priceFactor(s.wave, s.threat) * mul + 0.5)
            end
            t.eq(Shop.upgradeCost(plain, "caustic_spit"), cost(plain, 1), "plain: the whole price")
            t.eq(Shop.upgradeCost(g, "caustic_spit"), cost(g, 0.5), "II: half")
        end)
    end,

    -- (W35's QA sweep: Skewer's splash marked each fish it reached with a
    -- number counted by the whole program, outside the run. A run saved and
    -- loaded in another process, whose count began again at 0, could meet a
    -- fish already marked with the number it was on, and the fish missed that
    -- splash; and two runs of one process were not alike.)
    ["Skewer: a splash marks fish with the run's own count, the same in any run that does the same"] = function(t)
        crest(function()
            local function splashed()
                local s = with("skewer", 2)
                local hit, beside = fish(s, 300, 150, 500), fish(s, 330, 150, 500)
                s.bullets = { { x = hit.cx - 2, y = hit.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0, damage = 5,
                    hits = {}, pierce = 1000 } }
                s:update(DT, {})
                t.ok(beside.hp < 500, "splashed")
                return s, beside
            end
            local s1, b1 = splashed()
            local s2, b2 = splashed()
            t.eq(b2.splashStamp, b1.splashStamp, "the second run's fish is marked as the first run's was")
            t.eq(s1.splashStamp, 1, "the first splash of a run is its first")
            t.eq(s2.splashStamp, 1, "and of the second run too")
            -- and a run goes on counting from where it was saved
            local RunSave = require("runsave")
            local text = assert(RunSave.snapshot(s2, "wave", "test"))
            local back = assert(RunSave.load(text, Game))
            t.eq(back.splashStamp, 1, "the count is saved with the run")
        end)
    end,
}
