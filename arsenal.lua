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

local Cards = require("cards")
local DmgFeed = require("dmgfeed")

local Arsenal = {}
local api

function Arsenal.bind(t)
    api = t
end

-- Tuning by tier ({ I, II, III }) or flat.
Arsenal.T = {
    stinging_cells = { r = { 50, 60, 70 }, dps = { 1, 1.5, 2 } },
    flare_gland = { every = { 3, 2.5, 2.5 }, dmg = { 1, 1, 1 } },
    leech_tendrils = { every = { 0.7, 0.55, 0.55 }, n = { 1, 1, 1 }, range = 150, dmg = 1 },
    spined_hide = { n = { 8, 12, 12 } },
    bone_shards = { n = { 2, 3, 3 }, r = 42, spin = 5, dmg = 1, rebite = 0.4, hit = 8 },
    jellyfish_halo = { n = { 1, 2, 2 }, r = 110, spin = 2.2, rebite = 0.6, hit = 12, dmg = 0.5 },
    anemone = { every = 6, life = { 8, 12, 12 }, r = 90, dmg = { 1, 1, 1 }, rebite = 0.5 },
    hatchlings = { n = { 2, 3, 3 }, speed = 210, dmg = 1, bites = 5, rebite = 0.5, max = 8 },   -- R3: two bites a fish (was 2 dmg, 3 bites)
    pack_hunter = { every = { 3, 2, 2 }, dmg = 2, range = 420 },
    -- A splinter hits for share of your spit (the owner, 2026-12-01: "I
    -- wanted the spines to do 40% of spit damage, not 40% of enemy health";
    -- it was 50% of the spit, then for a day 40% of the fish's health).
    shrapnel_bones = { n = { 3, 4, 4 }, share = 0.4 },
    carrion_lice = { n = { 2, 3, 3 }, speed = 220, dmg = 1, max = 12, life = 4 },   -- R3: was 1.5
    death_bloom = { r = { 110, 130, 130 }, dmg = { 1, 1, 1 } },   -- area cap (damage-scaling R2): was 5, 6, 8   -- r 100-140, dmg 3 before the balance pass
    -- (The new card, live with the Maw: II bleeds 50% harder, III keeps II's
    -- bleed and adds to the chain instead: cardfx.lua. time: every bleed's
    -- least, s; its stacks: Arsenal.BLEED_STACKS.)
    rending_teeth = { dps = { 0.4, 0.6, 0.6 }, time = 4 },
    shock_reflex = { mul = { 1.2, 1.4, 1.4 } },
    predators_eye = { chance = { 0.1, 0.15, 0.15 }, mul = 3 },
    wounded_prey = { mul = { 1.2, 1.4, 1.4 }, below = 0.75 },   -- below half health before the balance pass
    ambush = { mul = { 1.2, 1.4, 1.4 } },
    giants_bane = { mul = { 1.2, 1.4, 1.4 } },
    last_stand = { mul = { 1.2, 1.4, 1.4 }, tempo = { 1.2, 1.3, 1.3 } },
    mines = { trigger = 40 },        -- a mine (Roe Drop's sacs) trips this far beyond a fish's edge
    quill_trail = { n = { 4, 6, 6 }, life = 2, dmg = 1, hit = 10 },
    slipstream = { n = { 3, 5, 5 }, mul = { 1.3, 1.3, 1.3 } },   -- window: s (a creature that never spits can't spend them)
    bone_crusher = { time = { 2, 3, 3 }, dps = 2 },
    leviathans_call = { every = { 5, 4, 4 }, width = 110, dmg = 1 },   -- area cap (damage-scaling R2): was 6 every 20/16/12
    maelstrom = { every = { 5, 5, 5 }, life = { 3, 4, 4 }, r = 110, grind = 1, pull = 120 },
    hydrothermal_vent = { every = { 4, 3, 3 }, life = 1, width = 44, dps = 1 },
    reef_heart = { every = { 5, 4, 4 }, r = 160, dmg = 1 },   -- area cap (damage-scaling R2): was 2, every 15/12/10
    predator_scent = { chain = { 5, 4, 4 }, r = 60, dmg = { 1, 1, 1 } },
    vampire_squid = { every = { 6, 5, 5 }, safe = { 2, 2, 2 }, r = 120 },
}
local T = Arsenal.T

local function tier(state, id) return Cards.tier(state.items, id) end

local function big(a)
    return a.elite or (a.maxHp or a.hp) >= 3
end

local function A(state)
    local a = state.arsenal
    if not a then
        a = { timers = {}, orbit = {}, anemones = {}, hatch = {}, lice = {}, quills = {}, mines = {},
            decoys = {}, maelstroms = {}, vents = {}, bursts = {}, links = {}, shrapnel = {},
            ring = 0, slip = 0 }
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
    local m = 1
    local n = tier(state, "shock_reflex");          if n > 0 and a.para then m = m * T.shock_reflex.mul[n] end
    n = tier(state, "wounded_prey")
    -- (The new card: a bleeding fish is wounded too; III remembers it for its death.)
    if n > 0 and (a.hp < (a.maxHp or a.hp) * T.wounded_prey.below or a.bleed) then
        m = m * T.wounded_prey.mul[n]
        a.wasWounded = true
    end
    n = tier(state, "ambush")
    -- (The new card: every hit on an inked fish too; III's first hit inks: cardfx.lua.)
    if n > 0 and (not a.ambushed or require("marks").inked(a)) then
        if not a.ambushed then a.ambushFirst = true end
        a.ambushed = true
        m = m * T.ambush.mul[n]
    end
    n = tier(state, "giants_bane")
    if n > 0 and big(a) then m = m * T.giants_bane.mul[n] end     -- a payoff: it multiplies
    n = tier(state, "predators_eye")
    if n > 0 and state.rng:random() < T.predators_eye.chance[n] then
        m = m * T.predators_eye.mul
        api.emit(state, "crit", a.cx, a.cy)
        require("cardfx").critArc(state, a)                               -- III arcs (cardfx.lua)
    end
    return m
end

-- On a boss part: Giant's Bane, added to the general sum g (the damage law).
function Arsenal.bossMul(state, g)
    g = g or 1
    local n = tier(state, "giants_bane")
    return (n > 0) and T.giants_bane.mul[n] or 1                      -- (it multiplies)
end

-- On any attack you make now (Traits.damageMul): your chain, swimming,
-- chitin, growth and a Slipstream charge, each adding to the general sum
-- (the damage law, research/damage-scaling.md R5).
function Arsenal.attackBonus(state, slip)
    local b = 0
    local n = tier(state, "last_stand"); if n > 0 and require("health").lastStand(state) then b = b + T.last_stand.mul[n] - 1 end   -- (a quarter health or below: W52)
    if slip and slip > 0 then b = b + T.slipstream.mul[math.max(1, tier(state, "slipstream"))] - 1 end
    return b + require("cardfx").attackBonus(state)          -- Fever Sight (the new Eyes)
end

function Arsenal.tempo(state)
    local n = tier(state, "last_stand")
    return (n > 0 and require("health").lastStand(state)) and T.last_stand.tempo[n] or 1
end

-- Rending Teeth: a hit opens (or deepens) a bleed (Arsenal.tick runs it).
function Arsenal.onHit(state, a)
    local n = tier(state, "rending_teeth")
    if n <= 0 or a.dead then return end
    Arsenal.bleed(state, a, T.rending_teeth.dps[n] * Cards.power(state, "rending_teeth"), "rending_teeth")
end

-- Events ------------------------------------------------------------------------

-- A fish died (traits.lua onKill): queue what its death sets off.
function Arsenal.onKill(state, a)
    if not state.items then return end
    local S = A(state)
    local x, y = a.cx, a.cy
    local n = tier(state, "shrapnel_bones")
    -- (Not from a plain kill, one made by secondary damage: a splinter, a
    -- splash, an arc, a pool. Shrapnel Bones fed on its own kills, a chain no
    -- fish's health could stop; the owner's picks, 2026-12-01, after a run
    -- that snowballed.)
    if n > 0 and not state.plainKill then
        local extra = (n >= 3) and require("health").grownLayers(state) or 0   -- III: one more for each 10 most chitin (W73: was the chitin left)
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
    if n > 0 and big(a) and not state.plainKill then
        S.bursts[#S.bursts + 1] = { src = "death_bloom", x = x, y = y, r = T.death_bloom.r[n], amount = T.death_bloom.dmg[n] * dmg(state) * Cards.power(state, "death_bloom"),
            poison = n >= 3, kind = "bloom",
            stacks = (n >= 3) and require("cardfx").B.bloom.stacks or nil }
    end
    n = tier(state, "predator_scent")
    if n > 0 and (state.chain or 0) >= T.predator_scent.chain[n] then
        S.bursts[#S.bursts + 1] = { src = "predator_scent", x = x, y = y, r = T.predator_scent.r, amount = T.predator_scent.dmg[n] * dmg(state) * Cards.power(state, "predator_scent"),
            except = a, kind = "scent",
            bleed = (n >= 3) and require("cardfx").B.scent.bleed or nil }
    end
end

-- A dash began at (x, y) (traits.lua onDash).
function Arsenal.onDash(state, x, y)
    local S = A(state)
    S.dashFrom = { x = x, y = y }
end

-- A dash ended (seen by Arsenal.tick): mines at its end, quills along it.
function Arsenal.onDashEnd(state)
    local S = A(state)
    local x, y = api.playerCenter(state)
    local from = S.dashFrom or { x = x, y = y }
    local n = tier(state, "quill_trail")
    if n > 0 then
        -- (A quill cuts one fish; III's swallow the shots they touch.)
        local q = T.quill_trail.n[n]
        for k = 1, q do
            local u = (k - 0.5) / q
            S.quills[#S.quills + 1] = { x = from.x + (x - from.x) * u, y = from.y + (y - from.y) * u,
                life = T.quill_trail.life, hit = {}, once = true, swallow = (n >= 3) or nil }
        end
    end
    require("cardfx").dashEnd(state, from.x, from.y, x, y)        -- the new Fins (cardfx.lua)
    S.dashFrom = nil
end

-- The Jaw struck at (x, y) with radius r: Bone Crusher leaves a cloud of crushed
-- bone there, cutting fish (water doesn't crack: the user, 2026-11-30).
function Arsenal.onJawStrike(state, x, y, r)
    local n = tier(state, "bone_crusher")
    if n <= 0 then return end
    local pools = state.trait and state.trait.pools
    if pools then
        -- (2 s, then 3 s; III swallows shots.)
        local time = T.bone_crusher.time[n]
        pools[#pools + 1] = { x = x, y = y, r = r * 0.8, t = time, life = time,
            dps = T.bone_crusher.dps, crush = true, kind = "crush", src = "bone_crusher",
            swallow = (n >= 3) or nil }
    end
end

-- You cracked (any hit, W73): Spined Hide's ring, next tick (a crack comes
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

-- Slipstream's charges hit harder, not further: no extra pierce.
function Arsenal.extraPierce(state) return 0 end

-- A wave began: Hatchlings.
function Arsenal.onWaveStart(state)
    local S = A(state)
    S.bursts, S.mines, S.quills, S.decoys, S.maelstroms, S.vents = {}, {}, {}, {}, {}, {}
    S.shrapnel, S.lice, S.links, S.ring, S.slip, S.dashFrom = {}, {}, {}, 0, 0, nil
end

-- The clear's end (W67): what the wave left in the water goes before the
-- picks, where nothing ticks. Your hatchlings and orbiters stay.
function Arsenal.settle(state)
    local S = state.arsenal
    if not S then return end
    S.bursts, S.mines, S.quills, S.decoys, S.maelstroms, S.vents = {}, {}, {}, {}, {}, {}
    S.shrapnel, S.lice, S.links, S.anemones, S.ring, S.cloak, S.dashFrom = {}, {}, {}, {}, 0, nil, nil
end

-- Bleed scales as poison does (W86, the owner, 2026-12-08: "find some way
-- to make bleed scale the same way other effects scale"; game.lua
-- Game.poison): a stack each time, up to BLEED_STACKS on a fish (poison's
-- VENOM_STACKS) and BLEED_PART_STACKS on a boss part (BOSS.VENOM_STACKS),
-- each burning dpsEach x your damage a second; the strongest stack and the
-- longest time are kept, so a weaker or shorter bleed never weakens one
-- already there, and the source of the strongest keeps the credit (a tie:
-- the one there). It stacked to 3, and each new bleed set its own strength
-- and 4 s, so more bleed past 3 stacks (Bloodletting, a second card) added
-- nothing on a fish being hit, and a plain bleed could weaken Rending
-- Teeth II's.
Arsenal.BLEED_STACKS, Arsenal.BLEED_PART_STACKS = 8, 5

-- Open (or deepen) a bleed on fish or boss part a: a stack of dpsEach x your
-- damage a second, for time s (never under T.rending_teeth.time, 4 s).
-- src: what it credits ("leech_tendrils" when nil: Leech Tendrils III).
function Arsenal.bleed(state, a, dpsEach, src, time)
    if a.dead then return end
    local cap = a.bossPart and Arsenal.BLEED_PART_STACKS or Arsenal.BLEED_STACKS
    local n = math.min(cap, (a.bleedStacks or 0) + 1)
    local each = dpsEach * dmg(state)
    local had = (a.bleedStacks and a.bleedStacks > 0 and a.bleedDps) and a.bleedDps / a.bleedStacks or nil
    if had and had >= each - 1e-9 then
        each = had                                    -- (the stronger, and its credit, stay)
    else
        a.bleedSrc = src or "leech_tendrils"
    end
    a.bleedStacks, a.bleedDps = n, n * each
    a.bleed = math.max(a.bleed or 0, time or 0, T.rending_teeth.time)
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

-- One tick (from Traits.tick, top level).
local function arsenalTick(state, dt)
    if not state.items then return end
    local S = A(state)
    S.dt = dt
    local px, py = api.playerCenter(state)
    local D = dmg(state)

    -- Each fish's full health, the first tick it's seen (Wounded Prey, and
    -- the big fish of Giant's Bane and Death Bloom); Rending Teeth's bleeds
    -- (HP only, resolved after the enemy loop, as venom is).
    for _, a in ipairs(state.aliens) do
        if not a.maxHp then a.maxHp = a.hp end
        if a.bleed then
            a.bleed = a.bleed - dt
            local hp0 = math.max(0, a.hp)
            a.hp = a.hp - (a.bleedDps or 0) * dt
            a.plainHit = nil                                  -- (your bleed: its kill is your own)
            api.credit(state, a.bleedSrc or "rending_teeth", hp0 - math.max(0, a.hp))   -- its bleed
            DmgFeed.hit(state, a, a.cx, a.cy - a.h / 2, hp0 - math.max(0, a.hp), "bleed")   -- (a tick: gathered a fish, W86)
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
                local g = api.addGlob(state, s.x, s.y, math.cos(ang) * speed, math.sin(ang) * speed, "spread", share, true)
                g.shrapnel, g.src = true, "shrapnel_bones"           -- (plain: it sets off nothing)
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
    -- (a burst's hits are plain, the owner's rule: what they kill sets off
    -- no more; Death Bloom's bursts chained through a school before, each
    -- big fish killed bursting again: the lab, 2026-12-01)
    local prevPlain = state.plain
    state.plain = true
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
    state.plain = prevPlain
    for i = #S.decoys, 1, -1 do
        local d = S.decoys[i]
        d.t = d.t - dt
        if d.t <= 0 then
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
        end
    end

    -- Flare Gland; Leech Tendrils; Reef Heart. (Stinging Cells poisons: cardfx.lua.)
    local n = tier(state, "flare_gland")
    if n > 0 and timer(state, "flare_gland", T.flare_gland.every[n]) then
        local aliens = state.aliens
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            state.dmgSrc = "flare_gland"
            if a and solid(a) then
                if n >= 3 then
                    require("marks").paralyse(state, a, require("cardfx").P.flare.para)
                end
                api.damageAt(state, i, T.flare_gland.dmg[n] * D * Cards.power(state, "flare_gland"))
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
            api.damageFish(state, a, T.leech_tendrils.dmg * D * Cards.power(state, "leech_tendrils"))
            if n >= 3 then                                -- III: a bleed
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
        api.hurtAround(state, px, py, T.reef_heart.r, T.reef_heart.dmg * D * Cards.power(state, "reef_heart"))
        local swallowed = api.clearShots(state, px, py, T.reef_heart.r) or 0
        if n >= 3 then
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
                if blocked > 0 and k >= 3 then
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
    orbiters("bone_shards", "shard", function(a, i) api.damageAt(state, i, T.bone_shards.dmg * D * Cards.power(state, "bone_shards")) end)
    orbiters("jellyfish_halo", "jelly", function(a, i)
        api.poison(state, a)
        -- Jellyfish Halo III (the new card): a fish at 4 stacks or more is paralysed.
        if tier(state, "jellyfish_halo") >= 3 and (a.venomStacks or 0) >= require("cardfx").G.halo.at then
            require("marks").paralyse(state, a, require("cardfx").G.halo.para)
        end
        state.dmgSrc = "jellyfish_halo"
        api.damageAt(state, i, T.jellyfish_halo.dmg * D * Cards.power(state, "jellyfish_halo"))
    end)

    -- Allies: anemones, hatchlings, lice, the Pack Hunter's shadow.
    n = tier(state, "anemone")
    if n > 0 and timer(state, "anemone", T.anemone.every) then
        S.anemones[#S.anemones + 1] = { x = px, y = py, life = T.anemone.life[n], power = T.anemone.dmg[n] * Cards.power(state, "anemone") }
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
                    api.poison(state, a)
                    state.dmgSrc = "anemone"
                    api.damageAt(state, j, an.power * D)
                end
            end
        end
    end
    state.dmgSrc = "hatchlings"
    hunt(state, S.hatch, T.hatchlings.speed, dt, function(h, target)
        if not ready(state, target, "hatch", T.hatchlings.rebite) then return false end
        api.damageFish(state, target, T.hatchlings.dmg * D * Cards.power(state, "hatchlings"))
        h.bites = h.bites - 1
        -- Hatchery III (the new card): a hatchling done biting splits into 2 spores.
        if h.bites <= 0 and tier(state, "hatchlings") >= 3 then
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
        api.damageFish(state, target, T.carrion_lice.dmg * D * Cards.power(state, "carrion_lice"))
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
            local bite = T.pack_hunter.dmg * D * Cards.power(state, "pack_hunter")
            -- Pack Hunter III (the new card): its bite kills a wounded fish outright.
            if n >= 3 and a.maxHp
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
            if solid(a) and (a.cx - m.x) ^ 2 + (a.cy - m.y) ^ 2 <= (T.mines.trigger + math.max(a.w, a.h) / 2) ^ 2 then
                trip = true
                break
            end
        end
        if trip then
            table.remove(S.mines, i)
            -- (A roe sac, Roe Drop's (cardfx.lua): its own damage, III's spores.)
            state.dmgSrc = m.src
            api.hurtAround(state, m.x, m.y, m.r, m.dmg * D)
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
                    api.damageFish(state, a, T.quill_trail.dmg * D * Cards.power(state, "quill_trail"))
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
                local bite = T.leviathans_call.dmg * D * Cards.power(state, "leviathans_call")
                if n >= 3 and a.maxHp
                   and (a.hp < a.maxHp * require("traits").WOUNDED or a.bleed) then
                    bite = math.max(bite, (a.hp + 1) * 4)                  -- eaten whole
                    api.spawnMeat(state, a.cx, a.cy, a.type)               -- and its meat with it
                end
                api.damageAt(state, i, bite)
            end
        end
        api.biteBoss(state, px - w / 2, state.world.top, w, py - state.world.top, T.leviathans_call.dmg * D * Cards.power(state, "leviathans_call"), "leviathan")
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
                        a.hp = a.hp - T.maelstrom.grind / m.max * D * dt          -- 1.0 over its life (R2)
                        if n >= 3 then require("marks").ink(state, a, require("cardfx").P.maelstrom.ink) end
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
                    if n >= 3 then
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
                if n >= 3 then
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
