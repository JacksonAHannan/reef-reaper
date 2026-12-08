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
-- (A primed gorge or wide pulse counts as a loaded shell, W74: Coral Crown
-- counts it as it primes.)
function X.loadShell(state, x, y)
    local A = api()
    if state.creatureId == "harpoon_eel" then
        if not state.gorgeReady then
            state.gorgeReady = true
            A.emit(state, "gorge", x, y)
            require("traits").onShellLoaded(state)            -- Coral Crown (Shell 4)
        end
    elseif state.creatureId == "anglerfish" then
        if not state.widePulse then
            state.widePulse = true
            require("traits").onShellLoaded(state)
        end
    else
        A.addShell(state, x, y)
    end
end

-- Whether the creature primes its shell instead of storing it: the Tiger's
-- gorge, the Anglerfish's wide pulse (one at a time).
function X.primesShell(state)
    return state.creatureId == "harpoon_eel" or state.creatureId == "anglerfish"
end

-- How many shells are loaded, for every rule that reads them (the owner's
-- pick, 2026-12-08, W74): the stored charges, or for a creature that primes,
-- 1 while a gorge or a wide pulse is primed. Pearl Eye, Pearl Lance, Pearl
-- Cannon III, Nautilus Eye III read it; "with 3 loaded" reads shellsFull.
function X.shellsLoaded(state)
    if state.creatureId == "harpoon_eel" then return state.gorgeReady and 1 or 0 end
    if state.creatureId == "anglerfish" then return state.widePulse and 1 or 0 end
    return state.shellCharges or 0
end

-- Whether n shells are loaded, or all a priming creature can hold (its one).
function X.shellsFull(state, n)
    return X.shellsLoaded(state) >= (X.primesShell(state) and 1 or n)
end

-- One whole dash back: the regrowing charge nearest ready (not one that is).
-- (The Tiger's: half of one, its share of a cooldown off that charge's wait:
-- cardfx.lua CardFx.refundShare.)
function X.wholeDash(state, x, y)
    local regen = state.dashRegen
    if not regen then return end
    local at
    for k, left in ipairs(regen) do
        if left > 0 and (not at or left < regen[at]) then at = k end
    end
    if at then
        local share = require("cardfx").refundShare(state)
        regen[at] = (share < 1) and math.max(0, regen[at] - state.stats.dashCooldown * share) or 0
        api().emit(state, "refund", x, y)
    end
end

-- Mend amount of the broken chitin (W73: Pearl Spit). True when it did.
function X.mend(state, amount)
    if require("health").whole(state) then return false end
    local mended = api().restore(state, amount, 0)
    return (mended or 0) > 0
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

-- Open (or deepen) a bleed on fish a: dps x your damage a stack, time s
-- (never under a bleed's 4 s; arsenal.lua Arsenal.bleed's rules).
function X.bleed(state, a, src, time)
    if a.dead then return end
    require("arsenal").bleed(state, a, X.BLEED_DPS, src, time)
end
X.BLEED_DPS = 0.4

