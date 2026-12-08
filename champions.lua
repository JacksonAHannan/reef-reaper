-- Reef Reaper -- champions (the content-depth plan's Phase 4, 2026-12-04,
-- overnight on the owner's standing approval: "a mini-boss per depth, a
-- champion with its own mechanic"). Pure Lua: no LOVE calls.
--
-- One a depth, in its third wave (3, 7, 11; in endless every fourth from
-- 15): when the wave's budget is spent and its fish have thinned to THIN of
-- its places (MIN at least), its champion warps in over the water, its name
-- on a banner and its health on a bar, and the wave holds until it is eaten.
-- A champion is one of the swarm's own fish grown huge (its type's rules
-- come with it: the Bellwether wards as a Bellshell does), armoured: every
-- hit takes TAKEN of its damage, but a dash bite BITE times that (about a
-- full bite). Like the bosses, each is built round the dash:
--   Bellwether         tolls: a swell (TOLL.TELL s), then a ring of
--                      pellets; in turn a ring with a gap toward the
--                      creature, a whole ring (dash through), and a peal: a
--                      longer, deeper swell (PEAL.TELL s, two rings drawn
--                      in), then two whole rings PEAL.DELAY s apart, the
--                      second set in the first's gaps (dash through both).
--   Lantern Tyrant     flares a fan of bolts at the creature, and lunges: a
--                      lane marked LUNGE.TELL s (it aims till the last
--                      LUNGE.LOCK s), then a rush along it. Dash aside, or
--                      bite it as it passes. In turn: a flare, a lunge, a
--                      flare, and a chained lunge: its rush brakes short
--                      (LUNGE.STOP px, or the water's edge), marks a second
--                      lane at a snap (LUNGE.SNAP s) and rushes again.
--   Great Coiler       a Coiler's ring (attackers.lua), wide (COIL.R0) and
--                      slower to close, spitting at the creature as it
--                      closes (a fan of COIL.FAN every COIL.SPIT s); dashed out of,
--                      it reels, open: every hit takes DAZED of its damage.
-- Busier as it is hurt (W53): its rest between moves shrinks with the health
-- it has lost, by RAMP of it at the last. And each calls in a few of its
-- depth's fish (SUMMON), crawling at the creature, never more than its cap
-- alive at once.
-- Touching one costs health, as touching a boss does; it does not die of
-- it. Its shots and its lunge or ring hit harder than a fish's (health.lua
-- Health.CHAMP).
--
-- W53 (the owner, 2026-12-07: "rework the attacks of the mini bosses to
-- make them a bit more challenging"; their picks: a new move each, denser
-- and quicker patterns, summons, harder hits, the health, armour and reward
-- unchanged). Was: tolls 18 pellets at 0.5 every 3.4 s, gap and whole in
-- turn; flares 5 bolts 12 deg apart every 2.8 s, a lunge between; rings
-- closing in 3.4 s every 4.2 s; no summons.

local Lang = require("lang")

local Champions = {}

Champions.DEFS = {
    bellwether = { type = "bellshell", hp = 60, k = 2.4, every = 2.6 },
    tyrant = { type = "lanternfish", hp = 75, k = 3.6, every = 2.2 },
    greatcoiler = { type = "coiler", hp = 90, k = 2.0, every = 3.2 },
}
Champions.ORDER = { "bellwether", "tyrant", "greatcoiler" }     -- by depth

-- A champion's name and its line on the banner (lang/en.lua "champion.<id>.*").
function Champions.name(id) return Lang.t("champion." .. id .. ".name") end
function Champions.blurb(id) return Lang.t("champion." .. id .. ".blurb") end
-- Their own art (art/QUEUE.md job 25), drawn at its size once it exists;
-- until then the type's, grown (drawK).
Champions.ART = { bellwether = "champ_bellwether", tyrant = "champ_tyrant", greatcoiler = "champ_coiler" }

