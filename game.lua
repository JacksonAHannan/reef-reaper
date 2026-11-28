-- Orbit Defender -- simulation core.
-- Pure Lua 5.1 / LuaJIT compatible: no LOVE calls, no external dependencies.
-- All x/y coordinates are top-left based. Time is seconds.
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
-- is fatal unless a charged Bomb is pressed during the slowed rescue window.

local RNG = require("rng")
local Stats = require("stats")

local Game = {}
Game.WIDTH = 960
Game.HEIGHT = 720

-- ---------------------------------------------------------------------------
-- Layout constants (presentation mirrors these values)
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
local INVASION_Y = 642            -- the fleet reaching this line ends the run

local ALIEN_ROWS = 5
local ALIEN_COLS = 10
local ALIEN_W = 33                -- Drone body at 3x
local ALIEN_H = 30
local ALIEN_GAP_X = 17
local ALIEN_GAP_Y = 14
local ALIEN_TOP = 96
local ALIEN_STEP = 9              -- horizontal px per step
local ALIEN_DROP = 16             -- vertical px per boundary step
local ALIEN_BULLET_SPEED = 310    -- px/second, downward
local ALIEN_FIRE_DELAY = 1.0      -- grace period at wave start / respawn

local PLAYER_BULLET_W, PLAYER_BULLET_H = 9, 18   -- shot_basic hitbox at 3x
local ALIEN_BULLET_W, ALIEN_BULLET_H = 9, 9      -- enemy_pellet hitbox at 3x

local DASH_TIME = 0.12            -- seconds a dash takes
local DASH_GRACE = 0.06           -- extra untouchable time after a dash
local SHIELD_CLEAR_RADIUS = 180   -- enemy shots this close vanish when a shield breaks
local BOMB_INVULN = 0.5
-- Rescue window: the simulation holds still (the renderer plays it as slow
-- motion) for this many real seconds after a fatal hit. Holding the world
-- still means nothing in flight can end the wave and excuse the hit.
local RESCUE_WINDOW = 0.35
local RESCUE_INVULN = 1.0

local WAVE_DELAY = 1.5            -- seconds of "waveclear" before the next wave
local MAX_DT = 0.1                -- hard clamp, mirrors the UI frame clamp

-- Per-type enemy properties. Every wave is still all drones for now.
local ENEMY_TYPES = {
  drone = { hp = 1 },
}

Game.ARENA_LEFT, Game.ARENA_RIGHT = ARENA_LEFT, ARENA_RIGHT
Game.ZONE_TOP, Game.ZONE_BOTTOM = ZONE_TOP, ZONE_BOTTOM
Game.DASH_TIME = DASH_TIME
Game.RESCUE_WINDOW = RESCUE_WINDOW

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

local function resetPlayer(p)
  p.x = Game.WIDTH / 2 - PLAYER_W / 2
  p.y = PLAYER_SPAWN_Y
  p.invulnerable = 0     -- after a shield breaks (the ship blinks)
  p.dashTimer = 0        -- seconds of dash movement left
  p.dashSafe = 0         -- seconds the dash keeps the ship untouchable
  p.dashVX, p.dashVY = 0, 0
  p.lastDirX, p.lastDirY = 0, -1   -- a dash with no input goes this way
  p.bank = 0             -- horizontal movement in [-1, 1], for banking art
end

-- ---------------------------------------------------------------------------
-- Fleet / combat helpers
-- ---------------------------------------------------------------------------
local function spawnWave(state)
  local aliens = {}
  local fleetW = ALIEN_COLS * ALIEN_W + (ALIEN_COLS - 1) * ALIEN_GAP_X
  local startX = (Game.WIDTH - fleetW) / 2
  local startY = ALIEN_TOP + math.min(state.wave - 1, 4) * 6
  local i = 0
  local kind = "drone"
  for row = 0, ALIEN_ROWS - 1 do
    for col = 0, ALIEN_COLS - 1 do
      i = i + 1
      aliens[i] = {
        x = startX + col * (ALIEN_W + ALIEN_GAP_X),
        y = startY + row * (ALIEN_H + ALIEN_GAP_Y),
        w = ALIEN_W,
        h = ALIEN_H,
        row = row,
        col = col,
        type = kind,
        hp = ENEMY_TYPES[kind].hp,
      }
    end
  end
  state.aliens = aliens
  state.alienDir = 1
  state.stepTimer = 0
  state.alienFireTimer = ALIEN_FIRE_DELAY
