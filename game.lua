-- Reef Reaper -- simulation core.
-- Pure Lua 5.1 / LuaJIT compatible: no LOVE calls, no external dependencies.
-- Hitboxes (x, y, w, h) are top-left based; enemies and pickups also keep a
-- centre (cx, cy). Time is seconds.
--
-- Usage:
--   local Game = require("game")
--   local g = Game.new()          -- or Game.new({ seed = 42 }) for a reproducible session
--   g:keypressed("return")        -- title -> playing
--   g:update(1/120, { moveX = -1, moveY = 0, dash = false, bomb = false })
--   for _, e in ipairs(g.events) do ... end
--
-- Input: moveX and moveY are in [-1, 1]. dash and bomb are true only on the
-- tick their key was pressed. Guns fire automatically while playing.
--
-- Health: no lives. A hit removes one shield layer; a hit with no layers left
-- is fatal unless a charged Bomb is pressed during the rescue window.
--
-- Enemies fly in formation (waves.lua, flight.lua): they enter along curved
-- paths or warp in, hold a swaying, breathing formation, and peel off to
-- dive. Reinforcement flights refill empty slots until the wave's budget is
-- spent; the wave ends when every enemy is gone.
--
-- Run loop: after each cleared wave the ship has a moment to catch scrap
-- ("waveclear"), then the world holds still for the draft ("draft"): take 1
-- of 3 upgrade cards (draftPick), pay scrap to reroll them (draftReroll) or
-- buy a shield layer (draftBuyShield), or skip for scrap (draftSkip). Taking
-- or skipping starts the next wave. Clearing wave LAST_WAVE wins the run
-- ("victory"). Upgrades stack and evolve (upgrades.lua); stats and the shot
-- pattern are rebuilt from the stacks after every pick.

local RNG = require("rng")
local Stats = require("stats")
local Waves = require("waves")
local Flight = require("flight")
local Upgrades = require("upgrades")

local Game = {}
Game.WIDTH = 960
Game.HEIGHT = 720

-- ---------------------------------------------------------------------------
-- Layout and tuning
-- ---------------------------------------------------------------------------
local HUD_H = 64
local ARENA_LEFT = 48
local ARENA_RIGHT = Game.WIDTH - 48
local ARENA_TOP = HUD_H
local ARENA_BOTTOM = Game.HEIGHT

-- The player's hitbox is the Interceptor's 5x8 art-pixel core at 3x; the
-- sprite is drawn around it and is much larger.
local PLAYER_W = 15
local PLAYER_H = 24
local PLAYER_SPAWN_Y = 620
-- The player flies freely inside this band (limits for the hitbox edges).
local ZONE_TOP = 400
local ZONE_BOTTOM = 656

-- Player glob hitboxes by look: the shot_* art hitboxes at 3x.
local GLOB_SIZE = { basic = { 9, 18 }, heavy = { 15, 21 }, pierce = { 9, 24 }, spread = { 9, 9 } }
local RING_SPEED = 0.75                          -- Spore Storm rings, share of bulletSpeed
local PELLET_W, PELLET_H = 9, 9                  -- enemy_pellet hitbox at 3x
local PELLET_SPEED = 300
local BOLT_SPEED = 540                           -- sniper bolts

-- The dash (research/dash-feel.md): full speed on the press, easing out to
-- DASH_EXIT_SPEED at the end, then a brief planted slowdown. A press is kept
-- for DASH_BUFFER seconds, so one made just before the cooldown ends still
-- fires when it does.
local DASH_TIME = 0.17            -- seconds a dash takes
local DASH_GRACE = 0.06           -- extra untouchable time after a dash
local DASH_EXIT_SPEED = 120       -- px/second at the end of the ease-out
local DASH_RECOVER_TIME = 0.05    -- seconds of slowed movement after a dash
local DASH_RECOVER_MULT = 0.65    -- move speed during that recovery
local DASH_BUFFER = 0.1           -- seconds a Dash press waits for the cooldown
local SHIELD_CLEAR_RADIUS = 180   -- enemy shots this close vanish when a shield breaks
local BOMB_INVULN = 0.5
-- Rescue window: the simulation holds still (the renderer plays it as slow
-- motion) for this many real seconds after a fatal hit. Holding the world
-- still means nothing in flight can end the wave and excuse the hit.
local RESCUE_WINDOW = 0.35
local RESCUE_INVULN = 1.0

-- Formation motion.
local FORMATION_X = Game.WIDTH / 2
local SWAY, SWAY_RATE = 28, 0.55          -- px, radians/second
local BREATHE, BREATHE_RATE = 0.06, 1.7   -- fraction, radians/second

-- Flight.
local ENTRY_SPEED = 300
local ENTRY_TURN = 3.6            -- radians/second
local HOME_TURN = 6
local HOME_SNAP = 40              -- px: inside this, glide straight to the slot
local RETURN_SPEED = 260
local DIVE_TURN = 3.2
local WARP_TIME = 0.45
local SNIPER_CHARGE = 0.85        -- seconds of telegraph before the shot
local SNIPER_RECOIL = 0.24
local REINFORCE_START = 5         -- seconds into a wave before refills begin
local REINFORCE_EVERY = 1.3
local MOTHER_Y, MOTHER_SPEED = 70, 115

-- Kill chains: each kill within CHAIN_WINDOW of the last extends the chain;
-- longer chains multiply score, scrap and Bomb charge. Losing a shield ends it.
local CHAIN_WINDOW = 1.6
local CHAIN_TIERS = { { 30, 3 }, { 15, 2 }, { 5, 1.5 } }   -- {kills, multiplier}

local PICKUP_SINK = { scrap = 65, shield = 45 }   -- px/second, terminal sink speed
local MAX_PICKUPS = 80

local WAVE_DELAY = 2.0            -- seconds of "waveclear" before the draft
local MAX_DT = 0.1                -- hard clamp, mirrors the UI frame clamp

-- The run and its economy. Scrap pays for rerolls and shield layers; both
-- prices rise as you use them (rerolls within one draft, shields across the
-- run). Bosses arrive in Phase 4; until then clearing wave 12 wins.
local LAST_WAVE = Waves.LAST_DEFINED
local DRAFT_CARDS = 3
local REROLL_BASE, REROLL_STEP = 5, 3
local SHIELD_BASE, SHIELD_STEP = 20, 15
local SKIP_SCRAP = 8

