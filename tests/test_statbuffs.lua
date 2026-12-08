-- Stat buffs (statbuffs.lua; the owner's system, 2026-11-30): small,
-- stacking, no family; one in every level pick, a slim card under the part
-- cards; the nine pure-number cards fold into them; Venomous and Acidic
-- bring a family's flavour (the owner: "also enable stats like poison or
-- acid (acid resulting in enemies taking more damage from sources)").
local Game = require("game")
local StatBuffs = require("statbuffs")
local Pool = require("pool")
local Stats = require("stats")
local Traits = require("traits")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local SPITFIN = Creatures.DEFS.spitfin.provides

local function levelPick(creature)
    local g = H.started(1, creature)
    H.toDraft(g)
    return g
end

local function run(creature)
    local g = Game.new({ seed = 3 })
    g:setCreature(creature)
    g:keypressed("return")
    return g
end

-- Whether the run is offered kind now, as a level pick asks.
local function offered(g, kind)
    local def = Creatures.DEFS[g.creatureId]
    return StatBuffs.allowed(g, kind, Traits.provides(g, def.provides, def.dashBurst), def.aura, 1)
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["every level is a pick of stat buffs; a boss pick is cards"] = function(t)
        local g = levelPick()
        t.eq(g.draft.kind, "stat")
        for _, k in ipairs(g.draft.offers) do t.ok(StatBuffs.DEFS[k], "a stat buff: " .. tostring(k)) end
        t.ok(not g:draftBanish(1), "stat buffs are never banished")
        local b = H.startAtWave(5)
        b.mode, b.levelsBanked, b.bossPickDue = "draft", 0, true
        b.draft = { kind = "trophy", offers = {} }
        b:draftSkip()
        t.eq(b.mode, "shop"); t.ok(b.shop.spoils, "its spoils")
        for _, id in ipairs(b.shop.offers) do t.ok(Pool.def(id), "a card: " .. id) end
    end,

    ["taking a stat buff spends the pick, stacks, and counts for no family"] = function(t)
        local g = levelPick()
        g.draft.offers = { "sharper" }
        local banked, dmg = g.levelsBanked, g.stats.damageBonus or 0
        t.ok(g:draftPick(1))
        t.eq(g.levelsBanked, banked - 1, "spent the pick")
        t.near(g.stats.damageBonus - dmg, 0.10, 1e-9, "+10% damage (damage buffs in 10% steps)")
        t.eq(StatBuffs.count(g, "sharper"), 1)
        local counts = Traits.familyCounts(g)
        t.eq(next(counts), nil, "no family")
    end,

    ["the stat pick's preview: one more stack's stats, the run untouched"] = function(t)
        local g = H.started(1)
        g.statBuffs = { sharper = 1 }
        H.give(g, "rending_teeth")                           -- (rebuilds the stats)
        local before, buffs = g.stats, g.statBuffs
        local s = Game.statsWithBuff(g, "sharper")
        t.near(s.damageBonus - before.damageBonus, 0.10, 1e-9, "one more Sharper: +10%")
        t.ok(Game.statsWithBuff(g, "tail").moveSpeed > before.moveSpeed, "Stronger Tail: faster")
        t.eq(Game.statsWithBuff(g, "shell").chitinMax, before.chitinMax + 10, "Thicker Shell: 10 chitin")
        t.eq(g.stats, before, "the run's stats untouched")
        t.eq(g.statBuffs, buffs)
        t.eq(g.statBuffs.sharper, 1)
        t.eq(g.statBuffs.tail, nil)
    end,

    ["the stat buffs change what they say"] = function(t)
        local g = H.started(1)
        local base = g.stats
        g.statBuffs = { quicker = 2, swifter = 1, tail = 1, shell = 1, hungrier = 1, keener = 1 }
        H.give(g, "rending_teeth")                           -- any pick rebuilds the stats
        local s = g.stats
        t.near(s.fireCooldown, base.fireCooldown / (1 + 0.20), 1e-9, "+20% spit rate from two, on the base buff's")
        t.ok(s.bulletSpeed > base.bulletSpeed * 1.1, "faster globs")
        t.ok(s.moveSpeed > base.moveSpeed, "faster swimming")
        t.eq(s.chitinMax, base.chitinMax + 10, "10 chitin")
        t.ok(s.meatMult > base.meatMult and s.pickupRadius > base.pickupRadius, "growth and reach")
    end,

    ["a pick favours stat buffs the run has stacked least, and gates them to the creature"] = function(t)
        local rng = RNG.new(3)
        local s = { statBuffs = { sharper = 6 } }
        local n = 0
        for _ = 1, 2000 do
            if StatBuffs.roll(rng, s, SPITFIN, false, 1) == "sharper" then n = n + 1 end
        end
        t.ok(n < 2000 / 9 * 0.5, "six Sharper stacks: it comes far less (" .. n .. ")")
        for _ = 1, 500 do
            local k = StatBuffs.roll(rng, {}, Creatures.DEFS.harpoon_eel.provides, false, 1)
            t.ok(not StatBuffs.DEFS[k].needs or Creatures.DEFS.harpoon_eel.provides[StatBuffs.DEFS[k].needs],
                "the Eel is never offered a spit buff: " .. k)
            t.ok(k ~= "glow", "nor the Anglerfish's glow")
        end
        local shelled = { shellDepths = { [1] = true } }
        for _ = 1, 300 do t.ok(StatBuffs.roll(rng, shelled, SPITFIN, false, 1) ~= "shell", "one Thicker Shell a depth") end
    end,

    ["the pure-number cards fold into stat buffs and are never offered"] = function(t)
        local rng = RNG.new(4)
        local s = { upgrades = {}, items = {}, run = { bosses = 2 } }
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, s, 3, { provides = SPITFIN })) do
                t.ok(require("cards").DEFS[id], "only cards offered: " .. id)
            end
        end
        -- Each buff borrows an old card's icon (icons_items, by name).
        local src = love.filesystem.getSource():gsub("[/\\]+$", "")
        local root = src:match("^(.*)[/\\][^/\\]+$") or "."
        local man = assert(loadfile(root .. "/assets/sprites/manifest.lua"))()
        local icons = {}
        for _, n in ipairs(man.icons_items.anims.icons.names or {}) do icons[n] = true end
        for _, d in pairs(StatBuffs.DEFS) do t.ok(icons[d.art], "its art is an icon: " .. d.art) end
    end,

    ["Venomous: your hits may poison"] = function(t)
        local g = H.started(1)
        g.statBuffs = { venomous = 5 }                       -- a certain chance, for the test
        local a = fish(g, 300, 200)
        Traits.onHit(g, a)
        t.ok(a.venom and (a.venomStacks or 0) >= 1, "poisoned")
    end,

    -- The owner (2026-12-02): "Instead of having dashes as a stat upgrade,
    -- lets have each fin part give +1 dash", and Drawing Glow gone.
    ["no Extra Dash or Drawing Glow in the picks; each card grown in the Fins is +1 dash"] = function(t)
        for _, k in ipairs(StatBuffs.ORDER) do
            t.ok(k ~= "dash" and k ~= "draw", "not offered: " .. k)
        end
        local H = love.filesystem.load("helpers.lua")()
        local g = H.started(3, "spitfin")
        t.eq(g.stats.dashCharges, 1, "the Spitfin: one dash")
        local fins = require("body").MEMBERS.FINS
        H.give(g, fins[1])
        t.eq(g.stats.dashCharges, 2, "a Fins card: two")
        H.give(g, fins[2])
        t.eq(g.stats.dashCharges, 3, "two: three")
        t.eq(g.dashCharges, 3, "and ready to use")
        local e = H.started(3, "harpoon_eel")
        H.give(e, fins[1])
        t.eq(e.stats.dashCharges, 2, "the Tiger: its one and one (two of its own until 2026-12-05)")
        local m = H.started(3, "moray")
        H.give(m, require("body").MEMBERS.MAW[1])
        t.eq(m.stats.dashCharges, 1, "a card elsewhere: no dash")
    end,

    -- The creature builds (the owner's picks, 2026-12-01).
    ["each creature's own stat upgrades: offered to it alone, capped; Swifter Spit retired, Swifter Jaw the Moray's"] = function(t)
        local function game(c)
            local g = Game.new({ seed = 3 })
            g:setCreature(c)
            g:keypressed("return")
            return g
        end
        -- (Swifter Jaw retired, the owner's pick, 2026-12-03: the Jaw's speed
        -- never held the Moray back, +25% a stack measuring nothing.)
        -- (Quicker Lunge retired, 2026-12-08, W74: Stronger Tail does what it did and more.)
        local own = { spitfin = { "pierce" }, harpoon_eel = { "burst" }, moray = { "wider", "gullet" },
            glass_medusa = { "linger", "numb", "quickvenom" }, deepshell = { "nacre", "gulp" }, anglerfish = { "glow" } }
        for c, kinds in pairs(own) do
            local g = game(c)
            local def = Creatures.DEFS[c]
            for _, k in ipairs(kinds) do
                t.ok(StatBuffs.allowed(g, k, def.provides, def.aura, 1), c .. " is offered " .. k)
                for other, okinds in pairs(own) do
                    if other ~= c then
                        local og = game(other)
                        local od = Creatures.DEFS[other]
                        local theirs = false
                        for _, ok in ipairs(okinds) do if ok == k then theirs = true end end
                        if not theirs then t.ok(not StatBuffs.allowed(og, k, od.provides, od.aura, 1), other .. " is not offered " .. k) end
                    end
                end
            end
            t.ok(StatBuffs.DEFS.swifter.retired, "Swifter Spit retired")
        end
        local m0 = game("moray")
        t.ok(not StatBuffs.allowed(m0, "swifter", Creatures.DEFS.moray.provides, nil, 1), "Swifter Jaw retired too")
        local s = game("spitfin")
        for _ = 1, 3 do StatBuffs.take(s, "pierce") end
        t.ok(not StatBuffs.allowed(s, "pierce", Creatures.DEFS.spitfin.provides), "Piercing Spit: 3 at most")
        Game.applyUpgrades(s)
        t.eq(s.stats.globPierce, 3)
        local e = game("harpoon_eel")
        local st = Game.statsWithBuff(e, "burst")
        t.near(st.burstRadius, e.stats.burstRadius * 1.1, 1e-9, "Wider Burst")
        -- (Quicker Lunge, Longer Lunge's rework: the owner's pick, 2026-12-03;
        -- a longer dash carried its burst past the fish it was aimed at.)
        st = Game.statsWithBuff(e, "lunge")
        t.near(st.dashCooldown, e.stats.dashCooldown / 1.1, 1e-9, "Quicker Lunge: dashes regrow 10% sooner")
        t.eq(st.dashDistance, e.stats.dashDistance, "its dash as long as ever")
        t.ok(not StatBuffs.allowed(e, "lunge", Creatures.DEFS.harpoon_eel.provides, nil, 1), "Quicker Lunge retired (W74)")
        -- (Stronger Tail, 5% to 10%: the owner's pick, 2026-12-03.)
        st = Game.statsWithBuff(e, "tail")
        t.near(st.moveSpeed, e.stats.moveSpeed * 1.1, 1e-9, "Stronger Tail: +10% swim")
        t.near(st.dashCooldown, e.stats.dashCooldown / 1.1, 1e-9, "and dashes regrow 10% sooner")
        local m = game("moray")
        t.eq(Game.statsWithBuff(m, "gullet").bombMax, m.stats.bombMax + 1, "Deeper Gullet")
        local md = game("glass_medusa")
        t.near(Game.statsWithBuff(md, "numb").stingPara, md.stats.stingPara + 0.04, 1e-9, "Numbing Sting")
        t.eq(StatBuffs.name(StatBuffs.def("sharper", md)), "Sharper Sting")
        local d = game("deepshell")
        t.near(Game.statsWithBuff(d, "nacre").shellDamage, d.stats.shellDamage * 1.05, 1e-9, "Thicker Nacre: +5% hit")
        -- (+20% size and +20% reach a stack: the owner's picks, 2026-12-03.)
        t.near(Game.statsWithBuff(d, "nacre").shellSize, d.stats.shellSize * 1.2, 1e-9, "Thicker Nacre: +20% size")
        t.near(Game.statsWithBuff(d, "gulp").biteReach, d.stats.biteReach * 1.2, 1e-9, "Wide Gullet: +20%")
        -- Keener Light folded into Hungrier (the owner's pick, 2026-12-03).
        t.near(Game.statsWithBuff(d, "hungrier").pickupRadius, d.stats.pickupRadius * 1.3, 1e-9, "Hungrier: +30% meat reach")
        t.near(Game.statsWithBuff(d, "hungrier").meatMult, d.stats.meatMult * 1.1, 1e-9, "and +10% meat")
        t.ok(not StatBuffs.allowed(d, "keener", Creatures.DEFS.deepshell.provides, nil, 1), "Keener Light retired")
        local a = game("anglerfish")
        t.eq(StatBuffs.name(StatBuffs.def("sharper", a)), "Brighter Glow")
        t.near(Game.statsWithBuff(a, "sharper").lureDamage, a.stats.lureDamage * 1.1, 1e-9, "it feeds the glow")
        t.eq(StatBuffs.def("sharper", a).row, "GLOW BURN", "and its pick card shows the glow's burn")
    end,

    -- The owner (2026-12-08, W77): "certain stat upgrades only show up if a
    -- creature has the relevant parts ... Acid as a base upgrade is just kind
    -- of out of place."
    ["Acidic is offered only with an Acid card grown, to every creature"] = function(t)
        local rng = RNG.new(5)
        for _, c in ipairs(Creatures.ORDER) do
            local g = run(c)
            local def = Creatures.DEFS[c]
            t.ok(not offered(g, "acidic"), c .. ": no Acid card, no Acidic")
            for _ = 1, 300 do t.ok(StatBuffs.roll(rng, g, def.provides, def.aura, 1) ~= "acidic", c .. ": never rolled") end
            Pool.take(g, "venom_glands")
            t.ok(not offered(g, "acidic"), c .. ": another family's card, no")
            Pool.take(g, "caustic_spit")
            t.ok(offered(g, "acidic"), c .. ": an Acid card, Acidic")
        end
        -- (A shot type in the spit's place still marks: Acid Jet opens it too.)
        local j = run("spitfin")
        Pool.take(j, "acid_jet")
        t.eq(Traits.provides(j, SPITFIN).glob, nil, "the jet is the spit now")
        t.ok(offered(j, "acidic"), "Acid Jet: Acidic")
    end,

    ["Venomous is offered only with a Venom card grown; the Glass Medusa has her own without one"] = function(t)
        local rng = RNG.new(5)
        for _, c in ipairs(Creatures.ORDER) do
            local g = run(c)
            local def = Creatures.DEFS[c]
            if c == "glass_medusa" then
                -- (STINGER, as it was: no gate, and no second poison pick.)
                for _, carded in ipairs({ false, true }) do
                    if carded then Pool.take(g, "venom_glands") end
                    t.ok(offered(g, "venomous"), "hers offered")
                    t.eq(StatBuffs.def("venomous", g), StatBuffs.STINGER, "and it is her own")
                    t.eq(StatBuffs.text(StatBuffs.def("venomous", g)), "+20% poison damage")
                    t.near(StatBuffs.poisonChance(g), 0, 1e-9, "never the chance")
                end
                local n = 0
                for _, k in ipairs(StatBuffs.ORDER) do if k == "venomous" then n = n + 1 end end
                t.eq(n, 1, "one Venomous in the picks, hers or the others'")
            else
                t.ok(not offered(g, "venomous"), c .. ": no Venom card, no Venomous")
                for _ = 1, 300 do t.ok(StatBuffs.roll(rng, g, def.provides, def.aura, 1) ~= "venomous", c .. ": never rolled") end
                Pool.take(g, "caustic_spit")
                t.ok(not offered(g, "venomous"), c .. ": another family's card, no")
                Pool.take(g, "toxic_hide")
                t.ok(offered(g, "venomous"), c .. ": a Venom card, Venomous")
                t.eq(StatBuffs.text(StatBuffs.def("venomous", g)), "20% of your hits poison fish (half by the glow)")
            end
        end
        -- A rare Venom card opens it too (any of the family's).
        local r = run("spitfin")
        Pool.take(r, "stonefish_gaze")
        t.ok(offered(r, "venomous"), "a rare one")
    end,

    ["a level pick offers a family's buff once its card is grown"] = function(t)
        local g = levelPick("spitfin")
        local function seen()
            local out = {}
            for _ = 1, 200 do
                g.rerolls, g.draft.offers = 1, {}
                t.ok(g:draftReroll())
                t.eq(#g.draft.offers, 3, "three cards")
                for _, k in ipairs(g.draft.offers) do out[k] = true end
            end
            return out
        end
        local before = seen()
        t.ok(not before.acidic and not before.venomous, "neither with no cards")
        Pool.take(g, "caustic_spit")
        local acid = seen()
        t.ok(acid.acidic and not acid.venomous, "an Acid card: Acidic alone")
        Pool.take(g, "toxic_hide")
        local both = seen()
        t.ok(both.acidic and both.venomous, "a Venom card too: both")
    end,

    ["a bridge card opens both its families' picks; an Abyssal card counts, a tray card does not"] = function(t)
        local function with(id)
            local g = run("spitfin")
            Pool.take(g, id)
            return g
        end
        local halo = with("jellyfish_halo")                   -- (Venom, bridge Light)
        t.ok(StatBuffs.hasFamily(halo, "VENOM") and StatBuffs.hasFamily(halo, "LIGHT"), "both")
        t.ok(offered(halo, "venomous"))
        local gullet = with("pearl_gullet")                   -- (Shell, bridge Acid)
        t.ok(StatBuffs.hasFamily(gullet, "SHELL") and StatBuffs.hasFamily(gullet, "ACID"), "both")
        t.ok(offered(gullet, "acidic"), "by its second family")
        local abyssal = with("caustic_spit")
        abyssal.variants = { caustic_spit = "negative" }
        t.ok(offered(abyssal, "acidic"), "an Abyssal card")
        local tray = run("spitfin")
        tray.tray = { { id = "caustic_spit", tier = 1 } }
        t.ok(not offered(tray, "acidic"), "a spare in the tray is not grown")
    end,

    ["stacks taken count after the family's cards are sold, and are offered no more"] = function(t)
        local g = H.started(1, "spitfin")
        Pool.take(g, "caustic_spit")
        Pool.take(g, "venom_glands")
        for _ = 1, 5 do StatBuffs.take(g, "acidic"); StatBuffs.take(g, "venomous") end   -- (sure chances)
        g.mode = "shop"
        t.ok(Game.Shop.sell(g, "caustic_spit"))
        t.ok(Game.Shop.sell(g, "venom_glands"))
        g.mode = "playing"
        t.ok(not offered(g, "acidic") and not offered(g, "venomous"), "no card, no pick")
        t.near(StatBuffs.poisonChance(g), 1.0, 1e-9, "the stacks' chance stays")
        local a = fish(g, 300, 200)
        Traits.onHit(g, a)
        t.eq(a.corrodeStacks, 1, "still corrodes")
        t.ok(a.venom, "still poisons")
    end,

    ["a saved run with Acidic stacks and no Acid card still loads, and they count"] = function(t)
        local RunSave = require("runsave")
        local g = H.started(3, "spitfin")
        g.statBuffs = { acidic = 5 }                          -- (taken while Acidic was every creature's)
        local text = assert(RunSave.snapshot(g, "wave", "old"))
        local b, kind = RunSave.load(text, Game)
        t.ok(b, "loaded")
        Game.resumeCheckpoint(b, kind)
        t.eq(b.statBuffs.acidic, 5, "its stacks kept")
        local a = fish(b, 300, 200)
        Traits.onHit(b, a)
        t.eq(a.corrodeStacks, 1, "and counting")
        t.ok(not offered(b, "acidic"), "no more offered without a card")
    end,

    ["Venomous's stacks add to the common Venom cards' chance"] = function(t)
        local g = H.started(1, "spitfin")
        for _, id in ipairs({ "venom_glands", "nettle_burst", "barbed_fins" }) do Pool.take(g, id) end
        for _ = 1, 3 do StatBuffs.take(g, "venomous") end
        Game.applyUpgrades(g)
        t.near(StatBuffs.poisonChance(g), 0.9, 1e-9, "three cards and three stacks: 90%")
    end,

    -- (W77: with the family's picks closed some runs have few kinds left.)
    ["a level pick keeps its count when the other kinds run out"] = function(t)
        for _, c in ipairs(Creatures.ORDER) do
            local g = levelPick(c)
            -- Everything that can be capped or used up, and a fourth card.
            g.statBuffs = { hungrier = 5, burst = 60, pierce = 3, gullet = 3, numb = 5, glow = 5 }
            g.shellDepths = { [1] = true }
            g.extraCards = 1
            if c == "spitfin" then Pool.take(g, "shock_coil") end   -- (no spit, so no Quicker Spit)
            Game.applyUpgrades(g)                               -- (the Tiger's reach cap reads its stats)
            g.rerolls, g.draft.offers = 1, {}
            t.ok(g:draftReroll())
            t.eq(#g.draft.offers, 4, c .. ": four cards")
            local seen = {}
            for _, k in ipairs(g.draft.offers) do
                t.ok(not seen[k], c .. ": no kind twice: " .. k)
                seen[k] = true
            end
            -- and a reroll of that pick keeps its count too
            g.rerolls = 1
            t.ok(g:draftReroll())
            t.eq(#g.draft.offers, 4, c .. ": four again")
        end
        -- The Tiger there: its own two kinds, then the families' for the rest.
        local e = levelPick("harpoon_eel")
        e.statBuffs, e.shellDepths = { hungrier = 5, burst = 60 }, { [1] = true }
        Game.applyUpgrades(e)
        e.rerolls, e.draft.offers = 1, {}
        e:draftReroll()
        local has = {}
        for _, k in ipairs(e.draft.offers) do has[k] = true end
        t.eq(#e.draft.offers, 3)
        t.ok(has.sharper and has.tail, "the open kinds first")
        t.ok(has.venomous or has.acidic, "then a family's")
    end,

    ["Hungrier stops at 5 stacks (the owner's pick, 2026-12-01)"] = function(t)
        local Game = require("game")
        local g = Game.new({ seed = 3 })
        g:keypressed("return")
        local prov = Creatures.DEFS.spitfin.provides
        for _ = 1, 5 do
            t.ok(StatBuffs.allowed(g, "hungrier", prov))
            StatBuffs.take(g, "hungrier")
        end
        t.ok(not StatBuffs.allowed(g, "hungrier", prov), "no sixth")
        Game.applyUpgrades(g)
        t.near(g.stats.meatMult / Game.statsWithBuff(g, "sharper").meatMult, 1, 1e-9)
        g.statBuffs.hungrier = 9                             -- (even were more held)
        Game.applyUpgrades(g)
        local five = g.stats.meatMult
        g.statBuffs.hungrier = 5
        Game.applyUpgrades(g)
        t.near(five, g.stats.meatMult, 1e-9, "+50% at most")
    end,

    -- The owner (2026-11-30): "damage buffs should be in 10% increments".
    -- (Acidic was their 15% exception until it became a chance to corrode,
    -- 2026-12-02: the mark's own 10% a stack.)
    ["every damage stat buff says a step of 10%"] = function(t)
        for _, k in ipairs({ "sharper" }) do
            local text = StatBuffs.text(StatBuffs.DEFS[k])
            local pct = tonumber(text:match("(%d+)%%"))
            t.ok(pct and pct % 10 == 0, k .. ": " .. text)
        end
    end,

    -- The owner (2026-11-30): "The poison stat upgrade for the medusa should
    -- be to increase poison damage" (its stings poison every fish already).
    ["the Glass Medusa's Venomous makes poison bite harder, 20% a stack"] = function(t)
        local m = H.started(1, "glass_medusa")
        local base = m.stats.venomMul
        m.statBuffs = { venomous = 2 }
        H.give(m, "rending_teeth")                           -- any pick rebuilds the stats
        t.near(m.stats.venomMul, base * 1.4, 1e-9, "+40% from two stacks")
        t.eq(StatBuffs.short(StatBuffs.def("venomous", m)), "+20% POISON DAMAGE")
        -- Not for a creature whose hits do not poison of their own.
        local s = H.started(1, "spitfin")
        local sb = s.stats.venomMul
        s.statBuffs = { venomous = 2 }
        H.give(s, "rending_teeth")
        t.near(s.stats.venomMul, sb, 1e-9, "the Spitfin's: a chance to poison, not more poison")
        t.eq(StatBuffs.short(StatBuffs.def("venomous", s)), "20% HITS POISON")
    end,

    -- The owner's pick (2026-12-02): Acidic adds Acid's mark, as Venomous
    -- poisons, so Acid's rules and payoffs count it.
    ["Acidic: each stack gives a hit a 20% chance to corrode the fish a stack"] = function(t)
        local Marks = require("marks")
        local g = H.started(1)
        g.statBuffs = { acidic = 5 }                         -- (a sure chance)
        local a, b = fish(g, 300, 200), fish(g, 400, 200)
        Traits.onHit(g, a)
        t.eq(a.corrodeStacks, 1, "a corrode stack")
        t.near(Traits.hitMul(g, a) / Traits.hitMul(g, b), 1 + Marks.CORRODE_EACH, 1e-9, "the mark's own 10%")
        -- one stack: about one hit in five
        g.statBuffs = { acidic = 1 }
        local n = 0
        for k = 1, 400 do
            local f = fish(g, 300, 200)
            Traits.onHit(g, f)
            if f.corrodeStacks then n = n + 1 end
        end
        t.ok(n > 50 and n < 110, "about 20%: " .. n .. " of 400")
        -- and the offers count it as a cause of corrode
        local plain = H.started(1)
        t.ok(not require("cardfx").canCause(plain, "corrode", {}), "nothing corrodes")
        plain.statBuffs = { acidic = 1 }
        t.ok(require("cardfx").canCause(plain, "corrode", {}), "Acidic does")
    end,

    ["Venomous counts as a cause of poison for the offers"] = function(t)
        local CardFx = require("cardfx")
        local g = H.started(1)
        t.ok(not CardFx.canCause(g, "poison", {}), "nothing poisons")
        g.statBuffs = { venomous = 1 }
        t.ok(CardFx.canCause(g, "poison", {}), "Venomous does")
    end,

    -- The owner's picks (2026-12-02): every poison burns 1.5x as fast, and
    -- the Medusa's Quicker Venom burns all its poison 10% faster a stack.
    ["Quicker Venom: all the Medusa's poison burns 10% faster a stack; every poison 1.5x as fast"] = function(t)
        local function burn(stacks)
            local g = H.started(3, "glass_medusa")
            H.calm(g)
            for _ = 1, stacks do StatBuffs.take(g, "quickvenom") end
            g.stats = Game.deriveStats(Game.upgradeMods(g), g)
            g.aliens, g.bullets = {}, {}
            g.fireCooldown = math.huge
            g.player.invulnerable = 99
            g.slots = {}
            local p = g.player
            local a = { type = "drone", hp = 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = p.x + p.w / 2, cy = p.y - 300, form = 1, venom = 99, venomStacks = 2, venomDps = 1 }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[1] = a
            H.run(g, 1.0, { fire = false })
            return 1000 - a.hp, g
        end
        local base, g0 = burn(0)
        t.near(g0.stats.venomRate, 1, 1e-9)
        t.near(base, 2, 0.05, "two stacks of 1 a second: 2 a second")
        local quick, g2 = burn(2)
        t.near(g2.stats.venomRate, 1.2, 1e-9, "two picks: 1.2x")
        t.near(quick / base, 1.2, 0.02, "and it burns 1.2x as fast")
        t.near(Game.VENOM_DPS, 0.75, 1e-9, "every poison 1.5x as fast as the old 0.5")
    end,

    -- Spreading Venom (the Glass Medusa's; the owner's pick, 2026-12-03, for
    -- Lingering Venom, whose longer poison measured nothing: fish died first):
    -- a poisoned fish that dies passes its poison to the nearest fish within
    -- SPREAD.r, SPREAD.chance a stack.
    ["Spreading Venom: a poisoned fish's death passes its poison to the nearest fish"] = function(t)
        local R = StatBuffs.SPREAD.r
        local function after(stacks, nearX)
            local g = H.started(1, "glass_medusa")
            H.calm(g); g.aliens = {}
            g.statBuffs = { linger = stacks }
            local a = fish(g, 400, 300)
            a.venom, a.venomStacks, a.venomDps = 2, 4, 1.5
            local near = fish(g, nearX, 300)
            local far = fish(g, 400 + 3 * R, 300)
            Game.killAlienForTest(g, 1)
            return near, far
        end
        local near, far = after(5, 400 + R * 0.5)          -- (five stacks: certain)
        t.eq(near.venomStacks, 4, "its four stacks passed on")
        t.ok((near.venom or 0) > 0 and (near.venomDps or 0) >= 1.5, "burning")
        t.eq(far.venomStacks, nil, "one fish, the nearest")
        t.eq(after(0, 400 + R * 0.5).venomStacks, nil, "without it: none")
        t.eq(after(5, 400 + R * 1.5).venomStacks, nil, "beyond its reach: none")
        t.eq(StatBuffs.name(StatBuffs.def("linger", H.started(1, "glass_medusa"))), "Spreading Venom")
    end,

    -- The owner (2026-12-05): "Have the venom class give 10% to poison for
    -- common cards so that other creatures can still build poison"
    -- (families.lua EACH).
    -- (+10% poison damage too until the owner's pick the same day, after the
    -- doubled poison measured on a Spitfin: the chance alone.)
    ["each common Venom card grown: +10% chance a hit poisons, and no more poison damage"] = function(t)
        local CardFx = require("cardfx")
        local commons = { "venom_glands", "nettle_burst", "barbed_fins", "stinging_cells", "fever_sight",
            "red_tide_vial", "toxic_hide", "anemone", "lionfish_barbs", "venom_streamers" }
        local function with(n, tier)
            local g = H.started(1, "spitfin")
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            for k = 1, n do
                local id = commons[k]
                t.eq(require("cards").DEFS[id].family, "VENOM", id)
                t.eq(require("cards").DEFS[id].rarity, "common", id)
                Pool.take(g, id)
                for _ = 2, tier or 1 do Pool.upgrade(g, id) end
            end
            Game.applyUpgrades(g)
            return g
        end
        for _, n in ipairs({ 0, 1, 2, 4 }) do
            local g = with(n)
            t.near(g.stats.poisonChance, 0.1 * n, 1e-9, n .. " cards: the chance")
            t.near(StatBuffs.poisonChance(g), 0.1 * n, 1e-9, n .. " cards: a hit's")
            t.near(g.stats.poisonMul, 1, 1e-9, n .. " cards: no damage")
        end
        t.near(with(2, 3).stats.poisonChance, 0.2, 1e-9, "whatever the tier")
        -- Two: about one hit in five poisons.
        local g = with(2)
        local hits = 0
        for _ = 1, 600 do
            local a = fish(g, 300, 200)
            Traits.onHit(g, a)
            if a.venom then hits = hits + 1 end
        end
        t.ok(hits > 80 and hits < 160, "about 20%: " .. hits .. " of 600")
        -- Ten, 100%: every hit poisons; no cap past it.
        g = with(10)
        t.near(g.stats.poisonChance, 1.0, 1e-9)
        for _ = 1, 100 do
            local a = fish(g, 300, 200)
            Traits.onHit(g, a)
            t.ok(a.venom, "every hit")
        end
        -- Its poison burns as hard as without them.
        local function burnt(n)
            local h = with(n)
            local a = fish(h, 300, 200, 1000)
            a.venom, a.venomStacks, a.venomDps = 99, 2, 1
            h:update(DT, {})
            return 1000 - a.hp
        end
        t.near(burnt(4) / burnt(0), 1, 1e-6, "four: no more poison damage")
        -- And the offers count the chance as a cause of poison.
        t.ok(CardFx.canCause(with(1), "poison", {}), "a common Venom card's chance poisons")
    end,

    ["rare and epic Venom cards give neither"] = function(t)
        local Cards = require("cards")
        local g = H.started(1, "spitfin")
        for _, id in ipairs({ "stonefish_gaze", "jellyfish_halo", "death_bloom", "fevered_hide" }) do
            t.eq(Cards.DEFS[id].family, "VENOM", id)
            t.ok(Cards.DEFS[id].rarity ~= "common", id .. " is not common")
            Pool.take(g, id)
        end
        Game.applyUpgrades(g)
        t.near(g.stats.poisonChance, 0, 1e-9, "no chance")
        t.near(g.stats.poisonMul, 1, 1e-9, "no damage")
        -- (A common card of another family: neither.)
        Pool.take(g, "caustic_spit")
        Game.applyUpgrades(g)
        t.near(g.stats.poisonChance, 0, 1e-9)
    end,

    ["the Glass Medusa's common Venom cards give the damage alone"] = function(t)
        local function medusa(n)
            local g = H.started(1, "glass_medusa")
            H.calm(g)
            g.aliens, g.bullets = {}, {}
            for _, id in ipairs({ "venom_glands", "nettle_burst", "barbed_fins" }) do
                if n > 0 then Pool.take(g, id); n = n - 1 end
            end
            Game.applyUpgrades(g)
            return g
        end
        local m = medusa(3)
        t.near(m.stats.poisonChance, 0, 1e-9, "no chance: her stings poison every fish already")
        t.near(StatBuffs.poisonChance(m), 0, 1e-9)
        t.near(m.stats.poisonMul, 1.3, 1e-9, "+30% poison damage")
        local function burnt(n)
            local g = medusa(n)
            local a = fish(g, 300, 200, 1000)
            a.venom, a.venomStacks, a.venomDps = 99, 2, 1
            g:update(DT, {})
            return 1000 - a.hp
        end
        t.near(burnt(3) / burnt(0), 1.3, 1e-6, "her venom burns 30% harder")
        -- Her sting's bite and its venom, in play.
        local function sting(g)
            g.fireCooldown = 0
            local a = fish(g, g.player.x + g.player.w / 2, g.player.y - 120, 1000)
            for _ = 1, 30 do
                g:update(DT, {})
                if a.stingBitten then break end
            end
            return 1000 - a.hp
        end
        local m0, m3 = medusa(0), medusa(3)
        local d0, d3 = sting(m0), sting(m3)
        t.ok(d0 > 0, "stung")
        t.ok(d3 > d0, "harder with the cards (her glob's own hit the same): " .. d0 .. " -> " .. d3)
    end,

    -- (A run saved mid-way, runsave.lua, keeps its Venomous stacks: they still
    -- count, as Swifter Spit's do; its stats may come from a build without
    -- the cards' chance and damage.)
    ["a run with Venomous stacks from before still loads and plays"] = function(t)
        local RunSave = require("runsave")
        local g = H.started(3, "spitfin")
        g.statBuffs = { venomous = 2 }
        Game.applyUpgrades(g)
        g.stats.poisonChance, g.stats.poisonMul = nil, nil     -- (as an older build's stats were)
        local text = assert(RunSave.snapshot(g, "wave", "old"))
        local b, kind = RunSave.load(text, Game)
        t.ok(b, "loaded")
        Game.resumeCheckpoint(b, kind)
        t.eq(b.statBuffs.venomous, 2, "its stacks kept")
        t.near(StatBuffs.poisonChance(b), 0.4, 1e-9, "and counting: 40%")
        local poisoned = 0
        for _ = 1, 60 do
            local a = fish(b, 300, 200)
            Traits.onHit(b, a)
            if a.venom then poisoned = poisoned + 1 end
        end
        t.ok(poisoned > 5 and poisoned < 45, "its hits poison: " .. poisoned .. " of 60")
        b.player.invulnerable = 99
        H.run(b, 3, {})                                        -- (it plays on: its poison ticks with no cards' stats)
        t.ok(b.mode == "playing" or b.mode == "waveclear" or b.mode == "rescue", "playing: " .. tostring(b.mode))
        t.ok(not StatBuffs.allowed(b, "venomous", SPITFIN, false, 1), "and is offered none without a Venom card")
        Game.applyUpgrades(b)
        t.near(b.stats.poisonMul, 1, 1e-9, "its stats rebuilt at the next pick")
    end,

    -- (W74: retired from the picks; stacks already taken still load and count.)
    ["Quicker Lunge: never offered, but a saved run's stacks load and count"] = function(t)
        local RunSave = require("runsave")
        local g = Game.new({ seed = 5 })
        g:setCreature("harpoon_eel")
        g:keypressed("return")
        local def = Creatures.DEFS.harpoon_eel
        local rng = RNG.new(11)
        for _ = 1, 300 do t.ok(StatBuffs.roll(rng, g, def.provides, def.aura, 1) ~= "lunge", "never offered") end
        local base = g.stats.dashCooldown
        g.statBuffs.lunge = 2
        local snap = assert(RunSave.snapshot(g, "wave", "test"))
        local b = assert(RunSave.load(snap, Game))
        t.eq(b.statBuffs.lunge, 2, "the stacks load")
        Game.applyUpgrades(b)
        t.near(b.stats.dashCooldown, base / 1.2, 1e-9, "and count: dashes regrow 20% sooner")
    end,
}
