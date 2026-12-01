-- The pool expansion's batch 1 (research/build-design.md): what each new
-- mutation and trophy does, its evolutions, the shared creature mechanics
-- and the tag-weighted offers.
local Game = require("game")
local Traits = require("traits")
local Upgrades = require("upgrades")
local Items = require("items")
local Pool = require("pool")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A started run on a creature, with cards given, then a quiet scene.
local function run(creature, mutations, items)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for id, n in pairs(mutations or {}) do H.give(g, id, n) end
    for _, id in ipairs(items or {}) do H.giveItem(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A glob sitting on a fish (with the run's damage at this moment).
local function hit(g, a)
    g.bullets[#g.bullets + 1] = { x = a.cx - 2, y = a.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0,
        damage = g.stats.damage * Traits.damageMul(g) }
    g:update(DT, {})
end

local function dash(g, dx)
    g:update(DT, { moveX = dx or 0, moveY = (dx and 0) or -1, dash = true })
    H.run(g, Game.DASH_TIME + DT, {})
end

return {
    ["every new card is defined, tagged and listed"] = function(t)
        local tags = {}
        for _, tag in ipairs(Upgrades.TAGS) do tags[tag] = true end
        for _, id in ipairs(Upgrades.ORDER) do
            local d = Upgrades.DEFS[id]
            t.ok(d.tags and #d.tags >= 1, id .. " has tags")
            for _, tag in ipairs(d.tags) do t.ok(tags[tag], id .. ": unknown tag " .. tag) end
        end
        for _, id in ipairs(Items.ORDER) do
            local d = Items.DEFS[id]
            t.ok(d and d.name and d.text, id .. " defined")
            t.ok(d.tags and #d.tags >= 1, id .. " has tags")
            for _, tag in ipairs(d.tags) do t.ok(tags[tag], id .. ": unknown tag " .. tag) end
        end
        t.eq(#Items.ORDER, 101, "25 former trophies, 16 from phase 2, 5 shot types, 41 from phase 5, 4 keystones, 4 harpoon and 6 lure items")
    end,

    -- Shared creature mechanics ------------------------------------------------
    ["Venom Glands: any creature's hits poison"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { venom_glands = true })
        local a = fish(g, 300, 200)
        hit(g, a)
        t.ok(a.venom, "a glob poisons")
        local e = run("harpoon_eel", { venom_glands = true })
        local x, y = center(e)
        local b = fish(e, x, y - e.stats.dashDistance - 60, 50)   -- past the dash, inside the burst
        e.player.dashSafe = 0
        dash(e)                                      -- the Eel's burst at the dash's end
        t.ok(b.venom, "the Eel's dash burst poisons")
        t.near(g.sting.dpsMul, 2, 1e-9, "at double strength")
        end)
    end,

    ["Lantern Bulb: lures for any creature"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        t.eq(run("spitfin", { lantern_bulb = true }).stats.lureCount, 2, "two lures")
        t.eq(run("anglerfish", { lantern_bulb = true }).stats.lureCount, 2, "the Anglerfish too, beside its aura")
        local g = run("harpoon_eel", { lantern_bulb = true })
        t.near(g.stats.lureDamage, Stats.BASE.lureDamage + 0.5, 1e-9, "biting 0.5 harder")
        end)
    end,

    ["Pearl Gullet and Burst Bladder grant the Deepshell's and the Eel's mechanics"] = function(t)
        t.ok(run("spitfin", {}, { "pearl_gullet" }).absorbs, "shells for the Spitfin")
        t.ok(run("spitfin", {}, { "burst_bladder" }).dashBurst, "bursts for the Spitfin")
        t.ok(not run("spitfin").dashBurst)
    end,

    ["Numbing Barbs and Maddening Toxin add to the sting"] = function(t)
        local g = run("spitfin", {}, { "numbing_barbs" })
        t.near(g.sting.para, Traits.NUMB_CHANCE[1], 1e-9)
        local m = run("spitfin", { venom_glands = true }, { "maddening_toxin" })
        t.eq(m.sting.frenzyAt, Traits.MADDEN_AT[1])
    end,

    -- Mutations ----------------------------------------------------------------
    ["Razor Fins: a longer bite that refunds the dash"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { razor_fins = true })
        t.eq(g.stats.biteReach, Stats.BASE.biteReach + 15, "15 px further")
        g.dashRegen = { 0.8, 0.5 }                     -- two spent charges regrowing
        Traits.onBite(g, { cx = 0, cy = 0 })
        t.near(g.dashCooldown, 0.5 - g.stats.dashCooldown * 0.3, 1e-9, "30% of a dash back")
        t.near(g.dashRegen[2], 0.5 - g.stats.dashCooldown * 0.3, 1e-9, "on the charge nearest done")
        t.near(g.dashRegen[1], 0.8, 1e-9, "the other keeps its time")
        end)
    end,

    ["Feeding Frenzy: eating quickens the tempo, then it fades"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { feeding_frenzy = true })
        Traits.onEat(g, 2)
        t.near(Traits.tempo(g), 1.08, 1e-9)
        Traits.onEat(g, 10)
        t.near(Traits.tempo(g), 1 + Traits.HUNGER_CAP * 3, 1e-9, "capped at +36%")
        H.run(g, Traits.HUNGER_TIME + 0.05)
        t.near(Traits.tempo(g), 1, 1e-9)
        end)
    end,

    ["Adrenal Core: the Jaw grows faster, and from meat"] = function(t)
        local g = run("moray", { adrenal_core = true })      -- the Jaw is the Moray's
        t.near(g.stats.bombKills, run("moray").stats.bombKills * 0.88 ^ 3, 1e-9, "32% sooner")
        g.bombCharge = 0
        Traits.onEat(g, 10)
        t.near(g.bombCharge, 0.3, 1e-9, "3% of a charge per meat")
    end,

    ["Rupture Cysts: a kill ruptures next tick and hurts fish nearby"] = function(t)
        local keep = Traits.RUPTURE_CHANCE
        Traits.RUPTURE_CHANCE = 1
        local g = run("spitfin", { rupture_cysts = true })
        local a = fish(g, 300, 200, 1)
        local b = fish(g, 340, 200, 10)
        hit(g, a)
        t.ok(a.dead)
        g:update(DT, {})
        t.ok(b.hp < 10, "the rupture hurt its neighbour")
        Traits.RUPTURE_CHANCE = keep
    end,

    ["Plated Hide: damage grows with chitin held"] = function(t)
        local g = run("spitfin", { plated_hide = true })
        g.shields = 3
        t.near(Traits.damageMul(g), 1 + Traits.PLATED_PER_LAYER * 3 * 3, 1e-9, "a little a layer")
        g.shields = 0
        t.near(Traits.damageMul(g), 1, 1e-9)
    end,

    ["Exposed Nerve: harder hits, and no less safety"] = function(t)
        local g = run("spitfin", { exposed_nerve = true })
        t.near(g.stats.damage, Stats.BASE.damage * 1.2, 1e-9, "+20%")
        t.near(g.stats.invulnTime, Stats.BASE.invulnTime, 1e-9, "the same safety")
    end,

    -- Trophies -------------------------------------------------------------------
    ["Heart of the Eaten: a bite kill strengthens the next 5 attacks"] = function(t)
        local g = run("spitfin", {}, { "heart_of_the_eaten" })
        Traits.onBite(g, { cx = 0, cy = 0 })
        t.near(Traits.damageMul(g), Traits.HEART_MUL, 1e-9)
        for _ = 1, 5 do Traits.spent(g) end
        t.eq(Traits.damageMul(g), 1)
    end,

    ["Leech Barb: 40 meat regrows a layer, once a wave"] = function(t)
        local g = run("spitfin", {}, { "leech_barb" })
        g.shields = 0
        Traits.onEat(g, 39)
        t.eq(g.shields, 0)
        Traits.onEat(g, 1)
        t.eq(g.shields, 1)
        g.shields = 0
        Traits.onEat(g, 80)
        t.eq(g.shields, 0, "once a wave")
        Traits.onWaveStart(g)
        Traits.onEat(g, 40)
        t.eq(g.shields, 1)
    end,

    ["Dying Breath: a longer rescue window"] = function(t)
        local g = run("spitfin", {}, { "dying_breath" })
        g.shields, g.bombCharges = 0, 1
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        t.near(g.rescueTimer, Game.RESCUE_WINDOW * 2, 1e-6)
    end,

    ["Eel Coil: chains pierce and quicken"] = function(t)
        local g = run("spitfin", {}, { "eel_coil" })
        g.chain = 5
        t.eq(Traits.extraPierce(g), 1)
        t.near(Traits.tempo(g), 1, 1e-9)
        g.chain = 10
        t.near(Traits.tempo(g), Traits.COIL_RATE, 1e-9)
    end,

    ["Puffer Gland: each dash starts with a ring of globs"] = function(t)
        local g = run("spitfin", {}, { "puffer_gland" })
        g:update(DT, { moveY = -1, dash = true })
        t.ok(H.count(g, "player") >= Traits.PUFFER_GLOBS[1])
    end,

    -- Hollow Bones keeps its lost layer (the user likes that trade); Bitter
    -- Bile's slower spit is gone.
    ["Hollow Bones trades a layer; Bitter Bile no longer does"] = function(t)
        local g = run("spitfin", {}, { "hollow_bones" })
        t.eq(g.stats.shieldMax, Stats.BASE.shieldMax - 1, "Hollow Bones still costs a layer")
        t.near(g.stats.moveSpeed, Stats.BASE.moveSpeed * 1.25, 1e-9)
        local b = run("spitfin", {}, { "bitter_bile" })
        t.near(b.stats.damage, Stats.BASE.damage * 1.2, 1e-9, "Bitter Bile: +20%")
        t.near(b.stats.fireCooldown, Stats.BASE.fireCooldown, 1e-9, "no slower spit")
    end,

    -- Its drain without kills is back (the user's playtest notes,
    -- 2026-11-29), but only while there are fish to kill.
    ["Tapeworm: growth, but a drain without kills"] = function(t)
        local g = run("spitfin", {}, { "tapeworm" })
        t.near(g.stats.meatMult, Stats.BASE.meatMult + 0.6, 1e-9)
        g.xp = 5
        H.run(g, Traits.TAPEWORM_GRACE + 2.05)
        t.eq(g.xp, 3, "two seconds of drain")
        -- A boss fight has no kills to be had: no drain there.
        local b = H.startAtWave(4)
        H.give(b, "tapeworm")
        b.budgetLeft, b.aliens, b.bullets = 0, {}, {}
        b:update(H.DT, {})                              -- the wave ends
        b.waveTimer = 0
        b:update(H.DT, {})                              -- the boss arrives
        t.ok(b.boss, "a boss fight")
        b.player.invulnerable, b.fireCooldown = 999, math.huge
        b.xp = 5
        H.run(b, Traits.TAPEWORM_GRACE + 2.05)
        t.eq(b.xp, 5, "no drain while a boss is up")
    end,

    ["Barracuda Fang: three bites in one dash give it back"] = function(t)
        local g = run("spitfin", {}, { "barracuda_fang" })
        g.dashCharges = 0
        Traits.onDash(g)
        for _ = 1, 3 do Traits.onBite(g, { cx = 0, cy = 0 }) end
        t.eq(g.dashCharges, 1)
    end,

    ["Still Water: holding still hits harder"] = function(t)
        local g = run("spitfin", {}, { "still_water" })
        H.run(g, Traits.STILL_AFTER + 0.05)
        t.near(Traits.damageMul(g), Traits.STILL_DAMAGE[1], 1e-9)
        H.run(g, 0.1, { moveX = 1 })
        t.near(Traits.damageMul(g), 1, 1e-9, "moving ends it")
    end,

    -- (Both are Belly cards now, body.lua: each in its own run.)
    ["Lamprey Mouth and Red Tide: poisoned fish pay and spread it"] = function(t)
        local g = run("spitfin", { venom_glands = true }, { "lamprey_mouth" })
        local a = fish(g, 300, 200, 1)
        a.venom = 2
        hit(g, a)
        t.ok(a.dead)
        local meat = 0
        for _, k in ipairs(g.pickups) do if k.kind == "meat" then meat = meat + 1 end end
        t.eq(meat, 2, "its own meat and Lamprey's")
        local r = run("spitfin", { venom_glands = true }, { "red_tide_vial" })
        local b = fish(r, 300, 200, 1)
        local near = fish(r, 340, 200, 50)
        b.venom = 2
        hit(r, b)
        t.ok(near.venom, "the Red Tide reached its neighbour")
    end,

    ["Serrated Tooth: dash bursts poison"] = function(t)
        local g = run("harpoon_eel", {}, { "serrated_tooth" })
        local x, y = center(g)
        local b = fish(g, x, y - g.stats.dashDistance - 60, 50)   -- past the dash, inside the burst
        dash(g)
        t.ok(b.venom)
    end,

    -- Evolutions -----------------------------------------------------------------
    ["Plague Bloom: poison leaps to clean neighbours"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { venom_glands = true }, { "red_tide_vial" })
        t.ok(Upgrades.evolved(g.upgrades, g.items, "venom_glands"))
        local a = fish(g, 300, 200, 50)
        local b = fish(g, 360, 200, 50)
        a.venom, a.venomDps = 3, 0.01
        H.run(g, Traits.PLAGUE_EVERY + 0.05)
        t.ok(b.venom, "spread")
        end)
    end,

    ["Storm Heart: every 10th kill pulses"] = function(t)
        local g = run("spitfin", { adrenal_core = true }, { "eel_coil" })
        t.ok(Upgrades.evolved(g.upgrades, g.items, "adrenal_core"))
        local x, y = center(g)
        local near = fish(g, x + 60, y, 50)
        for _ = 1, Traits.STORM_EVERY do Traits.onKill(g, { cx = 0, cy = 0 }) end
        g:update(DT, {})                  -- the pulse goes off on the next tick
        t.ok(near.hp < 50, "the pulse hurt it")
        t.ok(H.hasEvent(g, "pulse"))
    end,

-- A crash the balance bot found (2026-11-29, Threat 10): the pulse went
    -- off inside the kill that set it off, mid-way through the loop over the
    -- shots, and wiped shots that loop still meant to visit (the same in the
    -- lures' loop over fish). Like Rupture Cysts' bursts, it now waits for
    -- the next tick.
    ["Storm Heart: a pulse set off mid-loop waits a tick"] = function(t)
        local g = run("spitfin", { adrenal_core = true }, { "eel_coil" })
        local x, y = center(g)
        g.trait.stormKills = Traits.STORM_EVERY - 1
        for k = 1, 6 do
            g.bullets[#g.bullets + 1] = { x = x - 40 + k * 10, y = y - 60, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        end
        local near = fish(g, x + 60, y, 50)
        local target = fish(g, x, y - 240, 1)
        hit(g, target)                     -- its glob is last: the shot loop visits it first
        g:update(DT, {})
        t.ok(near.hp < 50, "the pulse went off")
        local shots = 0
        for _, b in ipairs(g.bullets) do if b.owner == "alien" then shots = shots + 1 end end
        t.eq(shots, 0, "and wiped the shots round you")
    end,

    ["Abyssal Constellation: lures bite twice as hard and eat meat"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { lantern_bulb = true }, { "lure_light" })
        t.ok(Upgrades.evolved(g.upgrades, g.items, "lantern_bulb"))
        t.near(g.stats.lureDamage, (Stats.BASE.lureDamage + 0.5) * 2, 1e-9)
        g.stats.lureSpin = 0
        g:update(DT, {})
        local L = g.lures[1]
        g.pickups = { { kind = "meat", cx = L.x, cy = L.y, vx = 0, vy = 0, t = 0, phase = 0 } }
        local meat = g.meat
        g:update(DT, {})
        t.ok(g.meat > meat, "the lure ate it")
        end)
    end,

    ["Endless Hunger: the frenzy climbs twice as high, and Tapeworm stops draining"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin", { feeding_frenzy = true }, { "tapeworm" })
        t.ok(Upgrades.evolved(g.upgrades, g.items, "feeding_frenzy"))
        g.xp = 5
        H.run(g, Traits.TAPEWORM_GRACE + 2.05)
        t.eq(g.xp, 5, "no drain")
        Traits.onEat(g, 40)
        t.near(Traits.tempo(g), 1 + Traits.HUNGER_CAP * 3 * 2, 1e-9, "capped at +72%, not +36%")
        end)
    end,

    -- Every creature, random builds of the new cards, real waves, random play:
    -- no combination may error, and every run still plays.
    ["fuzz: random builds on every creature play without error"] = function(t)
        local Creatures = require("creatures")
        local newMuts = { "venom_glands", "razor_fins", "feeding_frenzy", "adrenal_core", "rupture_cysts",
            "plated_hide", "exposed_nerve", "lantern_bulb", "spread", "twin_cannons", "pierce" }
        local r = RNG.new(99)
        for _, id in ipairs(Creatures.ORDER) do
            for seed = 1, 2 do
                local g = Game.new({ seed = seed * 13, creature = id })
                g:keypressed("return")
                for _ = 1, 6 do H.give(g, newMuts[r:random(#newMuts)], r:random(1, 5)) end
                for _ = 1, 6 do H.giveItem(g, Items.ORDER[r:random(#Items.ORDER)]) end
                g.shields, g.bombCharges = 9, 3
                local ok, err = pcall(function()
                    for step = 1, 8 * 120 do
                        g.player.invulnerable = 1
                        local input = { moveX = r:random(-1, 1), moveY = r:random(-1, 1),
                            dash = (step % 50 == 0), bomb = (step % 400 == 0) }
                        g:update(DT, input)
                        if g.mode == "draft" then g:draftPick(1) end
                        if g.mode ~= "playing" and g.mode ~= "waveclear" and g.mode ~= "draft" then break end
                    end
                end)
                t.ok(ok, id .. " seed " .. seed .. ": " .. tostring(err))
            end
        end
    end,

    -- Offers ---------------------------------------------------------------------
    ["offers lean toward the tags a run holds"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local held = { VENOM = 2 }
        local function share(h)
            local r, venom, total = RNG.new(5), 0, 0
            for _ = 1, 4000 do
                for _, id in ipairs(Pool.offer(r, { upgrades = {}, items = {} }, 2, { provides = { glob = true }, held = h })) do
                    total = total + 1
                    for _, tag in ipairs(Pool.def(id).tags) do
                        if tag == "VENOM" then venom = venom + 1 end
                    end
                end
            end
            return venom / total
        end
        t.ok(share(held) > share(nil) * 1.1, "VENOM items come up more once VENOM is held")
        end)
    end,

    ["cards that need a mechanic wait until the run has it"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run("spitfin")
        local p = Traits.provides(g, { glob = true }, false)
        t.ok(not p.venom and not p.burst)
        local v = run("spitfin", { venom_glands = true }, { "burst_bladder" })
        local p2 = Traits.provides(v, { glob = true }, false)
        t.ok(p2.venom, "Venom Glands provides venom")
        t.ok(p2.burst, "Burst Bladder provides bursts")
        t.ok(Traits.provides(run("harpoon_eel"), {}, true).burst, "the Eel provides bursts")
        end)
    end,

    -- The user (2026-11-29): an item that pays off against a status waits
    -- until the run can cause that status.
    ["status items wait for a way to cause the status"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local Pool = require("pool")
        local Creatures = require("creatures")
        t.eq(Items.DEFS.corrosive_bile.needs, "venom")
        t.eq(Items.DEFS.shock_reflex.needs, "freeze")
        local function offered(g, provides, id)
            local r = RNG.new(5)
            for _ = 1, 400 do
                for _, o in ipairs(Pool.offer(r, g, 3, { provides = provides })) do
                    if o == id then return true end
                end
            end
            return false
        end
        local g = run("spitfin")
        local p = Traits.provides(g, Creatures.DEFS.spitfin.provides, false)
        t.ok(not p.venom and not p.freeze, "a bare Spitfin can neither poison nor freeze")
        t.ok(not offered(g, p, "corrosive_bile"), "so Corrosive Bile never shows")
        t.ok(not offered(g, p, "shock_reflex"), "nor Shock Reflex")
        local halo = run("spitfin", {}, { "jellyfish_halo" })
        halo.run.bosses = 1                     -- (Corrosive Bile is an Eyes card: open after the first boss)
        local ph = Traits.provides(halo, Creatures.DEFS.spitfin.provides, false)
        t.ok(ph.venom and not ph.freeze, "Jellyfish Halo poisons, it does not freeze")
        t.ok(offered(halo, ph, "corrosive_bile"), "Corrosive Bile opens")
        t.ok(not offered(halo, ph, "shock_reflex"), "Shock Reflex still waits")
        local cold = run("spitfin", {}, { "cold_light" })
        cold.run.bosses = 1                     -- (Shock Reflex is an Eyes card too)
        local pc = Traits.provides(cold, Creatures.DEFS.spitfin.provides, false)
        t.ok(pc.freeze, "Cold Light freezes")
        t.ok(offered(cold, pc, "shock_reflex"), "so Shock Reflex opens")
        local numb = Traits.provides(run("spitfin", {}, { "numbing_barbs" }), Creatures.DEFS.spitfin.provides, false)
        t.ok(numb.venom and numb.freeze, "Numbing Barbs' sting poisons and paralyses")
        local bloom = run("spitfin", {}, { "death_bloom" })
        t.ok(not Traits.provides(bloom, {}, false).venom, "Death Bloom poisons only at III")
        H.upgrade(bloom, "death_bloom"); H.upgrade(bloom, "death_bloom")
        t.ok(Traits.provides(bloom, {}, false).venom, "at III it does")
        local med = Traits.provides(run("glass_medusa"), Creatures.DEFS.glass_medusa.provides, false)
        t.ok(med.venom and med.freeze, "the Glass Medusa's sting does both from the start")
        end)
    end,
}
