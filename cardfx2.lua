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

-- Wipe the enemy shots within r of (x, y) at the next tick (a hit happens
-- inside the shot pass, which must not see the list shrink); refund: that
-- much of a dash back for each shot wiped.
function X.wipeLater(state, x, y, r, refund)
    local w = S(state)
    w.wipes = w.wipes or {}
    w.wipes[#w.wipes + 1] = { x = x, y = y, r = r, refund = refund }
end
local function doWipes(state)
    local s = state.cardfx2
    local list = s and s.wipes
    if not list or #list == 0 then return end
    s.wipes = {}
    local A = api()
    for _, w in ipairs(list) do
        local n = A.clearShots(state, w.x, w.y, w.r) or 0
        if w.refund and n > 0 then require("cardfx").refundDash(state, w.refund * n, w.x, w.y) end
    end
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
    if n > 0 then X.wipeLater(state, a.cx, a.cy, M.shroud.r[n], n >= 3 and M.shroud.refund or nil) end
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
-- The Spine: the shape of your attack. Its cards mark the creature's own
-- globs as they are made (X.decorate: the spit, the harpoon; not spores,
-- darts or buds, which carry a card's src), and act on them in flight.

X.SPINE = {
    streamers = { life = { 1, 1.5, 1.5 }, every = 0.08, r = 16, cd = 1, spreadR = 50, spread = 2 },
    darts     = { every = 2, n = { 2, 3, 3 }, reach = 400, stacks = 2, spreadR = 40, dmg = 0.3, speed = 0.8 },
    lance     = { speed = 1.3, stacks = { 1, 2, 2 } },
    bursting  = { r = 40, time = { 1.5, 2.5, 2.5 }, dps = 0.5 },
    wake      = { r = { 30, 50, 50 }, dmg = 0.3, para = 0.3 },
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
    if n > 0 and not b.harpoon then mods().seek = math.max(mods().seek or 0, P.seeking.turn[n]); b.seeker = n end
    if tier(state, "budding_globs") > 0 then b.budding = true end
    if tier(state, "bloodhound") > 0 then b.hound = true end
    n = tier(state, "lamprey_globs")
    if n > 0 and not b.harpoon then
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
    if n > 0 and not b.harpoon then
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
    if b.seeker and n >= 3 and not next(b.hits or {}) then   -- a seeker that missed
        local W = state.world
        local sx = math.max(10, math.min(W.w - 10, x))
        local sy = math.max(W.top + 10, math.min(W.bottom - 10, y))
        require("cardfx").spores(state, sx, sy, 1, "seeking_spit")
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
                        trails[#trails + 1] = { x = cx, y = cy, t = P.streamers.life[math.max(1, tier(state, "venom_streamers"))], kind = "venom" }
                    end
                    if b.trail ~= "venom" then
                        trails[#trails + 1] = { x = cx, y = cy, t = P.inklines.life[math.max(1, tier(state, "ink_lines"))], kind = "ink" }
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
    -- The trails: venom stings fish in them; ink slows (III: wipes) shots.
    if trails and #trails > 0 then
        local vn, inkn = tier(state, "venom_streamers"), tier(state, "ink_lines")
        local now = state.waveTime or 0
        local r2 = P.streamers.r * P.streamers.r
        local ir2 = P.inklines.r * P.inklines.r
        local wipe
        for i = #trails, 1, -1 do
            local tr = trails[i]
            tr.t = tr.t - dt
            if tr.t <= 0 then
                table.remove(trails, i)
            elseif tr.kind == "venom" and vn > 0 then
                for _, a in ipairs(state.aliens) do
                    if not a.dead and (a.streamCD or -1) <= now then
                        local dx, dy = a.cx - tr.x, a.cy - tr.y
                        if dx * dx + dy * dy <= r2 + (a.w * 0.5) ^ 2 then
                            a.streamCD = now + P.streamers.cd
                            a.streamedAt = now
                            Marks.poison(state, a, 1)
                        end
                    end
                end
            elseif tr.kind == "ink" and inkn > 0 then
                for _, b in ipairs(bullets) do
                    if b.owner == "alien" then
                        local dx, dy = b.x + b.w / 2 - tr.x, b.y + b.h / 2 - tr.y
                        if dx * dx + dy * dy <= ir2 then
                            if inkn >= 3 then
                                wipe = wipe or {}
                                wipe[#wipe + 1] = tr
                            elseif not b.inkSlowed then
                                b.inkSlowed = true
                                b.vx, b.vy = (b.vx or 0) * P.inklines.slow, (b.vy or 0) * P.inklines.slow
                            end
                        end
                    end
                end
            end
        end
        if wipe then
            for _, tr in ipairs(wipe) do A.clearShots(state, tr.x, tr.y, P.inklines.r) end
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

-- A fish died (X.onKill): Venom Streamers III, a fish dying in the venom.
function X.spineKill(state, a)
    if a.streamedAt and tier(state, "venom_streamers") >= 3 and (state.waveTime or 0) - a.streamedAt <= 1.0 then
        local P = X.SPINE.streamers
        near(state, a.cx, a.cy, P.spreadR, function(o) Marks.poison(state, o, P.spread) end, a)
    end
end

---------------------------------------------------------------------------
-- The hooks cardfx.lua calls (each part adds its own).

function X.onHit(state, a, dmg, src, glob)
    if not a then return end
    X.mawHit(state, a, dmg, src, glob)
    X.spineHit(state, a, dmg, src, glob)
end

function X.onKill(state, a, bite)
    X.mawKill(state, a, bite)
    X.spineKill(state, a)
end

function X.tick(state, dt)
    doWipes(state)
    X.mawTick(state, dt)
    X.spineTick(state, dt)
end

return X
