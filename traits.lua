-- Reef Reaper -- traits: what mutations and trophies do beyond stat
-- modifiers (research/build-design.md). Pure Lua 5.1 / LuaJIT.
--
-- game.lua calls the hooks (on kill, bite, dash, eat, wave start, each tick)
-- and asks for the multipliers at the moment a hit is made. It hands this
-- module a small API once (Traits.bind) for the few things a trait does to
-- the world: rings of globs, area damage, meat, the Jaw pulse. Per-run
-- scratch lives in state.trait (Traits.reset at each run's start).

local Upgrades = require("upgrades")
local Items = require("items")
local Arsenal = require("arsenal")          -- phase 5: more sources of damage
local Keystones = require("keystones")      -- phase 6: rule-changing keystones
local Harpoon = require("harpoon")          -- the Harpoon Eel's harpoon and its items
local Families = require("families")        -- the item overhaul: families and their ranks

local Traits = {}

-- Tuning (estimates; research/build-design.md).
Traits.VENOM_PER_STACK = 0.5        -- Venom Glands: +50% poison per stack after the first
Traits.RAZOR_REFUND = 0.10          -- Razor Fins: share of a dash's regrowth refunded per bite kill, per stack
Traits.HUNGER_STEP, Traits.HUNGER_TIME, Traits.HUNGER_CAP = 0.04, 2.0, 0.12   -- Feeding Frenzy (cap per stack)
Traits.ADRENAL_EAT = 0.01           -- Adrenal Core: Jaw charge per meat eaten, per stack
Traits.RUPTURE_CHANCE, Traits.RUPTURE_RADIUS, Traits.RUPTURE_DAMAGE = 0.1, 60, 1   -- R2: was 0.07 and 2
Traits.HEART_MUL = 1.5                -- Heart of the Eaten: its attacks hit this much harder (was double)
Traits.PLATED_PER_LAYER = 0.025     -- Plated Hide: damage per chitin layer held, per stack (was 0.06)
-- The former trophies' numbers are lists by tier (items.lua: I, II, III).
Traits.HEART_CHARGES = { 5, 8, 12 } -- Heart of the Eaten: doubled attacks after a dash-bite kill
Traits.LEECH_MEAT = { 40, 30, 20 }  -- Leech Barb: meat per regrown layer (once per wave)
Traits.RESCUE_MUL = { 2, 2.5, 3 }   -- Dying Breath
Traits.RESCUE_SAFETY = { 0.5, 0.75, 1 }
Traits.COIL_PIERCE_AT, Traits.COIL_RATE_AT, Traits.COIL_RATE = { 5, 4, 3 }, { 10, 8, 6 }, 1.3   -- Eel Coil
Traits.PUFFER_GLOBS = { 8, 12, 16 } -- Puffer Gland
Traits.BARRACUDA_BITES = { 3, 2, 1 } -- Barracuda Fang: bites in one dash that refund it
Traits.TAPEWORM_GRACE, Traits.TAPEWORM_DRAIN = 3, 1   -- Tapeworm: s without a kill, meat a second
Traits.STILL_AFTER = 1.0            -- Still Water
Traits.STILL_DAMAGE, Traits.STILL_RATE = { 1.2, 1.35, 1.5 }, { 1.2, 1.3, 1.4 }
Traits.RED_TIDE_RADIUS = { 70, 105, 140 }   -- Red Tide Vial
Traits.NUMB_CHANCE = { 0.12, 0.18, 0.24 }   -- Numbing Barbs
Traits.MADDEN_AT = { 3, 2, 1 }      -- Maddening Toxin: stings to frenzy
Traits.LAMPREY_MEAT = { 1, 2, 3 }   -- Lamprey Mouth: extra meat from a poisoned fish
Traits.PLAGUE_EVERY, Traits.PLAGUE_RANGE = 1.0, 90  -- Plague Bloom
Traits.STORM_EVERY, Traits.STORM_RADIUS, Traits.STORM_DAMAGE = 10, 150, 4      -- Storm Heart

local api = nil

-- game.lua's helpers, bound once: emit, playerCenter, spawnMeat(state, x, y),
-- addBombCharge(state, amount), fireRing(state, n), hurtAround(state, x, y,
-- r, damage), poison(state, e), pulse(state, r, damage).
-- game.lua's helpers, for the new cards' code (cardfx.lua).
function Traits.api() return api end

function Traits.bind(t)
    api = t
    require("familiars").bind(t)
    require("shots").bind(t)
    Arsenal.bind(t)
    Keystones.bind(t)
    Harpoon.bind(t)
end

local function stacks(state, id) return (state.upgrades and state.upgrades[id]) or 0 end
local function has(state, id) return state.items and state.items[id] end
-- A former trophy's tier (0 when not held).
local function tier(state, id) return Items.tier(state.items, id) end
local function evolved(state, id) return Upgrades.evolved(state.upgrades, state.items, id) end

function Traits.reset(state)
    state.trait = { hunger = 0, hungerT = 0, heart = 0, leechMeat = 0, leechUsed = false,
        sinceKill = 0, drainT = 0, dashBites = 0, still = 0, lastX = nil, lastY = nil,
        ruptures = {}, plagueT = 0, stormKills = 0, pulseDue = false, pools = {}, echoes = {}, nacre = {} }
    state.familiars, state.shots, state.arsenal = nil, nil, nil
    Keystones.reset(state)
end

-- Meat Shield (keystones.lua): true when growth took the hit instead.
function Traits.meatShield(state) return Keystones.meatShield(state) end

local function tr(state)
    if not state.trait then Traits.reset(state) end
    return state.trait
end


-- The items that poison or freeze fish, each from the tier at which it does
-- (Venom Glands, a mutation, is checked on its own). Any sting poisons, so
-- Numbing Barbs and Maddening Toxin count; "freeze" is any paralysis
-- (a.para): Numbing Barbs, Cold Light, the Cuttle Decoy's stun.
Traits.VENOM_SOURCES = { numbing_barbs = 1, maddening_toxin = 1, serrated_tooth = 1, jellyfish_halo = 1,
    vampire_squid = 1, death_bloom = 3, venom_bulb = 1 }
Traits.FREEZE_SOURCES = { numbing_barbs = 1, cold_light = 1, cuttle_decoy = 1, pinning_barb = 1 }

-- What the run provides (the creature's provides, plus what its cards grant),
-- for gating cards that need a mechanic ("needs").
function Traits.provides(state, creatureProvides, creatureBurst)
    local p = {}
    for k, v in pairs(creatureProvides or {}) do p[k] = v end
    if creatureBurst or has(state, "burst_bladder") then p.burst = true end
    -- A status opens the items that pay off against it (needs = "venom" or
    -- "freeze") once the run can cause it (the user, 2026-11-29).
    if stacks(state, "venom_glands") > 0 then p.venom = true end
    for id, minTier in pairs(Traits.VENOM_SOURCES) do
        if tier(state, id) >= minTier then p.venom = true end
    end
    for id, minTier in pairs(Traits.FREEZE_SOURCES) do
        if tier(state, id) >= minTier then p.freeze = true end
    end
    if Traits.rank(state, "SHELL", 2) then p.freeze = true end    -- Living Reef: a crack stuns
    if stacks(state, "lantern_bulb") > 0 then p.orbit = true end
    if has(state, "pearl_gullet") then p.shell = true end
    for id in pairs(Items.NOT_GLOB) do
        if has(state, id) then
            p.glob = nil                             -- the shot type replaced the spit,
            p.shottype = true                        -- but Spore Sacs and Twin Maws shape it (shots.lua)
        end
    end
    return p
end

-- The sting every hit carries: the creature's own (Glass Medusa) merged with
-- what the cards add. nil when nothing stings.
function Traits.sting(state, creatureSting)
    local v = stacks(state, "venom_glands")
    local numb, madden = has(state, "numbing_barbs"), has(state, "maddening_toxin")
    if not (creatureSting or v > 0 or numb or madden) then return nil end
    local s = {}
    for k, val in pairs(creatureSting or {}) do s[k] = val end
    if v > 0 then
        s.venom = s.venom or 3
        s.dpsMul = (s.dpsMul or 1) * (1 + Traits.VENOM_PER_STACK * (v - 1)) * ((creatureSting and creatureSting.venom) and 1.5 or 1)
    end
    if numb then s.para = (s.para or 0) + Traits.NUMB_CHANCE[tier(state, "numbing_barbs")] end
    if madden then s.frenzyAt = math.min(s.frenzyAt or math.huge, Traits.MADDEN_AT[tier(state, "maddening_toxin")]) end
    return s
end

-- Whether dashing swallows shots for shells (the Deepshell, or Pearl Gullet).
function Traits.absorbs(state, creatureAbsorbs)
    return creatureAbsorbs or has(state, "pearl_gullet") or false
end

-- Whether every dash ends in a burst (the Harpoon Eel, or Burst Bladder).
function Traits.dashBurst(state, creatureBurst)
    return creatureBurst or has(state, "burst_bladder") or false
end

-- Stat modifiers that depend on evolutions (stats.lua format).
function Traits.mods(state)
    local out = {}
    if Traits.rank(state, "SHELL", 2) then out[#out + 1] = { stat = "shieldMax", add = 1 } end   -- Living Reef
    if Traits.rank(state, "LIGHT", 2) then out[#out + 1] = { stat = "lureCount", add = 1 } end    -- Abyssal Lantern
    if Traits.rank(state, "BLOOD", 2) then out[#out + 1] = { stat = "chainWindow", add = Traits.BLOOD_FRENZY } end
    if evolved(state, "lantern_bulb") then
        out[#out + 1] = { stat = "lureDamage", mul = 2 }
    end
    return out
end

-- Multipliers asked for at the moment of a hit or a shot --------------------

-- Damage of an attack made now (globs, bursts, lure bites, shells).
-- The damage law (research/damage-scaling.md R5): the general bonuses that
-- come and go add into the run's sum (stats.damageBonus, already in
-- stats.damage), so this returns (1 + S + now) / (1 + S); a family's payoff
-- (Plated Hide; Heart of the Eaten's window) multiplies.
function Traits.generalBonus(state)
    local t = tr(state)
    local b = 0
    if has(state, "still_water") and t.still >= Traits.STILL_AFTER then
        b = b + Traits.STILL_DAMAGE[tier(state, "still_water")] - 1
    end
    return b + Arsenal.attackBonus(state, t.still, state.arsenal and state.arsenal.slip)
end

function Traits.damageMul(state)
    local t = tr(state)
    local m = 1
    local plated = stacks(state, "plated_hide")
    if plated > 0 then m = m * (1 + Traits.PLATED_PER_LAYER * plated * (state.shields or 0)) end
    if t.heart > 0 then m = m * Traits.HEART_MUL end    -- Heart of the Eaten's window
    m = m * require("cardfx").damageMul(state)          -- Nautilus Eye (the new Eyes)
    local S = (state.stats and state.stats.damageBonus) or 0
    return m * (1 + S + Traits.generalBonus(state)) / (1 + S)
end

-- Phase 5 (arsenal.lua): what fish a makes a hit on it worth (game.lua
-- damageAlien); a hit's bleed; a hit on a boss.
function Traits.hitMul(state, a)
    local m = Arsenal.hitMul(state, a, 1 + ((state.stats and state.stats.damageBonus) or 0) + Traits.generalBonus(state))
    if a.para and Traits.rank(state, "LIGHT", 3) then m = m * Traits.STUNNING_LIGHT end   -- Stunning Light
    m = m * require("statbuffs").corrodeMul(state, a)                                   -- Acidic (stat buffs)
    m = m * require("marks").corrodeMul(a)                                               -- corrode stacks (the cards' mark)
    m = m * require("cardfx").hitMul(state, a)                                           -- the new Eyes' payoffs
    if a.warded then m = m * require("attackers").WARD.TAKEN end   -- a Bellshell's ward
    return m
end
function Traits.onAnyHit(state, a) Arsenal.onHit(state, a) end
function Traits.bossHitMul(state)
    return Arsenal.bossMul(state, 1 + ((state.stats and state.stats.damageBonus) or 0) + Traits.generalBonus(state))
end

-- Frenzied Glands: how much faster you spit right now, 1.5x while swimming
-- (a spitter's; the Eel, Moray and Anglerfish read their own, alt in
-- upgrades.lua, through Upgrades.modifiers).
Traits.GLANDS_RATE = { 1.5, 1.75, 2 }       -- by tier
function Traits.spitRate(state)
    local alt = Upgrades.DEFS.rapid_fire.alt
    local n = stacks(state, "rapid_fire")
    if n > 0 and not alt[state.creatureId] and tr(state).still == 0 then
        return Traits.GLANDS_RATE[n]
    end
    return 1
end

-- Tempo: how much faster spit and dash regrowth run (cooldowns divide by it).
function Traits.tempo(state)
    local t = tr(state)
    local m = 1 + t.hunger
    local coil = tier(state, "eel_coil")
    if coil > 0 and (state.chain or 0) >= Traits.COIL_RATE_AT[coil] then m = m * Traits.COIL_RATE end
    if has(state, "still_water") and t.still >= Traits.STILL_AFTER then m = m * Traits.STILL_RATE[tier(state, "still_water")] end
    return m * Arsenal.tempo(state)
end

function Traits.extraPierce(state)
    local coil = tier(state, "eel_coil")
    local slip = Arsenal.extraPierce(state)           -- Slipstream
    if coil > 0 and (state.chain or 0) >= Traits.COIL_PIERCE_AT[coil] then return 1 + slip end
    return slip
end

-- An attack used one of Heart of the Eaten's doubled charges.
function Traits.spent(state)
    local t = tr(state)
    if t.heart > 0 then t.heart = t.heart - 1 end
    Arsenal.spent(state)
end

function Traits.rescueWindow(state, base)
    return has(state, "dying_breath") and base * Traits.RESCUE_MUL[tier(state, "dying_breath")] or base
end

function Traits.rescueSafety(state)
    return has(state, "dying_breath") and Traits.RESCUE_SAFETY[tier(state, "dying_breath")] or 0
end

-- Hooks -----------------------------------------------------------------------

-- A fish died (a = the fish, bite = true for the Jaw, "dash" for a dash bite).
function Traits.onKill(state, a, bite)
    local t = tr(state)
    t.sinceKill, t.drainT = 0, 0                    -- Tapeworm
    local cysts = stacks(state, "rupture_cysts")
    if cysts > 0 and state.rng:random() < Traits.RUPTURE_CHANCE * cysts then
        t.ruptures[#t.ruptures + 1] = { x = a.cx, y = a.cy }        -- burst next tick (it can chain)
    end
    if a.venom then
        for _ = 1, Traits.LAMPREY_MEAT[tier(state, "lamprey_mouth")] or 0 do api.spawnMeat(state, a.cx, a.cy, a.type) end
        if has(state, "red_tide_vial") and not require("cards").live("red_tide_vial") then   -- (the new card: cardfx.lua)
            api.poisonAround(state, a.cx, a.cy, Traits.RED_TIDE_RADIUS[tier(state, "red_tide_vial")])
        end
        -- Contagion (Venom rank 4): half its poison passes to the nearest fish.
        if Traits.rank(state, "VENOM", 3) and (a.venomStacks or 0) > 0 then
            local b = api.nearestFish(state, a.cx, a.cy, Traits.CONTAGION_RANGE, { [a] = true })
            if b then
                for _ = 1, math.ceil(a.venomStacks / 2) do api.poison(state, b) end
            end
        end
    end
    if Traits.rank(state, "SPORE", 2) then              -- Spore Mother
        t.sporeKills = (t.sporeKills or 0) + 1
        if t.sporeKills >= Traits.SPORE_EVERY then
            t.sporeKills = 0
            local x, y = api.playerCenter(state)
            local speed = state.stats.bulletSpeed * 0.7
            for k = 1, Traits.SPORE_COUNT do
                local ang = (k - (Traits.SPORE_COUNT + 1) / 2) * 0.6
                local g = api.addGlob(state, x, y - 16, math.sin(ang) * speed, -math.cos(ang) * speed, "spread", 1)
                g.src = "set:SPORE"                       -- Spore Mother
                g.mods = g.mods or {}
                g.mods.seek, g.mods.eggs = Traits.SPORE_SEEK, nil
            end
            api.emit(state, "sporemother", x, y)
        end
    end
    local blood = tier(state, "blood_in_the_water")
    -- Pools stack freely, with no shared limit (the design review, 2026-11-30).
    if blood > 0 then
        t.pools[#t.pools + 1] = { x = a.cx, y = a.cy, t = Items.BLOOD_TIME[blood], life = Items.BLOOD_TIME[blood],
            dps = Items.BLOOD_DPS[blood], kind = "blood", src = "blood_in_the_water" }
    end
    if evolved(state, "adrenal_core") then
        t.stormKills = t.stormKills + 1
        if t.stormKills >= Traits.STORM_EVERY then
            -- The pulse goes off next tick (Traits.tick): it kills fish and
            -- wipes shots, and this kill may be mid-way through a loop over
            -- either (a crash the balance bot found).
            t.stormKills = 0
            t.pulseDue = true
        end
    end
    Arsenal.onKill(state, a)
    Keystones.onKill(state, a)                       -- Thrall
end

-- A dash bite killed a fish.
function Traits.onBite(state, a)
    local t = tr(state)
    local razor = stacks(state, "razor_fins")
    -- Razor Fins: the regrowing charge nearest done gets its refund.
    local regen = state.dashRegen
    if razor > 0 and regen and #regen > 0 then
        local at = 1
        for i, s in ipairs(regen) do if s < regen[at] then at = i end end
        regen[at] = math.max(0, regen[at] - state.stats.dashCooldown * Traits.RAZOR_REFUND * razor)
        state.dashCooldown = regen[at]
    end
    if has(state, "heart_of_the_eaten") then t.heart = Traits.HEART_CHARGES[tier(state, "heart_of_the_eaten")] end
    t.dashBites = t.dashBites + 1
    local bites = require("cards").live("barracuda_fang") and require("cardfx").F.barracuda.bites
        or Traits.BARRACUDA_BITES                    -- (the new card: III keeps II's 2)
    if has(state, "barracuda_fang") and t.dashBites == bites[tier(state, "barracuda_fang")] then
        Traits.refundDash(state, a.cx, a.cy)
    end
end

-- Give a dash charge back (Barracuda Fang, Blood Line), at (x, y).
function Traits.refundDash(state, x, y)
    state.dashCharges = math.min(state.stats.dashCharges, state.dashCharges + 1)
    -- The charge given back stops the regrowth furthest off.
    local regen = state.dashRegen
    if regen and #regen > 0 and state.dashCharges + #regen > state.stats.dashCharges then
        local at = 1
        for i, s in ipairs(regen) do if s > regen[at] then at = i end end
        table.remove(regen, at)
    end
    api.emit(state, "refund", x, y)
end

-- A running dash was cut short by the next one (game.lua DASH_CHAIN): its
-- end effects (Ink Mines, Quill Trail) land where it was cut.
function Traits.onDashCut(state)
    if state.arsenal and state.arsenal.dashFrom then Arsenal.onDashEnd(state) end
end

-- A dash began.
function Traits.onDash(state)
    local t = tr(state)
    t.dashBites = 0
    t.still = 0
    if has(state, "puffer_gland") and state.weapon then
        local prevSrc = state.dmgSrc
        state.dmgSrc = "puffer_gland"
        api.fireRing(state, Traits.PUFFER_GLOBS[tier(state, "puffer_gland")])
        state.dmgSrc = prevSrc
    end
    Arsenal.onDash(state, api.playerCenter(state))
    require("cardfx").onDash(state, api.playerCenter(state))      -- the new Fins (cardfx.lua)
end

-- Meat was eaten (n whole pieces of growth).
function Traits.onEat(state, n)
    if n <= 0 then return end
    local t = tr(state)
    local hunger = stacks(state, "feeding_frenzy")
    if hunger > 0 then
        local cap = Traits.HUNGER_CAP * hunger * (evolved(state, "feeding_frenzy") and 2 or 1)
        t.hunger = math.min(cap, t.hunger + Traits.HUNGER_STEP * n)
        t.hungerT = Traits.HUNGER_TIME
    end
    local adrenal = stacks(state, "adrenal_core")
    if adrenal > 0 then api.addBombCharge(state, Traits.ADRENAL_EAT * adrenal * n) end
    require("cardfx").onEat(state, n)                    -- Feeding Frenzy III (the new card)
    if has(state, "leech_barb") and not t.leechUsed then
        t.leechMeat = t.leechMeat + n
        -- Leech Barb III (the new card): at full chitin, a spare layer instead.
        local spare = tier(state, "leech_barb") >= 3 and require("cards").live("leech_barb")
            and state.shields == state.stats.shieldMax
        if t.leechMeat >= Traits.LEECH_MEAT[tier(state, "leech_barb")] and (state.shields < state.stats.shieldMax or spare) then
            t.leechMeat, t.leechUsed = 0, true
            state.shields = state.shields + 1
            local x, y = api.playerCenter(state)
            api.emit(state, "shieldup", x, y, { shields = state.shields })
        end
    end
end

function Traits.onWaveStart(state)
    local t = tr(state)
    t.leechUsed = false
    t.ruptures = {}
    t.pulseDue = false
    t.pools, t.echoes = {}, {}
    t.phantomUsed = false
    Arsenal.onWaveStart(state)
end

-- Each simulation tick while playing.
function Traits.tick(state, dt)
    local t = tr(state)
    -- A Jaw that regrows on its own (the Moray's: stats.jawRegen s a charge).
    local regen = state.stats.jawRegen
    if regen and regen > 0 then api.addBombCharge(state, dt / regen) end
    if t.hungerT > 0 then
        t.hungerT = t.hungerT - dt
        if t.hungerT <= 0 then t.hunger = 0 end
    end
    -- Tapeworm (its downside back, the user's playtest notes): after a while
    -- without a kill, growth drains, unless Endless Hunger has evolved. Only
    -- while fish are there to kill: not in a boss fight (no kills there) nor
    -- in the meat collection after a clear.
    if has(state, "tapeworm") and not evolved(state, "feeding_frenzy")
       and state.mode == "playing" and not state.boss then
        t.sinceKill = t.sinceKill + dt
        if t.sinceKill >= Traits.TAPEWORM_GRACE then
            t.drainT = t.drainT + dt
            while t.drainT >= 1 / Traits.TAPEWORM_DRAIN do
                t.drainT = t.drainT - 1 / Traits.TAPEWORM_DRAIN
                if state.xp > 0 then state.xp = state.xp - 1 end
            end
        end
    end
    -- Still Water: stillness since the creature last moved (or dashed).
    local p = state.player
    if p and p.x then
        if t.lastX and math.abs(p.x - t.lastX) + math.abs(p.y - t.lastY) > 0.5 then
            t.still = 0
        else
            t.still = t.still + dt
        end
        t.lastX, t.lastY = p.x, p.y
    end
    -- Blood in the Water: fish in a pool slow (game.lua updateEnemy) and bleed;
    -- like venom, the HP goes now and the deaths resolve after the enemy loop.
    if #t.pools > 0 then
        for i = #t.pools, 1, -1 do
            local pool = t.pools[i]
            local r2 = (pool.r or Items.BLOOD_RADIUS) ^ 2
            pool.t = pool.t - dt
            if pool.t <= 0 then
                table.remove(t.pools, i)
            else
                if pool.swallow then api.clearShots(state, pool.x, pool.y, pool.r) end   -- Bone Crusher III
                for _, a in ipairs(state.aliens) do
                    if api.isSolid(a) and not a.dead then
                        local dx, dy = a.cx - pool.x, a.cy - pool.y
                        if dx * dx + dy * dy <= r2 then
                            if not pool.acid then a.slowT = 0.2 end       -- blood slows; acid only burns
                            if pool.corrode then      -- Acid Wake, Pearl Gullet III (cardfx.lua): a stack a second
                                pool.cor = pool.cor or {}
                                local c = (pool.cor[a] or 1) + dt
                                if c >= 1 then c = c - 1; require("marks").corrode(state, a, pool.corrode) end
                                pool.cor[a] = c
                            end
                            local hp0 = math.max(0, a.hp)
                            a.hp = a.hp - pool.dps * state.stats.damage * dt
                            api.credit(state, pool.src, hp0 - math.max(0, a.hp))
                        end
                    end
                end
            end
        end
    end
    -- Plague Carrier (Venom rank 6): poison spreads on its own.
    if Traits.rank(state, "VENOM", 4) then
        t.plagueSetT = (t.plagueSetT or 0) + dt
        if t.plagueSetT >= Traits.PLAGUE_SET_EVERY then
            t.plagueSetT = 0
            api.spreadPoison(state, Traits.PLAGUE_RANGE)
        end
    end
    -- Thrashing Jaw: the Jaw's extra strikes, each in its turn.
    for i = #t.echoes, 1, -1 do
        local e = t.echoes[i]
        e.t = e.t - dt
        if e.t <= 0 then
            table.remove(t.echoes, i)
            api.jawEcho(state, e.x, e.y, e.r, e.kind)
        end
    end
    -- Storm Heart: a pulse set off last tick goes off now.
    if t.pulseDue then
        t.pulseDue = false
        api.pulse(state, Traits.STORM_RADIUS, state.stats.damage * Traits.STORM_DAMAGE)
    end
    -- Nacre Bulwark: a cracked layer regrows, and its spines fly again.
    if #t.nacre > 0 then
        for i = #t.nacre, 1, -1 do
            t.nacre[i] = t.nacre[i] - dt
            if t.nacre[i] <= 0 then
                table.remove(t.nacre, i)
                if state.shields < state.stats.shieldMax then
                    state.shields = state.shields + 1
                    local x, y = api.playerCenter(state)
                    api.emit(state, "shieldup", x, y, { shields = state.shields })
                    Arsenal.onCrack(state)                   -- Spined Hide's ring, again
                end
            end
        end
    end
    -- Rupture Cysts: last tick's ruptures burst now (a rupture's kills may
    -- queue more, for next tick: a chain reaction, never a loop).
    if #t.ruptures > 0 then
        local list = t.ruptures
        t.ruptures = {}
        local prevSrc = state.dmgSrc
        state.dmgSrc = "rupture_cysts"
        for _, r in ipairs(list) do
            api.hurtAround(state, r.x, r.y, Traits.RUPTURE_RADIUS, state.stats.damage * Traits.RUPTURE_DAMAGE)
            api.emit(state, "rupture", r.x, r.y, { radius = Traits.RUPTURE_RADIUS })
            -- Rupture Cysts III (the new card): each throws 3 hunting spores.
            if tier(state, "rupture_cysts") >= 3 and require("cards").live("rupture_cysts") then
                require("cardfx").spores(state, r.x, r.y, require("cardfx").B.cysts.spores, "rupture_cysts")
            end
            -- Cascade Burst (Rupture Cysts + Puffer Gland): a ring of globs too.
            if evolved(state, "rupture_cysts") then
                local sp = state.stats.bulletSpeed * Traits.CASCADE_SPEED
                for k = 1, Traits.CASCADE_GLOBS do
                    local ang = (k - 0.5) / Traits.CASCADE_GLOBS * 2 * math.pi
                    api.addGlob(state, r.x, r.y, math.cos(ang) * sp, math.sin(ang) * sp, "spread", Traits.CASCADE_DAMAGE)
                end
            end
        end
        state.dmgSrc = prevSrc
    end
    -- Plague Bloom: poison leaps to the nearest clean neighbour each second.
    if evolved(state, "venom_glands") then
        t.plagueT = t.plagueT + dt
        if t.plagueT >= Traits.PLAGUE_EVERY then
            t.plagueT = 0
            api.spreadPoison(state, Traits.PLAGUE_RANGE)
        end
    end
    -- Abyssal Constellation: lures eat the meat they touch.
    if evolved(state, "lantern_bulb") then api.luresEat(state) end
    Arsenal.tick(state, dt)                          -- phase 5
    Keystones.tick(state, dt)                        -- phase 6
end

-- Phase 2 items (items.lua; research/items-design.md) ------------------------

-- Tag a new glob with what the held glob items do to it (b.mods; nil when
-- none). Called by game.lua addGlob.
function Traits.decorateGlob(state, b)
    local m
    local function mods()
        m = m or {}
        return m
    end
    local n = tier(state, "seeker_barbs");  if n > 0 then mods().seek = Items.SEEKER_TURN[n] end
    n = tier(state, "eel_wave")
    if n > 0 then
        local w = b.w * Items.WAVE_WIDTH[n]
        b.x, b.w = b.x - (w - b.w) / 2, w
        mods().wave = { cx = b.x + b.w / 2, t = 0 }
    end
    n = tier(state, "rebound");        if n > 0 then mods().bounces = Items.REBOUNDS[n] end
    n = tier(state, "brood_sacs");     if n > 0 then mods().brood = Items.BROOD_SPLIT[n] end
    n = tier(state, "arc_nerve")
    if n > 0 and not require("cards").live("arc_nerve") then mods().arc = Items.ARC_JUMPS[n] end   -- (live: cardfx.lua)
    n = tier(state, "caustic_burst");  if n > 0 then mods().caustic = n end
    n = tier(state, "ghostwater");     if n > 0 then mods().ghost = n end
    -- Slipstream III (the new card): a charged attack erases the shots it crosses.
    if tier(state, "slipstream") >= 3 and require("cards").live("slipstream")
       and state.arsenal and (state.arsenal.slip or 0) > 0 then mods().ghost = mods().ghost or 1 end
    n = tier(state, "orbit_eggs");     if n > 0 then mods().eggs = Items.EGG_TIME[n] end
    n = tier(state, "reel_line")
    if n > 0 and not b.harpoon and require("cards").live("reel_line") then
        mods().reel = { tier = n, out = 0, glob = true }   -- Reel Line (the new card): home from the edge
    end
    b.mods = m
end

-- Move a glob that carries mods one tick (game.lua advanceShots). Returns true
-- once it has left the water.
function Traits.moveGlob(state, b, dt)
    local m, W = b.mods, state.world
    if m.egg then
        -- Orbit Eggs: circling the creature until its time runs out.
        m.egg = m.egg - dt
        if m.egg <= 0 then return true end
        local px, py = api.playerCenter(state)
        m.angle = m.angle + Items.EGG_SPIN * dt
        b.x = px + math.cos(m.angle) * Items.EGG_ORBIT - b.w / 2
        b.y = py + math.sin(m.angle) * Items.EGG_ORBIT - b.h / 2
        return false
    end
    if m.reel then
        -- Reel Line (harpoon.lua): homebound, it swims back on its own.
        local gone = Harpoon.reel(state, b, dt)
        if gone ~= nil then return gone end
    end
    if m.seek then
        -- Seeker Barbs: turn toward the nearest fish, at most m.seek rad/s.
        -- Not one a piercing shot already went through (it circled back to
        -- them). Every homing shot homes on a boss's open part too (the user,
        -- playtest 2026-11-29: "Homing shots should home onto the vulnerable
        -- parts of a boss").
        m.seekT = (m.seekT or 0) - dt
        if m.seekT <= 0 or (m.target and m.target.dead) or (m.target and b.hits and b.hits[m.target]) then
            local x, y = b.x + b.w / 2, b.y + b.h / 2
            m.target = api.nearestFish(state, x, y, Items.SEEKER_RANGE, b.hits)
            do
                -- The boss's open part when it is nearer than any fish (small
                -- fish beside a boss pulled the harpoon off it), and never one
                -- this harpoon already went through (it circled back to it).
                local bx, by, part = api.bossAim(state, x, y)
                local f = m.target
                local df = f and ((f.cx - x) ^ 2 + (f.cy - y) ^ 2) or math.huge
                if bx and not (b.hits and b.hits[part]) and (bx - x) ^ 2 + (by - y) ^ 2 < df then
                    m.target = { cx = bx, cy = by }
                end
            end
            m.seekT = 0.15
        end
        local tg = m.target
        if tg and not tg.dead then
            local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
            local cur = math.atan2(b.vy, b.vx)
            local want = math.atan2(tg.cy - (b.y + b.h / 2), tg.cx - (b.x + b.w / 2))
            local diff = (want - cur + math.pi) % (2 * math.pi) - math.pi
            local turn = m.seek * dt
            if diff > turn then diff = turn elseif diff < -turn then diff = -turn end
            b.vx, b.vy = math.cos(cur + diff) * speed, math.sin(cur + diff) * speed
        end
    end
    if m.wave then
        -- Eel Wave: weave about a centre line that flies on.
        m.wave.cx = m.wave.cx + b.vx * dt
        m.wave.t = m.wave.t + dt
        b.x = m.wave.cx + math.sin(m.wave.t * Items.WAVE_FREQ) * Items.WAVE_AMP - b.w / 2
    else
        b.x = b.x + b.vx * dt
    end
    b.y = b.y + b.vy * dt
    if m.bounces and m.bounces > 0 then
        -- Rebound: off the side walls and the top.
        if (b.x < 0 and b.vx < 0) or (b.x + b.w > W.w and b.vx > 0) then
            b.vx, m.bounces = -b.vx, m.bounces - 1
            b.bounced = true
            if m.wave then m.wave.cx = math.max(0, math.min(W.w, m.wave.cx)) end
            api.emit(state, "rebound", b.x + b.w / 2, b.y + b.h / 2)
        elseif b.y < W.top and b.vy < 0 then
            b.vy, m.bounces = -b.vy, m.bounces - 1
            b.bounced = true
            api.emit(state, "rebound", b.x + b.w / 2, b.y + b.h / 2)
        end
    end
    if m.eggs and b.y + b.h < W.top and b.vy < 0 and (state.eggCount or 0) < Items.EGG_MAX then
        -- Orbit Eggs: off the top, it comes back to circle the creature.
        m.egg, m.eggs, m.angle = m.eggs, nil, state.rng:random() * 2 * math.pi
        state.eggCount = (state.eggCount or 0) + 1
        api.emit(state, "egg", b.x + b.w / 2, W.top)
        return false
    end
    return b.y + b.h < W.top or b.y > W.bottom or b.x + b.w < 0 or b.x > W.w
end

-- A glob with mods hit fish a (game.lua's shot pass, after its damage). What
-- this damages it finds afresh by identity (api.damageFish), as Skewer's
-- splash does; it never removes a shot, so the pass over the shots holds.
function Traits.onGlobHit(state, b, a)
    local m = b.mods
    -- What the glob's procs (arcs, splashes, brood) key off: its damage
    -- without the Spitfin's volley x (direct fire only; research/damage-scaling.md R1).
    local damage = (b.damage or 1) / (b.volley or 1)
    if m.arc then
        -- Arc Nerve: the hit jumps on, fish to fish.
        local from, hit = a, { [a] = true }
        for _ = 1, m.arc do
            local nxt = api.nearestFish(state, from.cx, from.cy, Items.ARC_RANGE, hit)
            if not nxt then break end
            hit[nxt] = true
            api.emit(state, "arc", from.cx, from.cy, { tx = nxt.cx, ty = nxt.cy })
            api.damageFish(state, nxt, damage * Items.ARC_SHARE)
            from = nxt
        end
    end
    if m.caustic then
        local r = Items.CAUSTIC_RADIUS[m.caustic]
        local prevSrc = state.dmgSrc
        state.dmgSrc = "caustic_burst"
        api.hurtAround(state, a.cx, a.cy, r, damage * Items.CAUSTIC_SHARE[m.caustic], a)
        state.dmgSrc = prevSrc
        api.emit(state, "caustic", a.cx, a.cy, { radius = r })
    end
    if m.brood and a.dead then
        -- Brood Sacs: a fan of small globs out of the kill (they do not split).
        local n = m.brood
        local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
        local heading = b.harpoon and math.atan2(b.vy, b.vx) or -math.pi / 2
        for k = 1, n do
            local ang = heading + (k - (n + 1) / 2) * 0.5
            local c = api.addGlob(state, a.cx, a.cy - 6, math.cos(ang) * speed, math.sin(ang) * speed, "spread",
                Items.BROOD_SHARE * damage / math.max(1e-9, state.stats.damage))
            c.src = "brood_sacs"
            if c.mods then c.mods.brood = nil end
        end
        api.emit(state, "brood", a.cx, a.cy, { fish = "glob" })
    end
    if b.harpoon then Harpoon.onFishHit(state, b, a) end
end

-- After the shots move: Ghostwater globs and Orbit Eggs erase the enemy shots
-- they touch (Ghostwater III turns them to meat). Removes in one pass after
-- the scan, so no list is walked while it shrinks.
function Traits.shotPass(state)
    local bullets = state.bullets
    local erasers, eggs = nil, 0
    for _, b in ipairs(bullets) do
        local m = b.owner == "player" and b.mods
        if m then
            if m.egg then eggs = eggs + 1 end
            if m.ghost or m.egg then
                erasers = erasers or {}
                erasers[#erasers + 1] = b
            end
        end
    end
    state.eggCount = eggs
    if not erasers then return end
    local any = false
    for _, e in ipairs(bullets) do
        if e.owner == "alien" and not e.erased then
            for _, g in ipairs(erasers) do
                local grow = g.mods.ghost and (Items.GHOST_REACH[g.mods.ghost] - 1) * g.w or 0
                if e.x < g.x + g.w + grow and e.x + e.w > g.x - grow
                   and e.y < g.y + g.h + grow and e.y + e.h > g.y - grow then
                    e.erased, any = true, true
                    local x, y = e.x + e.w / 2, e.y + e.h / 2
                    api.emit(state, "ghost", x, y)
                    if g.mods.ghost == 3 then
                        if require("cards").live("ghostwater") then
                            -- Ghostwater III (the new card): the erased shot inks the fish nearest it.
                            local o = api.nearestFish(state, x, y, 400, nil)
                            if o then require("marks").ink(state, o, 1.5) end
                        else
                            api.spawnMeat(state, x, y, "drone")
                        end
                    end
                    break
                end
            end
        end
    end
    if not any then return end
    local kept = 0
    for i = 1, #bullets do
        local b = bullets[i]
        if not b.erased then
            kept = kept + 1
            bullets[kept] = b
        end
    end
    for i = #bullets, kept + 1, -1 do bullets[i] = nil end
end

-- The Jaw struck at (x, y) with radius r (kind "jaw", or "gorge" for a gorge
-- burst): Thrashing Jaw queues its extra strikes (Traits.tick runs them).
function Traits.onJawStrike(state, x, y, r, kind)
    Arsenal.onJawStrike(state, x, y, r)                  -- Bone Crusher
    require("cardfx").onJawStrike(state, x, y, r, kind)  -- the new Jaw cards (cardfx.lua)
    local n = tier(state, "thrashing_jaw")
    if n <= 0 then return end
    local t = tr(state)
    for k, mul in ipairs(Items.THRASH[n]) do
        t.echoes[#t.echoes + 1] = { t = Items.THRASH_DELAY * k, x = x, y = y, r = r * mul, kind = kind }
    end
end

-- The Jaw was used: Cold Light freezes every fish (bosses and the
-- mothership shrug it off).
function Traits.onJaw(state)
    Arsenal.onJaw(state)                                 -- Jaw Volley
    local n = tier(state, "cold_light")
    if n <= 0 then return end
    local freeze = require("cards").live("cold_light") and require("cardfx").T.cold.freeze or Items.COLD_FREEZE
    for _, a in ipairs(state.aliens) do
        if api.isSolid(a) and not a.dead and a.type ~= "mothership" then
            a.para = math.max(a.para or 0, freeze[n])
        end
    end
    local x, y = api.playerCenter(state)
    api.emit(state, "coldlight", x, y)
end

-- Death Roll: how much further a dash bites.
function Traits.rollReach(state)
    local n = tier(state, "death_roll")
    return (n > 0) and Items.ROLL_REACH[n] or 0
end

-- The familiars, once a tick (familiars.lua).
function Traits.familiars(state, dt)
    require("familiars").update(state, dt)
end

-- The shot types (shots.lua): the attack instead of a volley when one is
-- held (returns true), its cycle, and its tick.
function Traits.fireShot(state)
    return require("shots").fire(state)
end
function Traits.shotCycle(state)
    return require("shots").cycle(state)
end
function Traits.shotsTick(state, dt)
    require("shots").update(state, dt)
end

-- Family ranks (the item overhaul, phase 2; families.lua) ------
-- A family's rank is how many of its cards the run has grown (a bridge card
-- counts for both its families, a holographic card twice). Ranks 2, 4 and 6
-- each add a rule (Families.RANKS); they replace the old tag sets, whose
-- bonuses became rank rules. state.ranks ({ [family] = count }) is rebuilt
-- with the stats (game.lua applyUpgrades), and a rank just reached is
-- announced ("rank").
function Traits.familyCounts(state)
    local ids = {}
    for id, n in pairs(state.upgrades or {}) do if n > 0 then ids[#ids + 1] = id end end
    for id in pairs(state.items or {}) do ids[#ids + 1] = id end
    return Families.counts(ids, state.variants)
end

-- Whether family fam has reached rank step (2, 4 or 6).
function Traits.rank(state, fam, step)
    return ((state.ranks and state.ranks[fam]) or 0) >= step
end

-- Rebuild state.ranks; returns the rank rules just reached, as
-- { family, rank, name }.
function Traits.refreshRanks(state)
    local now = Traits.familyCounts(state)
    local before = state.ranks or {}
    local fresh = {}
    for _, fam in ipairs(Families.ORDER) do
        local R = Families.RANKS[fam] or {}
        for _, step in ipairs(Families.RANK_STEPS) do
            if R[step] and (now[fam] or 0) >= step and (before[fam] or 0) < step then
                fresh[#fresh + 1] = { family = fam, rank = step, name = R[step].name }
            end
        end
    end
    state.ranks = now
    return fresh
end

Traits.BLOOD_FRENZY = 0.8                                -- Blood rank 2: s more for a kill chain
Traits.VIRULENCE = 2                                     -- Venom rank 2: poison stacks this much higher
Traits.CONTAGION_RANGE = 160                             -- Venom rank 4: px to the fish it passes to
Traits.STUNNING_LIGHT = 1.5                              -- Light rank 4: paralysed fish take this much
Traits.WOUNDED = 0.75                                    -- Blood rank 6: below this share of its health

-- (Rank steps are 2, 3 and 4: families.lua.)
-- Virulence (Venom rank 2): how much higher poison stacks.
function Traits.venomCap(state)
    return (Traits.rank(state, "VENOM", 2) and Traits.VIRULENCE or 0) + require("cardfx").venomCap(state)
end

-- Apex Jaws (Blood rank 6): a dash bite kills fish a outright when wounded.
function Traits.executes(state, a)
    return Traits.rank(state, "BLOOD", 4) and a.maxHp ~= nil and a.hp < a.maxHp * Traits.WOUNDED
end

-- Return to Sender (Shell rank 6): a swallowed shot is spat back at the
-- nearest fish.
function Traits.onSwallow(state)
    if not Traits.rank(state, "SHELL", 4) then return end
    local x, y = api.playerCenter(state)
    local a = api.nearestFish(state, x, y, 4000)
    if not a then return end
    local dx, dy = a.cx - x, a.cy - y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local speed = state.stats.bulletSpeed
    api.addGlob(state, x, y, dx / d * speed, dy / d * speed, "basic", 1)
    api.emit(state, "sendback", x, y)
end
-- Corrosive Maw: s, damage a second (share), px. Bigger and longer since the
-- user's playtest notes (2026-11-29: "Poison clouds need to be bigger and
-- linger longer"); it was 1 s in 36 px.
Traits.ACID_POOL_TIME, Traits.ACID_POOL_DPS, Traits.ACID_POOL_RADIUS = 2.5, 1, 56
Traits.APEX_BOSS = 2                                     -- Apex Jaws
Traits.REEF_STUN, Traits.REEF_RADIUS = 1, 220            -- Living Reef
Traits.BLOODRUSH_FLOOR = 3                               -- Bloodrush
Traits.SPORE_EVERY, Traits.SPORE_COUNT, Traits.SPORE_SEEK = 8, 3, 6   -- Spore Mother
Traits.PLAGUE_SET_EVERY = 2                              -- Plague Carrier

-- Any hit of yours on fish a (globs, and the shot types): Corrosive Maw's
-- acid pool (Acid rank 2).
function Traits.onHit(state, a)
    require("statbuffs").onHit(state, a, function(s, f) if not f.dead then api.poison(s, f) end end)   -- Venomous, Acidic
    if not Traits.rank(state, "ACID", 2) then return end
    local t = tr(state)
    t.pools[#t.pools + 1] = { x = a.cx, y = a.cy, t = Traits.ACID_POOL_TIME, life = Traits.ACID_POOL_TIME,
        dps = Traits.ACID_POOL_DPS, acid = true, kind = "acid", src = "rank:ACID",
        r = Traits.ACID_POOL_RADIUS }
end

-- Apex Jaws (Blood rank 6): how much harder dash bites and the Jaw hit bosses.
function Traits.bossBiteMul(state)
    return Traits.rank(state, "BLOOD", 4) and Traits.APEX_BOSS or 1
end

-- A chitin layer cracked: Living Reef stuns the fish around you.
-- Cascade Burst's ring, and Nacre Bulwark's regrowth.
Traits.CASCADE_GLOBS, Traits.CASCADE_SPEED, Traits.CASCADE_DAMAGE = 6, 0.7, 0.6
Traits.NACRE_REGROW = 12

function Traits.onCrack(state)
    Arsenal.onCrack(state)                               -- Spined Hide
    require("cardfx").onCrack(state)                     -- Pilot Fish III (cardfx.lua)
    -- Nacre Bulwark (Plated Hide + Spined Hide): the cracked layer regrows.
    if evolved(state, "plated_hide") then
        local t = tr(state)
        t.nacre[#t.nacre + 1] = Traits.NACRE_REGROW
    end
    if not Traits.rank(state, "SHELL", 2) then return end      -- Living Reef
    local x, y = api.playerCenter(state)
    local r2 = Traits.REEF_RADIUS * Traits.REEF_RADIUS
    for _, a in ipairs(state.aliens) do
        if api.isSolid(a) and not a.dead and a.type ~= "mothership" and (a.cx - x) ^ 2 + (a.cy - y) ^ 2 <= r2 then
            a.para = math.max(a.para or 0, Traits.REEF_STUN)
        end
    end
    api.emit(state, "reefstun", x, y, { radius = Traits.REEF_RADIUS })
end

-- Bloodrush: where a lapsed kill chain falls to.
function Traits.chainFloor(state)
    if Traits.rank(state, "BLOOD", 3) and (state.chain or 0) >= Traits.BLOODRUSH_FLOOR then return Traits.BLOODRUSH_FLOOR end
    return 0
end

-- Phantom: the first hit each wave passes through you. True when it did.
function Traits.phantom(state)
    if not Traits.rank(state, "INK", 2) then return false end
    local t = tr(state)
    if t.phantomUsed then return false end
    t.phantomUsed = true
    local x, y = api.playerCenter(state)
    state.player.invulnerable = math.max(state.player.invulnerable, 0.6)
    api.emit(state, "phantom", x, y)
    return true
end

return Traits
