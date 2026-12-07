-- The Workshop (workshop.lua): the endless tree, its prices, buying, what
-- levels do in a run, and the old finite tree's profiles carried over.
local Game = require("game")
local Workshop = require("workshop")
local Save = require("save")
local Stats = require("stats")
local Lang = require("lang")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function startedWith(levels, creature)
    local g = Game.new({ seed = 3, workshop = levels, creature = creature })
    g:keypressed("return")
    return g
end

local function run(creature, levels)
    local g = Game.new({ seed = 3, creature = creature })
    g:setTrees({ [creature] = levels })
    g:keypressed("return")
    return g
end

-- ---- The old finite tree (workshop.lua before 2026-12-06), written out
-- again here as an oracle: what each item's n levels did to a run.
local function pw(stat, k) return function(n) return { { stat = stat, mul = k ^ n } } end end
local function plus(stat, k) return function(n) return { { stat = stat, add = k * n } } end end
local OLD = {
    chitin = { max = 2, stats = plus("shieldMax", 1) },
    teeth = { max = 5, stats = function(n) return { { stat = "damage", mul = 1.08 ^ n }, { stat = "lureDamage", mul = 1.08 ^ n } } end },
    glands = { max = 5, stats = function(n) return { { stat = "fireCooldown", mul = 0.94 ^ n }, { stat = "lureSpin", mul = 1.06 ^ n } } end },
    fins = { max = 4, stats = function(n) return { { stat = "moveSpeed", mul = 1.05 ^ n }, { stat = "dashCooldown", mul = 0.95 ^ n } } end },
    gut = { max = 5, stats = pw("meatMult", 1.08) },
    instinct = { max = 3 }, eye = { max = 1 }, molt = { max = 1 },
    spitfin_acid = { max = 3, stats = pw("spitDamage", 1.08) },
    spitfin_throat = { max = 2, stats = pw("bulletSpeed", 1.15) },
    spitfin_needle = { max = 1, stats = plus("globPierce", 1) },
    eel_barb = { max = 3, stats = pw("snapDamage", 1.2) },
    eel_line = { max = 2, stats = pw("burstRadius", 1.15) },
    eel_eye = { max = 2, stats = pw("snapWidth", 1.2) },
    moray_marrow = { max = 2 },
    moray_regrowth = { max = 3, stats = function(n) return { { stat = "jawRegen", mul = ({ 0.875, 0.75, 0.625 })[n] } } end },
    moray_hunger = { max = 3, stats = function(n) return { { stat = "bombKills", mul = ({ 0.9, 0.8, 0.75 })[n] } } end },
    medusa_venom = { max = 3, stats = pw("venomMul", 1.25) },
    medusa_linger = { max = 2, stats = plus("venomTime", 1) },
    medusa_numb = { max = 2, stats = plus("stingPara", 0.05) },
    deepshell_store = { max = 2, stats = plus("shellMax", 1) },
    deepshell_shell = { max = 3, stats = pw("shellDamage", 1.2) },
    angler_lure = { max = 2, stats = pw("lureSpin", 1.15) },
    angler_bait = { max = 3, stats = pw("lureDamage", 1.1) },
    angler_ring = { max = 2, stats = pw("lureOrbit", 1.1) },
}
local SHARED_OLD = { "chitin", "teeth", "glands", "fins", "gut", "instinct", "eye", "molt" }