-- A pool (traits.lua ticks them): corrode stacks a second, dps x damage.
function X.pool(state, x, y, r, time, corrode, dps, src)
    local pools = state.trait and state.trait.pools
    if not pools then return end
    pools[#pools + 1] = { x = x, y = y, r = r, t = time, life = time, dps = dps or 0, corrode = corrode,
        acid = true, kind = "acid", src = src }
    require("traits").seaPool(state, pools[#pools])            -- Corrosive Sea (Acid 6)
end

-- Wipe the enemy shots within r of (x, y) at the next tick (a hit happens
-- inside the shot pass, which must not see the list shrink); refund: that
-- much of a dash back for each shot wiped.
-- (after: called with how many it wiped: the shop's Pearl Crest loads them)
function X.wipeLater(state, x, y, r, refund, after)
    local w = S(state)
    w.wipes = w.wipes or {}
    w.wipes[#w.wipes + 1] = { x = x, y = y, r = r, refund = refund, after = after }
end
-- As wipeLater, but the shots are taken: each becomes yours (ink.lua; the
-- owner's Ink rework, 2026-12-04: Ink's cards took over from wiping).
function X.takeLater(state, x, y, r, refund)
    local w = S(state)
    w.wipes = w.wipes or {}
    w.wipes[#w.wipes + 1] = { x = x, y = y, r = r, refund = refund, take = true }
end
local function doWipes(state)
    local s = state.cardfx2
    local list = s and s.wipes
    if not list or #list == 0 then return end
    s.wipes = {}
    local A = api()
    for _, w in ipairs(list) do
        local n
        if w.take then n = require("ink").takeShots(state, w.x, w.y, w.r) else n = A.clearShots(state, w.x, w.y, w.r) or 0 end
        if w.refund and n > 0 then require("cardfx").refundDash(state, w.refund * n, w.x, w.y) end
        if w.after then w.after(n) end
    end
end

---------------------------------------------------------------------------
-- The Maw: what your attack does when it hits.

X.MAW = {
    lionfish  = { more = { 1, 2, 2 }, at = 8, spreadR = 150 },
    cone      = { every = { 5, 4, 4 }, stacks = 3, reach = 300, spreadR = 50, speed = 0.9 },
    drool     = { r = 30, time = { 1, 2, 2 }, dps = 0.5 },
    -- (finish: the Tiger's, W74: its bite's cone finishes such a fish under
    -- half its health, not a quarter; III corrodes the fish nearest next.)
    dissolve  = { at = { 5, 3, 3 }, next = 2, finish = 0.5, nextR = 150 },
    static    = { chance = { 0.20, 0.25, 0.25 }, para = { 0.5, 1, 1 }, arcR = 120, arc = 0.5 },   -- (a chance a hit)
    photophore = { lit = 3, r = 80, para = { 0.5, 1, 1 }, hit = 0.5 },
    seeding   = { chance = { 0.20, 0.25, 0.25 }, every = { 2, 1.5, 1.5 }, burst = 3 },   -- (a chance a hit)
    cordyceps = { below = { 0.25, 1 / 3, 1 / 3 }, spores = 2 },
    murk      = { slow = { 1, 2, 2 }, ink = 1 },
    shroud    = { r = { 30, 50, 50 }, refund = 0.05 },
    serrated  = { time = { 4, 6, 6 }, spillR = 60 },
    gutting   = { below = { 0.1, 0.2, 0.2 }, chain = 2 },
    pearl     = { every = { 30, 20, 20 }, mend = 10 },   -- (W73: mends 10 chitin; was a heal of 20)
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
    -- Static Spit: a chance a hit (20%, 25% from II) paralyses the fish; III
    -- arcs. (The owner's pick, 2026-12-02: every 3rd hit on a fish rarely
    -- came, the fish dead first.)
    n = tier(state, "static_spit")
    if n > 0 then
        if state.rng:random() < M.static.chance[n] then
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
    -- Seeding Spit: a chance a hit (20%, 25% from II) sprouts the fish
    -- (cardfx2 tick sends its spores). (The owner's pick, 2026-12-03, as
    -- Static Spit's: three hits on one fish rarely came, the fish dead first.)
    n = tier(state, "seeding_spit")
    if n > 0 and not a.sprout and state.rng:random() < M.seeding.chance[n] then
        a.sprout = M.seeding.every[n]
        s.sprouts = s.sprouts or {}
        s.sprouts[#s.sprouts + 1] = a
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
    -- Shroud Spit: hits take the enemy shots near the fish; III gives dash back.
    n = tier(state, "shroud_spit")
    if n > 0 then X.takeLater(state, a.cx, a.cy, M.shroud.r[n], n >= 3 and M.shroud.refund or nil) end
    -- Serrated Teeth: hits on wounded fish make them bleed.
    n = tier(state, "serrated_teeth")
    if n > 0 and wounded(a) then
        X.bleed(state, a, "serrated_teeth", M.serrated.time[n])
        if n >= 3 then a.serrated = true end
    end
    -- Pearl Spit: every 30 (20) hits mend 10 chitin, once a wave (W73,
    -- the owner's pick, 2026-12-08: "hits mend 10 chitin instead of healing
    -- 20"); III: with the chitin whole, a shell.
    n = tier(state, "pearl_spit")
    if n > 0 then
        s.pearlHits = (s.pearlHits or 0) + 1
        if s.pearlHits >= M.pearl.every[n] then
            s.pearlHits = 0
            if s.pearlWave ~= state.wave and X.mend(state, M.pearl.mend) then
                s.pearlWave = state.wave
            elseif n >= 3 and require("health").whole(state) then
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
-- The Spine: the shape of your attack. Its cards mark the creature's own
-- globs as they are made (X.decorate: the spit; not spores,
-- darts or buds, which carry a card's src), and act on them in flight.

X.SPINE = {
    streamers = { life = { 1, 1.5, 1.5 }, every = 0.08, r = 16, cd = 1, spreadR = 50, spread = 2 },
    darts     = { every = 2, n = { 2, 3, 3 }, reach = 400, stacks = 2, spreadR = 40, dmg = 0.3, speed = 0.8 },
    lance     = { speed = 1.3, stacks = { 1, 2, 2 } },
    bursting  = { r = 40, time = { 1.5, 2.5, 2.5 }, dps = 0.5 },
    -- (dashR: the Tiger's dash's, W65: within 30 px a fish is bitten, and a
    -- bite now kills it, so its wake reaches past the bite: was r.)
    wake      = { r = { 30, 50, 50 }, dashR = { 50, 70, 70 }, dmg = 0.3, para = 0.3 },
    bulbs     = { every = 3, r = { 60, 90, 90 }, para = 0.5, hit = 0.5 },
    seeking   = { turn = { 2.5, 4.5, 4.5 } },
    budding   = { n = { 2, 3, 3 }, dmg = 0.4, spread = 0.45 },
    siphon    = { n = { 1, 2, 2 }, spread = 0.25, ink = 1.5 },
    inklines  = { life = { 1, 2, 2 }, every = 0.08, r = 14, slow = 0.5 },
    hound     = { reach = 300 },
    lamprey   = { every = { 4, 3, 3 }, bites = 3, gap = 1 / 3, dmg = 0.3 },
    heavy     = { size = { 1.5, 2, 2 }, speed = 0.9, push = 30 },
    orbit     = { every = { 4, 3, 3 }, r = 56, time = 0.8, block = 16, shell = 4 },
}

-- A glob of the creature's own attack was made (traits.lua decorateGlob).
function X.decorate(state, b)
    if b.src or b.owner ~= "player" then return end      -- (a card's glob, a spore: not the spit)
    local P, s = X.SPINE, S(state)
    local function mods() b.mods = b.mods or {}; return b.mods end
    local n = tier(state, "venom_streamers"); if n > 0 then b.trail, b.trailT = "venom", 0 end
    n = tier(state, "ink_lines"); if n > 0 then b.trail, b.trailT = b.trail and "both" or "ink", 0 end
    n = tier(state, "acid_lance")
    if n > 0 then
        b.vx, b.vy = b.vx * P.lance.speed, b.vy * P.lance.speed
        b.lance = n
    end
    if tier(state, "bursting_globs") > 0 then b.burster = true end
    if tier(state, "static_wake") > 0 then b.wake = {} end
    if tier(state, "flash_bulbs") > 0 then
        s.bulbs = (s.bulbs or 0) + 1
        if s.bulbs >= P.bulbs.every then s.bulbs, b.bulb = 0, true end
    end
    n = tier(state, "seeking_spit")
    if n > 0 then mods().seek = math.max(mods().seek or 0, P.seeking.turn[n]); b.seeker = n end
    if tier(state, "budding_globs") > 0 then b.budding = true end
    if tier(state, "bloodhound") > 0 then b.hound = true end
    n = tier(state, "lamprey_globs")
    if n > 0 then
        s.lampreyN = (s.lampreyN or 0) + 1
        if s.lampreyN >= P.lamprey.every[n] then s.lampreyN, b.lamprey = 0, true end
    end
    n = tier(state, "heavy_pearls")
    if n > 0 then
        local k = P.heavy.size[n]
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        b.w, b.h = b.w * k, b.h * k
        b.x, b.y = cx - b.w / 2, cy - b.h / 2
        b.scale = (b.scale or 1) * k
        b.vx, b.vy = b.vx * P.heavy.speed, b.vy * P.heavy.speed
        if n >= 3 then b.heavyShove = true end
    end
    n = tier(state, "orbit_pearls")
    if n > 0 then
        s.orbitN = (s.orbitN or 0) + 1
        if s.orbitN >= P.orbit.every[n] then
            s.orbitN = 0
            local p = state.player
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            b.orbit = { t = 0, a0 = math.atan2(b.y + b.h / 2 - py, b.x + b.w / 2 - px),
                speed = math.sqrt(b.vx * b.vx + b.vy * b.vy) }
            b.vx, b.vy = 0, 0
        end
    end
end

-- The spit fired a volley from the maw (mx, my) along (ax, ay) (game.lua
-- firePlayerVolley): Siphon Spout's globs behind you.
function X.volley(state, mx, my, ax, ay, speed, vm)
    local n = tier(state, "siphon_spout")
    if n == 0 then return end
    local P, A = X.SPINE.siphon, api()
    local look = state.weapon and state.weapon.look or "basic"
    as(state, "siphon_spout", function()
        for k = 1, P.n[n] do
            local ang = (P.n[n] == 1) and 0 or ((k - 1.5) * 2 * P.spread)
            local c, sn = math.cos(ang), math.sin(ang)
            local dx, dy = -(ax * c - ay * sn), -(ax * sn + ay * c)
            local g = A.addGlob(state, mx + dx * 18, my + dy * 18, dx * speed, dy * speed, look, vm)
            g.volley = vm
            if n >= 3 then g.siphonInk = true end
        end
    end)
end

-- A glob of yours hit fish a (from X.onHit).
function X.spineHit(state, a, dmg, src, glob)
    if not glob then return end
    local P, A, s = X.SPINE, api(), S(state)
    if glob.venomDart and not a.dead then                    -- Venom Darts land
        Marks.poison(state, a, P.darts.stacks)
        if glob.venomDart >= 3 then
            near(state, a.cx, a.cy, P.darts.spreadR, function(o) Marks.poison(state, o, 1) end, a)
        end
    end
    if glob.siphonInk and not a.dead then Marks.ink(state, a, P.siphon.ink) end
    if glob.lance and not a.dead then Marks.corrode(state, a, P.lance.stacks[glob.lance]) end
    if glob.houndBleed and not a.dead then
        glob.houndBleed = nil
        X.bleed(state, a, "bloodhound")
    end
    if glob.heavyShove and not glob.shoved and not a.dead then
        glob.shoved = true
        X.shove(a, a.cx - (glob.vx or 0), a.cy - (glob.vy or 0), P.heavy.push)
    end
    -- Budding Globs: the first hit buds 2 (3) globs flying on.
    if glob.budding and not glob.budded then
        glob.budded = true
        local n = math.max(1, tier(state, "budding_globs"))
        local sp = math.sqrt((glob.vx or 0) ^ 2 + (glob.vy or 0) ^ 2)
        local base = math.atan2(glob.vy or -1, glob.vx or 0)
        if sp < 1 then sp, base = state.stats.bulletSpeed, -math.pi / 2 end
        as(state, "budding_globs", function()
            for k = 1, P.budding.n[n] do
                local ang = base + (k - (P.budding.n[n] + 1) / 2) * P.budding.spread
                local g = A.addGlob(state, a.cx, a.cy, math.cos(ang) * sp, math.sin(ang) * sp, "spread", P.budding.dmg)
                g.hits = g.hits or {}
                g.hits[a] = true
                if n >= 3 then
                    g.mods = g.mods or {}
                    g.mods.seek = require("traits").SPORE_SEEK
                end
            end
        end)
    end
    -- Lamprey Globs: this glob latches on, biting on.
    if glob.lamprey and not glob.latched and not a.dead then
        glob.latched = true
        s.latches = s.latches or {}
        s.latches[#s.latches + 1] = { a = a, bites = P.lamprey.bites, t = P.lamprey.gap,
            dmg = (glob.damage or dmg or state.stats.damage) * P.lamprey.dmg, bleed = tier(state, "lamprey_globs") >= 3 }
    end
    -- Bloodhound: a glob that kills turns to the nearest wounded fish (any
    -- fish from II) and flies on, once.
    if glob.hound and a.dead and glob.spent and not glob.hounded then
        local n = math.max(1, tier(state, "bloodhound"))
        local o = nearestWhere(state, a.cx, a.cy, P.hound.reach, (n < 2) and wounded or nil, glob.hits)
        if o then
            glob.hounded, glob.spent = true, nil
            glob.hits = glob.hits or {}
            glob.hits[a] = true
            local sp = math.max(1, math.sqrt((glob.vx or 0) ^ 2 + (glob.vy or 0) ^ 2))
            local dx, dy = o.cx - a.cx, o.cy - a.cy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            glob.vx, glob.vy = dx / d * sp, dy / d * sp
            if n >= 3 then glob.houndBleed = true end
        end
    end
    -- Bursting Globs and Flash Bulbs: a glob that stops on this fish ends here.
    if glob.spent then X.globEnded(state, glob, a.cx, a.cy) end
end

-- Where a glob of yours ended (on a fish, or leaving the water).
function X.globEnded(state, b, x, y)
    if b.ended then return end
    b.ended = true
    local P, A = X.SPINE, api()
    local n = tier(state, "bursting_globs")
    if b.burster and n > 0 then
        X.pool(state, x, y, P.bursting.r, P.bursting.time[n], 1, n >= 3 and P.bursting.dps or 0, "bursting_globs")
    end
    n = tier(state, "flash_bulbs")
    if b.bulb and n > 0 then
        local r = P.bulbs.r[n]
        A.emit(state, "reefstun", x, y, { radius = r })
        local dmg = b.damage or state.stats.damage
        near(state, x, y, r, function(o)
            Marks.paralyse(state, o, P.bulbs.para)
            if n >= 3 then as(state, "flash_bulbs", function() A.damageFish(state, o, dmg * P.bulbs.hit) end) end
        end)
    end
    n = tier(state, "seeking_spit")
    if b.seeker and not b.spore and n >= 3 and not next(b.hits or {}) then   -- a seeker of the spit's that missed
        local W = state.world
        local sx = math.max(10, math.min(W.w - 10, x))
        local sy = math.max(W.top + 10, math.min(W.bottom - 10, y))
        -- (Its spore swims at the nearest fish (the owner, 2026-12-08), with
        -- none back into the water, the way the glob came: a ring of one
        -- points up, so at the top edge it was out again at once, W89.)
        local sp = require("cardfx").spores(state, sx, sy, 1, "seeking_spit")
        local o = sp and A.nearestFish(state, sx, sy, 2000)
        local vx, vy
        if o then vx, vy = o.cx - sx, o.cy - sy else vx, vy = -(b.vx or 0), -(b.vy or 0) end
        local d = math.sqrt(vx * vx + vy * vy)
        if sp and d > 0 then
            local speed = math.sqrt(sp.vx * sp.vx + sp.vy * sp.vy)
            sp.vx, sp.vy = vx / d * speed, vy / d * speed
        end
    end
end

-- The Moray's Jaw (game.lua jawDevour, updateJaw; the owner's picks,
-- 2026-12-01: its glob cards left its pool, and three of the Spine's shape
-- its Jaw instead): Bursting Globs' pool and Flash Bulbs' flash (every 3rd
-- strike) where it strikes, Acid Lance's corrode on the fish its ring marks
-- (3 stacks at III) and its speed in flight.
function X.jawStrike(state, x, y)
    local s = S(state)
    local strike = { burster = tier(state, "bursting_globs") > 0, damage = state.stats.damage }
    if tier(state, "flash_bulbs") > 0 then
        s.bulbs = (s.bulbs or 0) + 1
        if s.bulbs >= X.SPINE.bulbs.every then s.bulbs, strike.bulb = 0, true end
    end
    X.globEnded(state, strike, x, y)
end
function X.jawMark(state, a)
    local n = tier(state, "acid_lance")
    if n > 0 and not a.dead then Marks.corrode(state, a, (n >= 3) and 3 or X.SPINE.lance.stacks[n]) end
end
function X.jawSpeed(state)
    return (tier(state, "acid_lance") > 0) and X.SPINE.lance.speed or 1
end

-- The Harpoon Eel's snap (game.lua dashBurst: its dash-end cone; the owner,
-- 2026-12-04: its harpoon's cards rewritten for the snap). Barbed Spines
-- makes it longer (III corrodes), Acid Lance corrodes (III longer), Heavy
-- Pearls wider (III shoves), Reel Line drags the fish to you (III
-- paralyses), Budding Globs buds globs on from its first fish, Rebound gives
-- part of a dash back when it bites nothing (III: the next bites harder),
-- Ghostwater erases the shots in its cone, Nacre Throat swallows them,
-- Bursting Globs leaves an acid pool in it, Flash Bulbs flashes every 3rd,
-- Bloodhound Spit bites on, and Spore Sacs adds its sac; Venom Streamers,
-- Ink Lines and Static Wake follow the dash itself (X.spineTick). The
-- Whaler's Explosive Bite bursts its kills (X.tipBurst).
X.SNAP = {
    barbed  = { reach = { 1.2, 1.4, 1.4 } },
    lance   = { reach = 1.2 },
    heavy   = { width = { 1.5, 2, 2 }, push = 30 },
    reel    = { pull = { 40, 80, 80 }, para = 0.5, keep = 30 },   -- (never pulled closer than keep px)
    rebound = { back = { 0.3, 0.6, 0.6 }, hard = 1.3 },
    ghost   = { reach = { 1, 1.5, 1.5 } },
    bulbs   = { reach = { 1, 1.5, 1.5 } },
    pool    = { at = 0.5, r = 0.4 },                              -- (mid-cone; of its length)
    hound   = { reach = 300 },
    tip     = { r = 60, share = 0.75 },
    -- The Tiger's Skewer (W74; a glob's pass-through and splash, CardFx.K.skewer):
    -- its cone reaches farther, and splashes acid around each fish it hits.
    skewer  = { reach = 1.5 },
}
function X.snapReach(state)
    local k, n = 1, tier(state, "pierce")
    if n > 0 then k = k * X.SNAP.barbed.reach[n] end
    if tier(state, "acid_lance") >= 3 then k = k * X.SNAP.lance.reach end
    if tier(state, "skewer") > 0 then k = k * X.SNAP.skewer.reach end
    return k
end
function X.snapWidth(state)
    local n = tier(state, "heavy_pearls")
    return (n > 0) and X.SNAP.heavy.width[n] or 1
end
-- Rebound III: the snap after one that bit nothing bites harder (not its echoes).
function X.snapMul(state, echo)
    local s = state.cardfx2
    if echo or not (s and s.reboundHard) then return 1 end
    s.reboundHard = nil
    return X.SNAP.rebound.hard
end
-- Whether (px, py) is in a cone from (x, y) along ang, half either side, R long.
local function inCone(x, y, ang, half, R, px, py)
    local dx, dy = px - x, py - y
    local d2 = dx * dx + dy * dy
    if d2 > R * R then return false end
    if d2 <= 24 * 24 then return true end
    return dx * math.cos(ang) + dy * math.sin(ang) >= math.cos(half) * math.sqrt(d2)
end
X.inCone = inCone
-- The enemy shots in a cone, taken out of the water: their centres.
local function takeShots(state, x, y, ang, half, R)
    local bullets, kept, taken = state.bullets, 0, {}
    for i = 1, #bullets do
        local e = bullets[i]
        local ex, ey = e.x + e.w / 2, e.y + e.h / 2
        if e.owner == "alien" and inCone(x, y, ang, half, R, ex, ey) then taken[#taken + 1] = { ex, ey }
        else kept = kept + 1; bullets[kept] = e end
    end
    for i = #bullets, kept + 1, -1 do bullets[i] = nil end
    return taken
end

-- The Whaler's Explosive Bite (perk harpoon_tip): fish a, killed by the
-- bite's cone or (W74) by the dash bite itself, bursts, P.tip.share of dmg
-- (a plain cone's damage) on the fish within P.tip.r.
function X.tipBurst(state, a, dmg)
    if not (state.perks and state.perks.harpoon_tip) then return end
    local P, A = X.SNAP, api()
    as(state, "harpoon_tip", function()
        A.hurtAround(state, a.cx, a.cy, P.tip.r, dmg * P.tip.share, a)
    end)
    A.emit(state, "caustic", a.cx, a.cy, { radius = P.tip.r })
end

-- The share of its health under which the Tiger's bite cone finishes fish a
-- (base: SNAP.execute), and whether Dissolving Spit's acid is why. Fish only,
-- a champion keeping the base quarter: Barbed Teeth add to it (the Workshop,
-- W76), and Dissolving Spit (W74) makes it half on a fish at 5 (3+) corrode
-- stacks.
function X.snapExecute(state, a, base)
    local fish = isFish(a) and not a.champion
    if fish then base = base + (state.stats.snapFinish or 0) end
    local n = tier(state, "dissolving_spit")
    local D = X.MAW.dissolve
    if n > 0 and fish and (a.corrodeStacks or 0) >= D.at[n] and (a.corrodeT or 0) > 0 and D.finish > base then
        return D.finish, true
    end
    return base, false
end
-- A fish it so finished (III): the fish nearest it corrodes 2 stacks.
function X.snapDissolved(state, a)
    if tier(state, "dissolving_spit") < 3 then return end
    local D = X.MAW.dissolve
    local o = nearestWhere(state, a.cx, a.cy, D.nextR, isFish, { [a] = true })
    if o then
        Marks.corrode(state, o, D.next)
        api().emit(state, "arc", a.cx, a.cy, { tx = o.cx, ty = o.cy })
    end
end

-- The snap bit fish a (info: game.lua dashBurst's snap).
function X.snapHit(state, a, info)
    local P, A = X.SNAP, api()
    local x, y = info.x, info.y
    if not a.dead then
        local c, n = 0, tier(state, "acid_lance")
        if tier(state, "pierce") >= 3 then c = c + 1 end
        if tier(state, "skewer") >= 3 then c = c + 1 end               -- Skewer III (the Tiger's)
        if n > 0 then c = c + X.SPINE.lance.stacks[n] end
        if c > 0 then Marks.corrode(state, a, c) end
    end
    local n = tier(state, "reel_line")
    if n > 0 and not a.dead then
        local dx, dy = a.cx - x, a.cy - y
        local pull = math.min(P.reel.pull[n], math.max(0, math.sqrt(dx * dx + dy * dy) - P.reel.keep))
        if pull > 0 then X.shove(a, a.cx + dx, a.cy + dy, pull) end    -- (away from beyond it: toward you)
        if n >= 3 then Marks.paralyse(state, a, P.reel.para) end
    end
    if tier(state, "heavy_pearls") >= 3 and not a.dead then X.shove(a, x, y, P.heavy.push) end
    if a.dead then X.tipBurst(state, a, info.damage) end          -- the Whaler's Explosive Bite
    -- Skewer (the Tiger's, W74): acid splashes on the fish beside each one
    -- hit, a share of the cone's damage (fish).
    local sk = tier(state, "skewer")
    if sk > 0 then
        local CardFx = require("cardfx")
        as(state, "skewer", function()
            A.hurtAround(state, a.cx, a.cy, CardFx.SKEWER_RADIUS, info.damage * CardFx.skewerShare(state), a)
        end)
        A.emit(state, "splash", a.cx, a.cy)
    end
    -- Budding Globs: its first fish buds globs on, the snap's way.
    n = tier(state, "budding_globs")
    if n > 0 and not info.echo and not info.budded then
        info.budded = true
        local B, sp = X.SPINE.budding, state.stats.bulletSpeed
        as(state, "budding_globs", function()
            for k = 1, B.n[n] do
                local ang = info.ang + (k - (B.n[n] + 1) / 2) * B.spread
                local g = A.addGlob(state, a.cx, a.cy, math.cos(ang) * sp, math.sin(ang) * sp, "spread", B.dmg)
                g.hits = g.hits or {}
                g.hits[a] = true
                if n >= 3 then
                    g.mods = g.mods or {}
                    g.mods.seek = require("traits").SPORE_SEEK
                end
            end
        end)
    end
end

-- A snap ended (not its echoes: a Maw's, Thrashing Jaw's).
function X.snapDone(state, info)
    if info.echo then return end
    local P, A, s = X.SNAP, api(), S(state)
    local x, y, ang, half = info.x, info.y, info.ang, info.half
    local ux, uy = math.cos(ang), math.sin(ang)
    require("cardfx").sac(state, x, y, ux, uy, state.stats.bulletSpeed)   -- Spore Sacs
    local n = tier(state, "ghostwater")
    if n > 0 then
        for _, e in ipairs(takeShots(state, x, y, ang, half, info.r * P.ghost.reach[n])) do
            if n >= 3 then
                local o = nearestWhere(state, e[1], e[2], 9999)
                if o then Marks.ink(state, o, require("traits").GHOST_INK) end
            end
        end
    end
    if tier(state, "nacre_throat") > 0 then
        for _, e in ipairs(takeShots(state, x, y, ang, half, info.r)) do require("cardfx").swallowed(state, e[1], e[2]) end
    end
    n = tier(state, "bursting_globs")
    if n > 0 then
        local B = X.SPINE.bursting
        X.pool(state, x + ux * info.r * P.pool.at, y + uy * info.r * P.pool.at, info.r * P.pool.r, B.time[n], 1,
            n >= 3 and B.dps or 0, "bursting_globs")
    end
    n = tier(state, "flash_bulbs")
    if n > 0 then
        s.bulbs = (s.bulbs or 0) + 1
        if s.bulbs >= X.SPINE.bulbs.every then
            s.bulbs = 0
            local R = info.r * P.bulbs.reach[n]
            A.emit(state, "reefstun", x + ux * R / 2, y + uy * R / 2, { radius = R / 2 })
            local list = {}
            for _, o in ipairs(state.aliens) do
                if not o.dead and A.isSolid(o) and inCone(x, y, ang, half, R, o.cx, o.cy) then list[#list + 1] = o end
            end
            for _, o in ipairs(list) do
                Marks.paralyse(state, o, X.SPINE.bulbs.para)
                if n >= 3 and not o.dead then
                    as(state, "flash_bulbs", function() A.damageFish(state, o, info.damage * X.SPINE.bulbs.hit) end)
                end
            end
        end
    end
    n = tier(state, "rebound")
    if n > 0 and #info.hits == 0 then
        require("cardfx").refundDash(state, P.rebound.back[n], x, y)
        if n >= 3 then s.reboundHard = true end
    end
    n = tier(state, "bloodhound")
    if n > 0 and info.kills > 0 then
        local skip = {}
        for _, a in ipairs(info.hits) do skip[a] = true end
        local o = nearestWhere(state, x, y, P.hound.reach, (n < 2) and wounded or nil, skip)
        if o then
            A.emit(state, "dashburst", o.cx, o.cy, { radius = info.r * 0.5, ang = math.atan2(o.cy - y, o.cx - x),
                half = info.half, hound = true })
            as(state, "bloodhound", function() A.damageFish(state, o, info.damage) end)
            if n >= 3 and not o.dead then X.bleed(state, o, "bloodhound") end
        end
    end
end

-- Lure Gut's lures: those waiting grow while there is room (3 at once).
function X.growLures(state, px, py)
    local s, B = S(state), X.BELLY
    local t = tier(state, "lure_gut")
    if t <= 0 then s.lureWait = 0; return end
    s.lures = s.lures or {}
    while (s.lureWait or 0) > 0 and #s.lures < B.luregut.cap do
        s.lureWait = s.lureWait - 1
        s.lures[#s.lures + 1] = { x = px, y = py, t = B.luregut.life[t], para = t >= 3, bit = {} }
    end
end

-- A glob of yours left the water (cardfx.lua globGone).
function X.globGone(state, b)
    X.globEnded(state, b, b.x + b.w / 2, b.y + b.h / 2)
end

-- Each tick: trails, wakes, orbits, latches, darts.
function X.spineTick(state, dt)
    local P, A, s = X.SPINE, api(), state.cardfx2
    local p = state.player
    -- Venom Darts: every 2 s, 2 (3) darts at the fish near you.
    local n = tier(state, "venom_darts")
    if n > 0 and p and #state.aliens > 0 then
        s = S(state)
        s.dartT = (s.dartT or P.darts.every) - dt
        if s.dartT <= 0 then
            s.dartT = P.darts.every
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            local skip = {}
            local sp = state.stats.bulletSpeed * P.darts.speed
            as(state, "venom_darts", function()
                for _ = 1, P.darts.n[n] do
                    local o = nearestWhere(state, px, py, P.darts.reach, nil, skip)
                    if not o then break end
                    skip[o] = true
                    local dx, dy = o.cx - px, o.cy - py
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local g = A.addGlob(state, px, py, dx / d * sp, dy / d * sp, "spread", P.darts.dmg)
                    g.venomDart = n
                    g.mods = g.mods or {}
                    g.mods.seek = require("traits").SPORE_SEEK
                end
            end)
        end
    end
    -- The Eel's dash (its snap's cards): Venom Streamers and Ink Lines trail
    -- it, Static Wake zaps the fish it passes, each once a dash.
    if state.dashBurst and p and (p.dashTimer or 0) > 0 then
        local vn, inkn, wn = tier(state, "venom_streamers"), tier(state, "ink_lines"), tier(state, "static_wake")
        if vn > 0 or inkn > 0 or wn > 0 then
            s = S(state)
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            if p.dashTimer > (s.dashT or 0) + 1e-9 then s.wakeHit = {} end   -- (a new dash)
            s.dashT = p.dashTimer
            s.dashTrailT = (s.dashTrailT or 0) - dt
            if (vn > 0 or inkn > 0) and s.dashTrailT <= 0 then
                s.dashTrailT = P.streamers.every
                s.trails = s.trails or {}
                if vn > 0 then
                    s.trails[#s.trails + 1] = { x = px, y = py, t = P.streamers.life[vn], kind = "venom", venom = true,
                        spread = vn >= 3 }
                end
                if inkn > 0 then
                    s.trails[#s.trails + 1] = { x = px, y = py, t = P.inklines.life[inkn], kind = "ink",
                        slowShots = inkn < 3, wipeShots = inkn >= 3, takeShots = inkn >= 3 }
                end
            end
            if wn > 0 then
                s.wakeHit = s.wakeHit or {}
                local dmg = state.stats.damage * require("game").SNAP.damage * P.wake.dmg
                local list = {}
                near(state, px, py, P.wake.dashR[wn], function(o) if not s.wakeHit[o] then s.wakeHit[o] = true; list[#list + 1] = o end end)
                for _, o in ipairs(list) do
                    if not o.dead then
                        as(state, "static_wake", function() A.damageFish(state, o, dmg) end)
                        if wn >= 3 and not o.dead then Marks.paralyse(state, o, P.wake.para) end
                        A.emit(state, "arc", px, py, { tx = o.cx, ty = o.cy })
                    end
                end
            end
        end
    elseif s then
        s.dashT = 0
    end
    if not s then return end
    -- The globs in flight: trails, wakes, orbits.
    local trails = s.trails
    local blocks
    local bullets = state.bullets
    for i = 1, #bullets do
        local b = bullets[i]
        if b.owner == "player" then
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            if b.trail then
                b.trailT = (b.trailT or 0) - dt
                if b.trailT <= 0 then
                    b.trailT = P.streamers.every
                    trails = trails or {}
                    s.trails = trails
                    if b.trail ~= "ink" then
                        local vn = math.max(1, tier(state, "venom_streamers"))
                        trails[#trails + 1] = { x = cx, y = cy, t = P.streamers.life[vn], kind = "venom", venom = true,
                            spread = vn >= 3 }
                    end
                    if b.trail ~= "venom" then
                        local inkn = math.max(1, tier(state, "ink_lines"))
                        trails[#trails + 1] = { x = cx, y = cy, t = P.inklines.life[inkn], kind = "ink",
                            slowShots = inkn < 3, wipeShots = inkn >= 3, takeShots = inkn >= 3 }
                    end
                end
            end
            if b.wake then                                   -- Static Wake: zap fish it passes
                local wn = math.max(1, tier(state, "static_wake"))
                local r = P.wake.r[wn]
                local dmg = (b.damage or state.stats.damage) * P.wake.dmg
                near(state, cx, cy, r, function(o)
                    if not b.wake[o] then
                        b.wake[o] = true
                        blocks = blocks or {}
                        blocks[#blocks + 1] = { zap = o, dmg = dmg, x = cx, y = cy, para = wn >= 3 }
                    end
                end)
            end
            local o = b.orbit
            if o and p then                                  -- Orbit Pearls: once round you, then off
                o.t = o.t + dt
                local px, py = p.x + p.w / 2, p.y + p.h / 2
                if o.t < P.orbit.time then
                    local ang = o.a0 + o.t / P.orbit.time * 2 * math.pi
                    b.x, b.y = px + math.cos(ang) * P.orbit.r - b.w / 2, py + math.sin(ang) * P.orbit.r - b.h / 2
                    b.vx, b.vy = 0, 0
                    blocks = blocks or {}
                    blocks[#blocks + 1] = { x = px + math.cos(ang) * P.orbit.r, y = py + math.sin(ang) * P.orbit.r, block = true }
                else
                    b.orbit = nil
                    local f = nearestWhere(state, cx, cy, 2000)
                    local dx, dy = 0, -1
                    if f then
                        dx, dy = f.cx - cx, f.cy - cy
                        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                        dx, dy = dx / d, dy / d
                    end
                    b.vx, b.vy = dx * o.speed, dy * o.speed
                end
            end
        end
    end
    -- (After the walk over the shots: zaps and blocks change the lists.)
    if blocks then
        local on = tier(state, "orbit_pearls")
        for _, k in ipairs(blocks) do
            if k.zap then
                if not k.zap.dead then
                    as(state, "static_wake", function() A.damageFish(state, k.zap, k.dmg) end)
                    A.emit(state, "arc", k.x, k.y, { tx = k.zap.cx, ty = k.zap.cy })
                    if k.para and not k.zap.dead then Marks.paralyse(state, k.zap, P.wake.para) end
                end
            elseif k.block then
                local got = A.clearShots(state, k.x, k.y, P.orbit.block) or 0
                if got > 0 and on >= 3 then
                    s.orbitSwallow = (s.orbitSwallow or 0) + got
                    while s.orbitSwallow >= P.orbit.shell do
                        s.orbitSwallow = s.orbitSwallow - P.orbit.shell
                        X.loadShell(state, k.x, k.y)
                    end
                end
            end
        end
    end
    -- Lamprey Globs: latched globs bite on.
    local latches = s.latches
    if latches and #latches > 0 then
        for i = #latches, 1, -1 do
            local L = latches[i]
            L.t = L.t - dt
            if L.a.dead or L.bites <= 0 then
                table.remove(latches, i)
            elseif L.t <= 0 then
                L.t, L.bites = P.lamprey.gap, L.bites - 1
                as(state, "lamprey_globs", function() A.damageFish(state, L.a, L.dmg) end)
                if L.bleed and not L.a.dead then X.bleed(state, L.a, "lamprey_globs") end
            end
        end
    end
end

-- A fish died (X.onKill): a fish dying in a spreading venom trail (Venom
-- Streamers III, Nettle Wake III) spreads 2 stacks.
function X.spineKill(state, a)
    if a.streamSpread and a.streamedAt and (state.waveTime or 0) - a.streamedAt <= 1.0 then
        local P = X.SPINE.streamers
        near(state, a.cx, a.cy, P.spreadR, function(o) Marks.poison(state, o, P.spread) end, a)
    end
end

-- Trail points (s.trails), left by globs and dashes, each with its own
-- effects: venom stings fish in it a stack a second (spread: its fish
-- spread at death); inkFish inks fish crossing it for that long;
-- slowShots halves enemy shots crossing it, once; wipeShots wipes them
-- (blockShell: every 4 wiped load a shell, Coral Wake III).
X.TRAIL_R, X.SHOT_R = 16, 14
function X.trailTick(state, dt)
    local s = state.cardfx2
    local trails = s and s.trails
    if not trails or #trails == 0 then return end
    local A = api()
    local now = state.waveTime or 0
    local r2, sr2 = X.TRAIL_R * X.TRAIL_R, X.SHOT_R * X.SHOT_R
    local bullets = state.bullets
    local doomed, blocked, taken
    for i = #trails, 1, -1 do
        local tr = trails[i]
        tr.t = tr.t - dt
        if tr.t <= 0 then
            table.remove(trails, i)
        else
            if tr.venom or tr.inkFish then
                for _, a in ipairs(state.aliens) do
                    if not a.dead then
                        local dx, dy = a.cx - tr.x, a.cy - tr.y
                        if dx * dx + dy * dy <= (tr.r and tr.r * tr.r or r2) + (a.w * 0.5) ^ 2 then
                            if tr.venom and (a.streamCD or -1) <= now then
                                a.streamCD = now + X.SPINE.streamers.cd
                                a.streamedAt, a.streamSpread = now, tr.spread or nil
                                Marks.poison(state, a, 1)
                            end
                            if tr.inkFish then Marks.ink(state, a, tr.inkFish) end
                        end
                    end
                end
            end
            if tr.slowShots or tr.wipeShots then
                for _, b in ipairs(bullets) do
                    if b.owner == "alien" and not (doomed and doomed[b]) then
                        local dx, dy = b.x + b.w / 2 - tr.x, b.y + b.h / 2 - tr.y
                        if dx * dx + dy * dy <= sr2 then
                            if tr.wipeShots then
                                doomed = doomed or {}
                                doomed[b] = true
                                if tr.blockShell then blocked = (blocked or 0) + 1 end
                                if tr.takeShots then                 -- ink takes it (ink.lua)
                                    taken = taken or {}
                                    taken[#taken + 1] = { b.x + b.w / 2, b.y + b.h / 2 }
                                end
                            elseif not b.inkSlowed then
                                b.inkSlowed = true
                                b.vx, b.vy = (b.vx or 0) * X.SPINE.inklines.slow, (b.vy or 0) * X.SPINE.inklines.slow
                            end
                        end
                    end
                end
            end
        end
    end
    if doomed then
        local kept = 0
        for i = 1, #bullets do
            local b = bullets[i]
            if not doomed[b] then kept = kept + 1; bullets[kept] = b end
        end
        for i = #bullets, kept + 1, -1 do bullets[i] = nil end
    end
    if taken then for _, q in ipairs(taken) do require("ink").shotAt(state, q[1], q[2]) end end
    if blocked then
        s.coralBlocked = (s.coralBlocked or 0) + blocked
        local p = state.player
        while s.coralBlocked >= 4 do
            s.coralBlocked = s.coralBlocked - 4
            X.loadShell(state, p.x + p.w / 2, p.y + p.h / 2)
        end
    end
end

-- Points every step px from (x0, y0) to (x1, y1), each a copy of proto.
function X.trailAlong(state, x0, y0, x1, y1, step, proto)
    local s = S(state)
    s.trails = s.trails or {}
    local dx, dy = x1 - x0, y1 - y0
    local k = math.floor(math.sqrt(dx * dx + dy * dy) / step) + 1
    for i = 0, k - 1 do
        local u = (k == 1) and 1 or i / (k - 1)
        local tr = { x = x0 + dx * u, y = y0 + dy * u }
        for key, v in pairs(proto) do tr[key] = v end
        s.trails[#s.trails + 1] = tr
    end
end

---------------------------------------------------------------------------
-- The Fins: what your dash does or leaves.

X.FINS = {
    nettle   = { life = { 2, 3, 3 }, step = 22 },
    flare    = { r = { 90, 120, 120 }, stacks = 2, leapR = 150 },
    jet      = { r = 80, stacks = { 2, 3, 3 }, poolR = 60, pool = 2 },
    melting  = { stacks = { 2, 3, 3 }, at = 5 },
    sparks   = { n = { 3, 5, 5 }, life = 2, r = 18, para = 0.5, arcR = 110 },
    storm    = { n = { 3, 5, 5 }, reach = 70, share = 0.5, para = 0.5 },
    pod      = { hatch = { 2, 1, 1 }, r = 22, spores = 3 },
    spawning = { spores = { 2, 3, 3 }, turnAt = 3 },
    inktrail = { life = { 2, 3, 3 }, ink = { 2, 3, 3 }, step = 22 },
    phantom  = { safe = { 0.3, 0.5, 0.5 } },
    lunge    = { back = { 1 / 3, 0.5, 0.5 } },
    tearing  = { stacks = { 2, 3, 3 } },
    pearlbite = { every = { 5, 3, 3 }, wipeR = 150 },
    coral    = { life = { 2, 3, 3 }, step = 18 },
}

local function playerAt(state)
    local p = state.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A dash began at (x, y) (cardfx.lua onDash).
function X.onDash(state, x, y)
    local F, A, s = X.FINS, api(), S(state)
    s.dashBites, s.lunged = 0, false
    if tier(state, "flash_eye") > 0 then s.flashReady = true end      -- Flash Eye (the Eyes)
    -- Corrosive Jet: acid sprays behind your start.
    local n = tier(state, "jet_spray")
    if n > 0 then
        near(state, x, y, F.jet.r, function(o) Marks.corrode(state, o, F.jet.stacks[n]) end)
        A.emit(state, "caustic", x, y, { radius = F.jet.r })
        if n >= 3 then X.pool(state, x, y, F.jet.poolR, F.jet.pool, 1, 0, "jet_spray") end
    end
    -- Seed Pod: a pod at your start hatches a hatchling.
    n = tier(state, "seed_pod")
    if n > 0 then
        s.pods = s.pods or {}
        s.pods[#s.pods + 1] = { x = x, y = y, t = F.pod.hatch[n], burst = n >= 3 }
    end
    -- Pearl Bite III: a dash with 3 shells loaded wipes the shots near you.
    if tier(state, "pearl_bite") >= 3 and X.shellsFull(state, 3) then
        X.wipeLater(state, x, y, F.pearlbite.wipeR)
        A.emit(state, "pulse", x, y, { radius = F.pearlbite.wipeR })
    end
end

-- A dash ended at (x, y), from (fx, fy) (cardfx.lua dashEnd).
function X.dashEnd(state, fx, fy, x, y)
    local F, A = X.FINS, api()
    -- Nettle Wake: nettles along the path.
    local n = tier(state, "nettle_wake")
    if n > 0 then
        X.trailAlong(state, fx, fy, x, y, F.nettle.step, { t = F.nettle.life[n], kind = "venom", venom = true, spread = n >= 3 })
    end
    -- Ink Trail: ink along the path.
    n = tier(state, "ink_trail")
    if n > 0 then
        X.trailAlong(state, fx, fy, x, y, F.inktrail.step, { t = F.inktrail.life[n], kind = "ink", inkFish = F.inktrail.ink[n],
            wipeShots = n >= 3, takeShots = n >= 3 })
    end
    -- Coral Wake: a coral line that blocks shots.
    n = tier(state, "coral_wake")
    if n > 0 then
        X.trailAlong(state, fx, fy, x, y, F.coral.step, { t = F.coral.life[n], kind = "coral", wipeShots = true,
            blockShell = n >= 3 })
    end
    -- Escape Reflex III: the dash after a crack leaves shot-wiping ink.
    local s = S(state)
    if s.inkDash then
        s.inkDash = false
        X.trailAlong(state, fx, fy, x, y, X.HIDE.escape.step, { t = X.HIDE.escape.life, kind = "ink", wipeShots = true,
            takeShots = true })
    end
    -- Venom Flare: venom bursts round where you stop.
    n = tier(state, "venom_flare")
    if n > 0 then
        local hit = {}
        near(state, x, y, F.flare.r[n], function(o) Marks.poison(state, o, F.flare.stacks); hit[#hit + 1] = o end)
        A.emit(state, "venom", x, y, { radius = F.flare.r[n] })
        if n >= 3 then
            for _, o in ipairs(hit) do
                local m = nearestWhere(state, o.cx, o.cy, F.flare.leapR, nil, { [o] = true })
                if m then Marks.poison(state, m, 1) end
            end
        end
    end
    -- Spark Trail: sparks along the path.
    n = tier(state, "spark_trail")
    if n > 0 then
        local s = S(state)
        s.sparks = s.sparks or {}
        local k = F.sparks.n[n]
        for i = 1, k do
            local u = (i - 0.5) / k
            s.sparks[#s.sparks + 1] = { x = fx + (x - fx) * u, y = fy + (y - fy) * u, t = F.sparks.life, arc = n >= 3 }
        end
    end
    -- Storm Dash: arcs to the fish near the path.
    n = tier(state, "storm_dash")
    if n > 0 then
        local dx, dy = x - fx, y - fy
        local L2 = math.max(1, dx * dx + dy * dy)
        local list = {}
        for _, o in ipairs(state.aliens) do
            if not o.dead and A.isSolid(o) then
                local u = math.max(0, math.min(1, ((o.cx - fx) * dx + (o.cy - fy) * dy) / L2))
                local qx, qy = fx + dx * u, fy + dy * u
                local d2 = (o.cx - qx) ^ 2 + (o.cy - qy) ^ 2
                if d2 <= F.storm.reach * F.storm.reach then list[#list + 1] = { o = o, d = d2, x = qx, y = qy } end
            end
        end
        table.sort(list, function(a, b) return a.d < b.d end)
        local dmg = state.stats.damage * A.damageMul(state) * F.storm.share
        for i = 1, math.min(#list, F.storm.n[n]) do
            local e = list[i]
            as(state, "storm_dash", function() A.damageFish(state, e.o, dmg) end)
            A.emit(state, "arc", e.x, e.y, { tx = e.o.cx, ty = e.o.cy })
            if n >= 3 and not e.o.dead then Marks.paralyse(state, e.o, F.storm.para) end
        end
    end
    -- Phantom Fins: enemy shots pass through you a moment longer.
    n = tier(state, "phantom_fins")
    if n > 0 and state.player then
        local p = state.player
        p.dashSafe = math.max(p.dashSafe or 0, F.phantom.safe[n])
        S(state).phantomT = F.phantom.safe[n]
        A.emit(state, "phantom", x, y)
    end
end

-- Your dash bit fish a (cardfx.lua dashBit: before the bite's damage).
-- kills: the bite kills a outright (W65): the marks land on the fish
-- around it instead (cardfx.lua CardFx.biteTargets), its extra bites too.
function X.dashBit(state, a, kills)
    local F, A, s = X.FINS, api(), S(state)
    s.dashBites = (s.dashBites or 0) + 1
    local CF = require("cardfx")
    local targets = CF.biteTargets(state, a, kills)
    local function bite3(o, id)                              -- (a bite's damage: 3x yours)
        as(state, id, function() A.damageFish(state, o, state.stats.damage * 3 * A.damageMul(state)) end)
    end
    -- Melting Fins: corrode; III: a bite on a fish at 5 stacks hits twice
    -- (around a kill: a fish there at 5 stacks takes a bite's damage).
    local n = tier(state, "melting_fins")
    if n > 0 then
        for _, o in ipairs(targets) do
            if not o.dead then
                local full = (o.corrodeStacks or 0) >= F.melting.at and (o.corrodeT or 0) > 0
                Marks.corrode(state, o, F.melting.stacks[n])
                if n >= 3 and full then bite3(o, "melting_fins") end
            end
        end
    end
    -- Tearing Fins: bleed; III: a bite on a bleeding fish bites twice
    -- (around a kill: a fish there already bleeding takes a bite's damage).
    n = tier(state, "tearing_fins")
    if n > 0 then
        for _, o in ipairs(targets) do
            if not o.dead then
                local was = o.bleed
                for _ = 1, F.tearing.stacks[n] do X.bleed(state, o, "tearing_fins") end
                if n >= 3 and was and not o.dead then bite3(o, "tearing_fins") end
            end
        end
    end
    -- Spawning Run: the fish is infected (a kill bursts it into spores
    -- there and then); III turns the 3rd fish a dash bites (one it kills:
    -- the fish nearest it).
    n = tier(state, "spawning_run")
    if n > 0 and not a.dead then
        a.infected = F.spawning.spores[n]
        if n >= 3 and s.dashBites == F.spawning.turnAt then
            local o = a
            if kills then o = A.nearestFish(state, a.cx, a.cy, CF.SPREAD, { [a] = true }) end
            if o and o.type ~= "mothership" and not o.boss then Marks.turn(state, o) end
        end
    end
    -- Hunter's Lunge: a bite on a wounded fish gives back dash, once a dash.
    n = tier(state, "hunters_lunge")
    if n > 0 and not s.lunged and not a.dead and wounded(a) then
        s.lunged = true
        require("cardfx").refundDash(state, F.lunge.back[n], a.cx, a.cy)
        if n >= 3 then state.chain = (state.chain or 0) + 1 end
    end
    -- Pearl Bite: every 5th (3rd) dash bite loads a shell.
    n = tier(state, "pearl_bite")
    if n > 0 then
        s.pearlBites = (s.pearlBites or 0) + 1
        if s.pearlBites >= F.pearlbite.every[n] then
            s.pearlBites = 0
            X.loadShell(state, a.cx, a.cy)
        end
    end
    X.hideBit(state, a, kills)                              -- Vengeful Hide (the Hide)
    X.heartBit(state, a, kills)                             -- Killing Beat (the Heart)
    X.crestBit(state, a, kills)                             -- Apex Predator (the Crest)
end

-- A fish died (X.onKill): Spawning Run's infected fish burst into spores.
function X.finsKill(state, a)
    if a.infected then
        require("cardfx").spores(state, a.cx, a.cy, a.infected, "spawning_run")
        a.infected = nil
    end
end

-- Each tick: pods hatch, sparks catch fish, the phantom's slips.
function X.finsTick(state, dt)
    local s = state.cardfx2
    if not s then return end
    local F, A = X.FINS, api()
    local pods = s.pods
    if pods and #pods > 0 then
        for i = #pods, 1, -1 do
            local pod = pods[i]
            pod.t = pod.t - dt
            local touched = pod.burst and nearestWhere(state, pod.x, pod.y, F.pod.r + 16)
            if touched then
                table.remove(pods, i)
                require("cardfx").spores(state, pod.x, pod.y, F.pod.spores, "seed_pod")
            elseif pod.t <= 0 then
                table.remove(pods, i)
                require("arsenal").addHatchling(state, pod.x, pod.y)
                A.emit(state, "brood", pod.x, pod.y)
            end
        end
    end
    local sparks = s.sparks
    if sparks and #sparks > 0 then
        for i = #sparks, 1, -1 do
            local sp = sparks[i]
            sp.t = sp.t - dt
            local o = sp.t > 0 and nearestWhere(state, sp.x, sp.y, F.sparks.r + 16)
            if o then
                table.remove(sparks, i)
                Marks.paralyse(state, o, F.sparks.para)
                A.emit(state, "arc", sp.x, sp.y, { tx = o.cx, ty = o.cy })
                if sp.arc then
                    local m = nearestWhere(state, o.cx, o.cy, F.sparks.arcR, nil, { [o] = true })
                    if m then
                        Marks.paralyse(state, m, F.sparks.para)
                        A.emit(state, "arc", o.cx, o.cy, { tx = m.cx, ty = m.cy })
                    end
                end
            elseif sp.t <= 0 then
                table.remove(sparks, i)
            end
        end
    end
    -- Phantom Fins III: a shot through you in the grace is a slip.
    if s.phantomT and s.phantomT > 0 then
        s.phantomT = s.phantomT - dt
        if tier(state, "phantom_fins") >= 3 then require("cardfx").slip(state, true) end
    end
end

---------------------------------------------------------------------------
-- The Gills: what circles or surrounds you. Companions sit at an angle and
-- radius round you (s.gills[id], each {x, y, ...}), moved each tick.

X.GILLS = {
    urchin    = { n = { 1, 2, 2 }, r = 42, period = 1.4, size = 12, stacks = 2, cd = 0.5, spillAt = 8, spill = 2, spillR = 60 },
    puffer    = { r = 58, period = 6, every = { 4, 3, 3 }, puffR = 80, stacks = 2, hit = 1 },
    mist      = { r = { 70, 100, 100 }, every = 1, dps = 0.5 },
    cucumber  = { r = 50, period = 8, every = { 5, 4, 4 }, reach = 250, poolR = 60, pool = 2, dps = 0.5 },
    firefly   = { r = 64, period = 2.2, every = { 2, 1.5, 1.5 }, reach = 160, hit = 1, para = 0.5 },
    ring      = { r = 80, para = { 0.5, 1, 1 }, again = 3, hit = 1 },
    polyp     = { every = { 4, 3, 3 }, max = 4, r = 70, period = 5, size = 10, spores = { 2, 2, 3 } },
    eggs      = { n = { 3, 3, 4 }, r = 55, period = 3, size = 10, regrow = { 5, 4, 4 } },
    halo      = { r = { 90, 120, 120 }, ink = 0.3 },
    hare      = { lag = 0.35, every = { 5, 4, 4 }, r = 100, ink = 2, life = { 2, 2, 3 } },   -- r: its cloud's width
    -- (dps 0.3 -> 0.5, W68, the owner, 2026-12-08: the weakest common Gills
    -- after W65's Cookiecutter, 0.17-0.38 hp a second against the Firefly's
    -- 0.39-0.47.)
    lampreys  = { n = { 2, 3, 3 }, reach = 140, time = 3, dps = 0.5, rest = 1 },
    -- (W65, the owner, 2026-12-07: "1/10th of a fish's health occasionally
    -- just isn't a lot of value": a tenth of its health, at least half your
    -- damage, became hit x your damage, on a boss part too. 2x: the rare's
    -- step over the common Firefly Squid's 1x at the same rhythm.)
    cookie    = { r = 48, period = 2.6, every = { 2, 1.5, 1.5 }, reach = 120, hit = 2 },
    pearls    = { n = { 1, 2, 2 }, r = 45, period = 1.8, size = 12, every = { 4, 4, 3 } },
    turtle    = { saves = { 1, 2, 2 }, r = 150, push = 60, safe = 0.6 },
}

-- Companion k of n of a kind, round (px, py): its place this tick.
local function orbitAt(px, py, r, period, k, n, t, phase)
    local a = (phase or 0) + (k - 1) / n * 2 * math.pi + t / period * 2 * math.pi
    return px + math.cos(a) * r, py + math.sin(a) * r
end

-- The thickest school within reach of (x, y): the fish with most others
-- within 80 px; nil when none.
function X.thickest(state, x, y, reach)
    local best, bestN = nil, -1
    for _, a in ipairs(state.aliens) do
        if not a.dead and api().isSolid(a) then
            local dx, dy = a.cx - x, a.cy - y
            if not reach or dx * dx + dy * dy <= reach * reach then
                local n = 0
                for _, o in ipairs(state.aliens) do
                    if o ~= a and not o.dead then
                        local ex, ey = o.cx - a.cx, o.cy - a.cy
                        if ex * ex + ey * ey <= 6400 then n = n + 1 end
                    end
                end
                if n > bestN then best, bestN = a, n end
            end
        end
    end
    return best
end

local function touching(a, x, y, size)
    local dx, dy = a.cx - x, a.cy - y
    local r = size + math.max(a.w, a.h) * 0.4
    return dx * dx + dy * dy <= r * r
end

-- A hit of n x your damage on fish a, credited to id.
local function strike(state, a, id, k)
    local A = api()
    as(state, id, function() A.damageFish(state, a, state.stats.damage * A.damageMul(state) * k) end)
end

function X.gillsTick(state, dt)
    local p = state.player
    if not p then return end
    local G, A = X.GILLS, api()
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local s = S(state)
    local g = s.gills or {}
    s.gills = g
    local t = state.waveTime or 0
    local clock = (s.gillsClock or 0) + dt
    s.gillsClock = clock
    local now = clock
    -- Sea Urchin: close, poisoning fish it touches.
    local n = tier(state, "urchin")
    if n > 0 then
        local list = {}
        for k = 1, G.urchin.n[n] do
            local x, y = orbitAt(px, py, G.urchin.r, G.urchin.period, k, G.urchin.n[n], clock)
            list[k] = { x = x, y = y }
            for _, a in ipairs(state.aliens) do
                if not a.dead and touching(a, x, y, G.urchin.size) and (a.urchinCD or -1) <= now then
                    a.urchinCD = now + G.urchin.cd
                    local full = (a.venomStacks or 0) >= G.urchin.spillAt
                    Marks.poison(state, a, G.urchin.stacks)
                    if n >= 3 and full then
                        near(state, a.cx, a.cy, G.urchin.spillR, function(o) Marks.poison(state, o, G.urchin.spill) end, a)
                    end
                end
            end
        end
        g.urchin = list
    else
        g.urchin = nil
    end
    -- Pufferfish: puffs every 4 (3) s.
    n = tier(state, "pufferfish")
    if n > 0 then
        local x, y = orbitAt(px, py, G.puffer.r, G.puffer.period, 1, 1, clock, 2.0)
        local pf = g.puffer or { t = G.puffer.every[n] }
        pf.x, pf.y = x, y
        pf.t = pf.t - dt
        pf.puff = math.max(0, (pf.puff or 0) - dt)
        if pf.t <= 0 then
            pf.t, pf.puff = G.puffer.every[n], 0.4
            A.emit(state, "venom", x, y, { radius = G.puffer.puffR })
            near(state, x, y, G.puffer.puffR, function(o)
                local was = o.venom
                Marks.poison(state, o, G.puffer.stacks)
                if n >= 3 and was then strike(state, o, "pufferfish", G.puffer.hit) end
            end)
        end
        g.puffer = pf
    else
        g.puffer = nil
    end
    -- Acid Mist: fish near you corrode a stack a second; III burns full ones.
    n = tier(state, "acid_mist")
    if n > 0 then
        s.mistT = (s.mistT or G.mist.every) - dt
        if s.mistT <= 0 then
            s.mistT = G.mist.every
            near(state, px, py, G.mist.r[n], function(o)
                if n >= 3 and (o.corrodeStacks or 0) >= Marks.CORRODE_MAX then strike(state, o, "acid_mist", G.mist.dps * G.mist.every) end
                if not o.dead then Marks.corrode(state, o, 1) end
            end)
        end
        g.mist = G.mist.r[n]
    else
        g.mist = nil
    end
    -- Sea Cucumber: acid at the thickest school.
    n = tier(state, "sea_cucumber")
    if n > 0 then
        local x, y = orbitAt(px, py, G.cucumber.r, G.cucumber.period, 1, 1, clock, 4.0)
        local c = g.cucumber or { t = G.cucumber.every[n] }
        c.x, c.y = x, y
        c.t = c.t - dt
        if c.t <= 0 then
            local a = X.thickest(state, x, y, G.cucumber.reach)
            if a then
                c.t = G.cucumber.every[n]
                X.pool(state, a.cx, a.cy, G.cucumber.poolR, G.cucumber.pool, 1, n >= 3 and G.cucumber.dps or 0, "sea_cucumber")
                A.emit(state, "caustic", a.cx, a.cy, { radius = G.cucumber.poolR })
            else
                c.t = 0.25
            end
        end
        g.cucumber = c
    else
        g.cucumber = nil
    end
    -- Firefly Squid: zaps the nearest fish.
    n = tier(state, "firefly_squid")
    if n > 0 then
        local x, y = orbitAt(px, py, G.firefly.r, G.firefly.period, 1, 1, clock, 1.0)
        local f = g.firefly or { t = G.firefly.every[n] }
        f.x, f.y = x, y
        f.t = f.t - dt
        if f.t <= 0 then
            local a = nearestWhere(state, x, y, G.firefly.reach)
            if a then
                f.t = G.firefly.every[n]
                A.emit(state, "arc", x, y, { tx = a.cx, ty = a.cy })
                strike(state, a, "firefly_squid", G.firefly.hit)
                if n >= 3 and not a.dead then Marks.paralyse(state, a, G.firefly.para) end
            else
                f.t = 0.2
            end
        end
        g.firefly = f
    else
        g.firefly = nil
    end
    -- Comb Ring: fish crossing in are paralysed; III hits those held inside.
    n = tier(state, "light_ring")
    if n > 0 then
        local r2 = G.ring.r * G.ring.r
        s.ringT = (s.ringT or 1) - dt
        local hitNow = s.ringT <= 0
        if hitNow then s.ringT = 1 end
        for _, a in ipairs(state.aliens) do
            if not a.dead then
                local dx, dy = a.cx - px, a.cy - py
                local inside = dx * dx + dy * dy <= r2
                if inside and not a.inRing and (a.ringAt or -99) + G.ring.again <= now then
                    a.ringAt = now
                    Marks.paralyse(state, a, G.ring.para[n])
                end
                if inside and hitNow and n >= 3 and (a.para or 0) > 0 then strike(state, a, "light_ring", G.ring.hit) end
                a.inRing = inside or nil
            end
        end
        g.ring = G.ring.r
    else
        g.ring = nil
    end
    -- Polyp Ring: polyps grow; a fish bursts one into spores.
    n = tier(state, "polyp_ring")
    if n > 0 then
        local pr = g.polyps or { list = {}, t = G.polyp.every[n] }
        pr.t = pr.t - dt
        if pr.t <= 0 then
            pr.t = G.polyp.every[n]
            if #pr.list < G.polyp.max then pr.list[#pr.list + 1] = {} end
        end
        for k = #pr.list, 1, -1 do
            local x, y = orbitAt(px, py, G.polyp.r, G.polyp.period, k, G.polyp.max, clock)
            pr.list[k].x, pr.list[k].y = x, y
            for _, a in ipairs(state.aliens) do
                if not a.dead and touching(a, x, y, G.polyp.size) then
                    table.remove(pr.list, k)
                    require("cardfx").spores(state, x, y, G.polyp.spores[n], "polyp_ring")
                    break
                end
            end
        end
        g.polyps = pr
    else
        g.polyps = nil
    end
    -- Egg Clutch: eggs hatch on a fish's touch and regrow.
    n = tier(state, "egg_clutch")
    if n > 0 then
        local eg = g.eggs or {}
        local count = G.eggs.n[n]
        for k = 1, count do
            local e = eg[k] or { regrow = 0 }
            eg[k] = e
            e.x, e.y = orbitAt(px, py, G.eggs.r, G.eggs.period, k, count, clock, 0.6)
            if e.regrow > 0 then
                e.regrow = e.regrow - dt
            else
                for _, a in ipairs(state.aliens) do
                    if not a.dead and touching(a, e.x, e.y, G.eggs.size) then
                        e.regrow = G.eggs.regrow[n]
                        require("arsenal").addHatchling(state, e.x, e.y)
                        A.emit(state, "brood", e.x, e.y)
                        break
                    end
                end
            end
        end
        for k = #eg, count + 1, -1 do eg[k] = nil end
        g.eggs = eg
    else
        g.eggs = nil
    end
    -- Ink Halo: fish within the ring fire on their own school; III slows them too.
    n = tier(state, "ink_halo")
    if n > 0 then
        near(state, px, py, G.halo.r[n], function(o)
            Marks.ink(state, o, G.halo.ink)
            if n >= 3 then o.slowT = math.max(o.slowT or 0, G.halo.ink) end
        end)
        g.halo = G.halo.r[n]
    else
        g.halo = nil
    end
    -- Sea Hare: trails you; squirts ink that wipes shots.
    n = tier(state, "sea_hare")
    if n > 0 then
        local h = g.hare or { x = px, y = py + 40, t = G.hare.every[n] }
        local k = math.min(1, dt / G.hare.lag)
        h.x, h.y = h.x + (px - 30 - h.x) * k, h.y + (py + 40 - h.y) * k
        h.t = h.t - dt
        h.squirt = math.max(0, (h.squirt or 0) - dt)
        if h.t <= 0 then
            h.t, h.squirt = G.hare.every[n], 0.5
            require("ink").cloud(state, h.x, h.y, G.hare.r / 2, G.hare.life[n])   -- (was a wipe: the Ink rework)
            if n >= 3 then near(state, h.x, h.y, G.hare.r, function(o) Marks.ink(state, o, G.hare.ink) end) end
        end
        g.hare = h
    else
        g.hare = nil
    end
    -- Lampreys: latch on the nearest fish, drain it, come back.
    n = tier(state, "lampreys")
    if n > 0 then
        local L = g.lampreys or {}
        local count = G.lampreys.n[n]
        local taken = {}
        for _, l in ipairs(L) do if l.target and not l.target.dead then taken[l.target] = true end end
        for k = 1, count do
            local l = L[k] or { rest = 0 }
            L[k] = l
            if l.target and (l.target.dead or l.t <= 0) then
                l.target, l.rest = nil, G.lampreys.rest
            end
            if l.target then
                l.t = l.t - dt
                l.x, l.y = l.target.cx, l.target.cy
                strike(state, l.target, "lampreys", G.lampreys.dps * dt)
                if n >= 3 and not l.target.dead and not l.target.bleed then X.bleed(state, l.target, "lampreys") end
            else
                l.x, l.y = orbitAt(px, py, 30, 1.2, k, count, clock)
                l.rest = math.max(0, (l.rest or 0) - dt)
                if l.rest <= 0 then
                    local a = nearestWhere(state, px, py, G.lampreys.reach, nil, taken)
                    if a then l.target, l.t, taken[a] = a, G.lampreys.time, true end
                end
            end
        end
        for k = #L, count + 1, -1 do L[k] = nil end
        g.lampreys = L
    else
        g.lampreys = nil
    end
    -- Cookiecutter: bites a chunk out of the nearest fish or boss part.
    n = tier(state, "cookiecutter")
    if n > 0 then
        local x, y = orbitAt(px, py, G.cookie.r, G.cookie.period, 1, 1, clock, 3.0)
        local c = g.cookie or { t = G.cookie.every[n] }
        c.x, c.y = x, y
        c.t = c.t - dt
        if c.t <= 0 then
            local a = require("trophyfx").nearest(state, x, y, G.cookie.reach)   -- (a fish, or a part as the cards' target)
            if a then
                c.t = G.cookie.every[n]
                strike(state, a, "cookiecutter", G.cookie.hit)
                A.emit(state, "bite", a.cx, a.cy, { type = a.type })
                if n >= 3 and not a.dead then X.bleed(state, a, "cookiecutter") end
            else
                c.t = 0.25
            end
        end
        g.cookie = c
    else
        g.cookie = nil
    end
    -- Pearl Orbit: pearls swallow the shots they touch.
    n = tier(state, "pearl_orbit")
    if n > 0 then
        local list = {}
        for k = 1, G.pearls.n[n] do
            local x, y = orbitAt(px, py, G.pearls.r, G.pearls.period, k, G.pearls.n[n], clock, 1.3)
            list[k] = { x = x, y = y }
            local got = A.clearShots(state, x, y, G.pearls.size) or 0
            if got > 0 then
                s.pearlSwallow = (s.pearlSwallow or 0) + got
                A.emit(state, "absorb", x, y, { charges = state.shellCharges or 0 })
                while s.pearlSwallow >= G.pearls.every[n] do
                    s.pearlSwallow = s.pearlSwallow - G.pearls.every[n]
                    X.loadShell(state, x, y)
                end
            end
        end
        g.pearls = list
    else
        g.pearls = nil
    end
    -- Sea Turtle: a new wave, its saves again.
    n = tier(state, "sea_turtle")
    if n > 0 then
        if s.turtleWave ~= state.wave then s.turtleWave, s.turtleSaves = state.wave, G.turtle.saves[n] end
        if (s.turtleSaves or 0) > 0 then
            local x, y = orbitAt(px, py, 36, 9, 1, 1, clock, 5.0)
            g.turtle = { x = x, y = y }
        else
            g.turtle = nil
        end
    else
        g.turtle = nil
    end
end

-- A hit would crack you (cardfx.lua guard): the Sea Turtle takes it, once
-- (twice) a wave. True when it did.
function X.guard(state)
    if X.dodge(state) then return true end                -- Ink Reserve (the Belly)
    local n = tier(state, "sea_turtle")
    if n == 0 then return false end
    local s, G = S(state), X.GILLS.turtle
    if s.turtleWave ~= state.wave then s.turtleWave, s.turtleSaves = state.wave, G.saves[n] end
    if (s.turtleSaves or 0) <= 0 then return false end
    s.turtleSaves = s.turtleSaves - 1
    local p = state.player
    p.invulnerable = math.max(p.invulnerable or 0, G.safe)
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    api().emit(state, "shieldbreak", x, y)
    if n >= 3 then
        near(state, x, y, G.r, function(o) X.shove(o, x, y, G.push) end)
        api().emit(state, "pulse", x, y, { radius = G.r })
    end
    return true
end

---------------------------------------------------------------------------
-- The Eyes: payoffs (what a hit on a marked fish is worth: they multiply)
-- and stances (how you fight now: they add to the general sum).

X.EYES = {
    necrotic  = { below = { 0.25, 1 / 3, 1 / 3 }, spreadR = 60 },
    lurking   = { still = 1, more = { 1, 2, 2 }, longer = 2 },
    weak      = { stacks = { 3, 5, 5 }, splashR = 60 },
    etcher    = { per = 0.10, max = { 4, 6, 6 }, leap = 2, leapR = 200 },
    flash     = { para = { 1, 1.5, 1.5 }, arcs = 2, arcR = 120, share = 0.5 },
    storm     = { per = 0.10, max = { 6, 8, 8 }, longer = 0.5 },
    hive      = { per = 0.10, max = { 4, 6, 6 } },
    puppet    = { mul = { 1.5, 2, 2 }, turnR = 150 },
    far       = { dist = 300, mul = { 1.2, 1.3, 1.3 }, ink = 1 },
    calm      = { r = 150, bonus = { 0.2, 0.3, 0.3 }, tempo = 1.2 },
    chain     = { per = 0.10, every = 5, max = { 3, 5, 5 }, longer = 0.5 },
    killer    = { below = 1 / 3, mul = { 1.4, 1.6, 1.6 }, back = 0.1 },
    pearl     = { per = { 0.1, 0.2, 0.2 }, wipeR = 150 },
    bastion   = { still = 1, r = { 50, 50, 70 }, every = { 4, 3, 3 } },
}

local function stillFor(state)
    return (state.trait and state.trait.still) or 0
end
local function bigFish(a) return a.elite or (a.maxHp or a.hp) >= 3 end

-- What fish a makes a hit on it worth now: the payoffs (cardfx.lua hitMul).
function X.hitMul(state, a)
    local E, m = X.EYES, 1
    local n = tier(state, "far_sight")
    if n > 0 then
        local p = state.player
        local dx, dy = a.cx - (p.x + p.w / 2), a.cy - (p.y + p.h / 2)
        if dx * dx + dy * dy >= E.far.dist * E.far.dist then
            m = m * E.far.mul[n]
            if n >= 3 then Marks.ink(state, a, E.far.ink) end
        end
    end
    n = tier(state, "killers_eye")
    if n > 0 and a.maxHp and a.hp < a.maxHp * E.killer.below then
        m = m * E.killer.mul[n]
        a.killerMarked = true
    end
    return m
end

-- The general sum's share now: the stances (cardfx.lua attackBonus).
function X.attackBonus(state)
    local E, s = X.EYES, state.cardfx2 or {}
    local b = 0
    local n = tier(state, "etchers_eye")
    if n > 0 then b = b + E.etcher.per * math.min(E.etcher.max[n], s.corroded or 0) end
    n = tier(state, "storm_eye")
    if n > 0 then b = b + E.storm.per * math.min(E.storm.max[n], s.held or 0) end
    n = tier(state, "hive_eye")
    if n > 0 then b = b + E.hive.per * math.min(E.hive.max[n], s.brood or 0) end
    n = tier(state, "calm_eye")
    if n > 0 and s.calm then b = b + E.calm.bonus[n] end
    n = tier(state, "chain_focus")
    if n > 0 then b = b + E.chain.per * math.min(E.chain.max[n], math.floor((state.chain or 0) / E.chain.every)) end
    n = tier(state, "pearl_eye")
    if n > 0 then b = b + E.pearl.per[n] * X.shellsLoaded(state) end
    return b + X.hideBonus(state) + X.crestBonus(state)     -- Blood Rage (the Hide), Bloodlust III
end

-- How much faster you spit and your dash regrows (traits.lua tempo).
function X.tempo(state)
    local s = state.cardfx2
    local m = X.crestTempo(state)                           -- Bloodlust (the Crest)
    if tier(state, "calm_eye") >= 3 and s and s.calm then m = m * X.EYES.calm.tempo end
    return m
end

-- Seconds more that poison you apply lasts (cardfx.lua poisonTime).
function X.poisonLonger(state)
    local more = (tier(state, "blight") >= 2) and X.CREST.blight.longer or 0     -- Blight II (the Crest)
    if tier(state, "lurking_eye") >= 3 and stillFor(state) >= X.EYES.lurking.still then return more + X.EYES.lurking.longer end
    return more
end

-- How long corrode you apply lasts at least (marks.lua corrode): Deep Corrosion II.
function X.corrodeTime(state)
    local n = tier(state, "deep_corrosion")
    return n > 0 and X.CREST.deep.time[n] or 0
end

-- Seconds more that paralysis you cause lasts (marks.lua paralyse).
function X.paraLonger(state)
    if tier(state, "storm_eye") >= 3 then return X.EYES.storm.longer end
    return 0
end

-- A turned fish's bite, times this (marks.lua turnBite).
function X.turnMul(state)
    local n = tier(state, "puppeteer_eye")
    return n > 0 and X.EYES.puppet.mul[n] or 1
end

-- Every hit of your attack (from X.onHit).
function X.eyesHit(state, a, dmg, src)
    local E, A, s = X.EYES, api(), S(state)
    if not living(a) then return end
    -- Lurking Eye: kept still, hits add poison.
    local n = tier(state, "lurking_eye")
    if n > 0 and stillFor(state) >= E.lurking.still then Marks.poison(state, a, E.lurking.more[n]) end
    -- Weak Point: the first hit on an elite or big fish corrodes it.
    n = tier(state, "weak_point")
    if n > 0 and bigFish(a) and not a.weakHit then
        a.weakHit = true
        Marks.corrode(state, a, E.weak.stacks[n])
        if n >= 3 then near(state, a.cx, a.cy, E.weak.splashR, function(o) Marks.corrode(state, o, 1) end, a) end
    end
    -- Flash Eye: the first hit after a dash paralyses; III arcs.
    n = tier(state, "flash_eye")
    if n > 0 and s.flashReady then
        s.flashReady = false
        Marks.paralyse(state, a, E.flash.para[n])
        if n >= 3 then
            local skip, from = { [a] = true }, a
            for _ = 1, E.flash.arcs do
                local o = A.nearestFish(state, from.cx, from.cy, E.flash.arcR, skip)
                if not o then break end
                skip[o] = true
                as(state, "flash_eye", function() A.damageFish(state, o, (dmg or state.stats.damage) * E.flash.share) end)
                A.emit(state, "arc", from.cx, from.cy, { tx = o.cx, ty = o.cy })
                from = o
            end
        end
    end
end

-- A fish died (from X.onKill).
function X.eyesKill(state, a)
    local E, A = X.EYES, api()
    -- Killer's Eye III: a kill it marked gives back dash.
    if a.killerMarked and tier(state, "killers_eye") >= 3 then
        require("cardfx").refundDash(state, E.killer.back, a.cx, a.cy)
    end
    -- Etcher's Eye III: a corroded fish's death corrodes the nearest.
    if (a.corrodeT or 0) > 0 and tier(state, "etchers_eye") >= 3 then
        local o = nearestWhere(state, a.cx, a.cy, E.etcher.leapR, nil, { [a] = true })
        if o then Marks.corrode(state, o, E.etcher.leap) end
    end
    -- Hive Eye III: your brood's kills hatch a spore.
    if tier(state, "hive_eye") >= 3 then
        local g = state.hitGlob
        local CF = require("cardfx")
        if (g and g.spore) or (not g and CF.BROOD_SRC[state.dmgSrc]) then
            CF.spores(state, a.cx, a.cy, 1, "hive_eye")
        end
    end
    -- Puppeteer's Eye III: a turned fish's kill turns the fish nearest it.
    if a.turnBitAt and tier(state, "puppeteer_eye") >= 3 and (state.waveTime or 0) - a.turnBitAt <= 0.5 then
        local o = nearestWhere(state, a.cx, a.cy, E.puppet.turnR, function(f) return not f.frenzy and isFish(f) end, { [a] = true })
        if o then Marks.turn(state, o) end
    end
    -- Chain Focus III: the chain lasts longer.
    if tier(state, "chain_focus") >= 3 then state.chainTimer = (state.chainTimer or 0) + E.chain.longer end
end

-- Each tick: what the stances count, and the Eyes that act on their own.
function X.eyesTick(state, dt)
    local E, A = X.EYES, api()
    local s = state.cardfx2
    local any = tier(state, "etchers_eye") + tier(state, "storm_eye") + tier(state, "hive_eye") + tier(state, "calm_eye")
        + tier(state, "necrotic_eye") + tier(state, "pearl_eye") + tier(state, "bastion_eye") + tier(state, "flash_eye")
    if any == 0 then return end
    s = S(state)
    local corroded, held = 0, 0
    local nec = tier(state, "necrotic_eye")
    local doomed
    for _, a in ipairs(state.aliens) do
        if not a.dead then
            if (a.corrodeT or 0) > 0 then corroded = corroded + 1 end
            if (a.para or 0) > 0 then held = held + 1 end
            if nec > 0 and a.venom and isFish(a) and a.maxHp and a.hp > 1e-9 and a.hp < a.maxHp * E.necrotic.below[nec] then
                doomed = doomed or {}
                doomed[#doomed + 1] = a
            end
        end
    end
    -- A boss (the owner's pick, 2026-12-07: a part counts as N fish): a
    -- corroded part counts as one fish a corrode stack; a stunned boss as
    -- X.BOSS_HELD held fish (a boss is never paralysed).
    local b = state.boss
    if b then
        for _, p in ipairs(b.list) do
            if not p.dead and (p.corrodeT or 0) > 0 then corroded = corroded + (p.corrodeStacks or 1) end
        end
        if require("cardfx").bossStunned(b) then held = held + X.BOSS_HELD end
    end
    s.corroded, s.held = corroded, held
    -- Necrotic Eye: poisoned fish below a quarter (a third) die; III spreads.
    if doomed then
        for _, a in ipairs(doomed) do
            local stacks = a.venomStacks or 0
            local x, y = a.cx, a.cy
            as(state, "necrotic_eye", function() A.damageFish(state, a, a.hp * 100 + 1) end)
            if nec >= 3 and a.dead and stacks >= 2 then
                near(state, x, y, E.necrotic.spreadR, function(o) Marks.poison(state, o, math.floor(stacks / 2)) end)
            end
        end
    end
    -- Hive Eye: your brood now.
    if tier(state, "hive_eye") > 0 then
        local Sa = state.arsenal
        local n = Sa and ((#(Sa.hatch or {})) + (#(Sa.lice or {}))) or 0
        for _, b in ipairs(state.bullets) do if b.spore then n = n + 1 end end
        s.brood = n
    end
    -- Calm Eye: no enemy shot near you.
    local p = state.player
    if tier(state, "calm_eye") > 0 and p then
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local r2 = E.calm.r * E.calm.r
        local calm = true
        for _, b in ipairs(state.bullets) do
            if b.owner == "alien" then
                local dx, dy = b.x + b.w / 2 - px, b.y + b.h / 2 - py
                if dx * dx + dy * dy <= r2 then calm = false; break end
            end
        end
        s.calm = calm
    end
    -- Pearl Eye III: firing your last shell wipes the shots near you.
    local shells = X.shellsLoaded(state)
    if tier(state, "pearl_eye") >= 3 and p and (s.lastShells or 0) > 0 and shells == 0 then
        X.wipeLater(state, p.x + p.w / 2, p.y + p.h / 2, E.pearl.wipeR)
        A.emit(state, "pulse", p.x + p.w / 2, p.y + p.h / 2, { radius = E.pearl.wipeR })
    end
    s.lastShells = shells
    -- Bastion: kept still, shots reaching you are swallowed.
    local n = tier(state, "bastion_eye")
    if n > 0 and p and stillFor(state) >= E.bastion.still then
        local x, y = p.x + p.w / 2, p.y + p.h / 2
        local got = A.clearShots(state, x, y, E.bastion.r[n]) or 0
        if got > 0 then
            A.emit(state, "absorb", x, y, { charges = state.shellCharges or 0 })
            s.bastionN = (s.bastionN or 0) + got
            while s.bastionN >= E.bastion.every[n] do
                s.bastionN = s.bastionN - E.bastion.every[n]
                X.loadShell(state, x, y)
            end
        end
    end
end

---------------------------------------------------------------------------
-- The Belly: what kills and eating do.

X.BELLY = {
    carcass   = { r = { 50, 50, 80 }, life = { 2, 3, 3 } },
    bile      = { meat = 10, hits = { 3, 5, 5 }, stacks = 3, spreadR = 40 },
    digest    = { r = 50, stacks = { 1, 2, 2 }, splash = 0.5 },
    reflux    = { meat = { 20, 15, 15 }, r = 80, stacks = 3, hit = 1, pool = 2 },
    flashgut  = { r = { 50, 70, 70 }, para = 0.3, arcAt = 3, arcR = 120, share = 0.5 },
    -- (cap: lures at once; one earned past it waits for one to go, cap of
    -- them at most: the owner's pick, 2026-12-02, the lab having found them
    -- piling up, about 60x your damage on one fish)
    luregut   = { meat = 10, life = { 6, 8, 8 }, speed = 160, r = 16, bite = 1, again = 0.3, para = 0.3, cap = 3 },
    broodfeast = { meat = { 10, 8, 8 }, spores = 2 },
    fruiting  = { every = { 8, 6, 6 }, ripe = 2, spores = 5 },
    snuff     = { r = { 50, 80, 80 }, refund = 0.1 },
    reserve   = { meat = { 25, 20, 20 }, inkR = 150, ink = 2, safe = 0.6 },
    bloodtrail = { r = { 100, 150, 150 } },
    glutton   = { every = 10, meat = { 2, 3, 3 }, longer = 0.5 },
    calcified = { meat = { 50, 35, 35 }, splinters = 2, dmg = 0.5 },
    bonefeast = { grow = { 5, 8, 8 }, most = { 30, 40, 40 } },   -- (W73: max health an elite kill grows, up to; was a heal, once/twice a wave)
}

-- You ate n meat (cardfx.lua onEat).
function X.onEat(state, n)
    local B, A, s = X.BELLY, api(), S(state)
    local p = state.player
    local px, py = p and (p.x + p.w / 2) or 0, p and (p.y + p.h / 2) or 0
    local function every(key, per)
        s[key] = (s[key] or 0) + n
        local k = 0
        while s[key] >= per do s[key] = s[key] - per; k = k + 1 end
        return k
    end
    local t = tier(state, "bile_sac")
    if t > 0 and every("bileMeat", B.bile.meat) > 0 then s.bileHits = B.bile.hits[t] end
    t = tier(state, "acid_reflux")
    if t > 0 then
        for _ = 1, every("refluxMeat", B.reflux.meat[t]) do
            local a = X.thickest(state, px, py)
            if a then
                local x, y = a.cx, a.cy
                A.emit(state, "caustic", x, y, { radius = B.reflux.r })
                near(state, x, y, B.reflux.r, function(o)
                    Marks.corrode(state, o, B.reflux.stacks)
                    as(state, "acid_reflux", function() A.damageFish(state, o, state.stats.damage * A.damageMul(state) * B.reflux.hit) end)
                end)
                if t >= 3 then X.pool(state, x, y, B.reflux.r, B.reflux.pool, 1, 0, "acid_reflux") end
            end
        end
    end
    t = tier(state, "lure_gut")
    if t > 0 then
        for _ = 1, every("lureMeat", B.luregut.meat) do
            s.lureWait = (s.lureWait or 0) + 1
        end
        X.growLures(state, px, py)
        s.lureWait = math.min(B.luregut.cap, s.lureWait or 0)   -- (3 waiting at most)
    end
    t = tier(state, "brood_feast")
    if t > 0 then
        for _ = 1, every("broodMeat", B.broodfeast.meat[t]) do
            require("arsenal").addHatchling(state, px, py)
            A.emit(state, "brood", px, py)
            if t >= 3 then require("cardfx").spores(state, px, py, B.broodfeast.spores, "brood_feast") end
        end
    end
    t = tier(state, "ink_reserve")
    if t > 0 and every("reserveMeat", B.reserve.meat[t]) > 0 and not s.dodge then
        s.dodge = true
        A.emit(state, "cloak", px, py)
    end
    t = tier(state, "calcified_gut")
    if t > 0 then
        for _ = 1, every("calcMeat", B.calcified.meat[t]) do X.loadShell(state, px, py) end
    end
end

-- Every hit of your attack (from X.onHit): Bile Sac's charged hits.
function X.bellyHit(state, a)
    local s = state.cardfx2
    if not (s and (s.bileHits or 0) > 0) or not living(a) then return end
    local B = X.BELLY
    s.bileHits = s.bileHits - 1
    Marks.poison(state, a, B.bile.stacks)
    if tier(state, "bile_sac") >= 3 then
        near(state, a.cx, a.cy, B.bile.spreadR, function(o) Marks.poison(state, o, 1) end, a)
    end
end

-- A hit would crack you (from X.guard): Ink Reserve's banked dodge.
function X.dodge(state)
    local s = state.cardfx2
    if not (s and s.dodge) or tier(state, "ink_reserve") == 0 then return false end
    s.dodge = false
    local p = state.player
    p.invulnerable = math.max(p.invulnerable or 0, X.BELLY.reserve.safe)
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    api().emit(state, "ink", x, y, { radius = X.BELLY.reserve.inkR })
    if tier(state, "ink_reserve") >= 3 then
        near(state, x, y, X.BELLY.reserve.inkR, function(o) Marks.ink(state, o, X.BELLY.reserve.ink) end)
    end
    require("cardfx").slip(state)                         -- (a slip, not a crack)
    return true
end

-- A fish died (from X.onKill).
function X.bellyKill(state, a, bite)
    local B, A, s = X.BELLY, api(), S(state)
    local x, y = a.cx, a.cy
    -- Toxic Carcass: a poisoned fish's death leaves a venom cloud.
    local n = tier(state, "toxic_carcass")
    if n > 0 and a.venom then
        s.trails = s.trails or {}
        s.trails[#s.trails + 1] = { x = x, y = y, t = B.carcass.life[n], kind = "cloud", venom = true, r = B.carcass.r[n] }
    end
    -- Digestive Acid: kills corrode the fish round them; III's corroded kills splash.
    n = tier(state, "digestive_acid")
    if n > 0 then
        local corroded = (a.corrodeT or 0) > 0
        near(state, x, y, B.digest.r, function(o)
            Marks.corrode(state, o, B.digest.stacks[n])
            if n >= 3 and corroded then
                as(state, "digestive_acid", function() A.damageFish(state, o, state.stats.damage * A.damageMul(state) * B.digest.splash) end)
            end
        end, a)
    end
    -- Flash Gut: kills flash; III's flash catching 3 arcs on.
    n = tier(state, "flash_gut")
    if n > 0 then
        local caught, skip = 0, { [a] = true }
        near(state, x, y, B.flashgut.r[n], function(o)
            Marks.paralyse(state, o, B.flashgut.para)
            caught, skip[o] = caught + 1, true
        end, a)
        if n >= 3 and caught >= B.flashgut.arcAt then
            local o = A.nearestFish(state, x, y, B.flashgut.arcR, skip)
            if o then
                Marks.paralyse(state, o, B.flashgut.para)
                as(state, "flash_gut", function() A.damageFish(state, o, state.stats.damage * A.damageMul(state) * B.flashgut.share) end)
                A.emit(state, "arc", x, y, { tx = o.cx, ty = o.cy })
            end
        end
    end
    -- Fruiting Body: every 8th (6th) kill grows a body that bursts.
    n = tier(state, "fruiting_body")
    if n > 0 then
        s.fruitKills = (s.fruitKills or 0) + 1
        if s.fruitKills >= B.fruiting.every[n] then
            s.fruitKills = 0
            s.fruits = s.fruits or {}
            s.fruits[#s.fruits + 1] = { x = x, y = y, t = B.fruiting.ripe, hatch = n >= 3 }
        end
    end
    -- Snuffing Gut: kills take the shots round them.
    n = tier(state, "snuffing_gut")
    if n > 0 then X.takeLater(state, x, y, B.snuff.r[n], n >= 3 and B.snuff.refund or nil) end
    -- Blood Trail: a kill's leftover damage carries to the nearest fish.
    n = tier(state, "blood_trail")
    if n > 0 and a.hp < -1e-6 and not bite then
        local o = nearestWhere(state, x, y, B.bloodtrail.r[n], nil, { [a] = true })
        if o then
            local carry = -a.hp
            as(state, "blood_trail", function() A.damageFish(state, o, carry) end)
            A.emit(state, "blood", o.cx, o.cy)
            if n >= 3 and not o.dead then X.bleed(state, o, "blood_trail") end
        end
    end
    -- Glutton: every 10th kill in a chain drops more meat.
    n = tier(state, "glutton")
    if n > 0 and (state.chain or 0) > 0 and state.chain % B.glutton.every == 0 then
        for _ = 1, B.glutton.meat[n] do A.spawnMeat(state, x, y, "glutton") end
        if n >= 3 then state.chainTimer = (state.chainTimer or 0) + B.glutton.longer end
    end
    -- Calcified Gut III: with 3 shells loaded, kills throw splinters.
    if tier(state, "calcified_gut") >= 3 and X.shellsFull(state, 3) and not a.boss then
        local sp = state.stats.bulletSpeed * 0.7
        as(state, "calcified_gut", function()
            for k = 1, B.calcified.splinters do
                local ang = (k - 0.5) / B.calcified.splinters * 2 * math.pi + x * 0.01
                local g = A.addGlob(state, x, y, math.cos(ang) * sp, math.sin(ang) * sp, "spread", B.calcified.dmg)
                g.hits = g.hits or {}
                g.hits[a] = true
            end
        end)
    end
    -- Bone Feast: killing an elite grows 5 (8) max health, up to 30 (40) a
    -- run (W73, the owner's pick, 2026-12-08; it healed once or twice a
    -- wave). The growth is kept in s.feastHp; X.mods adds it while the card
    -- is grown. III: and a shell.
    n = tier(state, "bone_feast")
    if n > 0 and a.elite then
        local got = math.min(B.bonefeast.grow[n], B.bonefeast.most[n] - (s.feastHp or 0))
        if got > 0 then
            s.feastHp = (s.feastHp or 0) + got
            require("health").grow(state, got)
            A.emit(state, "shieldup", x, y, { heal = got })
        end
        if n >= 3 then X.loadShell(state, x, y) end
    end
end

-- Each tick: fruiting bodies ripen; lures hunt.
function X.bellyTick(state, dt)
    local s = state.cardfx2
    if not s then return end
    local B, A = X.BELLY, api()
    local fruits = s.fruits
    if fruits and #fruits > 0 then
        for i = #fruits, 1, -1 do
            local f = fruits[i]
            f.t = f.t - dt
            if f.t <= 0 then
                table.remove(fruits, i)
                require("cardfx").spores(state, f.x, f.y, B.fruiting.spores, "fruiting_body", f.hatch)
            end
        end
    end
    if (s.lureWait or 0) > 0 then                    -- (a lure waiting for room: one went)
        local px, py = A.playerCenter(state)
        X.growLures(state, px, py)
    end
    local lures = s.lures
    if lures and #lures > 0 then
        local now = s.gillsClock or 0
        for i = #lures, 1, -1 do
            local L = lures[i]
            L.t = L.t - dt
            if L.t <= 0 then
                table.remove(lures, i)
            else
                local o = nearestWhere(state, L.x, L.y, 2000)
                if o then
                    local dx, dy = o.cx - L.x, o.cy - L.y
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local step = math.min(d, B.luregut.speed * dt)
                    L.x, L.y = L.x + dx / d * step, L.y + dy / d * step
                end
                near(state, L.x, L.y, B.luregut.r + 14, function(f)
                    if (L.bit[f] or -1) <= now then
                        L.bit[f] = now + B.luregut.again
                        as(state, "lure_gut", function() A.damageFish(state, f, state.stats.damage * A.damageMul(state) * B.luregut.bite) end)
                        if L.para and not f.dead then Marks.paralyse(state, f, B.luregut.para) end
                    end
                end)
            end
        end
    end
end

---------------------------------------------------------------------------
-- The Hide: what happens when your chitin cracks.

X.HIDE = {
    weeping   = { time = { 3, 5, 5 }, r = { 80, 80, 120 }, every = 0.5 },
    puffer    = { time = { 3, 5, 5 }, r = 34, stacks = { 4, 4, 6 }, hit = 1, cd = 0.5 },
    acidblood = { r = 60, time = { 4, 6, 6 }, dps = 0.5 },
    seeping   = { more = { 1, 2, 2 }, time = 6 },
    charged   = { time = { 4, 6, 6 }, arcs = { 1, 1, 2 }, arcR = 120, share = 0.5 },
    rod       = { n = { 5, 8, 8 }, hit = 2, para = 1, reach = 600 },
    mould     = { every = { 2, 1.5, 1.5 }, n = { 1, 1, 2 } },
    mindspore = { n = { 3, 5, 5 }, reach = 400 },
    smoke     = { ink = { 2, 3, 3 } },
    escape    = { dashes = { 1, 2, 2 }, step = 22, life = 2 },
    rage      = { bonus = 0.3, time = { 5, 8, 8 } },
    vengeful  = { bites = { 3, 5, 5 }, more = 2, burst = 1 },   -- (burst: a kill's, x a bite: W65)
    shed      = { shells = { 2, 3, 3 }, safe = 0.5 },
    gulping   = { every = { 3, 2, 2 } },
}

-- "While you're missing a chitin layer" (Seeping, Mould Hide): below full
-- health since W52 (a missing layer lasted until it was mended, as a wound
-- lasts until it is healed).
local function missingLayer(state)
    return require("health").wounded(state)
end

-- How far a crack wipes shots, times the usual (game.lua hurtPlayer): twice
-- for Ink Sac (the set's Evasive) and Gulping Hide III.
function X.crackReach(state)
    return (tier(state, "gulping_hide") >= 3) and 2 or 1
end

-- You cracked (cardfx.lua onCrack). state.crackWiped: the shots it wiped.
function X.onCrack(state)
    X.crestCrack(state)                                     -- Turtle Shell III (the Crest)
    local Hd, A, s = X.HIDE, api(), S(state)
    local p = state.player
    if not p then return end
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    local now = s.gillsClock or 0
    local n = tier(state, "weeping_hide")
    if n > 0 then s.weepUntil, s.weepT = now + Hd.weeping.time[n], 0 end
    n = tier(state, "puffer_hide")
    if n > 0 then
        s.puffUntil = now + Hd.puffer.time[n]
        A.emit(state, "venom", x, y, { radius = Hd.puffer.r * 2 })
    end
    n = tier(state, "acid_blood")
    if n > 0 then
        X.pool(state, x, y, Hd.acidblood.r, Hd.acidblood.time[n], 1, n >= 3 and Hd.acidblood.dps or 0, "acid_blood")
        A.emit(state, "caustic", x, y, { radius = Hd.acidblood.r })
    end
    n = tier(state, "charged_hide")
    if n > 0 then s.chargedUntil = now + Hd.charged.time[n] end
    n = tier(state, "lightning_rod")
    if n > 0 then
        local skip = {}
        for _ = 1, Hd.rod.n[n] do
            local o = nearestWhere(state, x, y, Hd.rod.reach, nil, skip)
            if not o then break end
            skip[o] = true
            A.emit(state, "arc", x, y, { tx = o.cx, ty = o.cy })
            as(state, "lightning_rod", function() A.damageFish(state, o, state.stats.damage * A.damageMul(state) * Hd.rod.hit) end)
            if n >= 3 and not o.dead then Marks.paralyse(state, o, Hd.rod.para) end
        end
    end
    n = tier(state, "mindspore_hide")
    if n > 0 then
        local skip = {}
        for _ = 1, Hd.mindspore.n[n] do
            local o = nearestWhere(state, x, y, Hd.mindspore.reach, function(f) return isFish(f) and not f.frenzy end, skip)
            if not o then break end
            skip[o] = true
            if Marks.turn(state, o) and n >= 3 then o.infected = math.max(o.infected or 0, 1) end
        end
    end
    n = tier(state, "smoke_screen")
    if n > 0 then
        for _, o in ipairs(state.aliens) do
            if not o.dead then
                Marks.ink(state, o, Hd.smoke.ink[n])
                if n >= 3 then o.slowT = math.max(o.slowT or 0, Hd.smoke.ink[n]) end
            end
        end
        A.emit(state, "ink", x, y, { radius = 300 })
    end
    n = tier(state, "escape_reflex")
    if n > 0 then
        for _ = 1, Hd.escape.dashes[n] do X.wholeDash(state, x, y) end
        if n >= 3 then s.inkDash = true end
    end
    n = tier(state, "blood_rage")
    if n > 0 then s.rageUntil = now + Hd.rage.time[n] end
    n = tier(state, "vengeful_hide")
    if n > 0 then s.vengeful = Hd.vengeful.bites[n] end
    n = tier(state, "shed_skin")
    if n > 0 then
        for _ = 1, Hd.shed.shells[n] do X.loadShell(state, x, y) end
        if n >= 3 then p.invulnerable = (p.invulnerable or 0) + Hd.shed.safe end
    end
    n = tier(state, "gulping_hide")
    if n > 0 and (state.crackWiped or 0) > 0 then
        s.gulped = (s.gulped or 0) + state.crackWiped
        while s.gulped >= Hd.gulping.every[n] do
            s.gulped = s.gulped - Hd.gulping.every[n]
            X.loadShell(state, x, y)
        end
    end
end

-- The general sum's share from the Hide (X.attackBonus): Blood Rage.
function X.hideBonus(state)
    local s = state.cardfx2
    if s and s.rageUntil and (s.gillsClock or 0) < s.rageUntil and tier(state, "blood_rage") > 0 then
        return X.HIDE.rage.bonus
    end
    return 0
end

-- Every hit of your attack (from X.onHit): Seeping Hide, Charged Hide.
function X.hideHit(state, a, dmg)
    local Hd, A = X.HIDE, api()
    if not living(a) then return end
    local n = tier(state, "seeping_hide")
    if n > 0 and missingLayer(state) then
        Marks.corrode(state, a, Hd.seeping.more[n], n >= 3 and Hd.seeping.time or nil)
    end
    local s = state.cardfx2
    n = tier(state, "charged_hide")
    if n > 0 and s and s.chargedUntil and (s.gillsClock or 0) < s.chargedUntil then
        local skip, from = { [a] = true }, a
        for _ = 1, Hd.charged.arcs[n] do
            local o = A.nearestFish(state, from.cx, from.cy, Hd.charged.arcR, skip)
            if not o then break end
            skip[o] = true
            as(state, "charged_hide", function() A.damageFish(state, o, (dmg or state.stats.damage) * Hd.charged.share) end)
            A.emit(state, "arc", from.cx, from.cy, { tx = o.cx, ty = o.cy })
            from = o
        end
    end
end

-- Your dash bit fish a (from X.dashBit): Vengeful Hide's bites. One that
-- kills (W65) bursts: every fish within the spread takes a bite's damage
-- (burst x yours), III's bleed with it.
function X.hideBit(state, a, kills)
    local s = state.cardfx2
    if not (s and (s.vengeful or 0) > 0) or a.dead then return end
    local n = tier(state, "vengeful_hide")
    if n == 0 then return end
    s.vengeful = s.vengeful - 1
    local A = api()
    local V = X.HIDE.vengeful
    local dmg = state.stats.damage * 3 * A.damageMul(state) * (kills and V.burst or V.more)
    for _, o in ipairs(require("cardfx").biteTargets(state, a, kills)) do
        if not o.dead then
            as(state, "vengeful_hide", function() A.damageFish(state, o, dmg) end)
            if n >= 3 and not o.dead then X.bleed(state, o, "vengeful_hide") end
        end
    end
    if kills then A.emit(state, "arsenalburst", a.cx, a.cy, { radius = require("cardfx").SPREAD, burst = "scent" }) end
end

-- A fish died (from X.onKill): Blood Rage III's chain.
function X.hideKill(state, a)
    local s = state.cardfx2
    if s and s.rageUntil and (s.gillsClock or 0) < s.rageUntil and tier(state, "blood_rage") >= 3 then
        state.chain = (state.chain or 0) + 1
    end
end

-- Each tick: the weeping venom, the puffed-up hide, the mould's spores.
function X.hideTick(state, dt)
    local s = state.cardfx2
    local p = state.player
    if not (s and p) then return end
    local Hd, A = X.HIDE, api()
    local now = s.gillsClock or 0
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    local n = tier(state, "weeping_hide")
    if n > 0 and s.weepUntil and now < s.weepUntil then
        s.weepT = (s.weepT or 0) - dt
        if s.weepT <= 0 then
            s.weepT = Hd.weeping.every
            near(state, x, y, Hd.weeping.r[n], function(o) Marks.poison(state, o, 1) end)
        end
    end
    n = tier(state, "puffer_hide")
    if n > 0 and s.puffUntil and now < s.puffUntil then
        near(state, x, y, Hd.puffer.r + 16, function(o)
            if (o.pufferCD or -1) <= now then
                o.pufferCD = now + Hd.puffer.cd
                Marks.poison(state, o, Hd.puffer.stacks[n])
                as(state, "puffer_hide", function() A.damageFish(state, o, state.stats.damage * A.damageMul(state) * Hd.puffer.hit) end)
            end
        end)
    end
    n = tier(state, "mould_hide")
    if n > 0 and missingLayer(state) then
        s.mouldT = (s.mouldT or Hd.mould.every[n]) - dt
        if s.mouldT <= 0 then
            s.mouldT = Hd.mould.every[n]
            require("cardfx").spores(state, x, y, Hd.mould.n[n], "mould_hide")
        end
    end
end

---------------------------------------------------------------------------
-- The Heart: one big pulse every few seconds. Each card's timer runs in
-- s.beats[id]; it keeps counting in the meat collection. (Its periods halved,
-- W80: cardfx.lua CardFx.P.)

X.HEART = {
    sea_wasp      = { every = { 4, 4, 4 }, r = { 140, 180, 180 }, stacks = 3, at = 8, hit = 1 },
    plague_heart  = { every = { 5, 3.5, 3.5 }, stacks = { 1, 1, 2 }, reach = 200 },
    bile_heart    = { every = { 4, 4, 4 }, r = 70, time = { 3, 4, 4 }, dps = 0.5 },
    meltdown      = { every = { 6, 4.5, 4.5 }, per = 0.5, refresh = 4 },
    thunderheart  = { every = { 3.5, 3.5, 3.5 }, n = { 3, 5, 5 }, reach = 500, hit = 1, para = 1, arcR = 120 },
    lighthouse    = { every = { 5, 4, 4 }, sweep = 1, reach = 420, hit = 1, para = { 0.5, 0.5, 1 }, width = 0.12 },
    bloom_heart   = { every = { 4, 4, 4 }, spores = { 6, 8, 8 } },
    puppet_heart  = { every = { 5, 3.5, 3.5 }, n = { 1, 1, 2 }, reach = 250 },
    ink_heart     = { every = { 4, 4, 4 }, r = { 160, 220, 220 }, ink = 3, life = { 3, 3, 5 } },   -- r: its cloud's width, and the ink's reach
    tidal_heart   = { every = { 4, 3, 3 } },
    blood_pulse   = { every = { 4, 4, 4 }, r = { 150, 200, 200 }, stacks = { 2, 2, 3 } },
    killing_beat  = { every = { 5, 3.5, 3.5 }, below = 0.5, chain = 3 },
    pearl_heart   = { every = { 7.5, 6, 6 }, wipeR = 150 },
    clam_heart    = { every = { 6, 4.5, 4.5 }, shut = { 1, 1, 1.5 }, r = 34 },
}
X.HEART_ORDER = { "sea_wasp", "plague_heart", "bile_heart", "meltdown", "thunderheart", "lighthouse", "bloom_heart",
    "puppet_heart", "ink_heart", "tidal_heart", "blood_pulse", "killing_beat", "pearl_heart", "clam_heart" }

-- Card id's beat, now (n: its tier; at (x, y): you).
local BEAT = {}
function BEAT.sea_wasp(state, n, x, y, P, A)
    A.emit(state, "venom", x, y, { radius = P.r[n] })
    near(state, x, y, P.r[n], function(o)
        Marks.poison(state, o, P.stacks)
        if n >= 3 and (o.venomStacks or 0) >= P.at then strike(state, o, "sea_wasp", P.hit) end
    end)
end
function BEAT.plague_heart(state, n, x, y, P, A)
    local sick = {}
    for _, o in ipairs(state.aliens) do if o.venom and not o.dead then sick[#sick + 1] = o end end
    for _, o in ipairs(sick) do
        local m = nearestWhere(state, o.cx, o.cy, P.reach, nil, { [o] = true })
        if m then Marks.poison(state, m, P.stacks[n]); A.emit(state, "plague", m.cx, m.cy) end
    end
end
function BEAT.bile_heart(state, n, x, y, P, A)
    X.pool(state, x, y, P.r, P.time[n], 1, n >= 3 and P.dps or 0, "bile_heart")
    A.emit(state, "caustic", x, y, { radius = P.r })
end
function BEAT.meltdown(state, n, x, y, P, A)
    local list = {}
    for _, o in ipairs(state.aliens) do
        if not o.dead and (o.corrodeT or 0) > 0 then list[#list + 1] = o end
    end
    for _, o in ipairs(list) do
        local k = o.corrodeStacks or 0
        A.emit(state, "caustic", o.cx, o.cy, { radius = 30 })
        strike(state, o, "meltdown", P.per * k)
        if n >= 3 and not o.dead then o.corrodeT = math.max(o.corrodeT or 0, P.refresh) end
    end
end
function BEAT.thunderheart(state, n, x, y, P, A)
    local skip = {}
    for _ = 1, P.n[n] do
        local o = nearestWhere(state, x, y, P.reach, nil, skip)
        if not o then break end
        skip[o] = true
        A.emit(state, "arc", x, y, { tx = o.cx, ty = o.cy })
        strike(state, o, "thunderheart", P.hit)
        if not o.dead then Marks.paralyse(state, o, P.para) end
        if n >= 3 then
            local m = nearestWhere(state, o.cx, o.cy, P.arcR, nil, skip)
            if m then
                skip[m] = true
                A.emit(state, "arc", o.cx, o.cy, { tx = m.cx, ty = m.cy })
                strike(state, m, "thunderheart", P.hit * 0.5)
                if not m.dead then Marks.paralyse(state, m, P.para) end
            end
        end
    end
end
function BEAT.lighthouse(state, n, x, y, P, A)
    local s = S(state)
    s.beam = { t = 0, a0 = -math.pi / 2, hit = {}, para = P.para[n] }
end
function BEAT.bloom_heart(state, n, x, y, P, A)
    local a = X.thickest(state, x, y)
    if a then
        require("cardfx").spores(state, a.cx, a.cy, P.spores[n], "bloom_heart", n >= 3)
        A.emit(state, "sporering", a.cx, a.cy)
    end
end
function BEAT.puppet_heart(state, n, x, y, P, A)
    for _ = 1, P.n[n] do
        local best
        for _, o in ipairs(state.aliens) do
            if not o.dead and isFish(o) and not o.frenzy and A.isSolid(o) then
                local dx, dy = o.cx - x, o.cy - y
                if dx * dx + dy * dy <= P.reach * P.reach and (not best or o.hp > best.hp) then best = o end
            end
        end
        if not best then break end
        Marks.turn(state, best)
    end
end
function BEAT.ink_heart(state, n, x, y, P, A)
    near(state, x, y, P.r[n], function(o) Marks.ink(state, o, P.ink) end)
    require("ink").cloud(state, x, y, P.r[n] / 2, P.life[n])   -- (III wiped: the Ink rework's cloud)
end
function BEAT.tidal_heart(state, n, x, y, P, A)
    X.wholeDash(state, x, y)
    if n >= 3 then S(state).inkDash = true end
end
function BEAT.blood_pulse(state, n, x, y, P, A)
    A.emit(state, "pulse", x, y, { radius = P.r[n] })
    near(state, x, y, P.r[n], function(o)
        for _ = 1, P.stacks[n] do X.bleed(state, o, "blood_pulse") end
    end)
end
function BEAT.killing_beat(state, n, x, y, P, A)
    S(state).killReady = true
    A.emit(state, "beat", x, y)
end
function BEAT.pearl_heart(state, n, x, y, P, A)
    if n >= 3 and X.shellsFull(state, 3) then
        X.wipeLater(state, x, y, P.wipeR)
        A.emit(state, "pulse", x, y, { radius = P.wipeR })
    else
        X.loadShell(state, x, y)
    end
end
function BEAT.clam_heart(state, n, x, y, P, A)
    local p = state.player
    local s = S(state)
    s.clamShut = P.shut[n]
    p.invulnerable = math.max(p.invulnerable or 0, P.shut[n])
    A.emit(state, "shieldup", x, y)
end

function X.heartTick(state, dt)
    local p = state.player
    if not p then return end
    local s, A = S(state), api()
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    s.beats = s.beats or {}
    for _, id in ipairs(X.HEART_ORDER) do
        local n = tier(state, id)
        if n > 0 then
            local P = X.HEART[id]
            local t = (s.beats[id] or P.every[n]) - dt
            if t <= 0 then
                t = P.every[n]
                BEAT[id](state, n, x, y, P, A)
            end
            s.beats[id] = t
        else
            s.beats[id] = nil
        end
    end
    -- The lighthouse's beam sweeping round.
    local beam = s.beam
    if beam then
        local P = X.HEART.lighthouse
        local a0 = beam.a0 + beam.t / P.sweep * 2 * math.pi
        beam.t = beam.t + dt
        local a1 = beam.a0 + beam.t / P.sweep * 2 * math.pi
        beam.angle = a1
        for _, o in ipairs(state.aliens) do
            if not o.dead and not beam.hit[o] then
                local dx, dy = o.cx - x, o.cy - y
                if dx * dx + dy * dy <= P.reach * P.reach then
                    local a = math.atan2(dy, dx)
                    local d = (a - a0) % (2 * math.pi)
                    if d <= (a1 - a0) + P.width then
                        beam.hit[o] = true
                        strike(state, o, "lighthouse", P.hit)
                        if not o.dead then Marks.paralyse(state, o, beam.para) end
                    end
                end
            end
        end
        if beam.t >= P.sweep then s.beam = nil end
    end
    -- The clam heart's shut shell swallows the shots that touch it.
    if (s.clamShut or 0) > 0 then
        s.clamShut = s.clamShut - dt
        local got = A.clearShots(state, x, y, X.HEART.clam_heart.r) or 0
        for _ = 1, got do X.loadShell(state, x, y) end
    end
end

-- Finish every fish of list below share of its health (an execute: the
-- Heart's and the Crest's around a bite's kill, W65), for card id; how
-- many died.
local function finishBelow(state, list, share, id)
    local A, n = api(), 0
    for _, o in ipairs(list) do
        if not o.dead and isFish(o) and o.maxHp and o.hp < o.maxHp * share then
            as(state, id, function() A.damageFish(state, o, o.hp * 100 + 1) end)
            if o.dead then n = n + 1 end
        end
    end
    return n
end

-- Your dash bit fish a (from X.dashBit): Killing Beat's ready bite. One that
-- kills (W65) finishes every fish below half its health within the spread
-- instead (fish).
function X.heartBit(state, a, kills)
    local s = state.cardfx2
    if not (s and s.killReady) or a.dead or not isFish(a) then return end
    local n = tier(state, "killing_beat")
    if n == 0 then return end
    local below = X.HEART.killing_beat.below
    if kills then
        s.killReady = false
        local done = finishBelow(state, require("cardfx").biteTargets(state, a, true), below, "killing_beat")
        if n >= 3 then state.chain = (state.chain or 0) + X.HEART.killing_beat.chain end
        local A = api()
        A.emit(state, "arsenalburst", a.cx, a.cy, { radius = require("cardfx").SPREAD, burst = "scent" })
        return done
    end
    if not (a.maxHp and a.hp < a.maxHp * below) then return end
    s.killReady = false
    local A = api()
    as(state, "killing_beat", function() A.damageFish(state, a, a.hp * 100 + 1) end)
    if n >= 3 and a.dead then state.chain = (state.chain or 0) + X.HEART.killing_beat.chain end
end

---------------------------------------------------------------------------
-- The Crest: keystones that change a rule.

X.CREST = {
    blight      = { cap = 12, longer = 2, at = 20, spread = 5, spreadR = 80 },
    bloom       = { at = 8, stacks = { 4, 6, 6 }, r = { 80, 80, 120 }, dps = 0.5 },
    deep        = { extra = 5, time = { 4, 6, 6 }, at = 10, splash = 2, splashR = 60 },
    meltwater   = { r = 40, time = { 2, 3, 3 }, dps = 0.5 },
    thunderclap = { every = { 10, 8, 8 }, more = 2, arcs = { 4, 4, 6 }, arcR = 150, share = 0.5 },
    galvanic    = { para = { 0.2, 0.3, 0.3 }, arcR = 100 },
    queen       = { n = { 1, 2, 2 } },
    puppet      = { chance = 0.10, turnR = 150 },     -- (a chance a hit, from II)
    blackwater  = { mul = { 0.7, 0.6, 0.6 }, near = 100, nearMul = 0.4 },
    smoke       = { lag = { 0.4, 0.6, 0.6 }, near = 150, ink = 0.3 },
    apex        = { below = { 0.5, 0.6, 0.6 }, back = 1 / 3 },
    frenzy      = { every = { 10, 5, 5 }, tempo = 0.1, dmg = 0.1 },
    cannon      = { every = { 4, 3, 3 }, wipeR = 100 },
    turtle      = { hp = { 30, 50, 50 }, slow = 0.8, r = 150, push = 60 },   -- (W73: max health; was 20/30 chitin)
}

-- Poison stacks this many past the usual (cardfx.lua venomCap).
function X.venomCap(state) return tier(state, "blight") > 0 and X.CREST.blight.cap or 0 end
-- Corrode stacks this many past the usual (marks.lua corrode).
function X.corrodeExtra(state) return tier(state, "deep_corrosion") > 0 and X.CREST.deep.extra or 0 end

-- Stat modifiers (cardfx.lua mods): Turtle Shell (W73, the owner's pick,
-- 2026-12-08: max health, not chitin); Bone Feast's growth.
function X.mods(state, out)
    local n = tier(state, "turtle_shell")
    if n > 0 then
        out[#out + 1] = { stat = "hpMax", add = X.CREST.turtle.hp[n] }
        out[#out + 1] = { stat = "moveSpeed", mul = X.CREST.turtle.slow }
    end
    n = tier(state, "bone_feast")
    local feast = state.cardfx2 and state.cardfx2.feastHp or 0
    if n > 0 and feast > 0 then
        out[#out + 1] = { stat = "hpMax", add = math.min(feast, X.BELLY.bonefeast.most[n]) }
    end
    return out
end

-- Where a fish aims (cardfx.lua aimAt): Smoke Body, where you were.
function X.aimAt(state, tx, ty)
    local n = tier(state, "smoke_body")
    local s = state.cardfx2
    if n == 0 or not tx or not (s and s.trail0) then return tx, ty end
    local lag = X.CREST.smoke.lag[n]
    local list, now = s.trail0, s.gillsClock or 0
    for i = #list, 1, -1 do
        local e = list[i]
        if now - e.t >= lag then return e.x, e.y end
    end
    return list[1].x, list[1].y
end

-- Every hit (from X.onHit).
function X.crestHit(state, a, dmg)
    local K, A, s = X.CREST, api(), S(state)
    if not living(a) then return end
    require("crestfx").onHit(state, a)                         -- the crest flashes (the shop's Crest)
    local n = tier(state, "thunderclap")
    if n > 0 then
        s.clap = (s.clap or 0) + 1
        if s.clap >= K.thunderclap.every[n] then
            s.clap = 0
            local d = dmg or state.stats.damage
            A.emit(state, "crit", a.cx, a.cy)
            as(state, "thunderclap", function() A.damageFish(state, a, d * K.thunderclap.more) end)
            local skip, from = { [a] = true }, a
            for _ = 1, K.thunderclap.arcs[n] do
                local o = A.nearestFish(state, from.cx, from.cy, K.thunderclap.arcR, skip)
                if not o then break end
                skip[o] = true
                as(state, "thunderclap", function() A.damageFish(state, o, d * K.thunderclap.share) end)
                A.emit(state, "arc", from.cx, from.cy, { tx = o.cx, ty = o.cy })
                from = o
            end
        end
    end
    if not living(a) then return end
    n = tier(state, "galvanic")
    if n > 0 then
        Marks.paralyse(state, a, K.galvanic.para[n])
        if n >= 3 then
            local o = A.nearestFish(state, a.cx, a.cy, K.galvanic.arcR, { [a] = true })
            if o then Marks.paralyse(state, o, K.galvanic.para[n]) end
        end
    end
    n = tier(state, "puppet_master")
    if n >= 2 and isFish(a) then
        if state.rng:random() < K.puppet.chance then Marks.turn(state, a) end
    end
end

-- Your dash bit fish a (from X.dashBit): Apex Predator. A bite that kills
-- (W65) finishes every fish below the share within the spread instead
-- (fish); III gives back a third of a dash when it finishes any.
function X.crestBit(state, a, kills)
    local n = tier(state, "apex_predator")
    if n == 0 or a.dead or not isFish(a) or not a.maxHp then return end
    if kills then
        local done = finishBelow(state, require("cardfx").biteTargets(state, a, true), X.CREST.apex.below[n], "apex_predator")
        if n >= 3 and done > 0 then require("cardfx").refundDash(state, X.CREST.apex.back, a.cx, a.cy) end
        return
    end
    if a.hp < a.maxHp * X.CREST.apex.below[n] then
        local A = api()
        as(state, "apex_predator", function() A.damageFish(state, a, a.hp * 100 + 1) end)
        if n >= 3 and a.dead then require("cardfx").refundDash(state, X.CREST.apex.back, a.cx, a.cy) end
    end
end

-- A fish died (from X.onKill).
function X.crestKill(state, a)
    local K = X.CREST
    local n = tier(state, "meltwater")
    if n > 0 then X.pool(state, a.cx, a.cy, K.meltwater.r, K.meltwater.time[n], 1, n >= 3 and K.meltwater.dps or 0, "meltwater") end
    n = tier(state, "spore_queen")
    if n > 0 then require("cardfx").spores(state, a.cx, a.cy, K.queen.n[n], "spore_queen", n >= 3) end
    n = tier(state, "puppet_master")
    if n >= 3 and a.frenzy then
        local o = nearestWhere(state, a.cx, a.cy, K.puppet.turnR, function(f) return isFish(f) and not f.frenzy end, { [a] = true })
        if o then Marks.turn(state, o) end
    end
end

-- How much faster you are (from X.tempo): Bloodlust, the chain.
function X.crestTempo(state)
    local n = tier(state, "frenzied_blood")
    if n == 0 then return 1 end
    local F = X.CREST.frenzy
    return 1 + F.tempo * math.floor((state.chain or 0) / F.every[n])
end
-- The general sum's share (from X.attackBonus): Bloodlust III.
function X.crestBonus(state)
    local n = tier(state, "frenzied_blood")
    if n < 3 then return 0 end
    local F = X.CREST.frenzy
    return F.dmg * math.floor((state.chain or 0) / 10)
end

-- Each tick.
function X.crestTick(state, dt)
    local K, A = X.CREST, api()
    local s = S(state)
    local p = state.player
    -- Smoke Body: where you have been.
    if tier(state, "smoke_body") > 0 and p then
        s.trail0 = s.trail0 or {}
        local list = s.trail0
        local now = s.gillsClock or 0
        list[#list + 1] = { t = now, x = p.x + p.w / 2, y = p.y + p.h / 2 }
        while #list > 2 and now - list[1].t > 1 do table.remove(list, 1) end
        if tier(state, "smoke_body") >= 3 then                  -- III: fish near you fire on their own school
            local x, y = p.x + p.w / 2, p.y + p.h / 2
            near(state, x, y, K.smoke.near, function(o) Marks.ink(state, o, K.smoke.ink) end)
        end
    end
    -- Toxic Bloom: a fish reaching 8 stacks bursts.
    local n = tier(state, "toxic_bloom")
    local bloom
    if n > 0 then
        for _, a in ipairs(state.aliens) do
            if not a.dead and (a.venomStacks or 0) >= K.bloom.at and not a.bloomFed then
                bloom = bloom or {}
                bloom[#bloom + 1] = a
            end
        end
    end
    -- Blight III: a fish at 20 stacks spreads.
    local blight = tier(state, "blight") >= 3
    -- Deep Corrosion III: a fish reaching 10 corrode stacks splashes.
    local deep = tier(state, "deep_corrosion") >= 3
    local puppet = tier(state, "puppet_master") > 0
    for _, a in ipairs(state.aliens) do
        if not a.dead then
            if blight and (a.venomStacks or 0) >= K.blight.at and not a.blighted then
                a.blighted = true
                near(state, a.cx, a.cy, K.blight.spreadR, function(o) Marks.poison(state, o, K.blight.spread) end, a)
            end
            if deep and (a.corrodeStacks or 0) >= K.deep.at and not a.deepSplash then
                a.deepSplash = true
                near(state, a.cx, a.cy, K.deep.splashR, function(o) Marks.corrode(state, o, K.deep.splash) end, a)
            end
            if puppet and a.frenzy then a.frenzy = math.max(a.frenzy, 1) end     -- Puppet Master: never wears off
        end
    end
    if bloom then
        local dmg = state.stats.damage * A.damageMul(state)
        for _, a in ipairs(bloom) do
            if not a.dead then
                local burst = (a.venomStacks or 0) * K.bloom.dps * dmg * (a.venom or 0)
                local x, y = a.cx, a.cy
                a.venomStacks, a.venom = nil, nil
                A.emit(state, "venom", x, y, { radius = K.bloom.r[n] })
                as(state, "toxic_bloom", function() A.damageFish(state, a, burst) end)
                -- (a burst's stacks set off no burst: the fish waits for your
                -- own poisoning; the owner's rule, secondary effects set off
                -- nothing more; the lab found bursts cascading through schools)
                near(state, x, y, K.bloom.r[n], function(o)
                    Marks.poison(state, o, K.bloom.stacks[n])
                    o.bloomFed = true
                end, a)
            end
        end
    end
    -- Blackwater: enemy shots slow (III: more, near you).
    n = tier(state, "blackwater")
    if n > 0 then
        local px, py = p and (p.x + p.w / 2) or 0, p and (p.y + p.h / 2) or 0
        local r2 = K.blackwater.near * K.blackwater.near
        for _, b in ipairs(state.bullets) do
            if b.owner == "alien" and not b.pat then
                if not b.blackwater then
                    b.blackwater = true
                    b.vx, b.vy = (b.vx or 0) * K.blackwater.mul[n], (b.vy or 0) * K.blackwater.mul[n]
                end
                if n >= 3 and not b.blackNear and p then
                    local dx, dy = b.x + b.w / 2 - px, b.y + b.h / 2 - py
                    if dx * dx + dy * dy <= r2 then
                        b.blackNear = true
                        local k = K.blackwater.nearMul / K.blackwater.mul[n]
                        b.vx, b.vy = b.vx * k, b.vy * k
                    end
                end
            end
        end
    end
    -- Pearl Cannon: a shell on its own; III's fired shell wipes shots.
    n = tier(state, "pearl_cannon")
    if n > 0 and p then
        local x, y = p.x + p.w / 2, p.y + p.h / 2
        s.cannonT = (s.cannonT or K.cannon.every[n]) - dt
        if s.cannonT <= 0 then
            s.cannonT = K.cannon.every[n]
            X.loadShell(state, x, y)
        end
        local shells = X.shellsLoaded(state)
        if n >= 3 and shells < (s.cannonShells or 0) then X.wipeLater(state, x, y, K.cannon.wipeR) end
        s.cannonShells = shells
    end
end

-- You cracked (from X.onCrack): Turtle Shell III shoves fish away.
function X.crestCrack(state)
    if tier(state, "turtle_shell") < 3 then return end
    local p = state.player
    local x, y = p.x + p.w / 2, p.y + p.h / 2
    near(state, x, y, X.CREST.turtle.r, function(o) X.shove(o, x, y, X.CREST.turtle.push) end)
    api().emit(state, "pulse", x, y, { radius = X.CREST.turtle.r })
end

---------------------------------------------------------------------------
-- The hooks cardfx.lua calls (each part adds its own).

function X.onHit(state, a, dmg, src, glob)
    if not a then return end
    X.mawHit(state, a, dmg, src, glob)
    X.spineHit(state, a, dmg, src, glob)
    X.eyesHit(state, a, dmg, src)
    X.bellyHit(state, a)
    X.hideHit(state, a, dmg)
    X.crestHit(state, a, dmg)
end

function X.onKill(state, a, bite)
    X.mawKill(state, a, bite)
    X.spineKill(state, a)
    X.finsKill(state, a)
    X.eyesKill(state, a)
    X.bellyKill(state, a, bite)
    X.hideKill(state, a)
    X.crestKill(state, a)
end

function X.tick(state, dt)
    doWipes(state)
    X.mawTick(state, dt)
    X.spineTick(state, dt)
    X.finsTick(state, dt)
    X.gillsTick(state, dt)
    X.eyesTick(state, dt)
    X.bellyTick(state, dt)
    X.hideTick(state, dt)
    X.heartTick(state, dt)
    X.crestTick(state, dt)
    X.trailTick(state, dt)
end

-- The clear's end (cardfx.lua settle; W67): trails, fruit, pods, sparks,
-- gut lures, latches and a sweeping beam. The companions stay.
function X.settle(state)
    local s = state.cardfx2
    if not s then return end
    s.trails, s.fruits, s.pods, s.sparks, s.lures, s.latches, s.beam = {}, {}, {}, {}, {}, {}, nil
end

-- A stunned boss counts as this many held fish (Eye of the Storm; X.eyesTick).
X.BOSS_HELD = 5

-- The expansion's own marks on boss part a when your attack hits it
-- (cardfx.lua partOnHit; the owner's pick, 2026-12-07): venom, corrode and
-- bleed, each by its card's rule for a fish. Their spreads to fish near it,
-- pools, arcs, counters, ink, slow, turn and paralysis stay with fish.
function X.partOnHit(state, a, dmg, src, glob)
    local M, P, E, B, Hd = X.MAW, X.SPINE, X.EYES, X.BELLY, X.HIDE
    if glob and glob.coneDart and not a.dead then Marks.poison(state, a, M.cone.stacks) end    -- Cone Snail Dart's dart
    if glob and glob.dissolved and not a.dead then                                             -- Dissolving Spit III
        Marks.corrode(state, a, M.dissolve.next)
        glob.dissolved = nil
    end
    if glob and glob.venomDart and not a.dead then Marks.poison(state, a, P.darts.stacks) end  -- Venom Darts
    if glob and glob.lance and not a.dead then Marks.corrode(state, a, P.lance.stacks[glob.lance]) end   -- Acid Lance
    if glob and glob.houndBleed and not a.dead then                                            -- Bloodhound
        glob.houndBleed = nil
        X.bleed(state, a, "bloodhound")
    end
    if not living(a) then return end
    local n = tier(state, "lionfish_barbs")                                                    -- Lionfish Barbs
    if n > 0 and a.venom then Marks.poison(state, a, M.lionfish.more[n]) end
    n = tier(state, "serrated_teeth")                                                          -- Serrated Teeth
    if n > 0 and wounded(a) then
        X.bleed(state, a, "serrated_teeth", M.serrated.time[n])
        if n >= 3 then a.serrated = true end
    end
    n = tier(state, "lurking_eye")                                                             -- Lurking Eye
    if n > 0 and stillFor(state) >= E.lurking.still then Marks.poison(state, a, E.lurking.more[n]) end
    n = tier(state, "weak_point")                                                              -- Weak Point: a part is big
    if n > 0 and not a.weakHit then
        a.weakHit = true
        Marks.corrode(state, a, E.weak.stacks[n])
    end
    local s = state.cardfx2
    if s and (s.bileHits or 0) > 0 then                                                        -- Bile Sac
        s.bileHits = s.bileHits - 1
        Marks.poison(state, a, B.bile.stacks)
    end
    n = tier(state, "seeping_hide")                                                            -- Seeping Hide
    if n > 0 and missingLayer(state) then
        Marks.corrode(state, a, Hd.seeping.more[n], n >= 3 and Hd.seeping.time or nil)
    end
end

return X
