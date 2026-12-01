-- Reef Reaper -- the card expansion's behaviours (2026-11-30: two more cards
-- for every family in every part; research/card-expansion.md, local). Pure
-- Lua: no LOVE calls. cardfx.lua's hooks call these, as they call their own
-- parts' (onHit, onKill, tick, and the rest), so game.lua knows only
-- cardfx.lua. Numbers by tier are Estimates, in 10% steps where they are
-- damage.

local Cards = require("cards")
local Marks = require("marks")

local X = {}

local function api() return require("traits").api() end

local function tier(state, id)
    if not Cards.live(id) then return 0 end
    return (state.items and state.items[id]) or 0
end
X.tier = tier

-- The expansion's own state in a run.
local function S(state)
    local s = state.cardfx2
    if not s then
        s = { pools = {}, things = {} }
        state.cardfx2 = s
    end
    return s
end
X.state = S

-- Damage dealt for card id (credited to it on the damage screen).
local function as(state, id, fn)
    local prev = state.dmgSrc
    state.dmgSrc = id
    fn()
    state.dmgSrc = prev
end
X.as = as

local function living(a) return a and not a.dead and a.hp > 1e-9 end
local function isFish(a) return a.type ~= "mothership" and not a.boss end

-- Every solid, living fish within r of (x, y), but except.
local function near(state, x, y, r, fn, except)
    local A = api()
    for _, o in ipairs(state.aliens) do
        if o ~= except and not o.dead and A.isSolid(o) then
            local dx, dy = o.cx - x, o.cy - y
            if dx * dx + dy * dy <= r * r then fn(o) end
        end
    end
end
X.near = near

-- The nearest solid, living fish within r of (x, y) for which ok(o) holds.
local function nearestWhere(state, x, y, r, ok, skip)
    local A = api()
    local best, bestD = nil, r * r
    for _, o in ipairs(state.aliens) do
        if not o.dead and o.hp > 1e-9 and A.isSolid(o) and not (skip and skip[o]) and (not ok or ok(o)) then
            local dx, dy = o.cx - x, o.cy - y
            local d = dx * dx + dy * dy
            if d < bestD then best, bestD = o, d end
        end
    end
    return best
end
X.nearestWhere = nearestWhere

-- Load one shell, as each creature's shell is (cardfx.lua swallowed): a
-- spitter's huge shot, the Eel's gorging dash, the Anglerfish's wide pulse.
function X.loadShell(state, x, y)
    local A = api()
    if state.creatureId == "harpoon_eel" then
        if not state.gorgeReady then
            state.gorgeReady = true
            A.emit(state, "gorge", x, y)
        end
    elseif state.creatureId == "anglerfish" then
        state.widePulse = true
    else
        A.addShell(state, x, y)
    end
end

-- Regrow one chitin layer, if one is missing. True when it did.
function X.regrow(state)
    local max = (state.stats and state.stats.shieldMax) or 1
    if (state.shields or 0) >= max then return false end
    state.shields = (state.shields or 0) + 1
    local p = state.player
    if p then api().emit(state, "shieldup", p.x + p.w / 2, p.y + p.h / 2) end
    return true
end

-- Shove fish o d px away from (x, y) (not the mothership).
function X.shove(o, x, y, d)
    if o.dead or o.type == "mothership" or o.boss then return end
    local dx, dy = o.cx - x, o.cy - y
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    o.cx, o.cy = o.cx + dx / len * d, o.cy + dy / len * d
    o.x, o.y = o.cx - o.w / 2, o.cy - o.h / 2
end

local function wounded(a)
    return a.bleed or (a.maxHp and a.hp < a.maxHp * require("traits").WOUNDED)
end
X.wounded = wounded

-- Open (or deepen) a bleed on fish a: dps x your damage a stack, time s.
function X.bleed(state, a, src, time)
    if a.dead then return end
    require("arsenal").bleed(state, a, X.BLEED_DPS, src)
    if time then a.bleed = math.max(a.bleed or 0, time) end
