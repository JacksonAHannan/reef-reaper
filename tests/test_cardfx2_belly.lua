-- The card expansion's Belly (cardfx2.lua; research/card-expansion.md): what
-- kills and eating do.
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
local function kill(g, a, amount) Traits.api().damageFish(g, a, amount or 999) end
local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end
local function enemyShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end

return {
    ["Toxic Carcass: a poisoned fish's death leaves a venom cloud"] = function(t)
        local g = with("toxic_carcass", 1)
        local a = fish(g, 300, 200)
        Marks.poison(g, a, 1)
        kill(g, a)
        local b = fish(g, 330, 200)
        X.tick(g, DT)
        t.eq(b.venomStacks, 1, "a fish in the cloud is poisoned")
    end,

    ["Bile Sac: 10 meat charges your next 3 hits with 3 stacks"] = function(t)
        local g = with("bile_sac", 1)
        local a = fish(g, 300, 200, 999)
        CardFx.onEat(g, 10)
        for _ = 1, 4 do CardFx.onHit(g, a, 1) end
        t.eq(a.venomStacks, 8, "three hits of 3 (capped at 8)")
        local b = fish(g, 500, 200, 999)
        CardFx.onHit(g, b, 1)
        t.eq(b.venomStacks, nil, "then spent")
    end,

    ["Digestive Acid: kills corrode the fish round them"] = function(t)
        local g = with("digestive_acid", 2)
        local a, b = fish(g, 300, 200), fish(g, 340, 200)
        kill(g, a)
        t.eq(b.corrodeStacks, 2)
    end,

    ["Acid Reflux: 20 meat throws acid on the thickest school"] = function(t)
        local g = with("acid_reflux", 1)
        local a, b = fish(g, 300, 200, 100), fish(g, 330, 200, 100)
        CardFx.onEat(g, 19)
        t.eq(a.corrodeStacks, nil)
        CardFx.onEat(g, 1)
        t.eq(a.corrodeStacks, 3)
        t.ok(b.hp < 100, "and a hit")
    end,

    ["Flash Gut: kills paralyse the fish round them"] = function(t)
        local g = with("flash_gut", 1)
        local a, b = fish(g, 300, 200), fish(g, 340, 200)
        kill(g, a)
        t.near(b.para, 0.3, 1e-9)
    end,

    ["Lure Gut: 10 meat grows a lure that hunts and bites"] = function(t)
        local g = with("lure_gut", 1)
        local a = fish(g, 400, 200, 100)
        CardFx.onEat(g, 10)
        t.eq(#g.cardfx2.lures, 1)
        repeatFor(5, function(dt) X.tick(g, dt) end)
        t.ok(a.hp < 100, "it reached the fish and bit")
        repeatFor(1.1, function(dt) X.tick(g, dt) end)
        t.eq(#g.cardfx2.lures, 0, "gone after 6 s")
    end,

    -- (The owner's pick, 2026-12-02: the lab found lures piling up.)
    ["Lure Gut: 3 lures at most; one earned past them waits for one to go"] = function(t)
        local g = with("lure_gut", 1)
        fish(g, 400, 200, 1000)
        CardFx.onEat(g, 50)                                 -- (five lures' worth)
        t.eq(#g.cardfx2.lures, 3, "three at once")
        t.eq(g.cardfx2.lureWait, 2, "two waiting")
        repeatFor(6.2, function(dt) X.tick(g, dt) end)
        t.eq(#g.cardfx2.lures, 2, "the waiting two grew as the first went")
        t.eq(g.cardfx2.lureWait, 0)
    end,

    ["Brood Feast: 10 meat hatches a hatchling; III throws spores"] = function(t)
        local g = with("brood_feast", 3)
        CardFx.onEat(g, 8)
        t.eq(#g.arsenal.hatch, 1)
        t.eq(spores(g), 2)
    end,

    ["Fruiting Body: every 8th kill grows a body that bursts into 5 spores"] = function(t)
        local g = with("fruiting_body", 1)
        for _ = 1, 8 do kill(g, fish(g, 300, 200, 1)) end
        t.eq(#g.cardfx2.fruits, 1)
        repeatFor(2.05, function(dt) X.tick(g, dt) end)
        t.eq(spores(g), 5)
    end,

    ["Snuffing Gut: kills wipe the shots round them"] = function(t)
        local g = with("snuffing_gut", 1)
        local a = fish(g, 300, 200)
        g.bullets[#g.bullets + 1] = { x = 320, y = 200, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        kill(g, a)
        X.tick(g, 0)
        t.eq(enemyShots(g), 0)
    end,

    ["Ink Reserve: 25 meat banks one dodge"] = function(t)
        local g = with("ink_reserve", 1)
        t.ok(not CardFx.guard(g), "nothing banked")
        CardFx.onEat(g, 60)
        t.ok(CardFx.guard(g), "a dodge")
        g.player.invulnerable = 0
        t.ok(not CardFx.guard(g), "only one banked")
    end,

    ["Blood Trail: a kill's leftover damage carries on"] = function(t)
        local g = with("blood_trail", 1)
        local a, b = fish(g, 300, 200, 5), fish(g, 350, 200, 100)
        kill(g, a, 25)
        t.ok(b.hp < 100 and b.hp > 70, "about 20 carried")
    end,

    -- The Eel's burst hit each fish in reach by its place in the list; a kill
    -- that killed others (Blood Trail's carry) shrank the list under it (the
    -- crash sweep, 2026-12-01: "attempt to index local 'a' (a nil value)").
    ["Blood Trail: kills chaining inside an eel's burst don't trip the burst"] = function(t)
        local g = with("blood_trail", 2, "harpoon_eel")
        local p = g.player
        local endX = p.x + p.w / 2 - g.stats.dashDistance
        local cy = p.y + p.h / 2
        -- (Past the dash's end and above its line: the burst reaches most of
        -- them before any bite or the harpoon, and its kill's carry chains.)
        for k = 1, 8 do fish(g, endX - 20 - (k % 4) * 8, cy - 64 - math.floor(k / 4) * 4, 0.05, 2) end
        g:update(DT, { moveX = -1, dash = true })
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do g:update(DT, {}) end
        local left = 0
        for _, a in ipairs(g.aliens) do if not a.dead then left = left + 1 end end
        t.eq(left, 0, "the burst and its carries killed them all")
    end,

    -- The kill sweep after poison and turned bites killed by place in the
    -- list too (the crash sweep, 2026-12-01: game.lua stepWorld, "attempt
    -- to index a nil value").
    ["Blood Trail: a poison death's carry chaining on doesn't trip the kill sweep"] = function(t)
        local g = with("blood_trail", 2)
        local f1, f2 = fish(g, 300, 200, 0.1, 2), fish(g, 380, 200, 0.1, 2)
        local f3 = fish(g, 250, 200, 1, 2)
        f3.hp = -0.5                                       -- (as poison left it)
        g:update(DT, {})
        t.ok(f1.dead and f2.dead and f3.dead, "all three gone, the carry chaining on")
    end,

    ["Glutton: every 10th kill in a chain drops 2 more meat"] = function(t)
        local g = with("glutton", 1)
        g.pickups = {}
        g.chain = 9
        kill(g, fish(g, 300, 200, 1))
        local meat = 0
        for _, k in ipairs(g.pickups) do if k.src == "glutton" then meat = meat + 1 end end
        t.eq(meat, 2)
    end,

    ["Calcified Gut: 50 meat loads a shell"] = function(t)
        local g = with("calcified_gut", 1)
        g.shellCharges = 0
        CardFx.onEat(g, 49)
        t.eq(g.shellCharges, 0)
        CardFx.onEat(g, 1)
        t.eq(g.shellCharges, 1)
    end,

    -- (W73, the owner's pick, 2026-12-08: "an elite kill grows +5/+8 max
    -- health, up to +30/+40".)
    ["Bone Feast: an elite kill grows 5 max health (8 from II), up to 30 (40); III loads a shell"] = function(t)
        local g = with("bone_feast", 1)
        local most = g.stats.hpMax
        g.hp = 10
        kill(g, fish(g, 300, 200, 1))
        t.eq(g.stats.hpMax, most, "a plain fish: nothing"); t.eq(g.hp, 10)
        local function elite()
            local e = fish(g, 300, 200, 1)
            e.elite = "armoured"
            kill(g, e)
        end
        elite()
        t.eq(g.stats.hpMax, most + 5, "5 more max health"); t.eq(g.hp, 15, "arriving filled")
        for _ = 1, 9 do elite() end
        t.eq(g.stats.hpMax, most + 30, "up to 30, in a wave or across them")
        Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, most + 30, "kept when the stats are rebuilt")
        Pool.upgrade(g, "bone_feast"); Game.applyUpgrades(g)
        elite()
        t.eq(g.stats.hpMax, most + 38, "II: 8 more, up to 40")
        elite()
        t.eq(g.stats.hpMax, most + 40, "no more than 40")
        Pool.upgrade(g, "bone_feast"); Game.applyUpgrades(g)
        g.shellCharges = 0
        elite()
        t.eq(g.stats.hpMax, most + 40)
        t.eq(g.shellCharges, 1, "III: a shell")
    end,
}