-- Enemy types. w/h is the hitbox (generous: the art bodies at 3x).
--   flyer: enters along a path and can dive; anchor: warps in, never dives.
--   scrap = {chance, count} dropped on death; diveShot = chance of one aimed
--   shot per dive; fireWeight = share of formation fire.
local ENEMY_TYPES = {
  drone  = { hp = 1, w = 33, h = 30, score = 50,  flyer = true, diveWeight = 1, windup = 0.15,
             diveSpeed = 250, homing = 0.6, diveShot = 0.4, fireWeight = 1, scrap = { 0.35, 1 } },
  diver  = { hp = 1, w = 33, h = 30, score = 80,  flyer = true, diveWeight = 3, windup = 0.40,
             diveSpeed = 330, homing = 1.4, diveShot = 0.7, fireWeight = 0, scrap = { 0.5, 1 } },
  plated = { hp = 3, w = 39, h = 33, score = 120, anchor = true, fireWeight = 3, scrap = { 1, 2 } },
  sniper = { hp = 2, w = 33, h = 33, score = 150, anchor = true, fireWeight = 0, scrap = { 1, 2 } },
  mothership = { hp = 4, w = 66, h = 24, score = 300, scrap = { 1, 8 }, shieldChance = 0.4 },
}

Game.ARENA_LEFT, Game.ARENA_RIGHT = ARENA_LEFT, ARENA_RIGHT
Game.ZONE_TOP, Game.ZONE_BOTTOM = ZONE_TOP, ZONE_BOTTOM
Game.DASH_TIME = DASH_TIME
Game.DASH_EXIT_SPEED = DASH_EXIT_SPEED
Game.DASH_RECOVER_TIME, Game.DASH_RECOVER_MULT = DASH_RECOVER_TIME, DASH_RECOVER_MULT
Game.DASH_BUFFER = DASH_BUFFER
Game.RESCUE_WINDOW = RESCUE_WINDOW
Game.WARP_TIME = WARP_TIME
Game.SNIPER_CHARGE = SNIPER_CHARGE
Game.CHAIN_WINDOW = CHAIN_WINDOW
Game.ENEMY_TYPES = ENEMY_TYPES
Game.LAST_WAVE = LAST_WAVE
Game.SKIP_SCRAP = SKIP_SCRAP

