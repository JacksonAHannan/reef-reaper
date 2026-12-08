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
--   spine_burst a cone of spines: real globs (they bounce, pierce and
--               swallow as globs do, but take none of the spit's marks: below)
--   shock_coil  a ring growing out from you, hitting each fish it crosses once
-- state.shots holds what main.lua draws: beam, coils.
--
-- The spit cards shape the shot type (the user's choice, 2026-11-30: held
-- cards keep working): the Maws shape it as they shape the spit (a glob a
-- Maw card, 2026-12-04): two side by side add a beam beside the first or a
-- ring just after, and a fanned pair spreads it (a wider beam, rings that
-- reach further). SHAPE holds the numbers (Estimates, to tune with the bot).

local Clarity = require("clarity")
local Cards = require("cards")

local Shots = {}

-- The shot types, by tier (from items.lua, D11). A cycle is in seconds at
-- the base spit rate; the creature's own rate and the spit-rate cards
-- scale it.
Shots.JET_CYCLE, Shots.JET_TICK = 1.2, 0.15             -- Acid Jet
Shots.JET_TIME = { 0.6, 0.75, 0.75 }
Shots.JET_DAMAGE = { 0.9, 1.17, 1.17 }                    -- per tick, a share of your damage
Shots.JET_WIDTH = { 20, 26, 26 }
Shots.SPINE_CYCLE, Shots.SPINE_CONE, Shots.SPINE_DAMAGE = 1.0, math.rad(40), 0.55   -- Spine Burst
Shots.SPINE_COUNT = { 12, 16, 16 }
-- Shock Coil: the weakest item in the balance pass (12 deaths where 4.6 were
-- expected): it was about 1 damage a second per fish, and nothing at range.
Shots.COIL_CYCLE = { 0.75, 0.65, 0.65 }          -- faster: its hit is capped (damage-scaling R2)
Shots.COIL_RADIUS = { 220, 260, 260 }
Shots.COIL_DAMAGE = { 1, 1, 1 }                  -- was 2.5, 3, 3.5
Shots.COIL_SPEED = 420
-- A ring's hit on a boss part, this many times its hit (the owner's pick,
-- 2026-12-02, from the lab's boss step: an area attack's small hit, and a
-- boss is one target; as the Anglerfish's glow, game.lua AURA.BOSS_BURN).
Shots.COIL_BOSS = 2.5
-- The shot types, and those that replace the glob altogether (Spine Burst
-- still fires globs).
Shots.SHOTS = { acid_jet = true, spine_burst = true, shock_coil = true }
Shots.NOT_GLOB = { acid_jet = true, shock_coil = true }

-- Dormant cards (2026-12-05): a card whose whole effect rides on something
-- the grown shot type replaces does nothing under it. The pool doesn't offer
-- one then (pool.lua); one already grown stays, and its card and the shop's
-- panel say it is dormant (inspect.lua, main.lua). By what the card acts on
-- (tests/test_dormant.lua gives each card to a run under each shot type and
-- watches whether anything changes):
--   volley  only a volley sets it off, and no shot type fires one
--   spit    it marks the spit's own globs (cardfx2.lua X.decorate), which a
--           shot type's spines are not (Acid Lance III also adds a pierce, a
--           stat, which spines take)
--   glob    it changes how a glob flies or hits: the beam and the ring are
--           not globs (a companion's globs still take it, a trickle)
-- The Deepshell fires its loaded shells under any shot type, and Nacre Throat
-- and Skewer work on those. The Anglerfish's shot types shape its glow, which
-- keeps its cards.
Shots.NEEDS = {
    spread = "volley", siphon_spout = "volley",
    venom_streamers = "spit", ink_lines = "spit", acid_lance = "spit", bursting_globs = "spit",
    static_wake = "spit", flash_bulbs = "spit", seeking_spit = "spit", budding_globs = "spit",
    bloodhound = "spit", lamprey_globs = "spit", heavy_pearls = "spit", orbit_pearls = "spit",
    pierce = "glob", ghostwater = "glob", rebound = "glob", reel_line = "glob",
    nacre_throat = "glob", skewer = "glob",
}
Shots.SHELL_CARDS = { nacre_throat = true, skewer = true }
local api

function Shots.bind(t)
    api = t
end

local function tier(state, id) return Cards.tier(state.items, id) end

Shots.BEAM_LEN = 1400       -- px an aimed Acid Jet reaches (past any edge)

Shots.SHAPE = {
    JET_WIDEN = 0.3,         -- the beam's width, per fanned pair
    JET_GAP = 6,             -- px between side-by-side beams
    COIL_REACH = 0.15,       -- a ring's reach, per fanned pair
    COIL_DELAY = 0.12,       -- s between rings
}

-- The spit's extra Maws side by side and its fanned pairs (cardfx.lua
-- CardFx.weapon: a glob a Maw card), which the shot types take.
local function shape(state)
    local w = state.weapon or {}
    return math.max(0, #(w.barrels or { 0 }) - 1), math.floor(#(w.fan or {}) / 2)
end
Shots.shape = shape

-- The shot type the run holds, and its tier; nil when none. (In a fixed
-- order: pairs over the set ran in a different order from one launch to the
-- next, so a run holding two, as the lab's ladder could, fired either; a
-- real run holds one at most: pool.lua.)
Shots.ORDER = { "acid_jet", "spine_burst", "shock_coil" }
function Shots.held(state)
    for _, id in ipairs(Shots.ORDER) do
        local t = tier(state, id)
        if t > 0 then return id, t end
    end
    return nil
end

-- Whether shot type shot leaves card id, at tier t, nothing to do for a
-- creature. A second shot type is such a card: a run fires one.
function Shots.disables(shot, id, creature, t)
    if not Shots.SHOTS[shot] or id == shot then return false end
    if require("creatures").get(creature).weapon ~= "glob" then return false end
    if Shots.SHOTS[id] then return true end
    local need = Shots.NEEDS[id]
    if need == "spit" then return not (id == "acid_lance" and shot == "spine_burst" and (t or 1) >= 3) end
    if need == "glob" then
        return Shots.NOT_GLOB[shot] == true and not (creature == "deepshell" and Shots.SHELL_CARDS[id] == true)
    end
    return need == "volley"
end

-- The grown shot type that disables card id (at tier t: the run's, else I),
-- or nil: the pool's rule (such a card is not offered). A second shot type is
-- the pool's own rule.
function Shots.silenced(state, id, t)
    if not Shots.NEEDS[id] then return nil end
    local shot = Shots.held(state)
    if shot and Shots.disables(shot, id, state.creatureId, t or math.max(1, tier(state, id))) then return shot end
    return nil
end

-- The shot type card id lies dormant under, or nil when it works. A card not
-- grown (offered, or in the tray): the one it would lie under once grown,
-- none when it would take that shot type's own place (variant: body.lua).
function Shots.dormant(state, id, t, variant)
    local shot = Shots.held(state)
    if not (shot and Shots.disables(shot, id, state.creatureId, t or math.max(1, tier(state, id)))) then return nil end
    if tier(state, id) == 0 and require("body").replaces(state, id, variant) == shot then return nil end
    return shot
end

-- The grown cards that growing shot type id would leave dormant (the card it
-- would take the place of aside), in display order.
function Shots.wouldSilence(state, id, variant)
    local out = {}
    if not Shots.SHOTS[id] or tier(state, id) > 0 then return out end
    local gone = require("body").replaces(state, id, variant)
    for _, c in ipairs(Cards.ORDER) do
        local t = tier(state, c)
        if t > 0 and c ~= gone and not Shots.SHOTS[c] and Shots.disables(id, c, state.creatureId, t) then
            out[#out + 1] = c
        end
    end
    return out
end

-- Seconds between attacks at the base spit rate.
function Shots.cycle(state)
    local id, t = Shots.held(state)
    if id == "acid_jet" then return Shots.JET_CYCLE + Shots.JET_TIME[t] end
    if id == "spine_burst" then return Shots.SPINE_CYCLE end
    if id == "shock_coil" then return Shots.COIL_CYCLE[t] end
    return 1
end

local function shots(state)
    state.shots = state.shots or { coils = {}, nextId = 0 }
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
-- The aim (game.lua state.aimX, aimY: the nearest enemy, Game.autoAim):
-- the shot types go where the spit does. Straight up when nothing is aimed.
local function aim(state) return state.aimX or 0, state.aimY or -1 end
Shots.aim = aim

local function thickest(state, x, y, r, skip)
    local best, bestN, bestD = nil, -1, math.huge
    local aliens = state.aliens
    for _, a in ipairs(aliens) do
        if api.isSolid(a) and not a.dead and not (skip and skip[a]) then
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
        local width = Shots.JET_WIDTH[t] * (1 + SH.JET_WIDEN * spread)
        local offsets = {}
        for k = 1, 1 + twin do offsets[k] = (k - (twin + 2) / 2) * (width + SH.JET_GAP) end
        S.beam = { t = Shots.JET_TIME[t], tick = 0, width = width, offsets = offsets,
            hurt = Shots.JET_DAMAGE[t] * damage(state) * Cards.power(state, "acid_jet") }
        api.emit(state, "jet", px, p.y)
    elseif id == "spine_burst" then
        local n = Shots.SPINE_COUNT[t]
        local speed = state.stats.bulletSpeed
        local ax, ay = aim(state)
        local out = 24 + Clarity.mouthOut(state)                    -- (past the grown maw: clarity.lua)
        for k = 1, n do
            local ang = (k - (n + 1) / 2) / math.max(1, n - 1) * Shots.SPINE_CONE
            local c, s = math.cos(ang), math.sin(ang)
            local dx, dy = ax * c - ay * s, ax * s + ay * c       -- the aim turned by the spine's angle
            local g = api.addGlob(state, px + dx * out, py + dy * out, dx * speed, dy * speed, "pierce",
                Shots.SPINE_DAMAGE / math.max(1e-9, state.weapon.globDamage or 1))
            g.pierce = math.max(g.pierce or 0, 1)
            g.hits = g.hits or {}
            g.spine = true                                         -- (Spine Burst III: cardfx.lua globGone)
        end
        api.emit(state, "spines", px, p.y)
    elseif id == "shock_coil" then
        for k = 0, twin do
            S.nextId = S.nextId + 1
            S.coils[#S.coils + 1] = { id = S.nextId, r = 10, max = Shots.COIL_RADIUS[t] * (1 + SH.COIL_REACH * spread),
                hurt = Shots.COIL_DAMAGE[t] * damage(state) * Cards.power(state, "shock_coil"), hit = {},
                wait = k * SH.COIL_DELAY }
        end
        api.emit(state, "coil", px, py)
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
            beam.tick = Shots.JET_TICK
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
        c.r = c.r + Shots.COIL_SPEED * dt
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
                api.hitBossNear(state, px, py, c.r + 60, c.hurt * Shots.COIL_BOSS)
            end
        end
        if c.r >= c.max then table.remove(S.coils, k) end
        end
    end
end

-- The clear's end (W67): no beam or ring stands behind the picks.
function Shots.settle(state)
    local S = state.shots
    if S then S.beam, S.coils = nil, {} end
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
