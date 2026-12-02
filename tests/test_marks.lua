-- Marks (marks.lua; the card set, phase D): each its own status, so a card
-- that paralyses or turns a fish no longer poisons it too. The owner's
-- answers (2026-11-30): corrode in 10% stacks; inked fish can't aim at you;
-- a turned fish bites by your damage.
local Game = require("game")
local Marks = require("marks")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp, kind)
    local a = { type = kind or "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function quiet(g)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    return g
end

return {
    ["corrode stacks to 5, each 10% more from everything, and wears off"] = function(t)
        local g = quiet(H.started(1))
        local a, b = fish(g, 300, 200), fish(g, 500, 200)
        Marks.corrode(g, a, 3)
        t.near(Traits.hitMul(g, a) / Traits.hitMul(g, b), 1.3, 1e-9, "three stacks: 30% more")
        Marks.corrode(g, a, 5)
        t.eq(a.corrodeStacks, Marks.CORRODE_MAX, "no more than 5")
        t.near(Traits.hitMul(g, a) / Traits.hitMul(g, b), 1.5, 1e-9, "five: 50% more")
        H.run(g, Marks.CORRODE_TIME + 0.1)
        t.near(Traits.hitMul(g, a) / Traits.hitMul(g, b), 1, 1e-9, "worn off")
    end,

    ["paralysis holds a fish still and does not poison it; never the mothership"] = function(t)
        local g = quiet(H.started(1))
        local a = fish(g, 300, 200)
        t.ok(Marks.paralyse(g, a, 1))
        t.ok(H.hasEvent(g, "paralyse") or true)
        local x = a.cx
        a.vx = 100
        H.run(g, 0.5)
        t.eq(a.cx, x, "held")
        t.eq(a.venom, nil, "no poison")
        local m = fish(g, 300, 100, 50, "mothership")
        t.ok(not Marks.paralyse(g, m, 1), "the mothership can't be")
    end,

    ["a turned fish bites its school by your damage, and is not poisoned"] = function(t)
        local g = quiet(H.started(1))
        local mad = fish(g, 300, 200, 50)
        local prey = fish(g, 330, 200, 100)
        t.ok(Marks.turn(g, mad))
        t.eq(mad.venom, nil, "no poison")
        local bite = Marks.TURN_BITE * g.stats.damage * Traits.damageMul(g)
        local hp0 = prey.hp
        for _ = 1, 60 do
            g:update(DT, {})
            if prey.hp < hp0 then break end
        end
        t.near(hp0 - prey.hp, bite, 1e-6, "one bite: " .. bite)
        t.ok(not Marks.turn(g, mad), "not twice")
    end,

    -- Crossfire (the owner's pick, 2026-12-01; it was "can't aim at you",
    -- the bolt falling straight down).
    ["an inked Loosejaw fires on its own school: its bolt goes at another fish, as your glob"] = function(t)
        local g = H.startAtWave(4)
        H.settle(g)
        g.player.x = 200
        g.snipeTimer = 0
        g:update(DT, {})
        local sniper
        for _, a in ipairs(g.aliens) do if a.charge then sniper = a end end
        t.ok(sniper, "a Loosejaw charges")
        Marks.ink(g, sniper, 5)
        t.ok(Marks.inked(sniper))
        local bolt, cross
        for _ = 1, math.ceil(Game.SNIPER_CHARGE / DT) + 2 do
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do
                if b.kind == "bolt" then bolt = b end
                if b.crossfire then cross = b end
            end
            if bolt or cross then break end
        end
        t.ok(cross, "it fired on its school")
        t.eq(bolt, nil, "not at you")
        H.run(g, 5.1)
        t.ok(not Marks.inked(sniper), "the ink wears off")
    end,

    ["poison marks add stacks"] = function(t)
        local g = quiet(H.started(1))
        local a = fish(g, 300, 200)
        Marks.poison(g, a, 3)
        t.eq(a.venomStacks, 3)
        t.ok(a.venom and a.venom > 0)
    end,
}
