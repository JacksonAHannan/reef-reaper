-- Reef Reaper -- the arsenal: phase 5's sources of damage (the user,
-- 2026-11-29: "we might want more sources of damage"; research/items-design.md
-- "Phase 5"). Pure Lua: no LOVE calls.
--
-- Auras, orbiters, allies, on-kill bursts, dash and Jaw effects and the
-- timed epics live here; the multipliers (a hit on a poisoned, frozen,
-- wounded or big fish; a crit; your chain, speed, chitin and level) are
-- Arsenal.hitMul / Arsenal.attackBonus, read by game.lua and traits.lua.
--
-- The rule from Storm Heart's crash holds: Arsenal.tick runs once a tick at
-- top level (from Traits.tick), and anything a kill sets off is queued for
-- the next tick, so nothing removes fish or shots from inside a loop over
-- them. Fish take damage-over-time as HP (resolved after the enemy loop, as
-- venom is); a burst or a bite goes through game.lua's damage by identity.
-- state.arsenal holds what main.lua draws.

local Items = require("items")
local Upgrades = require("upgrades")

local Arsenal = {}
local api

function Arsenal.bind(t)
    api = t
end

-- Tuning by tier ({ I, II, III }) or flat.
Arsenal.T = {
    stinging_cells = { r = { 50, 60, 70 }, dps = { 1, 1.5, 2 } },
    electric_organ = { every = { 2, 2, 1.6 }, n = { 3, 4, 5 }, range = 220, dmg = 1.5 },
    flare_gland = { every = { 6, 6, 5 }, dmg = { 1, 1.25, 1.5 } },
    scalding_wake = { step = 36, time = { 0.8, 1.2, 1.2 }, dps = { 0.8, 0.8, 1.2 }, r = 22 },
    leech_tendrils = { every = { 0.7, 0.55, 0.55 }, n = { 1, 1, 2 }, range = 150, dmg = 1 },
    spined_hide = { n = { 8, 12, 16 } },
    bone_shards = { n = { 2, 3, 4 }, r = 42, spin = 5, dmg = 1, rebite = 0.4, hit = 8 },
    jellyfish_halo = { n = { 1, 2, 3 }, r = 110, spin = 2.2, rebite = 0.6, hit = 12, dmg = 0.5 },
    anemone = { every = 12, life = { 8, 10, 12 }, r = 90, dmg = { 1, 1, 1.5 }, rebite = 0.5 },
    hatchlings = { n = { 2, 3, 4 }, speed = 210, dmg = 1, bites = 5, rebite = 0.5, max = 8 },   -- R3: two bites a fish (was 2 dmg, 3 bites)
    pack_hunter = { every = { 3, 2, 1.5 }, dmg = 2, range = 420 },
    cuttle_decoy = { delay = 0.8, r = { 70, 90, 110 }, dmg = 1, stun = 1 },   -- area cap (damage-scaling R2): was 1.5
    detonating_roe = { chance = { 0.25, 0.35, 0.45 }, delay = 0.5, r = 65, dmg = 1 },   -- area cap (damage-scaling R2): was 3   -- r 50, dmg 2 before the balance pass
    shrapnel_bones = { n = { 3, 4, 5 }, share = 0.5 },
    carrion_lice = { n = { 2, 3, 4 }, speed = 220, dmg = 1, max = 12, life = 4 },   -- R3: was 1.5
    death_bloom = { r = { 110, 130, 150 }, dmg = { 1, 1.25, 1.5 } },   -- area cap (damage-scaling R2): was 5, 6, 8   -- r 100-140, dmg 3 before the balance pass
    -- (The new card, live with the Maw: II bleeds 50% harder, III keeps II's
    -- bleed and adds to the chain instead: cardfx.lua.)
    rending_teeth = { dps = { 0.4, 0.6, 0.8 }, newDps = { 0.4, 0.6, 0.6 }, time = 4, stacks = 3 },
    corrosive_bile = { mul = { 1.2, 1.35, 1.5 } },  -- genre-sized steps (research/damage-scaling.md)
    shock_reflex = { mul = { 1.2, 1.35, 1.5 } },
    predators_eye = { chance = { 0.1, 0.15, 0.2 }, mul = 3 },
    wounded_prey = { mul = { 1.2, 1.35, 1.5 }, below = 0.75 },   -- below half health before the balance pass
    ambush = { mul = { 1.2, 1.35, 1.5 } },
    giants_bane = { mul = { 1.2, 1.35, 1.5 } },
    close_quarters = { r = 150, mul = { 1.2, 1.35, 1.5 } },
    bloodlust = { per = { 0.02, 0.025, 0.03 }, cap = { 0.2, 0.35, 0.5 } },
    momentum = { mul = { 1.2, 1.35, 1.5 } },
    last_stand = { mul = { 1.2, 1.35, 1.5 }, tempo = { 1.2, 1.3, 1.4 } },
    fat_reserves = { per = { 0.01, 0.0175, 0.025 } },
    ink_mines = { ends = { 1, 2, 2 }, r = { 60, 60, 80 }, dmg = 1, trigger = 40, life = 6 },   -- area cap (damage-scaling R2): was 2
    quill_trail = { n = { 4, 6, 8 }, life = 2, dmg = 1, hit = 10 },
    slipstream = { n = { 3, 4, 5 }, mul = { 1.2, 1.35, 1.5 }, window = 2 },   -- window: s (a creature that never spits can't spend them)
    jaw_volley = { n = { 12, 18, 24 } },
    bone_crusher = { time = { 2, 3, 4 }, dps = 2 },
    leviathans_call = { every = { 10, 8, 6 }, width = 110, dmg = 1 },   -- area cap (damage-scaling R2): was 6 every 20/16/12
    maelstrom = { every = { 10, 9, 8 }, life = { 3, 4, 5 }, r = 110, dps = 2, pull = 120 },
    hydrothermal_vent = { every = { 8, 6, 5 }, life = 1, width = 44, dps = 3 },
    reef_heart = { every = { 10, 8, 6.5 }, r = 160, dmg = 1 },   -- area cap (damage-scaling R2): was 2, every 15/12/10
    predator_scent = { chain = { 5, 4, 3 }, r = 60, dmg = { 1, 1.25, 1.5 } },
    siphon = { kills = { 25, 20, 15 } },
    twin_jaw = { mul = { 1.25, 1.4, 1.55 } },
    vampire_squid = { every = { 12, 10, 8 }, safe = { 2, 2, 3 }, r = 120 },
}
local T = Arsenal.T

local function tier(state, id) return Items.tier(state.items, id) end

local function big(a)
    return a.elite or (a.maxHp or a.hp) >= 3
end

local function A(state)
    local a = state.arsenal
    if not a then
        a = { timers = {}, orbit = {}, anemones = {}, hatch = {}, lice = {}, roe = {}, quills = {}, mines = {},
            decoys = {}, maelstroms = {}, vents = {}, bursts = {}, links = {}, shrapnel = {}, kills = 0,
            ring = 0, slip = 0, wakes = {} }
        state.arsenal = a
    end
    return a
end

local function dmg(state) return state.stats.damage end

-- A fish's own cooldown for one source.
local function ready(state, a, key, gap)
    a.cool = a.cool or {}
    if state.waveTime < (a.cool[key] or -1) then return false end
    a.cool[key] = state.waveTime + gap
    return true
end

local function solid(a) return api.isSolid(a) and not a.dead end

-- Count down item id's timer; true (and reset to its tier's period) when it fires.
local function timer(state, id, period)
    local a = A(state)
    a.timers[id] = (a.timers[id] or period) - (a.dt or 0)
    if a.timers[id] <= 0 then
        a.timers[id] = period
        return true
    end
    return false
