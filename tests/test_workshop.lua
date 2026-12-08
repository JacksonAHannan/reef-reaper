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
        p.cores = 50                                  -- (Deep Blood: 20, then 45)
        t.ok(Workshop.buy(p, "spitfin", "chitin"))
        t.eq(p.cores, 50 - Workshop.DEFS.chitin.costs[1]); t.eq(p.tree.spitfin.chitin, 1)
        t.eq(Workshop.level(Workshop.levels(p, "moray"), "chitin"), 0, "the Moray's tree is its own")
        local ok, why = Workshop.buy(p, "spitfin", "chitin")
        t.ok(not ok); t.eq(why, "cores", "the second level costs more than is left")
        t.eq(p.tree.spitfin.chitin, 1)
        p.cores = 1000
        for _ = 2, Workshop.max("chitin") do t.ok(Workshop.buy(p, "spitfin", "chitin")) end
        ok, why = Workshop.buy(p, "spitfin", "chitin")
        t.ok(not ok); t.eq(why, "maxed")
        t.eq(Workshop.nextCost(p.tree.spitfin, "chitin"), nil)
        ok, why = Workshop.buy(p, "spitfin", "moray_marrow")
        t.ok(not ok); t.eq(why, "other", "another creature's signature item")
    end,

    -- (W70: the base halved to 50 health, the row climbs back to 100.)
    -- (W73, the owner's pick, 2026-12-08: costs about halved; named for the
    -- health it gives, the id kept.)
    ["Deep Blood (id chitin): five levels of 10 max health take a run from 50 to 100"] = function(t)
        t.eq(Stats.BASE.hpMax, 50)
        t.eq(Workshop.max("chitin"), 5)
        local costs = Workshop.DEFS.chitin.costs
        t.eq(table.concat(costs, "/"), "20/45/60/75/90", "about half W70's 40/90/120/150/180")
        t.eq(require("lang").t("workshop.chitin.name"), "Deep Blood")
        t.ok(require("lang").t("workshop.chitin.text"):find("max health", 1, true))
        for n = 0, 5 do
            local g = Game.new({ seed = 1 })
            g:setWorkshop({ chitin = n })
            g:keypressed("return")
            t.eq(g.stats.hpMax, 50 + 10 * n, n .. " levels")
            t.eq(g.hp, 50 + 10 * n, "and the run starts at that health")
        end
        t.eq(Workshop.level({ chitin = 9 }, "chitin"), 5, "never past its most")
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
        t.near(e.stats.snapFinish, 0.05, 1e-9); t.near(e.stats.burstRadius / e0.stats.burstRadius, 1.15 ^ 2, 1e-9)
        t.near(e.stats.snapWidth, 1.2, 1e-9)
        local a = run("anglerfish", { angler_lure = 1, angler_bait = 2, angler_ring = 1 })
        local a0 = run("anglerfish", {})
        t.near(a.stats.escaStrike, 1.5, 1e-9, "Biting Esca: the nearest burns again")
        t.near(a.stats.baitSlow, 0.2, 1e-9, "Bright Bait: slower still")
        t.eq(a.stats.lureSpin, a0.stats.lureSpin, "neither is the pulse's rate"); t.eq(a.stats.lureDamage, a0.stats.lureDamage, "nor its burn")
        t.near(a.stats.lureOrbit, a0.stats.lureOrbit * 1.1, 1e-9)
        local g = run("glass_medusa", { medusa_venom = 1, medusa_linger = 2, medusa_numb = 1 })
        local g0 = run("glass_medusa", {})
        t.near(g.stats.venomMul, g0.stats.venomMul * 1.25, 1e-9); t.eq(g.stats.venomTime, 2); t.near(g.stats.stingPara, 0.05, 1e-9)
        local s = run("spitfin", { spitfin_throat = 1, spitfin_needle = 1 })
        t.near(s.stats.bulletSpeed, B.bulletSpeed * 1.15, 1e-9)
        t.eq(s.stats.globPierce, 1)
        local d = run("deepshell", { deepshell_store = 2, deepshell_shell = 1 })
        t.eq(d.stats.shellMax, B.shellMax + 2); t.near(d.stats.shellDamage, 1.2, 1e-9)
        -- A tree only reaches its own creature's run.
        local other = Game.new({ seed = 3, creature = "spitfin" })
        other:setTrees({ moray = { chitin = 2 } })
        other:keypressed("return")
        t.eq(other.stats.hpMax, B.hpMax, "the Moray's Deep Blood is not the Spitfin's")
    end,

    -- The owner (2026-12-06): "some of them have out of date phrasing or
    -- upgrade things the creatures don't have." Every item in a creature's
    -- tree must move a stat that creature uses, and its text names that stat.
    ["every item in every creature's tree moves what that creature has"] = function(t)
        local Lang = require("lang")
        -- What the item's text says it changes, per creature (derived stats; a
        -- run's own fields for the three that are not stats).
        local function felt(c, id)
            local def = Creatures.DEFS[c]
            if id == "teeth" then return { def.aura and "lureDamage" or "damage" } end
            if id == "glands" then
                if def.dashBurst then return { "dashCooldown" } end
                if def.jawWeapon then return { "jawRadius" } end
                if def.aura then return { "lureSpin" } end
                return { "fireCooldown" }
            end
            return ({
                chitin = { "hpMax" }, fins = { "moveSpeed", "dashCooldown" }, gut = { "meatMult" },
                spitfin_throat = { "bulletSpeed" }, spitfin_needle = { "globPierce" },
                eel_barb = { "snapFinish" }, eel_line = { "burstRadius" }, eel_eye = { "snapWidth" },
                moray_regrowth = { "jawRegen" }, moray_hunger = { "bombKills" },
                medusa_venom = { "venomMul" }, medusa_linger = { "venomTime" }, medusa_numb = { "stingPara" },
                deepshell_store = { "shellMax" }, deepshell_shell = { "shellDamage" },
                angler_lure = { "escaStrike" }, angler_bait = { "baitSlow" }, angler_ring = { "lureOrbit" },
            })[id]
        end
        local function started(c, levels)
            local g = Game.new({ seed = 3, creature = c })
            g:setTrees({ [c] = levels })
            g:keypressed("return")
            return g
        end
        for _, c in ipairs(Creatures.ORDER) do
            local plain = started(c, {})
            for _, id in ipairs(Workshop.orderFor(c)) do
                local g = started(c, { [id] = Workshop.max(id) })
                local what = felt(c, id)
                if id == "instinct" then
                    t.ok(g.rerolls > plain.rerolls, c .. ": Old Instinct adds rerolls")
                elseif id == "eye" then
                    t.ok(g.extraCards > plain.extraCards, c .. ": Third Eye adds a card")
                elseif id == "molt" then
                    t.ok(g.molts > plain.molts, c .. ": Second Molt adds a molt")
                elseif id == "moray_marrow" then
                    t.ok(g.bombCharges > plain.bombCharges, c .. ": Deep Marrow adds Jaw charges")
                else
                    t.ok(what, c .. " " .. id .. ": says what it moves")
                    for _, stat in ipairs(what or {}) do
                        t.ok(g.stats[stat] ~= plain.stats[stat], c .. " " .. id .. " moves " .. stat)
                    end
                end
            end
        end
        -- The Tiger does not spit: its Glands are its dash's regrowth, not a
        -- dead fire rate (a level is 6% off the regrowth; the Fins' own 5% stacks).
        local e0, e = started("harpoon_eel", {}), started("harpoon_eel", { glands = 2 })
        t.near(e.stats.dashCooldown, e0.stats.dashCooldown * 0.94 ^ 2, 1e-12, "the Tiger's dash regrows sooner")
        t.eq(e.stats.fireCooldown, e0.stats.fireCooldown, "and its (unused) fire rate is left alone")
        -- The Moray's widen its Jaw's bite (the owner's pick, 2026-12-06); its
        -- regrowth is Regrowth's alone.
        local m0, m = started("moray", {}), started("moray", { glands = 5 })
        t.near(m.stats.jawRadius, m0.stats.jawRadius * 1.04 ^ 5, 1e-9, "the Jaw's bite 4% wider a level")
        t.eq(m.stats.jawRegen, m0.stats.jawRegen, "and its regrowth is left alone")
        t.eq(m.stats.fireCooldown, m0.stats.fireCooldown, "as is the rate that drives it")
        t.ok(Workshop.text("glands", "moray"):find("4%", 1, true), "the words say 4%")
        -- The Anglerfish's follow the spit's rate: the glow's pulse.
        local a0, a = started("anglerfish", {}), started("anglerfish", { glands = 1 })
        t.near(a.stats.lureSpin / a0.stats.lureSpin, 1 / 0.94, 1e-12, "the glow pulses 6% faster: the rate alone, not the lure spin too")
        -- Teeth: the Moray's Jaw takes the spit's damage (game.lua jawDevour), the Anglerfish's glow its lure damage.
        t.near(started("moray", { teeth = 1 }).stats.damage / started("moray", {}).stats.damage, 1.08, 1e-12, "the Jaw's damage")
        t.near(started("anglerfish", { teeth = 1 }).stats.lureDamage / started("anglerfish", {}).stats.lureDamage, 1.08, 1e-12, "the glow's burn")
        -- A creature's words may only be for a real creature and a shared item.
        for _, id in ipairs(Workshop.ALL) do
            for _, c in ipairs(Creatures.ORDER) do
                for _, part in ipairs({ "name", "text" }) do
                    if Lang.has("workshop." .. id .. "." .. part .. "." .. c) then
                        t.ok(not Workshop.DEFS[id].signature, id .. " is a creature's own: it needs no creature's words")
                    end
                end
            end
        end
        t.ok(Workshop.name("glands", "harpoon_eel") ~= Workshop.name("glands"), "the Tiger's Glands have their own name")
        t.eq(Workshop.name("glands", "spitfin"), Workshop.name("glands"), "the Spitfin reads the plain one")
        t.eq(Workshop.name("glands", "harpoon_eel"), "Adrenal Glands", "the owner's name for the Tiger's")
    end,

    -- The words say what the numbers do (the board's W48 left the Moray's
    -- regrowth, then 1.75 s, 1.5, 1.25, at 1.6, 1.4, 1.1).
    ["the Workshop's words carry the numbers the items really have"] = function(t)
        local function started(c, levels)
            local g = Game.new({ seed = 3, creature = c })
            g:setTrees({ [c] = levels })
            g:keypressed("return")
            return g
        end
        local function seconds(x) return string.format("%.1f", x) end
        local text = Workshop.text("moray_regrowth")
        for n = 1, 3 do
            local want = seconds(started("moray", { moray_regrowth = n }).stats.jawRegen)
            t.ok(text:find(want, 1, true), "Regrowth names " .. want .. " s at level " .. n .. ": " .. text)
        end
        local hunger = Workshop.text("moray_hunger")
        for n = 1, 3 do
            local want = tostring(math.floor(started("moray", { moray_hunger = n }).stats.bombKills + 0.5))
            t.ok(hunger:find(want, 1, true), "Hungry Jaw names " .. want .. " kills at level " .. n)
        end
        -- Numbing Bell's chance: the Medusa's own, then each level's 5 points.
        local para = Creatures.DEFS.glass_medusa.sting.para
        t.near(started("glass_medusa", { medusa_numb = 1 }).stats.stingPara, 0.05, 1e-12)
        t.ok(Workshop.text("medusa_numb"):find(string.format("%d%%", math.floor((para + 0.05) * 100 + 0.5)), 1, true))
        t.ok(Workshop.text("medusa_numb"):find(string.format("%d%%", math.floor((para + 0.10) * 100 + 0.5)), 1, true))
        -- The percentages in the shared texts and the Tiger's, Moray's, Anglerfish's lines.
        t.ok(Workshop.text("glands", "anglerfish"):find("6%", 1, true), "1 / 0.94 is 6% faster")
        t.ok(Workshop.text("teeth"):find("8%", 1, true)); t.ok(Workshop.text("glands"):find("6%", 1, true))
        t.ok(Workshop.text("fins"):find("5%", 1, true)); t.ok(Workshop.text("gut"):find("8%", 1, true))
        t.ok(Workshop.text("eel_line"):find("15%", 1, true))
        t.ok(Workshop.text("angler_ring"):find("10%", 1, true))
        -- W76's three: each level's number, from the run's own stats.
        for n = 1, 3 do
            local finish = (Game.SNAP.execute + started("harpoon_eel", { eel_barb = n }).stats.snapFinish) * 100
            t.ok(Workshop.text("eel_barb"):find(string.format("%d%%", math.floor(finish + 0.5)), 1, true), "Barbed Teeth, level " .. n)
            local slow = started("anglerfish", { angler_bait = n }).stats.baitSlow * 100
            t.ok(Workshop.text("angler_bait"):find(string.format("%d%%", math.floor(slow + 0.5)), 1, true), "Bright Bait, level " .. n)
        end
        for n = 1, 2 do
            local k = started("anglerfish", { angler_lure = n }).stats.escaStrike
            t.ok(Workshop.text("angler_lure"):find("x" .. tostring(k), 1, true), "Biting Esca, level " .. n)
        end
        -- No text names a creature that is gone (the Harpoon Eel is the Tiger since 2026-12-04).
        for _, id in ipairs(Workshop.ALL) do
            for _, c in ipairs({ false, "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }) do
                local s = (Workshop.text(id, c or nil) .. " " .. Workshop.name(id, c or nil)):lower()
                t.ok(not s:find("harpoon", 1, true) and not s:find("%f[%a]eel%f[%A]"), id .. " names the Eel or its harpoon: " .. s)
            end
        end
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
        t.eq(g.stats.hpMax, B.hpMax + 10, "Deep Blood: 10 more health a level")
        t.eq(g.hp, B.hpMax + 10, "and the run starts at that health")
        t.near(g.stats.damage, B.damage * 1.08 ^ 2, 1e-12)
        t.near(g.stats.fireCooldown, B.fireCooldown / Creatures.FIRE_RATE * 0.94, 1e-12)
        t.near(g.stats.moveSpeed, B.moveSpeed * 1.05, 1e-12)
        t.near(g.stats.dashCooldown, B.dashCooldown * 0.95, 1e-12)
        t.near(g.stats.meatMult, B.meatMult * 1.08 ^ 3, 1e-12)
        local plain = startedWith({})
        t.eq(plain.stats.hpMax, B.hpMax, "no Workshop, no change")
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
        H.lastHit(g); g.bombCharges = 0
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing", "the skin is shed, not the life")
        t.eq(g.hp, 1, "a sliver of health left"); t.eq(g.chitin, 0)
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
        H.lastHit(g); g.bombCharges = 1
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
        t.eq(g.stats.hpMax, Stats.BASE.hpMax + 10)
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

    -- W76 (the owner, 2026-12-08: "spitfin already has a bullet penetration
    -- identity, get rid of it entirely").
    ["Strong Acid is gone: not in the Spitfin's tree, not for sale, no words"] = function(t)
        local Lang = require("lang")
        t.eq(table.concat(Workshop.SIGNATURE.spitfin, " "), "spitfin_throat spitfin_needle")
        t.eq(Workshop.DEFS.spitfin_acid, nil)
        for _, id in ipairs(Workshop.ALL) do t.ok(id ~= "spitfin_acid") end
        t.ok(not Lang.has("workshop.spitfin_acid.name") and not Lang.has("workshop.spitfin_acid.text"))
        t.eq(#Workshop.mods({ spitfin_acid = 3 }, 0, "spitfin"), 0, "an old level does nothing")
        -- A Spitfin with the rest bought has the whole tree.
        local levels = {}
        for _, id in ipairs(Workshop.orderFor("spitfin")) do levels[id] = Workshop.max(id) end
        t.ok(Workshop.complete(levels, "spitfin"))
    end,

    ["an old profile's Strong Acid levels are refunded, once"] = function(t)
        local files = {}
        local fs = {
            getInfo = function(name) return files[name] and { type = "file" } or nil end,
            read = function(name) return files[name] end,
            write = function(name, text) files[name] = text; return true end,
        }
        -- A version 7 file, as the build before wrote it.
        local function old(level)
            return "version = 7\ncores = 11\ncoresEarned = 900\nruns = 12\nfish = 40\n" ..
                "creature.spitfin.runs = 12\ncreature.spitfin.prestige = 1\n" ..
                "tree.moray.teeth = 2\ntree.spitfin.chitin = 1\n" ..
                "tree.spitfin.spitfin_acid = " .. level .. "\ntree.spitfin.spitfin_throat = 2\n"
        end
        for level, back in pairs({ [1] = 20, [2] = 60, [3] = 130, [9] = 130 }) do
            files = { [Save.FILE] = old(level) }
            local p = Save.load(fs)
            t.eq(p.cores, 11 + back, level .. " levels: their price back")
            t.eq(p.refunded, back); t.eq(p.version, 8)
            t.eq(p.coresEarned, 900, "Pearls given back are not earned again")
            t.eq(p.tree.spitfin.spitfin_acid, nil)
            t.eq(p.tree.spitfin.spitfin_throat, 2, "the rest of the tree stays"); t.eq(p.tree.spitfin.chitin, 1)
            t.eq(p.tree.moray.teeth, 2); t.eq(Workshop.prestigeOf(p, "spitfin"), 1)
            t.ok(Save.write(fs, p))
            t.ok(not files[Save.FILE]:find("spitfin_acid", 1, true) and not files[Save.FILE]:find("refunded", 1, true))
            local again = Save.load(fs)
            t.eq(again.cores, 11 + back, "a second load adds nothing"); t.eq(again.refunded, nil)
            t.eq(again.tree.spitfin.spitfin_throat, 2)
            t.ok(Save.write(fs, again))
            t.eq(Save.load(fs).cores, 11 + back, "and stays loadable")
            -- Even from the backup of the old file, once.
            files = { [Save.BACKUP] = old(level) }
            t.eq(Save.load(fs).cores, 11 + back, "from the backup")
        end
        local none = Save.parse("version = 7\ncores = 11\ntree.spitfin.chitin = 1\n")
        t.eq(none.cores, 11); t.eq(none.refunded, nil, "nothing bought, nothing to say")
    end,

    -- The title's notice of it: the real ui.loadProfile (ui_settings.lua) over
    -- a filesystem of the test's own.
    ["loading an old profile writes the refund at once and gives the title its notice"] = function(t)
        local Source = love.filesystem.load("source.lua")()
        local src = Source.read("ui_settings.lua"):gsub("\r\n", "\n")
        local a = assert(src:find("function ui.loadProfile()", 1, true))
        local b = assert(src:find("\nend\n", a, true))
        local files = { [Save.FILE] = "version = 7\ncores = 5\ntree.spitfin.spitfin_acid = 2\n" }
        local fs = {
            getInfo = function(name) return files[name] and { type = "file" } or nil end,
            read = function(name) return files[name] end,
            write = function(name, text) files[name] = text; return true end,
        }
        local ui = {}
        local env = setmetatable({ ui = ui, Save = Save, Workshop = Workshop, Creatures = Creatures,
            Milestones = { claim = function() return {} end }, love = { filesystem = fs },
            require = function() return { start = function() return false end } end }, { __index = _G })
        local f = assert(loadstring(src:sub(a, b + 4), "=loadProfile"))
        setfenv(f, env)
        f()
        ui.loadProfile()
        t.eq(ui.refundNotice.key, "notice.refund.acid"); t.eq(ui.refundNotice.n, 60); t.eq(ui.profile.cores, 65)
        t.ok(require("lang").t(ui.refundNotice.key, ui.refundNotice):find("60 PEARLS", 1, true))
        t.ok(files[Save.FILE]:find("version = 8", 1, true) and files[Save.FILE]:find("cores = 65", 1, true), "written")
        ui.loadProfile()
        t.eq(ui.refundNotice, nil, "told once"); t.eq(ui.profile.cores, 65)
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
