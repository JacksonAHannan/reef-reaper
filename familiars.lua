-- Reef Reaper -- familiars: the small allies some items bring (Phase 2,
-- research/items-design.md). Pure Lua: no LOVE calls.
--
-- state.familiars holds each held familiar's state, for main.lua to draw:
--   remora  { x, y, t, aim }       clings to you; spits a glob at the nearest
--                                  fish every Items.REMORA_EVERY s
--   pilot   { x, y, t }            swims ahead of you; blocks one enemy shot
--                                  every Items.PILOT_EVERY s (t > 0: resting)
--   bait    { angle, fish = {{x, y}} } little fish circling you; each nips
--                                  the fish it touches
--   shrimp  { x, y }               fetches the meat around you
-- Familiars.update runs once a tick, outside every loop over fish or shots
-- (game.lua stepWorld), so what it kills or removes cannot upset one.

local Items = require("items")

local Familiars = {}
local api

-- game.lua's helpers (through Traits.bind).
function Familiars.bind(t)
    api = t
end

local function tier(state, id) return Items.tier(state.items, id) end

local function remora(state, f, t, px, py, dt)
    local r = f.remora or { x = px, y = py, t = 0, aim = -math.pi / 2 }
    f.remora = r
    r.x, r.y = px - 20, py + 6
    r.t = r.t - dt
    if r.t > 0 then return end
    local target = api.nearestFish(state, r.x, r.y, 640)
    if not target then
        r.t = 0.2
        return
    end
    r.t = Items.REMORA_EVERY[t]
    local dx, dy = target.cx - r.x, target.cy - r.y
    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
    local speed = state.stats.bulletSpeed
    local g = api.addGlob(state, r.x, r.y - 6, dx / d * speed, dy / d * speed, "spread", Items.REMORA_DAMAGE)
    g.src = "remora"
    if g.mods then g.mods.eggs = nil end          -- its globs aim at fish, not the top
    if t >= 3 and require("cards").live("remora") then g.corrode = require("cardfx").G.remora.corrode end
    r.aim = math.atan2(dy, dx)
    api.emit(state, "remora", r.x, r.y)
end

local function pilot(state, f, t, px, py, dt)
    local pf = f.pilot or { x = px, y = py - 78, t = 0 }
    f.pilot = pf
    local k = math.min(1, dt * 6)
    pf.x, pf.y = pf.x + (px - pf.x) * k, pf.y + (py - 78 - pf.y) * k
    pf.t = math.max(0, pf.t - dt)
    if pf.t > 0 then return end
    local bullets, reach = state.bullets, Items.PILOT_REACH
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        if b.owner == "alien" then
            local dx, dy = b.x + b.w / 2 - pf.x, b.y + b.h / 2 - pf.y
            if dx * dx + dy * dy <= reach * reach then
                table.remove(bullets, i)
                pf.t = Items.PILOT_EVERY[t]
                if require("cards").live("pilot_fish") then api.addShell(state, pf.x, pf.y) end   -- swallowed: a shell
                api.emit(state, "pilotblock", pf.x, pf.y)
                return
            end
        end
    end
end

local function bait(state, f, t, px, py, dt)
    local bb = f.bait or { angle = 0, fish = {} }
    f.bait = bb
    bb.angle = bb.angle + Items.BAIT_SPIN * dt
    local n = Items.BAIT_FISH[t]
    for k = 1, n do
        local a = bb.angle + 2 * math.pi * (k - 1) / n
        local fish = bb.fish[k] or {}
        fish.x, fish.y = px + math.cos(a) * Items.BAIT_ORBIT, py + math.sin(a) * Items.BAIT_ORBIT
        fish.heading = a + math.pi / 2
        bb.fish[k] = fish
    end
    for k = #bb.fish, n + 1, -1 do bb.fish[k] = nil end
    -- Bait Ball III (the new card): each darts out to nip a fish within 120
    -- px of you, then returns to its circle.
    if t >= 3 and require("cards").live("bait_ball") then
        local B = require("cardfx").G.bait
        for _, fish in ipairs(bb.fish) do
            fish.wait = (fish.wait or 0) - dt
            if fish.dart then
                fish.dart.t = fish.dart.t + dt
                local u = math.min(1, fish.dart.t / B.time)
                local s = math.sin(math.pi * u)
                fish.x, fish.y = fish.x + (fish.dart.x - fish.x) * s, fish.y + (fish.dart.y - fish.y) * s
                if u >= 1 then fish.dart, fish.wait = nil, B.every end
            elseif fish.wait <= 0 then
                local o = api.nearestFish(state, px, py, B.reach)
                if o then fish.dart = { x = o.cx, y = o.cy, t = 0 } end
            end
        end
    end
    local aliens = state.aliens
    local damage = Items.BAIT_DAMAGE[t] * state.stats.damage * Items.power(state, "bait_ball")
    for i = #aliens, 1, -1 do
        local a = aliens[i]
        if a and api.isSolid(a) and not a.dead and state.waveTime >= (a.baitAt or -1) then
            local reach = Items.BAIT_HIT + math.max(a.w, a.h) / 2
            for _, fish in ipairs(bb.fish) do
                local dx, dy = a.cx - fish.x, a.cy - fish.y
                if dx * dx + dy * dy <= reach * reach then
                    a.baitAt = state.waveTime + Items.BAIT_REBITE
                    api.emit(state, "baitnip", a.cx, a.cy)
                    local prevSrc = state.dmgSrc
                    state.dmgSrc = "bait_ball"
                    api.damageAt(state, i, damage)
                    state.dmgSrc = prevSrc
                    break
                end
            end
        end
    end
end

local function shrimp(state, f, t, px, py, dt)
    local s = f.shrimp or { x = px, y = py }
    f.shrimp = s
    local best, bi, bestD = nil, nil, Items.SHRIMP_RANGE * Items.SHRIMP_RANGE
    for i, k in ipairs(state.pickups) do
        if k.kind == "meat" then
            local dx, dy = k.cx - px, k.cy - py
            local d = dx * dx + dy * dy
            if d < bestD then best, bi, bestD = k, i, d end
        end
    end
    local tx, ty = px + 26, py + 12
    if best then tx, ty = best.cx, best.cy end
    local dx, dy = tx - s.x, ty - s.y
    local d = math.sqrt(dx * dx + dy * dy)
    local step = Items.SHRIMP_SPEED[t] * dt
    if d > step then
        s.x, s.y = s.x + dx / d * step, s.y + dy / d * step
        s.heading = math.atan2(dy, dx) + math.pi / 2
    else
        s.x, s.y = tx, ty
    end
    if best and d <= 14 then api.eatPickup(state, bi) end
end

-- One tick of every familiar the run holds.
function Familiars.update(state, dt)
    local f = state.familiars
    if not f then
        f = {}
        state.familiars = f
    end
    local px, py = api.playerCenter(state)
    local list = { remora = remora, pilot_fish = pilot, bait_ball = bait, cleaner_shrimp = shrimp }
    local key = { remora = "remora", pilot_fish = "pilot", bait_ball = "bait", cleaner_shrimp = "shrimp" }
    for id, fn in pairs(list) do
        local t = tier(state, id)
        if t > 0 then fn(state, f, t, px, py, dt) else f[key[id]] = nil end
    end
end

return Familiars
