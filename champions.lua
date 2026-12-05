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
--   Bellwether         tolls: a swell (TOLL.TELL s), then a slow ring of
--                      pellets; every other toll leaves a gap toward the
--                      creature, the rest are whole (dash through).
--   Lantern Tyrant     flares a fan of bolts at the creature, and lunges: a
--                      lane marked LUNGE.TELL s (it aims till the last
--                      LUNGE.LOCK s), then a rush along it. Dash aside, or
--                      bite it as it passes.
--   Great Coiler       a Coiler's ring (attackers.lua), wide (COIL.R0) and
--                      slower to close; dashed out of, it reels, open:
--                      every hit takes DAZED of its damage.
-- Touching one costs a layer, as touching a boss does; it does not die of it.

local Champions = {}

Champions.DEFS = {
    bellwether = { name = "THE BELLWETHER", type = "bellshell", hp = 60, k = 2.4, every = 3.4,
        blurb = "Its toll rings out in pellets. Dash through the ring." },
    tyrant = { name = "THE LANTERN TYRANT", type = "lanternfish", hp = 75, k = 3.6, every = 2.8,
        blurb = "It flares bolts and lunges across the water. Bite it as it passes." },
    greatcoiler = { name = "THE GREAT COILER", type = "coiler", hp = 90, k = 2.0, every = 4.2,
        blurb = "It rings you wide. Dash out, and bite it while it reels." },
}
Champions.ORDER = { "bellwether", "tyrant", "greatcoiler" }     -- by depth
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
Champions.TOLL = { TELL = 0.9, N = 18, GAP = 4, SPEED = 0.5 }
Champions.FLARE = { TELL = 0.8, BOLTS = 5, SPREAD = math.rad(12) }
Champions.LUNGE = { TELL = 0.9, LOCK = 0.25, SPEED = 900 }
Champions.COIL = { R0 = 290, CLOSE = 3.4 }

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
    B.emit(state, "champion", x, y, { id = id, name = D.name, blurb = D.blurb })
    return e
end

-- A ring of pellets from e: N round, GAP of them left out toward the
-- creature when gap is set.
local function toll(state, e, gap)
    local T = Champions.TOLL
    local px, py = B.playerCenter(state)
    local aim = math.atan2(py - e.cy, px - e.cx)
    for i = 0, T.N - 1 do
        local a = aim + (i + 0.5) * 2 * math.pi / T.N
        local skip = gap and (i < T.GAP / 2 or i >= T.N - T.GAP / 2)        -- (centred on the creature)
        if not skip then
            B.fireAlien(state, e.cx, e.cy, e.cx + math.cos(a) * 100, e.cy + math.sin(a) * 100,
                B.PELLET_SPEED * T.SPEED, nil, e.type, e)
        end
    end
    B.emit(state, "championtoll", e.cx, e.cy, { gap = gap })
end

local function flare(state, e)
    local F = Champions.FLARE
    local px, py = B.playerCenter(state)
    local aim = math.atan2(py - e.cy, px - e.cx)
    for i = 1, F.BOLTS do
        local a = aim + (i - (F.BOLTS + 1) / 2) * F.SPREAD
        B.fireAlien(state, e.cx, e.cy, e.cx + math.cos(a) * 100, e.cy + math.sin(a) * 100, B.BOLT_SPEED, "bolt", e.type, e)
    end
    B.emit(state, "championflare", e.cx, e.cy)
end

-- Each tick (swarm.lua Swarm.reinforce, before the wave's end is judged):
-- the champion's arrival, its armour and its attacks from its place.
function Champions.update(state, dt)
    local id = due(state)
    if id then Champions.spawn(state, id) end
    local e = state.championAt
    if not e then return end
    if e.dead then state.championAt = nil; return end      -- (its fall is game.lua killAlien's)
    e.taken = (e.state == "coildazed") and Champions.DAZED or Champions.TAKEN
    if e.state ~= "formation" or e.para then return end
    if e.tollT then
        e.tollT = e.tollT - dt
        if e.tollT <= 0 then
            e.tollT = nil
            e.tolls = (e.tolls or 0) + 1
            toll(state, e, e.tolls % 2 == 1)
        end
        return
    end
    if e.flareT then
        e.flareT = e.flareT - dt
        if e.flareT <= 0 then e.flareT = nil; flare(state, e) end
        return
    end
    e.attackT = e.attackT - dt
    if e.attackT > 0 then return end
    local D = Champions.DEFS[e.champion]
    e.attackT = D.every
    if e.champion == "bellwether" then
        e.tollT = Champions.TOLL.TELL
        B.emit(state, "championtell", e.cx, e.cy, { move = "toll" })
    elseif e.champion == "tyrant" then
        e.moves = (e.moves or 0) + 1
        if e.moves % 2 == 1 then
            e.flareT = Champions.FLARE.TELL
            B.emit(state, "championtell", e.cx, e.cy, { move = "flare" })
        else
            local px, py = B.playerCenter(state)
            e.state, e.lungeT = "lungetell", Champions.LUNGE.TELL
            e.lungeAim = math.atan2(py - e.cy, px - e.cx)
            B.emit(state, "championtell", e.cx, e.cy, { move = "lunge" })
        end
    elseif e.champion == "greatcoiler" then
        e.state, e.rearT = "coilrear", require("attackers").COIL.REAR
        B.emit(state, "coilrear", e.cx, e.cy)
    end
end

-- The Tyrant's lunge (swarm.lua updateEnemy asks first): true when handled.
function Champions.updateEnemy(state, e, dt)
    local s = e.state
    if s == "lungetell" then
        local L = Champions.LUNGE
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
        local W = state.world
        e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
        e.lungeRun = e.lungeRun + math.sqrt(e.vx * e.vx + e.vy * e.vy) * dt
        if e.cx < W.left - 80 or e.cx > W.right + 80 or e.cy > W.bottom + 80 or e.cy < W.top - 80 or e.lungeRun > 1600 then
            e.state = "returning"
        end
        return true
    end
    return false
end

return Champions
