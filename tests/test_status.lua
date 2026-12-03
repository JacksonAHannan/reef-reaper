-- Statuses (venom, paralysis, frenzy) and the Glass Medusa's stinging globs.
local Game = require("game")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- The spit is held: it aims itself at the nearest fish (2026-11-30), and
-- these fish are placed to test statuses, not to be spat at.
local function quiet(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.pulses = {}                       -- a staged scene: no flank swims in (swarm.lua pulses)
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function started(creature)
    local g = Game.new({ seed = 5 })
    if creature then g:setCreature(creature) end
    g:keypressed("return")
    return quiet(g)
end

local function fish(g, cx, cy, hp, state)
    local a = { type = "drone", hp = hp or 1, w = 33, h = 30, state = state or "cruise",
        cx = cx, cy = cy, vx = 0, vy = 0, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function glob(g, a)
    g.bullets[#g.bullets + 1] = { x = a.cx - 4, y = a.cy - 9, w = 9, h = 18, owner = "player",
        vx = 0, vy = 0, damage = g.stats.damage, pierce = 0 }
end

return {
    ["venom eats a fish over time and the kill still pays"] = function(t)
        local g = started()
        local a = fish(g, 300, 200, 2)
        a.venom, a.venomDps = Game.VENOM_TIME, 1
        H.run(g, 1.5)
        t.near(a.hp, 0.5, 0.02, "1 HP a second")
        t.eq(g.run.kills, 0)
        H.run(g, 0.6)
        t.eq(#g.aliens, 0, "venom killed it")
        t.eq(g.run.kills, 1, "and it counts as a kill")
        t.ok(#g.pickups > 0, "and drops meat")
    end,

    ["venom wears off"] = function(t)
        local g = started()
        local a = fish(g, 300, 200, 10)
        a.venom, a.venomDps = Game.VENOM_TIME, 1
        H.run(g, Game.VENOM_TIME + 0.5)
        t.eq(a.venom, nil)
        t.near(a.hp, 10 - Game.VENOM_TIME, 0.05, "3 s of venom, then no more")
    end,

    ["a paralysed fish hangs still, then swims on"] = function(t)
        local g = started()
        local a = fish(g, 300, 200, 5, "cruise")
        a.vx = 200                                       -- swimming steadily sideways
        a.para = Game.PARA_TIME
        local x0 = a.cx
        H.run(g, Game.PARA_TIME - 0.1)
        t.near(a.cx, x0, 1e-9, "it does not move while paralysed")
        H.run(g, 0.5)
        t.ok(a.cx > x0 + 5, "and moves again after")
        t.eq(a.para, nil)
    end,

    ["a paralysed fish bitten pays half again the meat"] = function(t)
        local g1, g2 = started(), started()
        fish(g1, 300, 200, 1)
        local a2 = fish(g2, 300, 200, 1)
        a2.para = 1
        Game.killAlienForTest(g1, 1, true)
        Game.killAlienForTest(g2, 1, true)
        t.eq(#g2.pickups, math.floor(#g1.pickups * Game.PARA_MEAT + 0.5))
    end,

    ["a paralysed fish eaten by a dash feeds half again as much"] = function(t)
        local g = started()
        local p = g.player
        local a = fish(g, p.x + p.w / 2 - 60, p.y + p.h / 2, 1)
        a.para = 1
        g:update(H.DT, { moveX = -1, dash = true })
        H.run(g, Game.DASH_TIME)
        t.ok(a.dead, "eaten")
        t.eq(g.meat, math.floor(1 * Game.PARA_MEAT * Game.BITE_XP + 0.5), "1 meat x 1.5 x 4")
    end,

    ["a frenzied fish bites its nearest neighbour, and those kills pay the player"] = function(t)
        local g = started()
        local mad = fish(g, 300, 200, 50)
        local near = fish(g, 360, 200, 2)
        local far = fish(g, 700, 200, 2)
        mad.frenzy, mad.frenzyCD = Game.FRENZY_TIME, 0
        H.run(g, Game.FRENZY_BITE_EVERY * 2 + 0.05)
        t.eq(far.hp, 2, "out of reach")
        t.ok(near.dead, "the neighbour is eaten")
        t.eq(g.run.kills, 1, "and the kill is the player's")
    end,

    -- The frenzy reworked (the user's playtest notes, 2026-11-29): it hunts one
    -- fish down, one bite for an older form on a younger, and swims home when
    -- its prey is dead. Its bite is a fixed bite scaled by your damage (the
    -- owner, 2026-11-30; marks.lua TURN_BITE; it was half its prey's health),
    -- so a fish 1.5 bites strong takes two.
    ["a frenzied fish chases its prey across the water and bites it until it dies"] = function(t)
        local Marks = require("marks")
        local Traits = require("traits")
        local g = started()
        local mad = fish(g, 300, 200, 50, "formation")
        mad.slot = g.slots and g.slots[1] or { row = 1, col = 1 }
        local bite = Marks.TURN_BITE * g.stats.damage * Traits.damageMul(g)
        local prey = fish(g, 300 + Game.FRENZY_RANGE - 40, 260, bite * 1.5)
        prey.maxHp = bite * 1.5
        mad.frenzy, mad.frenzyCD = Game.FRENZY_TIME, 0
        local d0 = math.abs(prey.cx - mad.cx)
        g:update(DT, {})
        t.eq(mad.state, "frenzied", "it leaves the school")
        H.run(g, 0.3)
        t.ok(math.abs(prey.cx - mad.cx) < d0 - 50, "it swims at its prey")
        local bites = 0
        for _ = 1, math.ceil(3 / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "frenzybite") then bites = bites + 1 end
            if prey.dead then break end
        end
        t.ok(prey.dead, "its prey dies")
        t.eq(bites, 2, "two bites: one does not kill a peer")
        g:update(DT, {})
        t.eq(mad.frenzy, nil, "the frenzy ends with its prey")
        t.eq(mad.state, "returning", "and it swims home")
    end,

    ["an older form's frenzied bite kills a younger fish at once"] = function(t)
        local g = started()
        local mad = fish(g, 300, 200, 50)
        mad.form = 2
        local prey = fish(g, 340, 200, 2)
        prey.maxHp = 2
        mad.frenzy, mad.frenzyCD = Game.FRENZY_TIME, 0
        local bites = 0
        for _ = 1, math.ceil(1 / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "frenzybite") then bites = bites + 1 end
            if prey.dead then break end
        end
        t.ok(prey.dead); t.eq(bites, 1, "one bite")
    end,

    ["a mothership never frenzies"] = function(t)
        local g = started("glass_medusa")
        local m = fish(g, 300, 200, 50, "cruise")
        m.type = "mothership"
        for _ = 1, 5 do Game.stingFish(g, m) end
        t.eq(m.frenzy, nil)
    end,

    -- (A chance a sting, the owner's pick, 2026-12-02: the third sting on a
    -- fish rarely came, the fish dead first.)
    ["the medusa's globs sting: venom on every hit, a frenzy by chance (15%)"] = function(t)
        local g = started("glass_medusa")
        t.ok(g.sting, "the medusa stings")
        t.near(g.sting.frenzyChance, 0.15, 1e-9)
        local a = fish(g, 300, 200, 100)
        g.sting = { venom = 3, para = 0, frenzyChance = 0.15 }   -- no paralysis, to count frenzies cleanly
        local roll = 0.5
        g.rng = { random = function(_, x, y) if x then return y and x or 1 end return roll end }
        for i = 1, 3 do
            glob(g, a)
            g:update(DT, {})
            t.ok(a.venom and a.venom > 2.9, "venom applied by sting " .. i)
            t.eq(a.frenzy, nil, "a roll over 15%: no frenzy after " .. i)
        end
        roll = 0.1
        glob(g, a)
        g:update(DT, {})
        t.ok(a.frenzy and a.frenzy > 0, "under 15%: the sting sends it into a frenzy")
    end,

    ["about one sting in five paralyses"] = function(t)
        local g = started("glass_medusa")
        local n, held = 400, 0
        for _ = 1, n do
            local a = { type = "drone", hp = 100, cx = 0, cy = 0, w = 1, h = 1, state = "cruise" }
            Game.stingFish(g, a)
            if a.para then held = held + 1 end
        end
        t.ok(held > n * 0.13 and held < n * 0.27, "paralysed " .. held .. " of " .. n)
    end,

    ["the mothership cannot be paralysed"] = function(t)
        local g = started("glass_medusa")
        g.sting = { venom = 3, para = 1 }
        local a = { type = "mothership", hp = 10, cx = 0, cy = 0, w = 1, h = 1, state = "cruise" }
        Game.stingFish(g, a)
        t.eq(a.para, nil)
        t.ok(a.venom, "but it still takes venom")
    end,

    ["a creature without a sting never applies statuses"] = function(t)
        local g = started("spitfin")
        t.eq(g.sting, nil)
        local a = fish(g, 300, 200, 100)
        glob(g, a)
        g:update(DT, {})
        t.eq(a.venom, nil); t.eq(a.para, nil); t.eq(a.frenzy, nil)
    end,

    ["every stinging creature's sting is well formed"] = function(t)
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.get(id)
            if c.sting then t.ok(type(c.sting.venom) == "number", id) end
        end
    end,
}
