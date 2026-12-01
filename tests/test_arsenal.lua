-- Phase 5 (research/items-design.md; the user, 2026-11-29: "we might want
-- more sources of damage"): the 41 items arsenal.lua runs, each doing its job.
local Game = require("game")
local Items = require("items")
local Upgrades = require("upgrades")
local Traits = require("traits")
local Arsenal = require("arsenal")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local Pool = require("pool")
local DT = H.DT

local PHASE5 = {
    "stinging_cells", "electric_organ", "flare_gland", "scalding_wake", "leech_tendrils", "spined_hide",
    "bone_shards", "jellyfish_halo", "anemone", "hatchlings", "pack_hunter", "cuttle_decoy",
    "detonating_roe", "shrapnel_bones", "carrion_lice", "death_bloom", "rending_teeth", "corrosive_bile",
    "shock_reflex", "predators_eye", "wounded_prey", "ambush", "giants_bane", "close_quarters",
    "bloodlust", "momentum", "last_stand", "fat_reserves", "ink_mines", "quill_trail", "slipstream",
    "jaw_volley", "bone_crusher", "leviathans_call", "maelstrom", "hydrothermal_vent", "reef_heart",
    "predator_scent", "siphon", "twin_jaw", "vampire_squid",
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
    ["the 41 items are defined, each with a text for every tier, and offered"] = function(t)
        t.eq(#PHASE5, 41)
        for _, id in ipairs(PHASE5) do
            local def = Items.DEFS[id]
            t.ok(def and def.name, id)
            t.eq(#def.text, 3, id .. ": three tiers")
            t.ok(has(Items.ORDER, id), id .. " is in the pool")
            t.ok(Arsenal.T[id], id .. " is tuned in arsenal.lua")
        end
        t.eq(#Upgrades.ORDER + #Items.ORDER, 118,
            "the pool grows from 63 to 104, 4 keystones (phase 6) make 108, 4 harpoon items 112, 6 lure items 118")
    end,

    -- Auras ------------------------------------------------------------------------
    ["Stinging Cells burn the fish beside you, not the fish far off"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "stinging_cells" })
        local near, far = fish(g, 0, -40), fish(g, 0, -300)
        H.run(g, 1)
        t.near(near.hp, 10 - 1 * g.stats.damage, 0.05, "1 a second")
        t.eq(far.hp, 10)
        end)
    end,

    ["the Electric Organ shocks the 3 nearest fish in range every 2 s"] = function(t)
        local g = run({ "electric_organ" })
        local list = { fish(g, 0, -60), fish(g, 60, -100), fish(g, -60, -150), fish(g, 0, -320) }
        H.run(g, 1.9)
        t.eq(list[1].hp, 10, "not yet")
        H.run(g, 0.2)
        for k = 1, 3 do t.near(list[k].hp, 10 - 1.5 * g.stats.damage, 1e-6, "fish " .. k) end
        t.eq(list[4].hp, 10, "out of range")
    end,

    ["the Flare Gland burns every fish in the water"] = function(t)
        local g = run({ "flare_gland" })
        local a, b = fish(g, -300, -500), fish(g, 300, -100)
        soon(g, "flare_gland")
        g:update(DT, {})
        t.near(a.hp, 10 - g.stats.damage, 1e-6)
        t.near(b.hp, 10 - g.stats.damage, 1e-6)
        t.ok(H.hasEvent(g, "flare"), "a flash to draw")
    end,

    ["Scalding Wake leaves acid where you swim"] = function(t)
        local g = run({ "scalding_wake" })
        H.run(g, 0.6, { moveX = 1 })
        local acid = 0
        for _, p in ipairs(g.trait.pools) do if p.acid and p.r then acid = acid + 1 end end
        t.ok(acid >= 2, "acid pools along the path: " .. acid)
        H.run(g, 0.6)
        local still = #g.trait.pools
        H.run(g, 0.6)
        t.ok(#g.trait.pools <= still, "and none while you stay put")
    end,

    ["Leech Tendrils lash the nearest fish in reach"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "leech_tendrils" })
        local near, far = fish(g, 0, -100), fish(g, 0, -300)
        H.run(g, 0.75)
        t.ok(near.hp < 10, "lashed")
        t.eq(far.hp, 10, "out of reach")
        local g3 = run({ "leech_tendrils" }, 3)
        local a, b = fish(g3, 0, -60), fish(g3, 40, -100)
        H.run(g3, 0.6)
        t.ok(a.hp < 10 and b.hp < 10, "two tendrils at III")
        end)
    end,

    ["Spined Hide: a cracked layer throws spines"] = function(t)
        local g = run({ "spined_hide" })
        g.shields, g.player.invulnerable = 2, 0
        H.shootPlayer(g)
        g:update(DT, {})
        g:update(DT, {})
        t.eq(g.shields, 1, "a layer cracked")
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

    ["Hatchlings hatch at the wave's start and hunt fish"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "hatchlings" })
        t.eq(#g.arsenal.hatch, 2, "two at I")
        local a = fish(g, 0, -150, 100)
        H.run(g, 2)
        t.ok(a.hp < 100, "bitten")
        end)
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

    ["a Cuttle Decoy bursts where the dash began, stunning fish"] = function(t)
        local g = run({ "cuttle_decoy" })
        local a = fish(g, 0, -40)
        g:update(DT, { moveX = 1, dash = true })
        H.run(g, 0.9)
        t.ok(a.hp < 10, "hurt")
        t.ok((a.para or 0) > 0, "stunned")
    end,

    -- On kill ----------------------------------------------------------------------
    ["Detonating Roe bursts after a kill"] = function(t)
        local was = Arsenal.T.detonating_roe.chance
        Arsenal.T.detonating_roe.chance = { 1, 1, 1 }
        local ok, err = pcall(function()
            local g = run({ "detonating_roe" })
            local a, b = fish(g, 0, -120), fish(g, 0, -120)
            killWithGlob(g, a)
            b.cx, b.cy = a.cx + 40, a.cy
            b.x, b.y = b.cx - b.w / 2, b.cy - b.h / 2
            H.run(g, 0.6)
            t.ok(b.hp < 10, "the roe burst")
        end)
        Arsenal.T.detonating_roe.chance = was
        assert(ok, err)
    end,

    ["Shrapnel Bones: kills throw bone splinters"] = function(t)
        local g = run({ "shrapnel_bones" })
        killWithGlob(g, fish(g, 0, -120))
        g:update(DT, {})
        t.eq(count(g, "player", "shrapnel"), 3)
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

    ["Siphon: every 25 kills regrows a layer"] = function(t)
        local g = run({ "siphon" })
        g.shields = g.stats.shieldMax - 1
        g.arsenal.kills = 24
        killWithGlob(g, fish(g, 0, -120))
        t.eq(g.shields, g.stats.shieldMax)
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
        t.near(mul("corrosive_bile", function(a) a.venom = 1 end), Arsenal.T.corrosive_bile.mul[1], 1e-9, "Corrosive Bile")
        t.near(mul("corrosive_bile"), 1, 1e-9, "not on a clean fish")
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

    ["Close Quarters: fish near you take more"] = function(t)
        local g = run({ "close_quarters" })
        t.near(Traits.hitMul(g, fish(g, 0, -100)), Arsenal.T.close_quarters.mul[1], 1e-9)
        t.near(Traits.hitMul(g, fish(g, 0, -300)), 1, 1e-9)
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

    ["Rending Teeth: a hit leaves a bleed, three deep at most"] = function(t)
        local g = run({ "rending_teeth" })
        local a = fish(g, 0, -120, 50)
        g.fireCooldown = 0
        for _ = 1, 30 do
            g:update(DT, {})
            if a.bleed then break end
        end
        t.ok(a.bleed, "bleeding")
        for _ = 1, 5 do Arsenal.onHit(g, a) end
        t.eq(a.bleedStacks, 3)
        g.fireCooldown = math.huge
        g.bullets = {}
        local hp = a.hp
        H.run(g, 1)
        t.ok(a.hp < hp, "the bleed takes HP")
    end,

    -- What your state is worth ----------------------------------------------------
    ["Bloodlust, Momentum, Last Stand and Fat Reserves raise your attacks"] = function(t)
        local g = run({ "bloodlust" })
        local base = Traits.damageMul(g)
        g.chain = 5
        t.near(Traits.damageMul(g) / base, 1 + 5 * Arsenal.T.bloodlust.per[1], 1e-9, "Bloodlust: a little a kill")
        g.chain = 100
        t.near(Traits.damageMul(g) / base, 1 + Arsenal.T.bloodlust.cap[1], 1e-9, "up to its cap")

        local m = run({ "momentum" })
        H.run(m, 0.1)
        local still = Traits.damageMul(m)
        m:update(DT, { moveX = 1 })                -- a tick measures the last tick's swim
        m:update(DT, { moveX = 1 })
        t.near(Traits.damageMul(m) / still, Arsenal.T.momentum.mul[1], 1e-9, "Momentum: while you swim")

        local l = run({ "last_stand" })
        local whole, tempo = Traits.damageMul(l), Traits.tempo(l)
        l.shields = 0
        t.near(Traits.damageMul(l) / whole, Arsenal.T.last_stand.mul[1], 1e-9, "Last Stand")
        t.near(Traits.tempo(l) / tempo, 1.2, 1e-9, "and tempo")

        local f = run({ "fat_reserves" })
        local one = Traits.damageMul(f)
        f.level = (f.level or 1) + 5
        t.near(Traits.damageMul(f) / one, 1 + 5 * Arsenal.T.fat_reserves.per[1], 1e-9, "Fat Reserves: a little a level")
    end,

    -- Dash and Jaw ------------------------------------------------------------------
    -- (Both are Fins cards: one Fins slot holds one, body.lua; each alone.)
    ["a dash lays Ink Mines and a Quill Trail"] = function(t)
        local g = run({ "ink_mines" })
        g:update(DT, { moveX = 1, dash = true })
        t.eq(#g.arsenal.mines, 1, "a mine where it began")
        local q = run({ "quill_trail" })
        q:update(DT, { moveX = 1, dash = true })
        H.run(q, 0.3)
        t.eq(#q.arsenal.quills, 4, "quills along it")
        local g2 = run({ "ink_mines" }, 2)
        g2:update(DT, { moveX = 1, dash = true })
        H.run(g2, 0.3)
        t.eq(#g2.arsenal.mines, 2, "and one where it ended at II")
        local a = fish(g2, 0, 0)
        a.cx = g2.arsenal.mines[1].x
        H.run(g2, 0.1)
        t.ok(a.hp < 10, "a mine bursts when a fish comes near")
    end,

    ["Slipstream: after a dash, the next 3 attacks hit harder and pierce"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "slipstream" })
        local before = Traits.damageMul(g)
        g:update(DT, { moveX = 1, dash = true })
        t.eq(g.arsenal.slip, 3)
        t.near(Traits.damageMul(g) / before, 1.5, 0.35, "harder")
        t.eq(Traits.extraPierce(g), 1, "pierces")
        g.fireCooldown = 0
        g:update(DT, {})
        t.eq(g.arsenal.slip, 2, "an attack spends one")
        g.fireCooldown = math.huge
        H.run(g, 2.1)
        t.eq(g.arsenal.slip, 0, "and the rest lapse after 2 s")
        t.eq(Traits.extraPierce(g), 0)
        end)
    end,

    -- (Both are Maw cards now, body.lua: each in its own run.)
    ["Jaw Volley rings out globs with the Jaw; Bone Crusher leaves crushed bone"] = function(t)
        -- (The old cards: their code stays until phase D11.)
        H.withOld(function()
        local g = run({ "jaw_volley" }, 1, "moray")
        fish(g, 0, -150, 100)
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        H.run(g, 0.05)
        t.ok(count(g, "player") >= 12, "12 globs: " .. count(g, "player"))
        g = run({ "bone_crusher" }, 1, "moray")
        fish(g, 0, -150, 100)
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        local crushed = false
        for _ = 1, 180 do                            -- the Jaw travels, then strikes
            g:update(DT, {})
            for _, p in ipairs(g.trait.pools) do crushed = crushed or p.crush end
            if crushed then break end
        end
        t.ok(crushed, "a cloud of crushed bone")
        end)
    end,

    ["Second Bite widens the Jaw"] = function(t)
        local plain = run({})
        local g = run({ "twin_jaw" })
        t.near(g.stats.jawRadius / plain.stats.jawRadius, 1.25, 1e-9)
    end,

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

    -- Every creature, random builds of the 41, real waves, random play: no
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
                    g.shields, g.bombCharges = 9, 3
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
        -- And all 41 at once, at III: as negative cards, which take no slot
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
        t.ok(ok, "all 41: " .. tostring(err))
    end,
}