end

-- Burn fish within r of (x, y) by dps * dt (resolved after the enemy loop).
local function burn(state, x, y, r, amount)
    for _, a in ipairs(state.aliens) do
        if solid(a) then
            local d = math.max(a.w, a.h) / 2
            if (a.cx - x) ^ 2 + (a.cy - y) ^ 2 <= (r + d) ^ 2 then
                local hp0 = math.max(0, a.hp)
                a.hp = a.hp - amount
                api.credit(state, nil, hp0 - math.max(0, a.hp))
            end
        end
    end
end

-- The thickest school (the most fish within r of one), nearest first on ties.
local function thickest(state, x, y, r)
    local best, bestN, bestD = nil, -1, math.huge
    for _, a in ipairs(state.aliens) do
        if solid(a) then
            local n = 0
            for _, o in ipairs(state.aliens) do
                if o ~= a and solid(o) and (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2 <= r * r then n = n + 1 end
            end
            local d = (a.cx - x) ^ 2 + (a.cy - y) ^ 2
            if n > bestN or (n == bestN and d < bestD) then best, bestN, bestD = a, n, d end
        end
    end
    return best
end

Arsenal.thickest = thickest                -- (Acid Rain: cardfx.lua)

-- The n nearest fish within range of (x, y).
local function nearestN(state, x, y, range, n)
    local list = {}
    for _, a in ipairs(state.aliens) do
        if solid(a) then
            local d = (a.cx - x) ^ 2 + (a.cy - y) ^ 2
            if d <= range * range then list[#list + 1] = { a = a, d = d } end
        end
    end
    table.sort(list, function(p, q) return p.d < q.d end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = list[i].a end
    return out
end

-- Multipliers ------------------------------------------------------------------

-- On a hit on fish a (game.lua damageAlien): what the target makes it worth.
-- g: the general sum already in the hit (1 + damage bonuses); Giant's Bane
-- and Close Quarters add to it, the payoffs (Corrosive Bile, Shock Reflex,
-- Wounded Prey, Ambush) and the crit multiply (the damage law).
function Arsenal.hitMul(state, a, g)
    local items = state.items
    if not items then return 1 end
    g = g or 1
    local m, add = 1, 0
    local n = tier(state, "corrosive_bile");  if n > 0 and a.venom then m = m * T.corrosive_bile.mul[n] end
    n = tier(state, "shock_reflex");          if n > 0 and a.para then m = m * T.shock_reflex.mul[n] end
    local live = require("cards").live
    n = tier(state, "wounded_prey")
    -- (The new card: a bleeding fish is wounded too; III remembers it for its death.)
    if n > 0 and (a.hp < (a.maxHp or a.hp) * T.wounded_prey.below or (live("wounded_prey") and a.bleed)) then
        m = m * T.wounded_prey.mul[n]
        a.wasWounded = true
    end
    n = tier(state, "ambush")
    -- (The new card: every hit on an inked fish too; III's first hit inks: cardfx.lua.)
    if n > 0 and (not a.ambushed or (live("ambush") and require("marks").inked(a))) then
        if not a.ambushed then a.ambushFirst = true end
        a.ambushed = true
        m = m * T.ambush.mul[n]
    end
    n = tier(state, "giants_bane")
    if n > 0 and big(a) then
        if live("giants_bane") then m = m * T.giants_bane.mul[n]       -- the new card: a payoff, it multiplies
        else add = add + T.giants_bane.mul[n] - 1 end
    end
    n = tier(state, "close_quarters")
    if n > 0 then
        local px, py = api.playerCenter(state)
        if (a.cx - px) ^ 2 + (a.cy - py) ^ 2 <= T.close_quarters.r ^ 2 then add = add + T.close_quarters.mul[n] - 1 end
    end
    m = m * (g + add) / g
    n = tier(state, "predators_eye")
    if n > 0 and state.rng:random() < T.predators_eye.chance[n] then
        m = m * T.predators_eye.mul
        api.emit(state, "crit", a.cx, a.cy)
        if live("predators_eye") then require("cardfx").critArc(state, a) end   -- III arcs (cardfx.lua)
    end
    return m
end

-- On a boss part: Giant's Bane, added to the general sum g (the damage law).
function Arsenal.bossMul(state, g)
    g = g or 1
    local n = tier(state, "giants_bane")
    if n > 0 and require("cards").live("giants_bane") then return T.giants_bane.mul[n] end   -- (it multiplies)
    return (n > 0) and (g + T.giants_bane.mul[n] - 1) / g or 1
end

-- On any attack you make now (Traits.damageMul): your chain, swimming,
-- chitin, growth and a Slipstream charge, each adding to the general sum
-- (the damage law, research/damage-scaling.md R5).
function Arsenal.attackBonus(state, still, slip)
    local b = 0
    local n = tier(state, "bloodlust")
    if n > 0 then b = b + math.min(T.bloodlust.cap[n], T.bloodlust.per[n] * (state.chain or 0)) end
    n = tier(state, "momentum");     if n > 0 and still == 0 then b = b + T.momentum.mul[n] - 1 end
    n = tier(state, "last_stand");   if n > 0 and (state.shields or 0) == 0 then b = b + T.last_stand.mul[n] - 1 end
    n = tier(state, "fat_reserves"); if n > 0 then b = b + T.fat_reserves.per[n] * ((state.level or 1) - 1) end
    if slip and slip > 0 then b = b + T.slipstream.mul[math.max(1, tier(state, "slipstream"))] - 1 end
    return b + require("cardfx").attackBonus(state)          -- Fever Sight (the new Eyes)
end

function Arsenal.tempo(state)
    local n = tier(state, "last_stand")
    return (n > 0 and (state.shields or 0) == 0) and T.last_stand.tempo[n] or 1
end

-- Rending Teeth: a hit opens (or deepens) a bleed (Arsenal.tick runs it).
function Arsenal.onHit(state, a)
    local n = tier(state, "rending_teeth")
    if n <= 0 or a.dead then return end
    a.bleedStacks = math.min(T.rending_teeth.stacks, (a.bleedStacks or 0) + 1)
    a.bleed, a.bleedSrc = T.rending_teeth.time, "rending_teeth"
    local dps = require("cards").live("rending_teeth") and T.rending_teeth.newDps or T.rending_teeth.dps
    a.bleedDps = a.bleedStacks * dps[n] * dmg(state) * Items.power(state, "rending_teeth")
end

-- Events ------------------------------------------------------------------------

-- A fish died (traits.lua onKill): queue what its death sets off.
function Arsenal.onKill(state, a)
    if not state.items then return end
    local S = A(state)
    local x, y = a.cx, a.cy
    local n = tier(state, "detonating_roe")
    if n > 0 and state.rng:random() < T.detonating_roe.chance[n] then
        S.roe[#S.roe + 1] = { x = x, y = y, t = T.detonating_roe.delay }
    end
    n = tier(state, "shrapnel_bones")
    if n > 0 then
        local extra = (n >= 3 and require("cards").live("shrapnel_bones")) and (state.shields or 0) or 0   -- III: a layer, one more
        S.shrapnel[#S.shrapnel + 1] = { x = x, y = y, n = T.shrapnel_bones.n[n] + extra }
    end
    -- Carrion Lice: not from a kill the lice made themselves (they bred on
    -- their own kills, a runaway chain; the user's playtest notes, 2026-11-29).
    n = tier(state, "carrion_lice")
    if n > 0 and not state.liceKill and not (state.hitGlob and state.hitGlob.fromLice) then
        for k = 1, T.carrion_lice.n[n] do
            if #S.lice < T.carrion_lice.max then
                S.lice[#S.lice + 1] = { x = x + (k - 1) * 4, y = y, life = T.carrion_lice.life }
            end
        end
    end
    n = tier(state, "death_bloom")
    if n > 0 and big(a) then
        S.bursts[#S.bursts + 1] = { src = "death_bloom", x = x, y = y, r = T.death_bloom.r[n], amount = T.death_bloom.dmg[n] * dmg(state) * Items.power(state, "death_bloom"),
            poison = n >= 3, kind = "bloom",
            stacks = (n >= 3 and require("cards").live("death_bloom")) and require("cardfx").B.bloom.stacks or nil }
    end
    n = tier(state, "predator_scent")
    if n > 0 and (state.chain or 0) >= T.predator_scent.chain[n] then
        S.bursts[#S.bursts + 1] = { src = "predator_scent", x = x, y = y, r = T.predator_scent.r, amount = T.predator_scent.dmg[n] * dmg(state) * Items.power(state, "predator_scent"),
            except = a, kind = "scent",
            bleed = (n >= 3 and require("cards").live("predator_scent")) and require("cardfx").B.scent.bleed or nil }
    end
    n = tier(state, "siphon")
    if n > 0 then
        S.kills = S.kills + 1
        if S.kills >= T.siphon.kills[n] then
            S.kills = 0
            if state.shields < state.stats.shieldMax then
                state.shields = state.shields + 1
                local px, py = api.playerCenter(state)
                api.emit(state, "shieldup", px, py, { shields = state.shields })
            end
        end
    end
end

-- A dash began at (x, y) (traits.lua onDash).
function Arsenal.onDash(state, x, y)
    local S = A(state)
    S.dashFrom = { x = x, y = y }
    local n = tier(state, "slipstream")
    -- (The new card charges on a real slip, not every dash: cardfx.lua slip.)
    if n > 0 and not require("cards").live("slipstream") then S.slip, S.slipT = T.slipstream.n[n], T.slipstream.window end
    n = tier(state, "cuttle_decoy")
    if n > 0 then S.decoys[#S.decoys + 1] = { x = x, y = y, t = T.cuttle_decoy.delay, r = T.cuttle_decoy.r[n] } end
    n = tier(state, "ink_mines")
    if n > 0 then S.mines[#S.mines + 1] = { x = x, y = y, life = T.ink_mines.life, r = T.ink_mines.r[n] } end
end

-- A dash ended (seen by Arsenal.tick): mines at its end, quills along it.
function Arsenal.onDashEnd(state)
    local S = A(state)
    local x, y = api.playerCenter(state)
    local from = S.dashFrom or { x = x, y = y }
    -- Razor Wake (Razor Fins + Serrated Tooth): the path stays sharp.
    if Upgrades.evolved(state.upgrades, state.items, "razor_fins") then
        S.wakes[#S.wakes + 1] = { x1 = from.x, y1 = from.y, x2 = x, y2 = y, life = Arsenal.WAKE.life }
    end
    local n = tier(state, "ink_mines")
    if n > 0 and T.ink_mines.ends[n] >= 2 then
        S.mines[#S.mines + 1] = { x = x, y = y, life = T.ink_mines.life, r = T.ink_mines.r[n] }
    end
    n = tier(state, "quill_trail")
    local live = require("cards").live("quill_trail")
    if n > 0 then
        -- (The new card: III keeps II's 6; a quill cuts one fish, and III's
        -- swallow the shots they touch: cardfx.lua.)
        local q = (live and require("cardfx").F.quill.n or T.quill_trail.n)[n]
        for k = 1, q do
            local u = (k - 0.5) / q
            S.quills[#S.quills + 1] = { x = from.x + (x - from.x) * u, y = from.y + (y - from.y) * u,
                life = T.quill_trail.life, hit = {}, once = live or nil, swallow = (live and n >= 3) or nil }
        end
    end
    require("cardfx").dashEnd(state, from.x, from.y, x, y)        -- the new Fins (cardfx.lua)
    S.dashFrom = nil
end

-- The Jaw was used (traits.lua onJaw): Jaw Volley's ring, next tick.
function Arsenal.onJaw(state)
    local n = tier(state, "jaw_volley")
    if require("cards").live("jaw_volley") then return end    -- (the new card: spores at the strike, cardfx.lua)
    if n > 0 then A(state).ring = A(state).ring + T.jaw_volley.n[n] end
end

-- The Jaw struck at (x, y) with radius r: Bone Crusher leaves a cloud of crushed
-- bone there, cutting fish (water doesn't crack: the user, 2026-11-30).
function Arsenal.onJawStrike(state, x, y, r)
    local n = tier(state, "bone_crusher")
    if n <= 0 then return end
    local pools = state.trait and state.trait.pools
    if pools then
        -- (The new card, live with the Maw: 2 s, then 3 s; III swallows shots.)
        local live = require("cards").live("bone_crusher")
        local time = live and require("cardfx").T.bone.time[n] or T.bone_crusher.time[n]
        pools[#pools + 1] = { x = x, y = y, r = r * 0.8, t = time, life = time,
            dps = T.bone_crusher.dps, crush = true, kind = "crush", src = "bone_crusher",
            swallow = (live and n >= 3) or nil }
    end
end

-- A chitin layer cracked: Spined Hide's ring, next tick (a crack comes
-- mid-way through the loop over the shots).
function Arsenal.onCrack(state)
    local n = tier(state, "spined_hide")
    if n > 0 then A(state).ring = A(state).ring + T.spined_hide.n[n] end
end

-- An attack used a Slipstream charge (traits.lua spent).
function Arsenal.spent(state)
    local S = state.arsenal
    if S and S.slip > 0 then S.slip = S.slip - 1 end
end

-- Slipstream: an attack made now pierces one more fish.
function Arsenal.extraPierce(state)
    local S = state.arsenal
    if require("cards").live("slipstream") then return 0 end    -- (the new card: harder, not further)
    return (S and S.slip > 0) and 1 or 0
end

-- A wave began: Hatchlings.
function Arsenal.onWaveStart(state)
    local S = A(state)
    S.roe, S.bursts, S.mines, S.quills, S.decoys, S.maelstroms, S.vents = {}, {}, {}, {}, {}, {}, {}
    S.shrapnel, S.lice, S.links, S.ring, S.slip, S.dashFrom = {}, {}, {}, 0, 0, nil
    local n = tier(state, "hatchlings")
    if n > 0 and not require("cards").live("hatchlings") then
        local x, y = api.playerCenter(state)
        for k = 1, T.hatchlings.n[n] do
            if #S.hatch < T.hatchlings.max then
                S.hatch[#S.hatch + 1] = { x = x + (k - 2) * 12, y = y - 10, bites = T.hatchlings.bites }
            end
        end
    end
end

-- Open (or deepen) a bleed on fish a, dpsEach x your damage a stack (Leech
-- Tendrils III: cardfx.lua). Rending Teeth's own runs through onHit.
function Arsenal.bleed(state, a, dpsEach, src)
    if a.dead then return end
    a.bleedStacks = math.min(T.rending_teeth.stacks, (a.bleedStacks or 0) + 1)
    a.bleed, a.bleedSrc = T.rending_teeth.time, src or "leech_tendrils"
    a.bleedDps = a.bleedStacks * dpsEach * dmg(state)
end

-- One more hatchling at (x, y), up to the cap (Spore Puff III: cardfx.lua).
function Arsenal.addHatchling(state, x, y)
    local S = A(state)
    if #S.hatch < T.hatchlings.max then
        S.hatch[#S.hatch + 1] = { x = x, y = y, bites = T.hatchlings.bites }
    end
end

-- Movers: hatchlings and lice swim to the nearest fish and bite it.
local function hunt(state, list, speed, dt, onBite)
    for i = #list, 1, -1 do
        local h = list[i]
        local target = api.nearestFish(state, h.x, h.y, 900)
        if target then
            local dx, dy = target.cx - h.x, target.cy - h.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 1 then
                local step = math.min(d, speed * dt)
                h.x, h.y = h.x + dx / d * step, h.y + dy / d * step
                h.heading = math.atan2(dy, dx) + math.pi / 2
            end
            if d <= math.max(target.w, target.h) / 2 + 6 then
                if onBite(h, target) then table.remove(list, i) end
            end
        else
            local px, py = api.playerCenter(state)
            local dx, dy = px - h.x, py - 30 - h.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 30 then h.x, h.y = h.x + dx / d * speed * 0.5 * dt, h.y + dy / d * speed * 0.5 * dt end
        end
    end
end

-- Razor Wake: a wake cuts every fish within width px of it, dps a second
-- (times your damage), for life s.
Arsenal.WAKE = { life = 1.5, width = 16, dps = 3 }
local function wakes(state, dt, D)
    local S = state.arsenal
    if not (S and #S.wakes > 0) then return end
    for i = #S.wakes, 1, -1 do
        local w = S.wakes[i]
        w.life = w.life - dt
        if w.life <= 0 then
            table.remove(S.wakes, i)
        else
            local dx, dy = w.x2 - w.x1, w.y2 - w.y1
            local len2 = math.max(1e-6, dx * dx + dy * dy)
            for _, a in ipairs(state.aliens) do
                if solid(a) then
                    local u = math.max(0, math.min(1, ((a.cx - w.x1) * dx + (a.cy - w.y1) * dy) / len2))
                    local ex, ey = w.x1 + dx * u - a.cx, w.y1 + dy * u - a.cy
                    local reach = Arsenal.WAKE.width + math.max(a.w, a.h) / 2
                    if ex * ex + ey * ey <= reach * reach then
                        local hp0 = math.max(0, a.hp)
                        a.hp = a.hp - Arsenal.WAKE.dps * D * dt
                        api.credit(state, "razor_fins", hp0 - math.max(0, a.hp))   -- Razor Wake
                    end
                end
            end
        end
    end
end

-- One tick (from Traits.tick, top level).
local function arsenalTick(state, dt)
    if not state.items then return end
    local S = A(state)
    S.dt = dt
    local px, py = api.playerCenter(state)
    local D = dmg(state)
    wakes(state, dt, D)                              -- Razor Wake (evolution)

    -- Each fish's full health, the first tick it's seen (Wounded Prey, and
    -- the big fish of Giant's Bane and Death Bloom); Rending Teeth's bleeds
    -- (HP only, resolved after the enemy loop, as venom is).
    for _, a in ipairs(state.aliens) do
        if not a.maxHp then a.maxHp = a.hp end
        if a.bleed then
            a.bleed = a.bleed - dt
            local hp0 = math.max(0, a.hp)
            a.hp = a.hp - (a.bleedDps or 0) * dt
            api.credit(state, a.bleedSrc or "rending_teeth", hp0 - math.max(0, a.hp))   -- its bleed
            if a.bleed <= 0 then a.bleed, a.bleedStacks, a.bleedDps = nil, nil, nil end
        end
    end

    -- What last tick queued: rings of globs (Spined Hide, Jaw Volley),
    -- shrapnel; and a dash that has ended.
    if S.ring > 0 then
        local n = S.ring
        S.ring = 0
        state.dmgSrc = "spined_hide"                    -- (and Jaw Volley's rings)
        api.fireRing(state, n)
    end
    if #S.shrapnel > 0 then
        local list = S.shrapnel
        S.shrapnel = {}
        local speed = state.stats.bulletSpeed * 0.8
        local share = T.shrapnel_bones.share / math.max(1e-9, state.weapon.globDamage or 1)
        for _, s in ipairs(list) do
            for _ = 1, s.n do
                local ang = state.rng:random() * 2 * math.pi
                local g = api.addGlob(state, s.x, s.y, math.cos(ang) * speed, math.sin(ang) * speed, "spread", share)
                g.shrapnel, g.src = true, "shrapnel_bones"
            end
        end
    end
    if S.dashFrom and state.player.dashTimer <= 0 then Arsenal.onDashEnd(state) end
    if S.slip > 0 then                                    -- Slipstream's window closes
        S.slipT = (S.slipT or 0) - dt
        if S.slipT <= 0 then S.slip = 0 end
    end

    -- Queued bursts (Death Bloom, Blood Scent), roe, decoys.
    local bursts = S.bursts
    S.bursts = {}
    for _, b in ipairs(bursts) do
        state.dmgSrc = b.src
        api.hurtAround(state, b.x, b.y, b.r, b.amount, b.except)
        if b.poison or b.bleed then
            for _, a in ipairs(state.aliens) do
                if solid(a) and a ~= b.except and (a.cx - b.x) ^ 2 + (a.cy - b.y) ^ 2 <= b.r * b.r then
                    if b.poison then for _ = 1, b.stacks or 1 do api.poison(state, a) end end
                    if b.bleed then Arsenal.bleed(state, a, b.bleed, b.src) end   -- Blood Scent III
                end
            end
        end
        api.emit(state, "arsenalburst", b.x, b.y, { radius = b.r, burst = b.kind })
    end
    for i = #S.roe, 1, -1 do
        local r = S.roe[i]
        r.t = r.t - dt
        if r.t <= 0 then
            table.remove(S.roe, i)
            state.dmgSrc = "detonating_roe"
            api.hurtAround(state, r.x, r.y, T.detonating_roe.r, T.detonating_roe.dmg * D * Items.power(state, "detonating_roe"))
            api.emit(state, "arsenalburst", r.x, r.y, { radius = T.detonating_roe.r, burst = "roe" })
        end
    end
    for i = #S.decoys, 1, -1 do
        local d = S.decoys[i]
        d.t = d.t - dt
        if d.t <= 0 and d.lure then
            -- A glowing decoy (Glow Decoy, cardfx.lua): diving fish chase it
            -- (swarm.lua); its flash paralyses, harmless; III's flashes again.
            for _, a in ipairs(state.aliens) do
                if solid(a) and (a.cx - d.x) ^ 2 + (a.cy - d.y) ^ 2 <= d.r * d.r then
                    require("marks").paralyse(state, a, d.para)
                end
            end
            api.emit(state, "arsenalburst", d.x, d.y, { radius = d.r, burst = "decoy" })
            d.flashes = d.flashes - 1
            if d.flashes > 0 then d.t = d.t0 else table.remove(S.decoys, i) end
        elseif d.t <= 0 then
            table.remove(S.decoys, i)
            for _, a in ipairs(state.aliens) do
                if solid(a) and a.type ~= "mothership" and (a.cx - d.x) ^ 2 + (a.cy - d.y) ^ 2 <= d.r * d.r then
                    a.para = math.max(a.para or 0, T.cuttle_decoy.stun)
                end
            end
            state.dmgSrc = "cuttle_decoy"
            api.hurtAround(state, d.x, d.y, d.r, T.cuttle_decoy.dmg * D * Items.power(state, "cuttle_decoy"))
            api.emit(state, "arsenalburst", d.x, d.y, { radius = d.r, burst = "decoy" })
        end
    end

    -- Auras: Stinging Cells; Scalding Wake.
    local n = tier(state, "stinging_cells")
    state.dmgSrc = "stinging_cells"
    if n > 0 and not require("cards").live("stinging_cells") then   -- (the new card poisons: cardfx.lua)
        burn(state, px, py, T.stinging_cells.r[n], T.stinging_cells.dps[n] * D * dt)
    end
    n = tier(state, "scalding_wake")
    if n > 0 then
        if S.lastX then S.wake = (S.wake or 0) + math.sqrt((px - S.lastX) ^ 2 + (py - S.lastY) ^ 2) end
        S.lastX, S.lastY = px, py
        if (S.wake or 0) >= T.scalding_wake.step then
            S.wake = 0
            local pools = state.trait and state.trait.pools
            if pools then                    -- no limit: pools stack freely
                pools[#pools + 1] = { x = px, y = py, r = T.scalding_wake.r, t = T.scalding_wake.time[n],
                    life = T.scalding_wake.time[n], kind = "wake", src = "scalding_wake",
                    dps = T.scalding_wake.dps[n], acid = true }
            end
        end
    end

    -- Electric Organ; Flare Gland; Leech Tendrils; Reef Heart.
    n = tier(state, "electric_organ")
    if n > 0 and timer(state, "electric_organ", T.electric_organ.every[n]) then
        for _, a in ipairs(nearestN(state, px, py, T.electric_organ.range, T.electric_organ.n[n])) do
            api.emit(state, "arc", px, py, { tx = a.cx, ty = a.cy })
            api.damageFish(state, a, T.electric_organ.dmg * D * Items.power(state, "electric_organ"))
        end
    end
    n = tier(state, "flare_gland")
    if n > 0 and timer(state, "flare_gland", T.flare_gland.every[n]) then
        local aliens = state.aliens
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            state.dmgSrc = "flare_gland"
            if a and solid(a) then
                if n >= 3 and require("cards").live("flare_gland") then
                    require("marks").paralyse(state, a, require("cardfx").P.flare.para)
                end
                api.damageAt(state, i, T.flare_gland.dmg[n] * D * Items.power(state, "flare_gland"))
            end
        end
        api.emit(state, "flare", px, py)
    end
    n = tier(state, "leech_tendrils")
    if n > 0 and timer(state, "leech_tendrils", T.leech_tendrils.every[n]) then
        state.dmgSrc = "leech_tendrils"             -- (was left as the last source set: Stinging Cells)
        S.links = {}
        for _, a in ipairs(nearestN(state, px, py, T.leech_tendrils.range, T.leech_tendrils.n[n])) do
            S.links[#S.links + 1] = { x = a.cx, y = a.cy, t = 0.2 }
            api.damageFish(state, a, T.leech_tendrils.dmg * D * Items.power(state, "leech_tendrils"))
            if n >= 3 and require("cards").live("leech_tendrils") then   -- the new card's III: a bleed
                Arsenal.bleed(state, a, require("cardfx").G.tendril.bleedDps, "leech_tendrils")
            end
        end
    end
    for i = #S.links, 1, -1 do
        S.links[i].t = S.links[i].t - dt
        if S.links[i].t <= 0 then table.remove(S.links, i) end
    end
    n = tier(state, "reef_heart")
    if n > 0 and timer(state, "reef_heart", T.reef_heart.every[n]) then
        state.dmgSrc = "reef_heart"
        api.hurtAround(state, px, py, T.reef_heart.r, T.reef_heart.dmg * D * Items.power(state, "reef_heart"))
        local swallowed = api.clearShots(state, px, py, T.reef_heart.r) or 0
        if n >= 3 and require("cards").live("reef_heart") then
            for _ = 1, math.min(swallowed, require("cardfx").P.reef.shells) do api.addShell(state, px, py) end
        end
        api.emit(state, "reefheart", px, py, { radius = T.reef_heart.r })
    end

    -- Orbiters: Bone Shards (close, blocking shots) and the Jellyfish Halo.
    S.orbit = {}
    S.spin = (S.spin or 0) + dt
    local function orbiters(id, kind, onTouch)
        local k = tier(state, id)
        if k <= 0 then return end
        local spec = T[id]
        local count = spec.n[k]
        for j = 1, count do
            local ang = S.spin * spec.spin + 2 * math.pi * (j - 1) / count
            local o = { x = px + math.cos(ang) * spec.r, y = py + math.sin(ang) * spec.r, kind = kind, ang = ang }
            S.orbit[#S.orbit + 1] = o
            local aliens = state.aliens
            for i = #aliens, 1, -1 do
                local a = aliens[i]
                if a and solid(a) then
                    local reach = spec.hit + math.max(a.w, a.h) / 2
                    if (a.cx - o.x) ^ 2 + (a.cy - o.y) ^ 2 <= reach * reach and ready(state, a, id, spec.rebite) then
                        onTouch(a, i)
                    end
                end
            end
            if kind == "shard" then
                local blocked = api.clearShots(state, o.x, o.y, spec.hit) or 0
                -- Bone Shards III (the new card): a block flings a splinter.
                if blocked > 0 and k >= 3 and require("cards").live(id) then
                    local G = require("cardfx").G.shards
                    local target = api.nearestFish(state, o.x, o.y, G.range)
                    if target then
                        local dx, dy = target.cx - o.x, target.cy - o.y
                        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                        local speed = state.stats.bulletSpeed
                        local g = api.addGlob(state, o.x, o.y, dx / d * speed, dy / d * speed, "spread", G.splinter)
                        g.src = "bone_shards"
                        if g.mods then g.mods.eggs = nil end
                    end
                end
            end
        end
    end
    state.dmgSrc = "bone_shards"
    orbiters("bone_shards", "shard", function(a, i) api.damageAt(state, i, T.bone_shards.dmg * D * Items.power(state, "bone_shards")) end)
    orbiters("jellyfish_halo", "jelly", function(a, i)
        api.poison(state, a)
        -- Jellyfish Halo III (the new card): a fish at 4 stacks or more is paralysed.
        if tier(state, "jellyfish_halo") >= 3 and require("cards").live("jellyfish_halo")
           and (a.venomStacks or 0) >= require("cardfx").G.halo.at then
            require("marks").paralyse(state, a, require("cardfx").G.halo.para)
        end
        state.dmgSrc = "jellyfish_halo"
        api.damageAt(state, i, T.jellyfish_halo.dmg * D * Items.power(state, "jellyfish_halo"))
    end)

    -- Allies: anemones, hatchlings, lice, the Pack Hunter's shadow.
    n = tier(state, "anemone")
    if n > 0 and timer(state, "anemone", T.anemone.every) then
        S.anemones[#S.anemones + 1] = { x = px, y = py, life = T.anemone.life[n], power = T.anemone.dmg[n] * Items.power(state, "anemone") }
        api.emit(state, "plant", px, py)
    end
    for i = #S.anemones, 1, -1 do
        local an = S.anemones[i]
        an.life = an.life - dt
        if an.life <= 0 then
            table.remove(S.anemones, i)
        else
            local aliens = state.aliens
            for j = #aliens, 1, -1 do
                local a = aliens[j]
                if a and solid(a) and (a.cx - an.x) ^ 2 + (a.cy - an.y) ^ 2 <= T.anemone.r ^ 2
                   and ready(state, a, "anemone", T.anemone.rebite) then
                    if require("cards").live("anemone") then api.poison(state, a) else api.sting(state, a) end
                    state.dmgSrc = "anemone"
                    api.damageAt(state, j, an.power * D)
                end
            end
        end
    end
    state.dmgSrc = "hatchlings"
    hunt(state, S.hatch, T.hatchlings.speed, dt, function(h, target)
        if not ready(state, target, "hatch", T.hatchlings.rebite) then return false end
        api.damageFish(state, target, T.hatchlings.dmg * D * Items.power(state, "hatchlings"))
        h.bites = h.bites - 1
        -- Hatchery III (the new card): a hatchling done biting splits into 2 spores.
        if h.bites <= 0 and tier(state, "hatchlings") >= 3 and require("cards").live("hatchlings") then
            require("cardfx").spores(state, h.x, h.y, require("cardfx").P.hatchery.split, "hatchlings")
        end
        return h.bites <= 0
    end)
    for i = #S.lice, 1, -1 do
        S.lice[i].life = S.lice[i].life - dt
        if S.lice[i].life <= 0 then table.remove(S.lice, i) end
    end
    state.dmgSrc = "carrion_lice"
    hunt(state, S.lice, T.carrion_lice.speed, dt, function(_, target)
        state.liceKill = true                    -- a kill now is the lice's (game.lua killAlien)
        api.damageFish(state, target, T.carrion_lice.dmg * D * Items.power(state, "carrion_lice"))
        state.liceKill = false
        return true
    end)
    n = tier(state, "pack_hunter")
    if n > 0 and timer(state, "pack_hunter", T.pack_hunter.every[n]) then
        local list = nearestN(state, px, py, T.pack_hunter.range, 6)
        if #list > 0 then
            local a = list[math.floor(state.rng:random() * #list) + 1]
            api.emit(state, "packshadow", px, py, { tx = a.cx, ty = a.cy })   -- not "shadow": the leviathan's
            state.dmgSrc = "pack_hunter"            -- (was left as the last source set: Carrion Lice)
            local bite = T.pack_hunter.dmg * D * Items.power(state, "pack_hunter")
            -- Pack Hunter III (the new card): its bite kills a wounded fish outright.
            if n >= 3 and require("cards").live("pack_hunter") and a.maxHp
               and a.hp < a.maxHp * require("traits").WOUNDED then
                bite = math.max(bite, (a.hp + 1) * 4)
            end
            api.damageFish(state, a, bite)
        end
    end

    -- Mines and quills.
    for i = #S.mines, 1, -1 do
        local m = S.mines[i]
        m.life = m.life - dt
        local trip = false
        for _, a in ipairs(state.aliens) do
            if solid(a) and (a.cx - m.x) ^ 2 + (a.cy - m.y) ^ 2 <= (T.ink_mines.trigger + math.max(a.w, a.h) / 2) ^ 2 then
                trip = true
                break
            end
        end
        if trip then
            table.remove(S.mines, i)
            -- (A roe sac, Roe Drop's (cardfx.lua): its own damage, III's spores.)
            state.dmgSrc = m.src or "ink_mines"
            api.hurtAround(state, m.x, m.y, m.r,
                m.src and m.dmg * D or T.ink_mines.dmg * D * Items.power(state, "ink_mines"))
            api.emit(state, "arsenalburst", m.x, m.y, { radius = m.r, burst = m.roe and "roe" or "mine" })
            if m.spores then require("cardfx").spores(state, m.x, m.y, m.spores, m.src) end
        elseif m.life <= 0 then
            table.remove(S.mines, i)
        end
    end
    for i = #S.quills, 1, -1 do
        local q = S.quills[i]
        q.life = q.life - dt
        if q.life <= 0 then
            table.remove(S.quills, i)
        else
            if q.swallow then api.clearShots(state, q.x, q.y, require("cardfx").F.quill.swallowR) end
            for _, a in ipairs(state.aliens) do
                if solid(a) and not q.hit[a]
                   and (a.cx - q.x) ^ 2 + (a.cy - q.y) ^ 2 <= (T.quill_trail.hit + math.max(a.w, a.h) / 2) ^ 2 then
                    q.hit[a] = true
                    api.damageFish(state, a, T.quill_trail.dmg * D * Items.power(state, "quill_trail"))
                    if q.once then q.life = 0; break end         -- (the new card: one fish a quill)
                end
            end
        end
    end

    -- The timed epics: Leviathan's Call, Maelstrom, Hydrothermal Vent, Vampire Squid.
    n = tier(state, "leviathans_call")
    if n > 0 and timer(state, "leviathans_call", T.leviathans_call.every[n]) then
        local w = T.leviathans_call.width
        local aliens = state.aliens
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            if a and solid(a) and math.abs(a.cx - px) <= w / 2 + a.w / 2 and a.cy < py then
                state.dmgSrc = "leviathans_call"
                local bite = T.leviathans_call.dmg * D * Items.power(state, "leviathans_call")
                if n >= 3 and require("cards").live("leviathans_call") and a.maxHp
                   and (a.hp < a.maxHp * require("traits").WOUNDED or a.bleed) then
                    bite = math.max(bite, (a.hp + 1) * 4)                  -- eaten whole
                    api.spawnMeat(state, a.cx, a.cy, a.type)               -- and its meat with it
                end
                api.damageAt(state, i, bite)
            end
        end
        api.biteBoss(state, px - w / 2, state.world.top, w, py - state.world.top, T.leviathans_call.dmg * D * Items.power(state, "leviathans_call"), "leviathan")
        api.emit(state, "leviathan", px, py, { width = w })
    end
    n = tier(state, "maelstrom")
    if n > 0 and timer(state, "maelstrom", T.maelstrom.every[n]) then
        local c = thickest(state, px, py, T.maelstrom.r)
        if c then
            S.maelstroms[#S.maelstroms + 1] = { x = c.cx, y = c.cy, life = T.maelstrom.life[n], max = T.maelstrom.life[n] }
        end
    end
    for i = #S.maelstroms, 1, -1 do
        local m = S.maelstroms[i]
        m.life = m.life - dt
        if m.life <= 0 then
            table.remove(S.maelstroms, i)
        else
            local r = T.maelstrom.r
            for _, a in ipairs(state.aliens) do
                if solid(a) then
                    local dx, dy = m.x - a.cx, m.y - a.cy
                    local d2 = dx * dx + dy * dy
                    if d2 <= r * r then
                        state.dmgSrc = "maelstrom"
                        local hp0 = math.max(0, a.hp)
                        local live = require("cards").live("maelstrom")
                        a.hp = a.hp - (live and require("cardfx").P.maelstrom.grind / m.max or T.maelstrom.dps) * D * dt
                        if live and n >= 3 then require("marks").ink(state, a, require("cardfx").P.maelstrom.ink) end
                        api.credit(state, "maelstrom", hp0 - math.max(0, a.hp))
                        if a.state ~= "formation" and d2 > 25 then
                            local d = math.sqrt(d2)
                            a.cx, a.cy = a.cx + dx / d * T.maelstrom.pull * dt, a.cy + dy / d * T.maelstrom.pull * dt
                            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
                        end
                    end
                end
            end
        end
    end
    n = tier(state, "hydrothermal_vent")
    if n > 0 and timer(state, "hydrothermal_vent", T.hydrothermal_vent.every[n]) then
        local target = api.nearestFish(state, px, py, 2000)
        if target then
            S.vents[#S.vents + 1] = { x = target.cx, life = T.hydrothermal_vent.life }
            api.emit(state, "vent", target.cx, state.world.zoneBottom)
        end
    end
    for i = #S.vents, 1, -1 do
        local v = S.vents[i]
        v.life = v.life - dt
        if v.life <= 0 then
            table.remove(S.vents, i)
        else
            local w = T.hydrothermal_vent.width
            for _, a in ipairs(state.aliens) do
                if solid(a) and math.abs(a.cx - v.x) <= w / 2 + a.w / 2 then
                    state.dmgSrc = "hydrothermal_vent"
                    local hp0 = math.max(0, a.hp)
                    a.hp = a.hp - T.hydrothermal_vent.dps * D * dt
                    api.credit(state, "hydrothermal_vent", hp0 - math.max(0, a.hp))
                    if n >= 3 and require("cards").live("hydrothermal_vent") then
                        require("marks").corrode(state, a, require("cardfx").P.vent.corrode)
                    end
                end
            end
            api.biteBoss(state, v.x - w / 2, state.world.top, w, state.world.zoneBottom - state.world.top,
                T.hydrothermal_vent.dps * D * 0.3, "vent")
        end
    end
    n = tier(state, "vampire_squid")
    if n > 0 and timer(state, "vampire_squid", T.vampire_squid.every[n]) then
        state.player.invulnerable = math.max(state.player.invulnerable, T.vampire_squid.safe[n])
        for _, a in ipairs(state.aliens) do
            if solid(a) and (a.cx - px) ^ 2 + (a.cy - py) ^ 2 <= T.vampire_squid.r ^ 2 then
                api.poison(state, a)
                if n >= 3 and require("cards").live("vampire_squid") then
                    require("marks").ink(state, a, require("cardfx").P.squid.ink)
                end
            end
        end
        S.cloak = T.vampire_squid.safe[n]
        api.emit(state, "cloak", px, py, { radius = T.vampire_squid.r })
    end
    if S.cloak then
        S.cloak = S.cloak - dt
        if S.cloak <= 0 then S.cloak = nil end
    end
end

-- Each block of the tick names its item as the damage source (game.lua
-- credit); the caller's source comes back after, whatever path it took.
function Arsenal.tick(state, dt)
    local prevSrc = state.dmgSrc
    arsenalTick(state, dt)
    state.dmgSrc = prevSrc
end

return Arsenal
