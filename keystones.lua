-- Reef Reaper -- keystones (Phase 6): rare items that each change one rule
-- of the game, so the rest of a run is built around it. A keystone is only
-- offered in a boss's spoils, a run holds at most one (pool.lua), and each is
-- opened by a milestone (milestones.lua). Every keystone has tiers I-III like
-- any item. Pure Lua: no LOVE calls. traits.lua binds the game's helpers
-- (Keystones.bind) and calls the hooks below.
--
--   Undertow     enemy shots that come close turn back as your own shots
--   Living Jaw   the Jaw strikes the thickest school on its own, free
--   Thrall       kills sometimes rise as allies that hunt for you (fish, or
--                a boss), and trail you between waves
--   Meat Shield  a hit eats growth instead of cracking your chitin

local Cards = require("cards")
local Boss = require("boss")
local Swim = require("swim")

local Keystones = {}

-- Tuning by tier (first guesses; the balance bot and play will judge).
Keystones.T = {
    undertow    = { r = { 70, 85, 85 }, every = { 0.6, 0.45, 0.45 }, mul = 1.5 },
    living_jaw  = { every = { 12, 9, 9 }, school = 90 },
    thrall      = { chance = { 0.10, 0.15, 0.15 }, life = 8, speed = 220, dmg = 1, rebite = 0.4, max = 12,
                    -- On a boss (W84): a bite on a part is boss x a fish's, so a full swarm adds
                    -- max x dmg x boss / rebite = 6 x your damage a second, under the bare Spitfin's
                    -- spit (6.8). reach: px about it a part must be to be bitten; spread: the share of
                    -- a part's width they take places over, not all on one spot.
                    boss = 0.2, reach = 8, spread = 0.3,
                    -- Between waves (W80): lead, gap: px along your path to the first and between two; speed:
                    -- px/s forming up, or rush x the distance to its place when that is more (all in within about
                    -- half a second); step: px between the path's points; turn: rad/s.
                    follow = { lead = 36, gap = 24, speed = 700, rush = 3, step = 4, turn = 14 },
                    -- The next wave: they shoot off at speed until their first bite, time s at most (a wave's
                    -- fish can be bitten from about 0.7 s in).
                    dash = { time = 1.2, speed = 720 } },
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
-- nearest fish and bites it, or with none a boss's part, until its time runs
-- out.
function Keystones.onKill(state, a)
    local n = tier(state, "thrall")
    if n <= 0 or a.type == "mothership" or not a.cx then return end
    if state.thrallKill and n < 3 then return end          -- a thrall's own kill rises only at III
    if state.rng:random() >= T.thrall.chance[n] then return end
    local S = K(state)
    S.rise[#S.rise + 1] = { x = a.cx, y = a.cy, type = a.type, form = a.form or 1 }
end

-- Swim h up to step px toward (x, y), facing the way it goes. Returns the
-- distance there was to go.
local function swimTo(h, x, y, step)
    local dx, dy = x - h.x, y - h.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 1 and step > 0 then
        step = math.min(d, step)
        h.x, h.y = h.x + dx / d * step, h.y + dy / d * step
        h.heading = math.atan2(dy, dx) + math.pi / 2
    end
    return d
end

-- h's bite: hit(state, target, damage) counted as a thrall's, so its damage
-- is Thrall's on the damage screen and its kills (a boss's too) rise only at III.
local function chomp(state, h, hit, target, damage)
    h.cool = T.thrall.rebite
    state.thrallKill = true
    local prevSrc = state.dmgSrc
    state.dmgSrc = "thrall"                 -- (its bites were credited to "other")
    hit(state, target, damage)
    state.dmgSrc = prevSrc
    state.thrallKill = nil
end

-- h bites fish target, d px off, if it is in reach and h is ready.
local function bite(state, h, target, d, damage)
    if h.cool > 0 or d > math.max(target.w, target.h) / 2 + 8 then return end
    chomp(state, h, api.damageFish, target, damage)
end

-- ON A BOSS (W84; the owner, 2026-12-08: "Bite boss parts too"). With no
-- fish to hunt they go for the boss, where they stood idle beside you while
-- their time ran. Their bite there is plain: no dash's shred on its armor,
-- no parry and no channel broken, and T.thrall.boss of a fish's. (A champion
-- is one of the swarm's fish: bitten as any fish.)

-- The part a bite at (x, y), r px about it, would hurt, or nil.
local function partAt(b, x, y, r)
    local part = Boss.hitTest(b, x - r, y - r, 2 * r, 2 * r)
    if part and not part.dead and not Boss.shielded(b, part) then return part end
end

-- Where the boss can be bitten now: the middle of each such part, and how
-- far about it they spread. (Only where a bite would land: the Dread Squid's
-- arms and clubs keep a box while they are out of the water.)
local function bossPrey(state)
    local out = {}
    local b = state.boss
    if not b or (b.entering or 0) > 0 then return out end
    for _, part in ipairs(b.list) do
        if not part.dead and not Boss.shielded(b, part) then
            local x, y, w, h = Boss.box(b, part)
            local cx, cy = x + w / 2, y + h / 2
            if partAt(b, cx, cy, 1) then out[#out + 1] = { x = cx, y = cy, r = T.thrall.spread * math.min(w, h) } end
        end
    end
    return out
end

-- Thrall i's place on the prey nearest it: its own spot about the middle, or
-- the middle itself where that spot misses. nil with no prey.
local function preySpot(state, prey, h, i)
    local best, bestD = nil, math.huge
    for _, p in ipairs(prey) do
        local d = (p.x - h.x) ^ 2 + (p.y - h.y) ^ 2
        if d < bestD then best, bestD = p, d end
    end
    if not (best and state.boss) then return nil end
    local a = i * 2.4                                    -- (the golden angle: no two near each other)
    local x, y = best.x + math.cos(a) * best.r, best.y + math.sin(a) * best.r
    if partAt(state.boss, x, y, 1) then return x, y end
    return best.x, best.y
end

-- h bites the boss's part it is on, if it is ready.
local function biteBoss(state, h, damage)
    local b = state.boss
    if h.cool > 0 or not b or (b.entering or 0) > 0 then return end
    local part = partAt(b, h.x, h.y, T.thrall.reach)
    if part then chomp(state, h, api.hitPart, part, damage * T.thrall.boss) end
end

-- BETWEEN WAVES (W80; the owner, 2026-12-08: "Thralls should fall in behind
-- the player's creature and mimic its movements until the next wave"). They
-- trail you along the path you swim (S.trail, newest point first), the first
-- risen nearest, their hunting time stopped.

-- The trail's length with every place filled.
local function trailLength()
    local F = T.thrall.follow
    return F.lead + F.gap * (T.thrall.max - 1)
end

-- The path they begin on: straight down from you, then, the sea floor being
-- close under your usual place, along it toward the wider side.
local function seedTrail(state)
    local px, py = api.playerCenter(state)
    local W, need = state.world, trailLength()
    local floor = math.max(py, W.h - 20)
    local down = math.min(need, floor - py)
    local trail = { { x = px, y = py + down } }
    if down < need then
        local side = (px < W.w / 2) and 1 or -1
        trail[2] = { x = px + side * (need - down), y = py + down }
    end
    return trail
end

-- The point dist px back along the path from (x, y), and the way the path
-- runs there, toward you.
local function along(trail, x, y, dist)
    local dx, dy = 0, -1
    for _, c in ipairs(trail) do
        local sx, sy = c.x - x, c.y - y
        local seg = math.sqrt(sx * sx + sy * sy)
        if seg > 0 then
            dx, dy = -sx / seg, -sy / seg
            if seg >= dist then return x - dx * dist, y - dy * dist, dx, dy end
            dist = dist - seg
        end
        x, y = c.x, c.y
    end
    return x, y, dx, dy
end

-- One tick behind you (dt 0 with snap: put them in their places at once, for
-- the screens that tick nothing).
local function follow(state, dt, snap)
    local S, F = state.keystone, T.thrall.follow
    if #S.thralls == 0 then return end
    local px, py = api.playerCenter(state)
    S.trail = S.trail or seedTrail(state)
    -- You at rest turn to face up (as your own body does), and so do they.
    local moved = S.lastX and math.sqrt((px - S.lastX) ^ 2 + (py - S.lastY) ^ 2) or 0
    S.restT = (dt > 0 and moved / dt > 30) and 0 or (S.restT or 0) + dt
    S.lastX, S.lastY = px, py
    local head = S.trail[1]
    if not head or (px - head.x) ^ 2 + (py - head.y) ^ 2 >= F.step * F.step then
        table.insert(S.trail, 1, { x = px, y = py })
        local left, x, y = trailLength(), px, py
        for i = 1, #S.trail do                       -- (drop what lies past the last place)
            local c = S.trail[i]
            left = left - math.sqrt((c.x - x) ^ 2 + (c.y - y) ^ 2)
            x, y = c.x, c.y
            if left <= 0 then
                for j = #S.trail, i + 1, -1 do S.trail[j] = nil end
                break
            end
        end
    end
    for i, h in ipairs(S.thralls) do
        local x, y, dx, dy = along(S.trail, px, py, F.lead + F.gap * (i - 1))
        local want = (S.restT > 0.35) and 0 or math.atan2(dy, dx) + math.pi / 2
        if snap then
            h.x, h.y, h.heading = x, y, want
        else
            local was = h.heading or 0
            local step = math.max(F.speed, F.rush * math.sqrt((x - h.x) ^ 2 + (y - h.y) ^ 2)) * dt
            if swimTo(h, x, y, step) <= step then            -- (in its place)
                h.heading = Swim.wrap(Swim.turnToward(was, want, F.turn * dt))
            end
        end
    end
end

-- Where a thrall shooting off heads when no fish is in the water yet, nor a
-- boss to bite: the nearest fish still arriving, else the boss, else up.
local function dashAim(state, h)
    local best, bestD = nil, math.huge
    for _, a in ipairs(state.aliens) do
        if a.cx and not a.dead then
            local d = (a.cx - h.x) ^ 2 + (a.cy - h.y) ^ 2
            if d < bestD then best, bestD = a, d end
        end
    end
    if best then return best.cx, best.cy end
    if state.boss then return state.boss.cx, state.boss.cy end
    return h.x, state.world.top
end

-- Whether a boss fight's thralls may shoot off (the owner, 2026-12-08: their
-- time waits for the boss): the boss has entered and a part of it can be
-- bitten, or fish are out to hunt.
local function bossReady(state)
    local b = state.boss
    if not b then return true end
    if (b.entering or 0) > 0 then return false end
    if #bossPrey(state) > 0 then return true end
    local px, py = api.playerCenter(state)
    return api.nearestFish(state, px, py, 4000) ~= nil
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
    if S.following then
        if not (S.waitBoss and bossReady(state)) then return follow(state, dt) end
        Keystones.launch(state)                      -- (the boss can be bitten now: off they go)
    end
    local damage = T.thrall.dmg * state.stats.damage * api.damageMul(state)
    local prey                                      -- (the boss's, looked for once a tick, when one needs it)
    for i = #S.thralls, 1, -1 do
        local h = S.thralls[i]
        h.life, h.cool = h.life - dt, h.cool - dt
        if h.life <= 0 then
            table.remove(S.thralls, i)
        elseif h.dash then                          -- (shooting off as the wave starts)
            h.dash = h.dash - dt
            if h.dash <= 0 then h.dash = nil end
            local target = api.nearestFish(state, h.x, h.y, 2000)
            local x, y
            if target then
                x, y = target.cx, target.cy
            else
                prey = prey or bossPrey(state)
                x, y = preySpot(state, prey, h, i)
                if not x then x, y = dashAim(state, h) end
            end
            local d = swimTo(h, x, math.max(state.world.top, y), T.thrall.dash.speed * dt)
            if target then bite(state, h, target, d, damage) else biteBoss(state, h, damage) end
            if h.cool > 0 then h.dash = nil end             -- (it has bitten: now it hunts)
        else
            local target = api.nearestFish(state, h.x, h.y, 900)
            local x, y
            if not target then
                prey = prey or bossPrey(state)
                x, y = preySpot(state, prey, h, i)
            end
            if target then
                local d = swimTo(h, target.cx, target.cy, T.thrall.speed * dt)
                bite(state, h, target, d, damage)
            elseif x then
                swimTo(h, x, y, T.thrall.speed * dt)
                biteBoss(state, h, damage)
            else
                -- Nothing to hunt (a boss still entering): it swims to you,
                -- as the hatchlings do, rather than stand in the water.
                local px, py = api.playerCenter(state)
                local dx, dy = px - h.x, py - 30 - h.y
                local d = math.sqrt(dx * dx + dy * dy)
                if d > 30 then swimTo(h, px, py - 30, math.min(d - 30, T.thrall.speed * 0.5 * dt)) end
            end
        end
    end
end

-- The wave is over (game.lua, each tick of the clear): no kill rises after it
-- (W67), and those up fall in behind you (W80).
function Keystones.onClear(state)
    local S = state.keystone
    if not S then return end
    S.rise = {}
    if not S.following then
        S.following, S.trail, S.restT, S.lastX, S.lastY = true, nil, nil, nil, nil
        for _, h in ipairs(S.thralls) do h.follow, h.dash = true, nil end
    end
    S.waitBoss = nil
end

-- The clear's end: the screens after it move nothing, so they wait in place.
function Keystones.settle(state)
    local S = state.keystone
    if not S then return end
    Keystones.onClear(state)
    follow(state, 0, true)
end

-- A wave or a boss fight begins: they shoot off to attack, their time running
-- again. (None without the keystone, if it was given up between waves.) In a
-- boss fight they trail you on, their time stopped, until the boss can be
-- bitten (bossReady; the owner, 2026-12-08: its entrance had used 2-4 s of it).
function Keystones.launch(state)
    local S = state.keystone
    if not (S and S.following) then return end
    if not bossReady(state) then S.waitBoss = true; return end
    S.waitBoss = nil
    S.following, S.trail, S.restT, S.lastX, S.lastY = nil, nil, nil, nil, nil
    if tier(state, "thrall") <= 0 then S.thralls = {} end
    for _, h in ipairs(S.thralls) do h.follow, h.dash, h.cool = nil, T.thrall.dash.time, 0 end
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
