-- Phase 6: the three evolutions left from the design, on partners that
-- exist now. Each is a mutation plus its partner item.
local Game = require("game")
local Upgrades = require("upgrades")
local Arsenal = require("arsenal")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local PAIRS = {
    { "razor_fins", "serrated_tooth", "razor_wake" },
    { "rupture_cysts", "puffer_gland", "cascade_burst" },
    { "plated_hide", "spined_hide", "nacre_bulwark" },
}

local function run(ids, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(ids) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(DT, {})
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fish(g, x, y, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["each new evolution needs both halves"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        for _, p in ipairs(PAIRS) do
            local mut, item, evo = p[1], p[2], p[3]
            t.eq(Upgrades.DEFS[mut].evolution.id, evo)
            t.eq(Upgrades.DEFS[mut].evolution.item, item)
            t.ok(not Upgrades.evolved(run({ mut }).upgrades, run({ mut }).items, mut), mut .. " alone")
            local g = run({ mut, item })
            t.ok(Upgrades.evolved(g.upgrades, g.items, mut), evo .. " from " .. mut .. " + " .. item)
        end
        end)
    end,

    ["Razor Wake: a dash leaves a wake that cuts fish crossing it"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "razor_fins", "serrated_tooth" })
        local x0, y0 = center(g)
        g:update(DT, { moveX = -1, dash = true })
        for _ = 1, math.ceil((Game.DASH_TIME + 0.05) / DT) do g:update(DT, {}) end
        local x1 = center(g)
        local onPath = fish(g, (x0 + x1) / 2, y0, 50)
        local away = fish(g, (x0 + x1) / 2, y0 - 200, 50)
        H.run(g, 0.5)
        t.ok(onPath.hp < 50 - Arsenal.WAKE.dps * 0.4, "the fish on the path was cut")
        t.eq(away.hp, 50, "one off the path was not")
        H.run(g, Arsenal.WAKE.life)
        t.eq(#g.arsenal.wakes, 0, "the wake fades")
        end)
    end,

    ["Cascade Burst: a rupture throws a ring of globs"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "rupture_cysts", "puffer_gland" })
        local x, y = center(g)
        g.trait.ruptures = { { x = x, y = y - 200 } }
        g:update(DT, {})
        local globs = 0
        for _, b in ipairs(g.bullets) do if b.owner == "player" then globs = globs + 1 end end
        t.eq(globs, Traits.CASCADE_GLOBS, "a ring of 6")
        local g2 = run({ "rupture_cysts" })
        g2.trait.ruptures = { { x = x, y = y - 200 } }
        g2:update(DT, {})
        t.eq(#g2.bullets, 0, "without Puffer Gland, no ring")
        end)
    end,

    ["Nacre Bulwark: a cracked layer regrows, and the spines fly again"] = function(t)
        local g = run({ "plated_hide", "spined_hide", "hull_plating" })
        g.shields = g.stats.shieldMax
        local full = g.shields
        g.player.invulnerable, g.player.dashSafe = 0, 0
        local p = g.player
        g.bullets = { { x = p.x + p.w / 2 - 4, y = p.y + p.h / 2 - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 } }
        g:update(DT, {})
        t.eq(g.shields, full - 1, "a layer cracked")
        g.player.invulnerable = 99
        g.bullets = {}
        H.run(g, Traits.NACRE_REGROW - 0.5)
        t.eq(g.shields, full - 1, "not yet")
        local spines = 0
        for _ = 1, math.ceil(1 / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "shieldup") then
                g:update(DT, {})                            -- the spine ring fires the next tick
                for _, b in ipairs(g.bullets) do if b.owner == "player" then spines = spines + 1 end end
                break
            end
        end
        t.eq(g.shields, full, "it regrew after 12 s")
        t.ok(spines >= 8, "and the spines flew again (" .. spines .. ")")
    end,
}