-- ---------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------
local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- Axis-aligned rectangle overlap.
local function overlaps(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w
     and a.y < b.y + b.h and b.y < a.y + a.h
end

-- Scale (x, y) down to length 1 if it is longer; returns 0, 0 for no input.
local function normalize(x, y)
  local len = math.sqrt(x * x + y * y)
  if len <= 1e-9 then return 0, 0 end
  if len > 1 then return x / len, y / len end
  return x, y
end

-- Seed for sessions created without one: wall clock plus CPU time, so two
-- quick launches still differ.
local function defaultSeed()
  local t = (os and os.time and os.time()) or 1
  local c = (os and os.clock and os.clock()) or 0
  return math.floor(t + c * 1000003)
end

local function emit(state, kind, x, y, extra)
  local e = extra or {}
  e.kind, e.x, e.y = kind, x, y
  state.events[#state.events + 1] = e
end

local function playerCenter(state)
  local p = state.player
  return p.x + p.w / 2, p.y + p.h / 2
end

-- Sync an entity's hitbox to its centre.
local function place(e)
  e.x, e.y = e.cx - e.w / 2, e.cy - e.h / 2
end

local function resetPlayer(p)
  p.x = Game.WIDTH / 2 - PLAYER_W / 2
  p.y = PLAYER_SPAWN_Y
  p.invulnerable = 0     -- after a shield breaks (the ship blinks)
  p.dashTimer = 0        -- seconds of dash movement left
  p.dashSafe = 0         -- seconds the dash keeps the ship untouchable
  p.dashDirX, p.dashDirY = 0, 0   -- unit direction of the current dash
  p.dashDist = 0         -- px the current dash covers
  p.dashGhosts = 0       -- afterimage events sent for the current dash
  p.recover = 0          -- seconds of post-dash slowdown left
  p.lastDirX, p.lastDirY = 0, -1   -- a dash with no input goes this way
  p.bank = 0             -- horizontal movement in [-1, 1], for banking art
end

-- ---------------------------------------------------------------------------
-- Formation and waves
-- ---------------------------------------------------------------------------
local function slotPos(state, slot)
  local f = state.formation
  return f.cx + slot.x0 * f.k, Waves.TOP + slot.y0 * (1 + (f.k - 1) * 0.5)
end

local function updateFormation(state, dt)
  local f = state.formation
  f.t = f.t + dt
  f.cx = FORMATION_X + SWAY * math.sin(f.t * SWAY_RATE)
  f.k = 1 + BREATHE * math.sin(f.t * BREATHE_RATE)
end

local function newEnemy(state, kind, slot)
  local t = ENEMY_TYPES[kind]
  local e = { type = kind, hp = t.hp, w = t.w, h = t.h, slot = slot,
              state = "queued", cx = 0, cy = 0, vx = 0, vy = 0 }
  place(e)
  if slot then slot.occupant = e end
  state.aliens[#state.aliens + 1] = e
  return e
end

-- Queue a flight of flyers into their slots along one entry path.
local function queueFlight(state, slots, pathName, side, at)
  for i, slot in ipairs(slots) do
    local e = newEnemy(state, slot.type, slot)
    e.launchAt = at + (i - 1) * 0.13
    e.entry, e.side = pathName, side
  end
end

local function queueWarp(state, slot, at)
  local e = newEnemy(state, slot.type, slot)
  e.launchAt = at
  e.entry = "warp"
end

local function spawnWave(state, instant)
  local spec = Waves.build(state.wave)
  state.spec = spec
  state.aliens = {}
  state.slots = {}
  for i, s in ipairs(spec.slots) do
    state.slots[i] = { x0 = s.x0, y0 = s.y0, row = s.row, col = s.col, type = s.type }
  end
  state.formation = { t = 0, cx = FORMATION_X, k = 1 }
  state.waveTime = 0
  state.budgetLeft = spec.budget - #state.slots
  state.diveTimer = spec.dive
  state.fireTimer = spec.fire + 1.0
  state.snipeTimer = (spec.snipe or 0) + 2.0
  state.reinforceTimer = 0
  state.motherAt = spec.mothership and (8 + 12 * state.rng:random()) or nil
  state.motherDone = false

  if instant then
    -- Title backdrop: everyone already in formation.
    for _, slot in ipairs(state.slots) do
      local e = newEnemy(state, slot.type, slot)
      e.state = "formation"
      e.cx, e.cy = slotPos(state, slot)
      place(e)
    end
    state.budgetLeft = 0
    return
  end

  -- Anchors warp in first; flyers arrive in flights, back rows first, each
  -- row split into a left flight and a right flight.
  local anchors, rows = {}, {}
  for _, slot in ipairs(state.slots) do
    if ENEMY_TYPES[slot.type].anchor then
      anchors[#anchors + 1] = slot
    else
      rows[slot.row] = rows[slot.row] or { left = {}, right = {} }
      local cols = 0
      for _, s in ipairs(spec.slots) do if s.row == slot.row and s.col > cols then cols = s.col end end
      local half = (slot.col <= cols / 2) and "left" or "right"
      table.insert(rows[slot.row][half], slot)
    end
  end
  for i, slot in ipairs(anchors) do queueWarp(state, slot, 0.5 + (i - 1) * 0.06) end

  local group = 0
  local rowNumbers = {}
  for r in pairs(rows) do rowNumbers[#rowNumbers + 1] = r end
  table.sort(rowNumbers)
  for _, r in ipairs(rowNumbers) do
    local left, right = rows[r].left, rows[r].right
    table.sort(left, function(a, b) return a.col < b.col end)    -- outermost first
    table.sort(right, function(a, b) return a.col > b.col end)
    local path = Flight.ENTRY_NAMES[group % #Flight.ENTRY_NAMES + 1]
    if #left > 0 then queueFlight(state, left, path, 1, 1.0 + group * 0.85) end
    if #right > 0 then queueFlight(state, right, path, -1, 1.0 + group * 0.85 + 0.4) end
    group = group + 1
  end
end

-- Refill empty slots with a flight (or warp-ins) while the budget lasts.
local function reinforce(state, dt)
  if state.budgetLeft <= 0 or state.waveTime < REINFORCE_START then return end
  state.reinforceTimer = state.reinforceTimer - dt
  if state.reinforceTimer > 0 then return end
  state.reinforceTimer = REINFORCE_EVERY

  local empty = {}
  for _, slot in ipairs(state.slots) do
    if not slot.occupant then empty[#empty + 1] = slot end
  end
  if #empty == 0 then return end
  for i = #empty, 2, -1 do                       -- seeded shuffle
    local j = state.rng:random(i)
    empty[i], empty[j] = empty[j], empty[i]
  end
  local n = math.min(4, #empty, state.budgetLeft)
  local flyers = {}
  for i = 1, n do
    local slot = empty[i]
    if ENEMY_TYPES[slot.type].anchor then
      queueWarp(state, slot, state.waveTime + (i - 1) * 0.1)
    else
      flyers[#flyers + 1] = slot
    end
  end
  if #flyers > 0 then
    local side = (state.rng:random(2) == 1) and 1 or -1
    local path = Flight.ENTRY_NAMES[state.rng:random(#Flight.ENTRY_NAMES)]
    queueFlight(state, flyers, path, side, state.waveTime)
  end
  state.budgetLeft = state.budgetLeft - n
end

-- ---------------------------------------------------------------------------
-- Combat helpers
-- ---------------------------------------------------------------------------
local function countAlienBullets(state)
  local n = 0
  local bullets = state.bullets
  for i = 1, #bullets do
    if bullets[i].owner == "alien" then n = n + 1 end
  end
  return n
end

local function maxAlienBullets(state)
  return 6 + math.floor(state.wave / 2)
end

-- One player glob, centred on cx with its top edge at top. Piercing globs
-- remember whom they hit so they never hit the same enemy twice.
local function addGlob(state, cx, top, vx, vy, look)
  local size = GLOB_SIZE[look]
  local pierce = state.weapon.pierce
  state.bullets[#state.bullets + 1] = {
    x = cx - size[1] / 2, y = top, w = size[1], h = size[2],
    owner = "player", look = look,
    vx = vx, vy = vy,
    damage = state.stats.damage,
    pierce = pierce, hits = (pierce > 0) and {} or nil,
  }
end

-- Every spitter fires straight up; Spread adds angled globs from the centre.
local function firePlayerVolley(state)
  local p, w = state.player, state.weapon
  local cx = p.x + p.w / 2
  local speed = state.stats.bulletSpeed
  for _, dx in ipairs(w.barrels) do
    addGlob(state, cx + dx, p.y - GLOB_SIZE[w.look][2], 0, -speed, w.look)
  end
  for _, a in ipairs(w.fan) do
    addGlob(state, cx, p.y - GLOB_SIZE.spread[2], math.sin(a) * speed, -math.cos(a) * speed, "spread")
  end
  emit(state, "shoot", cx, p.y, { owner = "player" })
end

-- Spore Storm: a ring of globs bursting out of the ship in every direction.
local function fireSporeRing(state)
  local cx, cy = playerCenter(state)
  local speed = state.stats.bulletSpeed * RING_SPEED
  local n = Upgrades.SPORE_RING_GLOBS
  for i = 0, n - 1 do
    local a = i / n * 2 * math.pi
    addGlob(state, cx, cy - GLOB_SIZE.spread[2] / 2, math.sin(a) * speed, -math.cos(a) * speed, "spread")
  end
  emit(state, "sporering", cx, cy)
end

-- An enemy shot from (x, y) toward (tx, ty), or straight down when no target.
local function fireAlien(state, x, y, tx, ty, speed, kind)
  local dx, dy = 0, 1
  if tx then
    dx, dy = tx - x, ty - y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1e-6 then dx, dy = 0, 1 else dx, dy = dx / len, dy / len end
  end
  local b = {
    x = x - PELLET_W / 2, y = y - PELLET_H / 2, w = PELLET_W, h = PELLET_H,
    owner = "alien", kind = kind or "pellet",
    vx = dx * speed, vy = dy * speed,
  }
  state.bullets[#state.bullets + 1] = b
  emit(state, kind == "bolt" and "snipershot" or "shoot", x, y, { owner = "alien" })
end

local function chainMultiplier(chain)
  for _, tier in ipairs(CHAIN_TIERS) do
    if chain >= tier[1] then return tier[2] end
  end
  return 1
end

local function addBombCharge(state, amount)
  if state.bombCharge >= 1 then return end
  state.bombCharge = state.bombCharge + amount
  -- 30 steps of 1/30 sum to 0.9999999999999999, so snap within rounding error.
  if state.bombCharge >= 1 - 1e-9 then
    state.bombCharge = 1
    local x, y = playerCenter(state)
    emit(state, "bombready", x, y)
  end
end

local function spawnPickup(state, kind, x, y)
  if #state.pickups >= MAX_PICKUPS then return end
  local rng = state.rng
  state.pickups[#state.pickups + 1] = {
    kind = kind, cx = x, cy = y,
    vx = (rng:random() * 2 - 1) * 70, vy = -50 - rng:random() * 50,   -- pop, then sink
    t = 0, phase = rng:random() * 6.2831853,
  }
end

local function killAlien(state, index)
  local a = state.aliens[index]
  table.remove(state.aliens, index)
  if a.slot and a.slot.occupant == a then a.slot.occupant = nil end
  local t = ENEMY_TYPES[a.type]

  local before = chainMultiplier(state.chain)
  state.chain = state.chain + 1
  state.chainTimer = CHAIN_WINDOW
  local run = state.run
  run.kills = run.kills + 1
  if state.chain > run.bestChain then run.bestChain = state.chain end
  local mult = chainMultiplier(state.chain)
  if mult > before then emit(state, "combo", a.cx, a.cy, { mult = mult, chain = state.chain }) end

  local diving = (a.state == "diving" or a.state == "windup" or a.state == "returning")
  state.score = state.score + math.floor(t.score * (diving and 2 or 1) * mult)
  emit(state, "kill", a.cx, a.cy, { type = a.type, diving = diving })
  addBombCharge(state, mult / state.stats.bombKills)

  local rng = state.rng
  if t.scrap and rng:random() < t.scrap[1] then
    local n = math.floor(t.scrap[2] * mult + 0.5)
    for _ = 1, n do spawnPickup(state, "scrap", a.cx, a.cy) end
  end
  if t.shieldChance and rng:random() < t.shieldChance then
    spawnPickup(state, "shield", a.cx, a.cy)
  end
end

-- Apply damage; the enemy dies once its HP reaches zero. Damage can be
-- fractional, so a rounding-error sliver of HP counts as zero.
local function damageAlien(state, index, amount)
  local a = state.aliens[index]
  a.hp = a.hp - amount
  if a.hp <= 1e-9 then
    killAlien(state, index)
  else
    emit(state, "hit", a.cx, a.cy, { type = a.type })
  end
end

-- Enemies that can be shot or rammed right now.
local function isSolid(a)
  return a.state ~= "queued" and a.state ~= "warping"
end

-- Skewer: a hit splashes acid on every other enemy near the one hit.
local function splashAcid(state, target, damage)
  local r2 = Upgrades.SKEWER_RADIUS * Upgrades.SKEWER_RADIUS
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if a ~= target and isSolid(a) then
      local dx, dy = a.cx - target.cx, a.cy - target.cy
      if dx * dx + dy * dy <= r2 then damageAlien(state, i, damage * Upgrades.SKEWER_SPLASH) end
    end
  end
  emit(state, "splash", target.cx, target.cy)
end

-- Scrap picked up, scaled by scrapMult. Fractions carry over to the next
-- pickup, so +20% pays one extra scrap every fifth pickup.
local function gainScrap(state, amount)
  state.scrapCarry = state.scrapCarry + amount * state.stats.scrapMult
  local whole = math.floor(state.scrapCarry + 1e-9)
  state.scrapCarry = math.max(0, state.scrapCarry - whole)
  state.scrap = state.scrap + whole
  state.run.scrapEarned = state.run.scrapEarned + whole
  return whole
end

-- Remove enemy shots, optionally only those within radius of (cx, cy).
local function clearEnemyBullets(state, cx, cy, radius)
  local bullets = state.bullets
  local r2 = radius and radius * radius
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "alien" then
      local inside = true
      if r2 then
        local dx, dy = b.x + b.w / 2 - cx, b.y + b.h / 2 - cy
        inside = dx * dx + dy * dy <= r2
      end
      if inside then table.remove(bullets, i) end
    end
  end
end

local function triggerGameover(state)
  local x, y = playerCenter(state)
  state.shields = 0
  state.bullets = {}
  state.mode = "gameover"
  state.waveTimer = 0
  state.run.result = "dead"
  emit(state, "gameover", x, y)
end

-- Clears every enemy shot and damages enemies near the ship. A free blast
-- (Living Carapace) leaves the Bomb's charge alone.
local function detonateBomb(state, rescue, free)
  local p, stats = state.player, state.stats
  local cx, cy = playerCenter(state)
  local r = stats.bombRadius
  clearEnemyBullets(state)

  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) then
      local dx, dy = a.cx - cx, a.cy - cy
      if dx * dx + dy * dy <= r * r then
        damageAlien(state, i, stats.bombDamage)
      end
    end
  end

  if not free then state.bombCharge = 0 end
  p.invulnerable = math.max(p.invulnerable, rescue and RESCUE_INVULN or BOMB_INVULN)
  emit(state, "bomb", cx, cy, { radius = r, rescue = rescue or false, free = free or false })
end

local function hurtPlayer(state)
  local p = state.player
  local x, y = playerCenter(state)
  state.chain, state.chainTimer = 0, 0
  if state.shields > 0 then
    state.shields = state.shields - 1
    p.invulnerable = state.stats.invulnTime
    clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS)
    emit(state, "shieldbreak", x, y, { left = state.shields })
    if state.weapon.carapace then detonateBomb(state, false, true) end
  elseif state.bombCharge >= 1 then
    state.mode = "rescue"
    state.rescueTimer = RESCUE_WINDOW
    emit(state, "rescue", x, y)
  else
    triggerGameover(state)
  end
end

-- ---------------------------------------------------------------------------
-- Player
-- ---------------------------------------------------------------------------
-- Distance covered u (0..1) of the way through a dash of length dist. Speed
-- falls from v0 to DASH_EXIT_SPEED as v(u) = vEnd + (v0 - vEnd) * (1 - u)^2,
-- with v0 chosen so the whole dash covers exactly dist in DASH_TIME.
local function dashProgress(dist, u)
  local vEnd = math.min(DASH_EXIT_SPEED, dist / DASH_TIME)
  local v0 = 3 * (dist / DASH_TIME - vEnd) + vEnd
  return DASH_TIME * (vEnd * u + (v0 - vEnd) * (1 - (1 - u) ^ 3) / 3)
end

local function startDash(state, input)
  local p = state.player
  local dx, dy = normalize(input.moveX or 0, input.moveY or 0)
  if dx == 0 and dy == 0 then dx, dy = p.lastDirX, p.lastDirY end
  -- Full length whatever the stick tilt: the dash only takes its direction.
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-9 then dx, dy, len = 0, -1, 1 end
  dx, dy = dx / len, dy / len
  p.dashDirX, p.dashDirY = dx, dy
  p.dashDist = state.stats.dashDistance
  p.dashTimer = DASH_TIME
  p.dashSafe = DASH_TIME + DASH_GRACE
  p.dashGhosts = 1
  p.recover = 0
  state.dashCooldown = state.stats.dashCooldown
  local x, y = playerCenter(state)
  emit(state, "dash", x, y, { dirX = dx, dirY = dy })
  emit(state, "dashghost", x, y, { dirX = dx, dirY = dy })
end

local function movePlayer(state, dt, input)
  local p = state.player
  local mx, my = normalize(input.moveX or 0, input.moveY or 0)
  if p.dashTimer > 0 then
    local u0 = 1 - p.dashTimer / DASH_TIME
    p.dashTimer = math.max(0, p.dashTimer - dt)
    local u1 = 1 - p.dashTimer / DASH_TIME
    local step = dashProgress(p.dashDist, u1) - dashProgress(p.dashDist, u0)
    p.x = p.x + p.dashDirX * step
    p.y = p.y + p.dashDirY * step
    p.bank = clamp(p.dashDirX, -1, 1)
    -- Afterimages mark the halfway point (by distance, so the three sit
    -- evenly along the path despite the ease-out) and the end of the dash.
    local covered = dashProgress(p.dashDist, u1) / p.dashDist
    if (covered >= 0.5 and p.dashGhosts < 2) or (u1 >= 1 and p.dashGhosts < 3) then
      p.dashGhosts = p.dashGhosts + 1
      local x, y = playerCenter(state)
      emit(state, "dashghost", x, y, { dirX = p.dashDirX, dirY = p.dashDirY })
    end
    if p.dashTimer <= 0 then p.recover = DASH_RECOVER_TIME end
  else
    local speed = state.stats.moveSpeed
    if p.recover > 0 then
      speed = speed * DASH_RECOVER_MULT
      p.recover = math.max(0, p.recover - dt)
    end
    p.x = p.x + mx * speed * dt
    p.y = p.y + my * speed * dt
    p.bank = mx
  end
  if mx ~= 0 or my ~= 0 then p.lastDirX, p.lastDirY = mx, my end
  p.x = clamp(p.x, ARENA_LEFT, ARENA_RIGHT - p.w)
  p.y = clamp(p.y, ZONE_TOP, ZONE_BOTTOM - p.h)
end

-- Pickups sink like debris in water; flying through one collects it.
local function updatePickups(state, dt)
  local px, py = playerCenter(state)
  local r2 = state.stats.pickupRadius ^ 2
  local list = state.pickups
  for i = #list, 1, -1 do
    local k = list[i]
    k.t = k.t + dt
    k.vy = k.vy + (PICKUP_SINK[k.kind] - k.vy) * math.min(1, dt * 2.5)
    k.vx = k.vx * (1 - math.min(1, dt * 2))
    k.cx = k.cx + (k.vx + math.sin(k.t * 3 + k.phase) * 14) * dt
    k.cy = k.cy + k.vy * dt
    local dx, dy = k.cx - px, k.cy - py
    if dx * dx + dy * dy <= r2 then
      table.remove(list, i)
      if k.kind == "shield" then
        if state.shields < state.stats.shieldMax then
          state.shields = state.shields + 1
          emit(state, "shieldup", k.cx, k.cy, { shields = state.shields })
        else
          emit(state, "pickup", k.cx, k.cy, { kind = "shield", scrap = gainScrap(state, 5) })
        end
      else
        emit(state, "pickup", k.cx, k.cy, { kind = "scrap", scrap = gainScrap(state, 1) })
      end
    elseif k.cy > ARENA_BOTTOM + 10 then
      table.remove(list, i)
    end
  end
end

-- ---------------------------------------------------------------------------
-- Enemies
-- ---------------------------------------------------------------------------
local function beginEntry(state, e)
  if e.entry == "warp" then
    e.state, e.warp = "warping", WARP_TIME
    e.cx, e.cy = slotPos(state, e.slot)
    emit(state, "warp", e.cx, e.cy, { type = e.type })
  else
    local sx, sy, wps = Flight.ENTRY[e.entry](e.side)
    e.state = "entering"
    e.cx, e.cy, e.vx, e.vy = sx, sy, 0, 0
    e.wps, e.wp = wps, 1
  end
  place(e)
end

-- Steer home to the slot, then settle into formation.
local function homeToSlot(state, e, speed, dt)
  local tx, ty = slotPos(state, e.slot)
  local dx, dy = tx - e.cx, ty - e.cy
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 2 then
    e.state, e.cx, e.cy, e.vx, e.vy = "formation", tx, ty, 0, 0
  elseif d < HOME_SNAP then
    local step = math.min(d, speed * dt)
    e.vx, e.vy = dx / d * speed, dy / d * speed
    e.cx, e.cy = e.cx + dx / d * step, e.cy + dy / d * step
  else
    Flight.steer(e, tx, ty, speed, HOME_TURN, dt)
  end
end

local function startDive(state, e)
  local t = ENEMY_TYPES[e.type]
  local px = playerCenter(state)
  local side = (px < e.cx) and -1 or 1
  e.state = "diving"
  e.shot = false
  e.wps = {
    { e.cx - side * 50, e.cy + 40 },                 -- a small hook away first
    { e.cx + side * 110, e.cy + 150 },
    { px, ZONE_TOP + 50, track = true },             -- toward the ship
    { px + side * 90, Game.HEIGHT + 60 },            -- and out the bottom
  }
  e.wp, e.vx, e.vy = 1, 0, 1
  e.speed = t.diveSpeed * state.spec.speed
  emit(state, "dive", e.cx, e.cy, { type = e.type })
end

local function updateEnemy(state, e, dt)
  local s = e.state
  if s == "queued" then
    if state.waveTime >= e.launchAt then beginEntry(state, e) end
    return
  elseif s == "warping" then
    e.cx, e.cy = slotPos(state, e.slot)
    e.warp = e.warp - dt
    if e.warp <= 0 then e.state = "formation" end
  elseif s == "entering" then
    local speed = ENTRY_SPEED * state.spec.speed
    local wp = e.wps[e.wp]
    if wp then
      Flight.steer(e, wp[1], wp[2], speed, ENTRY_TURN, dt)
      if Flight.reached(e, wp[1], wp[2], speed, ENTRY_TURN) then e.wp = e.wp + 1 end
    else
      homeToSlot(state, e, speed, dt)
    end
  elseif s == "formation" then
    e.cx, e.cy = slotPos(state, e.slot)
    if e.recoil then
      e.recoil = e.recoil - dt
      if e.recoil <= 0 then e.recoil = nil end
    end
    if e.charge then
      e.charge = e.charge - dt
      if e.charge <= 0 then
        e.charge = nil
        e.recoil = SNIPER_RECOIL
        fireAlien(state, e.cx, e.cy + e.h / 2, e.aimX, e.aimY, BOLT_SPEED, "bolt")
      end
    end
  elseif s == "windup" then
    e.cx, e.cy = slotPos(state, e.slot)
    e.windup = e.windup - dt
    if e.windup <= 0 then startDive(state, e) end
  elseif s == "diving" then
    local t = ENEMY_TYPES[e.type]
    local wp = e.wps[e.wp]
    if wp and wp.track then
      local px = playerCenter(state)
      wp[1] = wp[1] + (px - wp[1]) * math.min(1, dt * t.homing)
    end
    if wp then
      Flight.steer(e, wp[1], wp[2], e.speed, DIVE_TURN, dt)
      if Flight.reached(e, wp[1], wp[2], e.speed, DIVE_TURN) then e.wp = e.wp + 1 end
    else
      e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
    end
    if not e.shot and e.cy >= 300 and e.vy > 0 then
      e.shot = true
      if state.rng:random() < t.diveShot and countAlienBullets(state) < maxAlienBullets(state) then
        local px, py = playerCenter(state)
        fireAlien(state, e.cx, e.cy + e.h / 2, px, py, PELLET_SPEED)
      end
    end
    if e.cy > Game.HEIGHT + 40 then
      -- Out the bottom: re-enter from the top and fly home.
      e.state = "returning"
      e.cx, e.cy = slotPos(state, e.slot)
      e.cy = -40
      e.vx, e.vy = 0, RETURN_SPEED
    end
  elseif s == "returning" then
    homeToSlot(state, e, RETURN_SPEED * state.spec.speed, dt)
  elseif s == "cruise" then
    e.cx = e.cx + e.vx * dt
  end
  place(e)
end

-- Pick dives, formation shots, sniper charges and the mothership.
local function directSwarm(state, dt)
  local spec, rng = state.spec, state.rng
  local px, py = playerCenter(state)

  local inFormation, divers, alive, chargingSniper = {}, 0, 0, false
  for _, a in ipairs(state.aliens) do
    if a.slot then
      if a.state ~= "queued" then alive = alive + 1 end
      if a.state == "formation" then inFormation[#inFormation + 1] = a end
      if a.state == "windup" or a.state == "diving" then divers = divers + 1 end
      if a.charge then chargingSniper = true end
    end
  end
  local occupancy = alive / math.max(1, #state.slots)

  -- Dives: more often as the formation thins; the last few get aggressive.
  state.diveTimer = state.diveTimer - dt
  if state.diveTimer <= 0 then
    state.diveTimer = spec.dive * (0.7 + 0.6 * rng:random()) * (0.45 + 0.55 * occupancy) / spec.speed
    local maxDivers = spec.divers + ((state.budgetLeft == 0 and alive <= 6) and 2 or 0)
    if divers < maxDivers then
      local total = 0
      for _, a in ipairs(inFormation) do total = total + (ENEMY_TYPES[a.type].diveWeight or 0) end
      if total > 0 then
        local pick = rng:random() * total
        for _, a in ipairs(inFormation) do
          pick = pick - (ENEMY_TYPES[a.type].diveWeight or 0)
          if (ENEMY_TYPES[a.type].diveWeight or 0) > 0 and pick <= 0 then
            a.state, a.windup = "windup", ENEMY_TYPES[a.type].windup
            break
          end
        end
      end
    end
  end

  -- Formation fire: straight down, mostly from Plated.
  state.fireTimer = state.fireTimer - dt
  if state.fireTimer <= 0 then
    state.fireTimer = spec.fire * (0.7 + 0.6 * rng:random())
    if countAlienBullets(state) < maxAlienBullets(state) then
      local total = 0
      for _, a in ipairs(inFormation) do total = total + ENEMY_TYPES[a.type].fireWeight end
      if total > 0 then
        local pick = rng:random() * total
        for _, a in ipairs(inFormation) do
          local w = ENEMY_TYPES[a.type].fireWeight
          pick = pick - w
          if w > 0 and pick <= 0 then
            fireAlien(state, a.cx, a.cy + a.h / 2, nil, nil, PELLET_SPEED)
            break
          end
        end
      end
    end
  end

  -- Snipers: one at a time, aim locked at the start of a visible charge.
  if spec.snipe then
    state.snipeTimer = state.snipeTimer - dt
    if state.snipeTimer <= 0 then
      state.snipeTimer = spec.snipe * (0.7 + 0.6 * rng:random())
      if not chargingSniper then
        local snipers = {}
        for _, a in ipairs(inFormation) do
          if a.type == "sniper" and not a.recoil then snipers[#snipers + 1] = a end
        end
        if #snipers > 0 then
          local a = snipers[rng:random(#snipers)]
          a.charge, a.aimX, a.aimY = SNIPER_CHARGE, px, py
          emit(state, "snipercharge", a.cx, a.cy, { aimX = px, aimY = py })
        end
      end
    end
  end

  -- Mothership: once per wave, crossing the top.
  if state.motherAt and not state.motherDone and state.waveTime >= state.motherAt then
    state.motherDone = true
    local dir = (rng:random(2) == 1) and 1 or -1
    local m = newEnemy(state, "mothership", nil)
    m.state = "cruise"
    m.cx = (dir == 1) and -50 or (Game.WIDTH + 50)
    m.cy, m.vx = MOTHER_Y, dir * MOTHER_SPEED
    place(m)
    emit(state, "mothership", m.cx, m.cy, { dir = dir })
  end
end

-- ---------------------------------------------------------------------------
-- One tick of combat
-- ---------------------------------------------------------------------------
local function stepWorld(state, dt, input)
  local p = state.player
  local stats = state.stats
  state.waveTime = state.waveTime + dt
  state.run.time = state.run.time + dt

  if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
  if p.dashSafe > 0 then p.dashSafe = math.max(0, p.dashSafe - dt) end
  if state.fireCooldown > 0 then state.fireCooldown = math.max(0, state.fireCooldown - dt) end
  if state.dashCooldown > 0 then state.dashCooldown = math.max(0, state.dashCooldown - dt) end
  if state.chainTimer > 0 then
    state.chainTimer = state.chainTimer - dt
    if state.chainTimer <= 0 then state.chain, state.chainTimer = 0, 0 end
  end

  -- A Dash press waits up to DASH_BUFFER for the cooldown to finish.
  if input.dash then state.dashBuffer = DASH_BUFFER end
  if state.dashBuffer > 0 then
    if state.dashCooldown <= 0 then
      state.dashBuffer = 0
      startDash(state, input)
    else
      state.dashBuffer = math.max(0, state.dashBuffer - dt)
    end
  end
  movePlayer(state, dt, input)
  if input.bomb and state.bombCharge >= 1 then detonateBomb(state, false) end

  -- Guns fire on their own.
  if state.fireCooldown <= 0 then
    firePlayerVolley(state)
    state.fireCooldown = stats.fireCooldown
  end
  if state.weapon.sporeStorm then
    state.ringTimer = state.ringTimer - dt
    if state.ringTimer <= 0 then
      fireSporeRing(state)
      state.ringTimer = Upgrades.SPORE_RING_EVERY
    end
  end

  -- Formation, enemies, reinforcements.
  updateFormation(state, dt)
  reinforce(state, dt)
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    updateEnemy(state, a, dt)
    if a.state == "cruise" and (a.cx < -80 or a.cx > Game.WIDTH + 80) then
      table.remove(aliens, i)                       -- the mothership got away
      emit(state, "mothergone", a.cx, a.cy)
    end
  end
  directSwarm(state, dt)

  -- Advance and cull bullets.
  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    b.x = b.x + (b.vx or 0) * dt
    b.y = b.y + b.vy * dt
    if b.owner == "player" then
      -- Angled and ring globs can leave by any edge.
      if b.y + b.h < ARENA_TOP or b.y > ARENA_BOTTOM or b.x + b.w < 0 or b.x > Game.WIDTH then
        table.remove(bullets, i)
      end
    elseif b.y > ARENA_BOTTOM or b.y + b.h < 0 or b.x + b.w < 0 or b.x > Game.WIDTH then
      table.remove(bullets, i)
    end
  end

  -- Player shots vs enemies. A piercing glob carries on through its target.
  local skewer = state.weapon.skewer
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "player" then
      local hit = nil
      for j = 1, #aliens do
        local a = aliens[j]
        if isSolid(a) and not (b.hits and b.hits[a]) and overlaps(b, a) then
          hit = j
          break
        end
      end
      if hit then
        local target = aliens[hit]
        if b.pierce and b.pierce > 0 then
          b.pierce = b.pierce - 1
          b.hits[target] = true
        else
          table.remove(bullets, i)
        end
        damageAlien(state, hit, b.damage or 1)
        if skewer then splashAcid(state, target, b.damage or 1) end
      end
    end
  end

  updatePickups(state, dt)

  -- Wave over once the budget is spent and no slotted enemy remains.
  if state.budgetLeft <= 0 then
    local remaining = false
    for _, a in ipairs(aliens) do
      if a.slot then remaining = true; break end
    end
    if not remaining then
      for i = #aliens, 1, -1 do table.remove(aliens, i) end   -- a mothership leaves too
      state.mode = "waveclear"
      state.waveTimer = WAVE_DELAY
      state.run.wavesCleared = state.wave
      clearEnemyBullets(state)
      emit(state, "wave", Game.WIDTH / 2, Game.HEIGHT / 2 - 40)
      return
    end
  end

  if p.invulnerable > 0 or p.dashSafe > 0 then return end

  -- Ramming: an enemy touching the ship dies and costs a shield.
  for i = #aliens, 1, -1 do
    if isSolid(aliens[i]) and overlaps(aliens[i], p) then
      killAlien(state, i)
      hurtPlayer(state)
      return
    end
  end

  -- Enemy shots vs the player.
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "alien" and overlaps(b, p) then
      table.remove(bullets, i)
      hurtPlayer(state)
      return
    end
  end
end

-- ---------------------------------------------------------------------------
-- Run loop: upgrades, draft, next wave
-- ---------------------------------------------------------------------------
-- What the run summary reports.
local function newRun()
  return { kills = 0, time = 0, bestChain = 0, scrapEarned = 0, wavesCleared = 0,
           picks = {}, result = nil }
end

-- Rebuild stats and the shot pattern from the upgrade stacks.
local function applyUpgrades(state)
  state.modifiers = Upgrades.modifiers(state.upgrades)
  state.stats = Stats.derive(Stats.BASE, state.modifiers)
  state.weapon = Upgrades.weapon(state.upgrades)
end

local function openDraft(state)
  state.mode = "draft"
  state.draft = {
    offers = Upgrades.offer(state.draftRng, state.upgrades, DRAFT_CARDS),
    rerolls = 0,
  }
end

local function beginNextWave(state)
  local p = state.player
  state.draft = nil
  state.wave = state.wave + 1
  state.bullets = {}
  state.dashBuffer = 0
  p.invulnerable = math.max(p.invulnerable, 0.6)
  spawnWave(state)
  state.mode = "playing"
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------
-- opts.seed (optional) makes the whole session reproducible: run N always
-- gets the same seed, and so the same enemy behaviour.
function Game.new(opts)
  opts = opts or {}
  local seed = opts.seed or defaultSeed()
  local stats = Stats.derive(Stats.BASE, {})
  local state = {
    mode = "title",
    score = 0,
    wave = 1,
    seedRng = RNG.new(seed),   -- hands out one seed per run
    rng = RNG.new(seed),       -- the current run's stream; replaced by start()
    draftRng = RNG.new(seed),  -- draft cards only, so rerolls never change the swarm
    runSeed = seed,
    upgrades = {},             -- [id] = stacks taken this run
    modifiers = {},            -- derived from upgrades, applied through Stats.derive
    stats = stats,
    weapon = Upgrades.weapon({}),
    run = newRun(),
    draft = nil,               -- { offers = {ids}, rerolls = n } while drafting
    shieldBuys = 0,            -- shield layers bought this run (raises the price)
    scrapCarry = 0,            -- fractional scrap owed by scrapMult
    ringTimer = Upgrades.SPORE_RING_EVERY,
    shields = stats.shieldMax,
    bombCharge = 0,            -- 0..1; the Bomb is ready at 1
    dashCooldown = 0,
    dashBuffer = 0,            -- seconds a buffered Dash press stays valid
    rescueTimer = 0,
    scrap = 0,
    chain = 0, chainTimer = 0, -- kill chain (see CHAIN_TIERS)
    player = { w = PLAYER_W, h = PLAYER_H },
    aliens = {},
    bullets = {},
    pickups = {},
    events = {},
    waveTimer = 0,
    fireCooldown = 0,
    pausedFrom = "playing",
  }
  resetPlayer(state.player)
  setmetatable(state, { __index = Game })
  -- A formation is present from the start so the title screen has a backdrop.
  spawnWave(state, true)
  return state
end

-- seed (optional) overrides the session's next run seed.
function Game:start(seed)
  local state = self
  state.runSeed = seed or state.seedRng:random(1, 2147483646)
  state.rng = RNG.new(state.runSeed)
  state.draftRng = RNG.new(state.runSeed * 31 + 7)
  state.upgrades = {}
  applyUpgrades(state)
  state.run = newRun()
  state.draft = nil
  state.shieldBuys = 0
  state.scrapCarry = 0
  state.ringTimer = Upgrades.SPORE_RING_EVERY
  state.mode = "playing"
  state.score = 0
  state.shields = state.stats.shieldMax
  state.bombCharge = 0
  state.dashCooldown = 0
  state.dashBuffer = 0
  state.rescueTimer = 0
  state.scrap = 0
  state.chain, state.chainTimer = 0, 0
  state.wave = 1
  state.waveTimer = 0
  state.fireCooldown = 0
  resetPlayer(state.player)
  state.bullets = {}
  state.pickups = {}
  spawnWave(state)
  local events = state.events
  for i = #events, 1, -1 do events[i] = nil end
end

-- The kill-chain multiplier right now (for the HUD).
function Game:comboMultiplier()
  return chainMultiplier(self.chain)
end

-- Draft prices right now.
function Game:rerollCost()
  return REROLL_BASE + REROLL_STEP * ((self.draft and self.draft.rerolls) or 0)
end

function Game:shieldCost()
  return SHIELD_BASE + SHIELD_STEP * self.shieldBuys
end

-- Take card i: add a stack, rebuild stats, then start the next wave. A new
-- shield layer from Hull Plating arrives filled. Returns true, the id and
-- its new stack count, or false when there is no such card.
function Game:draftPick(i)
  local state = self
  if state.mode ~= "draft" then return false end
  local id = state.draft.offers[i]
  if not id then return false end
  local before = state.stats.shieldMax
  state.upgrades[id] = (state.upgrades[id] or 0) + 1
  state.run.picks[#state.run.picks + 1] = id
  applyUpgrades(state)
  local gained = state.stats.shieldMax - before
  if gained > 0 then state.shields = math.min(state.stats.shieldMax, state.shields + gained) end
  beginNextWave(state)
  return true, id, state.upgrades[id]
end

-- Pay scrap for three new cards (different ones while enough remain).
function Game:draftReroll()
  local state = self
  if state.mode ~= "draft" then return false end
  local cost = state:rerollCost()
  if state.scrap < cost then return false end
  state.scrap = state.scrap - cost
  local d = state.draft
  d.rerolls = d.rerolls + 1
  d.offers = Upgrades.offer(state.draftRng, state.upgrades, DRAFT_CARDS, d.offers)
  return true
end

-- Pay scrap to restore one shield layer (never above the maximum).
function Game:draftBuyShield()
  local state = self
  if state.mode ~= "draft" or state.shields >= state.stats.shieldMax then return false end
  local cost = state:shieldCost()
  if state.scrap < cost then return false end
  state.scrap = state.scrap - cost
  state.shieldBuys = state.shieldBuys + 1
  state.shields = state.shields + 1
  return true
end

-- Take scrap instead of a card and start the next wave.
function Game:draftSkip()
  local state = self
  if state.mode ~= "draft" then return false end
  state.scrap = state.scrap + SKIP_SCRAP
  beginNextWave(state)
  return true
end

function Game:keypressed(key)
  local state = self
  local mode = state.mode

  if mode == "title" then
    if key == "return" or key == "enter" or key == "kpenter" or key == "space" then
      state:start()
    end
  elseif mode == "playing" or mode == "waveclear" or mode == "rescue" then
    if key == "p" then
      state.pausedFrom = mode
      state.mode = "paused"
    end
  elseif mode == "paused" then
    if key == "p" then
      state.mode = state.pausedFrom
    end
  elseif mode == "gameover" or mode == "victory" then
    -- Space is the Bomb key, so it must not restart: a player mashing Bomb
    -- as the run ends would skip the summary screen.
    if key == "r" or key == "return" or key == "enter" or key == "kpenter" then
      state:start()
    end
  end
end

function Game:update(dt, input)
  local state = self
  local events = state.events
  for i = #events, 1, -1 do events[i] = nil end

  dt = dt or 0
  if dt > MAX_DT then dt = MAX_DT end
  if dt < 0 then dt = 0 end

  local mode = state.mode
  if mode == "title" or mode == "paused" or mode == "gameover"
     or mode == "draft" or mode == "victory" then
    return
  end
  input = input or {}

  if mode == "waveclear" then
    -- The ship can still fly and collect sinking scrap between waves.
    movePlayer(state, dt, input)
    local p = state.player
    if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
    updatePickups(state, dt)
    state.waveTimer = state.waveTimer - dt
    if state.waveTimer <= 0 then
      state.waveTimer = 0
      if state.wave >= LAST_WAVE then
        state.mode = "victory"
        state.run.result = "won"
        emit(state, "victory", Game.WIDTH / 2, Game.HEIGHT / 2)
      else
        openDraft(state)
      end
    end
    return
  end

  if mode == "rescue" then
    -- The world holds still; only the Bomb key matters.
    if input.bomb then
      state.mode = "playing"
      state.rescueTimer = 0
      detonateBomb(state, true)
      return
    end
    state.rescueTimer = state.rescueTimer - dt
    if state.rescueTimer <= 0 then triggerGameover(state) end
    return
  end

  stepWorld(state, dt, input)
end

return Game
