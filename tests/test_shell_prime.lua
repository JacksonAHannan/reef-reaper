-- A primed gorge or wide pulse is a loaded shell (the owner's pick,
-- 2026-12-08, W74): the Tiger and the Anglerfish never store a shell
-- (cardfx2.lua X.loadShell primes instead), so every rule that reads shells
-- reads X.shellsLoaded / X.shellsFull: Pearl Eye, Coral Crown, Pearl Lance,
-- Nautilus Eye III and the "with 3 loaded" III clauses.
local Game = require("game")
local Pool = require("pool")
local Traits = require("traits")
local CardFx = require("cardfx")
local X = require("cardfx2")
local Health = require("health")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function started(creature, items, tiers)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature)
    g:keypressed("return")
    for _, id in ipairs(items or {}) do Pool.take(g, id) end
    for id, n in pairs(tiers or {}) do
        for _ = 2, n do Pool.upgrade(g, id) end
    end
    Game.applyUpgrades(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function centre(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fishAt(g, x, y, hp)
    local a = { type = "drone", hp = hp or 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

-- Dash straight up and run until it snaps; the snap's event (or nil).
local function dashUp(g)
    g:update(DT, { moveY = -1, dash = true })
    for _ = 1, math.ceil(Game.DASH_TIME / DT) + 3 do
        local e = H.hasEvent(g, "dashburst")
        if e then return e end
        g:update(DT, {})
    end
    return H.hasEvent(g, "dashburst")
end

-- Set a creature's one shell primed or not.
local function prime(g, on)
    if g.creatureId == "harpoon_eel" then g.gorgeReady = on else g.widePulse = on or nil end
end

return {
    ["the shell count: the stored charges, or one for a primed gorge or wide pulse"] = function(t)
        local s = started("spitfin")
        s.shellCharges = 2
        t.eq(X.shellsLoaded(s), 2)
        t.ok(not X.shellsFull(s, 3), "a spitter needs 3 for a III clause")
        s.shellCharges = 3
        t.ok(X.shellsFull(s, 3))
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            local g = started(c)
            g.shellCharges = 3                             -- (never stored: not read)
            prime(g, false)
            t.eq(X.shellsLoaded(g), 0, c .. ": nothing primed")
            t.ok(not X.shellsFull(g, 3), c)
            prime(g, true)
            t.eq(X.shellsLoaded(g), 1, c .. ": primed, one shell")
            t.ok(X.shellsFull(g, 3), c .. ": its one is all it holds")
        end
    end,

    ["Pearl Eye II: +20% damage while a gorge or a wide pulse is primed"] = function(t)
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            local g = started(c, { "pearl_eye" }, { pearl_eye = 2 })
            prime(g, false)
            local base = X.attackBonus(g)
            prime(g, true)
            t.near(X.attackBonus(g) - base, 0.2, 1e-9, c)
        end
    end,

    ["Pearl Eye III: spending the gorge (or the wide pulse) wipes the shots near you"] = function(t)
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            local g = started(c, { "pearl_eye" }, { pearl_eye = 3 })
            prime(g, true)
            X.tick(g, DT)
            local x, y = centre(g)
            g.bullets[#g.bullets + 1] = { x = x + 50, y = y, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
            prime(g, false)
            X.tick(g, DT)
            X.tick(g, DT)
            t.eq(#g.bullets, 0, c)
        end
    end,

    ["Coral Crown: a primed gorge or wide pulse is a load; the 5th heals"] = function(t)
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            local g = started(c)
            g.ranks = { SHELL = 4 }
            g.hp = 10
            local x, y = centre(g)
            for _ = 1, 4 do
                prime(g, false)
                X.loadShell(g, x, y)
                X.loadShell(g, x, y)                       -- (already primed: no load)
            end
            t.eq(g.hp, 10, c .. ": 4 loads")
            prime(g, false)
            X.loadShell(g, x, y)
            t.near(g.hp, 10 + Health.of(g, Health.HEAL), 1e-9, c .. ": the 5th heals")   -- (W73: a share of max health)
        end
        -- The Tiger's Jaw button primes a gorge too: a load.
        local g = started("harpoon_eel")
        g.ranks = { SHELL = 4 }
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(g.gorgeReady)
        t.eq(g.trait.shellsLoaded, 1)
    end,

    ["Pearl Lance: the Tiger's gorging bite corrodes the fish it hits and leaves acid"] = function(t)
        local g = started("harpoon_eel")
        g.duos = { pearl_lance = true }
        local x, y = centre(g)
        local plain = fishAt(g, x, y - g.stats.dashDistance - 90)
        dashUp(g)
        t.eq(plain.corrodeStacks or 0, 0, "a plain snap: no lance")
        H.run(g, 1.5)
        g.aliens, g.trait.pools = {}, {}
        x, y = centre(g)
        local a = fishAt(g, x, y - g.stats.dashDistance - 90)
        g.gorgeReady = true
        dashUp(g)
        t.eq(a.corrodeStacks, 1, "the gorge: corrode 1")
        t.ok(#g.trait.pools >= 1, "and acid behind")
    end,

    ["Pearl Lance: the Anglerfish's wide pulse corrodes; a wide pulse goes out without Nacre Throat"] = function(t)
        local g = started("anglerfish")
        g.duos = { pearl_lance = true }
        local x, y = centre(g)
        local a = fishAt(g, x + 40, y - 30)
        g.auraT = 0
        g:update(DT, {})
        t.eq(a.corrodeStacks or 0, 0, "a plain pulse: no lance")
        g.widePulse = true
        g.auraT = 0
        g:update(DT, {})
        t.eq(a.corrodeStacks, 1, "the wide pulse: corrode 1")
        t.ok(not g.widePulse, "spent, with no Nacre Throat grown")
        t.ok(#g.trait.pools >= 1, "and acid behind")
    end,

    ["Nautilus Eye III: a primed gorge or wide pulse counts as 10 chitin"] = function(t)
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            local g = started(c, { "nautilus_eye" }, { nautilus_eye = 3 })
            prime(g, false)
            local base = CardFx.damageMul(g)
            prime(g, true)
            t.near(CardFx.damageMul(g) - base, CardFx.E.nautilus.per, 1e-9, c)
        end
    end,

    ["the shell cards and rules read their own words for the Tiger and the Anglerfish"] = function(t)
        local Lang = require("lang")
        local Families = require("families")
        local Fuse = require("fuse")
        for _, c in ipairs({ "harpoon_eel", "anglerfish" }) do
            for _, id in ipairs({ "pearl_eye", "pearl_bite", "calcified_gut", "pearl_heart", "pearl_cannon" }) do
                for tier = 1, 3 do
                    local own = Pool.text(id, c, tier)
                    t.ok(own ~= Pool.text(id, nil, tier), c .. " " .. id .. " " .. tier)
                    t.ok(not own:lower():find("shell"), c .. " " .. id .. ": no stored shells")
                end
            end
            t.ok(Pool.text("nautilus_eye", c, 3) ~= Pool.text("nautilus_eye", nil, 3), c .. " Nautilus Eye III")
            t.ok(Families.rankText(Families.RANKS.SHELL[4], c) ~= Families.rankText(Families.RANKS.SHELL[4]), c .. " Coral Crown")
            t.ok(Fuse.text("pearl_lance", c) ~= Fuse.text("pearl_lance"), c .. " Pearl Lance")
        end
        t.eq(Fuse.text("pearl_lance", "deepshell"), Lang.t("fusion.pearl_lance.text"))
    end,
}
