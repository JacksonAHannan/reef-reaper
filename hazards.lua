-- Reef Reaper -- the water's hazards (the content pass, 2026-11-29; designs:
-- research/enemy-design.md 2.3, 2.5 and 2.6). Pure Lua: no LOVE calls.
-- game.lua binds its helpers (Hazards.bind) and calls Hazards.update each
-- tick of a wave; main.lua draws state.clouds, the riftworms' telegraphs and
-- state.shadow.
--
--   clouds    a Venomous elite dies in a venom cloud: it stings the creature
--             once it has armed (ARM s, so a bite that kills one has time to
--             swim clear). An Ink elite leaves ink when hit and when it dies:
--             the ink swallows the creature's globs. Neither outlives LIFE s.
--   riftworms from wave 10 (spec.rift: mean s between them), a Riftworm
--             telegraphs a lane up from the seabed at the creature's x, then
--             strikes up it, then lies exposed (a fish: swarm.lua's rift
--             states). At most RIFT_LIVE at once.
--   shadow    waves 11-12 (spec.shadow: s into the wave): a leviathan's
--             shadow crosses the far water. On wave 12 (spec.gape) it then
--             turns and gapes: after GAPE_TELL s everything outside one safe
--             lane, the creature and the school alike, is struck. The fish it
--             takes drop their meat.

local Hazards = {}
local Attackers = require("attackers")      -- the new attackers' sacs, rings and beams tick with the hazards
local Clarity = require("clarity")          -- the creature's hurt box

Hazards.CLOUD = {
    venom = { r = 56, life = 2.2, arm = 0.45 },
    ink   = { r = 54, life = 3.0 },
}
Hazards.INK_EVERY = 1.2              -- s between an Ink elite's clouds when hit
Hazards.RIFT_TELL, Hazards.RIFT_STRIKE, Hazards.RIFT_EXPOSED = 1.0, 0.3, 1.0
Hazards.RIFT_LIVE = 2
Hazards.SHADOW_TIME = 7               -- s the shadow takes to cross
Hazards.GAPE_TELL, Hazards.GAPE_GAP = 1.5, 170   -- s of warning; the safe lane's width (px, x world scale)

-- From game.lua (Hazards.bind).
local emit, playerCenter, hurtPlayer, killAlien, newEnemy, place

function Hazards.bind(t)
    emit, playerCenter, hurtPlayer = t.emit, t.playerCenter, t.hurtPlayer
    killAlien, newEnemy, place = t.killAlien, t.newEnemy, t.place
    Attackers.bind({ hurtPlayer = t.hurtPlayer, hurtFish = t.hurtFish, spawnPickup = t.spawnPickup })
end

