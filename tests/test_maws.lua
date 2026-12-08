-- A Maw card a glob (the owner, 2026-12-04: "Make it so that adding a maw
-- part adds a glob source (ie two maws = old double shot, three maws = old
-- fan shot). Adjust for the non-glob based creatures to suit them (moray
-- shoots two jaws at a time, harpoon eel shoots double harpoons, angler gets
-- bigger aoe)"; their picks: each Maw card counts, at least one; every glob
-- full damage; the glow +20% reach a Maw). A fused pair counts as both
-- (W69, the owner, 2026-12-08: "Fusion for a maw takes away one of the
-- globs"; their pick of 2026-12-04 had it count one).
local Game = require("game")
local Body = require("body")
local Pool = require("pool")
local CardFx = require("cardfx")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local MAW = { "venom_glands", "caustic_spit", "numbing_spit", "rending_teeth" }

-- A run with n Maw cards grown (Twin Maws for a third, Twin Maws III for a
-- fourth).
local function maws(n, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.pickups, g.budgetLeft = {}, {}, {}, 99
    g.player.invulnerable = 99
    if n >= 3 then
        Pool.take(g, "twin_cannons")
        if n >= 4 then Pool.upgrade(g, "twin_cannons"); Pool.upgrade(g, "twin_cannons") end
    end
    for k = 1, n do Pool.take(g, MAW[k]) end
    Game.applyUpgrades(g)
    return g
end

local function fish(g, cx, cy)
    local a = { type = "drone", hp = 999, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

-- One volley at a fish far above: the globs it spat.
local function volley(g)
    local p = g.player
    fish(g, p.x + p.w / 2, p.y - 400)
    g.bullets = {}
    g.fireCooldown = 0
    g:update(DT, {})
    local out = {}
    for _, b in ipairs(g.bullets) do if b.owner == "player" then out[#out + 1] = b end end
    return out
end

return {
    ["the Maws count their cards, at least one"] = function(t)
        for n = 0, 4 do
            t.eq(Body.maws(maws(n)), math.max(1, n), n .. " Maw cards")
        end
    end,

    -- (The owner, 2026-12-05: "count it", as an Abyssal Fins card adds a dash.)
    ["an Abyssal Maw card counts like any other: a glob, a Jaw, a bite or the glow"] = function(t)
        local function abyssal(n, creature)
            local g = maws(n, creature)
            g.variants = g.variants or {}
            g.variants[MAW[n]] = "negative"
            Game.applyUpgrades(g)
            return g
        end
        t.eq(Body.maws(abyssal(1)), 1, "alone: the first")
        local g = abyssal(2)
        t.eq(#Body.occupants(g, "MAW"), 1, "it takes no place")
        t.eq(Body.maws(g), 2, "and counts")
        t.eq(#volley(g), 2, "two globs")
        -- Both places full, and an Abyssal one on top: three.
        g = maws(2)
        g.variants = { [MAW[3]] = "negative" }
        Pool.take(g, MAW[3])
        Game.applyUpgrades(g)
        t.eq(Body.maws(g), 3)
        t.eq(#volley(g), 3, "the 3-way fan")
        t.eq(abyssal(2, "moray").jawMaws, 2, "the Moray's Jaws")
        t.eq(abyssal(2, "harpoon_eel").snapMaws, 2, "the Tiger's bites a dash")
        t.near(Game.auraReach(abyssal(2, "anglerfish")), Game.auraReach(maws(2, "anglerfish")), 1e-6, "the glow")
    end,

    ["fusing two Maw cards takes no glob, Jaw, bite or glow away, an Abyssal card among them or not"] = function(t)
        local function fuse(g)
            for _, id in ipairs({ "venom_glands", "caustic_spit" }) do
                while Pool.tier(g, id) < 3 do Pool.upgrade(g, id) end
            end
            Game.applyUpgrades(g)
            t.ok(require("fuse").has(g, "caustic_rot"), "fused")
            return g
        end
        for n = 2, 4 do
            t.eq(Body.maws(fuse(maws(n))), n, n .. " Maw cards, two of them fused")
            t.eq(#volley(fuse(maws(n))), n, n .. " globs")
            t.eq(fuse(maws(n, "moray")).jawMaws, n, n .. " Jaws")
            t.eq(fuse(maws(n, "harpoon_eel")).snapMaws, n, n .. " bites a dash")
            local before = Game.auraReach(maws(n, "anglerfish"))
            t.near(Game.auraReach(fuse(maws(n, "anglerfish"))), before, 1e-6, n .. ": the glow")
        end
        -- The place the fusion frees takes a card that adds one more.
        local g = fuse(maws(2))
        Pool.take(g, "numbing_spit")
        Game.applyUpgrades(g)
        t.eq(Body.maws(g), 3, "and another")
        g = maws(2)
        g.variants = { caustic_spit = "negative" }
        t.eq(Body.maws(fuse(g)), 2, "an Abyssal half counts too")
    end,

    ["the Maw's rule line and the glow cap count a fused pair as two"] = function(t)
        local Inspect = require("inspect")
        local g = maws(2, "anglerfish")
        for _, id in ipairs({ "venom_glands", "caustic_spit" }) do
            while Pool.tier(g, id) < 3 do Pool.upgrade(g, id) end
        end
        Game.applyUpgrades(g)
        t.ok(require("fuse").has(g, "caustic_rot"), "fused")
        t.eq(select(2, Game.glowParts(g)), 1, "one Maw past the first")
        t.ok(Game.glowGrows(g, "numbing_spit"), "the freed place widens it")
        t.eq(Inspect.partRule(g, "MAW"), require("lang").t("inspect.maw_rule.counted",
            { more = require("lang").t("inspect.maw_more.glow") }))
    end,

    ["a glob a Maw: one, the double, the 3-way fan, the double and a pair"] = function(t)
        local shapes = { [1] = { 1, 0 }, [2] = { 2, 0 }, [3] = { 1, 2 }, [4] = { 2, 2 } }
        for n, s in pairs(shapes) do
            local w = maws(n).weapon
            t.eq(#w.barrels, s[1], n .. " Maws: side by side")
            t.eq(#w.fan, s[2], n .. " Maws: fanned")
        end
        local w = maws(2).weapon
        t.eq(w.barrels[1] + w.barrels[2], 0, "the two sit either side of the middle")
        w = maws(3).weapon
        t.eq(w.fan[1] + w.fan[2], 0, "the fan spreads evenly")
    end,

    ["each Maw's glob hits as hard as the one glob"] = function(t)
        local one = volley(maws(1))
        local two = volley(maws(2))
        local three = volley(maws(3))
        t.eq(#one, 1); t.eq(#two, 2); t.eq(#three, 3)
        for _, b in ipairs(two) do t.near(b.damage, one[1].damage, 1e-9, "the double: full damage each") end
        for _, b in ipairs(three) do t.near(b.damage, one[1].damage, 1e-9, "the fan: full damage each") end
    end,

    ["the Moray throws a Jaw a Maw for one charge, and throws again once every one is home"] = function(t)
        local g = maws(2, "moray")
        local x, y = g.player.x + g.player.w / 2, g.player.y
        fish(g, x, y - 300)
        g.bombCharges = 1
        g:update(DT, {})
        g:update(DT, { bomb = true })
        t.ok(g.jaw, "the first Jaw")
        t.eq(#(g.jawsExtra or {}), 1, "and the second Maw's")
        t.eq(g.bombCharges, 0, "for the one charge")
        t.ok(math.abs(g.jaw.dx - g.jawsExtra[1].dx) > 0.1, "fanned apart")
        local strikes = 0
        for _ = 1, 240 do
            g:update(DT, {})
            for _, e in ipairs(g.events or {}) do if e.kind == "jawbite" then strikes = strikes + 1 end end
            if not g.jaw and not g.jawsExtra then break end
        end
        t.eq(strikes, 2, "each struck")
        t.ok(not g.jaw and not g.jawsExtra, "both home")
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(g.jaw, "the next throw")
        g = maws(1, "moray")
        g.bombCharges = 1
        g:update(DT, {})
        g:update(DT, { bomb = true })
        t.ok(g.jaw and not g.jawsExtra, "one Maw: one Jaw")
    end,

    ["the Moray's kills regrow a charge no faster for its extra Jaws"] = function(t)
        -- (A kill's share: the charge after a tick with a kill, less a tick
        -- without; the charge also regrows with time.)
        local function share(n)
            local g = maws(n, "moray")
            g.bombCharges, g.bombCharge = 0, 0
            g:update(DT, {})
            local timed = g.bombCharge
            g.bombCharge = 0
            local a = fish(g, 300, 200)
            a.hp = 1
            H.shootDead(g, a)
            g:update(DT, {})
            return g.bombCharge - timed
        end
        local one, two = share(1), share(2)
        t.ok(one > 0, "a kill grows the charge")
        t.near(two, one / 2, 1e-9, "two Jaws: half as much a kill")
    end,

    ["the Anglerfish's glow grows 20% a Maw past the first"] = function(t)
        local r1 = Game.auraReach(maws(1, "anglerfish"))
        t.near(Game.auraReach(maws(2, "anglerfish")), r1 * 1.2, 1e-6, "two Maws")
        t.near(Game.auraReach(maws(3, "anglerfish")), r1 * 1.4, 1e-6, "three")
        t.eq(#maws(3, "anglerfish").weapon.barrels, 1, "its Maws are not globs")
    end,

    ["Spore Sacs: every 4th volley a sac (every 3rd at III) that bursts on its first hit"] = function(t)
        local g = maws(1)
        Pool.take(g, "spread")
        Game.applyUpgrades(g)
        local sacs = {}
        for v = 1, 8 do
            for _, b in ipairs(volley(g)) do if b.sporeSac then sacs[#sacs + 1] = v; t.eq(b.sporeSac, 4, "4 spores") end end
        end
        t.eq(table.concat(sacs, ","), "4,8", "the 4th and 8th volleys")
        Pool.upgrade(g, "spread"); Pool.upgrade(g, "spread")
        Game.applyUpgrades(g)
        g.sacCount = 0
        sacs = {}
        for v = 1, 6 do
            for _, b in ipairs(volley(g)) do if b.sporeSac then sacs[#sacs + 1] = v; t.eq(b.sporeSac, 6, "6 spores") end end
        end
        t.eq(table.concat(sacs, ","), "3,6", "III: every 3rd")
        -- Its first hit bursts it.
        local a = fish(g, 300, 200)
        local sac = { sporeSac = 6, damage = 1, owner = "player" }
        g.bullets = {}
        CardFx.onHit(g, a, 1, "attack", sac)
        t.eq(#g.bullets, 6, "6 spores")
        t.eq(sac.sporeSac, nil, "spent")
    end,
}
