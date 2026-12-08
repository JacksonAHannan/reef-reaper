-- Reef Reaper -- Ink: clouds and cover (the owner's rework, 2026-12-04:
-- research/ink-rework.md, local). Ink was only a mark that turned an inked
-- fish's shots on its school, and a build that could reach the shooters
-- killed them before they fired. Ink is now on a fish (inked: marks.lua) or
-- in the water (a cloud: here), and two rules hold for both:
--   take   an enemy shot that starts in ink (an inked fish's: crossfire) or
--          crosses one of your clouds becomes yours: it flies on at the
--          nearest fish, or the boss's nearest open part, as your plain glob.
--          At most TAKE.rate a second across all ink; a cloud wipes the rest.
--   hide   fish can't see through ink: an inked fish has lost you (its dives
--          go where you were as it was inked), and while you are in a cloud
--          every fish has: aimed shots and dives go where they last saw you,
--          until SEEN s after you leave it. A boss's aimed shots too; its
--          lunges, sweeps and grabs still find you.
-- The ranks (families.lua): 2 Spilled Ink, an inked fish that dies spills a
-- cloud; 4 Cover, each dash begins in a cloud, and your first hit after
-- leaving one deals COVER.mul; 6 Black Tide, shots your ink takes ink what
-- they hit. Pure Lua: no LOVE calls; game.lua binds its helpers (Ink.bind),
-- calls Ink.update each tick (the meat phase too: no frozen effects) and
-- main.lua draws state.inkClouds.
local Ink = {}

