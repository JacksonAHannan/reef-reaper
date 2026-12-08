-- The Eyes' new cards (cardfx.lua; the card set, phase D, D6): payoffs
-- multiply, stances add (the damage law); per-stack ramps 10% a stack.
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Arsenal = require("arsenal")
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
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end

local function eyes(fn) fn() end   -- (every part is on the new cards)

return {
    ["Stonefish Gaze: poisoned fish take 10% more a stack; II stacks to 10; III passes stacks on"] = function(t)
        eyes(function()
            local g = with("stonefish_gaze", 1)
            local a = fish(g, 300, 200, 500)
            a.venom, a.venomStacks = 3, 4
            t.near(CardFx.hitMul(g, a), 1.4, 1e-9, "4 stacks: 40% more")
            local clean = fish(g, 400, 200, 500)
            t.near(CardFx.hitMul(g, clean), 1, 1e-9)
            t.eq(CardFx.venomCap(g), 0)
            local g2 = with("stonefish_gaze", 2)
            t.eq(Traits.venomCap(g2) - Traits.venomCap(H.started(1)), 2, "II: two stacks higher (to 10)")
            local g3 = with("stonefish_gaze", 3)
            local dying, next = fish(g3, 300, 200, 500), fish(g3, 500, 200, 500)
            dying.venom, dying.venomStacks, dying.dead = 3, 6, true
            CardFx.eyesKill(g3, dying)
            t.eq(next.venomStacks, 6, "its stacks pass to the nearest")
        end)
    end,

    ["Fever Sight: +10% damage a poisoned fish, to +80% (+100% from II); III's hits poison at the cap"] = function(t)
        eyes(function()
            local g = with("fever_sight", 1)
            for k = 1, 12 do
                local a = fish(g, 40 * k, 200, 500)
                if k <= 3 then a.venom, a.venomStacks = 3, 1 end
            end
            CardFx.eyesTick(g, DT)
            t.near(CardFx.attackBonus(g), 0.3, 1e-9, "three poisoned fish")
            for _, a in ipairs(g.aliens) do a.venom, a.venomStacks = 3, 1 end
            CardFx.eyesTick(g, DT)
            t.near(CardFx.attackBonus(g), 0.8, 1e-9, "capped at eight")
            local g3 = with("fever_sight", 3)
            for k = 1, 10 do local a = fish(g3, 40 * k, 200, 500); a.venom, a.venomStacks = 3, 1 end
            local clean = fish(g3, 300, 400, 500)
            CardFx.eyesTick(g3, DT)
            CardFx.eyesHit(g3, clean)
            t.ok((clean.venomStacks or 0) >= 1, "at the cap, a hit poisons")
        end)
    end,

    ["Giant's Bane: big fish and boss parts take 20% more (40% from II), multiplying; III corrodes boss parts"] = function(t)
        eyes(function()
            local g = with("giants_bane", 2)
            local big = fish(g, 300, 200, 500)
            big.elite = "armoured"
            t.near(Arsenal.hitMul(g, big, 3), 1.4, 1e-9, "multiplies, whatever the general sum")
            t.near(Arsenal.bossMul(g, 3), 1.4, 1e-9)
            local g3 = with("giants_bane", 3)
            local part = {}
            t.near(CardFx.partHit(g3, part), 1, 1e-9, "the first hit: no corrode yet")
            t.near(CardFx.partHit(g3, part), 1.1, 1e-9, "then 10% a stack")
            t.near(CardFx.partHit(with("giants_bane", 2), {}), 1, 1e-9, "II: not on parts")
        end)
    end,

    ["Shock Reflex: paralysed fish take 20% more (40% from II, and III); III holds them 0.5 s longer"] = function(t)
        eyes(function()
            t.near(Arsenal.T.shock_reflex.mul[3], 1.4, 1e-9)
            local g = with("shock_reflex", 3)
            local a = fish(g, 300, 200, 500)
            a.para = 1
            CardFx.eyesHit(g, a)
            t.near(a.para, 1.5, 1e-9, "0.5 s longer")
            for _ = 1, 10 do CardFx.eyesHit(g, a) end
            t.near(a.para, 3, 1e-9, "to 3 s at most")
            -- (It needs a paralyse: not offered to a run that can't cause one.)
            local fresh = H.started(1)
            t.ok(not CardFx.canCause(fresh, "paralyse", {}), "a fresh Spitfin cannot")
            local numb = with("numbing_spit", 1)
            t.ok(CardFx.canCause(numb, "paralyse", {}), "Numbing Spit can")
        end)
    end,

    ["Predator's Eye: a 10% chance of triple (15% from II, and III); III's triple hit arcs"] = function(t)
        eyes(function()
            t.near(Arsenal.T.predators_eye.chance[3], 0.15, 1e-9)
            local g = with("predators_eye", 3)
            local a, b = fish(g, 300, 200, 500), fish(g, 360, 200, 500)
            CardFx.critArc(g, a)
            CardFx.eyesTick(g, DT)
            t.ok(b.hp < 500, "arced to the nearest")
            t.ok(H.hasEvent(g, "arc"))
            local g2 = with("predators_eye", 2)
            CardFx.critArc(g2, a)
            t.eq(g2.cardfx and g2.cardfx.critArcs, nil, "II does not arc")
        end)
    end,

    ["Brood Eye: your brood hits 20% harder (40% from II); III's brood kills hatch a spore, once a second"] = function(t)
        eyes(function()
            local g = with("brood_eye", 1)
            local a = fish(g, 300, 200, 500)
            g.hitGlob = { spore = true }
            t.near(CardFx.hitMul(g, a), 1.2, 1e-9, "a spore")
            g.hitGlob = { src = "spit" }
            t.near(CardFx.hitMul(g, a), 1, 1e-9, "a plain glob")
            g.hitGlob, g.dmgSrc = nil, "hatchlings"
            t.near(CardFx.hitMul(g, a), 1.2, 1e-9, "a hatchling")
            g.dmgSrc = nil
            local g3 = with("brood_eye", 3)
            local d1, d2 = fish(g3, 300, 200, 500), fish(g3, 340, 200, 500)
            d1.broodHit, d2.broodHit, d1.dead, d2.dead = true, true, true, true
            CardFx.eyesKill(g3, d1)
            CardFx.eyesKill(g3, d2)
            local spores = 0
            for _, b in ipairs(g3.bullets) do if b.spore then spores = spores + 1 end end
            t.eq(spores, 1, "once a second")
        end)
    end,

    ["Ambush: a first hit, and every hit on an inked fish, 20% more (40% from II); III's first hit inks"] = function(t)
        eyes(function()
            local g = with("ambush", 1)
            local a = fish(g, 300, 200, 500)
            t.near(Arsenal.hitMul(g, a, 1), 1.2, 1e-9, "first")
            t.near(Arsenal.hitMul(g, a, 1), 1, 1e-9, "then not")
            a.inkT = 1
            t.near(Arsenal.hitMul(g, a, 1), 1.2, 1e-9, "inked: every hit")
            local g3 = with("ambush", 3)
            local b = fish(g3, 300, 200, 500)
            Arsenal.hitMul(g3, b, 1)
            CardFx.eyesHit(g3, b)
            t.ok((b.inkT or 0) > 0, "III: the first hit inks")
        end)
    end,

    ["Slipstream: a slip charges your next 3 attacks (5 from II) with 30% more; III's erase shots"] = function(t)
        eyes(function()
            local g = with("slipstream", 1)
            Traits.onDash(g)
            t.eq(g.arsenal.slip, 0, "a plain dash: no charges")
            local p = g.player
            g.bullets = { { x = p.x, y = p.y, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 } }
            CardFx.slip(g)
            t.eq(g.arsenal.slip, 3, "a slip: three")
            t.near(Arsenal.attackBonus(g, g.arsenal.slip), 0.3, 1e-9, "30% into the sum")
            t.eq(Arsenal.extraPierce(g), 0, "harder, not further")
            local g3 = with("slipstream", 3)
            Traits.onDash(g3)                          -- (the arsenal's state, made)
            g3.arsenal.slip = 5
            local b = { x = 0, y = 0, w = 4, h = 4 }
            Traits.decorateGlob(g3, b)
            t.ok(b.mods and b.mods.ghost, "III: a charged attack erases")
        end)
    end,

    ["Wounded Prey: wounded or bleeding fish take 20% more (40% from II); III's kills keep the chain"] = function(t)
        eyes(function()
            local g = with("wounded_prey", 2)
            local a = fish(g, 300, 200, 500)
            t.near(Arsenal.hitMul(g, a, 1), 1, 1e-9, "healthy")
            a.bleed = 1
            t.near(Arsenal.hitMul(g, a, 1), 1.4, 1e-9, "bleeding counts")
            local g3 = with("wounded_prey", 3)
            local b = fish(g3, 300, 200, 500)
            b.hp = 100
            Arsenal.hitMul(g3, b, 1)
            g3.chainTimer = 1
            b.dead = true
            CardFx.eyesKill(g3, b)
            t.near(g3.chainTimer, 1.5, 1e-9, "0.5 s longer")
        end)
    end,

    ["Heart of the Eaten: 5 charges (8 from II, and III); III fills on a boss bite; the glow spends them"] = function(t)
        eyes(function()
            t.eq(Traits.HEART_CHARGES[3], 8)
            local g = with("heart_of_the_eaten", 3)
            CardFx.bossBite(g)
            t.eq(g.trait.heart, 8)
            local a = with("heart_of_the_eaten", 1, "anglerfish")
            a.trait.heart = 5
            a.auraT = 0
            a:update(DT, {})
            t.eq(a.trait.heart, 4, "a pulse is an attack")
        end)
    end,

    -- (W73, the owner's pick, 2026-12-08: "damage per 10 max health above 50".)
    ["Nautilus Eye: 10% more each 10 max health above 50; II 10 more max health; III's loaded shells count"] = function(t)
        eyes(function()
            local g = with("nautilus_eye", 1)
            t.eq(g.stats.hpMax, 50)
            t.near(CardFx.damageMul(g), 1, 1e-9, "at 50: nothing")
            g.stats.hpMax = 70
            t.near(CardFx.damageMul(g), 1.2, 1e-9, "70: 20%")
            g.chitin, g.hp = 0, 1
            t.near(CardFx.damageMul(g), 1.2, 1e-9, "hurt and broken: the most counts")
            g.stats.hpMax = 85
            t.near(CardFx.damageMul(g), 1.3, 1e-9, "whole tens only")
            local base = H.started(1).stats
            local g2 = with("nautilus_eye", 2)
            t.eq(g2.stats.hpMax, base.hpMax + 10, "II: 10 more max health")
            t.eq(g2.stats.chitinMax, base.chitinMax, "no chitin")
            t.near(CardFx.damageMul(g2), 1.1, 1e-9)
            local g3 = with("nautilus_eye", 3)
            g3.shellCharges = 2
            t.near(CardFx.damageMul(g3), 1.3, 1e-9, "shells count at III: 10 and two 10s")
        end)
    end,

    ["Still Water: still 1 s, +20% damage and 20% tempo (+40%, 30% from II); III swallows a shot every 6 s"] = function(t)
        eyes(function()
            t.near(Traits.STILL_DAMAGE[3], 1.4, 1e-9)
            t.near(Traits.STILL_RATE[3], 1.3, 1e-9)
            local g = with("still_water", 3)
            g.trait.still = 0
            t.ok(not CardFx.guard(g), "moving: no guard")
            g.trait.still = 1.5
            t.ok(CardFx.guard(g), "still: the shot is swallowed")
            t.ok(not CardFx.guard(g), "6 s between")
            g.run.time = g.run.time + 6
            t.ok(CardFx.guard(g), "and again")
        end)
    end,

    ["the requirement gate: a payoff whose mark the run can't cause is not offered"] = function(t)
        eyes(function()
            local g = H.started(1)
            t.ok(not CardFx.canCause(g, "poison", {}), "nothing poisons")
            t.ok(CardFx.canCause(g, "poison", { venom = true }), "the creature's own sting")
            local b = with("barbed_fins", 1)
            t.ok(CardFx.canCause(b, "poison", {}), "a card that poisons")
            t.ok(not CardFx.canCause(with("stonefish_gaze", 1), "poison", {}), "not the payoff itself")
        end)
    end,

}
