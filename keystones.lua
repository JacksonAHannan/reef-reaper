-- Reef Reaper -- keystones (Phase 6): rare items that each change one rule
-- of the game, so the rest of a run is built around it. A keystone is only
-- offered in a boss's spoils, a run holds at most one (pool.lua), and each is
-- opened by a milestone (milestones.lua). Every keystone has tiers I-III like
-- any item. Pure Lua: no LOVE calls. traits.lua binds the game's helpers
-- (Keystones.bind) and calls the hooks below.
--
--   Undertow     enemy shots that come close turn back as your own shots
--   Living Jaw   the Jaw strikes the thickest school on its own, free
--   Thrall       kills sometimes rise as allies that hunt for you
--   Meat Shield  a hit eats growth instead of cracking your chitin

local Cards = require("cards")
local Boss = require("boss")

local Keystones = {}

-- Tuning by tier (first guesses; the balance bot and play will judge).
Keystones.T = {
    undertow    = { r = { 70, 85, 85 }, every = { 0.6, 0.45, 0.45 }, mul = 1.5 },
    living_jaw  = { every = { 12, 9, 9 }, school = 90 },
    thrall      = { chance = { 0.10, 0.15, 0.15 }, life = 8, speed = 220, dmg = 1, rebite = 0.4, max = 12,
                    leave = 1.4 },   -- s a thrall has left once the wave is over (W67; the clear is 2 s)
    meat_shield = { cost = { 15, 10, 10 }, invuln = 1.0, clear = 120 }   -- purse meat (the owner, answer 8), before the fish scale (shieldCost)
}
local T = Keystones.T

local api
function Keystones.bind(t) api = t end

local function tier(state, id) return Cards.tier(state.items, id) end

local function K(state)
    local k = state.keystone
    if not k then
        k = { thralls = {}, rise = {}, undertowT = 0, jawT = nil }
        state.keystone = k
    end
    return k
end

function Keystones.reset(state) state.keystone = nil end

-- Undertow: one enemy shot inside the reach turns back, as a glob worth
-- mul of your damage, then the undertow gathers again.
local function undertow(state, dt, px, py)
    local n = tier(state, "undertow")
    if n <= 0 then return end
    local S = K(state)
    S.undertowT = S.undertowT - dt
    if S.undertowT > 0 then return end
    local r2 = T.undertow.r[n] ^ 2
    local bullets = state.bullets
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        if b.owner == "alien" then
            local bx, by = b.x + b.w / 2, b.y + b.h / 2
            if (bx - px) ^ 2 + (by - py) ^ 2 <= r2 then
                table.remove(bullets, i)
                local vx, vy = -(b.vx or 0), -(b.vy or 0)
                local sp = math.sqrt(vx * vx + vy * vy)
                if sp < 1 then vx, vy, sp = 0, -1, 1 end
                local speed = state.stats.bulletSpeed
                local g = api.addGlob(state, bx, by, vx / sp * speed, vy / sp * speed, "basic", T.undertow.mul)
                g.src = "undertow"
                if n >= 3 then g.inkHit = require("cardfx").K.undertow.ink end                       -- III inks
                api.emit(state, "undertow", bx, by)
                S.undertowT = T.undertow.every[n]
                return                                  -- one a beat (and out of the shot loop at once)
            end
        end
    end
end

