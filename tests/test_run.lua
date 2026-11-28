-- Phase 3: the run loop (draft, shop, victory), weapon patterns, evolutions
-- and the run summary.
local Game = require("game")
local Stats = require("stats")
local Upgrades = require("upgrades")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function playerGlobs(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "player" then n = n + 1 end end
    return n
end

-- A lone stationary drone at (cx, cy), already solid.
local function drone(g, cx, cy)
    local a = { type = "drone", hp = 1, w = 33, h = 30, state = "cruise", cx = cx, cy = cy, vx = 0, vy = 0 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["a cleared wave opens a draft of three cards after the catch window"] = function(t)
        local g = H.started(1)
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        H.run(g, 1.0)
        t.eq(g.mode, "waveclear", "still catching scrap")
        H.run(g, 1.1)
        t.eq(g.mode, "draft")
        t.eq(#g.draft.offers, 3)
        t.eq(g.wave, 1, "the wave number moves on only when the draft ends")
        local bulletsBefore, pickups = #g.bullets, #g.pickups
        H.run(g, 1.0)
        t.eq(g.mode, "draft", "the draft waits for the player")
        t.eq(#g.bullets, bulletsBefore); t.eq(#g.pickups, pickups)
    end,

    ["taking a card adds a stack, rebuilds stats and starts the next wave"] = function(t)
        local g = H.toDraft(H.started(1), { "rapid_fire", "heavy_rounds", "velocity" })
        local ok, id, n = g:draftPick(1)
        t.ok(ok, "pick accepted")
        t.eq(id, "rapid_fire"); t.eq(n, 1)
        t.eq(g.upgrades.rapid_fire, 1)
        t.near(g.stats.fireCooldown, Stats.BASE.fireCooldown * 0.87, 1e-12)
        t.eq(g.mode, "playing"); t.eq(g.wave, 2)
        t.eq(g.draft, nil)
        t.eq(g.run.picks[1], "rapid_fire")
        t.ok(not g:draftPick(1), "no picking outside a draft")
    end,

    ["rerolls cost scrap, rise within a draft and reset at the next"] = function(t)
        local g = H.toDraft(H.started(1))
        g.scrap = 12
        local first = table.concat(g.draft.offers, ",")
        t.eq(g:rerollCost(), 5)
        t.ok(g:draftReroll(), "first reroll")
        t.eq(g.scrap, 7)
        t.ok(table.concat(g.draft.offers, ",") ~= first, "new cards")
        t.eq(g:rerollCost(), 8, "the next reroll costs more")
        t.ok(not g:draftReroll(), "not enough scrap")
        t.eq(g.scrap, 7, "a refused reroll costs nothing")
        g:draftSkip()
        H.toDraft(g)
        t.eq(g:rerollCost(), 5, "a new draft starts at the base price")
    end,

    ["rerolls never change the swarm"] = function(t)
        local a, b = H.toDraft(H.started(4)), H.toDraft(H.started(4))
        b.scrap = 100
        b:draftReroll(); b:draftReroll()
        a:draftSkip(); b:draftSkip()
        t.eq(a.rng.state, b.rng.state, "enemy randomness is untouched by the draft")
    end,

    ["a shield layer costs scrap, rises per purchase and never exceeds the maximum"] = function(t)
        local g = H.toDraft(H.started(1))
        g.scrap = 100
        t.ok(not g:draftBuyShield(), "shields already full")
        t.eq(g.scrap, 100)
        g.shields = 0
        t.eq(g:shieldCost(), 20)
        t.ok(g:draftBuyShield())
        t.eq(g.shields, 1); t.eq(g.scrap, 80)
        t.eq(g:shieldCost(), 35, "the price rises for the rest of the run")
        t.ok(not g:draftBuyShield(), "never above the maximum")
        g.shields, g.scrap = 0, 30
        t.ok(not g:draftBuyShield(), "not enough scrap")
    end,

    ["skipping pays scrap and starts the next wave"] = function(t)
        local g = H.toDraft(H.started(1))
        g.scrap = 3
        t.ok(g:draftSkip())
        t.eq(g.scrap, 3 + Game.SKIP_SCRAP)
        t.eq(g.mode, "playing"); t.eq(g.wave, 2)
    end,

    ["hull plating's new layer arrives filled"] = function(t)
        local g = H.toDraft(H.started(1), { "hull_plating" })
        g:draftPick(1)
        t.eq(g.stats.shieldMax, 2); t.eq(g.shields, 2)
        H.toDraft(g, { "hull_plating" })
        g.shields = 0
        g:draftPick(1)
        t.eq(g.stats.shieldMax, 3); t.eq(g.shields, 1, "only the new layer is filled")
    end,

    ["clearing the last wave wins the run without a draft"] = function(t)
        local g = H.startAtWave(Game.LAST_WAVE)
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        H.run(g, 2.1)
        t.eq(g.mode, "victory")
        t.eq(g.run.result, "won")
        t.eq(g.run.wavesCleared, Game.LAST_WAVE)
        H.run(g, 1.0)
        t.eq(g.mode, "victory", "the summary waits")
        g:keypressed("space")
        t.eq(g.mode, "victory", "the Bomb key does not restart")
        g:keypressed("return")
        t.eq(g.mode, "playing"); t.eq(g.wave, 1)
        t.eq(next(g.upgrades), nil, "a new run starts with no upgrades")
        t.eq(g.run.kills, 0)
    end,

    ["a volley fires one glob per spitter plus the fan"] = function(t)
        local g = H.give(H.started(1), "twin_cannons", 3)     -- 3 spitters
        H.give(g, "spread", 1)                                -- +2 angled globs
        H.calm(g)
        g.bullets, g.fireCooldown = {}, 0
        g:update(DT, {})
        t.eq(playerGlobs(g), 5)
        local angled = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" and b.vx ~= 0 then
                angled = angled + 1
                t.eq(b.look, "spread")
            end
        end
        t.eq(angled, 2)
    end,

    ["a piercing glob hits each enemy in its path once"] = function(t)
        local g = H.give(H.started(1), "pierce", 1)
        H.calm(g); g.fireCooldown = math.huge
        g.aliens, g.bullets = {}, {}
        local low, high = drone(g, 300, 330), drone(g, 300, 200)
        low.hp, high.hp = 3, 3
        g.bullets[1] = { x = 296, y = 380, w = 9, h = 24, owner = "player", vx = 0, vy = -640,
            damage = 1, pierce = 1, hits = {} }
        H.run(g, 0.5)
        t.eq(low.hp, 2, "the first enemy is hit once, not once per tick")
        t.eq(high.hp, 2, "the glob carries on into the second")
        t.eq(playerGlobs(g), 0, "and stops there")
    end,

    ["a Skewer glob splashes acid on enemies nearby"] = function(t)
        local g = H.give(H.started(1), "pierce", 5)
        t.ok(g.weapon.skewer, "Pierce evolved")
        H.calm(g); g.fireCooldown = math.huge
        g.aliens, g.bullets = {}, {}
        local target = drone(g, 300, 200)
        local near, far = drone(g, 354, 200), drone(g, 300 + 140, 200)
        target.hp, near.hp, far.hp = 5, 5, 5
        H.shootAt(g, target)
        g:update(DT, {})
        t.eq(target.hp, 4)
        t.near(near.hp, 5 - Upgrades.SKEWER_SPLASH, 1e-12, "the neighbour is splashed")
        t.eq(far.hp, 5, "enemies out of range are not")
        t.ok(H.hasEvent(g, "splash"), "splash event")
    end,

    ["Spore Storm bursts a ring of globs every few seconds"] = function(t)
        local g = H.give(H.started(1), "spread", 5)
        t.ok(g.weapon.sporeStorm)
        H.calm(g); g.fireCooldown = math.huge
        g.bullets = {}
        g.ringTimer = DT / 2
        g:update(DT, {})
        t.eq(playerGlobs(g), Upgrades.SPORE_RING_GLOBS)
        t.ok(H.hasEvent(g, "sporering"))
        local down = 0
        for _, b in ipairs(g.bullets) do if b.vy > 0 then down = down + 1 end end
        t.ok(down > 0, "the ring fires in every direction")
        t.near(g.ringTimer, Upgrades.SPORE_RING_EVERY, 1e-9)
    end,

    ["Living Carapace: a shield break sets off a free Bomb"] = function(t)
        local g = H.give(H.started(1), "hull_plating", 5)
        t.ok(g.weapon.carapace)
        t.eq(g.shields, 6)
        H.calm(g); g.fireCooldown = math.huge
        g.aliens = {}
        local p = g.player
        local victim = drone(g, p.x + p.w / 2 + 150, p.y - 60)
        g.bombCharge = 0.5
        p.invulnerable = 0                    -- the pick's spawn safety
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.shields, 5)
        local bomb = H.hasEvent(g, "bomb")
        t.ok(bomb and bomb.free, "a free bomb went off")
        -- Not spent (its kill even adds a little charge, as every kill does).
        t.ok(g.bombCharge >= 0.5, "the Bomb's own charge is not spent: " .. g.bombCharge)
        t.ok(not H.contains(g.aliens, victim), "it hits enemies in range")
    end,

    ["Salvager's fractions carry over to later pickups"] = function(t)
        local g = H.give(H.started(1), "salvager", 1)
        H.calm(g); g.fireCooldown = math.huge
        g.scrap = 0
        local p = g.player
        for _ = 1, 5 do
            g.pickups = { { kind = "scrap", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
            g:update(DT, {})
        end
        t.eq(g.scrap, 6, "five pickups at +20% pay six")
    end,

    ["the run summary counts kills, best chain, time and scrap"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        local t0 = g.run.time
        t.ok(t0 > 0, "time runs during play")
        for i = 1, 3 do H.shootAt(g, formed[i]); g:update(DT, {}) end
        t.eq(g.run.kills, 3)
        t.eq(g.run.bestChain, 3)
        H.run(g, 2.0)                                -- the chain lapses
        H.shootAt(g, formed[4]); g:update(DT, {})
        t.eq(g.run.kills, 4)
        t.eq(g.run.bestChain, 3, "the best chain is kept")
        local p = g.player
        g.pickups = { { kind = "scrap", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.ok(g.run.scrapEarned >= 1, "collected scrap is counted")
        g.shields, g.bombCharge = 0, 0
        H.shootPlayer(g); p.invulnerable, p.dashSafe = 0, 0
        g:update(DT, {})
        t.eq(g.mode, "gameover")
        t.eq(g.run.result, "dead")
        t.eq(g.run.wavesCleared, 0)
    end,
}
