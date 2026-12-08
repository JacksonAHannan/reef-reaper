-- W86: bleed scales as poison does (arsenal.lua Arsenal.bleed; the owner,
-- 2026-12-08: "find some way to make bleed scale the same way other effects
-- scale"). Its stacks reach poison's cap (a boss part's: its venom's), the
-- strongest stack and the longest time are kept, and its strength follows
-- your damage as poison's does.
local H = love.filesystem.load("helpers.lua")()
local Game = require("game")
local Arsenal = require("arsenal")
local X = require("cardfx2")

local function run(items, tier)
    local g = Game.new({ seed = 7 })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do
        H.give(g, id)
        for _ = 2, tier or 1 do H.upgrade(g, id) end
    end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(H.DT, {})
    return g
end

local function fish(g, hp)
    local a = { type = "drone", hp = hp or 1e6, maxHp = hp or 1e6, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = 400, cy = 200, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["bleed stacks to poison's cap on a fish, and to a part's venom cap on a boss part"] = function(t)
        t.eq(Arsenal.BLEED_STACKS, Game.VENOM_STACKS, "a fish: poison's 8")
        t.eq(Arsenal.BLEED_PART_STACKS, Game.BOSS.VENOM_STACKS, "a part: its venom's 5")
        local g = run({ "rending_teeth" })
        local a = fish(g)
        for _ = 1, 20 do Arsenal.onHit(g, a) end
        t.eq(a.bleedStacks, 8)
        t.near(a.bleedDps, 8 * Arsenal.T.rending_teeth.dps[1] * g.stats.damage, 1e-9, "every stack burns")
        local part = fish(g)
        part.bossPart, part.boss = true, true
        for _ = 1, 20 do Arsenal.onHit(g, part) end
        t.eq(part.bleedStacks, 5)
    end,

    ["a weaker bleed never weakens a stronger one, and the stronger keeps its credit"] = function(t)
        local g = run({ "rending_teeth" }, 2)
        local a = fish(g)
        Arsenal.onHit(g, a)                                -- Rending Teeth II: 0.6 a stack
        local strong = Arsenal.T.rending_teeth.dps[2] * g.stats.damage
        X.bleed(g, a, "serrated_teeth")                    -- a plain bleed: 0.4 a stack
        t.eq(a.bleedStacks, 2, "a stack more")
        t.near(a.bleedDps, 2 * strong, 1e-9, "at the stronger's strength")
        t.eq(a.bleedSrc, "rending_teeth", "its credit")
        -- A stronger one over a weaker: every stack at its strength, its credit.
        local b = fish(g)
        X.bleed(g, b, "serrated_teeth")
        Arsenal.onHit(g, b)
        t.near(b.bleedDps, 2 * strong, 1e-9)
        t.eq(b.bleedSrc, "rending_teeth")
        -- A tie: the source there keeps it.
        local c = fish(g)
        X.bleed(g, c, "serrated_teeth")
        X.bleed(g, c, "bloodletting")
        t.eq(c.bleedSrc, "serrated_teeth")
    end,

    ["the longest time is kept: a 6 s bleed is not cut to 4, and none is under 4"] = function(t)
        local g = run({ "rending_teeth" })
        local a = fish(g)
        X.bleed(g, a, "serrated_teeth", 6)                 -- Serrated Teeth II
        Arsenal.onHit(g, a)
        t.eq(a.bleed, 6, "Rending Teeth's 4 s leaves the 6")
        local b = fish(g)
        X.bleed(g, b, "red_crest", 2)                      -- (as before: a bleed is 4 s at least)
        t.eq(b.bleed, Arsenal.T.rending_teeth.time)
    end,

    ["bleed follows your damage as poison does: a stronger new stack lifts them all, a weaker one keeps them"] = function(t)
        local g = run({ "rending_teeth" })
        local a = fish(g)
        Arsenal.onHit(g, a)
        local d0 = g.stats.damage
        g.stats.damage = d0 * 2
        Arsenal.onHit(g, a)
        t.near(a.bleedDps, 2 * Arsenal.T.rending_teeth.dps[1] * d0 * 2, 1e-9, "both stacks at the new damage")
        g.stats.damage = d0
        Arsenal.onHit(g, a)
        t.near(a.bleedDps, 3 * Arsenal.T.rending_teeth.dps[1] * d0 * 2, 1e-9, "a weaker moment keeps the stronger")
        -- Poison's own rule, for the record (game.lua Game.poison: the most).
        local p = fish(g)
        g.stats.damage = d0 * 2; Game.poison(g, p)
        g.stats.damage = d0; Game.poison(g, p)
        t.near(p.venomDps, 0.75 * d0 * 2, 1e-9, "poison keeps its strongest too")
    end,

    ["more bleed adds damage past 3 stacks: Bloodletting on top of Rending Teeth deepens it"] = function(t)
        local g = run({ "rending_teeth" }, 2)
        g.statBuffs = { bloodletting = 5 }                 -- (every hit)
        local a = fish(g)
        for _ = 1, 3 do Arsenal.onHit(g, a) end
        t.eq(a.bleedStacks, 3)
        require("statbuffs").onHit(g, a, function() end)   -- Bloodletting's stack
        t.eq(a.bleedStacks, 4, "a fourth stack (it stopped at 3)")
        t.near(a.bleedDps, 4 * Arsenal.T.rending_teeth.dps[2] * g.stats.damage, 1e-9, "at Rending Teeth II's strength")
        t.eq(a.bleedSrc, "rending_teeth")
    end,

    ["on a long-lived fish a bleed's tick climbs to its cap, as poison's does"] = function(t)
        local g = run({ "rending_teeth" })
        local a = fish(g)
        local hp = a.hp
        for _ = 1, 8 do Arsenal.onHit(g, a) end
        H.run(g, 1)
        local lost = hp - a.hp
        local want = 8 * Arsenal.T.rending_teeth.dps[1] * g.stats.damage
        t.ok(math.abs(lost - want) < want * 0.05, "a second of 8 stacks: " .. lost .. " for " .. want)
    end,
}