end
X.BLEED_DPS = 0.4

-- A pool (traits.lua ticks them): corrode stacks a second, dps x damage.
function X.pool(state, x, y, r, time, corrode, dps, src)
    local pools = state.trait and state.trait.pools
    if not pools then return end
    pools[#pools + 1] = { x = x, y = y, r = r, t = time, life = time, dps = dps or 0, corrode = corrode,
        acid = true, kind = "acid", src = src }
end

---------------------------------------------------------------------------
-- The Maw: what your attack does when it hits.

X.MAW = {
    lionfish  = { more = { 1, 2, 2 }, at = 8, spreadR = 150 },
    cone      = { every = { 5, 4, 4 }, stacks = 3, reach = 300, spreadR = 50, speed = 0.9 },
    drool     = { r = 30, time = { 1, 2, 2 }, dps = 0.5 },
    dissolve  = { at = { 5, 3, 3 }, next = 2 },
    static    = { every = 3, para = { 0.5, 1, 1 }, arcR = 120, arc = 0.5 },
    photophore = { lit = 3, r = 80, para = { 0.5, 1, 1 }, hit = 0.5 },
    seeding   = { hits = 3, every = { 2, 1.5, 1.5 }, burst = 3 },
    cordyceps = { below = { 0.25, 1 / 3, 1 / 3 }, spores = 2 },
    murk      = { slow = { 1, 2, 2 }, ink = 1 },
    shroud    = { r = { 30, 50, 50 }, refund = 0.05 },
    serrated  = { time = { 4, 6, 6 }, spillR = 60 },
    gutting   = { below = { 0.1, 0.2, 0.2 }, chain = 2 },
    pearl     = { every = { 30, 20, 20 } },
    clam      = { every = { 6, 4, 4 }, close = 150, push = 40 },
}

