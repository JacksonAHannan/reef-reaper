-- Orbit Defender -- simulation core.
-- Pure Lua 5.1 / LuaJIT compatible: no LOVE calls, no external dependencies.
-- All x/y coordinates are top-left based. Time is seconds.
--
-- Usage:
--   local Game = require("game")
--   local g = Game.new()          -- or Game.new({ seed = 42 }) for a reproducible session
--   g:keypressed("return")        -- title -> playing
--   g:update(1/120, {move = -1, fire = true})
--   for _, e in ipairs(g.events) do ... end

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

local PLAYER_W = 46
local PLAYER_H = 20
local PLAYER_Y = Game.HEIGHT - 78
-- Speed, fire rate, bullet speed, invulnerability and lives live in stats.lua.

local ALIEN_ROWS = 5
local ALIEN_COLS = 10
local ALIEN_W = 34
local ALIEN_H = 24
local ALIEN_GAP_X = 16
local ALIEN_GAP_Y = 14
local ALIEN_TOP = 96
local ALIEN_STEP = 9              -- horizontal px per step
local ALIEN_DROP = 16             -- vertical px per boundary step
local ALIEN_BULLET_SPEED = 310    -- px/second, downward
local ALIEN_FIRE_DELAY = 1.0      -- grace period at wave start / respawn

local BULLET_W = 4
local BULLET_H = 14

local WAVE_DELAY = 1.5            -- seconds of "waveclear" before the next wave
local MAX_DT = 0.1                -- hard clamp, mirrors the UI frame clamp

-- Per-type enemy properties. Every wave is still all drones for now.
local ENEMY_TYPES = {
  drone = { hp = 1 },
}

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

-- Seed for sessions created without one: wall clock plus CPU time, so two
-- quick launches still differ.
local function defaultSeed()
  local t = (os and os.time and os.time()) or 1
  local c = (os and os.clock and os.clock()) or 0
  return math.floor(t + c * 1000003)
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
    x = p.x + p.w / 2 - BULLET_W / 2,
    y = p.y - BULLET_H,
    w = BULLET_W,
    h = BULLET_H,
    owner = "player",
    vy = -state.stats.bulletSpeed,
    damage = state.stats.damage,
  }
  state.bullets[#state.bullets + 1] = b
  state.events[#state.events + 1] = { kind = "shoot", x = b.x + b.w / 2, y = b.y }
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
    x = shooter.x + shooter.w / 2 - BULLET_W / 2,
    y = shooter.y + shooter.h,
    w = BULLET_W,
    h = BULLET_H,
    owner = "alien",
    vy = ALIEN_BULLET_SPEED,
  }
  state.bullets[#state.bullets + 1] = b
  state.events[#state.events + 1] = { kind = "shoot", x = b.x + b.w / 2, y = b.y }
end

local function killAlien(state, index)
  local a = state.aliens[index]
  table.remove(state.aliens, index)
  state.score = state.score + (ALIEN_ROWS - a.row) * 10
  state.events[#state.events + 1] = {
    kind = "kill",
    x = a.x + a.w / 2,
    y = a.y + a.h / 2,
  }
end

-- Apply bullet damage; the alien dies once its HP reaches zero.
local function damageAlien(state, index, amount)
  local a = state.aliens[index]
  a.hp = a.hp - amount
  if a.hp <= 0 then
    killAlien(state, index)
  else
    state.events[#state.events + 1] = {
      kind = "hit",
      x = a.x + a.w / 2,
      y = a.y + a.h / 2,
    }
  end
end

local function triggerGameover(state)
  local p = state.player
  state.lives = 0
  state.bullets = {}
  state.mode = "gameover"
  state.waveTimer = 0
  state.events[#state.events + 1] = {
    kind = "gameover",
    x = p.x + p.w / 2,
    y = p.y + p.h / 2,
  }
end

local function hurtPlayer(state)
  local p = state.player
  state.lives = state.lives - 1
  p.invulnerable = state.stats.invulnTime
  -- Wipe every bullet so the respawn cannot be hit by a stale shot.
  state.bullets = {}
  state.events[#state.events + 1] = {
    kind = "hurt",
    x = p.x + p.w / 2,
    y = p.y + p.h / 2,
  }
  if state.lives <= 0 then
    triggerGameover(state)
  else
    state.alienFireTimer = math.max(state.alienFireTimer, 0.8)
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
  local state = {
    mode = "title",
    score = 0,
    lives = Stats.BASE.maxLives,
    wave = 1,
    seedRng = RNG.new(seed),   -- hands out one seed per run
    rng = RNG.new(seed),       -- the current run's stream; replaced by start()
    runSeed = seed,
    modifiers = {},            -- run upgrades, applied through Stats.derive
    stats = Stats.derive(Stats.BASE, {}),
    player = {
      x = Game.WIDTH / 2 - PLAYER_W / 2,
      y = PLAYER_Y,
      w = PLAYER_W,
      h = PLAYER_H,
      invulnerable = 0,
    },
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
  state.lives = state.stats.maxLives
  state.wave = 1
  state.waveTimer = 0
  state.fireCooldown = 0
  state.player.x = Game.WIDTH / 2 - state.player.w / 2
  state.player.invulnerable = 0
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
  elseif mode == "playing" or mode == "waveclear" then
    if key == "p" then
      state.pausedFrom = mode
      state.mode = "paused"
    end
  elseif mode == "paused" then
    if key == "p" then
      state.mode = state.pausedFrom
    end
  elseif mode == "gameover" then
    if key == "r" or key == "return" or key == "enter" or key == "kpenter" or key == "space" then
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

  -- mode == "playing"
  input = input or {}
  local p = state.player
  local stats = state.stats

  if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
  if state.fireCooldown > 0 then state.fireCooldown = math.max(0, state.fireCooldown - dt) end

  local move = input.move or 0
  if move ~= 0 then
    p.x = clamp(p.x + move * stats.moveSpeed * dt, ARENA_LEFT, ARENA_RIGHT - p.w)
  end

  if input.fire and state.fireCooldown <= 0 then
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
    state.events[#state.events + 1] = {
      kind = "wave",
      x = Game.WIDTH / 2,
      y = Game.HEIGHT / 2 - 40,
    }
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

  -- Fleet reaching the player line ends the run.
  do
    local aliens = state.aliens
    for i = 1, #aliens do
      local a = aliens[i]
      if a.y + a.h >= p.y then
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

  -- Enemy shots vs the player.
  if p.invulnerable <= 0 then
    for i = #bullets, 1, -1 do
      local b = bullets[i]
      if b.owner == "alien" and overlaps(b, p) then
        table.remove(bullets, i)
        hurtPlayer(state)
        break
      end
    end
  end
end

return Game