end

-- Seconds between fleet steps: faster as the fleet thins out and as waves rise.
local function stepInterval(state)
  local total = ALIEN_ROWS * ALIEN_COLS
  local alive = #state.aliens
  if alive == 0 then return 1 end
  local base = 0.62 * (0.88 ^ (state.wave - 1))
  return math.max(0.055, base * (alive / total))
end

-- Mean seconds between enemy shots; jitter is applied by the caller.
local function alienFireInterval(state)
  local alive = #state.aliens
  local base = math.max(0.42, 1.15 - 0.1 * (state.wave - 1))
  local scale = 0.6 + 0.4 * (alive / (ALIEN_ROWS * ALIEN_COLS))
  return base * scale
end

local function countAlienBullets(state)
  local n = 0
  local bullets = state.bullets
  for i = 1, #bullets do
    if bullets[i].owner == "alien" then n = n + 1 end
  end
  return n
end

local function firePlayerBullet(state)
  local p = state.player
  local b = {
    x = p.x + p.w / 2 - PLAYER_BULLET_W / 2,
    y = p.y - PLAYER_BULLET_H,
    w = PLAYER_BULLET_W,
    h = PLAYER_BULLET_H,
    owner = "player",
    vy = -state.stats.bulletSpeed,
    damage = state.stats.damage,
  }
  state.bullets[#state.bullets + 1] = b
  emit(state, "shoot", b.x + b.w / 2, b.y + b.h, { owner = "player" })
end

-- Fire from the bottom-most living alien of a random occupied column.
local function fireAlienBullet(state)
  local maxAlien = 4 + math.min(state.wave - 1, 4)
  if countAlienBullets(state) >= maxAlien then return end

  local bottom = {}
  local aliens = state.aliens
  for i = 1, #aliens do
    local a = aliens[i]
    local cur = bottom[a.col]
    if not cur or a.row > cur.row then bottom[a.col] = a end
  end

  -- Walk columns in order (not pairs) so a given seed always picks the same shooter.
  local shooters = {}
  for col = 0, ALIEN_COLS - 1 do
    if bottom[col] then shooters[#shooters + 1] = bottom[col] end
  end
  if #shooters == 0 then return end

  local shooter = shooters[state.rng:random(#shooters)]
  local b = {
    x = shooter.x + shooter.w / 2 - ALIEN_BULLET_W / 2,
    y = shooter.y + shooter.h,
    w = ALIEN_BULLET_W,
    h = ALIEN_BULLET_H,
    owner = "alien",
    vy = ALIEN_BULLET_SPEED,
  }
  state.bullets[#state.bullets + 1] = b
  emit(state, "shoot", b.x + b.w / 2, b.y, { owner = "alien" })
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

local function killAlien(state, index)
  local a = state.aliens[index]
  table.remove(state.aliens, index)
  state.score = state.score + (ALIEN_ROWS - a.row) * 10
  emit(state, "kill", a.x + a.w / 2, a.y + a.h / 2, { type = a.type })
  addBombCharge(state, 1 / state.stats.bombKills)
end

-- Apply damage; the alien dies once its HP reaches zero.
local function damageAlien(state, index, amount)
  local a = state.aliens[index]
  a.hp = a.hp - amount
  if a.hp <= 0 then
    killAlien(state, index)
  else
    emit(state, "hit", a.x + a.w / 2, a.y + a.h / 2, { type = a.type })
  end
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
  emit(state, "gameover", x, y)
end

-- Clears every enemy shot and damages enemies near the ship.
local function detonateBomb(state, rescue)
  local p, stats = state.player, state.stats
  local cx, cy = playerCenter(state)
  local r = stats.bombRadius
  clearEnemyBullets(state)

  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    local dx, dy = a.x + a.w / 2 - cx, a.y + a.h / 2 - cy
    if dx * dx + dy * dy <= r * r then
      damageAlien(state, i, stats.bombDamage)
    end
  end

  state.bombCharge = 0
  p.invulnerable = math.max(p.invulnerable, rescue and RESCUE_INVULN or BOMB_INVULN)
  emit(state, "bomb", cx, cy, { radius = r, rescue = rescue or false })
end

local function hurtPlayer(state)
  local p = state.player
  local x, y = playerCenter(state)
  if state.shields > 0 then
    state.shields = state.shields - 1
    p.invulnerable = state.stats.invulnTime
    clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS)
    emit(state, "shieldbreak", x, y, { left = state.shields })
  elseif state.bombCharge >= 1 then
    state.mode = "rescue"
    state.rescueTimer = RESCUE_WINDOW
    emit(state, "rescue", x, y)
  else
    triggerGameover(state)
  end
end

local function startDash(state, input)
  local p = state.player
  local dx, dy = normalize(input.moveX or 0, input.moveY or 0)
  if dx == 0 and dy == 0 then dx, dy = p.lastDirX, p.lastDirY end
  local speed = state.stats.dashDistance / DASH_TIME
  p.dashVX, p.dashVY = dx * speed, dy * speed
  p.dashTimer = DASH_TIME
  p.dashSafe = DASH_TIME + DASH_GRACE
  state.dashCooldown = state.stats.dashCooldown
  local x, y = playerCenter(state)
  emit(state, "dash", x, y, { dirX = dx, dirY = dy })
end

local function movePlayer(state, dt, input)
  local p = state.player
  local mx, my = normalize(input.moveX or 0, input.moveY or 0)
  if p.dashTimer > 0 then
    local step = math.min(dt, p.dashTimer)
    p.x = p.x + p.dashVX * step
    p.y = p.y + p.dashVY * step
    p.dashTimer = math.max(0, p.dashTimer - dt)
    p.bank = clamp(p.dashVX / (state.stats.dashDistance / DASH_TIME), -1, 1)
  else
    local speed = state.stats.moveSpeed
    p.x = p.x + mx * speed * dt
    p.y = p.y + my * speed * dt
    p.bank = mx
  end
  if mx ~= 0 or my ~= 0 then p.lastDirX, p.lastDirY = mx, my end
  p.x = clamp(p.x, ARENA_LEFT, ARENA_RIGHT - p.w)
  p.y = clamp(p.y, ZONE_TOP, ZONE_BOTTOM - p.h)
end

-- One tick of combat.
local function stepWorld(state, dt, input)
  local p = state.player
  local stats = state.stats

  if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
  if p.dashSafe > 0 then p.dashSafe = math.max(0, p.dashSafe - dt) end
  if state.fireCooldown > 0 then state.fireCooldown = math.max(0, state.fireCooldown - dt) end
  if state.dashCooldown > 0 then state.dashCooldown = math.max(0, state.dashCooldown - dt) end

  if input.dash and state.dashCooldown <= 0 then startDash(state, input) end
  movePlayer(state, dt, input)
  if input.bomb and state.bombCharge >= 1 then detonateBomb(state, false) end

  -- Guns fire on their own.
  if state.fireCooldown <= 0 then
    firePlayerBullet(state)
    state.fireCooldown = stats.fireCooldown
  end

  -- Advance and cull bullets.
  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    b.y = b.y + b.vy * dt
    if b.owner == "player" then
      if b.y + b.h < ARENA_TOP then table.remove(bullets, i) end
    else
      if b.y > ARENA_BOTTOM then table.remove(bullets, i) end
    end
  end

  -- Player shots vs aliens.
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "player" then
      local hit = nil
      local aliens = state.aliens
      for j = 1, #aliens do
        if overlaps(b, aliens[j]) then
          hit = j
          break
        end
      end
      if hit then
        table.remove(bullets, i)
        damageAlien(state, hit, b.damage or 1)
      end
    end
  end

  -- Fleet emptied: hold briefly, then the next wave.
  if #state.aliens == 0 then
    state.mode = "waveclear"
    state.waveTimer = WAVE_DELAY
    state.bullets = {}
    emit(state, "wave", Game.WIDTH / 2, Game.HEIGHT / 2 - 40)
    return
  end

  -- Fleet stepping: sideways, dropping and reversing at the arena edges.
  state.stepTimer = state.stepTimer - dt
  if state.stepTimer <= 0 then
    local aliens = state.aliens
    local minX, maxX = math.huge, -math.huge
    for i = 1, #aliens do
      local a = aliens[i]
      if a.x < minX then minX = a.x end
      if a.x + a.w > maxX then maxX = a.x + a.w end
    end

    local dir = state.alienDir
    local dx = dir * ALIEN_STEP
    if (dir > 0 and maxX + dx > ARENA_RIGHT) or (dir < 0 and minX + dx < ARENA_LEFT) then
      for i = 1, #aliens do aliens[i].y = aliens[i].y + ALIEN_DROP end
      state.alienDir = -dir
    else
      for i = 1, #aliens do aliens[i].x = aliens[i].x + dx end
    end
    state.stepTimer = stepInterval(state)
  end

  -- Fleet reaching the invasion line ends the run.
  do
    local aliens = state.aliens
    for i = 1, #aliens do
      local a = aliens[i]
      if a.y + a.h >= INVASION_Y then
        triggerGameover(state)
        return
      end
    end
  end

  -- Enemy fire.
  state.alienFireTimer = state.alienFireTimer - dt
  if state.alienFireTimer <= 0 then
    fireAlienBullet(state)
    state.alienFireTimer = alienFireInterval(state) * (0.7 + 0.6 * state.rng:random())
  end

  if p.invulnerable > 0 or p.dashSafe > 0 then return end

  -- Ramming: an alien touching the ship dies and costs a shield.
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    if overlaps(aliens[i], p) then
      killAlien(state, i)
      hurtPlayer(state)
      return
    end
  end

  -- Enemy shots vs the player.
  bullets = state.bullets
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
-- Public API
-- ---------------------------------------------------------------------------
-- opts.seed (optional) makes the whole session reproducible: run N always
-- gets the same seed, and so the same enemy fire.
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
    runSeed = seed,
    modifiers = {},            -- run upgrades, applied through Stats.derive
    stats = stats,
    shields = stats.shieldMax,
    bombCharge = 0,            -- 0..1; the Bomb is ready at 1
    dashCooldown = 0,
    rescueTimer = 0,
    player = { w = PLAYER_W, h = PLAYER_H },
    aliens = {},
    bullets = {},
    events = {},
    waveTimer = 0,
    -- internal clocks
    fireCooldown = 0,
    stepTimer = 0,
    alienFireTimer = ALIEN_FIRE_DELAY,
    alienDir = 1,
    pausedFrom = "playing",
  }
  resetPlayer(state.player)
  setmetatable(state, { __index = Game })
  -- A fleet is present from the start so the title screen has a backdrop.
  spawnWave(state)
  state.stepTimer = 0
  return state
end

-- seed (optional) overrides the session's next run seed.
function Game:start(seed)
  local state = self
  state.runSeed = seed or state.seedRng:random(1, 2147483646)
  state.rng = RNG.new(state.runSeed)
  state.modifiers = {}
  state.stats = Stats.derive(Stats.BASE, state.modifiers)
  state.mode = "playing"
  state.score = 0
  state.shields = state.stats.shieldMax
  state.bombCharge = 0
  state.dashCooldown = 0
  state.rescueTimer = 0
  state.wave = 1
  state.waveTimer = 0
  state.fireCooldown = 0
  resetPlayer(state.player)
  state.bullets = {}
  spawnWave(state)
  local events = state.events
  for i = #events, 1, -1 do events[i] = nil end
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
  elseif mode == "gameover" then
    -- Space is the Bomb key, so it must not restart: a player mashing Bomb
    -- as the run ends would skip the game-over screen.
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
  -- Title/paused/gameover are frozen; pausing also freezes "waveclear".
  if mode == "title" or mode == "paused" or mode == "gameover" then
    return
  end

  if mode == "waveclear" then
    state.waveTimer = state.waveTimer - dt
    if state.waveTimer <= 0 then
      state.wave = state.wave + 1
      state.waveTimer = 0
      state.bullets = {}
      state.player.invulnerable = math.max(state.player.invulnerable, 0.6)
      spawnWave(state)
      state.mode = "playing"
    end
    return
  end

  input = input or {}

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
