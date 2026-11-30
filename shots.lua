-- Reef Reaper -- shot types: the items that replace the spit (Phase 3,
-- research/items-design.md; research/creatures-and-shots.md part A). Pure Lua.
--
-- A run holds one at most (pool.lua). When the spit is due (game.lua
-- stepWorld), Shots.fire starts the attack instead of a volley, and the next
-- is due Shots.cycle(state) seconds later, scaled like the spit (the
-- creature's own rate, Frenzied Glands, tempo). Shots.update runs once a
-- tick at top level, outside every loop over fish or shots, so its kills
-- cannot upset one.
--   acid_jet    a beam up from the maw for JET_TIME s, ticking every fish in
--               its column (and the boss)
--   spine_burst a cone of spines: real globs, so the spit items still apply
--   shock_coil  a ring growing out from you, hitting each fish it crosses once
--   roe_mortar  a sac lobbed at the thickest school, bursting where it lands
--   tongue_lash a tongue that sweeps across an arc in front, hitting each fish once
--               each way
-- state.shots holds what main.lua draws: beam, coils, sacs, tongue.
--
-- The spit cards shape the shot type (the user's choice, 2026-11-30: held
-- cards keep working): Twin Maws adds one more of the attack per extra maw
-- (a beam beside the first, a ring just after, a sac, a lash back the other
-- way), and Spore Sacs spread it (a wider beam, rings that reach further, a
-- sac that bursts into spore globs, a longer, wider lash). SHAPE holds the
-- numbers (Estimates, to tune with the bot).

local Items = require("items")

local Shots = {}
local api

function Shots.bind(t)
    api = t
end

local function tier(state, id) return Items.tier(state.items, id) end

Shots.BEAM_LEN = 1400       -- px an aimed Acid Jet reaches (past any edge)

Shots.SHAPE = {
    JET_WIDEN = 0.3,         -- the beam's width, per Spore Sacs tier
    JET_GAP = 6,             -- px between side-by-side beams
    COIL_REACH = 0.15,       -- a ring's reach, per Spore Sacs tier
    COIL_DELAY = 0.12,       -- s between rings
    SAC_SPORES = 2,          -- spore globs a sac bursts into, per Spore Sacs tier
    TONGUE_GROW = 0.15,      -- a lash's reach and arc, per Spore Sacs tier
}

-- Extra maws (Twin Maws) and Spore Sacs tiers the spit would have had.
local function shape(state)
    local w = state.weapon or {}
    return math.max(0, #(w.barrels or { 0 }) - 1), math.floor(#(w.fan or {}) / 2)
end
Shots.shape = shape

-- The shot type the run holds, and its tier; nil when none.
function Shots.held(state)
    for id in pairs(Items.SHOTS) do
        local t = tier(state, id)
        if t > 0 then return id, t end
    end
    return nil
end

-- Seconds between attacks at the base spit rate.
function Shots.cycle(state)
    local id, t = Shots.held(state)
    if id == "acid_jet" then return Items.JET_CYCLE + Items.JET_TIME[t] end
    if id == "spine_burst" then return Items.SPINE_CYCLE end
    if id == "shock_coil" then return Items.COIL_CYCLE[t] end
    if id == "roe_mortar" then return Items.MORTAR_CYCLE end
    if id == "tongue_lash" then return Items.TONGUE_CYCLE[t] end
    return 1
end

local function shots(state)
    state.shots = state.shots or { coils = {}, sacs = {}, nextId = 0 }
    return state.shots
end

local function damage(state)
    return state.stats.damage * api.damageMul(state)
end

-- Hit fish a for amount, with the run's sting.
local function hit(state, a, amount)
    api.damageFish(state, a, amount)
    api.sting(state, a)
    api.onHit(state, a)
end

-- The thickest school anywhere: the fish with the most others within
-- radius r of it (ties: the nearest). A lob can land anywhere, so a school
-- far across the screen or fry crawling up from below are fair game (the
-- balance bot found runs stalled on fish the sac would not aim at).
-- The aim (game.lua state.aimX, aimY; the user, 2026-11-30: the spit and the
-- shot types go where they are aimed). Straight up when nothing is aimed.
local function aim(state) return state.aimX or 0, state.aimY or -1 end
Shots.aim = aim

-- ahead: when given, only fish within MORTAR_CONE of that direction count.
local MORTAR_CONE = math.cos(math.rad(40))
local function thickest(state, x, y, r, skip, ax, ay)
    local best, bestN, bestD = nil, -1, math.huge
    local aliens = state.aliens
    for _, a in ipairs(aliens) do
        local ox, oy = a.cx - x, a.cy - y
        local od = math.sqrt(ox * ox + oy * oy)
        local ahead = not ax or od < 1 or (ox * ax + oy * ay) / od >= MORTAR_CONE
        if ahead and api.isSolid(a) and not a.dead and not (skip and skip[a]) then
            local n = 0
            for _, o in ipairs(aliens) do
                if o ~= a and api.isSolid(o) and (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2 <= r * r then n = n + 1 end
            end
            local d = (a.cx - x) ^ 2 + (a.cy - y) ^ 2
            if n > bestN or (n == bestN and d < bestD) then best, bestN, bestD = a, n, d end
        end
    end
    return best
end

-- The attack, when the spit is due.
local function fireInner(state)
    local id, t = Shots.held(state)
    if not id then return false end
    local S = shots(state)
    local px, py = api.playerCenter(state)
    local p = state.player
    local twin, spread = shape(state)
    local SH = Shots.SHAPE
    if id == "acid_jet" then
        local width = Items.JET_WIDTH[t] * (1 + SH.JET_WIDEN * spread)
        local offsets = {}
        for k = 1, 1 + twin do offsets[k] = (k - (twin + 2) / 2) * (width + SH.JET_GAP) end
        S.beam = { t = Items.JET_TIME[t], tick = 0, width = width, offsets = offsets,
            hurt = Items.JET_DAMAGE[t] * damage(state) * Items.power(state, "acid_jet") }
        api.emit(state, "jet", px, p.y)
    elseif id == "spine_burst" then
        local n = Items.SPINE_COUNT[t]
        local speed = state.stats.bulletSpeed
        local ax, ay = aim(state)
        for k = 1, n do
            local ang = (k - (n + 1) / 2) / math.max(1, n - 1) * Items.SPINE_CONE
            local c, s = math.cos(ang), math.sin(ang)
            local dx, dy = ax * c - ay * s, ax * s + ay * c       -- the aim turned by the spine's angle
            local g = api.addGlob(state, px + dx * 24, py + dy * 24, dx * speed, dy * speed, "pierce",
                Items.SPINE_DAMAGE / math.max(1e-9, state.weapon.globDamage or 1))
            g.pierce = math.max(g.pierce or 0, 1)
            g.hits = g.hits or {}
        end
        api.emit(state, "spines", px, p.y)
    elseif id == "shock_coil" then
        for k = 0, twin do
            S.nextId = S.nextId + 1
            S.coils[#S.coils + 1] = { id = S.nextId, r = 10, max = Items.COIL_RADIUS[t] * (1 + SH.COIL_REACH * spread),
                hurt = Items.COIL_DAMAGE[t] * damage(state) * Items.power(state, "shock_coil"), hit = {},
                wait = k * SH.COIL_DELAY }
        end
        api.emit(state, "coil", px, py)
    elseif id == "roe_mortar" then
        local skip = {}
        for _ = 1, Items.MORTAR_SACS[t] + twin do
            local ax, ay = aim(state)
            local target = thickest(state, px, py, Items.MORTAR_RADIUS[t], skip, ax, ay)
            local tx, ty = px + ax * 300, py + ay * 300
            if target then
                skip[target] = true
                tx, ty = target.cx, target.cy
            else
                -- No school to aim at: the boss's nearest open part (a bug
                -- the balance bot found: sacs flew past the boss).
                local bx, by = api.bossAim(state, px, py)
                if bx then tx, ty = bx, by end
            end
            S.sacs[#S.sacs + 1] = { x0 = px, y0 = p.y, x1 = tx, y1 = ty, t = 0, r = Items.MORTAR_RADIUS[t],
                hurt = Items.MORTAR_DAMAGE * damage(state) * Items.power(state, "roe_mortar"),
                spores = SH.SAC_SPORES * spread }
        end
        api.emit(state, "lob", px, p.y)
    elseif id == "tongue_lash" then
        S.nextId = S.nextId + 1
        S.tongueDir = -(S.tongueDir or -1)        -- each lash sweeps the other way
        local grow = 1 + SH.TONGUE_GROW * spread
        local ax, ay = aim(state)
        S.tongue = { id = S.nextId, t = 0, reach = Items.TONGUE_REACH[t] * grow, len = 0,
            base = math.atan2(ax, -ay),                       -- its arc centres on the aim (0: up)
            hurt = Items.TONGUE_DAMAGE * damage(state) * Items.power(state, "tongue_lash"),
            sweep = Items.TONGUE_SWEEP[t], dir = S.tongueDir, hit = {}, trail = {},
            arc = Items.TONGUE_ARC * grow, again = twin }       -- again: lashes still to come
        api.emit(state, "lash", px, p.y)
    end
    api.spent(state)
    return true
end

-- One tick of whatever is in flight.
local function updateInner(state, dt)
    local S = state.shots
    if not S then return end
    local p = state.player
    local px, py = api.playerCenter(state)
    local aliens = state.aliens
    -- Acid Jet: the beam follows the maw; every JET_TICK s it burns its column.
    local beam = S.beam
    if beam then
        beam.t = beam.t - dt
        local ax, ay = aim(state)                              -- it follows the aim as it pours
        beam.x, beam.bottom, beam.ax, beam.ay = px, p.y, ax, ay
        beam.ox, beam.oy = px, py
        beam.len = Shots.BEAM_LEN
        beam.tick = beam.tick - dt
        if beam.tick <= 0 then
            beam.tick = Items.JET_TICK
            for k, off in ipairs(beam.offsets or { 0 }) do
                -- A ray from the maw along the aim, offset across it (Twin Maws).
                local sx, sy = px - ay * off, py + ax * off
                for i = #aliens, 1, -1 do
                    local a = aliens[i]
                    if a and api.isSolid(a) and not a.dead then
                        local dx, dy = a.cx - sx, a.cy - sy
                        local along = dx * ax + dy * ay
                        local across = math.abs(dx * ay - dy * ax)
                        if along > 0 and along < beam.len and across < beam.width / 2 + math.max(a.w, a.h) / 2 then
                            hit(state, a, beam.hurt)
                        end
                    end
                end
                -- A boss part along the ray, once a tick (sampled every 40 px).
                local W = state.world
                for d = 40, beam.len, 40 do
                    local bx, by = sx + ax * d, sy + ay * d
                    if bx < 0 or bx > W.w or by < W.top or by > W.bottom then break end
                    if api.biteBoss(state, bx - beam.width / 2, by - beam.width / 2, beam.width, beam.width, beam.hurt,
                        k == 1 and "jet" or ("jet" .. k)) then break end
                end
            end
        end
        if beam.t <= 0 then S.beam = nil end
    end
    -- Shock Coil: rings grow out from you; each fish they cross is hit once.
    for k = #S.coils, 1, -1 do
        local c = S.coils[k]
        if (c.wait or 0) > 0 then
            c.wait = c.wait - dt                      -- a Twin Maws ring, just after the first
        else
        local r0 = c.r
        c.r = c.r + Items.COIL_SPEED * dt
        c.x, c.y = px, py
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            if a and api.isSolid(a) and not a.dead and not c.hit[a] then
                local d = math.sqrt((a.cx - px) ^ 2 + (a.cy - py) ^ 2)
                if d <= c.r + math.max(a.w, a.h) / 2 and d >= r0 - math.max(a.w, a.h) / 2 then
                    c.hit[a] = true
                    hit(state, a, c.hurt)
                end
            end
        end
        if not c.bossHit and state.boss and state.boss.cx then
            local d = math.sqrt((state.boss.cx - px) ^ 2 + (state.boss.cy - py) ^ 2)
            if d <= c.r then
                c.bossHit = true
                api.hitBossNear(state, px, py, c.r + 60, c.hurt)
            end
        end
        if c.r >= c.max then table.remove(S.coils, k) end
        end
    end
    -- Roe Mortar: sacs arc to their mark and burst there.
    for k = #S.sacs, 1, -1 do
        local s = S.sacs[k]
        s.t = s.t + dt
        if s.t >= Items.MORTAR_FLIGHT then
            table.remove(S.sacs, k)
            api.hurtAround(state, s.x1, s.y1, s.r, s.hurt)
            api.hitBossNear(state, s.x1, s.y1, s.r, s.hurt)
            api.emit(state, "mortar", s.x1, s.y1, { radius = s.r })
            -- Spore Sacs: the burst throws spore globs outward (globs: the
            -- glob cards ride on them).
            local n = s.spores or 0
            for j = 1, n do
                local a = (j - 0.5) / n * 2 * math.pi
                local v = state.stats.bulletSpeed * 0.6
                api.addGlob(state, s.x1, s.y1, math.sin(a) * v, -math.cos(a) * v, "spread")
            end
        end
    end
    -- Tongue Lash: out, a sweep across the arc in front, back. The tongue is
    -- a segment from the creature's centre at angle tg.ang (0: straight up);
    -- a fish it crosses is hit once a lash.
    local tg = S.tongue
    if tg then
        tg.t = tg.t + dt
        local outT, sweep = Items.TONGUE_OUT, tg.sweep
        local half = (tg.arc or Items.TONGUE_ARC) / 2
        local u, k
        if tg.t < outT then
            u, k = tg.t / outT, 0                          -- snapping out at the start of the arc
        elseif tg.t < outT + sweep then
            u, k = 1, (tg.t - outT) / sweep                -- the sweep
        else
            u, k = math.max(0, 1 - (tg.t - outT - sweep) / outT), 1   -- snapping back
        end
        local ease = k * k * (3 - 2 * k)                   -- quick through the middle, like a swing
        tg.ang = tg.dir * (-half + 2 * half * ease)
        local cy = p.y + p.h / 2
        tg.len, tg.x, tg.y = tg.reach * u, px, cy
        local dx, dy = math.sin(tg.ang + (tg.base or 0)), -math.cos(tg.ang + (tg.base or 0))
        tg.tx, tg.ty = px + dx * tg.len, cy + dy * tg.len
        tg.trail[#tg.trail + 1] = { tg.tx, tg.ty }
        if #tg.trail > 8 then table.remove(tg.trail, 1) end
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            if a and api.isSolid(a) and not a.dead and not tg.hit[a] then
                -- The fish's centre against the segment, by its size.
                local ox, oy = a.cx - px, a.cy - cy
                local along = math.max(0, math.min(tg.len, ox * dx + oy * dy))
                local qx, qy = ox - dx * along, oy - dy * along
                local r = Items.TONGUE_WIDTH / 2 + math.max(a.w, a.h) / 2
                if qx * qx + qy * qy <= r * r then
                    tg.hit[a] = true
                    hit(state, a, tg.hurt)
                end
            end
        end
        -- A boss part: under the tip, at most once a lash.
        local w = Items.TONGUE_WIDTH * 2
        api.biteBoss(state, tg.tx - w / 2, tg.ty - w / 2, w, w, tg.hurt, "tongue" .. tg.id)
        if tg.t >= 2 * outT + sweep then
            S.tongue = nil
            if (tg.again or 0) > 0 then                -- Twin Maws: lash back the other way
                S.nextId = S.nextId + 1
                S.tongue = { id = S.nextId, t = 0, reach = tg.reach, len = 0, hurt = tg.hurt, sweep = tg.sweep, base = tg.base,
                    dir = -tg.dir, hit = {}, trail = {}, arc = tg.arc, again = tg.again - 1 }
                S.tongueDir = -tg.dir
                api.emit(state, "lash", px, p.y)
            end
        end
    end
end

-- Everything a shot type does credits the shot type (game.lua credit).
function Shots.fire(state)
    local prev = state.dmgSrc
    state.dmgSrc = Shots.held(state)
    local r = fireInner(state)
    state.dmgSrc = prev
    return r
end

function Shots.update(state, dt)
    local prev = state.dmgSrc
    state.dmgSrc = Shots.held(state)
    updateInner(state, dt)
    state.dmgSrc = prev
end

return Shots