local function oldStats(creature, levels, prestige)
    local mods = {}
    for _, m in ipairs(Creatures.get(creature).mods) do mods[#mods + 1] = m end
    for _, m in ipairs(Workshop.prestigeMods(prestige)) do mods[#mods + 1] = m end
    for id, n in pairs(levels) do
        local o = OLD[id]
        if o and o.stats and n > 0 then for _, m in ipairs(o.stats(n)) do mods[#mods + 1] = m end end
    end
    return Stats.derive(Stats.BASE, mods)
end
local function newStats(creature, levels, prestige)
    local mods = {}
    for _, m in ipairs(Creatures.get(creature).mods) do mods[#mods + 1] = m end
    for _, m in ipairs(Workshop.mods(levels, prestige)) do mods[#mods + 1] = m end
    return Stats.derive(Stats.BASE, mods)
end
-- The stats where less is more; every other stat must not fall. (The lure's
-- turn matters only to the Anglerfish, the one creature with a lure: Spit
-- Glands turns it 3% a level now, not 6%.)
local LOWER = { fireCooldown = true, dashCooldown = true, jawRegen = true, bombKills = true }

-- No stat of the creature's run is worse after the upgrade than before it.
local function keepsPower(t, creature, before, after, prestige, label)
    local o, n = oldStats(creature, before, prestige), newStats(creature, after, prestige)
    for stat, v in pairs(o) do
        local w = n[stat]
        if stat == "lureSpin" and creature ~= "anglerfish" then
            -- (no lure)
        elseif LOWER[stat] then
            t.ok(w <= v + 1e-9, label .. " " .. creature .. " " .. stat .. ": " .. w .. " <= " .. v)
        else
            t.ok(w >= v - 1e-9, label .. " " .. creature .. " " .. stat .. ": " .. w .. " >= " .. v)
        end
    end
    for _, id in ipairs({ "instinct", "eye", "molt", "moray_marrow" }) do
        t.ok(Workshop.level(after, id) >= (before[id] or 0), label .. " " .. creature .. " " .. id)
    end
end

-- An old profile as the game wrote it (save version 6).
local function oldText(p)
    local text = Save.serialize(p)
    local v6, n = text:gsub("version = %d+", "version = 6", 1)
    assert(n == 1)
    return v6
end
local function oldProfile(fill)
    local p = Save.defaults()
    p.runs = 9
    fill(p)
    return p
end
local function copy(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end
local function oldPaid(id, n)
    local sum = 0
    for k = 1, n do sum = sum + Workshop.OLD[id].costs[k] end
    return sum
end
local function fullOld(creature)
    local levels = {}
    for _, id in ipairs(SHARED_OLD) do levels[id] = OLD[id].max end
    for _, id in ipairs(Workshop.SIGNATURE[creature]) do levels[id] = OLD[id].max end
    return levels
end

return {
    ["every node is described, priced, and its prices rise"] = function(t)
        for _, id in ipairs(Workshop.ALL) do
            local d = Workshop.DEFS[id]
            t.ok(Lang.has("workshop." .. id .. ".name") and Lang.has("workshop." .. id .. ".text")
                and Lang.has("workshop." .. id .. ".at"), id .. " is described")
            local top = Workshop.max(id) or 60
            t.ok(top >= 1, id .. " has a level")
            t.ok(Workshop.cost(id, 1) >= 1, id .. " level 1 has a price")
            for n = 2, top do
                t.ok(Workshop.cost(id, n) > Workshop.cost(id, n - 1), id .. " level " .. n .. " costs more")
            end
            t.eq(Workshop.cost(id, 0), nil)
            t.eq(Workshop.cost(id, (Workshop.max(id) or Workshop.MAX_LEVEL) + 1), nil, id .. ": nothing past the last")
            t.ok(type(Workshop.at(id, 1)) == "string" and Workshop.at(id, 1) ~= "", id .. " says what a level gives")
        end
    end,

    -- The owner (2026-12-06): "one pearl unlocks something and it scales from
    -- there"; level n of a node costs base x growth^(n-1), no more than x1.3
    -- a level on the stat lines.
    -- (Prices x0.9, Workshop.PRICE: the owner, 2026-12-06, after W45.)
    ["the roots cost one Pearl, the rest scale by their growth"] = function(t)
        t.eq(Workshop.cost("teeth", 1), 1); t.eq(Workshop.cost("chitin", 1), 1)
        t.eq(Workshop.cost("teeth", 2), 81); t.eq(Workshop.cost("teeth", 3), 105)
        t.eq(Workshop.cost("chitin", 2), 540); t.eq(Workshop.cost("chitin", 3), 4050)
        t.eq(Workshop.cost("glands", 1), 54); t.eq(Workshop.cost("glands", 20), 3747, "the doc's last Glands level, x0.9")
        t.eq(Workshop.cost("gut", 1), 41)
        t.eq(Workshop.cost("aspect", 1), 4500, "the aspect: 5,000 Pearls x0.9")
        t.eq(Workshop.max("teeth"), nil, "Teeth level without end")
        t.ok(Workshop.cost("teeth", Workshop.MAX_LEVEL), "to the level no node passes")
        for _, id in ipairs(Workshop.ALL) do
            local d = Workshop.DEFS[id]
            if d.growth then t.ok(d.growth >= 1.15 and d.growth <= 1.40, id .. " grows within the owner's steps") end
        end
        for _, c in ipairs(Workshop.CREATURES) do
            local roots = {}
            for _, n in ipairs(Workshop.layout(c)) do
                if not n.parent then roots[#roots + 1] = n.id end
            end
            table.sort(roots)
            t.eq(table.concat(roots, " "), "chitin teeth", c .. ": the two 1-Pearl roots")
        end
    end,

    ["every creature's tree fits the 5 x 4 grid, its own signature in it"] = function(t)
        for _, c in ipairs(Workshop.CREATURES) do
            local seen, cells = {}, {}
            local layout = Workshop.layout(c)
            for _, n in ipairs(layout) do
                t.ok(n.col >= 1 and n.col <= 5 and n.row >= 1 and n.row <= 4, c .. " " .. n.id .. " on the grid")
                local cell = n.col .. "," .. n.row
                t.ok(not cells[cell], c .. ": one node a cell (" .. cell .. ")")
                cells[cell] = true
                t.ok(not seen[n.id], c .. ": " .. n.id .. " once")
                seen[n.id] = true
                if n.parent then t.ok(layout.by[n.parent], c .. " " .. n.id .. "'s parent is in the tree") end
                local d = Workshop.DEFS[n.id]
                t.ok(d, n.id .. " is a node")
                t.ok(not d.creature or d.creature == c, c .. " has only its own signature")
            end
            for _, id in ipairs(Workshop.ORDER) do t.ok(seen[id], c .. " has " .. id) end
            for _, id in ipairs(Workshop.SIGNATURE[c]) do t.ok(seen[id], c .. " has " .. id) end
            t.eq(#Workshop.orderFor(c), #Workshop.ORDER + #Workshop.SIGNATURE[c])
        end
        t.eq(#Workshop.SIGNATURE.deepshell, 2, "the Deepshell has no third")
    end,

    ["a node shows once its parent has a level, the next step out as a ?"] = function(t)
        local levels = {}
        local function st(id) return Workshop.state(levels, "spitfin", id) end
        t.eq(st("teeth"), "open"); t.eq(st("chitin"), "open")
        t.eq(st("glands"), "unknown"); t.eq(st("spitfin_acid"), "unknown")
        t.eq(st("fins"), "unknown"); t.eq(st("gut"), "unknown")
        t.eq(st("spitfin_throat"), nil, "two steps out: not drawn")
        t.eq(st("aspect"), nil)
        t.eq(st("moray_marrow"), nil, "another creature's")
        levels.teeth = 1
        t.eq(st("glands"), "open"); t.eq(st("spitfin_acid"), "open")
        t.eq(st("spitfin_throat"), "unknown")
        t.eq(Workshop.state({ molt = 1 }, "spitfin", "molt"), "open", "a level of its own shows it (a migrated tree)")
    end,

    -- Each creature has its own tree (the user's playtest notes, 2026-11-29),
    -- on one currency.
    ["buying spends Pearls and raises a creature's level, with its reasons"] = function(t)
        local p = Save.defaults()
        p.cores = 2
        t.ok(Workshop.buy(p, "spitfin", "chitin")); t.ok(Workshop.buy(p, "spitfin", "teeth"))
        t.eq(p.cores, 0, "a first short run's Pearls buy both roots")
        t.eq(p.tree.spitfin.chitin, 1); t.eq(p.tree.spitfin.teeth, 1)
        t.eq(Workshop.level(Workshop.levels(p, "moray"), "chitin"), 0, "the Moray's tree is its own")
        local ok, why = Workshop.buy(p, "spitfin", "teeth")
        t.ok(not ok); t.eq(why, "cores"); t.eq(p.tree.spitfin.teeth, 1)
        ok, why = Workshop.buy(p, "spitfin", "spitfin_throat")
        t.ok(not ok); t.eq(why, "hidden", "its parent has no level yet")
        ok, why = Workshop.buy(p, "spitfin", "moray_marrow")
        t.ok(not ok); t.eq(why, "other", "another creature's signature item")
        p.cores = 100000
        while Workshop.nextCost(p.tree.spitfin, "chitin") do t.ok(Workshop.buy(p, "spitfin", "chitin")) end
        ok, why = Workshop.buy(p, "spitfin", "chitin")
        t.ok(not ok); t.eq(why, "maxed"); t.eq(p.tree.spitfin.chitin, 3)
        t.eq(p.cores, 100000 - 540 - 4050)
    end,

    ["the capped nodes stop at their last level; levels are clamped"] = function(t)
        local p = Save.defaults()
        p.cores = 10 ^ 7
        p.tree.spitfin = { teeth = 1 }
        local n = 0
        while Workshop.buy(p, "spitfin", "glands") do n = n + 1 end
        t.eq(n, 20, "Spit Glands: +100% spit rate at most")
        t.eq(select(2, Workshop.buy(p, "spitfin", "glands")), "maxed")
        t.eq(Workshop.level({ glands = 99 }, "glands"), 20)
        t.eq(Workshop.level({ teeth = 1e9 }, "teeth"), Workshop.MAX_LEVEL, "a damaged save makes no god")
        t.eq(Workshop.level({ teeth = -2 }, "teeth"), 0)
        t.eq(Workshop.level({ warp_core = 3 }, "warp_core"), 0)
        t.eq(#Workshop.mods({ warp_core = 3 }), 0, "unknown items ignored")
        t.eq(Workshop.max("fins"), 10); t.eq(Workshop.max("gut"), 10); t.eq(Workshop.max("instinct"), 5)
        t.eq(Workshop.max("molt"), 2); t.eq(Workshop.max("eye"), 1)
    end,

    ["bought levels shape the run's stats, in even steps"] = function(t)
        local g = startedWith({ chitin = 2, teeth = 3, glands = 4, fins = 5, gut = 10 })
        local B = Stats.BASE
        t.eq(g.stats.shieldMax, B.shieldMax + 2)
        t.eq(g.shields, B.shieldMax + 2, "and the run starts with the extra layers filled")
        t.near(g.stats.damage, B.damage * 1.3, 1e-12, "+10% a level")
        t.near(g.stats.fireCooldown, B.fireCooldown / 1.2, 1e-12, "+5% spit rate a level")
        t.near(g.stats.moveSpeed, B.moveSpeed * 1.15, 1e-12)
        t.near(g.stats.dashCooldown, B.dashCooldown / 1.15, 1e-12)
        t.near(g.stats.meatMult, B.meatMult * 2, 1e-12, "Gut's last level: double meat")
        local plain = startedWith({})
        t.eq(plain.stats.shieldMax, B.shieldMax, "no Workshop, no change")
        t.near(startedWith({ teeth = 50 }).stats.damage, B.damage * 6, 1e-9, "Teeth go on: x6 at 50")
    end,

    ["Old Instinct adds rerolls to every run"] = function(t)
        t.eq(startedWith({ instinct = 2 }).rerolls, Game.REROLLS_PER_RUN + 2)
        t.eq(startedWith({ instinct = 9 }).rerolls, Game.REROLLS_PER_RUN + 5, "five at most")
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
        t.eq(startedWith({ molt = 2 }).molts, 2, "the second level: twice")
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

    ["the signature items do what they say"] = function(t)
        local B = Stats.BASE
        -- The Moray: 3 charges to start; regrowth at most twice as fast (its
        -- own every 2 s since the owner's call, 2026-12-01); a charge from at
        -- most a third fewer kills.
        local plain = run("moray", {})
        t.eq(plain.bombCharges, 1)
        t.near(plain.stats.jawRegen, 2, 1e-9, "every 2 s without it")
        local m = run("moray", { moray_marrow = 2, moray_regrowth = 10, moray_hunger = 10 })
        t.eq(m.bombCharges, 3, "Deep Marrow: three charges to start")
        t.near(m.stats.jawRegen, 1, 1e-9, "Regrowth's last: every second")
        t.near(m.stats.bombKills, plain.stats.bombKills / 1.5, 1e-9, "Hungry Jaw's last: a third fewer kills")
        t.near(run("moray", { moray_regrowth = 1 }).stats.jawRegen, 2 / 1.1, 1e-9, "every 1.82 s at 1")
        -- The others.
        local e = run("harpoon_eel", { eel_barb = 2, eel_line = 4, eel_eye = 3 })   -- (its snap's, 2026-12-04)
        local e0 = run("harpoon_eel", {})
        t.near(e.stats.snapDamage, 1.2, 1e-9); t.near(e.stats.burstRadius / e0.stats.burstRadius, 1.2, 1e-9)
        t.near(e.stats.snapWidth, 1.3, 1e-9)
        local a = run("anglerfish", { angler_lure = 2, angler_bait = 3, angler_ring = 2 })
        local a0 = run("anglerfish", {})
        t.near(a.stats.lureSpin, a0.stats.lureSpin * 1.10, 1e-9, "Second Esca: the aura pulses faster")
        t.near(a.stats.lureDamage, a0.stats.lureDamage * 1.3, 1e-9)
        t.near(a.stats.lureOrbit, a0.stats.lureOrbit * 1.1, 1e-9)
        local g = run("glass_medusa", { medusa_venom = 2, medusa_linger = 4, medusa_numb = 1 })
        local g0 = run("glass_medusa", {})
        t.near(g.stats.venomMul, g0.stats.venomMul * 1.2, 1e-9); t.near(g.stats.venomTime, g0.stats.venomTime + 2, 1e-9)
        t.near(g.stats.stingPara, 0.02, 1e-9)
        local s = run("spitfin", { spitfin_acid = 1, spitfin_throat = 3, spitfin_needle = 1 })
        t.near(s.stats.spitDamage, 1.1, 1e-9); t.near(s.stats.bulletSpeed, B.bulletSpeed * 1.15, 1e-9)
        t.eq(s.stats.globPierce, 1)
        local d = run("deepshell", { deepshell_store = 2, deepshell_shell = 2 })
        t.eq(d.stats.shellMax, B.shellMax + 2); t.near(d.stats.shellDamage, 1.2, 1e-9)
        -- A tree only reaches its own creature's run.
        local other = Game.new({ seed = 3, creature = "spitfin" })
        other:setTrees({ moray = { chitin = 2 } })
        other:keypressed("return")
        t.eq(other.stats.shieldMax, B.shieldMax, "the Moray's chitin is not the Spitfin's")
    end,

    -- Nacre Sac: Pearls that make Pearls, +5% of a run's a level.
    ["Nacre Sac puts more Pearls in every run's payout"] = function(t)
        t.eq(Workshop.pearlMul({}), 1)
        t.near(Workshop.pearlMul({ nacre = 4 }), 1.2, 1e-12)
        local g = run("spitfin", { nacre = 4 })
        t.near(g.run.pearlMul, 1.2, 1e-12, "the run carries it to the payout")
        t.eq(run("spitfin", {}).run.pearlMul, 1)
        local r = { wavesCleared = 3, bosses = 0, kills = 0, result = "dead", threat = 0 }
        local plainPay = Save.payout(r)
        r.pearlMul = 1.2
        t.eq(Save.payout(r), math.floor(plainPay * 1.2 + 0.5))
    end,

    -- The owner (2026-12-06): no prestige; a 5,000-Pearl node opens the aspect,
    -- and a prestige from before keeps its bonus and the aspect.
    ["no prestige: the aspect has its node, old prestiges keep their bonus"] = function(t)
        t.eq(Workshop.prestige, nil, "the tree never resets")
        local p = Save.defaults()
        t.ok(not Workshop.aspectOpen(p, "spitfin"))
        p.cores = 6000
        p.tree.spitfin = { teeth = 1, glands = 1, spitfin_throat = 1, spitfin_needle = 1 }
        t.eq(Workshop.state(p.tree.spitfin, "spitfin", "aspect"), "open", "at the end of the top row")
        t.ok(Workshop.buy(p, "spitfin", "aspect"))
        t.eq(p.cores, 1500)
        t.ok(Workshop.aspectOpen(p, "spitfin")); t.ok(not Workshop.aspectOpen(p, "moray"), "its own")
        t.eq(Workshop.layout("deepshell").by.aspect.parent, "deepshell_store", "the Deepshell's after its B")

        local q = Save.defaults()
        q.creature.moray = { runs = 3, wins = 1, bestWave = 12, threat = 1, prestige = 2 }
        t.ok(Workshop.aspectOpen(q, "moray"), "a prestige from before opens it")
        local r = Save.parse(Save.serialize(q))
        t.eq(Workshop.prestigeOf(r, "moray"), 2, "and is saved")
        local g = Game.new({ seed = 3, creature = "moray" })
        g:setTrees(r.tree, Workshop.prestiges(r))
        g:keypressed("return")
        local plain = run("moray", {})
        t.near(g.stats.damage, plain.stats.damage * 1.1 ^ 2, 1e-12, "+10% damage a prestige, as before")
        t.near(g.stats.meatMult, plain.stats.meatMult * 1.1 ^ 2, 1e-12, "and meat")
        t.near(g.stats.lureDamage, plain.stats.lureDamage * 1.1 ^ 2, 1e-12, "and the lure")
    end,

    ["the Workshop is set from the title, not mid-run"] = function(t)
        local g = Game.new({ seed = 1 })
        t.ok(g:setWorkshop({ chitin = 1 }))
        g:keypressed("return")
        t.eq(g.stats.shieldMax, Stats.BASE.shieldMax + 1)
        t.ok(not g:setWorkshop({}), "refused during a run")
    end,

    ["Workshop levels survive a save"] = function(t)
        local p = Save.defaults()
        p.cores = 5000
        Workshop.buy(p, "moray", "teeth"); Workshop.buy(p, "moray", "teeth"); Workshop.buy(p, "moray", "chitin")
        Workshop.buy(p, "moray", "fins"); Workshop.buy(p, "moray", "instinct")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.tree.moray.teeth, 2); t.eq(q.tree.moray.instinct, 1)
        t.eq(q.cores, p.cores)
        t.ok(not q.upgraded, "a version 7 profile is not upgraded again")
    end,

    -- ---- The old finite tree's profiles (save version 6 and before) ----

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
    end,

    ["each old level maps to the lowest new level that does as much"] = function(t)
        t.eq(Workshop.mapOld("teeth", 5, "spitfin"), 5, "x1.47 is +50%")
        t.eq(Workshop.mapOld("glands", 5, "spitfin"), 8, "spit every 0.73: +40%")
        t.eq(Workshop.mapOld("glands", 5, "anglerfish"), 12, "and the lure's turn x1.34 for the Anglerfish")
        t.eq(Workshop.mapOld("chitin", 2, "spitfin"), 2)
        t.eq(Workshop.mapOld("moray_hunger", 3, "moray"), 7)
        t.eq(Workshop.mapOld("moray_regrowth", 3, "moray"), 6)
        t.eq(Workshop.mapOld("medusa_venom", 3, "glass_medusa"), 10, "x1.95 is +100%")
        t.eq(Workshop.mapOld("teeth", 0, "spitfin"), 0)
        t.eq(Workshop.mapOld("teeth", 99, "spitfin"), 5, "past the old last: the old last")
        for id, o in pairs(OLD) do
            for n = 1, o.max do
                local m = Workshop.mapOld(id, n, Workshop.DEFS[id].creature or "anglerfish")
                t.ok(m >= 1 and m <= (Workshop.max(id) or Workshop.MAX_LEVEL), id .. " " .. n .. " -> " .. m)
            end
        end
    end,

    ["an empty old profile: Pearls x5, nothing else"] = function(t)
        local text = oldText(oldProfile(function(p) p.cores, p.coresEarned = 37, 412 end))
        local q = Save.parse(text)
        t.eq(q.version, Save.VERSION)
        t.ok(q.upgraded)
        t.eq(q.cores, 185); t.eq(q.coresEarned, 2060)
        for c, levels in pairs(q.tree) do t.eq(next(levels), nil, c .. ": no levels") end
        for _, c in ipairs(Workshop.CREATURES) do t.ok(not Workshop.aspectOpen(q, c)) end
    end,

    ["a partial old tree: its levels mapped, the rest of its price back"] = function(t)
        local before = {
            spitfin = { chitin = 1, teeth = 1 },
            moray = { teeth = 2, glands = 1, moray_hunger = 2, moray_marrow = 1, instinct = 1 },
            anglerfish = { glands = 3, angler_lure = 1, angler_bait = 2 },
        }
        local p = oldProfile(function(p)
            p.cores, p.coresEarned = 12, 900
            for c, levels in pairs(before) do p.tree[c] = copy(levels) end
        end)
        local q = Save.parse(oldText(p))
        -- The Spitfin's: Chitin (40 then, 1 now) and Teeth (15 then, 1 now).
        t.eq(q.tree.spitfin.chitin, 1); t.eq(q.tree.spitfin.teeth, 1)
        local refund = (200 - 1) + (75 - 1)
        for _, c in ipairs({ "moray", "anglerfish" }) do
            for id, n in pairs(before[c]) do
                local m = q.tree[c][id]
                local price = 0
                for k = 1, m do price = price + Workshop.cost(id, k) end
                refund = refund + math.max(0, 5 * oldPaid(id, n) - price)
            end
        end
        t.eq(q.cores, 12 * 5 + refund, "x5, and the leftovers refunded at x5")
        t.eq(q.coresEarned, 900 * 5, "the Pearls earned x5 (the refund is not earned)")
        for c, levels in pairs(before) do keepsPower(t, c, levels, q.tree[c], 0, "partial") end
    end,

    ["full old trees, prestiged or not, keep every bit of their power"] = function(t)
        local before = {}
        local p = oldProfile(function(p)
            p.cores, p.coresEarned = 250, 30000
            for _, c in ipairs(Workshop.CREATURES) do
                before[c] = fullOld(c)
                p.tree[c] = copy(before[c])
                p.creature[c] = { runs = 20, wins = 3, bestWave = 12, threat = 2, prestige = 0 }
            end
            p.creature.spitfin.prestige = 2
            p.creature.deepshell.prestige = 1
        end)
        local q = Save.parse(oldText(p))
        t.ok(q.cores >= 250 * 5, "never fewer Pearls than x5")
        for _, c in ipairs(Workshop.CREATURES) do
            keepsPower(t, c, before[c], q.tree[c], Workshop.prestigeOf(q, c), "full")
            -- And in a run: the counts the game reads.
            local g = Game.new({ seed = 3, creature = c })
            g:setTrees(q.tree, Workshop.prestiges(q))
            g:keypressed("return")
            t.eq(g.rerolls, Game.REROLLS_PER_RUN + 3, c .. ": three rerolls, as before")
            t.eq(g.extraCards, 1, c .. ": the Third Eye"); t.eq(g.molts, 1, c .. ": a molt")
        end
        t.eq(Workshop.prestigeOf(q, "spitfin"), 2, "prestiges kept")
        t.eq(q.tree.spitfin.aspect, 1, "a prestige's creature has its aspect node")
        t.eq(q.tree.deepshell.aspect, 1)
        t.eq(q.tree.moray.aspect, nil, "no prestige, no aspect")
        t.ok(Workshop.aspectOpen(q, "spitfin")); t.ok(not Workshop.aspectOpen(q, "moray"))
        t.eq(run("moray", q.tree.moray).bombCharges, 3, "Deep Marrow kept")
    end,

    ["a prestiged creature with an empty tree gets its aspect node"] = function(t)
        local q = Save.parse(oldText(oldProfile(function(p)
            p.creature.glass_medusa = { runs = 30, wins = 6, bestWave = 12, threat = 3, prestige = 1 }
        end)))
        t.eq(q.tree.glass_medusa.aspect, 1)
        t.eq(Workshop.prestigeOf(q, "glass_medusa"), 1)
        t.eq(Workshop.state(q.tree.glass_medusa, "glass_medusa", "aspect"), "open", "and it shows")
    end,

    ["the old shared Workshop (before trees) is mapped for every creature"] = function(t)
        local text = oldText(oldProfile(function(p)
            p.workshop = { chitin = 2, teeth = 5, glands = 5, eye = 1 }
            p.prestige = 1
            p.cores = 40
        end))
        local q = Save.parse(text)
        for _, c in ipairs(Workshop.CREATURES) do
            local levels = q.tree[c]
            t.eq(levels.chitin, 2, c); t.eq(levels.teeth, 5, c); t.eq(levels.eye, 1, c)
            t.eq(levels.glands, c == "anglerfish" and 12 or 8, c)
            t.eq(levels.aspect, 1, c .. ": the shared prestige opens every aspect")
            keepsPower(t, c, { chitin = 2, teeth = 5, glands = 5, eye = 1 }, levels, 1, "shared")
        end
        t.eq(next(q.workshop), nil)
        t.ok(q.cores >= 200)
    end,

    ["an upgraded profile loads once, keeping the file from before"] = function(t)
        local files = {}
        local fs = {
            files = files,
            getInfo = function(name) return files[name] and { type = "file" } or nil end,
            read = function(name) return files[name] end,
            write = function(name, text) files[name] = text; return true end,
        }
        local text = oldText(oldProfile(function(p) p.cores = 10; p.tree.moray = { teeth = 3 } end))
        files[Save.FILE] = text
        local q = Save.load(fs)
        t.eq(files[Save.BEFORE_7], text, "the old file kept as it was")
        t.eq(q.cores, 50 + (5 * 80 - Workshop.cost("teeth", 1) - Workshop.cost("teeth", 2) - Workshop.cost("teeth", 3)))
        t.ok(Save.write(fs, q))
        local r = Save.load(fs)
        t.eq(r.cores, q.cores, "and not upgraded twice")
        t.ok(not r.upgraded)
        t.eq(files[Save.BEFORE_7], text, "the first file stays")
        files[Save.FILE] = oldText(oldProfile(function(p) p.cores = 99 end))
        Save.load(fs)
        t.eq(files[Save.BEFORE_7], text, "never overwritten")
    end,
}
