-- Phase 5 (research/items-design.md; the user, 2026-11-29: "we might want
-- more sources of damage"): the 41 items arsenal.lua runs, each doing its job.
local Game = require("game")
local Traits = require("traits")
local Arsenal = require("arsenal")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local Pool = require("pool")
local function tiers(id)                -- (a card's texts in lang/en.lua: "card.<id>.text.<tier>")
    local n = 0
    while require("lang").has("card." .. id .. ".text." .. (n + 1)) do n = n + 1 end
    return n
end
local DT = H.DT

-- The cards arsenal.lua tunes (phase 5's; the rest of phase 5 retired with
-- the old card set at phase D11).
local PHASE5 = {
    "stinging_cells", "flare_gland", "leech_tendrils", "spined_hide",
    "bone_shards", "jellyfish_halo", "anemone", "hatchlings", "pack_hunter",
    "shrapnel_bones", "carrion_lice", "death_bloom", "rending_teeth",
    "shock_reflex", "predators_eye", "wounded_prey", "ambush", "giants_bane",
    "last_stand", "quill_trail", "slipstream",
    "bone_crusher", "leviathans_call", "maelstrom", "hydrothermal_vent", "reef_heart",
    "predator_scent", "vampire_squid",
}

-- A started run holding items (each at tier, default I), then a quiet,
-- empty scene; the creature spits only when a test says so.
local function run(items, tier, creature)
    local g = Game.new({ seed = 7, creature = creature })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do
        H.give(g, id)
        for _ = 2, tier or 1 do H.upgrade(g, id) end
    end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(DT, {})                                  -- the arsenal's state exists
    return g
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A still fish centred dx, dy from the creature.
local function fish(g, dx, dy, hp)
    local x, y = center(g)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x + dx, cy = y + dy, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function shotAt(g, dx, dy)
    local x, y = center(g)
    local b = { x = x + dx - 4, y = y + dy - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
    g.bullets[#g.bullets + 1] = b
    return b
end

local function has(list, item)
    for _, v in ipairs(list) do if v == item then return true end end
    return false
end

local function count(g, owner, field)
    local n = 0
    for _, b in ipairs(g.bullets) do
        if b.owner == owner and (not field or b[field]) then n = n + 1 end
    end
    return n
end

-- A timed item fires on the next tick.
local function soon(g, id) g.arsenal.timers[id] = DT / 2 end

-- Kill fish a with one glob from the maw (the real kill path).
local function killWithGlob(g, a)
    local x = center(g)
    a.cx, a.hp = x, 1e-3
    a.x = a.cx - a.w / 2
    g.fireCooldown = 0
    g:update(DT, {})
    g.fireCooldown = math.huge
    for _ = 1, 60 do
        if a.dead then break end
        g:update(DT, {})
    end
    assert(a.dead, "the glob killed the fish")
end

local function runCounting(g, seconds, kind, input)
    local n = 0
    for _ = 1, math.floor(seconds / DT + 0.5) do
        g:update(DT, input or {})
        for _, e in ipairs(g.events) do if e.kind == kind then n = n + 1 end end
    end
    return n
end

return {
    ["the arsenal's cards are cards, each with a text for every tier, and offered"] = function(t)
        local Cards = require("cards")
        for _, id in ipairs(PHASE5) do
            local def = Cards.DEFS[id]
            t.ok(def and require("lang").has("card." .. id .. ".name"), id)
            t.eq(tiers(id), 3, id .. ": three tiers")
            t.ok(has(Pool.ORDER, id), id .. " is in the pool")
            t.ok(Arsenal.T[id], id .. " is tuned in arsenal.lua")
        end
        for id in pairs(Arsenal.T) do
            if id ~= "mines" then t.ok(has(PHASE5, id), id .. ": tuned, so listed here") end
        end
    end,

    -- Auras ------------------------------------------------------------------------

    ["the Flare Gland burns every fish in the water"] = function(t)
        local g = run({ "flare_gland" })
        local a, b = fish(g, -300, -500), fish(g, 300, -100)
        soon(g, "flare_gland")
        g:update(DT, {})
        t.near(a.hp, 10 - g.stats.damage, 1e-6)
        t.near(b.hp, 10 - g.stats.damage, 1e-6)
        t.ok(H.hasEvent(g, "flare"), "a flash to draw")
    end,

    ["Spined Hide: a hit on the chitin throws spines"] = function(t)
        local g = run({ "spined_hide" })
        g.player.invulnerable = 0
        H.shootPlayer(g)
        g:update(DT, {})
        g:update(DT, {})
        t.ok(g.chitin < g.stats.chitinMax, "the chitin cracked")
        t.ok(count(g, "player") >= 8, "8 spines: " .. count(g, "player"))
    end,

    -- Orbiters -------------------------------------------------------------------
    ["Bone Shards circle close, cutting fish and eating shots"] = function(t)
        local g = run({ "bone_shards" })
        local a = fish(g, 42, 0)
        shotAt(g, -42, 0)
        H.run(g, 1.3)
        t.ok(a.hp < 10, "cut")
        t.eq(count(g, "alien"), 0, "the shot is gone")
        t.eq(#g.arsenal.orbit, 2, "two shards at I")
    end,

    ["the Jellyfish Halo poisons what it touches"] = function(t)
        local g = run({ "jellyfish_halo" })
        local a = fish(g, 0, -110)
        H.run(g, 3)
        t.ok(a.venom or a.hp < 10, "stung")
    end,

    -- Allies ---------------------------------------------------------------------
    ["an Anemone Seed plants an anemone that stings the fish around it"] = function(t)
        local g = run({ "anemone" })
        soon(g, "anemone")
        g:update(DT, {})
        t.eq(#g.arsenal.anemones, 1, "planted")
        local a = fish(g, 50, 0)
        H.run(g, 0.6)
        t.ok(a.hp < 10, "stung")
    end,

    ["the Pack Hunter's shadow lunges at a fish"] = function(t)
        local g = run({ "pack_hunter" })
        local a = fish(g, 0, -200)
        soon(g, "pack_hunter")
        g:update(DT, {})
        t.near(a.hp, 10 - 2 * g.stats.damage, 1e-6)
        -- Its own event, with the target: "shadow" is the leviathan's, which has
        -- none (sharing it crashed the arcs drawing, playtest 2026-11-30).
        local found = false
        for _, e in ipairs(g.events) do
            t.ok(e.kind ~= "shadow", "the leviathan's event name")
            if e.kind == "packshadow" then found = e.tx ~= nil and e.ty ~= nil end
        end
        t.ok(found, "a packshadow event with its target")
    end,

    ["Shrapnel Bones: kills throw bone splinters"] = function(t)
        local g = run({ "shrapnel_bones" })
        killWithGlob(g, fish(g, 0, -120))
        g:update(DT, {})
        t.eq(count(g, "player", "shrapnel"), 3)
    end,

    -- The owner's pick, 2026-12-01 (a run that snowballed).
    ["Shrapnel Bones: a kill a splinter made throws none"] = function(t)
        local g = run({ "shrapnel_bones" })
        local a = fish(g, 0, -120)
        a.hp = 1e-3
        g.bullets = { { x = a.cx - 4, y = a.cy - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0,
            damage = 1, shrapnel = true, plain = true, src = "shrapnel_bones" } }      -- (as Arsenal makes them)
        g.fireCooldown = math.huge
        g:update(DT, {})
        t.ok(a.dead, "the splinter killed it")
        g:update(DT, {})
        t.eq(count(g, "player", "shrapnel"), 0, "no splinters from it")
    end,

    -- The owner's pick, 2026-12-01: "secondary hits stay plain".
    ["a plain glob (a splinter) pierces nothing and carries none of the spit's cards"] = function(t)
        local g = run({ "rebound" })
        g.stats.globPierce = 3
        local api = Traits.api()
        local spit = api.addGlob(g, 300, 300, 0, -1, "basic", 1)
        local splinter = api.addGlob(g, 300, 300, 0, -1, "spread", 0.4, true)
        t.ok(spit.pierce > 0 and spit.mods, "the spit pierces and carries its cards")
        t.eq(splinter.pierce, 0, "the splinter pierces nothing")
        t.eq(splinter.mods, nil, "and carries none of them")
        t.ok(splinter.plain)
    end,

    ["a kill by secondary damage (a splash, an arc, a pool) throws no splinters; a kill by your attack does"] = function(t)
        local g = run({ "shrapnel_bones" })
        local api = Traits.api()
        local a = fish(g, 0, -120, 1)
        g.plain = true                                  -- (as while a hit's effects resolve)
        api.damageFish(g, a, 5)
        g.plain = nil
        t.ok(a.dead, "the splash killed it")
        t.eq(#g.arsenal.shrapnel, 0, "no splinters")
        local b = fish(g, 60, -120, 1)
        api.damageFish(g, b, 5)
        t.ok(b.dead)
        t.eq(#g.arsenal.shrapnel, 1, "your own kill throws them")
        -- a pool's kill, in the sweep
        local c = fish(g, 120, -120, 1)
        c.plainHit, c.hp = true, -1
        g:update(DT, {})
        t.ok(c.dead)
        t.eq(#g.arsenal.shrapnel, 0, "the queue fired the earlier ones; none from the pool's kill")
        t.eq(count(g, "player", "shrapnel"), 3, "only the own kill's three in the water")
    end,

    ["secondary damage sets off no bleed (Rending Teeth)"] = function(t)
        local g = run({ "rending_teeth" })
        local api = Traits.api()
        local a = fish(g, 0, -120, 50)
        g.plain = true
        api.damageFish(g, a, 1)
        g.plain = nil
        t.eq(a.bleed, nil, "a splash does not bleed it")
        api.damageFish(g, a, 1)
        t.ok(a.bleed, "your hit does")
    end,

    ["Carrion Lice crawl from a kill to bite the nearest fish"] = function(t)
        local g = run({ "carrion_lice" })
        local other = fish(g, 150, -200, 100)
        killWithGlob(g, fish(g, 0, -120))
        t.ok(#g.arsenal.lice >= 1, "lice")
        H.run(g, 2)
        t.ok(other.hp < 100, "bitten")
    end,

    -- The user's playtest notes (2026-11-29): lice were too strong for
    -- chaining kills. A kill the lice make releases no more lice, and does
    -- not carry the kill chain (it still counts as the run's kill).
    ["lice kills breed no lice and do not carry the kill chain"] = function(t)
        local g = run({ "carrion_lice" })
        local victim = fish(g, 60, -200, 1)
        killWithGlob(g, fish(g, 0, -120))
        local lice = #g.arsenal.lice
        t.ok(lice >= 1, "a kill releases lice")
        local chain, kills = g.chain, g.run.kills
        for _ = 1, math.ceil(3 / DT) do
            g:update(DT, {})
            if victim.dead then break end
        end
        t.ok(victim.dead, "the lice killed it")
        t.eq(g.run.kills, kills + 1, "the run's kill")
        t.eq(g.chain, chain, "the chain did not grow")
        t.ok(#g.arsenal.lice <= lice, "no new lice from their own kill")
    end,

    ["Death Bloom: an elite bursts when it dies"] = function(t)
        local g = run({ "death_bloom" })
        local elite = fish(g, 0, -120)
        elite.elite = "frenzied"
        local nearby = fish(g, 70, -120)
        killWithGlob(g, elite)
        g:update(DT, {})
        t.ok(nearby.hp < 10, "the bloom hurt its neighbour")
    end,

    -- (The lab, 2026-12-01: its bursts chained through a school, each big
    -- fish killed bursting again. A burst's kill is plain: no more bursts.)
    ["Death Bloom: an elite its burst kills does not burst again"] = function(t)
        local g = run({ "death_bloom" })
        local a = fish(g, 0, -120)
        a.elite = "frenzied"
        local b = fish(g, 80, -120)
        b.elite, b.hp = "frenzied", 0.01                   -- (the first burst kills it)
        local c = fish(g, 170, -120)                       -- (only b's burst would reach it)
        local hc = c.hp
        killWithGlob(g, a)
        for _ = 1, 4 do g:update(DT, {}) end
        t.ok(b.dead, "the burst killed the second elite")
        t.eq(c.hp, hc, "which did not burst in turn")
    end,

    ["Blood Scent: a kill deep in a chain hurts the fish beside it"] = function(t)
        local function hurt(chain)
            local g = run({ "predator_scent" })
            local nearby = fish(g, 45, -120)
            g.chain, g.chainTimer = chain, 5
            killWithGlob(g, fish(g, 0, -120))
            g:update(DT, {})
            return nearby.hp < 10
        end
        t.ok(hurt(5), "at a chain of 5")
        t.ok(not hurt(0), "not at the start of one")
    end,

    -- What a hit is worth ----------------------------------------------------------
    ["a hit is worth more on poisoned, frozen, wounded and big fish"] = function(t)
        local function mul(id, set)
            local g = run({ id })
            local a = fish(g, 0, -300)
            a.maxHp = 10
            if set then set(a) end
            return Traits.hitMul(g, a)
        end
        t.near(mul("shock_reflex", function(a) a.para = 1 end), Arsenal.T.shock_reflex.mul[1], 1e-9, "Shock Reflex")
        t.near(mul("shock_reflex"), 1, 1e-9)
        t.near(mul("wounded_prey", function(a) a.hp = 4 end), Arsenal.T.wounded_prey.mul[1], 1e-9, "Wounded Prey")
        -- Below 3/4 health since the balance pass (it was below half).
        t.near(mul("wounded_prey", function(a) a.hp = 7 end), Arsenal.T.wounded_prey.mul[1], 1e-9, "a fish at 70% is wounded now")
        t.near(mul("wounded_prey", function(a) a.hp = 8 end), 1, 1e-9, "one at 80% is not")
        t.near(mul("giants_bane", function(a) a.elite = "armoured" end), Arsenal.T.giants_bane.mul[1], 1e-9, "Giant's Bane")
        t.near(mul("giants_bane", function(a) a.maxHp, a.hp = 1, 1 end), 1, 1e-9, "not on a small fish")
        t.near(Traits.bossHitMul(run({ "giants_bane" })), Arsenal.T.giants_bane.mul[1], 1e-9, "and on bosses")
    end,

    ["Ambush strengthens only the first hit on each fish"] = function(t)
        local g = run({ "ambush" })
        local a = fish(g, 0, -300)
        t.near(Traits.hitMul(g, a), Arsenal.T.ambush.mul[1], 1e-9)
        t.near(Traits.hitMul(g, a), 1, 1e-9)
    end,

    ["Predator's Eye: about 1 hit in 10 crits for triple"] = function(t)
        local g = run({ "predators_eye" })
        local a = fish(g, 0, -300)
        local crits = 0
        for _ = 1, 4000 do
            local m = Traits.hitMul(g, a)
            if m > 1 then crits = crits + 1; t.near(m, 3, 1e-9) end
        end
        t.near(crits / 4000, 0.1, 0.02)
    end,

    ["Rending Teeth: a hit leaves a bleed, eight deep at most (poison's cap, W86)"] = function(t)
        local g = run({ "rending_teeth" })
        local a = fish(g, 0, -120, 50)
        g.fireCooldown = 0
        for _ = 1, 30 do
            g:update(DT, {})
            if a.bleed then break end
        end
        t.ok(a.bleed, "bleeding")
        for _ = 1, 12 do Arsenal.onHit(g, a) end
        t.eq(a.bleedStacks, Arsenal.BLEED_STACKS)
        t.eq(Arsenal.BLEED_STACKS, 8)
        g.fireCooldown = math.huge
        g.bullets = {}
        local hp = a.hp
        H.run(g, 1)
        t.ok(a.hp < hp, "the bleed takes HP")
    end,

    -- What your state is worth ----------------------------------------------------
    ["Last Stand raises your attacks at a quarter health or below"] = function(t)
        local l = run({ "last_stand" })
        local whole, tempo = Traits.damageMul(l), Traits.tempo(l)
        l.chitin = 0
        t.near(Traits.damageMul(l), whole, 1e-9, "no chitin alone is not enough")
        l.hp = l.stats.hpMax / 2
        t.near(Traits.damageMul(l), whole, 1e-9, "half health is not enough")
        l.hp = l.stats.hpMax / 4
        t.near(Traits.damageMul(l) / whole, Arsenal.T.last_stand.mul[1], 1e-9, "Last Stand")
        t.near(Traits.tempo(l) / tempo, 1.2, 1e-9, "and tempo")
    end,

    -- Dash and Jaw ------------------------------------------------------------------
    -- (Both are Fins cards: one Fins slot holds one, body.lua; each alone.)
    ["a dash lays a Quill Trail"] = function(t)
        local q = run({ "quill_trail" })
        q:update(DT, { moveX = 1, dash = true })
        H.run(q, 0.3)
        t.eq(#q.arsenal.quills, 4, "quills along it")
    end,


    -- (Both are Maw cards now, body.lua: each in its own run.)

    -- The timed epics, and the rest -------------------------------------------------
    ["Leviathan's Call bites the column above you"] = function(t)
        local g = run({ "leviathans_call" })
        local above, aside = fish(g, 0, -400, 20), fish(g, 250, -400, 20)
        soon(g, "leviathans_call")
        g:update(DT, {})
        t.near(above.hp, 20 - Arsenal.T.leviathans_call.dmg * g.stats.damage, 1e-6)
        t.eq(aside.hp, 20)
    end,

    ["the Maelstrom pulls the thickest school in and grinds it"] = function(t)
        local g = run({ "maelstrom" })
        local a, b = fish(g, -200, -300), fish(g, -170, -300)
        local lone = fish(g, 250, -150)
        soon(g, "maelstrom")
        g:update(DT, {})
        t.eq(#g.arsenal.maelstroms, 1)
        H.run(g, 1)
        t.ok(a.hp < 10 and b.hp < 10, "ground")
        t.eq(lone.hp, 10)
    end,

    ["the Hydrothermal Vent burns a column under the nearest fish"] = function(t)
        local g = run({ "hydrothermal_vent" })
        local a = fish(g, 100, -200)
        soon(g, "hydrothermal_vent")
        H.run(g, 0.5)
        t.ok(a.hp < 10)
    end,

    ["Reef Heart pulses: hurts the fish and wipes the shots near you"] = function(t)
        local g = run({ "reef_heart" })
        local near, far = fish(g, 0, -120), fish(g, 0, -400)
        shotAt(g, 80, 0)
        soon(g, "reef_heart")
        g:update(DT, {})
        t.ok(near.hp < 10)
        t.eq(far.hp, 10)
        t.eq(count(g, "alien"), 0)
    end,

    ["the Vampire Squid cloaks you and poisons the fish around you"] = function(t)
        local g = run({ "vampire_squid" })
        g.player.invulnerable = 0
        local near, far = fish(g, 0, -80), fish(g, 0, -400)
        soon(g, "vampire_squid")
        g:update(DT, {})
        t.ok(g.player.invulnerable > 1.9, "untouchable")
        t.ok(near.venom, "poisoned")
        t.ok(not far.venom)
    end,

    -- Every creature, random builds of these cards, real waves, random play: no
    -- combination may error.
    ["fuzz: random phase 5 builds on every creature play without error"] = function(t)
        local Creatures = require("creatures")
        local r = RNG.new(55)
        for _, id in ipairs(Creatures.ORDER) do
            for seed = 1, 2 do
                local g = Game.new({ seed = seed * 17, creature = id })
                g:keypressed("return")
                local ok, err = pcall(function()
                    for _ = 1, 10 do
                        local item = PHASE5[r:random(#PHASE5)]
                        if not (g.items and g.items[item]) then
                            H.give(g, item)
                            -- (A card that replaced a slot's card may have come at III.)
                            for _ = 2, r:random(1, 3) do
                                if Pool.held(g, item) and Pool.tier(g, item) < 3 then H.upgrade(g, item) end
                            end
                        end
                    end
                    g.spare, g.bombCharges = 9, 3
                    for step = 1, 8 * 120 do
                        g.player.invulnerable = 1
                        local input = { moveX = r:random(-1, 1), moveY = r:random(-1, 1),
                            dash = (step % 50 == 0), bomb = (step % 400 == 0) }
                        g:update(DT, input)
                        if g.mode == "draft" then g:draftPick(1) end
                        if g.mode == "tide" then g:chooseTide(1) end
                        if g.mode ~= "playing" and g.mode ~= "waveclear" and g.mode ~= "draft" then break end
                    end
                end)
                t.ok(ok, id .. " seed " .. seed .. ": " .. tostring(err))
            end
        end
        -- And all of them at once, at III: as negative cards, which take no slot
        -- (body.lua), so every one is grown together.
        local g = Game.new({ seed = 3, creature = "spitfin" })
        g:keypressed("return")
        local ok, err = pcall(function()
            for _, item in ipairs(PHASE5) do
                g.mode, g.levelsBanked, g.bossPickDue = "draft", 1, false
                g.draft = { kind = "item", offers = { item }, variants = { "negative" }, tiers = { 3 } }
                g.wave = g.wave - 1
                g:draftPick(1)
                H.calmTide(g)
                assert(Pool.tier(g, item) == 3, item .. " at III")
            end
            for step = 1, 10 * 120 do
                g.player.invulnerable = 1
                g:update(DT, { moveX = (step % 240 < 120) and 1 or -1, dash = (step % 60 == 0), bomb = (step % 300 == 0) })
                if g.mode == "draft" then g:draftPick(1) end
                if g.mode == "tide" then g:chooseTide(1) end
            end
        end)
        t.ok(ok, "all at once: " .. tostring(err))
    end,
}