-- ON: whether they come (off in tests/helpers.lua: the tests of a wave's
-- own fish clear it by emptying the water; tests/test_champions.lua turns
-- them on).
Champions.ON = true
Champions.THIN, Champions.MIN = 0.25, 6
Champions.TAKEN, Champions.BITE, Champions.DAZED = 0.4, 2.5, 1.25
Champions.WORTH = 10
Champions.HOVER, Champions.SWAY = 0.3, 0.25                    -- its place: down the water; side to side
-- Its moves (W53's numbers). SPEED: of a fish's pellet (or bolt).
Champions.TOLL = { TELL = 0.85, N = 22, GAP = 5, SPEED = 0.6 }
Champions.PEAL = { TELL = 1.1, DELAY = 0.3 }
Champions.FLARE = { TELL = 0.75, BOLTS = 6, SPREAD = math.rad(11), SPEED = 1.1 }
-- The lunge: STOP px before a chained one brakes, EDGE px short of the
-- water's edge at the most; then its second lane SNAP s (aiming till LOCK).
Champions.LUNGE = { TELL = 0.9, LOCK = 0.25, SPEED = 950, RUN = 1600, STOP = 640, EDGE = 60, SNAP = 0.65 }
-- The ring: its spit every SPIT s as it closes, the first SPIT_FIRST s in,
-- a fan of FAN pellets FAN_SPREAD apart.
Champions.COIL = { R0 = 290, CLOSE = 3.0, SPIT = 0.6, SPIT_FIRST = 0.6, SPIT_SPEED = 0.85, FAN = 3, FAN_SPREAD = math.rad(14) }
-- Its rest between moves shrinks by RAMP of it as its health runs out (0:
-- the same throughout).
Champions.RAMP = 0.25
-- The moves in turn (each one's id, its place in the turn by e.moves).
Champions.TURN = {
    bellwether = { "toll_gap", "toll", "peal" },
    tyrant = { "flare", "lunge", "flare", "lunge2" },
    greatcoiler = { "ring" },
}
-- Its fish (W53): fish, n at a time from FIRST s after it arrives, every
-- EVERY s, crawling at crawl px/s; at most cap of them alive. Each
-- depth's own: the Shallows' Comb Jellies, the Twilight's Lanternfish (its
-- school), the Midnight's fry (the Brooders' brood).
Champions.SUMMON = {
    bellwether = { fish = "diver", n = 1, first = 4.0, every = 7.0, cap = 2, crawl = 100 },
    tyrant = { fish = "lanternfish", n = 1, first = 4.0, every = 8.0, cap = 2, crawl = 120 },
    greatcoiler = { fish = "fry", n = 2, first = 3.0, every = 6.0, cap = 4, crawl = 115 },
}
-- Its strikes: its body as it moves so (health.lua Health.CHAMP's strike).
Champions.STRIKES = { lunging = "lunge", coiling = "coil" }

local B = {}
function Champions.bind(t)
    for k, v in pairs(t) do B[k] = v end
end

-- The champion of wave n (its id), or nil.
function Champions.forWave(n)
    local depth = ({ [3] = 1, [7] = 2, [11] = 3 })[n]
    if not depth and n > 12 and n % 4 == 3 then depth = 3 end
    return depth and Champions.ORDER[depth] or nil
end

-- Where a champion keeps to: over the middle of the water, swaying.
function Champions.place(state)
    local W, f = state.world, state.formation
    local t = f and f.t or 0
    return (W.left + W.right) / 2 + math.sin(t * 0.45) * (W.right - W.left) * Champions.SWAY,
        W.top + (W.zoneBottom - W.top) * Champions.HOVER
end

-- Whether wave's champion is due: the budget spent, the fish thinned.
local function due(state)
    local id = Champions.ON and Champions.forWave(state.wave)
    if not id or state.boss or state.championFor == state.wave or (state.budgetLeft or 0) > 0 then return nil end
    local alive = 0
    for _, a in ipairs(state.aliens) do if a.slot and not a.dead then alive = alive + 1 end end
    if alive > math.max(Champions.MIN, Champions.THIN * #(state.slots or {})) then return nil end
    return id
end

function Champions.spawn(state, id)
    local D = Champions.DEFS[id]
    local slot = { zone = "champion", row = 1, col = 1, x0 = 0, y0 = 0, type = D.type }
    state.slots[#state.slots + 1] = slot
    local e = B.newEnemy(state, D.type, slot)
    local t = B.ENEMY_TYPES[D.type]
    e.hp = e.hp / t.hp * D.hp
    e.maxHp = e.hp
    e.w, e.h = math.floor(t.w * D.k * 0.8), math.floor(t.h * D.k * 0.8)   -- (its hitbox inside its art)
    e.drawK, e.champion, e.champArt = D.k, id, Champions.ART[id]
    e.taken, e.biteMul, e.worthMul = Champions.TAKEN, Champions.BITE, Champions.WORTH
    e.attackT = 1.6
    if id == "greatcoiler" then e.coilR0, e.coilClose = Champions.COIL.R0, Champions.COIL.CLOSE end
    e.launchAt, e.entry = state.waveTime, "warp"
    e.paceT0 = require("pacelog").now(state)          -- (its fight's length: pacelog.lua)
    state.championFor, state.championAt = state.wave, e
    if state.run then                                  -- (met: the fish book, fishbook.lua)
        state.run.seen = state.run.seen or {}
        state.run.seen["champ_" .. id] = true
    end
    local x, y = Champions.place(state)
    B.emit(state, "champion", x, y, { id = id })
    return e
end

-- A shot of e's along angle a: marked as the champion's (health.lua
-- Health.CHAMP: it hits harder than a fish's).
local function shoot(state, e, a, speed, kind)
    local n = #state.bullets
    B.fireAlien(state, e.cx, e.cy, e.cx + math.cos(a) * 100, e.cy + math.sin(a) * 100, speed, kind, e.type, e)
    local b = state.bullets[#state.bullets]
    if #state.bullets > n and b.shooter == e then b.champ = e.champion end   -- (an inked one fires at its school: none)
end

-- A ring of pellets from e: N round, GAP of them left out toward the
-- creature when gap is set; turned by offset of a pellet's spacing.
local function toll(state, e, gap, offset)
    local T = Champions.TOLL
    local px, py = B.playerCenter(state)
    local aim = math.atan2(py - e.cy, px - e.cx)
    for i = 0, T.N - 1 do
        local a = aim + (i + 0.5 + (offset or 0)) * 2 * math.pi / T.N
        local skip = gap and (i < T.GAP / 2 or i >= T.N - T.GAP / 2)        -- (centred on the creature)
        if not skip then shoot(state, e, a, B.PELLET_SPEED * T.SPEED) end
    end
    B.emit(state, "championtoll", e.cx, e.cy, { gap = gap, peal = offset and offset ~= 0 or nil })
end

local function flare(state, e)
    local F = Champions.FLARE
    local px, py = B.playerCenter(state)
    local aim = math.atan2(py - e.cy, px - e.cx)
    for i = 1, F.BOLTS do
        shoot(state, e, aim + (i - (F.BOLTS + 1) / 2) * F.SPREAD, B.BOLT_SPEED * F.SPEED, "bolt")
    end
    B.emit(state, "championflare", e.cx, e.cy)
end

-- Its lunge's lane, marked tell s (a chained one: chain more after it).
local function lunge(state, e, tell, chain)
    local px, py = B.playerCenter(state)
    e.state, e.lungeT, e.lungeTell, e.lungeChain = "lungetell", tell, tell, chain
    e.vx, e.vy = 0, 0
    e.lungeAim = math.atan2(py - e.cy, px - e.cx)
    B.emit(state, "championtell", e.cx, e.cy, { move = chain and "lunge2" or "lunge" })
end

-- Its fish (SUMMON): the dead ones let go of, then n more when due and
-- under the cap, from just below it.
local function summon(state, e, dt)
    local S = Champions.SUMMON[e.champion]
    if not S then return end
    e.summons = e.summons or {}
    for i = #e.summons, 1, -1 do
        local f = e.summons[i]
        if f.dead or (f.hp or 0) <= 1e-9 then table.remove(e.summons, i) end
    end
    e.summonT = (e.summonT or S.first) - dt
    if e.summonT > 0 or e.state ~= "formation" or e.para then return end
    e.summonT = S.every
    local room = math.min(S.n, S.cap - #e.summons)
    if room <= 0 then return end
    local x, y = e.cx, e.cy + e.h / 2
    for i = 1, room do
        local f = B.spawnCrawler(state, S.fish, x + (i - (room + 1) / 2) * 30, y, S.crawl)
        e.summons[#e.summons + 1] = f
    end
    B.emit(state, "bosssummon", x, y, { fish = S.fish })          -- (a boss's summons' ring and sound)
end

-- Its rest between moves: every, shrunk by RAMP of it as its health runs out.
function Champions.rest(e)
    local D = Champions.DEFS[e.champion]
    local lost = 1 - math.max(0, math.min(1, (e.hp or 0) / math.max(1e-9, e.maxHp or 1)))
    return D.every * (1 - Champions.RAMP * lost)
end

-- The body's strike as e moves now ("lunge", "coil"), or nil (game.lua's
-- ram cause: health.lua Health.CHAMP).
function Champions.strike(e) return Champions.STRIKES[e.state or ""] end

-- Each tick (swarm.lua Swarm.reinforce, before the wave's end is judged):
-- the champion's arrival, its armour and its attacks from its place.
function Champions.update(state, dt)
    local id = due(state)
    if id then Champions.spawn(state, id) end
    local e = state.championAt
    if not e then return end
    if e.dead then state.championAt = nil; return end      -- (its fall is game.lua killAlien's)
    e.taken = (e.state == "coildazed") and Champions.DAZED or Champions.TAKEN
    summon(state, e, dt)
    if e.state == "coiling" and not e.para then                  -- (the Great Coiler spits as its ring closes)
        e.spitT = (e.spitT or Champions.COIL.SPIT_FIRST) - dt
        if e.spitT <= 0 then
            local C = Champions.COIL
            e.spitT = C.SPIT
            local px, py = B.playerCenter(state)
            local aim = math.atan2(py - e.cy, px - e.cx)
            for i = 1, C.FAN do shoot(state, e, aim + (i - (C.FAN + 1) / 2) * C.FAN_SPREAD, B.PELLET_SPEED * C.SPIT_SPEED) end
        end
    end
    if e.state ~= "formation" or e.para then return end
    if e.tollT then
        e.tollT = e.tollT - dt
        if e.tollT <= 0 then
            e.tollT = nil
            e.tolls = (e.tolls or 0) + 1
            toll(state, e, e.tollGap)
            if e.peal then e.pealT, e.peal = Champions.PEAL.DELAY, nil end
        end
        return
    end
    if e.pealT then                                              -- (the peal's second ring, in the first's gaps)
        e.pealT = e.pealT - dt
        if e.pealT <= 0 then e.pealT = nil; toll(state, e, false, 0.5) end
        return
    end
    if e.flareT then
        e.flareT = e.flareT - dt
        if e.flareT <= 0 then e.flareT = nil; flare(state, e) end
        return
    end
    e.attackT = e.attackT - dt
    if e.attackT > 0 then return end
    e.attackT = Champions.rest(e)
    local turn = Champions.TURN[e.champion]
    e.moves = (e.moves or 0) + 1
    local move = turn[(e.moves - 1) % #turn + 1]
    e.lastMove = move
    local long = require("trophyfx").tellMul(state)    -- (Lateral Line, a trophy: its tells longer)
    if move == "toll_gap" or move == "toll" then
        e.tollT, e.tollTell, e.tollGap = Champions.TOLL.TELL * long, Champions.TOLL.TELL * long, move == "toll_gap"
        B.emit(state, "championtell", e.cx, e.cy, { move = "toll" })
    elseif move == "peal" then
        e.tollT, e.tollTell, e.tollGap, e.peal = Champions.PEAL.TELL * long, Champions.PEAL.TELL * long, false, true
        B.emit(state, "championtell", e.cx, e.cy, { move = "peal" })
    elseif move == "flare" then
        e.flareT = Champions.FLARE.TELL * long
        B.emit(state, "championtell", e.cx, e.cy, { move = "flare" })
    elseif move == "lunge" or move == "lunge2" then
        lunge(state, e, Champions.LUNGE.TELL * long, move == "lunge2" or nil)
    elseif move == "ring" then
        e.state, e.rearT, e.spitT = "coilrear", require("attackers").COIL.REAR, nil
        B.emit(state, "coilrear", e.cx, e.cy)
    end
end

-- The Tyrant's lunge (swarm.lua updateEnemy asks first): true when handled.
function Champions.updateEnemy(state, e, dt)
    local s = e.state
    if s == "lungetell" then
        local L = Champions.LUNGE
        e.vx, e.vy = 0, 0
        e.lungeT = e.lungeT - dt
        if e.lungeT > L.LOCK then
            local px, py = B.playerCenter(state)
            e.lungeAim = math.atan2(py - e.cy, px - e.cx)
        end
        if e.lungeT <= 0 then
            e.state, e.lungeRun = "lunging", 0
            local sp = L.SPEED * state.spec.speed
            e.vx, e.vy = math.cos(e.lungeAim) * sp, math.sin(e.lungeAim) * sp
            B.emit(state, "championlunge", e.cx, e.cy)
        end
        return true
    elseif s == "lunging" then
        local W, L = state.world, Champions.LUNGE
        local nx, ny = e.cx + e.vx * dt, e.cy + e.vy * dt
        if e.lungeChain then
            -- A chained lunge brakes short (STOP px, or the water's edge)
            -- and marks its second lane at a snap.
            local edge = nx < W.left + L.EDGE or nx > W.right - L.EDGE or ny < W.top + L.EDGE or ny > W.bottom - L.EDGE
            if edge or e.lungeRun >= L.STOP then
                lunge(state, e, L.SNAP, nil)
                return true
            end
        end
        e.cx, e.cy = nx, ny
        e.lungeRun = e.lungeRun + math.sqrt(e.vx * e.vx + e.vy * e.vy) * dt
        if e.cx < W.left - 80 or e.cx > W.right + 80 or e.cy > W.bottom + 80 or e.cy < W.top - 80 or e.lungeRun > L.RUN then
            e.state = "returning"
        end
        return true
    end
    return false
end

return Champions
