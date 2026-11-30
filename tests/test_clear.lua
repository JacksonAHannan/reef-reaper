-- The meat collection after a clear ("waveclear"): the creature swims and
-- eats, and everything else that moves or counts down keeps going. A phase
-- that skips an update leaves that effect frozen on screen (the user's
-- playtest, 2026-11-29: "Orbitals stay as paused projectiles after stage
-- clear and during meat collection"; poison clouds froze the same way). A new
-- effect with its own update belongs in this test.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run of creature holding items, its wave just cleared.
local function cleared(creature, items, before)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "spitfin")
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    if before then before(g) end
    g.budgetLeft, g.aliens = 0, {}
    g:update(DT, {})                              -- the wave ends
    return g
end

return {
    ["the Anglerfish's aura keeps its pulse in the clear"] = function(t)
        local g = cleared("anglerfish")
        t.eq(g.mode, "waveclear")
        g.auraT = 0
        local pulses = g.auraPulse or 0
        H.run(g, Game.AURA.TICK * 2 + 0.05, {})
        t.eq(g.mode, "waveclear")
        t.ok((g.auraPulse or 0) >= pulses + 2, "it still pulses")
    end,

    ["lures keep circling in the clear"] = function(t)
        local g = cleared("spitfin")
        g.stats.lureCount = 2                          -- a Lantern Bulb ring
        g:update(H.DT, {})
        t.eq(g.mode, "waveclear")
        local L = g.lures[1]
        local x0, y0 = L.x, L.y
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.ok(math.abs(g.lures[1].x - x0) + math.abs(g.lures[1].y - y0) > 5, "they still circle")
    end,

    ["pools burn down in the clear"] = function(t)
        local g = cleared()
        g.trait.pools = { { x = 300, y = 300, t = 1, dps = 1, acid = true } }
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.near(g.trait.pools[1].t, 0.7, 0.03, "an acid pool counts down")
    end,

    ["a spent dash regrows in the clear"] = function(t)
        local g = cleared("spitfin", nil, function(s)
            s:update(DT, { moveX = 1, dash = true })
        end)
        local left = g.dashRegen[1]
        t.ok(left and left > 0, "a charge is regrowing")
        H.run(g, 0.2, {})
        t.ok(not g.dashRegen[1] or g.dashRegen[1] < left - 0.1, "and it keeps regrowing")
    end,

    ["orbiting familiars keep turning in the clear"] = function(t)
        local g = cleared("spitfin", { "bone_shards" })
        H.run(g, 0.05, {})
        local s0 = g.arsenal.spin
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.ok(g.arsenal.spin > s0, "Bone Shards still spin")
    end,
}
