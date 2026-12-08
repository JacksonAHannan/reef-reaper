-- The Hide's new cards (cardfx.lua; the card set, phase D, D8): what
-- happens when chitin cracks.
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

-- A crack, as the game has one (traits.lua onCrack: the arsenal's, then the cards').
-- A crack: a hit (health.lua; any hit that lands since W73), the crack cards going off.
local function crack(g)
    require("health").take(g, 10)
    Traits.onCrack(g)
end

local function wait(g, seconds) for _ = 1, math.ceil(seconds / DT) do CardFx.hideTick(g, DT) end end

local function shot(x, y)
    return { x = x - 3, y = y - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "pellet" }
end

local function hide(fn) fn() end   -- (every part is on the new cards)

return {
    ["Toxic Hide: a crack poisons fish within 200 px, 4 stacks (6 from II); III stings them again 2 s later"] = function(t)
        hide(function()
            local g = with("toxic_hide", 1)
            local px, py = center(g)
            local near, far = fish(g, px + 150, py, 500), fish(g, px + 260, py, 500)
            crack(g)
            t.eq(near.venomStacks, 4)
            t.eq(far.venomStacks, nil, "200 px")
            local g3 = with("toxic_hide", 3)
            local x, y = center(g3)
            local a = fish(g3, x + 100, y, 500)
            crack(g3)
            t.eq(a.venomStacks, 6)
            a.venomStacks = 0
            wait(g3, 2.05)
            t.eq(a.venomStacks, 6, "stung again")
        end)
    end,

    ["Fevered Hide: below full health, each poison stack counts as 2 (II: lasts 6 s); III: half or below, triple"] = function(t)
        hide(function()
            local g = with("fevered_hide", 2)
            local a = fish(g, 300, 200, 500)
            g.hp, g.chitin = g.stats.hpMax, 0
            Game.poison(g, a)
            t.eq(a.venomStacks, 1, "full health, the chitin gone: one")
            g.hp = g.stats.hpMax - 1
            Game.poison(g, a)
            t.eq(a.venomStacks, 3, "below full: two")
            t.near(a.venom, 6, 1e-9, "II: 6 s")
            local g3 = with("fevered_hide", 3)
            local b = fish(g3, 300, 200, 500)
            g3.hp = g3.stats.hpMax / 2 + 1
            Game.poison(g3, b)
            t.eq(b.venomStacks, 2, "III above half: two")
            g3.hp = g3.stats.hpMax / 2
            Game.poison(g3, b)
            t.eq(b.venomStacks, 5, "half or below: three")
        end)
    end,

    ["Caustic Hide: a crack corrodes fish within 200 px, 3 stacks (5 from II); III leaves acid for 4 s"] = function(t)
        hide(function()
            local g = with("caustic_hide", 3)
            local px, py = center(g)
            local a = fish(g, px + 150, py, 500)
            local n0 = #g.trait.pools
            crack(g)
            t.eq(a.corrodeStacks, 5)
            local p = g.trait.pools[#g.trait.pools]
            t.ok(#g.trait.pools == n0 + 1 and p.life == 4 and p.corrode == 1, "an acid pool where you were")
        end)
    end,

    ["Static Hide: a crack paralyses fish within 220 px for 1.5 s (2 from II); III pulses again 2 s later"] = function(t)
        hide(function()
            local g = with("static_hide", 3)
            local px, py = center(g)
            local a = fish(g, px + 200, py, 500)
            crack(g)
            t.near(a.para, 2, 1e-9)
            a.para = nil
            wait(g, 2.05)
            t.ok((a.para or 0) > 0, "again")
        end)
    end,

    ["Brood Hide: a crack hatches 3 hatchlings (4 from II); III 3 more 2 s later"] = function(t)
        hide(function()
            local g = with("brood_hide", 3)
            Traits.onDash(g)                           -- (the arsenal's state)
            local n0 = #g.arsenal.hatch
            crack(g)
            t.eq(#g.arsenal.hatch - n0, 4)
            wait(g, 2.05)
            t.eq(#g.arsenal.hatch - n0, 7, "3 more")
        end)
    end,

    ["Husk Pod: a crack leaves a husk that bursts into 6 spores 1 s later (9 from II); III again 2 s on"] = function(t)
        hide(function()
            local g = with("husk_pod", 3)
            crack(g)
            local function spores() local n = 0; for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end; return n end
            t.eq(#g.cardfx.husks, 1)
            wait(g, 0.9)
            t.eq(spores(), 0, "not yet")
            wait(g, 0.2)
            t.eq(spores(), 9)
            wait(g, 2.05)
            t.eq(spores(), 18, "III: again")
            t.eq(#g.cardfx.husks, 0)
        end)
    end,

    ["Ink Sac: a crack wipes shots twice as far, untouchable 1 s longer (1.5 from II); III inks fish within 250 px"] = function(t)
        hide(function()
            local base = H.started(1).stats.invulnTime
            t.near(with("evasive", 1).stats.invulnTime - base, 1, 1e-9)
            t.near(with("evasive", 2).stats.invulnTime - base, 1.5, 1e-9)
            local g = with("evasive", 3)
            local px, py = center(g)
            local a = fish(g, px + 200, py - 100, 500)
            crack(g)
            t.ok((a.inkT or 0) > 0, "III inks")
        end)
    end,

    ["Cuttle Ghost: a crack leaves an ink double that draws every aimed shot for 2 s (3 from II); III bursts"] = function(t)
        hide(function()
            local g = with("cuttle_ghost", 3)
            local px, py = center(g)
            crack(g)
            local gh = g.cardfx.ghost
            t.ok(gh, "the double")
            g.player.x = g.player.x + 200                  -- (you swim away)
            local x2, y2 = center(g)
            local tx, ty = CardFx.aimAt(g, x2, y2)
            t.ok(tx == gh.x and ty == gh.y, "aimed at it, not you")
            local a = fish(g, px + 60, py, 500)
            wait(g, 3.05)
            t.eq(g.cardfx.ghost, nil, "gone after 3 s")
            t.ok((a.inkT or 0) > 0, "III: it burst, inking")
        end)
    end,

    ["Last Stand: a quarter health or below, +20% damage and 20% tempo (+40%, 30% from II); III's 20 kills heal"] = function(t)
        hide(function()
            t.near(Arsenal.T.last_stand.mul[3], 1.4, 1e-9)
            t.near(Arsenal.T.last_stand.tempo[3], 1.3, 1e-9)
            local HEAL = require("health").HEAL
            local g = with("last_stand", 3)
            g.hp = 10
            for _ = 1, 19 do CardFx.hideKill(g, fish(g, 300, 200, 1)) end
            t.eq(g.hp, 10)
            CardFx.hideKill(g, fish(g, 300, 200, 1))
            t.eq(g.hp, 10 + require("health").of(g, HEAL), "healed")
            g.hp = 10
            for _ = 1, 20 do CardFx.hideKill(g, fish(g, 300, 200, 1)) end
            t.eq(g.hp, 10, "once a wave")
            local w = with("last_stand", 3)
            local above = math.floor(w.stats.hpMax * require("health").STAND) + 1   -- (a Hide card adds health: W73)
            w.hp = above
            for _ = 1, 20 do CardFx.hideKill(w, fish(w, 300, 200, 1)) end
            t.eq(w.hp, above, "above a quarter: the kills count for nothing")
        end)
    end,

    ["Blood Oath: a crack keeps the chain and wounds fish within 200 px (300 from II); III's bite kills refund the dash"] = function(t)
        hide(function()
            local g = with("blood_oath", 3)
            local px, py = center(g)
            local a = fish(g, px + 250, py, 100)
            g.chain, g.chainTimer = 7, 2
            g.player.invulnerable, g.player.dashSafe = 0, 0
            g.bullets = { shot(px, py) }
            g:update(DT, {})
            t.ok(g.chitin < g.stats.chitinMax, "cracked")
            t.eq(g.chain, 7, "the chain kept")
            t.ok(a.hp <= 74 + 1e-9, "wounded")
            g.dashCharges, g.dashRegen = g.stats.dashCharges - 1, { g.stats.dashCooldown }
            CardFx.hideKill(g, a, "dash")
            t.ok((g.dashRegen[1] or 0) <= 1e-9, "a bite kill gave the dash back")
        end)
    end,

    ["Spined Hide: a crack throws 8 spines (12 from II); III 12 more 1 s later"] = function(t)
        hide(function()
            t.eq(Arsenal.T.spined_hide.n[3], 12)
            local g = with("spined_hide", 3)
            Traits.onDash(g)
            crack(g)
            t.eq(g.arsenal.ring, 12)
            g.arsenal.ring = 0
            wait(g, 1.05)
            t.eq(g.arsenal.ring, 12, "12 more")
        end)
    end,

    -- (W73, the owner's pick, 2026-12-08: "mends a third (I-II) or half
    -- (III) of broken chitin at each clear, instead of healing after a crack".)
    ["Nacre Bulwark: at each clear a third of the broken chitin mends (at least 10 from II; half at III)"] = function(t)
        hide(function()
            local g = with("nacre_bulwark", 1)
            g.hp, g.chitin = 20, 0
            crack(g)
            wait(g, 25)
            t.eq(g.hp, 10, "a crack heals nothing now")
            g.stats.chitinMax, g.chitin = 30, 0
            t.near(CardFx.onClear(g), 10, 1e-9, "a third of 30 broken")
            t.near(g.chitin, 10, 1e-9)
            g.stats.chitinMax, g.chitin = 20, 17
            t.near(CardFx.onClear(g), 1, 1e-9, "a third of 3")
            local g2 = with("nacre_bulwark", 2)
            g2.chitin = 5
            t.near(CardFx.onClear(g2), 10, 1e-9, "II: at least 10")
            g2.chitin = 15
            t.near(CardFx.onClear(g2), 5, 1e-9, "no more than is broken")
            local g3 = with("nacre_bulwark", 3)
            g3.stats.chitinMax, g3.chitin = 40, 0
            t.near(CardFx.onClear(g3), 20, 1e-9, "III: half")
            t.near(CardFx.onClear(g3), 10, 1e-9, "the next clear: half of the 20 left")
            g3.chitin = g3.stats.chitinMax
            t.eq(CardFx.onClear(g3), 0, "whole: nothing")
        end)
    end,

    ["Nacre Bulwark mends as a real wave clears"] = function(t)
        local g = H.started(1)
        Pool.take(g, "nacre_bulwark"); Game.applyUpgrades(g)
        g.chitin = 0
        g.player.invulnerable = 99
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        t.near(g.chitin, 20 / 3, 1e-9, "a third of the 20 broken")
        t.ok(H.hasEvent(g, "shieldup"), "with the mend's cue")
    end,

}
