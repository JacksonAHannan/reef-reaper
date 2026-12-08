-- The pool expansion's batch 1 (research/build-design.md): what each new
-- mutation and trophy does, its evolutions, the shared creature mechanics
-- and the tag-weighted offers.
local Game = require("game")
local Traits = require("traits")
local Pool = require("pool")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A started run on a creature, with cards given, then a quiet scene.
local function run(creature, mutations, items)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for id, n in pairs(mutations or {}) do H.give(g, id, n) end
    for _, id in ipairs(items or {}) do H.giveItem(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A glob sitting on a fish (with the run's damage at this moment).
local function hit(g, a)
    g.bullets[#g.bullets + 1] = { x = a.cx - 2, y = a.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0,
        damage = g.stats.damage * Traits.damageMul(g) }
    g:update(DT, {})
end

local function dash(g, dx)
    g:update(DT, { moveX = dx or 0, moveY = (dx and 0) or -1, dash = true })
    H.run(g, Game.DASH_TIME + DT, {})
end

return {
    -- Shared creature mechanics ------------------------------------------------

    ["Pearl Gullet grants the Deepshell's shells"] = function(t)
        t.ok(run("spitfin", {}, { "pearl_gullet" }).absorbs, "shells for the Spitfin")
        t.ok(not run("spitfin").dashBurst, "no burst for the Spitfin")
    end,

    -- Mutations ----------------------------------------------------------------

    ["Rupture Cysts: a kill ruptures next tick and hurts fish nearby"] = function(t)
        local keep = Traits.RUPTURE_CHANCE
        Traits.RUPTURE_CHANCE = 1
        local g = run("spitfin", { rupture_cysts = true })
        local a = fish(g, 300, 200, 1)
        local b = fish(g, 340, 200, 10)
        hit(g, a)
        t.ok(a.dead)
        g:update(DT, {})
        t.ok(b.hp < 10, "the rupture hurt its neighbour")
        Traits.RUPTURE_CHANCE = keep
    end,

    -- Trophies -------------------------------------------------------------------
    ["Heart of the Eaten: a bite kill strengthens the next 5 attacks"] = function(t)
        local g = run("spitfin", {}, { "heart_of_the_eaten" })
        Traits.onBite(g, { cx = 0, cy = 0 })
        t.near(Traits.damageMul(g), Traits.HEART_MUL, 1e-9)
        for _ = 1, 5 do Traits.spent(g) end
        t.eq(Traits.damageMul(g), 1)
    end,

    ["Leech Barb: 40 meat heals, once a wave"] = function(t)
        local HEAL = require("health").HEAL
        local g = run("spitfin", {}, { "leech_barb" })
        g.hp = 10
        Traits.onEat(g, 39)
        t.eq(g.hp, 10)
        Traits.onEat(g, 1)
        t.eq(g.hp, 10 + require("health").of(g, HEAL))
        g.hp = 10
        Traits.onEat(g, 80)
        t.eq(g.hp, 10, "once a wave")
        Traits.onWaveStart(g)
        Traits.onEat(g, 40)
        t.eq(g.hp, 10 + require("health").of(g, HEAL))
    end,

    ["Barracuda Fang: three bites in one dash give it back"] = function(t)
        local g = run("spitfin", {}, { "barracuda_fang" })
        g.dashCharges = 0
        Traits.onDash(g)
        for _ = 1, 3 do Traits.onBite(g, { cx = 0, cy = 0 }) end
        t.eq(g.dashCharges, 1)
    end,

    ["Still Water: holding still hits harder"] = function(t)
        local g = run("spitfin", {}, { "still_water" })
        H.run(g, Traits.STILL_AFTER + 0.05)
        t.near(Traits.damageMul(g), Traits.STILL_DAMAGE[1], 1e-9)
        H.run(g, 0.1, { moveX = 1 })
        t.near(Traits.damageMul(g), 1, 1e-9, "moving ends it")
    end,

    -- Evolutions -----------------------------------------------------------------



    -- Every creature, random builds of the new cards, real waves, random play:
    -- no combination may error, and every run still plays.
    ["fuzz: random builds on every creature play without error"] = function(t)
        local Creatures = require("creatures")
        local Pool = require("pool")
        local newMuts = { "venom_glands", "razor_fins", "feeding_frenzy", "rupture_cysts",
            "lantern_bulb", "spread", "twin_cannons", "pierce" }
        local r = RNG.new(99)
        for _, id in ipairs(Creatures.ORDER) do
            for seed = 1, 2 do
                local g = Game.new({ seed = seed * 13, creature = id })
                g:keypressed("return")
                for _ = 1, 6 do H.give(g, newMuts[r:random(#newMuts)], r:random(1, 5)) end
                for _ = 1, 6 do H.giveItem(g, Pool.ORDER[r:random(#Pool.ORDER)]) end
                g.spare, g.bombCharges = 9, 3
                local ok, err = pcall(function()
                    for step = 1, 8 * 120 do
                        g.player.invulnerable = 1
                        local input = { moveX = r:random(-1, 1), moveY = r:random(-1, 1),
                            dash = (step % 50 == 0), bomb = (step % 400 == 0) }
                        g:update(DT, input)
                        if g.mode == "draft" then g:draftPick(1) end
                        if g.mode ~= "playing" and g.mode ~= "waveclear" and g.mode ~= "draft" then break end
                    end
                end)
                t.ok(ok, id .. " seed " .. seed .. ": " .. tostring(err))
            end
        end
    end,

    -- Offers ---------------------------------------------------------------------


    -- The user (2026-11-29): an item that pays off against a status waits
    -- until the run can cause that status.
}
