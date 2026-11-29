-- The Workshop (workshop.lua): prices, buying, and what levels do in a run.
local Game = require("game")
local Workshop = require("workshop")
local Save = require("save")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function startedWith(levels, creature)
    local g = Game.new({ seed = 3, workshop = levels, creature = creature })
    g:keypressed("return")
    return g
end

return {
    ["every item is finite, with rising prices"] = function(t)
        for _, id in ipairs(Workshop.ORDER) do
            local d = Workshop.DEFS[id]
            t.ok(d and d.name and d.text, id .. " is described")
            t.ok(#d.costs >= 1, id .. " has a level")
            for i = 2, #d.costs do t.ok(d.costs[i] > d.costs[i - 1], id .. " costs rise") end
        end
        t.ok(Workshop.total() > 0)
    end,

    ["buying spends cores and raises the level, up to the max"] = function(t)
        local p = Save.defaults()
        p.cores = 100
        t.ok(Workshop.buy(p, "chitin"))
        t.eq(p.cores, 100 - Workshop.DEFS.chitin.costs[1]); t.eq(p.workshop.chitin, 1)
        local ok, why = Workshop.buy(p, "chitin")
        t.ok(not ok); t.eq(why, "cores", "the second level costs more than is left")
        t.eq(p.workshop.chitin, 1)
        p.cores = 1000
        t.ok(Workshop.buy(p, "chitin"))
        ok, why = Workshop.buy(p, "chitin")
        t.ok(not ok); t.eq(why, "maxed")
        t.eq(Workshop.nextCost(p.workshop, "chitin"), nil)
    end,

    ["levels outside the track are clamped, unknown items ignored"] = function(t)
        t.eq(Workshop.level({ teeth = 99 }, "teeth"), Workshop.max("teeth"))
        t.eq(Workshop.level({ teeth = -2 }, "teeth"), 0)
        t.eq(Workshop.level({ warp_core = 3 }, "warp_core"), 0)
        t.eq(#Workshop.mods({ warp_core = 3 }), 0)
    end,

    ["bought levels shape the run's stats"] = function(t)
        local levels = { chitin = 1, teeth = 2, glands = 1, fins = 1, gut = 3 }
        local g = startedWith(levels)
        local B = Stats.BASE
        t.eq(g.stats.shieldMax, B.shieldMax + 1)
        t.eq(g.shields, B.shieldMax + 1, "and the run starts with the extra layer filled")
        t.near(g.stats.damage, B.damage * 1.08 ^ 2, 1e-12)
        t.near(g.stats.fireCooldown, B.fireCooldown * 0.94, 1e-12)
        t.near(g.stats.moveSpeed, B.moveSpeed * 1.05, 1e-12)
        t.near(g.stats.dashCooldown, B.dashCooldown * 0.95, 1e-12)
        t.near(g.stats.meatMult, B.meatMult * 1.08 ^ 3, 1e-12)
        local plain = startedWith({})
        t.eq(plain.stats.shieldMax, B.shieldMax, "no Workshop, no change")
    end,

    ["Old Instinct adds rerolls to every run"] = function(t)
        t.eq(startedWith({ instinct = 2 }).rerolls, Game.REROLLS_PER_RUN + 2)
        t.eq(startedWith({}).rerolls, Game.REROLLS_PER_RUN)
    end,

    ["the Third Eye puts a fourth card in every pick"] = function(t)
        local g = startedWith({ eye = 1 })
        H.toDraft(g)
        t.eq(#g.draft.offers, 4)
        g:draftReroll()
        t.eq(#g.draft.offers, 4, "rerolls too")
        local plain = startedWith({})
        H.toDraft(plain)
        t.eq(#plain.draft.offers, 3, "three without it")
    end,

    ["Second Molt survives one killing blow a run"] = function(t)
        local g = startedWith({ molt = 1 })
        H.calm(g)
        g.aliens, g.bullets = {}, {}
        g.shields, g.bombCharges = 0, 0
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing", "the skin is shed, not the life")
        t.ok(H.hasEvent(g, "secondmolt"))
        t.ok(g.player.invulnerable > 1, "a moment untouchable")
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "gameover", "but only once")
    end,

    ["Second Molt also catches a missed rescue"] = function(t)
        local g = startedWith({ molt = 1 })
        H.calm(g)
        g.aliens, g.bullets = {}, {}
        g.shields, g.bombCharges = 0, 1
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        H.run(g, 1.0)
        t.eq(g.mode, "playing", "the window passed; the molt saved it")
    end,

    ["the Workshop is set from the title, not mid-run"] = function(t)
        local g = Game.new({ seed = 1 })
        t.ok(g:setWorkshop({ chitin = 1 }))
        g:keypressed("return")
        t.eq(g.stats.shieldMax, Stats.BASE.shieldMax + 1)
        t.ok(not g:setWorkshop({}), "refused during a run")
    end,

    ["a full Workshop resets for a prestige: permanently stronger"] = function(t)
        local p = Save.defaults()
        p.cores = Workshop.total()
        local ok, why = Workshop.prestige(p)
        t.ok(not ok); t.eq(why, "incomplete", "only a full Workshop")
        for _, id in ipairs(Workshop.ORDER) do
            while Workshop.nextCost(p.workshop, id) do t.ok(Workshop.buy(p, id)) end
        end
        t.eq(p.cores, 0, "everything costs exactly the total")
        t.ok(Workshop.complete(p.workshop))
        t.ok(Workshop.prestige(p))
        t.eq(p.prestige, 1)
        t.eq(next(p.workshop), nil, "the Workshop starts over")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.prestige, 1, "and the prestige is saved")

        local g = Game.new({ seed = 3 })
        g:setWorkshop(q.workshop, q.prestige)
        g:keypressed("return")
        local B = Stats.BASE
        t.near(g.stats.damage, B.damage * 1.1, 1e-12, "+10% damage")
        t.near(g.stats.meatMult, B.meatMult * 1.1, 1e-12, "+10% meat")
        t.near(g.stats.lureDamage, B.lureDamage * 1.1, 1e-12, "the lure too")
        local g2 = Game.new({ seed = 3 })
        g2:setWorkshop({}, 3)
        g2:keypressed("return")
        t.near(g2.stats.damage, B.damage * 1.1 ^ 3, 1e-12, "stacking")
    end,

    ["Workshop levels survive a save"] = function(t)
        local p = Save.defaults()
        p.cores = 500
        Workshop.buy(p, "teeth"); Workshop.buy(p, "teeth"); Workshop.buy(p, "molt")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.workshop.teeth, 2); t.eq(q.workshop.molt, 1)
        t.eq(q.cores, p.cores)
    end,
}
