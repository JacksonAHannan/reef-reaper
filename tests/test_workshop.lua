-- The Workshop (workshop.lua): prices, buying, and what levels do in a run.
local Game = require("game")
local Workshop = require("workshop")
local Save = require("save")
local Stats = require("stats")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function startedWith(levels, creature)
    local g = Game.new({ seed = 3, workshop = levels, creature = creature })
    g:keypressed("return")
    return g
end

return {
    -- The owner (2026-12-06): a run that dies in wave 2 (5-8 Pearls at one a
    -- 45 fish) can still buy something: the cheapest items' first level is 8.
    ["the cheapest items' first level costs 8 Pearls, in reach of a wave-2 death"] = function(t)
        for _, id in ipairs({ "teeth", "glands", "fins", "gut" }) do
            t.eq(Workshop.DEFS[id].costs[1], 8, id)
        end
    end,

    ["every item is finite, with rising prices"] = function(t)
        for _, id in ipairs(Workshop.ORDER) do
            local d = Workshop.DEFS[id]
            t.ok(d and require("lang").has("workshop." .. id .. ".name") and require("lang").has("workshop." .. id .. ".text"), id .. " is described")
            t.ok(#d.costs >= 1, id .. " has a level")
            for i = 2, #d.costs do t.ok(d.costs[i] > d.costs[i - 1], id .. " costs rise") end
        end
        t.ok(Workshop.total() > 0)
    end,

    -- Each creature has its own tree (the user's playtest notes, 2026-11-29),
    -- on one currency.
    ["buying spends Pearls and raises a creature's level, up to the max"] = function(t)
        local p = Save.defaults()
        p.cores = 100
        t.ok(Workshop.buy(p, "spitfin", "chitin"))
        t.eq(p.cores, 100 - Workshop.DEFS.chitin.costs[1]); t.eq(p.tree.spitfin.chitin, 1)
        t.eq(Workshop.level(Workshop.levels(p, "moray"), "chitin"), 0, "the Moray's tree is its own")
        local ok, why = Workshop.buy(p, "spitfin", "chitin")
        t.ok(not ok); t.eq(why, "cores", "the second level costs more than is left")
        t.eq(p.tree.spitfin.chitin, 1)
        p.cores = 1000
        t.ok(Workshop.buy(p, "spitfin", "chitin"))
        ok, why = Workshop.buy(p, "spitfin", "chitin")
        t.ok(not ok); t.eq(why, "maxed")
        t.eq(Workshop.nextCost(p.tree.spitfin, "chitin"), nil)
        ok, why = Workshop.buy(p, "spitfin", "moray_marrow")
        t.ok(not ok); t.eq(why, "other", "another creature's signature item")
    end,

    ["every creature's tree leads with its own signature items"] = function(t)
        for c, ids in pairs(Workshop.SIGNATURE) do
            t.ok(#ids >= 2, c .. " has signature items")
            local order = Workshop.orderFor(c)
            for i, id in ipairs(ids) do
                t.eq(order[i], id, c .. " leads with " .. id)
                local d = Workshop.DEFS[id]
                t.ok(require("lang").has("workshop." .. id .. ".name") and require("lang").has("workshop." .. id .. ".text") and #d.costs >= 1, id .. " is described")
                t.eq(d.creature, c)
            end
            t.eq(#order, #ids + #Workshop.ORDER, "then the shared eight")
        end
    end,

    ["the signature items do what they say"] = function(t)
        local B = Stats.BASE
        local function run(creature, levels)
            local g = Game.new({ seed = 3, creature = creature })
            g:setTrees({ [creature] = levels })
            g:keypressed("return")
            return g
        end
        -- The Moray: fully bought, 3 charges, 15 kills, and a charge every 1.25 s (its
        -- own every 2 s since the owner's call, 2026-12-01; was 4 s, and Regrowth
        -- 60/45/30 s before that).
        local plain = run("moray", {})
        t.eq(plain.bombCharges, 1)
        local m = run("moray", { moray_marrow = 2, moray_regrowth = 3, moray_hunger = 3 })
        t.eq(m.bombCharges, 3, "Deep Marrow: three charges to start")
        t.near(m.stats.jawRegen, 1.25 / Creatures.FIRE_RATE, 1e-9, "Regrowth: every 1.25 s (1.14 s at the base +10% rate)")
        t.near(m.stats.bombKills, B.bombKills * 2 / 3 * 0.75, 1e-9, "Hungry Jaw: 15 kills")
        t.near(run("moray", { moray_regrowth = 1 }).stats.jawRegen, 1.75 / Creatures.FIRE_RATE, 1e-9, "every 1.75 s at I (1.59 s at the base +10% rate)")
        t.near(plain.stats.jawRegen, 2 / Creatures.FIRE_RATE, 1e-9, "every 2 s without it (1.82 s at the base +10% rate)")
        -- The others' signature stats.
        local e = run("harpoon_eel", { eel_barb = 1, eel_line = 2, eel_eye = 1 })   -- (its snap's, 2026-12-04)
        local e0 = run("harpoon_eel", {})
        t.near(e.stats.snapDamage, 1.2, 1e-9); t.near(e.stats.burstRadius / e0.stats.burstRadius, 1.15 ^ 2, 1e-9)
        t.near(e.stats.snapWidth, 1.2, 1e-9)
        local a = run("anglerfish", { angler_lure = 1, angler_bait = 2, angler_ring = 1 })
        local a0 = run("anglerfish", {})
        t.near(a.stats.lureSpin, a0.stats.lureSpin * 1.15, 1e-9, "Second Esca: the aura pulses faster")
        t.near(a.stats.lureDamage, a0.stats.lureDamage * 1.21, 1e-9)
        t.near(a.stats.lureOrbit, a0.stats.lureOrbit * 1.1, 1e-9)
        local g = run("glass_medusa", { medusa_venom = 1, medusa_linger = 2, medusa_numb = 1 })
        local g0 = run("glass_medusa", {})
        t.near(g.stats.venomMul, g0.stats.venomMul * 1.25, 1e-9); t.eq(g.stats.venomTime, 2); t.near(g.stats.stingPara, 0.05, 1e-9)
        local s = run("spitfin", { spitfin_acid = 1, spitfin_throat = 1, spitfin_needle = 1 })
        t.near(s.stats.spitDamage, 1.08, 1e-9); t.near(s.stats.bulletSpeed, B.bulletSpeed * 1.15, 1e-9)
        t.eq(s.stats.globPierce, 1)
        local d = run("deepshell", { deepshell_store = 2, deepshell_shell = 1 })
        t.eq(d.stats.shellMax, B.shellMax + 2); t.near(d.stats.shellDamage, 1.2, 1e-9)
        -- A tree only reaches its own creature's run.
        local other = Game.new({ seed = 3, creature = "spitfin" })
        other:setTrees({ moray = { chitin = 2 } })
        other:keypressed("return")
        t.eq(other.stats.shieldMax, B.shieldMax, "the Moray's chitin is not the Spitfin's")
    end,

    ["the old shared Workshop carries over to every creature once"] = function(t)
        local p = Save.defaults()
        p.workshop = { chitin = 2, teeth = 3 }
        p.prestige = 1
        t.ok(Workshop.migrate(p, { "spitfin", "moray" }))
        t.eq(p.tree.spitfin.chitin, 2); t.eq(p.tree.moray.teeth, 3)
        t.eq(Workshop.prestigeOf(p, "spitfin"), 1); t.eq(Workshop.prestigeOf(p, "moray"), 1)
        t.eq(next(p.workshop), nil, "the shared levels are gone")
        t.eq(p.prestige, 0)
        t.ok(not Workshop.migrate(p, { "spitfin", "moray" }), "once")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.tree.moray.teeth, 3, "trees are saved")
        t.eq(q.creature.spitfin.prestige, 1, "and each creature's prestige")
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
        t.near(g.stats.fireCooldown, B.fireCooldown / Creatures.FIRE_RATE * 0.94, 1e-12)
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

    ["a full tree resets for a prestige: that creature permanently stronger"] = function(t)
        local p = Save.defaults()
        p.cores = Workshop.total("spitfin")
        local ok, why = Workshop.prestige(p, "spitfin")
        t.ok(not ok); t.eq(why, "incomplete", "only a full tree")
        for _, id in ipairs(Workshop.orderFor("spitfin")) do
            while Workshop.nextCost(Workshop.levels(p, "spitfin"), id) do t.ok(Workshop.buy(p, "spitfin", id)) end
        end
        t.eq(p.cores, 0, "everything costs exactly the total")
        t.ok(Workshop.complete(p.tree.spitfin, "spitfin"))
        t.ok(Workshop.prestige(p, "spitfin"))
        t.eq(Workshop.prestigeOf(p, "spitfin"), 1)
        t.eq(Workshop.prestigeOf(p, "moray"), 0, "the Moray's is its own")
        t.eq(next(p.tree.spitfin), nil, "the tree starts over")
        local q = Save.parse(Save.serialize(p))
        t.eq(Workshop.prestigeOf(q, "spitfin"), 1, "and the prestige is saved")

        local g = Game.new({ seed = 3 })
        g:setTrees(q.tree, Workshop.prestiges(q))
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
        Workshop.buy(p, "moray", "teeth"); Workshop.buy(p, "moray", "teeth"); Workshop.buy(p, "moray", "molt")
        Workshop.buy(p, "moray", "moray_marrow")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.tree.moray.teeth, 2); t.eq(q.tree.moray.molt, 1); t.eq(q.tree.moray.moray_marrow, 1)
        t.eq(q.cores, p.cores)
    end,
}