-- The thickest school: the fish with the most others within r of it.
local function thickest(state, px, py, r)
    local best, bestN, bestD = nil, -1, math.huge
    for _, a in ipairs(state.aliens) do
        if api.isSolid(a) and not a.dead and a.type ~= "mothership" then
            local n = 0
            for _, o in ipairs(state.aliens) do
                if o ~= a and api.isSolid(o) and (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2 <= r * r then n = n + 1 end
            end
            local d = (a.cx - px) ^ 2 + (a.cy - py) ^ 2
            if n > bestN or (n == bestN and d < bestD) then best, bestN, bestD = a, n, d end
        end
    end
    return best
end
Keystones.thickest = thickest

-- Living Jaw: a phantom Jaw strikes the thickest school (or the nearest
-- boss part it can hurt) every few seconds, spending no charge.
local function livingJaw(state, dt, px, py)
    local n = tier(state, "living_jaw")
    if n <= 0 then return end
    local S = K(state)
    S.jawT = (S.jawT or T.living_jaw.every[n]) - dt
    if S.jawT > 0 then return end
    local x, y
    local b = state.boss
    if b and (b.entering or 0) <= 0 then
        local part = Boss.nearestVulnerable(b, px, py, 4000)
        if part then
            local bx, by, bw, bh = Boss.box(b, part)
            x, y = bx + bw / 2, by + bh / 2
        end
    end
    if not x then
        local a = thickest(state, px, py, T.living_jaw.school)
        if a then x, y = a.cx, a.cy end
    end
    if not x then
        S.jawT = 0.5                                    -- nothing to strike: look again soon
        return
    end
    S.jawT = T.living_jaw.every[n]
    api.emit(state, "livingjaw", x, y)
    state.livingJawKill = true                          -- (Living Jaw III: its kills add to the chain: cardfx.lua)
    api.jawEcho(state, x, y, state.stats.jawRadius, "launch")
    state.livingJawKill = nil
end

-- Thrall: a kill may rise (queued from the kill, raised next tick, so no
-- list is changed inside a loop over it) as a mint ally that hunts the
-- nearest fish and bites it, until its time runs out.
function Keystones.onKill(state, a)
    local n = tier(state, "thrall")
    if n <= 0 or a.type == "mothership" or not a.cx then return end
    if state.thrallKill and n < 3 then return end          -- a thrall's own kill rises only at III
    if state.rng:random() >= T.thrall.chance[n] then return end
    local S = K(state)
    S.rise[#S.rise + 1] = { x = a.cx, y = a.cy, type = a.type, form = a.form or 1 }
end

local function thralls(state, dt)
    local S = state.keystone
    if not S then return end
    for _, r in ipairs(S.rise) do
        if #S.thralls < T.thrall.max then
            S.thralls[#S.thralls + 1] = { x = r.x, y = r.y, type = r.type, form = r.form, life = T.thrall.life, cool = 0 }
            api.emit(state, "thrallrise", r.x, r.y, { fish = r.type })
        end
    end
    S.rise = {}
    local damage = T.thrall.dmg * state.stats.damage * api.damageMul(state)
    for i = #S.thralls, 1, -1 do
        local h = S.thralls[i]
        h.life, h.cool = h.life - dt, h.cool - dt
        if h.life <= 0 then
            table.remove(S.thralls, i)
        elseif h.leaving then                       -- (the wave over: up and away, fading)
            h.y, h.heading = h.y - T.thrall.speed * 0.4 * dt, 0
        else
            local target = api.nearestFish(state, h.x, h.y, 900)
            if not target then
                -- Nothing to hunt (a boss with no fish out): it swims to you,
                -- as the hatchlings do, rather than stand in the water.
                local px, py = api.playerCenter(state)
                local dx, dy = px - h.x, py - 30 - h.y
                local d = math.sqrt(dx * dx + dy * dy)
                if d > 30 then
                    local step = math.min(d - 30, T.thrall.speed * 0.5 * dt)
                    h.x, h.y = h.x + dx / d * step, h.y + dy / d * step
                    h.heading = math.atan2(dy, dx) + math.pi / 2
                end
            else
                local dx, dy = target.cx - h.x, target.cy - h.y
                local d = math.sqrt(dx * dx + dy * dy)
                if d > 1 then
                    local step = math.min(d, T.thrall.speed * dt)
                    h.x, h.y = h.x + dx / d * step, h.y + dy / d * step
                    h.heading = math.atan2(dy, dx) + math.pi / 2
                end
                if h.cool <= 0 and d <= math.max(target.w, target.h) / 2 + 8 then
                    h.cool = T.thrall.rebite
                    state.thrallKill = true
                    local prevSrc = state.dmgSrc
                    state.dmgSrc = "thrall"                 -- (its bites were credited to "other")
                    api.damageFish(state, target, damage)
                    state.dmgSrc = prevSrc
                    state.thrallKill = nil
                end
            end
        end
    end
end

-- Thralls end with their wave (W67). Each tick of the clear (game.lua): no
-- kill rises after it, and those up swim off, gone in T.thrall.leave s.
function Keystones.onClear(state)
    local S = state.keystone
    if not S then return end
    S.rise = {}
    for _, h in ipairs(S.thralls) do h.life, h.leaving = math.min(h.life, T.thrall.leave), true end
end

-- The clear's end: none is left behind the picks.
function Keystones.settle(state)
    local S = state.keystone
    if S then S.thralls, S.rise = {}, {} end
end

-- The purse meat a hit takes with Meat Shield at tier n in wave: its cost,
-- grown by the fish scale the shop prices by (shop.lua Shop.fishScale), as a
-- wave's meat has grown. (cards.lua's text names waves 1 and 12.)
function Keystones.shieldCost(n, wave)
    return math.floor(T.meat_shield.cost[n] * require("shop").fishScale(wave or 1) + 0.5)
end

-- Meat Shield (from game.lua hurtPlayer, before the chitin): with enough
-- meat in the purse, a hit eats it instead. True when it took the hit.
function Keystones.meatShield(state)
    local n = tier(state, "meat_shield")
    if n <= 0 then return false end
    -- (It takes purse meat, the owner's answer 8; III swallows shots.)
    local cost = Keystones.shieldCost(n, state.wave)
    if (state.purse or 0) < cost then return false end
    state.purse = state.purse - cost
    local p = state.player
    p.invulnerable = math.max(p.invulnerable or 0, T.meat_shield.invuln)
    local x, y = api.playerCenter(state)
    if n >= 3 then api.clearShots(state, x, y, T.meat_shield.clear) end
    api.emit(state, "meatshield", x, y, { cost = cost })
    return true
end

-- One tick (from Traits.tick, top level).
function Keystones.tick(state, dt)
    if not state.items then return end
    local px, py = api.playerCenter(state)
    undertow(state, dt, px, py)
    livingJaw(state, dt, px, py)
    thralls(state, dt)
end

return Keystones