-- A cloud of kind at (x, y).
function Hazards.cloud(state, kind, x, y)
    local C = Hazards.CLOUD[kind]
    local k = state.world.scale
    state.clouds = state.clouds or {}
    state.clouds[#state.clouds + 1] = { kind = kind, x = x, y = y, r = C.r * k, t = 0, life = C.life, arm = C.arm }
    emit(state, "cloud", x, y, { kind = kind })
end

-- The creature can be hurt now (not mid-dash grace, nor just hit).
local function vulnerable(state)
    local p = state.player
    return p.invulnerable <= 0 and (p.dashSafe or 0) <= 0
end

local function updateClouds(state, dt)
    local clouds = state.clouds
    if not clouds or #clouds == 0 then return end
    local px, py = playerCenter(state)
    local pr = Clarity.hurtRadius(state)
    local bullets = state.bullets
    for i = #clouds, 1, -1 do
        local c = clouds[i]
        c.t = c.t + dt
        if c.t >= c.life then
            table.remove(clouds, i)
        elseif c.kind == "venom" then
            if c.t >= c.arm and vulnerable(state) then
                local dx, dy = px - c.x, py - c.y
                if dx * dx + dy * dy < (c.r + pr) ^ 2 then
                    hurtPlayer(state, { kind = "cloud", who = "venom" })
                end
            end
        elseif c.kind == "ink" then
            -- The creature's globs that swim into it are swallowed.
            for j = #bullets, 1, -1 do
                local b = bullets[j]
                if b.owner == "player" then
                    local dx, dy = b.x + b.w / 2 - c.x, b.y + b.h / 2 - c.y
                    if dx * dx + dy * dy < c.r * c.r then table.remove(bullets, j) end
                end
            end
        end
    end
end

-- Riftworms: a lane at the creature's x, at most RIFT_LIVE at once.
local function updateRifts(state, dt)
    local spec = state.spec
    -- Not in a boss fight (it keeps the last wave's spec): Riftworms there
    -- drew the spit's aim off the Tidemother for a fifth of the fight.
    if not spec.rift or state.boss then return end
    state.riftTimer = (state.riftTimer or 3) - dt
    if state.riftTimer > 0 then return end
    state.riftTimer = spec.rift * (0.7 + 0.6 * state.rng:random())
    local live = 0
    for _, a in ipairs(state.aliens) do
        if a.type == "riftworm" then live = live + 1 end
    end
    if live >= Hazards.RIFT_LIVE then return end
    local W = state.world
    local px = playerCenter(state)
    local e = newEnemy(state, "riftworm", nil)
    e.state, e.riftT = "rifttell", Hazards.RIFT_TELL
    e.cx = math.max(W.left + 30, math.min(W.right - 30, px))
    e.fullH = e.h                                -- its whole strike (fish keep their size)
    e.h = e.fullH * 0.3
    e.cy = W.bottom - e.h / 2
    place(e)
    emit(state, "rifttell", e.cx, W.bottom, { w = e.w })
end

-- The giant shadow, and on wave 12 its gape.
local function updateShadow(state, dt)
    local spec = state.spec
    if spec.shadow and not state.shadowDone and state.waveTime >= spec.shadow then
        state.shadowDone = true
        state.shadow = { t = 0, dur = Hazards.SHADOW_TIME, dir = (state.rng:random() < 0.5) and 1 or -1 }
        emit(state, "shadow", state.world.w / 2, state.world.h / 2)
    end
    local S = state.shadow
    if not S then return end
    S.t = S.t + dt
    if not S.gape then
        if S.t >= S.dur then
            if spec.gape then
                -- It turns on the creature: the safe lane opens to one side
                -- of it, so it has to move, and always can.
                local W = state.world
                local px = playerCenter(state)
                local side = (px < W.w / 2) and 1 or -1
                local half = Hazards.GAPE_GAP * W.scale / 2
                S.gape = { stage = "tell", t = 0, half = half,
                    x = math.max(W.left + half, math.min(W.right - half, px + side * 140 * W.scale)) }
                emit(state, "gapetell", S.gape.x, W.h / 2)
            else
                state.shadow = nil
            end
        end
        return
    end
    local G = S.gape
    G.t = G.t + dt
    if G.stage == "tell" and G.t >= Hazards.GAPE_TELL then
        G.stage, G.t = "snap", 0
        -- The jaws close on everything outside the lane.
        local px = playerCenter(state)
        if math.abs(px - G.x) > G.half - Clarity.hurtSize(state) / 2 and vulnerable(state) then
            hurtPlayer(state, { kind = "gape" })
        end
        local aliens = state.aliens
        state.liceKill = true                     -- its kills carry no chain
        for i = #aliens, 1, -1 do
            local a = aliens[i]
            if a and a.state ~= "queued" and a.state ~= "warping" and a.type ~= "riftworm"
               and math.abs(a.cx - G.x) > G.half then
                killAlien(state, i)
            end
        end
        state.liceKill = nil
        emit(state, "gape", G.x, state.world.h / 2, { half = G.half })
    elseif G.stage == "snap" and G.t >= 0.8 then
        state.shadow = nil
    end
end

function Hazards.update(state, dt)
    updateClouds(state, dt)
    updateRifts(state, dt)
    updateShadow(state, dt)
    Attackers.update(state, dt)
end

-- Between waves (the meat collection): the clouds fade on, harmless, and a
-- crossing shadow finishes its crossing; a gape not yet struck is called off
-- (memory: no effect freezes in the clear; tests/test_clear.lua).
function Hazards.settle(state, dt)
    local clouds = state.clouds
    if clouds then
        for i = #clouds, 1, -1 do
            local c = clouds[i]
            c.t = c.t + dt
            if c.t >= c.life then table.remove(clouds, i) end
        end
    end
    local S = state.shadow
    if S then
        S.t = S.t + dt
        if S.gape or S.t >= S.dur then state.shadow = nil end
    end
    Attackers.settle(state, dt)
end

-- The clear's end (game.lua Game.emptyWater; W67): what is still fading goes
-- before the picks. Not Hazards.reset: a boss fight keeps the wave's spec,
-- and a reset would start its shadow over.
function Hazards.dismiss(state)
    state.clouds, state.shadow = {}, nil
    Attackers.dismiss(state)
end

-- A wave starts clear of the last one's hazards.
function Hazards.reset(state)
    state.clouds, state.shadow, state.shadowDone, state.riftTimer = {}, nil, false, nil
    Attackers.reset(state)
end

return Hazards
