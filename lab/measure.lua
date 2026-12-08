-- Reef Reaper -- the scaling lab's measurement: a creature with a build,
-- attacking respawning target fish in the real game code (the owner,
-- 2026-11-30: "a tool for seeing dps curves vs enemy kills and hp ... more
-- objective tools for how we look at scaling of both creatures and enemies").
--
-- Deterministic, not bot play (the bot is for bugs only): a fixed seed, a
-- fixed script and fixed targets, so a change in the numbers is a change in
-- the game. The script, the same for every build:
--   * the spit fires on its own, auto-aimed (game.lua Game.autoAim);
--   * it holds its place just inside its dash's reach below the fish (the
--     Anglerfish closer, inside its aura: HOLD), so every dash connects;
--   * every DASH_EVERY s, with a dash to spend, it dashes at the nearest fish,
--     and otherwise swims back to its place;
--   * it uses the Jaw whenever it has a charge (the Moray's; the Eel's gorge);
--   * every HIT_EVERY s a shot cracks a layer of its chitin, and the last
--     layer is grown back, so the cards that fire on a crack (the Hide) count.
-- The targets, at a wave's health (the unit fish: a drone, juvenile to elder
-- by depth, +12% a wave; swarm.lua newEnemy):
--   duel   one fish in front; a new one arrives the tick after each kill
--   school a 4 x 4 block of fish (the formation's spacing), each place
--          refilled the tick after its kill
-- They do not move or shoot. The swarm's AI and reinforcements are switched
-- off for the measurement (Swarm.reinforce, Swarm.directSwarm), and the fish
-- are the lab's own.
-- Measured over T s after WARMUP s:
--   dps  the health the target fish lose a second, read off the fish (so a
--        dash bite that eats a fish whole counts its health: the game
--        credits no damage for it);
--   kps  kills a second;
--   by   the game's own damage credits a second, by source (state.run.damage,
--        overkill left out; a bite's kill is in dps, not here).

local M = {}

M.DT = 1 / 120
M.WARMUP, M.T = 2, 30
M.DASH_EVERY, M.HIT_EVERY = 1.2, 6
-- A dead fish's place refills on the next tick: the numbers measure how much
-- health a build strips, not how fast fish arrive (a 0.25 s wait capped a
-- strong build's school at about 50 kills a second, every creature alike).
M.RESPAWN = M.DT
M.HOLD, M.HOLD_AURA = 0.8, 0.7   -- its place: this share of its dash below the front fish (the aura's, for the Anglerfish)

local Game, Pool, StatBuffs, Cards, Waves, Swarm

function M.init()
    Game = require("game")
    Pool, StatBuffs, Cards = require("pool"), require("statbuffs"), require("cards")
    Waves, Swarm = require("waves"), require("swarm")
    -- The lab's fish are its own: no reinforcements, no dives or schools.
    -- (The real ones kept for the pace step's whole waves: lab/pace.lua.)
    M.REAL = M.REAL or { reinforce = Swarm.reinforce, directSwarm = Swarm.directSwarm }
    Swarm.reinforce = function() end
    Swarm.directSwarm = function() end
end

-- A unit fish's health at wave w (Swarm's newEnemy, without the zones'
-- older fish: those are on the enemy side of the report).
function M.fishHp(w, kind)
    local t = Game.ENEMY_TYPES[kind or "drone"]
    return t.hp * Game.FORM_HP[Waves.sector(w)] * Waves.hpScale(w)
end

local function quiet(g)
    g.diveTimer, g.fireTimer, g.snipeTimer = math.huge, math.huge, math.huge
    g.mineTimer, g.hookTimer, g.riftTimer = math.huge, math.huge, math.huge
    g.lobTimer, g.pulseTimer, g.beamTimer = math.huge, math.huge, math.huge
    g.ambushTimer, g.sweepTimer = math.huge, math.huge
    g.pilferTimer, g.broodTimer = math.huge, math.huge
    g.motherAt = nil
end

-- A build's boss trophies (W60: trophies.lua): build.trophies ({ "barb",
-- "stomach:deep", ... }), and LAB_TROPHIES (a comma list) for every build of
-- a step. Taken before the stats are worked out.
function M.giveTrophies(g, build)
    local list = {}
    for _, id in ipairs(build and build.trophies or {}) do list[#list + 1] = id end
    for id in tostring(os.getenv("LAB_TROPHIES") or ""):gmatch("[^,%s]+") do list[#list + 1] = id end
    if #list == 0 then return end
    local T = require("trophies")
    for _, id in ipairs(list) do
        assert(T.take(g, "trophy:" .. id), "no trophy " .. id)
    end
end

-- A run at wave w with build: { cards = { { id, tier, variant } ... },
-- buffs = { [kind] = n }, trophies }. Cards a creature cannot use are left out.
function M.start(creature, w, build, seed)
    local g = Game.new({ seed = seed or 7 })
    g:setCreature(creature)
    g:keypressed("return")
    g.wave = w
    for _, c in ipairs(build.cards or {}) do
        local id, tier, variant = c[1], c[2] or 1, c[3]
        if Cards.DEFS[id] and Cards.forCreature(id, creature) then
            Pool.take(g, id)
            for _ = 2, tier do Pool.upgrade(g, id) end
            if variant then g.variants[id] = variant end
        end
    end
    for kind, n in pairs(build.buffs or {}) do
        for _ = 1, n do StatBuffs.take(g, kind, Waves.sector(w)) end
    end
    M.giveTrophies(g, build)
    Game.applyUpgrades(g)
    g.hp, g.chitin = g.stats.hpMax, g.stats.chitinMax
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.budgetLeft = 1                       -- (the wave never clears)
    g.mode = "playing"
    quiet(g)
    return g
end

local function newFish(g, x, y, hp)
    local t = Game.ENEMY_TYPES.drone
    local a = { type = "drone", hp = hp, maxHp = hp, w = t.w, h = t.h, state = "cruise", vx = 0, vy = 0,
        cx = x, cy = y, form = Waves.sector(g.wave) }
    a.x, a.y = x - a.w / 2, y - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

-- The places the targets hold.
local function places(g, kind)
    local W = g.world
    if kind == "duel" then return { { W.w / 2, W.top + 190 } } end
    local out = {}
    for r = 0, 3 do
        for c = 0, 3 do
            out[#out + 1] = { W.w / 2 + (c - 1.5) * 54, W.top + 130 + r * 44 }
        end
    end
    return out
end

local function sumDamage(d)
    local s = 0
    for _, v in pairs(d or {}) do s = s + v end
    return s
end

-- Run one measurement. Returns { dps, kps, by = { [src] = dps } }.
function M.measure(creature, w, build, kind, seed)
    local g = M.start(creature, w, build, seed)
    local hp = M.fishHp(w)
    local P = places(g, kind)
    local held, wait = {}, {}
    local p = g.player
    local front = 0
    for _, pos in ipairs(P) do front = math.max(front, pos[2]) end
    local hold = M.HOLD * g.stats.dashDistance
    if creature == "anglerfish" then hold = math.min(hold, M.HOLD_AURA * Game.AURA.RADIUS) end
    local homeX, homeY = g.world.w / 2, front + hold
    p.x, p.y = homeX - p.w / 2, homeY - p.h / 2
    local t, dashT, hitT, lost = 0, 0, M.HIT_EVERY, 0
    local kills0, dmg0, by0
    local total = M.WARMUP + M.T
    while t < total do
        -- Keep the places filled.
        for i, pos in ipairs(P) do
            local a = held[i]
            if a and (a.dead or a.hp <= 0) then held[i], a = nil, nil end
            if a then
                local alive = false
                for _, o in ipairs(g.aliens) do if o == a then alive = true; break end end
                if not alive then held[i] = nil end
            end
            if not held[i] then
                wait[i] = (wait[i] or M.RESPAWN) - M.DT
                if wait[i] <= 0 then held[i], wait[i] = newFish(g, pos[1], pos[2], hp), nil end
            end
        end
        -- The script.
        local input = {}
        local cx, cy = p.x + p.w / 2, p.y + p.h / 2
        local target, best = nil, math.huge
        for _, a in ipairs(g.aliens) do
            if not a.dead and a.hp > 0 then
                local d = (a.cx - cx) ^ 2 + (a.cy - cy) ^ 2
                if d < best then target, best = a, d end
            end
        end
        dashT = dashT - M.DT
        if target and dashT <= 0 and (g.dashCharges or 0) >= 1 then
            local dx, dy = target.cx - cx, target.cy - cy
            local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
            input.moveX, input.moveY, input.dash = dx / d, dy / d, true
            dashT = M.DASH_EVERY
        elseif (p.dashTimer or 0) <= 0 then
            local dx, dy = homeX - cx, homeY - cy
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 6 then input.moveX, input.moveY = dx / d, dy / d end
        end
        if (g.bombCharges or 0) >= 1 and target then input.bomb = true end
        -- A crack every HIT_EVERY s; untouchable otherwise.
        hitT = hitT - M.DT
        if hitT <= 0 then
            hitT = M.HIT_EVERY
            p.invulnerable, p.dashSafe = 0, 0
            g.bullets[#g.bullets + 1] = { x = cx - 6, y = cy - 6, w = 12, h = 12, owner = "alien",
                kind = "pellet", vx = 0, vy = 0 }
        else
            p.invulnerable = math.max(p.invulnerable or 0, 0.05)
        end
        if (g.hp or 0) < g.stats.hpMax then g.hp = g.stats.hpMax end
        if g.mode == "rescue" then g.mode, g.hp = "playing", g.stats.hpMax end
        local before = {}
        for i = 1, #P do
            local a = held[i]
            if a then before[a] = math.max(0, a.hp) end
        end
        g:update(M.DT, input)
        if kills0 then
            local present = {}
            for _, a in ipairs(g.aliens) do present[a] = true end
            for a, hp0 in pairs(before) do
                local now = (present[a] and not a.dead) and math.max(0, a.hp) or 0
                lost = lost + (hp0 - now)
            end
        end
        if g.mode ~= "playing" then g.mode = "playing" end
        quiet(g)
        t = t + M.DT
        if not kills0 and t >= M.WARMUP then
            kills0, dmg0 = g.run.kills or 0, sumDamage(g.run.damage)
            by0 = {}
            for k, v in pairs(g.run.damage or {}) do by0[k] = v end
        end
    end
    local by = {}
    for k, v in pairs(g.run.damage or {}) do
        local d = (v - (by0[k] or 0)) / M.T
        if d > 1e-9 then by[k] = d end
    end
    return { dps = lost / M.T, credited = (sumDamage(g.run.damage) - dmg0) / M.T,
        kps = ((g.run.kills or 0) - kills0) / M.T, by = by, hp = hp }
end

return M