-- (All estimates, for the owner's playtest.) Radii in px at world scale 1.
Ink.TAKE = { rate = 6, reach = 600, ink = 2 }      -- shots a second; px a taken shot seeks; Black Tide's ink (s)
Ink.SEEN = 0.3                                     -- s after you leave a cloud until fish see you again
Ink.AIM_NEAR = 100                                 -- px: a shot aimed within this of you was aimed at you
Ink.BOSS_AIM = 0.35                                -- radians: a boss shot this close to your bearing was aimed at you
Ink.SPILL = { r = 40, life = 3 }                   -- Spilled Ink (Ink 2): an 80 px cloud
Ink.COVER = { r = 45, life = 2, mul = 1.5 }        -- Cover (Ink 4): a 90 px cloud at each dash's start; +50%
Ink.PANIC = { fan = math.rad(15), bolt = 1.5 }     -- Sepia Spit III: a bonehelm's fan; a lanternmaw's bolt's speed
Ink.GLAND = { r = { 60, 85, 85 }, life = 2 }       -- Ink Gland: a cloud 120 px across (170 from II) at each dash's ends

local B = {}
function Ink.bind(t) for k, v in pairs(t) do B[k] = v end end

local function rank(state, n) return require("traits").rank(state, "INK", n) end
local function scale(state) return (state.world and state.world.scale) or 1 end

-- A cloud of your ink at (x, y): r px (x the world scale), life s. ink: the
-- fish inside it are inked that long as it forms.
function Ink.cloud(state, x, y, r, life, ink)
    local clouds = state.inkClouds or {}
    state.inkClouds = clouds
    local k = scale(state)
    clouds[#clouds + 1] = { x = x, y = y, r = r * k, t = 0, life = life }
    if ink then
        local Marks, r2 = require("marks"), (r * k) ^ 2
        for _, a in ipairs(state.aliens or {}) do
            if not a.dead and (a.cx - x) ^ 2 + (a.cy - y) ^ 2 <= r2 then Marks.ink(state, a, ink) end
        end
    end
    if B.emit then B.emit(state, "ink", x, y, { radius = r * k, cloud = true }) end
    return clouds[#clouds]
end

-- Whether (x, y) is inside one of your clouds.
function Ink.inCloud(state, x, y)
    for _, c in ipairs(state.inkClouds or {}) do
        if (x - c.x) ^ 2 + (y - c.y) ^ 2 <= c.r * c.r then return true end
    end
    return false
end

-- The take: a glob of yours from (x, y) at the nearest fish (skip: a fish
-- to leave out, the one that fired it) or the boss's nearest open part, as
-- your plain shot, if the budget allows. opts.speed: x the glob's speed;
-- opts.pierce: fish it passes through; opts.ang: radians off the line. The
-- glob, or nil (no target, or over the budget: the shot is lost).
function Ink.shotAt(state, x, y, skip, opts)
    opts = opts or {}
    local T = Ink.TAKE
    local now = (state.run and state.run.time) or 0
    local cf = state.inkTake
    if not cf or now < cf.at then cf = { budget = T.rate, at = now }; state.inkTake = cf end   -- (a new run's clock)
    cf.budget = math.min(T.rate, cf.budget + (now - cf.at) * T.rate)
    cf.at = now
    if cf.budget < 1 then return nil end
    local tx, ty
    local a = B.nearestFish(state, x, y, T.reach, skip and { [skip] = true } or nil)
    if a then tx, ty = a.cx, a.cy end
    local bx, by = B.bossAim(state, x, y)
    if bx and (not tx or (bx - x) ^ 2 + (by - y) ^ 2 < (tx - x) ^ 2 + (ty - y) ^ 2) then tx, ty = bx, by end
    if not tx then return nil end
    local d = math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2)
    if d < 1 then return nil end
    cf.budget = cf.budget - 1
    local ang = math.atan2(ty - y, tx - x) + (opts.ang or 0)
    local speed = (state.stats.bulletSpeed or 640) * (opts.speed or 1)
    local b = B.addGlob(state, x, y, math.cos(ang) * speed, math.sin(ang) * speed)
    b.src, b.crossfire = "crossfire", true
    b.hits = skip and { [skip] = true } or {}         -- (it leaves the fish that fired it)
    if opts.pierce then b.pierce = opts.pierce end
    if rank(state, 6) then b.inkOnHit = T.ink end    -- Black Tide (Ink 6)
    if require("crestfx").banner(state, "INK", 6) then b.inkSplash = require("crestfx").B.inkSplash end   -- (the Ink Banner)
    B.emit(state, "crossfire", x, y, { to = a })
    return b
end

-- Take the enemy shots within r of (x, y) (the cards that took over from
-- wiping). How many were taken (those past the budget are wiped). Not inside
-- the shot pass: cardfx2.lua's wipeLater defers it a tick.
function Ink.takeShots(state, x, y, r)
    local bullets, r2, at = state.bullets, r * r, {}
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        if b.owner == "alien" then
            local bx, by = b.x + b.w / 2, b.y + b.h / 2
            if (bx - x) ^ 2 + (by - y) ^ 2 <= r2 then
                table.remove(bullets, i)
                at[#at + 1] = { bx, by }
            end
        end
    end
    for _, p in ipairs(at) do Ink.shotAt(state, p[1], p[2]) end
    return #at
end

-- A fish you inked fires at once, its own attack, on its school (Sepia Spit
-- III): a bonehelm's fan of 3, a lanternmaw's fast bolt through 2, any other
-- fish one shot.
function Ink.panic(state, a)
    if a.dead then return end
    if a.type == "plated" then
        for _, off in ipairs({ -Ink.PANIC.fan, 0, Ink.PANIC.fan }) do Ink.shotAt(state, a.cx, a.cy, a, { ang = off }) end
    elseif a.type == "sniper" then
        Ink.shotAt(state, a.cx, a.cy, a, { speed = Ink.PANIC.bolt, pierce = 1 })
    else
        Ink.shotAt(state, a.cx, a.cy, a)
    end
end

-- Where fish think you are: the point they last saw you, or nil when they see you.
function Ink.seenAt(state)
    local h = state.inkHide
    if h then return h.x, h.y end
    return nil
end

-- A fish's aimed shot at (tx, ty): aimed at you while you're hidden, it goes
-- where you were last seen instead (keeping its lead).
function Ink.aimAt(state, tx, ty)
    local h = state.inkHide
    if not (h and tx) then return tx, ty end
    local px, py = B.playerCenter(state)
    if (tx - px) ^ 2 + (ty - py) ^ 2 > Ink.AIM_NEAR ^ 2 then return tx, ty end
    return h.x + (tx - px), h.y + (ty - py)
end

-- A boss's shot from (x, y) at angle ang: aimed at you while you're hidden,
-- it turns as far as where you were last seen lies off you.
function Ink.bossAng(state, x, y, ang)
    local h = state.inkHide
    if not h then return ang end
    local px, py = B.playerCenter(state)
    local toYou = math.atan2(py - y, px - x)
    local off = (ang - toYou + math.pi) % (2 * math.pi) - math.pi
    if math.abs(off) > Ink.BOSS_AIM then return ang end
    return math.atan2(h.y - y, h.x - x) + off
end

-- Cover (Ink 4): your first hit after leaving a cloud deals COVER.mul (the
-- Ink Banner: more); it is spent by that hit. 1 otherwise.
function Ink.coverMul(state)
    if not state.inkCover then return 1 end
    state.inkCover = nil
    return require("crestfx").num(state, "INK", 4, "coverMul", Ink.COVER.mul)
end

-- A dash began at (x, y): Cover's cloud (Ink 4).
function Ink.onDash(state, x, y)
    if rank(state, 4) then Ink.cloud(state, x, y, Ink.COVER.r, Ink.COVER.life) end
end

-- An inked fish died at (x, y): Spilled Ink's cloud (Ink 2; the Ink Banner
-- spills a bigger, longer one).
function Ink.onInkedDeath(state, x, y)
    if not rank(state, 2) then return end
    local m = require("crestfx").num(state, "INK", 2, "spillMul", 1)
    Ink.cloud(state, x, y, Ink.SPILL.r * m, Ink.SPILL.life * m)
end

-- The clear's end (W67): no cloud stands behind the picks.
function Ink.settle(state)
    state.inkClouds, state.inkHide = {}, nil
end

-- Each tick (waves, boss fights and the meat phase): clouds fade, take the
-- enemy shots inside them, and hide you while you're in one.
function Ink.update(state, dt)
    local clouds = state.inkClouds
    if clouds then
        for i = #clouds, 1, -1 do
            local c = clouds[i]
            c.t = c.t + dt
            if c.t >= c.life then table.remove(clouds, i) end
        end
        if #clouds > 0 then
            local bullets, at = state.bullets, {}
            for i = #bullets, 1, -1 do
                local b = bullets[i]
                if b.owner == "alien" then
                    local bx, by = b.x + b.w / 2, b.y + b.h / 2
                    if Ink.inCloud(state, bx, by) then
                        table.remove(bullets, i)
                        at[#at + 1] = { bx, by }
                    end
                end
            end
            for _, p in ipairs(at) do Ink.shotAt(state, p[1], p[2]) end
        end
    end
    -- Hidden: where you went in is where they last saw you.
    local px, py = B.playerCenter(state)
    local h = state.inkHide
    if state.player and Ink.inCloud(state, px, py) then
        if not h then
            h = { x = px, y = py }
            state.inkHide = h
            B.emit(state, "inkhide", px, py)
        end
        h.inside, h.out = true, 0
    elseif h then
        if h.inside then
            h.inside = false
            if rank(state, 4) then state.inkCover = true end     -- Cover: the ambush
        end
        h.out = (h.out or 0) + dt
        if h.out >= Ink.SEEN then state.inkHide = nil end
    end
end

return Ink
