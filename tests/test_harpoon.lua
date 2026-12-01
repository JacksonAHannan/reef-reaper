-- The Harpoon Eel's harpoon (the balance pass, 2026-11-29): every dash ends
-- by throwing it straight on along the dash. It pierces fish, so the Eel
-- has reach; no other creature throws one. Its kit and items (harpoon.lua;
-- the user, 2026-11-29): it homes a little, the Whaler milestone gives it an
-- explosive tip, six spit items carry over, four items are its own, and its
-- first pick of a run offers one.
local Game = require("game")
local Pool = require("pool")
local Items = require("items")
local Traits = require("traits")
local Creatures = require("creatures")
local Milestones = require("milestones")
local Save = require("save")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- An Eel run (or another creature's) holding items, each upgraded to tiers[id].
local function started(creature, items, tiers)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "harpoon_eel")
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    for id, n in pairs(tiers or {}) do
        for _ = 2, n do H.upgrade(g, id) end
    end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
end

local function harpoons(g)
    local out = {}
    for _, b in ipairs(g.bullets) do
        if b.harpoon then out[#out + 1] = b end
    end
    return out
end

local function centre(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A fish at (x, y).
local function fishAt(g, x, y, hp)
    local a = { type = "drone", hp = hp or 100, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

-- A column of big fish straight above the creature, well past its burst.
local function column(g, n, gap, from)
    local x, y = centre(g)
    local out = {}
    for k = 1, n do out[k] = fishAt(g, x, y - from - (k - 1) * gap) end
    return out
end

-- Dash straight up: the harpoon leaves where the dash ends.
local function throwUp(g)
    g:update(DT, { moveY = -1, dash = true })
end

-- Run until fish a is first hit (at most a second).
local function untilHit(g, a)
    local hp = a.hp
    for _ = 1, math.ceil(1 / DT) do
        g:update(DT, {})
        if a.hp < hp then return true end
    end
    return false
end

local function isHarpoonItem(id)
    local def = Pool.def(id)
    if def.needs == "harpoon" or def.orNeeds == "harpoon" then return true end
    local own = def.alt and def.alt.harpoon_eel             -- (a new card's own text for the Eel)
    return own and own[1]:lower():find("harpoon", 1, true) ~= nil or false
end

return {
    ["each dash ends by throwing the harpoon the way the dash was aimed"] = function(t)
        local g = started()
        g:update(DT, { moveX = 1, dash = true })
        t.eq(#harpoons(g), 0, "not while the dash runs")
        H.run(g, 0.25, {})
        local list = harpoons(g)
        t.eq(#list, 1, "one harpoon as it ends")
        t.ok(list[1].vx > 0 and math.abs(list[1].vy) < 1e-9, "straight on to the right")
        t.near(math.sqrt(list[1].vx ^ 2 + list[1].vy ^ 2), Game.HARPOON.SPEED, 1e-6)
    end,

    ["it hits for HARPOON.DAMAGE and runs on through PIERCE more fish"] = function(t)
        local g = started()
        -- The dash runs up dashDistance; the fish start well beyond its end
        -- and its burst.
        local fish = column(g, Game.HARPOON.PIERCE + 2, 40, g.stats.dashDistance + 160)
        throwUp(g)
        H.run(g, 1.0, {})
        local d = g.stats.damage * Game.HARPOON.DAMAGE
        for k = 1, Game.HARPOON.PIERCE + 1 do
            t.near(100 - fish[k].hp, d, 1e-6, "fish " .. k .. " is hit")
        end
        t.eq(fish[Game.HARPOON.PIERCE + 2].hp, 100, "the next is not")
    end,

    ["a cut-short dash still throws, and other creatures throw none"] = function(t)
        local g = started()
        throwUp(g)
        H.run(g, 0.06, {})
        g:update(DT, { moveX = 1, dash = true })        -- cut in with the second charge
        t.eq(#harpoons(g), 1, "the cut dash threw its harpoon")
        t.ok(harpoons(g)[1].vy < 0, "the way that dash was aimed")
        local s = started("spitfin", { "burst_bladder" })  -- a burst, but no harpoon
        s.fireCooldown = math.huge
        throwUp(s)
        H.run(s, 0.4, {})
        t.eq(#harpoons(s), 0)
    end,

    -- The base kit --------------------------------------------------------------
    ["the harpoon homes a little: it curves onto a fish off its line"] = function(t)
        local function hits(seek)
            local keep = Game.HARPOON.SEEK
            Game.HARPOON.SEEK = seek
            local g = started()
            g:setAimAssist(false)                       -- the harpoon's homing alone
            local x, y = centre(g)
            local a = fishAt(g, x + 50, y - g.stats.dashDistance - 200)
            throwUp(g)
            H.run(g, 0.8, {})
            Game.HARPOON.SEEK = keep
            return a.hp < 100
        end
        t.ok(not hits(0), "a straight harpoon passes it by")
        t.ok(hits(Game.HARPOON.SEEK), "the homing one hits it")
    end,

    ["the Whaler milestone's explosive tip bursts on every fish it hits"] = function(t)
        local function splash(perks)
            local g = started()
            g:setPerks(perks)
            local x, y = centre(g)
            local top = y - g.stats.dashDistance - 160
            local a = fishAt(g, x, top)
            local b = fishAt(g, x + 45, top)
            throwUp(g)
            t.ok(untilHit(g, a), "the harpoon hit the first fish")
            return 100 - b.hp                          -- the same tick: only a splash reaches it
        end
        t.eq(splash(nil), 0, "no tip: nothing beside it")
        t.near(splash({ harpoon_tip = true }), Game.HARPOON.DAMAGE * Game.HARPOON.tip.share, 1e-6, "the tip's burst")
        local p = Save.defaults()
        p.creature = { harpoon_eel = { runs = 1, wins = 0, bestWave = 7, threat = 0 } }
        Milestones.claim(p)
        t.ok(not Milestones.perks(p).harpoon_tip, "not before wave 8")
        p.creature.harpoon_eel.bestWave = 8
        Milestones.claim(p)
        t.ok(Milestones.perks(p).harpoon_tip, "the Whaler opens it")
        t.ok(Milestones.perks(nil, true).harpoon_tip, "and the dev cheat opens every perk")
    end,

    -- The spit items that carry over ----------------------------------------------
    ["six spit items carry over to the harpoon, with the Eel's own wording"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local carried = { "seeker_barbs", "caustic_burst", "arc_nerve", "brood_sacs", "rebound", "ghostwater" }
        for _, id in ipairs(carried) do
            t.eq(Pool.def(id).orNeeds, "harpoon", id)
            t.ok(Pool.text(id, "harpoon_eel", 1):find("harpoon"), id .. " reads as a harpoon card for the Eel")
            t.ok(not Pool.text(id, "spitfin", 1):find("harpoon"), id .. " and as a glob card for the others")
        end
        local g = started(nil, { "seeker_barbs", "caustic_burst" })
        throwUp(g)
        H.run(g, 0.25, {})
        local b = harpoons(g)[1]
        t.ok(b.mods.seek, "Seeker Barbs rides on it")
        t.eq(b.mods.caustic, 1, "Caustic Burst rides on it")
        local seen = {}
        local rng = RNG.new(5)
        local provides = Creatures.DEFS.harpoon_eel.provides
        local fresh = started()
        for _ = 1, 3000 do
            for _, id in ipairs(Pool.offer(rng, fresh, 3, { provides = provides })) do seen[id] = true end
        end
        for _, id in ipairs(carried) do t.ok(seen[id], "the Eel is offered " .. id) end
        t.ok(not seen.eel_wave and not seen.acid_jet, "but not the spit items that do not fit")
        end)
    end,

    -- Its own items ------------------------------------------------------------------
    ["Twin Barbs throws a fan of harpoons"] = function(t)
        local g = started(nil, { "twin_barbs" })
        throwUp(g)
        H.run(g, 0.25, {})
        local list = harpoons(g)
        t.eq(#list, 2, "two at I")
        local a1 = math.atan2(list[1].vy, list[1].vx)
        local a2 = math.atan2(list[2].vy, list[2].vx)
        t.near(math.abs(a1 - a2), Game.HARPOON.twin.step, 1e-6, "a narrow fan")
        local g3 = started(nil, { "twin_barbs" }, { twin_barbs = 3 })
        throwUp(g3)
        H.run(g3, 0.25, {})
        list = harpoons(g3)
        t.eq(#list, 3, "three at III")
        t.eq(list[1].pierce, Game.HARPOON.PIERCE + 1, "each running through one more")
    end,

    ["Reel Line: the harpoon swims home, hitting fish again on the way"] = function(t)
        local g = started(nil, { "reel_line" })
        local x, y = centre(g)
        local a = fishAt(g, x, y - g.stats.dashDistance - 150)
        throwUp(g)
        H.run(g, 2, {})
        local d = g.stats.damage * Game.HARPOON.DAMAGE
        t.near(100 - a.hp, d * (1 + Game.HARPOON.reel.back[1]), 1e-6, "out, then back at half damage")
        t.eq(#harpoons(g), 0, "home again: gone")
    end,

    ["Pinning Barb pins the fish it hits, and opens the freeze items"] = function(t)
        local g = started(nil, { "pinning_barb" })
        local x, y = centre(g)
        local a = fishAt(g, x, y - g.stats.dashDistance - 150)
        throwUp(g)
        t.ok(untilHit(g, a), "hit")
        t.ok(a.para and a.para > Game.HARPOON.pin.time[1] - 0.05, "pinned")
        local c = Creatures.get("harpoon_eel")
        t.ok(Traits.provides(g, c.provides, c.dashBurst).freeze, "Shock Reflex can be offered now")
    end,

    ["Blood Line: a harpoon that kills enough fish gives the dash back"] = function(t)
        local function charges(items, tiers)
            local g = started("harpoon_eel", items, tiers)
            local x, y = centre(g)
            fishAt(g, x, y - g.stats.dashDistance - 150, 1)
            throwUp(g)
            H.run(g, 0.5, {})
            return g.dashCharges, g.stats.dashCharges
        end
        local n, max = charges()
        t.eq(n, max - 1, "without it, the dash is still regrowing")
        n, max = charges({ "blood_line" }, { blood_line = 3 })
        t.eq(n, max, "a kill gave it back (III: one kill)")
    end,

    -- The first pick ------------------------------------------------------------------
    ["the Eel's first pick of a run always offers a harpoon item"] = function(t)
        for seed = 1, 25 do
            local g = Game.new({ seed = seed })
            g:setCreature("harpoon_eel")
            g:keypressed("return")
            H.toDraft(g, nil, 0)                   -- the first shop (shop.lua)
            local any = false
            for _, id in ipairs(g.shop.offers) do any = any or isHarpoonItem(id) end
            t.ok(any, "seed " .. seed)
        end
        -- The rule itself: with the guarantee every offer holds one; without
        -- it, some do not.
        local rng = RNG.new(9)
        local provides = Creatures.DEFS.harpoon_eel.provides
        local fresh = started()
        local lacking = 0
        for _ = 1, 300 do
            local with, without = false, false
            for _, id in ipairs(Pool.offer(rng, fresh, 3, { provides = provides, guarantee = "harpoon" })) do
                with = with or isHarpoonItem(id)
            end
            for _, id in ipairs(Pool.offer(rng, fresh, 3, { provides = provides })) do
                without = without or isHarpoonItem(id)
            end
            t.ok(with, "guaranteed")
            if not without then lacking = lacking + 1 end
        end
        t.ok(lacking > 0, "unguaranteed offers can lack one")
    end,
}