-- Every hit of your attack on fish a (cardfx.lua onHit, first, before the
-- set's own marks: "poisoned" means before this hit). a may have died.
function X.mawHit(state, a, dmg, src, glob)
    local M, A, s = X.MAW, api(), S(state)
    dmg = dmg or state.stats.damage
    if glob and glob.coneDart and not a.dead then           -- Cone Snail Dart's dart lands
        Marks.poison(state, a, M.cone.stacks)
        if glob.coneDart >= 3 then
            near(state, a.cx, a.cy, M.cone.spreadR, function(o) Marks.poison(state, o, 1) end, a)
        end
    end
    if glob and glob.dissolved and not a.dead then         -- Dissolving Spit III's next fish
        Marks.corrode(state, a, M.dissolve.next)
        glob.dissolved = nil
    end
    -- Gutting Bite: a fish left below 15% (20%) dies.
    local n = tier(state, "gutting_bite")
    if n > 0 and living(a) and isFish(a) and a.maxHp and a.hp < a.maxHp * M.gutting.below[n] then
        as(state, "gutting_bite", function() A.damageFish(state, a, a.hp * 100 + 1) end)
        if n >= 3 and a.dead then state.chain = (state.chain or 0) + M.gutting.chain end
    end
    if not living(a) then return end
    -- Lionfish Barbs: a poisoned fish takes 1 (2) more stacks; III: at 8, one
    -- spreads to the nearest clean fish.
    n = tier(state, "lionfish_barbs")
    if n > 0 and a.venom then
        Marks.poison(state, a, M.lionfish.more[n])
        if n >= 3 and (a.venomStacks or 0) >= M.lionfish.at then
            local o = nearestWhere(state, a.cx, a.cy, M.lionfish.spreadR, function(f) return not f.venom end, { [a] = true })
            if o then Marks.poison(state, o, 1) end
        end
    end
    -- Cone Snail Dart: every 5th (4th) hit, a dart at the nearest clean fish.
    n = tier(state, "cone_dart")
    if n > 0 then
        s.cone = (s.cone or 0) + 1
        if s.cone >= M.cone.every[n] then
            s.cone = 0
            local o = nearestWhere(state, a.cx, a.cy, M.cone.reach, function(f) return not f.venom end, { [a] = true })
            if o then
                local dx, dy = o.cx - a.cx, o.cy - a.cy
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                local sp = state.stats.bulletSpeed * M.cone.speed
                as(state, "cone_dart", function()
                    local g = A.addGlob(state, a.cx, a.cy, dx / d * sp, dy / d * sp, "spread", 0.3)
                    g.coneDart, g.mods = n, g.mods or {}
                    g.mods.seek = require("traits").SPORE_SEEK
                    g.hits = g.hits or {}
                    g.hits[a] = true
                end)
            end
        end
    end
    -- Acid Drool: a small pool under the fish.
    n = tier(state, "acid_drool")
    if n > 0 then
        X.pool(state, a.cx, a.cy, M.drool.r, M.drool.time[n], 1, n >= 3 and M.drool.dps or 0, "acid_drool")
    end
    -- Dissolving Spit: a glob goes through a fish at 5 (3) corrode stacks.
    n = tier(state, "dissolving_spit")
    if n > 0 and glob and glob.spent and (a.corrodeStacks or 0) >= M.dissolve.at[n] and (a.corrodeT or 0) > 0 then
        glob.spent = nil
        glob.hits = glob.hits or {}
        glob.hits[a] = true
        if n >= 3 then glob.dissolved = true end
    end
    -- Static Spit: every 3rd hit on a fish paralyses it; III arcs.
    n = tier(state, "static_spit")
    if n > 0 then
        a.staticHits = (a.staticHits or 0) + 1
        if a.staticHits >= M.static.every then
            a.staticHits = 0
            Marks.paralyse(state, a, M.static.para[n])
            if n >= 3 then
                local o = A.nearestFish(state, a.cx, a.cy, M.static.arcR, { [a] = true })
                if o then
                    as(state, "static_spit", function() A.damageFish(state, o, dmg * M.static.arc) end)
                    A.emit(state, "arc", a.cx, a.cy, { tx = o.cx, ty = o.cy })
                end
            end
        end
    end
    -- Photophore Spit: hits light the fish for 3 s.
    if tier(state, "photophore_spit") > 0 then a.photoLit = (state.waveTime or 0) + M.photophore.lit end
    -- Seeding Spit: a fish hit 3 times sprouts (cardfx2 tick sends its spores).
    n = tier(state, "seeding_spit")
    if n > 0 and not a.sprout then
        a.seedHits = (a.seedHits or 0) + 1
        if a.seedHits >= M.seeding.hits then
            a.sprout = M.seeding.every[n]
            s.sprouts = s.sprouts or {}
            s.sprouts[#s.sprouts + 1] = a
        end
    end
    -- Cordyceps Bite: a hit on a fish below 1/4 (1/3) health turns it.
    n = tier(state, "cordyceps_bite")
    if n > 0 and isFish(a) and a.maxHp and a.hp < a.maxHp * M.cordyceps.below[n] then
        if Marks.turn(state, a) and n >= 3 then
            require("cardfx").spores(state, a.cx, a.cy, M.cordyceps.spores, "cordyceps_bite")
        end
    end
    -- Murk Spit: hits slow; III: a hit on a slowed fish inks it.
    n = tier(state, "murk_spit")
    if n > 0 then
        if n >= 3 and (a.slowT or 0) > 0 then Marks.ink(state, a, M.murk.ink) end
        a.slowT = math.max(a.slowT or 0, M.murk.slow[n])
    end
    -- Shroud Spit: hits wipe enemy shots near the fish; III gives dash back.
    n = tier(state, "shroud_spit")
    if n > 0 then
        local wiped = A.clearShots(state, a.cx, a.cy, M.shroud.r[n]) or 0
        if n >= 3 and wiped > 0 then require("cardfx").refundDash(state, M.shroud.refund * wiped, a.cx, a.cy) end
    end
    -- Serrated Teeth: hits on wounded fish make them bleed.
    n = tier(state, "serrated_teeth")
    if n > 0 and wounded(a) then
        X.bleed(state, a, "serrated_teeth", M.serrated.time[n])
        if n >= 3 then a.serrated = true end
    end
    -- Pearl Spit: every 30 (20) hits regrow a layer, once a wave; III: at
    -- full chitin, a shell.
    n = tier(state, "pearl_spit")
    if n > 0 then
        s.pearlHits = (s.pearlHits or 0) + 1
        if s.pearlHits >= M.pearl.every[n] then
            s.pearlHits = 0
            if s.pearlWave ~= state.wave and X.regrow(state) then
                s.pearlWave = state.wave
            elseif n >= 3 and (state.shields or 0) >= ((state.stats and state.stats.shieldMax) or 1) then
                X.loadShell(state, a.cx, a.cy)
            end
        end
    end
    -- Clamshell Lip: every 6th (4th) hit on a fish near you loads a shell;
    -- III's close hits shove the fish.
    n = tier(state, "clam_lip")
    if n > 0 then
        local p = state.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local dx, dy = a.cx - px, a.cy - py
        if dx * dx + dy * dy <= M.clam.close * M.clam.close then
            s.clamHits = (s.clamHits or 0) + 1
            if s.clamHits >= M.clam.every[n] then
                s.clamHits = 0
                X.loadShell(state, a.cx, a.cy)
            end
            if n >= 3 then X.shove(a, px, py, M.clam.push) end
        end
    end
end

-- A fish killed (cardfx.lua onKill): the Maw's deaths.
function X.mawKill(state, a, bite)
    local M, A = X.MAW, api()
    -- Photophore Spit: a lit fish's death flashes.
    if a.photoLit and (state.waveTime or 0) <= a.photoLit then
        a.photoLit = nil
        local n = math.max(1, tier(state, "photophore_spit"))
        local dmg = state.stats.damage
        A.emit(state, "reefstun", a.cx, a.cy, { radius = M.photophore.r })
        near(state, a.cx, a.cy, M.photophore.r, function(o)
            Marks.paralyse(state, o, M.photophore.para[n])
            if n >= 3 then as(state, "photophore_spit", function() A.damageFish(state, o, dmg * M.photophore.hit) end) end
        end, a)
    end
    if a.sprout and tier(state, "seeding_spit") >= 3 then          -- Seeding Spit III
        require("cardfx").spores(state, a.cx, a.cy, M.seeding.burst, "seeding_spit")
    end
    a.sprout = nil
    if a.serrated and a.bleed and tier(state, "serrated_teeth") >= 3 then   -- Serrated Teeth III
        near(state, a.cx, a.cy, M.serrated.spillR, function(o)
            X.bleed(state, o, "serrated_teeth", M.serrated.time[3])
        end, a)
    end
end

-- Each tick: sprouting fish send out their spores.
function X.mawTick(state, dt)
    local s = state.cardfx2
    local list = s and s.sprouts
    if not list or #list == 0 then return end
    local n = math.max(1, tier(state, "seeding_spit"))
    for i = #list, 1, -1 do
        local a = list[i]
        if a.dead or not a.sprout then
            table.remove(list, i)
        else
            a.sprout = a.sprout - dt
            if a.sprout <= 0 then
                a.sprout = X.MAW.seeding.every[n]
                require("cardfx").spores(state, a.cx, a.cy, 1, "seeding_spit")
            end
        end
    end
end

---------------------------------------------------------------------------
-- The hooks cardfx.lua calls (each part adds its own).

function X.onHit(state, a, dmg, src, glob)
    if not a then return end
    X.mawHit(state, a, dmg, src, glob)
end

function X.onKill(state, a, bite)
    X.mawKill(state, a, bite)
end

function X.tick(state, dt)
    X.mawTick(state, dt)
end

return X
