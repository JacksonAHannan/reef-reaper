-- Reef Reaper -- traits: what mutations and trophies do beyond stat
-- modifiers (research/build-design.md). Pure Lua 5.1 / LuaJIT.
--
-- game.lua calls the hooks (on kill, bite, dash, eat, wave start, each tick)
-- and asks for the multipliers at the moment a hit is made. It hands this
-- module a small API once (Traits.bind) for the few things a trait does to
-- the world: rings of globs, area damage, meat, the Jaw pulse. Per-run
-- scratch lives in state.trait (Traits.reset at each run's start).

local Cards = require("cards")
local Arsenal = require("arsenal")          -- phase 5: more sources of damage
local Keystones = require("keystones")      -- phase 6: rule-changing keystones
local Families = require("families")        -- the item overhaul: families and their ranks

local Traits = {}

-- Numbers of the cards that kept an old card's behaviour (from items.lua,
-- D11), by tier where a list.
Traits.SEEKER_RANGE = 420               -- px a seeking glob (a spore) looks for a fish
Traits.REBOUNDS = { 1, 2, 3 }           -- Rebound: bounces off the sides and top
Traits.GHOST_REACH = { 1, 1.6, 1.6 }    -- Ghostwater: how far past the glob it erases shots
Traits.BLOOD_RADIUS, Traits.BLOOD_SLOW = 36, 0.5   -- a pool's radius when it gives none; how a slowed fish swims
Traits.THRASH_DELAY = 0.3               -- Thrashing Jaw: seconds between strikes
Traits.THRASH = { { 1 }, { 1.3 }, { 1, 1 } }   -- each extra strike's radius, by tier
-- The Tiger's gorge's (the owner, 2026-12-05: its width cap made II's 30%
-- wider echo the same as I's; II echoes twice instead).
Traits.THRASH_GORGE = { { 1 }, { 1, 1 }, { 1, 1 } }
Traits.COLD_FREEZE = { 1, 1.5, 1.5 }      -- Cold Light: seconds every fish freezes

-- Tuning (estimates; research/build-design.md).
Traits.RUPTURE_RADIUS, Traits.RUPTURE_DAMAGE = 60, 1   -- Rupture Cysts' bursts (R2: was 2)
Traits.HEART_MUL = 1.5                -- Heart of the Eaten: its attacks hit this much harder (was double)
-- The former trophies' numbers are lists by tier (items.lua: I, II, III).
Traits.HEART_CHARGES = { 5, 8, 8 }  -- Heart of the Eaten: doubled attacks after a dash-bite kill
Traits.LEECH_MEAT = { 40, 30, 30 }  -- Leech Barb: meat per regrown layer (once per wave)
Traits.BARRACUDA_BITES = { 3, 2, 2 } -- Barracuda Fang: bites in one dash that refund it
Traits.STILL_AFTER = 1.0            -- Still Water
Traits.STILL_DAMAGE, Traits.STILL_RATE = { 1.2, 1.4, 1.4 }, { 1.2, 1.3, 1.3 }
Traits.PLAGUE_RANGE = 90            -- Plague Carrier (Venom rank 4): how far poison spreads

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
end

local function has(state, id) return state.items and state.items[id] end
-- A card's tier (0 when not grown).
local function tier(state, id) return Cards.tier(state.items, id) end

function Traits.reset(state)
    state.trait = { hunger = 0, hungerT = 0, heart = 0, leechMeat = 0, leechUsed = false,
        dashBites = 0, still = 0, lastX = nil, lastY = nil,
        ruptures = {}, pools = {}, echoes = {} }
    state.familiars, state.shots, state.arsenal = nil, nil, nil
    Keystones.reset(state)
end

-- Meat Shield (keystones.lua): true when growth took the hit instead.
function Traits.meatShield(state) return Keystones.meatShield(state) end

local function tr(state)
    if not state.trait then Traits.reset(state) end
    return state.trait
end


-- The cards that poison or freeze fish, each from the tier at which it does
-- ("freeze" is any paralysis, a.para). (The rest of the new cards are read
-- from their text: cardfx.lua canCause.)
Traits.VENOM_SOURCES = { jellyfish_halo = 1, vampire_squid = 1, death_bloom = 3 }
Traits.FREEZE_SOURCES = { cold_light = 1 }

-- What the run provides (the creature's provides, plus what its cards grant),
-- for gating what needs a mechanic: a card's requires (cardfx.lua canCause)
-- and a stat buff's needs (statbuffs.lua allowed).
function Traits.provides(state, creatureProvides, creatureBurst)
    local p = {}
    for k, v in pairs(creatureProvides or {}) do p[k] = v end
    if creatureBurst then p.burst = true end
    -- A status opens the items that pay off against it (needs = "venom" or
    -- "freeze") once the run can cause it (the user, 2026-11-29).
    for id, minTier in pairs(Traits.VENOM_SOURCES) do
        if tier(state, id) >= minTier then p.venom = true end
    end
    for id, minTier in pairs(Traits.FREEZE_SOURCES) do
        if tier(state, id) >= minTier then p.freeze = true end
    end
    if Traits.rank(state, "SHELL", 2) then p.freeze = true end    -- Living Reef: a crack stuns
    for id in pairs(require("shots").NOT_GLOB) do
        if has(state, id) then p.glob = nil end      -- the shot type replaced the spit
    end
    return p
end

-- The sting every hit carries: the creature's own (the Glass Medusa's), or
-- nil when nothing stings. (The cards' marks are cardfx.lua's.)
function Traits.sting(state, creatureSting)
    if not creatureSting then return nil end
    local s = {}
    for k, val in pairs(creatureSting) do s[k] = val end
    return s
end

-- Whether dashing swallows shots for shells (the Deepshell, or Pearl Gullet).
function Traits.absorbs(state, creatureAbsorbs)
    return creatureAbsorbs or has(state, "pearl_gullet") or false
end

-- Whether every dash ends in a burst (the Harpoon Eel).
function Traits.dashBurst(state, creatureBurst)
    return creatureBurst or false
end

-- Swim speed each card grown in the Fins adds (Traits.mods), added: two
-- cards +40%.
Traits.FIN_SPEED = 0.2

-- Stat modifiers from the family ranks (stats.lua format).
function Traits.mods(state)
    local out = {}
    -- Each card grown in the Fins: +1 dash (the owner, 2026-12-02: "Instead
    -- of having dashes as a stat upgrade, lets have each fin part give +1
    -- dash"), and +20% swim speed (Traits.FIN_SPEED; the owner, 2026-12-08:
    -- "Have fins give a speed upgrade as well, 20% each").
    local fins = require("body").grown(state, "FINS")
    if fins > 0 then
        out[#out + 1] = { stat = "dashCharges", add = fins }
        out[#out + 1] = { stat = "moveSpeed", mul = 1 + Traits.FIN_SPEED * fins }
    end
    -- More health from the body (W70; health.lua PART_HP): each card grown there.
    for part, hp in pairs(require("health").PART_HP) do
        local n = require("body").grown(state, part)
        if n > 0 then out[#out + 1] = { stat = "hpMax", add = hp * n } end
    end
    if Traits.rank(state, "SHELL", 2) then out[#out + 1] = { stat = "chitinMax", add = require("health").LAYER } end   -- Living Reef
    if Traits.rank(state, "SHELL", 4) then out[#out + 1] = { stat = "shellMax", add = 1 } end    -- Coral Crown
    local C = require("crestfx")                                                                  -- (a banner's numbers)
    if Traits.rank(state, "LIGHT", 2) then out[#out + 1] = { stat = "lureCount", add = C.num(state, "LIGHT", 2, "lures", 1) } end    -- Abyssal Lantern
    if Traits.rank(state, "BLOOD", 2) then
        out[#out + 1] = { stat = "chainWindow", add = C.num(state, "BLOOD", 2, "frenzy", Traits.BLOOD_FRENZY) }
    end
    -- Each common Venom card grown (families.lua EACH): a hit's chance to
    -- poison, or, for a creature whose stings poison already, poison damage.
    local E, v = Families.EACH.VENOM, Families.eachCount("VENOM", state.items)
    if v > 0 then
        if require("statbuffs").stinger(state) then out[#out + 1] = { stat = "poisonMul", add = E.damage * v }
        else out[#out + 1] = { stat = "poisonChance", add = E.chance * v } end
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
    return b + Arsenal.attackBonus(state, state.arsenal and state.arsenal.slip)
end

function Traits.damageMul(state)
    local t = tr(state)
    local m = 1
    if t.heart > 0 then m = m * Traits.HEART_MUL end    -- Heart of the Eaten's window
    m = m * require("cardfx").damageMul(state)          -- Nautilus Eye (the new Eyes)
    m = m * require("trophyfx").damageMul(state)        -- the boss trophies (the flare, the stomach, the belt)
    local S = (state.stats and state.stats.damageBonus) or 0
    return m * (1 + S + Traits.generalBonus(state)) / (1 + S)
end

-- Phase 5 (arsenal.lua): what fish a makes a hit on it worth (game.lua
-- damageAlien); a hit's bleed; a hit on a boss.
-- Paralysing Light (Light rank 4): what a hit on a paralysed fish (or a
-- stunned boss: cardfx.lua partHitMul) is worth; 1 without the rank.
function Traits.paraTaken(state)
    if not Traits.rank(state, "LIGHT", 4) then return 1 end
    return require("crestfx").num(state, "LIGHT", 4, "paraTaken", Traits.STUNNING_LIGHT)
end

function Traits.hitMul(state, a)
    local m = Arsenal.hitMul(state, a, 1 + ((state.stats and state.stats.damageBonus) or 0) + Traits.generalBonus(state))
    if a.para then m = m * Traits.paraTaken(state) end                                  -- Paralysing Light
    m = m * require("marks").corrodeMul(a)                                               -- corrode stacks (the cards' and Acidic's)
    m = m * require("cardfx").hitMul(state, a)                                           -- the new Eyes' payoffs
    if a.warded then m = m * require("attackers").WARD.TAKEN end   -- a Bellshell's ward
    return m
end
function Traits.onAnyHit(state, a) Arsenal.onHit(state, a) end
function Traits.bossHitMul(state)
    return Arsenal.bossMul(state, 1 + ((state.stats and state.stats.damageBonus) or 0) + Traits.generalBonus(state))
end

-- Tempo: how much faster spit and dash regrowth run (cooldowns divide by it).
function Traits.tempo(state)
    local t = tr(state)
    local m = 1 + t.hunger                           -- Blood Meal III (cardfx.lua onEat)
    if has(state, "still_water") and t.still >= Traits.STILL_AFTER then m = m * Traits.STILL_RATE[tier(state, "still_water")] end
    m = m * require("cardfx2").tempo(state)              -- the expansion's (Calm Eye III)
    return m * Arsenal.tempo(state)
end

-- An attack used one of Heart of the Eaten's doubled charges.
function Traits.spent(state)
    local t = tr(state)
    if t.heart > 0 then t.heart = t.heart - 1 end
    Arsenal.spent(state)
end

-- Hooks -----------------------------------------------------------------------

-- A fish died (a = the fish, bite = true for the Jaw, "dash" for a dash bite).
function Traits.onKill(state, a, bite)
    local t = tr(state)
    if a.venom then
        -- Contagion (Venom rank 4): half its poison passes to the nearest fish.
        if Traits.rank(state, "VENOM", 4) and (a.venomStacks or 0) > 0 then
            local b = api.nearestFish(state, a.cx, a.cy, Traits.CONTAGION_RANGE, { [a] = true })
            if b then
                local all = require("crestfx").banner(state, "VENOM", 4)            -- (the Venom Banner: all of it)
                for _ = 1, all and a.venomStacks or math.ceil(a.venomStacks / 2) do api.poison(state, b) end
            end
        end
    end
    if Traits.rank(state, "SPORE", 2) then              -- Spore Mother
        t.sporeKills = (t.sporeKills or 0) + 1
        if t.sporeKills >= require("crestfx").num(state, "SPORE", 2, "sporeEvery", Traits.SPORE_EVERY) then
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
    Arsenal.onKill(state, a)
    Keystones.onKill(state, a)                       -- Thrall
end

-- A dash bite killed a fish.
function Traits.onBite(state, a)
    local t = tr(state)
    -- Apex Jaws (Blood rank 6; W65: every dash bite kills, so its "kills a
    -- wounded fish outright" became): the kill finishes the nearest wounded
    -- fish within the spread (cardfx.lua CardFx.SPREAD), a plain kill.
    do                                                 -- (Traits.executes asks for the rank)
        local R = require("cardfx").SPREAD
        local best, bd = nil, R * R
        for _, o in ipairs(state.aliens) do
            if o ~= a and not o.dead and api.isSolid(o) and not o.champion and Traits.executes(state, o) then
                local d = (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2
                if d <= bd then best, bd = o, d end
            end
        end
        if best then                                   -- (credited to the bite)
            local prevPlain = state.plain
            state.plain = true
            api.damageFish(state, best, best.hp * 100 + 1)
            state.plain = prevPlain
            api.emit(state, "arc", a.cx, a.cy, { tx = best.cx, ty = best.cy })
        end
    end
    if has(state, "heart_of_the_eaten") then t.heart = Traits.HEART_CHARGES[tier(state, "heart_of_the_eaten")] end
    t.dashBites = t.dashBites + 1
    if has(state, "barracuda_fang") and t.dashBites == Traits.BARRACUDA_BITES[tier(state, "barracuda_fang")] then
        Traits.refundDash(state, a.cx, a.cy)
    end
end

-- Give a dash charge back (Barracuda Fang), at (x, y). The Tiger gets half a
-- charge's worth: its share of a cooldown off the regrowing wait
-- (cardfx.lua CardFx.refundShare), not a whole charge.
function Traits.refundDash(state, x, y)
    local CardFx = require("cardfx")
    if CardFx.refundShare(state) < 1 then return CardFx.refundDash(state, 1, x, y) end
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
    Arsenal.onDash(state, api.playerCenter(state))
    require("cardfx").onDash(state, api.playerCenter(state))      -- the new Fins (cardfx.lua)
end

-- Meat was eaten (n whole pieces of growth).
function Traits.onEat(state, n)
    if n <= 0 then return end
    local t = tr(state)
    require("cardfx").onEat(state, n)                    -- Blood Meal III (the new card)
    if has(state, "leech_barb") and not t.leechUsed then
        t.leechMeat = t.leechMeat + n
        -- It heals (W52: it regrew a layer), and what it heals past full
        -- mends the chitin (W73, the owner's pick, 2026-12-08). Leech Barb
        -- III (the new card): with both full, a spare layer over the chitin
        -- instead (health.lua).
        local Health = require("health")
        local need = Health.wounded(state) or not Health.whole(state)
        local spare = tier(state, "leech_barb") >= 3 and not need
        if t.leechMeat >= Traits.LEECH_MEAT[tier(state, "leech_barb")] and (need or spare) then
            t.leechMeat, t.leechUsed = 0, true
            if spare then
                state.spare = (state.spare or 0) + 1
                local x, y = api.playerCenter(state)
                api.emit(state, "shieldup", x, y, { spare = state.spare })
            else
                local heal = Health.of(state, Health.HEAL)
                local past = math.max(0, heal - (Health.hpMax(state) - (state.hp or Health.hpMax(state))))
                api.restore(state, past, heal)
            end
        end
    end
end

function Traits.onWaveStart(state)
    local t = tr(state)
    t.leechUsed = false
    t.ruptures = {}
    t.pools, t.echoes = {}, {}
    t.crownUsed = false                                  -- Coral Crown: once a wave
    -- Turncoat Tide: the wave's first fish (the Spore Banner: its first 3)
    t.waveTurn = Traits.rank(state, "SPORE", 6) and require("crestfx").num(state, "SPORE", 6, "turncoat", 1) or false
    t.crownN = 0
    require("trophyfx").waveMend(state)                  -- (the Cranial Plate)
    Arsenal.onWaveStart(state)
    Keystones.launch(state)                              -- (the thralls shoot off: W80)
end

-- A boss fight begins: the thralls shoot off too.
function Traits.onBossStart(state) Keystones.launch(state) end

-- The wave is over (game.lua, each tick of the clear; W67): nothing rises,
-- and the thralls fall in behind you (W80).
function Traits.onClear(state) Keystones.onClear(state) end

-- The clear's end: the wave's pools, queued strikes, the arsenal's things and
-- the shot types' beam and rings go before the picks; the thralls take their
-- places behind you.
function Traits.settle(state)
    local t = state.trait
    if t then t.pools, t.echoes, t.ruptures = {}, {}, {} end
    Arsenal.settle(state)
    Keystones.settle(state)
    require("shots").settle(state)
end

-- Each simulation tick while playing.
function Traits.tick(state, dt)
    local t = tr(state)
    -- Turncoat Tide (Spore 6): the wave's first fish to arrive is turned.
    if t.waveTurn then
        for _, a in ipairs(state.aliens) do
            if api.isSolid(a) and not a.dead and not a.frenzy and a.type ~= "mothership" then
                if require("marks").turn(state, a) then
                    t.waveTurn = ((t.waveTurn == true) and 1 or t.waveTurn) - 1
                    if t.waveTurn <= 0 then t.waveTurn = false end
                    break
                end
            end
        end
    end
    -- A Jaw that regrows on its own (the Moray's: stats.jawRegen s a charge).
    -- (Tired after a rescue, it regrows nothing for a while: game.lua
    -- JAW_TIRED; the clock runs in the meat phase too.)
    if (state.jawTiredT or 0) > 0 then state.jawTiredT = math.max(0, state.jawTiredT - dt) end
    local regen = state.stats.jawRegen
    if regen and regen > 0 and (state.jawTiredT or 0) <= 0 then api.addBombCharge(state, dt / regen) end
    if t.hungerT > 0 then
        t.hungerT = t.hungerT - dt
        if t.hungerT <= 0 then t.hunger = 0 end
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
    -- The pools (the cards' acid, crushed bone, the Acid rank's): fish in a
    -- blood or bone pool slow (game.lua updateEnemy); like venom, the HP goes
    -- now and the deaths resolve after the enemy loop.
    if #t.pools > 0 then
        -- (Many pools: each looks only at the fish whose centres lie in the
        -- cells round it, in the list's order, as the scan of every fish did:
        -- Traits.poolFish; W79, 324 pools over 160 fish in a late wave.)
        local aliens = state.aliens
        local bucketed = #t.pools >= Traits.POOL_BUCKET_MIN and #aliens >= Traits.POOL_BUCKET_MIN
        if bucketed then Traits.bucketFish(aliens) end
        for i = #t.pools, 1, -1 do
            local pool = t.pools[i]
            local r2 = (pool.r or Traits.BLOOD_RADIUS) ^ 2
            pool.t = pool.t - dt
            if pool.t <= 0 then
                table.remove(t.pools, i)
            else
                if pool.swallow then api.clearShots(state, pool.x, pool.y, pool.r) end   -- Bone Crusher III
                local near, n = aliens, math.huge         -- (unbucketed: the whole list, as ipairs walks it)
                if bucketed then near, n = Traits.poolFish(aliens, pool.x, pool.y, pool.r or Traits.BLOOD_RADIUS) end
                for k = 1, n do
                    local a = near[k]
                    if a == nil then break end
                    if api.isSolid(a) and not a.dead then
                        local dx, dy = a.cx - pool.x, a.cy - pool.y
                        if dx * dx + dy * dy <= r2 then
                            if not pool.acid then a.slowT = 0.2 end       -- blood slows; acid only burns
                            if pool.wound then require("fuse").wound(state, pool, a) end   -- Razor Wake (a fusion)
                            if pool.corrode then      -- Acid Wake, Pearl Gullet III (cardfx.lua): a stack a second
                                pool.cor = pool.cor or {}
                                local c = (pool.cor[a] or 1) + dt
                                if c >= 1 then c = c - 1; require("marks").corrode(state, a, pool.corrode) end
                                pool.cor[a] = c
                            end
                            local hp0 = math.max(0, a.hp)
                            a.hp = a.hp - pool.dps * state.stats.damage * dt
                            a.plainHit = true             -- (a pool's kill is a plain kill: game.lua killAlien)
                            api.credit(state, pool.src, hp0 - math.max(0, a.hp))
                        end
                    end
                end
            end
        end
    end
    -- Plague Carrier (Venom rank 6): poison spreads on its own.
    if Traits.rank(state, "VENOM", 6) then
        t.plagueSetT = (t.plagueSetT or 0) + dt
        if t.plagueSetT >= require("crestfx").num(state, "VENOM", 6, "plagueEvery", Traits.PLAGUE_SET_EVERY) then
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
            api.jawEcho(state, e.x, e.y, e.r, e.kind, e)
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
            if tier(state, "rupture_cysts") >= 3 then
                require("cardfx").spores(state, r.x, r.y, require("cardfx").B.cysts.spores, "rupture_cysts")
            end
        end
        state.dmgSrc = prevSrc
    end
    Arsenal.tick(state, dt)                          -- phase 5
    Keystones.tick(state, dt)                        -- phase 6
end

-- Phase 2 items (items.lua; research/items-design.md) ------------------------

-- Tag a new glob with what the grown glob cards do to it (b.mods; nil when
-- none). Called by game.lua addGlob.
function Traits.decorateGlob(state, b)
    local m
    local function mods()
        m = m or {}
        return m
    end
    local n = tier(state, "rebound");  if n > 0 then mods().bounces = Traits.REBOUNDS[n] end
    n = tier(state, "ghostwater");     if n > 0 then mods().ghost = n end
    -- Slipstream III (the new card): a charged attack erases the shots it crosses.
    if tier(state, "slipstream") >= 3 and state.arsenal and (state.arsenal.slip or 0) > 0 then
        mods().ghost = mods().ghost or 1
    end
    n = tier(state, "reel_line")
    if n > 0 then
        mods().reel = { tier = n, out = 0, glob = true }   -- Reel Line (the new card): home from the edge
    end
    b.mods = m
    require("cardfx2").decorate(state, b)                -- the expansion's Spine (cardfx2.lua)
end

-- Reel Line (the new card): a glob reaching the water's edge turns for home
-- and swims back to the creature at REEL.speed, running through every fish
-- on the way (but the one it is in) for REEL.back x its damage; at III the
-- first fish it meets comes home with it (cardfx.lua). It was the Harpoon
-- Eel's harpoon's, moved here with the harpoon gone (2026-12-04).
Traits.REEL = { back = { 0.5, 0.8, 1 }, speed = 1100, home = 24 }
local function turnBack(b, keep)
    local m = b.mods
    m.reel.back, m.seek = true, nil
    b.hits = keep and { [keep] = true } or {}
    b.pierce = math.huge
    b.damage = b.damage * Traits.REEL.back[m.reel.tier]
end
-- One tick of a reeling glob. Outbound it turns at the water's edge (nil:
-- the usual flight runs); homebound it swims to the creature and is gone on
-- arrival (true or false).
function Traits.reelGlob(state, b, dt)
    local m, R, W = b.mods, Traits.REEL, state.world
    if not m.reel.back then
        local nx, ny = b.x + b.vx * dt, b.y + b.vy * dt
        local leaving = ny < W.top or ny + b.h > W.bottom or nx < 0 or nx + b.w > W.w
        if leaving then turnBack(b) else return nil end
    end
    local px, py = api.playerCenter(state)
    local cx, cy = b.x + b.w / 2, b.y + b.h / 2
    local dx, dy = px - cx, py - cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d <= R.home then return true end
    local step = math.min(d, R.speed * dt)
    b.vx, b.vy = dx / d * R.speed, dy / d * R.speed
    b.x, b.y = b.x + dx / d * step, b.y + dy / d * step
    local f = m.reel.drag                         -- Reel Line III: the fish it drags home
    if f and not f.dead then
        f.cx, f.cy = b.x + b.w / 2, b.y + b.h / 2
        f.x, f.y = f.cx - f.w / 2, f.cy - f.h / 2
    end
    return false
end

-- Move a glob that carries mods one tick (game.lua advanceShots). Returns true
-- once it has left the water.
function Traits.moveGlob(state, b, dt)
    local m, W = b.mods, state.world
    if m.reel then
        local gone = Traits.reelGlob(state, b, dt)   -- Reel Line: homebound, it swims back on its own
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
            m.target = api.nearestFish(state, x, y, Traits.SEEKER_RANGE, b.hits)
            do
                -- The boss's open part when it is nearer than any fish (small
                -- fish beside a boss pulled the shot off it), and never one
                -- this shot already went through (it circled back to it).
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
    b.x = b.x + b.vx * dt
    b.y = b.y + b.vy * dt
    if m.bounces and m.bounces > 0 then
        -- Rebound: off the side walls and the top.
        if (b.x < 0 and b.vx < 0) or (b.x + b.w > W.w and b.vx > 0) then
            b.vx, m.bounces = -b.vx, m.bounces - 1
            b.bounced = true
            api.emit(state, "rebound", b.x + b.w / 2, b.y + b.h / 2)
        elseif b.y < W.top and b.vy < 0 then
            b.vy, m.bounces = -b.vy, m.bounces - 1
            b.bounced = true
            api.emit(state, "rebound", b.x + b.w / 2, b.y + b.h / 2)
        end
    end
    return b.y + b.h < W.top or b.y > W.bottom or b.x + b.w < 0 or b.x > W.w
end

-- After the shots move: Ghostwater globs erase the enemy shots they touch
-- (Ghostwater III inks a fish). Removes in one pass after the scan, so no
-- list is walked while it shrinks.
function Traits.shotPass(state)
    local bullets = state.bullets
    local erasers = nil
    for _, b in ipairs(bullets) do
        local m = b.owner == "player" and b.mods
        if m and m.ghost then
            erasers = erasers or {}
            erasers[#erasers + 1] = b
        end
    end
    if not erasers then return end
    local any, taken = false, nil
    for _, e in ipairs(bullets) do
        if e.owner == "alien" and not e.erased then
            for _, g in ipairs(erasers) do
                local grow = (Traits.GHOST_REACH[g.mods.ghost] - 1) * g.w
                if e.x < g.x + g.w + grow and e.x + e.w > g.x - grow
                   and e.y < g.y + g.h + grow and e.y + e.h > g.y - grow then
                    e.erased, any = true, true
                    local x, y = e.x + e.w / 2, e.y + e.h / 2
                    api.emit(state, "ghost", x, y)
                    -- Ghostwater takes it: it becomes yours (ink.lua; the
                    -- owner's Ink rework, 2026-12-04); III's inks what it hits.
                    taken = taken or {}
                    taken[#taken + 1] = { x, y, g.mods.ghost == 3 }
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
    for _, q in ipairs(taken or {}) do
        local b = require("ink").shotAt(state, q[1], q[2])
        if b and q[3] then b.inkOnHit = b.inkOnHit or Traits.GHOST_INK end
    end
end
Traits.GHOST_INK = 1.5                    -- Ghostwater III: s a taken shot inks what it hits

-- The Jaw struck at (x, y) with radius r (kind "jaw", or "gorge" for the
-- Tiger's gorging bite): Thrashing Jaw queues its extra strikes (Traits.tick
-- runs them). area ({ x, y, r }), a gorging bite's: where its cards' areas
-- go (where the bite lands, the old burst's size), not the bite's length
-- round the creature.
function Traits.onJawStrike(state, x, y, r, kind, area)
    local a = area or { x = x, y = y, r = r }
    Arsenal.onJawStrike(state, a.x, a.y, a.r)                  -- Bone Crusher
    require("cardfx").onJawStrike(state, a.x, a.y, a.r, kind)  -- the new Jaw cards (cardfx.lua)
    local n = tier(state, "thrashing_jaw")
    if n <= 0 then return end
    local t = tr(state)
    for k, mul in ipairs(((kind == "gorge") and Traits.THRASH_GORGE or Traits.THRASH)[n]) do
        t.echoes[#t.echoes + 1] = { t = Traits.THRASH_DELAY * k, x = x, y = y, r = r * mul, kind = kind, mul = mul }
    end
end

-- The Eel's snap (game.lua dashBurst): n more snaps, gap s apart, the same
-- way (a Maw past the first; Traits.tick runs them with the Jaw's echoes).
function Traits.queueSnaps(state, n, gap, ang, gorge)
    local t = tr(state)
    for k = 1, n do
        t.echoes[#t.echoes + 1] = { t = gap * k, kind = "snap", ang = ang, gorge = gorge }
    end
end

-- The Jaw was used: Cold Light freezes every fish (bosses and the
-- mothership shrug it off).
function Traits.onJaw(state)
    local n = tier(state, "cold_light")
    if n <= 0 then return end
    local freeze = Traits.COLD_FREEZE
    for _, a in ipairs(state.aliens) do
        if api.isSolid(a) and not a.dead and a.type ~= "mothership" then
            a.para = math.max(a.para or 0, freeze[n])
        end
    end
    local x, y = api.playerCenter(state)
    api.emit(state, "coldlight", x, y)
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
    return Families.counts(ids, state.variants)                -- (the cards' gems, and no more: a trophy counts none)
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
                fresh[#fresh + 1] = { family = fam, rank = step }
            end
        end
    end
    state.ranks = now
    -- The run's highest rank per family (save.lua famBest: the expansion's
    -- milestones).
    local run = state.run
    if run then
        run.famPeak = run.famPeak or {}
        for fam, n in pairs(now) do
            if n > (run.famPeak[fam] or 0) then run.famPeak[fam] = n end
        end
    end
    return fresh
end

Traits.BLOOD_FRENZY = 0.8                                -- Blood rank 2: s more for a kill chain
Traits.VIRULENCE = 2                                     -- Venom rank 2: poison stacks this much higher
Traits.CONTAGION_RANGE = 160                             -- Venom rank 4: px to the fish it passes to
Traits.STUNNING_LIGHT = 1.5                              -- Light rank 4: paralysed fish take this much
Traits.WOUNDED = 0.75                                    -- Blood rank 6: below this share of its health

-- (Rank steps are 2, 4 and 6: families.lua.)
-- Virulence (Venom rank 2): how much higher poison stacks.
function Traits.venomCap(state)
    local v = Traits.rank(state, "VENOM", 2) and require("crestfx").num(state, "VENOM", 2, "virulence", Traits.VIRULENCE) or 0
    return v + require("cardfx").venomCap(state)
end

-- Apex Jaws (Blood rank 6): fish a is wounded enough to finish (W65: the
-- nearest such to a dash bite's kill: Traits.onBite).
function Traits.executes(state, a)
    return Traits.rank(state, "BLOOD", 6) and a.maxHp ~= nil and a.hp < a.maxHp * Traits.WOUNDED
end

-- Return to Sender (Shell rank 6): a swallowed shot is spat back at the
-- nearest fish.
function Traits.onSwallow(state)
    if not Traits.rank(state, "SHELL", 6) then return end
    local x, y = api.playerCenter(state)
    local a = api.nearestFish(state, x, y, 4000)
    if not a then return end
    local dx, dy = a.cx - x, a.cy - y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local speed = state.stats.bulletSpeed
    local g = api.addGlob(state, x, y, dx / d * speed, dy / d * speed, "basic", 1)
    if g and require("crestfx").banner(state, "SHELL", 6) then              -- (the Shell Banner: through 3 fish)
        g.pierce, g.hits = require("crestfx").B.sendPierce, g.hits or {}
    end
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
    -- One pool to a spot: a hit on a fish inside one of the Maw's burning
    -- pools keeps that pool burning instead of adding another (the owner's
    -- pick, 2026-12-01: a pool for every hit stacked into the hundreds,
    -- every splinter's hit one more).
    for _, pool in ipairs(t.pools) do
        if pool.src == "rank:ACID" and (pool.x - a.cx) ^ 2 + (pool.y - a.cy) ^ 2 <= pool.r * pool.r then
            pool.t = pool.life
            return
        end
    end
    local life = require("crestfx").num(state, "ACID", 2, "acidPoolTime", Traits.ACID_POOL_TIME)   -- (the Acid Banner)
    t.pools[#t.pools + 1] = { x = a.cx, y = a.cy, t = life, life = life,
        dps = Traits.ACID_POOL_DPS, acid = true, kind = "acid", src = "rank:ACID",
        r = Traits.ACID_POOL_RADIUS }
    Traits.seaPool(state, t.pools[#t.pools])
end

-- The pools' fish (W79): with many pools, the fish are put in cells of
-- POOL_CELL px by their centres once a tick, and a pool of radius r at (x, y)
-- takes the fish of the cells its square covers, in the order of the fish
-- list. Every fish within r of the centre is in them (a pool's own test, the
-- distance from the fish's centre, still decides), so each pool hurts the
-- same fish in the same order as a scan of the whole list.
Traits.POOL_CELL = 64
Traits.POOL_BUCKET_MIN = 8               -- pools and fish both at least this many: bucketed
local bucket = { cells = {}, counts = {}, used = {}, nUsed = 0 }
local nearList = {}

local function cellOf(v) return math.floor(v / Traits.POOL_CELL) end

-- Every fish of the list by the cell its centre is in (scratch reused).
function Traits.bucketFish(aliens)
    local cells, counts, used = bucket.cells, bucket.counts, bucket.used
    for k = 1, bucket.nUsed do counts[used[k]] = 0 end
    local nUsed = 0
    for i = 1, #aliens do
        local a = aliens[i]
        local key = cellOf(a.cy or 0) * 65536 + cellOf(a.cx or 0)
        local c = counts[key] or 0
        if c == 0 then
            nUsed = nUsed + 1
            used[nUsed] = key
            if not cells[key] then cells[key] = {} end
        end
        c = c + 1
        counts[key] = c
        cells[key][c] = i
    end
    bucket.nUsed = nUsed
end

-- The fish (as a list, and how many) of the cells round (x, y) out to r,
-- in the fish list's order. Valid until the next call.
function Traits.poolFish(aliens, x, y, r)
    local cells, counts = bucket.cells, bucket.counts
    local n = 0
    local c0, c1, r0, r1 = cellOf(x - r), cellOf(x + r), cellOf(y - r), cellOf(y + r)
    for row = r0, r1 do
        for col = c0, c1 do
            local key = row * 65536 + col
            local c = counts[key]
            if c and c > 0 then
                local list = cells[key]
                for m = 1, c do n = n + 1; nearList[n] = list[m] end
            end
        end
    end
    for m = n + 1, #nearList do nearList[m] = nil end
    table.sort(nearList)
    for m = 1, n do nearList[m] = aliens[nearList[m]] end
    return nearList, n
end

-- Corrosive Sea (Acid 6; the owner's pick, 2026-12-01): an acid pool lasts
-- twice as long and corrodes 1 more stack (a stack a second).
function Traits.seaPool(state, pool)
    if not (pool and pool.acid) or not Traits.rank(state, "ACID", 6) then return end
    pool.t, pool.life = pool.t * 2, pool.life * 2
    pool.corrode = (pool.corrode or 0) + require("crestfx").num(state, "ACID", 6, "seaCorrode", 1)
end

-- A shell loaded (game.lua addShell): Coral Crown (Shell 4) heals (it regrew
-- a chitin layer before W52) every 5th, once a wave, below full health.
Traits.CROWN_EVERY = 5
function Traits.onShellLoaded(state)
    if not Traits.rank(state, "SHELL", 4) then return end
    local t = tr(state)
    t.shellsLoaded = (t.shellsLoaded or 0) + 1
    local C = require("crestfx")                                         -- (the Shell Banner: every 4th, twice)
    local every = C.num(state, "SHELL", 4, "crownEvery", Traits.CROWN_EVERY)
    local times = C.num(state, "SHELL", 4, "crownTimes", 1)
    if t.shellsLoaded % every == 0 and not t.crownUsed and require("health").wounded(state) then
        t.crownN = (t.crownN or 0) + 1
        t.crownUsed = t.crownN >= times
        api.heal(state, require("health").of(state, require("health").HEAL))
    end
end

-- Apex Jaws (Blood rank 6): how much harder dash bites and the Jaw hit bosses.
function Traits.bossBiteMul(state)
    return Traits.rank(state, "BLOOD", 6) and require("crestfx").num(state, "BLOOD", 6, "apexBoss", Traits.APEX_BOSS) or 1
end

-- You cracked (any hit that lands, W73: game.lua hurtPlayer): Living Reef
-- stuns the fish around you.
function Traits.onCrack(state)
    Arsenal.onCrack(state)                               -- Spined Hide
    require("cardfx").onCrack(state)                     -- the Hide cards, Pilot Fish III (cardfx.lua)
    if not Traits.rank(state, "SHELL", 2) then return end      -- Living Reef
    local x, y = api.playerCenter(state)
    local C = require("crestfx")                                         -- (the Shell Banner: longer, wider)
    local R, para = C.num(state, "SHELL", 2, "reefR", Traits.REEF_RADIUS), C.num(state, "SHELL", 2, "reefPara", Traits.REEF_STUN)
    local r2 = R * R
    for _, a in ipairs(state.aliens) do
        if api.isSolid(a) and not a.dead and a.type ~= "mothership" and (a.cx - x) ^ 2 + (a.cy - y) ^ 2 <= r2 then
            a.para = math.max(a.para or 0, para)
        end
    end
    api.emit(state, "reefstun", x, y, { radius = R })
end

-- Bloodrush: where a lapsed kill chain falls to.
function Traits.chainFloor(state)
    if not Traits.rank(state, "BLOOD", 4) then return 0 end
    local chain = state.chain or 0
    local high = require("crestfx").num(state, "BLOOD", 4, "bloodrush", Traits.BLOODRUSH_FLOOR)   -- (the Blood Banner: 6)
    if chain >= high then return high end
    if chain >= Traits.BLOODRUSH_FLOOR then return Traits.BLOODRUSH_FLOOR end
    return 0
end

return Traits
