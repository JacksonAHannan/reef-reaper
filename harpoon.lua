-- Reef Reaper -- the Harpoon Eel's harpoon. Every dash ends by throwing it
-- straight on along the way the dash was aimed (game.lua calls
-- Harpoon.throw); this module shapes it. Pure Lua: no LOVE calls.
--
-- The design (the user, 2026-11-29): the harpoon homes a little in the base
-- kit; the Whaler milestone gives it an explosive tip for good
-- (milestones.lua, a "perk"); the spit items that fit it carry over (Seeker
-- Barbs, Caustic Burst, Arc Nerve, Brood Sacs, Rebound and Ghostwater:
-- items.lua orNeeds = "harpoon", with harpoon wording on the Eel's cards);
-- four items are its own (needs = "harpoon"): Reel Line, Twin Barbs, Pinning
-- Barb and Blood Line; and the Eel's first pick of a run always offers one
-- (creatures.lua firstPick, pool.lua guarantee).

local Items = require("items")

local Harpoon = {}

-- The tuning.
-- SPEED px/s; it hits for DAMAGE x stats.damage and runs on through PIERCE
-- more fish or boss parts (the balance pass: it gave the Eel reach on a
-- boss). SEEK: the base kit's homing, rad/s, on the nearest fish, else the
-- boss's nearest open part (Seeker Barbs turns harder, and wins).
Harpoon.T = {
    SPEED = 950, DAMAGE = 3, PIERCE = 2, SIZE = 15,
    SEEK = 2.0,
    -- The explosive tip (the Whaler milestone): a burst on every fish hit.
    tip = { radius = 60, share = 0.75 },
    -- Twin Barbs: harpoons a throw, the fan's step (rad), and extra pierce.
    twin = { n = { 2, 3, 3 }, step = 0.14, pierce = { 0, 0, 1 } },
    -- Reel Line: it turns back after range px (or at the water's edge, or
    -- when it would be spent) and swims home at speed, running through every
    -- fish on the way for back x its damage.
    reel = { range = { 380, 440, 500 }, back = { 0.5, 0.75, 1 }, speed = 1100, home = 24 },
    -- Pinning Barb: a fish it hits is pinned (paralysed) this long.
    pin = { time = { 0.6, 1.0, 1.4 } },
    -- Blood Line: a harpoon that kills this many fish gives a dash back.
    blood = { kills = { 3, 2, 1 } },
}

local api
function Harpoon.bind(t) api = t end

local function tier(state, id) return Items.tier(state.items, id) end

-- One harpoon from (x, y) along (dx, dy).
local function make(state, x, y, dx, dy, pierce)
    local T, s = Harpoon.T, Harpoon.T.SIZE
    local b = {
        x = x - s / 2, y = y - s / 2, w = s, h = s,
        owner = "player", look = "harpoon", harpoon = true,
        vx = dx * T.SPEED, vy = dy * T.SPEED,
        damage = state.stats.damage * T.DAMAGE * api.damageMul(state) * state.stats.harpoonDamage,
        pierce = pierce, hits = {},
    }
    -- The spit items that carry over (Seeker Barbs, Caustic Burst, ...).
    require("traits").decorateGlob(state, b)
    local m = b.mods or {}
    b.mods = m
    m.seek = math.max(m.seek or 0, T.SEEK * state.stats.harpoonSeek)   -- the base kit's homing
    m.tip = (state.perks and state.perks.harpoon_tip) or nil
    local reel = tier(state, "reel_line")
    if reel > 0 then m.reel = { tier = reel, out = 0 } end
    state.bullets[#state.bullets + 1] = b
    return b
end

-- Throw from the creature along the way its dash was aimed (Twin Barbs: a
-- fan of them).
function Harpoon.throw(state)
    local p = state.player
    local x, y = api.playerCenter(state)
    local dx, dy = p.dashAimX or 0, p.dashAimY or -1
    local T = Harpoon.T
    local twin = math.max(tier(state, "twin_barbs"), require("cardfx").harpoons(state) or 0)   -- (Spore Sacs, the Eel's)
    local n = twin > 0 and T.twin.n[twin] or 1
    local pierce = T.PIERCE + (twin > 0 and T.twin.pierce[twin] or 0) + state.stats.harpoonPierce
    local base = math.atan2(dy, dx)
    for k = 1, n do
        local a = base + (k - (n + 1) / 2) * T.twin.step
        make(state, x, y, math.cos(a), math.sin(a), pierce)
    end
    api.emit(state, "harpoon", x, y, { dirX = dx, dirY = dy, n = n })
end

-- Reel Line: turn the harpoon for home. It runs through everything on the
-- way back (but not the fish it is in now), for back x its damage.
local function turnBack(b, keep)
    local m = b.mods
    m.reel.back, m.seek = true, nil
    b.hits = keep and { [keep] = true } or {}
    b.pierce = math.huge
    local back = require("cards").live("reel_line") and require("cardfx").S.reel.back or Harpoon.T.reel.back
    b.damage = b.damage * back[m.reel.tier]
end

-- The shot pass would spend harpoon b on target: Reel Line turns it back
-- instead. Returns true when it was kept.
function Harpoon.keep(b, target)
    local m = b.harpoon and b.mods
    if m and m.reel and not m.reel.back then
        turnBack(b, target)
        return true
    end
    return false
end

-- Move a reeling harpoon one tick (traits.lua moveGlob). Outbound it only
-- counts its flight and turns at its range or the water's edge (returns
-- nil: the usual flight runs). Homebound it swims to the creature and is
-- gone on arrival (returns true or false).
function Harpoon.reel(state, b, dt)
    local m, R, W = b.mods, Harpoon.T.reel, state.world
    if not m.reel.back then
        local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
        m.reel.out = m.reel.out + speed * dt
        local nx, ny = b.x + b.vx * dt, b.y + b.vy * dt
        local leaving = ny < W.top or ny + b.h > W.bottom or nx < 0 or nx + b.w > W.w
        local range = m.reel.glob and math.huge or R.range[m.reel.tier]   -- (a glob turns only at the edge)
        if m.reel.out >= range or leaving then turnBack(b) else return nil end
    end
    local px, py = api.playerCenter(state)
    local cx, cy = b.x + b.w / 2, b.y + b.h / 2
    local dx, dy = px - cx, py - cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d <= R.home then return true end
    local step = math.min(d, R.speed * dt)
    b.vx, b.vy = dx / d * R.speed, dy / d * R.speed
    b.x, b.y = b.x + dx / d * step, b.y + dy / d * step
    local f = m.reel.drag                         -- Reel Line III: the fish it drags home
    if f and not f.dead then
        f.cx, f.cy = b.x + b.w / 2, b.y + b.h / 2
        f.x, f.y = f.cx - f.w / 2, f.cy - f.h / 2
    end
    return false
end

-- Harpoon b hit fish a (after its damage; traits.lua onGlobHit).
function Harpoon.onFishHit(state, b, a)
    local m, T = b.mods, Harpoon.T
    if m.tip then
        local prevSrc = state.dmgSrc
        state.dmgSrc = "harpoon"
        api.hurtAround(state, a.cx, a.cy, T.tip.radius, b.damage * T.tip.share, a)
        state.dmgSrc = prevSrc
        api.emit(state, "caustic", a.cx, a.cy, { radius = T.tip.radius })
    end
    local pin = tier(state, "pinning_barb")
    if pin > 0 and not a.dead and a.type ~= "mothership" then
        a.para = math.max(a.para or 0, T.pin.time[pin])
        api.emit(state, "paralyse", a.cx, a.cy, { enemy = a })
    end
    local blood = tier(state, "blood_line")
    if blood > 0 and a.dead then
        b.kills = (b.kills or 0) + 1
        if b.kills == T.blood.kills[blood] then require("traits").refundDash(state, a.cx, a.cy) end
    end
end

return Harpoon
