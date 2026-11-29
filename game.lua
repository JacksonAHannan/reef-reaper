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
-- Eating: every kill drops meat. Meat eaten is growth (experience); each
-- level gained is banked and spent at the wave's end. Dashing through a fish
-- bites it: it dies at once and drops extra meat.
--
-- Run loop: after each cleared wave the creature has a moment to catch the
-- last meat ("waveclear"), then the world holds still for the draft
-- ("draft"). Each banked level is one item pick, 1 of DRAFT_CARDS (3); after
-- a boss falls, one more pick offers rare and epic items only. Every item is
-- taken at most once a run (pool.lua; research/items-design.md). draftPick
-- takes a card, draftReroll spends one of the run's reroll charges,
-- draftSkip passes. When the picks are done the next wave's tide is chosen,
-- then it starts. Clearing wave LAST_WAVE wins the run ("victory"). A former
-- mutation evolves once its partner is held too. Stats and the shot pattern
-- are rebuilt after every pick.

local RNG = require("rng")
local Stats = require("stats")
local Waves = require("waves")
local Flight = require("flight")
local Upgrades = require("upgrades")
local Items = require("items")
local Pool = require("pool")
local Creatures = require("creatures")
local Boss = require("boss")
local Workshop = require("workshop")
local Traits = require("traits")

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
-- The creature's home band: it starts here and the formation stays above
-- ZONE_TOP. It can swim freely above the band, into the school, up to
-- DASH_CEILING (user decision: no invisible wall), but never below
-- ZONE_BOTTOM (limits for the hitbox edges).
local ZONE_TOP = 400
local ZONE_BOTTOM = 656

-- Player glob hitboxes by look: the shot_* art hitboxes at 3x.
local GLOB_SIZE = { basic = { 9, 18 }, heavy = { 15, 21 }, pierce = { 9, 24 }, spread = { 9, 9 },
                    shell = { 24, 36 } }
local RING_SPEED = 0.75                          -- Spore Storm rings, share of bulletSpeed
local PELLET_W, PELLET_H = 9, 9                  -- enemy_pellet hitbox at 3x
local PELLET_SPEED = 300
local BOLT_SPEED = 540                           -- sniper bolts

-- The dash (research/dash-feel.md): full speed on the press, easing out to
-- DASH_EXIT_SPEED at the end, then a brief planted slowdown. A press is kept
-- for DASH_BUFFER seconds, so one made just before the cooldown ends still
-- fires when it does.
local DASH_TIME = 0.17            -- seconds a dash takes
-- (The untouchable time after a dash is stats.dashGrace: longer for the Eel.)
local DASH_EXIT_SPEED = 120       -- px/second at the end of the ease-out
local DASH_RECOVER_TIME = 0.05    -- seconds of slowed movement after a dash
local DASH_RECOVER_MULT = 0.65    -- move speed during that recovery
local DASH_BUFFER = 0.1           -- seconds a Dash press waits for the cooldown
-- With a charge left, the next dash cuts into the running one once it is this
-- old (research/dash-feel.md): back-to-back
-- dashes chain at once instead of waiting out the first (the user, 2026-11-29).
local DASH_CHAIN = 0.05
local DASH_CEILING = 96           -- how high the creature can go (top edge, px), just under the HUD
local DASH_COOLDOWN_FLOOR = 0.35  -- no stack of upgrades regrows a dash faster than this
-- A dash-burst creature (the Harpoon Eel): every dash ends in a burst of
-- BURST_DAMAGE x stats.damage within stats.burstRadius. A gorge dash (primed
-- by spending a Jaw charge) bursts GORGE_RADIUS times wider and GORGE_DAMAGE
-- times harder, and swallows the shots inside.
local BURST_DAMAGE = 2
local GORGE_RADIUS, GORGE_DAMAGE = 2.2, 3
local SHIELD_CLEAR_RADIUS = 180   -- enemy shots this close vanish when a shield breaks
local BOMB_INVULN = 0.5
-- The Jaw (the player-facing name of the Bomb): a second jaw launched
-- straight up from the maw like a rocket. It flies until it meets a fish or
-- reaches JAW_RANGE, then devours every fish within stats.jawRadius of the
-- strike (each one a bite: double meat) and swallows enemy shots it touches
-- on the way. Kills grow charges, which stack up to stats.bombMax.
local JAW_SPEED = 1700            -- px/second
local JAW_RANGE = 560             -- px from the maw
local JAW_W, JAW_H = 33, 33       -- the striking head's hitbox
local JAW_RETRACT = 0.16          -- seconds the jaw takes to snap back (presentation)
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
local SCHOOL_GAP = 0.12           -- seconds between fish launching in a school's line
local SNIPER_RECOIL = 0.24
-- Refills (reinforce): from `start` s into a wave, every `every` s, about
-- `share` of the empty slots (at least 4) fly in, as flights of at most
-- `flight` fish `gap` s apart, each on its own path.
local REINFORCE = { start = 5, every = 1.3, share = 0.5, flight = 8, gap = 0.35 }
local MOTHER_Y, MOTHER_SPEED = 70, 115

-- Kill chains: each kill within stats.chainWindow of the last extends the
-- chain; longer chains multiply score, meat and Bomb charge. Losing a chitin
-- layer ends it.
local CHAIN_WINDOW = Stats.BASE.chainWindow
local CHAIN_TIERS = { { 30, 3 }, { 15, 2 }, { 5, 1.5 } }   -- {kills, multiplier}

-- Pickups: "meat", and "shield" (a chitin shard that restores one layer).
local PICKUP_SINK = { meat = 65, shield = 45 }    -- px/second, terminal sink speed
local MAX_PICKUPS = 160
local SPARE_SHARD_MEAT = 5        -- a chitin shard caught at full chitin is eaten instead

local WAVE_DELAY = 2.0            -- seconds of "waveclear" before the draft
local MAX_DT = 0.1                -- hard clamp, mirrors the UI frame clamp

-- Growth and the run. Level n needs LEVEL_K * n^2 meat. Meat per wave grows
-- roughly with the square of the wave, so total meat grows like the cube of
-- the wave, as does the total cost of levels: picks come at an even 1-2 a
-- wave, about 16 a run (research/items-design.md; measured with the bot,
-- which reached level 44-60 under the old linear 10 + 6(n - 1)).
-- Rerolls are a per-run supply. Bosses arrive in Phase 4; until then
-- clearing wave 12 wins.
local LEVEL_K = 6
-- Bites. A fish the Jaw devours drops JAW_MEAT times its meat. A dash bite
-- eats the fish whole (the user's call, 2026-11-28: a bigger reward for the
-- risk): nothing drops, and DASH_XP times its meat goes straight to growth.
local BITE = { JAW_MEAT = 2, DASH_XP = 4 }
local LAST_WAVE = Waves.LAST_DEFINED
local DRAFT_CARDS = 3             -- items offered per pick (the user: 2, then "pick three", 2026-11-29)
local REROLLS_PER_RUN = 3

-- Enemy types. w/h is the hitbox (generous: the art bodies at 3x).
--   flyer: enters along a path and can dive; anchor: warps in, never dives.
--   meat = pieces dropped on death (times the chain multiplier);
--   diveShot = chance of one aimed shot per dive; fireWeight = share of
--   formation fire; shieldChance = chance of dropping a chitin shard.
local ENEMY_TYPES = {
  drone  = { hp = 1, w = 33, h = 30, score = 50,  flyer = true, diveWeight = 1, windup = 0.15,
             diveSpeed = 250, homing = 0.6, diveShot = 0.4, fireWeight = 1, meat = 1 },
  diver  = { hp = 1, w = 33, h = 30, score = 80,  flyer = true, diveWeight = 3, windup = 0.40,
             diveSpeed = 330, homing = 1.4, diveShot = 0.7, fireWeight = 0, meat = 1 },
  plated = { hp = 3, w = 39, h = 33, score = 120, anchor = true, fireWeight = 3, meat = 2 },
  sniper = { hp = 2, w = 33, h = 33, score = 150, anchor = true, fireWeight = 0, meat = 2 },
  mothership = { hp = 4, w = 66, h = 24, score = 300, meat = 8, shieldChance = 0.4 },
  -- Phase 6. The Sporepuff is the Splitter (research/enemy-design.md 2.1 #6):
  -- a formation fish that bursts into fry when it dies. Fry swim to free
  -- slots; parasites crawl out of a parasitic elite (elites.lua). Both crawl
  -- at the creature (crawl px/s) when they have no slot, never dive or shoot.
  sporepuff = { hp = 1, w = 33, h = 33, score = 70, flyer = true, diveWeight = 1, windup = 0.3,
                diveSpeed = 220, homing = 0.5, diveShot = 0.2, fireWeight = 1, meat = 1,
                deathSpawn = { kind = "fry", n = 3 } },
  fry      = { hp = 1, w = 21, h = 21, score = 20, meat = 1, crawl = 115 },
  parasite = { hp = 1, w = 18, h = 18, score = 15, meat = 0, crawl = 80 },
}

-- Growth (Stage B). At each new depth the creature molts, the camera pulls
-- back and the world grows by Waves.WORLD_SCALE: the arena, the swimming
-- zone and the formation scale, while every creature and shot keeps its size
-- in world units. So on screen everything gets smaller and far more fish fit.
-- Enemies come back as adult and then elder forms (form = depth): tougher,
-- with one new trick each.
local FORM_HP = { 1, 1.5, 2 }             -- health multiplier: juvenile, adult, elder

-- Statuses (research/creatures-and-shots.md, "Status effects"). Venom eats HP
-- over time (scaled by glob damage, refreshed by each sting); paralysis holds
-- a fish still (no moving, diving, firing or charging; a bite pays +50%
-- meat); a frenzied fish bites its nearest neighbour, and those kills still
-- pay the player.
local VENOM_TIME, VENOM_DPS = 3, 1
local PARA_TIME, PARA_MEAT = 1.5, 1.5
local FRENZY_TIME, FRENZY_BITE_EVERY, FRENZY_RANGE, FRENZY_DAMAGE = 4, 0.5, 110, 1

-- The Deepshell (the user's design): dashing through enemy shots swallows
-- them, and each swallowed shot or dash bite stores a charge (up to
-- SHELL_MAX). A stored charge turns the next volley into one shell: a huge
-- glob that pierces everything and hits SHELL_DAMAGE times as hard.
local SHELL_MAX, SHELL_DAMAGE, SHELL_SPEED = 3, 6, 1.1

-- The Anglerfish's lures (research/creatures-and-shots.md, "Starting creatures"):
-- glowing lures orbit the creature, biting the fish they touch (each fish at
-- most every LURE_REBITE s), pulling loose fish toward them, and swallowing
-- the enemy shots they meet.
local LURE_HIT, LURE_REBITE, LURE_PULL, LURE_PULL_RANGE = 16, 0.3, 140, 120

-- Bosses (Phase 4; boss.lua): one closes each depth, after waves 4, 8 and 12.
-- Globs, dash bites, dash bursts, the Jaw and the lure all hurt its parts.
-- A dash bite or the lure bites a boss at most every BOSS.REBITE s; the Jaw
-- takes a flat BOSS.JAW_DAMAGE. A broken part spills BOSS.PART_MEAT meat; the
-- beaten boss spills its own meat and a chitin shard, and the world holds
-- BOSS.CLEAR_DELAY s so the creature can eat before the picks.
-- (One table, not locals: the main chunk is near Lua's 200-local limit.)
-- The Jaw strikes the first boss part its flight meets. Its bite there is
-- BOSS.JAW_DAMAGE times its width (stats.jawRadius over the base: the Moray's
-- and Heavy Rounds' wider jaw bites harder). A boss fight has no fish to grow
-- Jaw charges, so every BOSS.HP_PER_KILL damage to a boss counts as a kill.
-- A dash bite rebounds the creature BOSS.REBOUND px off the boss (it never
-- ends a dash inside the body), untouchable BOSS.REBOUND_SAFE s past the
-- rebound; a burst creature bursts on contact. The beaten boss bursts into a
-- cloud of BOSS.CLOUD times its meat, flung out at up to BOSS.CLOUD_SPEED.
local BOSS = { EVERY = 4, REBITE = 0.3, BITE_DAMAGE = 4, JAW_DAMAGE = 20,
               HP_PER_KILL = 4, REBOUND = 95, REBOUND_SAFE = 0.35, CLOUD = 3, CLOUD_SPEED = 420,
               PART_MEAT = 4, PART_SCORE = 250, CLEAR_DELAY = 4.0,
               -- Second Molt (Workshop): a killing blow sheds the skin
               -- instead, once per level per run; the creature is then
               -- untouchable this long.
               MOLT_INVULN = 2.0 }
local SNIPER_CHARGE_ELDER = 1.0           -- elder lanternmaws telegraph longer...
local SNIPER_FAN = math.rad(12)           -- ...and fire a 3-bolt fan
local SECOND_BOLT = 0.2                   -- adult lanternmaws fire a second bolt this much later
local PLATED_FAN = math.rad(15)           -- adult bonehelms fire a 3-pellet fan
local WAKE_EVERY, WAKE_PELLETS, WAKE_SPEED = 0.3, 3, 140   -- elder lancers' pellet wake
local DEATH_RING, DEATH_RING_SPEED = 6, 150                -- elder bonehelms die in a ring of shards

-- The world's bounds at a scale (1 = the screen).
local function makeWorld(scale)
  return {
    scale = scale, w = Game.WIDTH * scale, h = Game.HEIGHT * scale,
    left = ARENA_LEFT * scale, right = ARENA_RIGHT * scale,
    top = ARENA_TOP * scale, bottom = ARENA_BOTTOM * scale,
    zoneTop = ZONE_TOP * scale, zoneBottom = ZONE_BOTTOM * scale,
    ceiling = DASH_CEILING * scale,
    formationX = FORMATION_X * scale, formationTop = Waves.TOP * scale,
    motherY = MOTHER_Y * scale,
  }
end
Game.makeWorld = makeWorld
Game.FORM_HP = FORM_HP
Game.VENOM_TIME, Game.VENOM_DPS, Game.PARA_TIME, Game.PARA_MEAT = VENOM_TIME, VENOM_DPS, PARA_TIME, PARA_MEAT
Game.FRENZY_TIME, Game.FRENZY_BITE_EVERY, Game.FRENZY_RANGE, Game.FRENZY_DAMAGE =
  FRENZY_TIME, FRENZY_BITE_EVERY, FRENZY_RANGE, FRENZY_DAMAGE
Game.SHELL_MAX, Game.SHELL_DAMAGE = SHELL_MAX, SHELL_DAMAGE
Game.LURE_HIT, Game.LURE_REBITE, Game.LURE_PULL, Game.LURE_PULL_RANGE = LURE_HIT, LURE_REBITE, LURE_PULL, LURE_PULL_RANGE
Game.BOSS_EVERY, Game.BOSS_CLEAR_DELAY, Game.JAW_BOSS_DAMAGE = BOSS.EVERY, BOSS.CLEAR_DELAY, BOSS.JAW_DAMAGE
Game.BOSS = BOSS
Game.SNIPER_CHARGE_ELDER, Game.SECOND_BOLT = SNIPER_CHARGE_ELDER, SECOND_BOLT
Game.WAKE_PELLETS, Game.DEATH_RING = WAKE_PELLETS, DEATH_RING

Game.ARENA_LEFT, Game.ARENA_RIGHT = ARENA_LEFT, ARENA_RIGHT
Game.ZONE_TOP, Game.ZONE_BOTTOM = ZONE_TOP, ZONE_BOTTOM
Game.DASH_TIME = DASH_TIME
Game.DASH_EXIT_SPEED = DASH_EXIT_SPEED
Game.DASH_RECOVER_TIME, Game.DASH_RECOVER_MULT = DASH_RECOVER_TIME, DASH_RECOVER_MULT
Game.DASH_BUFFER = DASH_BUFFER
Game.DASH_CHAIN = DASH_CHAIN
Game.DASH_CEILING = DASH_CEILING
Game.DASH_COOLDOWN_FLOOR = DASH_COOLDOWN_FLOOR
Game.BURST_DAMAGE, Game.GORGE_RADIUS, Game.GORGE_DAMAGE = BURST_DAMAGE, GORGE_RADIUS, GORGE_DAMAGE
Game.RESCUE_WINDOW = RESCUE_WINDOW
Game.JAW_SPEED, Game.JAW_RANGE, Game.JAW_RETRACT = JAW_SPEED, JAW_RANGE, JAW_RETRACT
Game.WARP_TIME = WARP_TIME
Game.SNIPER_CHARGE = SNIPER_CHARGE
Game.CHAIN_WINDOW = CHAIN_WINDOW
Game.ENEMY_TYPES = ENEMY_TYPES
Game.LAST_WAVE = LAST_WAVE
Game.REROLLS_PER_RUN = REROLLS_PER_RUN
Game.DRAFT_CARDS = DRAFT_CARDS
Game.DASH_MEAT_MULT, Game.BITE_XP = BITE.JAW_MEAT, BITE.DASH_XP
Game.SPARE_SHARD_MEAT = SPARE_SHARD_MEAT

-- Meat needed to go from level n to n + 1.
function Game.levelNeed(n)
  return LEVEL_K * n * n
end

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
  return f.cx + slot.x0 * f.k, state.world.formationTop + slot.y0 * (1 + (f.k - 1) * 0.5)
end

local function updateFormation(state, dt)
  local f = state.formation
  f.t = f.t + dt
  f.cx = state.world.formationX + SWAY * math.sin(f.t * SWAY_RATE)
  f.k = 1 + BREATHE * math.sin(f.t * BREATHE_RATE)
end

local function newEnemy(state, kind, slot)
  local t = ENEMY_TYPES[kind]
  local form = Waves.sector(state.wave)
  local older = state.threatRules.older
  if older > 0 and form < #FORM_HP and state.rng:random() < older then form = form + 1 end
  local e = { type = kind, hp = t.hp * FORM_HP[form], w = t.w, h = t.h, slot = slot,
              form = form, state = "queued", cx = 0, cy = 0, vx = 0, vy = 0 }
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
  local R = state.threatRules
  spec.budget = math.max(#spec.slots, math.floor(spec.budget * R.budget + 0.5))
  spec.dive = spec.dive * R.dive
  spec.speed = spec.speed * R.speed
  state.spec = spec
  state.aliens = {}
  state.slots = {}
  for i, s in ipairs(spec.slots) do
    state.slots[i] = { x0 = s.x0, y0 = s.y0, row = s.row, col = s.col, type = s.type }
  end
  -- A new depth: the world grows. The creature and any sinking meat shift so
  -- they keep their place on screen (the camera pulls back around the
  -- bottom centre), and the creature molts.
  local old = state.world
  if old.scale ~= spec.scale then
    state.world = makeWorld(spec.scale)
    if not instant then
      local dx, dy = (state.world.w - old.w) / 2, state.world.h - old.h
      local p = state.player
      p.x, p.y = p.x + dx, p.y + dy
      for _, k in ipairs(state.pickups) do k.cx, k.cy = k.cx + dx, k.cy + dy end
      if spec.scale > old.scale then
        emit(state, "molt", p.x + p.w / 2, p.y + p.h / 2, { form = Waves.sector(state.wave), scale = spec.scale })
        -- Molt Husk: a lost chitin layer regrows with the new depth.
        if state.items.molt_husk and state.shields < state.stats.shieldMax then
          state.shields = state.shields + 1
          emit(state, "shieldup", p.x + p.w / 2, p.y + p.h / 2, { shields = state.shields })
        end
      end
    end
  end
  state.formation = { t = 0, cx = state.world.formationX, k = 1 }
  state.waveTime = 0
  state.budgetLeft = spec.budget - #state.slots
  state.diveTimer = spec.dive
  state.fireTimer = spec.fire + 1.0
  state.snipeTimer = (spec.snipe or 0) + 2.0
  state.reinforceTimer = 0
  state.motherAt = spec.mothership and (8 + 12 * state.rng:random()) or nil
  state.nextSchool = 0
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
  Game.makeElites(state)
end

-- The wave's elites (elites.lua): its cap, plus any a tide adds, among its
-- formation fish. The rng is drawn only when the wave has elites.
function Game.makeElites(state)
  local Elites = require("elites")
  local n = Elites.cap(state.wave, state.eliteBonus)
  if n <= 0 then return end
  local pool = {}
  for _, a in ipairs(state.aliens) do
    if a.slot and Elites.CAN[a.type] then pool[#pool + 1] = a end
  end
  local rng = state.rng
  for _ = 1, math.min(n, #pool) do
    local a = table.remove(pool, math.floor(rng:random() * #pool) + 1)
    Elites.apply(a, Elites.roll(rng, a.type))
  end
end

-- A free formation slot nearest (x, y), or nil.
function Game.nearestFreeSlot(state, x, y)
  local best, bestD
  for _, slot in ipairs(state.slots or {}) do
    if not slot.occupant then
      local sx, sy = slotPos(state, slot)
      local d = (sx - x) ^ 2 + (sy - y) ^ 2
      if not bestD or d < bestD then best, bestD = slot, d end
    end
  end
  return best
end

-- A death spawn: brood.n fish of brood.kind burst from where a died. Fry
-- swim to the nearest free slots and join the formation; the rest (and
-- parasites) crawl at the creature.
function Game.spawnBrood(state, a, brood)
  local rng = state.rng
  for i = 1, brood.n do
    local e = newEnemy(state, brood.kind, nil)
    local ang = i / brood.n * 2 * math.pi + rng:random()
    e.cx, e.cy = a.cx + math.cos(ang) * 14, a.cy + math.sin(ang) * 14
    e.vx, e.vy = math.cos(ang) * 120, math.sin(ang) * 120
    local slot = (brood.kind == "fry") and Game.nearestFreeSlot(state, e.cx, e.cy) or nil
    if slot then
      e.slot, slot.occupant, e.state = slot, e, "returning"
    else
      e.state, e.crawl = "crawling", ENEMY_TYPES[brood.kind].crawl or 80
    end
    place(e)
  end
  emit(state, "brood", a.cx, a.cy, { fish = brood.kind, n = brood.n })
end

-- Refill empty slots with flights (or warp-ins) while the budget lasts. Each
-- beat sends about half the gap, so the swarm refills as fast as it is
-- emptied: a strong build is held up by its own kill rate, never by spawns
-- (deep waves took 45 s at the least, even killing every fish on arrival).
-- It never holds more fish than the formation's slots.
local function reinforce(state, dt)
  if state.budgetLeft <= 0 or state.waveTime < REINFORCE.start then return end
  state.reinforceTimer = state.reinforceTimer - dt
  if state.reinforceTimer > 0 then return end
  state.reinforceTimer = REINFORCE.every

  local empty = {}
  for _, slot in ipairs(state.slots) do
    if not slot.occupant then empty[#empty + 1] = slot end
  end
  if #empty == 0 then return end
  for i = #empty, 2, -1 do                       -- seeded shuffle
    local j = state.rng:random(i)
    empty[i], empty[j] = empty[j], empty[i]
  end
  local n = math.min(math.max(4, math.ceil(#empty * REINFORCE.share)), #empty, state.budgetLeft)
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
    for k = 0, math.ceil(#flyers / REINFORCE.flight) - 1 do
      local flight = {}
      for j = k * REINFORCE.flight + 1, math.min(#flyers, (k + 1) * REINFORCE.flight) do flight[#flight + 1] = flyers[j] end
      local path = Flight.ENTRY_NAMES[state.rng:random(#Flight.ENTRY_NAMES)]
      queueFlight(state, flight, path, side, state.waveTime + k * REINFORCE.gap)
      side = -side
    end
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

-- Enemy shots on screen at once. It climbs steeply so late waves become a
-- bullet hell (8 at wave 1, 52 at wave 12); it is only a ceiling against
-- runaway counts.
local function maxAlienBullets(state)
  return 8 + 4 * (state.wave - 1)
end

-- One player glob, centred on cx with its top edge at top. Piercing globs
-- remember whom they hit so they never hit the same enemy twice.
local function addGlob(state, cx, top, vx, vy, look, damageMul)
  local size = GLOB_SIZE[look]
  local pierce = state.weapon.pierce + Traits.extraPierce(state)
  local b = {
    x = cx - size[1] / 2, y = top, w = size[1], h = size[2],
    owner = "player", look = look,
    vx = vx, vy = vy,
    damage = state.stats.damage * Traits.damageMul(state) * (state.weapon.globDamage or 1) * (damageMul or 1),
    pierce = pierce, hits = (pierce > 0) and {} or nil,
  }
  Traits.decorateGlob(state, b)               -- the phase 2 glob items (b.mods)
  state.bullets[#state.bullets + 1] = b
  return b
end

-- Every maw spits straight up, and Spore Sacs' angled globs leave once from
-- the centre: extra shots add, never multiply (Twin Maws plus Spore Sacs
-- spit 4; research/items-design.md).
local function firePlayerVolley(state)
  local p, w = state.player, state.weapon
  local cx = p.x + p.w / 2
  local speed = state.stats.bulletSpeed
  local straightTop, fanTop = p.y - GLOB_SIZE[w.look][2], p.y - GLOB_SIZE.spread[2]
  for _, dx in ipairs(w.barrels) do
    addGlob(state, cx + dx, straightTop, 0, -speed, w.look)
  end
  for _, a in ipairs(w.fan) do
    addGlob(state, cx, fanTop, math.sin(a) * speed, -math.cos(a) * speed, "spread")
  end
  Traits.spent(state)
  emit(state, "shoot", cx, p.y, { owner = "player" })
end

-- The Deepshell stores a charge (capped at SHELL_MAX).
local function addShell(state, x, y)
  if (state.shellCharges or 0) >= SHELL_MAX then return end
  state.shellCharges = (state.shellCharges or 0) + 1
  emit(state, "absorb", x, y, { charges = state.shellCharges })
end

-- One shell from the maw: huge, piercing everything, SHELL_DAMAGE x damage.
local function fireShell(state)
  local p = state.player
  local cx = p.x + p.w / 2
  local size = GLOB_SIZE.shell
  state.shellCharges = state.shellCharges - 1
  state.bullets[#state.bullets + 1] = {
    x = cx - size[1] / 2, y = p.y - size[2], w = size[1], h = size[2],
    owner = "player", look = "shell", shell = true,
    vx = 0, vy = -state.stats.bulletSpeed * SHELL_SPEED,
    damage = state.stats.damage * SHELL_DAMAGE * Traits.damageMul(state)
      * (Items.PEARL_HIT[Items.tier(state.items, "pearl_gullet")] or 1),
    pierce = math.huge, hits = {},
  }
  emit(state, "shell", cx, p.y, { charges = state.shellCharges })
end

-- A ring of n globs bursting out of the creature in every direction (Spore
-- Storm's 12, Spore Pod's 8).
local function fireSporeRing(state, n)
  local cx, cy = playerCenter(state)
  local speed = state.stats.bulletSpeed * RING_SPEED
  for i = 0, n - 1 do
    local a = i / n * 2 * math.pi
    addGlob(state, cx, cy - GLOB_SIZE.spread[2] / 2, math.sin(a) * speed, -math.cos(a) * speed, "spread")
  end
  emit(state, "sporering", cx, cy)
end

-- (tx, ty) turned by ang radians around (x, y).
local function rotateAim(x, y, tx, ty, ang)
  local dx, dy = tx - x, ty - y
  local c, s = math.cos(ang), math.sin(ang)
  return x + dx * c - dy * s, y + dx * s + dy * c
end

-- An enemy shot from (x, y) toward (tx, ty), or straight down when no target.
local function fireAlien(state, x, y, tx, ty, speed, kind)
  speed = speed * state.threatRules.shotSpeed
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

-- Kills grow Jaw charges: bombCharge is the progress (0..1) toward the next
-- one, bombCharges the whole charges held (up to stats.bombMax).
local function addBombCharge(state, amount)
  local max = state.stats.bombMax
  if state.bombCharges >= max then
    state.bombCharge = 0
    return
  end
  state.bombCharge = state.bombCharge + amount
  -- 30 steps of 1/30 sum to 0.9999999999999999, so snap within rounding error.
  while state.bombCharge >= 1 - 1e-9 and state.bombCharges < max do
    state.bombCharge = math.max(0, state.bombCharge - 1)
    if state.bombCharge < 1e-9 then state.bombCharge = 0 end
    state.bombCharges = state.bombCharges + 1
    local x, y = playerCenter(state)
    emit(state, "bombready", x, y, { charges = state.bombCharges })
  end
  if state.bombCharges >= max then state.bombCharge = 0 end
end

-- src is the enemy type a piece of meat was torn from (its art shows it).
local function spawnPickup(state, kind, x, y, src)
  if #state.pickups >= MAX_PICKUPS then return end
  local rng = state.rng
  state.pickups[#state.pickups + 1] = {
    kind = kind, cx = x, cy = y, src = src,
    vx = (rng:random() * 2 - 1) * 70, vy = -50 - rng:random() * 50,   -- pop, then sink
    t = 0, phase = rng:random() * 6.2831853,
  }
end

-- Remove a dead enemy and pay out: chain, score, Bomb charge and meat. bite
-- is true for a Jaw kill (BITE.JAW_MEAT times the meat drops) or "dash" for a
-- dash bite: then nothing drops, and this returns the fish's meat for the
-- caller to feed to the creature whole.
local function killAlien(state, index, bite)
  local a = state.aliens[index]
  table.remove(state.aliens, index)
  a.dead = true
  if a.slot and a.slot.occupant == a then a.slot.occupant = nil end
  local t = ENEMY_TYPES[a.type]

  local before = chainMultiplier(state.chain)
  state.chain = state.chain + 1
  state.chainTimer = state.stats.chainWindow
  local run = state.run
  run.kills = run.kills + 1
  if bite then run.bites = run.bites + 1 end
  if state.chain > run.bestChain then run.bestChain = state.chain end
  local mult = chainMultiplier(state.chain)
  if mult > before then emit(state, "combo", a.cx, a.cy, { mult = mult, chain = state.chain }) end

  local diving = (a.state == "diving" or a.state == "windup" or a.state == "returning")
  state.score = state.score + math.floor(t.score * (diving and 2 or 1) * mult * (a.worthMul or 1))
  emit(state, "kill", a.cx, a.cy, { type = a.type, diving = diving, bite = bite or false })
  addBombCharge(state, mult / state.stats.bombKills)

  local held = (bite and a.para) and PARA_MEAT or 1      -- a paralysed fish bitten pays more
  local worth = (t.meat or 0) * mult * held * (a.worthMul or 1)
  if bite ~= "dash" then
    local n = math.floor(worth * (bite and BITE.JAW_MEAT or 1) + 0.5)
    for _ = 1, n do spawnPickup(state, "meat", a.cx, a.cy, a.type) end
  end
  if t.shieldChance and state.rng:random() < t.shieldChance * state.threatRules.shard then
    spawnPickup(state, "shield", a.cx, a.cy)
  end

  -- Elder bonehelms die in a ring of slow bone shards.
  if a.type == "plated" and (a.form or 1) >= 3 then
    for i = 0, DEATH_RING - 1 do
      local ang = i / DEATH_RING * 2 * math.pi
      fireAlien(state, a.cx + math.sin(ang) * 20, a.cy + math.cos(ang) * 20,
        a.cx + math.sin(ang) * 100, a.cy + math.cos(ang) * 100, DEATH_RING_SPEED)
    end
  end

  local brood = a.deathSpawn or t.deathSpawn
  if brood then Game.spawnBrood(state, a, brood) end

  -- Spore Pod: every Nth kill bursts a ring of globs.
  if state.items.spore_pod then
    state.sporeKills = state.sporeKills + 1
    if state.sporeKills >= Items.SPORE_POD_EVERY[Items.tier(state.items, "spore_pod")] then
      state.sporeKills = 0
      fireSporeRing(state, Items.SPORE_POD_GLOBS)
    end
  end
  Traits.onKill(state, a, bite)
  return worth
end

-- Apply damage; the enemy dies once its HP reaches zero. Damage can be
-- fractional, so a rounding-error sliver of HP counts as zero.
local function damageAlien(state, index, amount)
  local a = state.aliens[index]
  a.hp = a.hp - amount * (a.taken or 1) * Traits.hitMul(state, a)   -- phase 5 (arsenal.lua)
  if a.hp <= 1e-9 then
    killAlien(state, index)
  else
    Traits.onAnyHit(state, a)                  -- Rending Teeth
    emit(state, "hit", a.cx, a.cy, { type = a.type, enemy = a })
  end
end

-- Enemies that can be shot or rammed right now.
local function isSolid(a)
  return a.state ~= "queued" and a.state ~= "warping"
end

-- The nearest other solid, living enemy within range of a, or nil.
local function nearestOther(state, a, range)
  local best, bestD = nil, range * range
  local aliens = state.aliens
  for i = 1, #aliens do
    local o = aliens[i]
    if o ~= a and not o.dead and o.hp > 1e-9 and isSolid(o) then
      local dx, dy = o.cx - a.cx, o.cy - a.cy
      local d = dx * dx + dy * dy
      if d < bestD then best, bestD = o, d end
    end
  end
  return best
end

-- One tick of an enemy's statuses. Venom and frenzied bites only take HP;
-- stepWorld resolves the deaths after its enemy loop. Returns true while the
-- enemy is paralysed (it then skips its update: no moving, diving, firing or
-- charging).
local function tickStatus(state, a, dt)
  if a.venom then
    a.venom = a.venom - dt
    a.hp = a.hp - (a.venomDps or VENOM_DPS) * dt
    if a.venom <= 0 then a.venom, a.venomDps = nil, nil end
  end
  if a.frenzy then
    a.frenzy = a.frenzy - dt
    a.frenzyCD = (a.frenzyCD or 0) - dt
    if a.frenzyCD <= 0 then
      a.frenzyCD = FRENZY_BITE_EVERY
      local target = nearestOther(state, a, FRENZY_RANGE)
      if target then
        target.hp = target.hp - FRENZY_DAMAGE
        emit(state, "frenzybite", target.cx, target.cy, { enemy = target })
      end
    end
    if a.frenzy <= 0 then a.frenzy, a.frenzyCD = nil, nil end
  end
  if a.para then
    a.para = a.para - dt
    if a.para > 0 then return true end
    a.para = nil
  end
  return false
end

-- A sting from a stinging creature's glob (creatures.lua `sting`): venom,
-- a chance to paralyse, and every frenzyAt-th sting sends the fish into a
-- frenzy. The mothership cannot be paralysed (it would stop mid-crossing).
local function stingFish(state, e)
  local s = state.sting
  e.venom = s.venom or VENOM_TIME
  e.venomDps = VENOM_DPS * state.stats.damage * (s.dpsMul or 1)
  e.stings = (e.stings or 0) + 1
  if s.frenzyAt and e.stings >= s.frenzyAt and not e.frenzy then
    e.stings = 0
    e.frenzy, e.frenzyCD = FRENZY_TIME, 0.15
    emit(state, "frenzy", e.cx, e.cy, { enemy = e })
  end
  if s.para and e.type ~= "mothership" and state.rng:random() < s.para then
    e.para = PARA_TIME
    emit(state, "paralyse", e.cx, e.cy, { enemy = e })
  end
end
Game.stingFish = stingFish
Game.killAlienForTest = function(state, index, bite) killAlien(state, index, bite) end

-- Broad phase for the shot pass: a uniform grid of the solid enemies, built
-- once per tick, so each glob tests only the enemies in its cells instead of
-- every enemy (globs x enemies is what grows in a bullet hell). Cells are
-- clamped to the world, so off-world enemies share the edge cells; clamping
-- keeps overlapping boxes in a shared cell. Scratch tables are reused.
local GRID_CELL = 64
-- Below this many player globs in flight, scanning every enemy is cheaper
-- than building the grid (measured with the wave-12 frame benchmark: ~10
-- globs vs 127 enemies ran 40% slower on the grid; ~460 ran 35% faster).
local GRID_MIN_GLOBS = 24
local grid = { cols = 1, rows = 1, cells = {}, counts = {}, used = {}, nUsed = 0 }

-- First and last cell covering [lo, lo + size] on an axis of n cells.
local function cellSpan(lo, size, n)
  local c0, c1 = math.floor(lo / GRID_CELL), math.floor((lo + size) / GRID_CELL)
  if c0 < 0 then c0 = 0 elseif c0 >= n then c0 = n - 1 end
  if c1 < 0 then c1 = 0 elseif c1 >= n then c1 = n - 1 end
  return c0, c1
end

-- Index every solid enemy. a.gridIndex records its place in state.aliens.
local function gridBuild(state)
  local cells, counts, used = grid.cells, grid.counts, grid.used
  for k = 1, grid.nUsed do
    local key, list = used[k], cells[used[k]]
    for m = 1, counts[key] do list[m] = nil end
    counts[key] = 0
  end
  grid.nUsed = 0
  local W = state.world
  local cols, rows = math.floor(W.w / GRID_CELL) + 1, math.floor(W.h / GRID_CELL) + 1
  grid.cols, grid.rows = cols, rows
  local aliens = state.aliens
  for i = 1, #aliens do
    local a = aliens[i]
    a.gridIndex = i
    if isSolid(a) then
      local c0, c1 = cellSpan(a.x, a.w, cols)
      local r0, r1 = cellSpan(a.y, a.h, rows)
      for r = r0, r1 do
        for c = c0, c1 do
          local key = r * cols + c + 1
          local n = counts[key] or 0
          if n == 0 then
            grid.nUsed = grid.nUsed + 1
            used[grid.nUsed] = key
            if not cells[key] then cells[key] = {} end
          end
          n = n + 1
          counts[key] = n
          cells[key][n] = a
        end
      end
    end
  end
end

-- The enemy a scan of the whole list would hit first (the lowest index) that
-- the glob overlaps and has not already pierced, or nil.
local function gridFirstHit(b)
  local cols, counts, cells = grid.cols, grid.counts, grid.cells
  local c0, c1 = cellSpan(b.x, b.w, cols)
  local r0, r1 = cellSpan(b.y, b.h, grid.rows)
  local hits = b.hits
  local best, bestIndex = nil, math.huge
  for r = r0, r1 do
    for c = c0, c1 do
      local key = r * cols + c + 1
      local n = counts[key] or 0
      if n > 0 then
        local list = cells[key]
        for m = 1, n do
          local a = list[m]
          if a.gridIndex < bestIndex and not a.dead and not (hits and hits[a]) and overlaps(b, a) then
            best, bestIndex = a, a.gridIndex
          end
        end
      end
    end
  end
  return best
end

-- The same choice without the grid, for few globs: the first solid enemy in
-- the list that the glob overlaps and has not pierced, and its index.
local function scanFirstHit(aliens, b)
  local hits = b.hits
  for j = 1, #aliens do
    local a = aliens[j]
    if isSolid(a) and not (hits and hits[a]) and overlaps(b, a) then return a, j end
  end
  return nil
end

-- An enemy's current index. Kills during the shot pass only shift later
-- enemies down, so it sits at or below the index the grid recorded.
local function alienIndex(aliens, a)
  local k = math.min(a.gridIndex, #aliens)
  while k > 0 and aliens[k] ~= a do k = k - 1 end
  return k
end

local splashList, splashStamp = {}, 0
local function byGridIndexDesc(x, y) return x.gridIndex > y.gridIndex end

-- Skewer: a hit splashes acid on every other enemy near the one hit. Only
-- the grid cells around it are searched; they are damaged from the end of
-- the list backwards, the order a full scan used.
local function splashAcid(state, target, damage)
  local R = Upgrades.SKEWER_RADIUS
  local r2 = R * R
  splashStamp = splashStamp + 1
  local n = 0
  local cols, counts, cells = grid.cols, grid.counts, grid.cells
  local c0, c1 = cellSpan(target.cx - R, 2 * R, cols)
  local r0, r1 = cellSpan(target.cy - R, 2 * R, grid.rows)
  for r = r0, r1 do
    for c = c0, c1 do
      local key = r * cols + c + 1
      local cnt = counts[key] or 0
      if cnt > 0 then
        local list = cells[key]
        for m = 1, cnt do
          local a = list[m]
          if a ~= target and not a.dead and a.splashStamp ~= splashStamp then
            a.splashStamp = splashStamp
            local dx, dy = a.cx - target.cx, a.cy - target.cy
            if dx * dx + dy * dy <= r2 then
              n = n + 1
              splashList[n] = a
            end
          end
        end
      end
    end
  end
  if n > 1 then table.sort(splashList, byGridIndexDesc) end
  local aliens = state.aliens
  for k = 1, n do
    local a = splashList[k]
    splashList[k] = nil
    if not a.dead then damageAlien(state, alienIndex(aliens, a), damage * Upgrades.SKEWER_SPLASH) end
  end
  emit(state, "splash", target.cx, target.cy)
end

-- Drop spent bullets in one pass, keeping the rest in order.
local function dropSpent(bullets)
  local n, j = #bullets, 0
  for i = 1, n do
    local b = bullets[i]
    if not b.spent then
      j = j + 1
      bullets[j] = b
    end
  end
  for i = j + 1, n do bullets[i] = nil end
end

-- Meat eaten, scaled by meatMult (fractions carry over to the next piece, so
-- +20% pays one extra every fifth piece). Meat is growth: each level reached
-- is banked for the wave's end. Returns the whole meat gained.
local function gainMeat(state, amount)
  state.meatCarry = state.meatCarry + amount * state.stats.meatMult * state.threatRules.meat * state.tideRules.meat
  local whole = math.floor(state.meatCarry + 1e-9)
  state.meatCarry = math.max(0, state.meatCarry - whole)
  state.meat = state.meat + whole
  state.xp = state.xp + whole
  while state.xp >= Game.levelNeed(state.level) do
    state.xp = state.xp - Game.levelNeed(state.level)
    state.level = state.level + 1
    state.levelsBanked = state.levelsBanked + 1
    local x, y = playerCenter(state)
    emit(state, "levelup", x, y, { level = state.level, banked = state.levelsBanked })
  end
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
  state.jaw = nil
  state.mode = "gameover"
  state.waveTimer = 0
  state.run.result = "dead"
  state.corpse, state.deathT = { x = x, y = y }, 0
  emit(state, "gameover", x, y)
end

-- The fish swarm in to eat the dead creature (the user's idea, 2026-11-29).
-- For Game.DEATH_TIME after a death (the run is already over), every fish in
-- the water darts to its own spot circling the corpse and mills there,
-- feeding; then the world holds still under the summary. A crossing
-- mothership keeps going. (main.lua breaks the body into chunks that the
-- feeders eat, and holds the summary back until the feeding ends.)
Game.DEATH_TIME = 2.4
function Game.stepFeeding(state, dt)
  state.deathT = state.deathT + dt
  local c, rng, t = state.corpse, state.rng, state.deathT
  for _, a in ipairs(state.aliens) do
    if a.type == "mothership" then
      a.cx = a.cx + (a.vx or 0) * dt
      place(a)
    elseif isSolid(a) then
      local f = a.feed
      if not f then
        f = { ang = rng:random() * 2 * math.pi, rad = 14 + rng:random() * 26, speed = 230 + rng:random() * 170,
              spin = ((rng:random() < 0.5) and -1 or 1) * (1.5 + rng:random()) }
        a.feed, a.state = f, "feeding"
      end
      local ang = f.ang + f.spin * t
      local dx = c.x + math.cos(ang) * f.rad - a.cx
      local dy = c.y + math.sin(ang) * f.rad * 0.7 - a.cy
      local d = math.sqrt(dx * dx + dy * dy)
      local vx, vy = 0, 0
      if d > 1e-6 and dt > 0 then
        local sp = math.min(f.speed, d / dt)
        vx, vy = dx / d * sp, dy / d * sp
      end
      local k = math.min(1, dt * 6)
      a.vx = (a.vx or 0) + (vx - (a.vx or 0)) * k
      a.vy = (a.vy or 0) + (vy - (a.vy or 0)) * k
      a.cx, a.cy = a.cx + a.vx * dt, a.cy + a.vy * dt
      place(a)
    end
  end
end

-- A killing blow: a Second Molt sheds the skin and the creature lives on
-- (no chitin, untouchable for a moment, the shots around it swallowed);
-- otherwise the run ends.
local function fatalHit(state)
  if (state.molts or 0) <= 0 then
    triggerGameover(state)
    return
  end
  state.molts = state.molts - 1
  local p = state.player
  local x, y = playerCenter(state)
  state.mode, state.rescueTimer = "playing", 0
  p.invulnerable = math.max(p.invulnerable, BOSS.MOLT_INVULN)
  clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS * 2)
  emit(state, "secondmolt", x, y, { left = state.molts })
end

-- Living Carapace's burst: clears every enemy shot and damages enemies near
-- the creature. It never touches the Jaw's charges.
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

  p.invulnerable = math.max(p.invulnerable, rescue and RESCUE_INVULN or BOMB_INVULN)
  emit(state, "bomb", cx, cy, { radius = r, rescue = rescue or false, free = free or false })
end

local function hurtPlayer(state)
  if state.devGod then return end              -- the dev cheat (dev.lua)
  if Traits.phantom(state) then return end     -- Phantom: the wave's first hit passes through
  local p = state.player
  local x, y = playerCenter(state)
  state.chain, state.chainTimer = 0, 0
  if state.shields > 0 then
    state.shields = state.shields - 1
    p.invulnerable = state.stats.invulnTime
    clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS * (((state.upgrades.evasive or 0) > 0) and 2 or 1))
    emit(state, "shieldbreak", x, y, { left = state.shields })
    Traits.onCrack(state)                       -- Living Reef
    if state.weapon.carapace then detonateBomb(state, false, true) end
  elseif state.bombCharges >= 1 then
    state.mode = "rescue"
    state.rescueTimer = Traits.rescueWindow(state, RESCUE_WINDOW)
    emit(state, "rescue", x, y)
  else
    fatalHit(state)
  end
end

-- ---------------------------------------------------------------------------
-- Bosses: boss.lua runs the parts and patterns; this wires them into the run
-- ---------------------------------------------------------------------------

-- Whether the wave just cleared closes a depth whose boss is not yet fought.
local function bossDue(state)
  return state.wave % BOSS.EVERY == 0 and state.bossWave ~= state.wave
end

local function startBoss(state)
  local kind = Boss.forDepth(Waves.sector(state.wave))
  local b = Boss.new(kind, state.world)
  for _, part in ipairs(b.list) do
    part.hp = part.hp * state.threatRules.bossHp
    part.max = part.hp
  end
  state.boss, state.bossWave, state.bossShots = b, state.wave, 0
  -- Fresh re-bite timers: they count in waveTime, which the next wave resets,
  -- so a long earlier fight's timers must not lock this boss's bites.
  state.bossBiteAt = {}
  state.aliens, state.bullets = {}, {}
  state.budgetLeft, state.motherAt, state.motherDone = 0, nil, true
  state.dashBuffer = 0
  state.mode = "playing"
  -- What the boss sees and does (made once per fight).
  state.bossCtx = {
    world = state.world, pelletSpeed = PELLET_SPEED * state.threatRules.shotSpeed, px = 0, py = 0,
    fire = function(x, y, ang, speed)
      local bs = state.bullets
      bs[#bs + 1] = { x = x - PELLET_W / 2, y = y - PELLET_H / 2, w = PELLET_W, h = PELLET_H,
        owner = "alien", kind = "pellet", vx = math.cos(ang) * speed, vy = math.sin(ang) * speed }
      state.bossShots = state.bossShots + 1
    end,
    emit = function(kind2, x, y, extra) emit(state, kind2, x, y, extra) end,
  }
  emit(state, "bossenter", b.cx, state.world.top + 120, { kind = kind, name = b.def.name })
end

local function bossDefeated(state)
  local b = state.boss
  local x, y = b.cx, b.cy
  state.boss, state.bossCtx = nil, nil
  state.score = state.score + b.def.score
  state.run.bosses = (state.run.bosses or 0) + 1
  state.bossPickDue = true                 -- its pick: rare and epic items only
  state.run.beaten = state.run.beaten or {}
  state.run.beaten[b.kind] = true
  -- A big cloud of meat bursts out of it in every direction.
  local rng = state.rng
  for _ = 1, b.def.meat * BOSS.CLOUD do
    if #state.pickups >= MAX_PICKUPS then break end
    spawnPickup(state, "meat", x + (rng:random() * 2 - 1) * 40, y + (rng:random() * 2 - 1) * 30, "mothership")
    local k = state.pickups[#state.pickups]
    local ang, v = rng:random() * 2 * math.pi, BOSS.CLOUD_SPEED * (0.25 + 0.75 * rng:random())
    k.vx, k.vy = math.cos(ang) * v, math.sin(ang) * v
  end
  spawnPickup(state, "shield", x, y)
  addBombCharge(state, 1)
  state.jaw = nil
  clearEnemyBullets(state)
  state.mode = "waveclear"
  state.waveTimer = BOSS.CLEAR_DELAY
  emit(state, "bossdead", x, y, { kind = b.kind, name = b.def.name, boss = b })
end

-- Hurt one boss part. Returns Boss.damage's result.
local function hitBoss(state, part, amount)
  local b = state.boss
  local px, py, pw, ph = Boss.box(b, part)
  local x, y = px + pw / 2, py + ph / 2
  local hp0 = part.hp
  local r = Boss.damage(b, part, amount * Traits.bossHitMul(state))   -- Giant's Bane
  if r ~= "blocked" then
    addBombCharge(state, (hp0 - part.hp) / BOSS.HP_PER_KILL / state.stats.bombKills)
  end
  if r == "blocked" then
    emit(state, "bossblock", x, y)
  elseif r == "hit" then
    emit(state, "bosshit", x, y, { part = part.id })
  elseif r == "part" then
    state.score = state.score + BOSS.PART_SCORE
    for _ = 1, BOSS.PART_MEAT do spawnPickup(state, "meat", x, y, "mothership") end
    emit(state, "bosspart", x, y, { part = part.id, boss = b })
  else
    bossDefeated(state)
  end
  return r
end

-- A bite on whatever boss part the box touches, at most every BOSS.REBITE s
-- per biter (key: "dash", or a lure's number, so more lures bite more).
-- Returns the part it bit and that part's centre (taken before the bite,
-- which may beat the boss), or nil.
local function biteBoss(state, x, y, w, h, amount, key)
  local b = state.boss
  if not b then return nil end
  local at = state.bossBiteAt or {}
  state.bossBiteAt = at
  if state.waveTime < (at[key] or -1) then return nil end
  local part = Boss.hitTest(b, x, y, w, h)
  if not part then return nil end
  at[key] = state.waveTime + BOSS.REBITE
  local px, py, pw, ph = Boss.box(b, part)
  hitBoss(state, part, amount)
  return part, px + pw / 2, py + ph / 2
end

-- One tick of the boss: move, telegraph and fire.
local function updateBoss(state, dt)
  local b = state.boss
  if not b then return end
  local ctx = state.bossCtx
  ctx.px, ctx.py = playerCenter(state)
  state.bossShots = 0
  Boss.update(b, dt * state.threatRules.bossTempo, ctx)
  if state.bossShots > 0 then
    emit(state, "bossfire", b.cx, b.cy, { n = state.bossShots })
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
  p.dashSafe = DASH_TIME + state.stats.dashGrace
  p.dashGhosts = 1
  p.recover = 0
  -- Spend a charge; it starts regrowing at once, on its own timer.
  state.dashCharges = state.dashCharges - 1
  state.dashRegen[#state.dashRegen + 1] = state.stats.dashCooldown
  state.dashCooldown = Game.nextDashRegen(state)
  local x, y = playerCenter(state)
  emit(state, "dash", x, y, { dirX = dx, dirY = dy })
  emit(state, "dashghost", x, y, { dirX = dx, dirY = dy })
  -- Ink Gland: an ink cloud where the dash began wipes nearby enemy shots.
  if state.items.ink_gland then
    local r = Items.INK_RADIUS[Items.tier(state.items, "ink_gland")]
    clearEnemyBullets(state, x, y, r)
    emit(state, "ink", x, y, { radius = r })
  end
  Traits.onDash(state)
end

-- The soonest a spent dash charge regrows (0 when none is regrowing), and
-- the index of the one furthest off.
function Game.nextDashRegen(state)
  local soonest
  for _, t in ipairs(state.dashRegen) do
    if not soonest or t < soonest then soonest = t end
  end
  return soonest or 0
end
function Game.slowestDashRegen(state)
  local at, most = nil, -1
  for i, t in ipairs(state.dashRegen) do
    if t > most then at, most = i, t end
  end
  return at
end

local function movePlayer(state, dt, input)
  local p = state.player
  local W = state.world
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
    if p.dashTimer <= 0 then
      -- A rebound already burst on contact, so its end does not.
      p.recover, p.dashEnded, p.rebound = DASH_RECOVER_TIME, not p.rebound, nil
    end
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
  -- Anywhere from just under the HUD to the bottom of the home band: up into
  -- the school if it dares.
  p.x = clamp(p.x, W.left, W.right - p.w)
  p.y = clamp(p.y, W.ceiling, W.zoneBottom - p.h)
end

-- Eat pickup i: meat is growth; a chitin shard restores a layer (or is
-- eaten as meat when every layer is whole).
local function eatPickup(state, i)
  local k = table.remove(state.pickups, i)
  if k.kind == "shield" then
    if state.shields < state.stats.shieldMax then
      state.shields = state.shields + 1
      emit(state, "shieldup", k.cx, k.cy, { shields = state.shields })
    else
      emit(state, "pickup", k.cx, k.cy, { kind = "shield", meat = gainMeat(state, SPARE_SHARD_MEAT) })
    end
  else
    local meat = gainMeat(state, 1)
    emit(state, "pickup", k.cx, k.cy, { kind = "meat", meat = meat, src = k.src })
    Traits.onEat(state, meat)
  end
end

-- Pickups sink like debris in water; swimming through one eats it. With Lure
-- Light, meat within a wider ring drifts toward the creature.
local function updatePickups(state, dt)
  local px, py = playerCenter(state)
  local r2 = state.stats.pickupRadius ^ 2
  local lure = state.items.lure_light
  local pull2 = (state.stats.pickupRadius * (Items.LURE_RANGE[Items.tier(state.items, "lure_light")] or 1)) ^ 2
  local list = state.pickups
  for i = #list, 1, -1 do
    local k = list[i]
    k.t = k.t + dt
    k.vy = k.vy + (PICKUP_SINK[k.kind] - k.vy) * math.min(1, dt * 2.5)
    k.vx = k.vx * (1 - math.min(1, dt * 2))
    k.cx = k.cx + (k.vx + math.sin(k.t * 3 + k.phase) * 14) * dt
    k.cy = k.cy + k.vy * dt
    local dx, dy = k.cx - px, k.cy - py
    local d2 = dx * dx + dy * dy
    if lure and k.kind == "meat" and d2 <= pull2 and d2 > 1e-6 then
      local d = math.sqrt(d2)
      local step = math.min(d, Items.LURE_SPEED * dt)
      k.cx, k.cy = k.cx - dx / d * step, k.cy - dy / d * step
      dx, dy = k.cx - px, k.cy - py
      d2 = dx * dx + dy * dy
    end
    if d2 <= r2 then
      eatPickup(state, i)
    elseif k.cy > state.world.bottom + 10 then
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
    local k = state.world.scale                       -- entry paths are drawn for the screen
    for _, wp in ipairs(wps) do wp[1], wp[2] = wp[1] * k, wp[2] * k end
    e.state = "entering"
    e.cx, e.cy, e.vx, e.vy = sx * k, sy * k, 0, 0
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
    e.school, e.leader, e.diveWps = nil, nil, nil
  elseif d < HOME_SNAP then
    local step = math.min(d, speed * dt)
    e.vx, e.vy = dx / d * speed, dy / d * speed
    e.cx, e.cy = e.cx + dx / d * step, e.cy + dy / d * step
  else
    Flight.steer(e, tx, ty, speed, HOME_TURN, dt)
  end
end

local function copyWaypoints(list)
  local out = {}
  for i, wp in ipairs(list) do out[i] = { wp[1], wp[2], track = wp.track } end
  return out
end

-- A dive: a hook, a swing, a run at the ship and out the bottom. A school
-- follower flies its leader's path (as it was at launch), so the school
-- strings out in a line behind it.
local function startDive(state, e)
  local t = ENEMY_TYPES[e.type]
  local px, py = playerCenter(state)
  local side = (px < e.cx) and -1 or 1
  e.state = "diving"
  e.shot = false
  e.looped, e.wakes, e.wakeTimer = false, 0, WAKE_EVERY
  if e.leader and e.leader.diveWps then
    e.wps = copyWaypoints(e.leader.diveWps)
  else
    e.wps = {
      { e.cx - side * 50, e.cy + 40 },                 -- a small hook away first
      { e.cx + side * 110, e.cy + 150 },
      { px, math.max(py, e.cy + 80), track = true },  -- toward the creature, at its height
      { px + side * 90, state.world.h + 60 },          -- and out the bottom
    }
    e.diveWps = copyWaypoints(e.wps)
  end
  e.wp, e.vx, e.vy = 1, 0, 1
  e.speed = t.diveSpeed * state.spec.speed * (e.diveSpeedMul or 1)
  emit(state, "dive", e.cx, e.cy, { type = e.type })
end

local function updateEnemy(state, e, dt)
  if e.slowT then                          -- Blood in the Water: half speed in a pool
    e.slowT = e.slowT - dt
    if e.slowT <= 0 then e.slowT = nil end
    dt = dt * Items.BLOOD_SLOW
  end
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
        local x, y = e.cx, e.cy + e.h / 2
        fireAlien(state, x, y, e.aimX, e.aimY, BOLT_SPEED, "bolt")
        if e.fan then
          for _, ang in ipairs({ -SNIPER_FAN, SNIPER_FAN }) do
            local tx, ty = rotateAim(x, y, e.aimX, e.aimY, ang)
            fireAlien(state, x, y, tx, ty, BOLT_SPEED, "bolt")
          end
        elseif e.form >= 2 then
          e.secondBolt = SECOND_BOLT
        end
      end
    end
    if e.secondBolt then
      e.secondBolt = e.secondBolt - dt
      if e.secondBolt <= 0 then
        e.secondBolt = nil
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
    -- Elder lancers leave a short wake of slow pellets.
    if e.type == "diver" and e.form >= 3 and e.wakes < WAKE_PELLETS
       and e.cy > 0 and e.cy < state.world.zoneBottom then
      e.wakeTimer = e.wakeTimer - dt
      if e.wakeTimer <= 0 then
        e.wakeTimer, e.wakes = WAKE_EVERY, e.wakes + 1
        if countAlienBullets(state) < maxAlienBullets(state) then
          fireAlien(state, e.cx, e.cy + e.h / 2, nil, nil, WAKE_SPEED)
        end
      end
    end
    if not e.shot and e.cy >= 300 * state.world.scale and e.vy > 0 then
      e.shot = true
      if state.rng:random() < t.diveShot and countAlienBullets(state) < maxAlienBullets(state) then
        local px, py = playerCenter(state)
        fireAlien(state, e.cx, e.cy + e.h / 2, px, py, PELLET_SPEED)
      end
    end
    local outBottom = e.cy > state.world.h + 40
    if outBottom and e.type == "diver" and e.form >= 2 and not e.looped then
      -- Adult lancers loop back for one more pass, up through the zone.
      e.looped = true
      local px, py = playerCenter(state)
      e.wps, e.wp = { { px, py, track = true }, { px, -60 } }, 1
      e.vx, e.vy = 0, -e.speed
    elseif outBottom or (e.looped and e.cy < -50)
        or e.cx < -100 or e.cx > state.world.w + 100 or e.cy < -100 then
      -- Out of the water: re-enter from the top and fly home. Out of the
      -- sides or the top too: a fast diver can count its last waypoint
      -- reached mid-turn and fly on heading away (a softlock the balance
      -- bot found at Threat 10: the wave could never end).
      e.state = "returning"
      e.cx, e.cy = slotPos(state, e.slot)
      e.cy = -40
      e.vx, e.vy = 0, RETURN_SPEED
    end
  elseif s == "returning" then
    homeToSlot(state, e, RETURN_SPEED * state.spec.speed, dt)
  elseif s == "crawling" then
    local px, py = playerCenter(state)
    local dx, dy = px - e.cx, py - e.cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 1 then
      local sp, k = e.crawl * state.spec.speed, math.min(1, dt * 2.5)
      e.vx = e.vx + (dx / d * sp - e.vx) * k
      e.vy = e.vy + (dy / d * sp - e.vy) * k
    end
    e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
  elseif s == "cruise" then
    e.cx = e.cx + e.vx * dt
  end
  place(e)
end

-- Send out a school led by leader: up to spec.school - 1 of its nearest
-- row-mates that can dive follow it, launching SCHOOL_GAP apart.
local launchSchool
launchSchool = function(state, leader, inFormation, extra)
  state.nextSchool = state.nextSchool + 1
  local id = state.nextSchool
  local windup = ENEMY_TYPES[leader.type].windup
  leader.state, leader.windup, leader.school, leader.leader = "windup", windup, id, nil
  local mates = {}
  for _, a in ipairs(inFormation) do
    if a ~= leader and a.state == "formation" and a.slot.row == leader.slot.row
       and (ENEMY_TYPES[a.type].diveWeight or 0) > 0 then
      mates[#mates + 1] = a
    end
  end
  local col = leader.slot.col
  table.sort(mates, function(x, y)
    local dx, dy = math.abs(x.slot.col - col), math.abs(y.slot.col - col)
    if dx ~= dy then return dx < dy end
    return x.slot.col < y.slot.col
  end)
  for i = 1, math.min((state.spec.school or 1) - 1, #mates) do
    local m = mates[i]
    m.state, m.windup = "windup", windup + i * SCHOOL_GAP
    m.school, m.leader = id, leader
  end
  emit(state, "school", leader.cx, leader.cy, { size = 1 + math.min((state.spec.school or 1) - 1, #mates) })

  -- Adult gnashers dive as a mirrored pair of schools; elders add a third
  -- from the middle of the row.
  if leader.type == "drone" and (leader.form or 1) >= 2 and not extra then
    local lo, hi = math.huge, -math.huge
    for _, sl in ipairs(state.slots) do
      if sl.row == leader.slot.row then lo, hi = math.min(lo, sl.col), math.max(hi, sl.col) end
    end
    local cols = { lo + hi - leader.slot.col }
    if leader.form >= 3 then cols[2] = math.floor((lo + hi) / 2 + 0.5) end
    -- Each extra school is led by the fish still in formation nearest that
    -- column that can dive (a fry settled in the row cannot: no windup).
    for _, c in ipairs(cols) do
      local best, bestD
      for _, a in ipairs(inFormation) do
        if a.state == "formation" and a.slot.row == leader.slot.row
           and (ENEMY_TYPES[a.type].diveWeight or 0) > 0 then
          local d = math.abs(a.slot.col - c)
          if not bestD or d < bestD then best, bestD = a, d end
        end
      end
      if best then launchSchool(state, best, inFormation, true) end
    end
  end
end

-- Pick dives, formation shots, sniper charges and the mothership.
local formationScratch = {}       -- reused each tick (read only within it)
local PLATED_FAN_ANGLES = { -PLATED_FAN, 0, PLATED_FAN }

local function directSwarm(state, dt)
  local spec, rng = state.spec, state.rng
  local px, py = playerCenter(state)

  local inFormation, nForm, alive, chargingSniper = formationScratch, 0, 0, false
  for _, a in ipairs(state.aliens) do
    if a.slot then
      if a.state ~= "queued" then alive = alive + 1 end
      if a.state == "formation" and not a.para then
        nForm = nForm + 1
        inFormation[nForm] = a
      end
      if a.charge then chargingSniper = true end
    end
  end
  local stale = nForm + 1
  while inFormation[stale] ~= nil do
    inFormation[stale] = nil
    stale = stale + 1
  end
  local occupancy = alive / math.max(1, #state.slots)

  -- Dives go out as schools: a leader and its nearest row-mates launch one
  -- after another and follow it in a line, then each swims back to its slot.
  -- A school goes out every time the timer fires, however many are already
  -- hunting (no cap: late waves swamp the screen); the timer runs faster as
  -- the formation thins.
  state.diveTimer = state.diveTimer - dt
  if state.diveTimer <= 0 then
    state.diveTimer = spec.dive * (0.7 + 0.6 * rng:random()) * (0.45 + 0.55 * occupancy) / spec.speed
    do
      local total = 0
      for _, a in ipairs(inFormation) do
        total = total + (ENEMY_TYPES[a.type].diveWeight or 0) * (a.diveWeightMul or 1)
      end
      if total > 0 then
        local pick = rng:random() * total
        for _, a in ipairs(inFormation) do
          pick = pick - (ENEMY_TYPES[a.type].diveWeight or 0) * (a.diveWeightMul or 1)
          if (ENEMY_TYPES[a.type].diveWeight or 0) > 0 and pick <= 0 then
            launchSchool(state, a, inFormation)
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
      -- Fish with no fireWeight (fry settled in a slot) never fire.
      for _, a in ipairs(inFormation) do total = total + (ENEMY_TYPES[a.type].fireWeight or 0) end
      if total > 0 then
        local pick = rng:random() * total
        for _, a in ipairs(inFormation) do
          local w = ENEMY_TYPES[a.type].fireWeight or 0
          pick = pick - w
          if w > 0 and pick <= 0 then
            if a.type == "plated" and a.form >= 2 then
              for _, ang in ipairs(PLATED_FAN_ANGLES) do
                fireAlien(state, a.cx, a.cy + a.h / 2,
                  a.cx + math.sin(ang) * 100, a.cy + a.h / 2 + math.cos(ang) * 100, PELLET_SPEED)
              end
            else
              fireAlien(state, a.cx, a.cy + a.h / 2, nil, nil, PELLET_SPEED)
            end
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
          local charge = (a.form >= 3) and SNIPER_CHARGE_ELDER or SNIPER_CHARGE
          a.charge, a.chargeTotal, a.aimX, a.aimY = charge, charge, px, py
          a.fan = (a.form >= 3)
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
    m.cx = (dir == 1) and -50 or (state.world.w + 50)
    m.cy, m.vx = state.world.motherY, dir * MOTHER_SPEED
    place(m)
    emit(state, "mothership", m.cx, m.cy, { dir = dir })
  end
end

-- Barbed Tongue: barbs from a dash kill hurt every fish near it.
local function sprayBarbs(state, x, y)
  local r2 = Items.BARB_RADIUS * Items.BARB_RADIUS
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) then
      local dx, dy = a.cx - x, a.cy - y
      if dx * dx + dy * dy <= r2 then damageAlien(state, i, Items.BARB_DAMAGE[Items.tier(state.items, "barbed_tongue")]) end
    end
  end
  emit(state, "barbs", x, y, { radius = Items.BARB_RADIUS })
end

-- A dashing creature bites every fish it passes through: each dies at once
-- and drops extra meat. The bite reaches stats.biteReach px past the hitbox.
-- The Anglerfish's lures: place them round the creature, then bite, pull and
-- block. state.lures keeps their positions for drawing.
local function updateLures(state, dt)
  local n = math.floor(state.stats.lureCount + 0.5)
  local lures = state.lures
  if n <= 0 then
    for i = #lures, 1, -1 do lures[i] = nil end
    return
  end
  local stats = state.stats
  state.lureAngle = (state.lureAngle + stats.lureSpin * dt) % (2 * math.pi)
  local px, py = playerCenter(state)
  for k = 1, n do
    local a = state.lureAngle + 2 * math.pi * (k - 1) / n
    local L = lures[k] or {}
    L.x, L.y = px + math.cos(a) * stats.lureOrbit, py + math.sin(a) * stats.lureOrbit
    lures[k] = L
  end
  for i = #lures, n + 1, -1 do lures[i] = nil end

  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local e = aliens[i]
    if isSolid(e) then
      for k = 1, n do
        local L = lures[k]
        local dx, dy = L.x - e.cx, L.y - e.cy
        local reach = LURE_HIT + math.max(e.w, e.h) / 2
        local d2 = dx * dx + dy * dy
        if d2 <= reach * reach then
          if state.waveTime >= (e.lureAt or -1) then
            e.lureAt = state.waveTime + LURE_REBITE
            emit(state, "lurebite", e.cx, e.cy, { enemy = e })
            damageAlien(state, i, stats.lureDamage * Traits.damageMul(state))
            if state.sting and not e.dead then stingFish(state, e) end
            break
          end
        elseif e.state ~= "formation" and e.state ~= "cruise" and d2 <= LURE_PULL_RANGE * LURE_PULL_RANGE then
          -- Loose fish are drawn toward the light.
          local d = math.sqrt(d2)
          e.cx, e.cy = e.cx + dx / d * LURE_PULL * dt, e.cy + dy / d * LURE_PULL * dt
          e.x, e.y = e.cx - e.w / 2, e.cy - e.h / 2
        end
      end
    end
  end

  for k = 1, n do
    local L = lures[k]
    if biteBoss(state, L.x - LURE_HIT, L.y - LURE_HIT, 2 * LURE_HIT, 2 * LURE_HIT,
        stats.lureDamage * Traits.damageMul(state), k) then
      emit(state, "lurebite", L.x, L.y)
    end
  end

  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "alien" then
      local bx, by = b.x + b.w / 2, b.y + b.h / 2
      for k = 1, n do
        local dx, dy = lures[k].x - bx, lures[k].y - by
        if dx * dx + dy * dy <= LURE_HIT * LURE_HIT then
          table.remove(bullets, i)
          emit(state, "lureblock", bx, by)
          break
        end
      end
    end
  end
end

local dashBurst                     -- below; a dash bite on a boss bursts on contact

local function dashBite(state)
  local p = state.player
  if p.dashTimer <= 0 then return end
  local reach = state.stats.biteReach + Traits.rollReach(state)      -- Death Roll spins the bite wider
  local box = { x = p.x - reach, y = p.y - reach, w = p.w + 2 * reach, h = p.h + 2 * reach }
  local victims = {}
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and overlaps(box, a) then victims[#victims + 1] = a end
  end
  for _, v in ipairs(victims) do
    local aliens = state.aliens
    for i = #aliens, 1, -1 do                       -- barbs may have killed it already
      if aliens[i] == v then
        local worth = killAlien(state, i, "dash")
        local meat = gainMeat(state, worth * BITE.DASH_XP)      -- eaten whole
        emit(state, "bite", v.cx, v.cy, { type = v.type, meat = meat })
        Traits.onEat(state, meat)
        Traits.onBite(state, v)
        if state.absorbs then addShell(state, v.cx, v.cy) end
        if state.items.barbed_tongue then sprayBarbs(state, v.cx, v.cy) end
        break
      end
    end
  end
  if p.rebound then return end                     -- bouncing off: no second bite
  local part, cx, cy = biteBoss(state, box.x, box.y, box.w, box.h,
    state.stats.damage * BOSS.BITE_DAMAGE * Traits.damageMul(state) * Traits.bossBiteMul(state), "dash")
  if part then
    local x, y = playerCenter(state)
    emit(state, "bite", x, y - p.h / 2, { type = "boss" })
    -- Rebound away from the bitten part (and a little down, away from the
    -- boss's row): the rest of the dash becomes a short bounce back out.
    local dx, dy = normalize(x - cx, y - cy)
    dx, dy = normalize(dx, dy + 0.6)
    p.dashDirX, p.dashDirY = dx, dy
    p.dashDist, p.dashTimer, p.dashGhosts, p.rebound = BOSS.REBOUND, DASH_TIME, 1, true
    p.dashSafe = math.max(p.dashSafe, DASH_TIME + BOSS.REBOUND_SAFE)
    emit(state, "rebound", x, y, { dirX = dx, dirY = dy })
    -- A burst creature bursts on contact, not where the bounce ends.
    if state.dashBurst then
      dashBurst(state, state.gorgeReady)
      state.gorgeReady = false
    end
  end
end

-- The Jaw strikes: every fish within stats.jawRadius of (x, y) is devoured
-- (a bite: double meat), and the shots there are swallowed. struck is the
-- boss part its flight hit, if any: it bites that part, or (if the part is
-- shielded) the nearest part in reach it can hurt.
local function jawDevour(state, x, y, struck, radius, echo)
  local r = radius or state.stats.jawRadius
  local r2 = r * r
  local aliens = state.aliens
  local eaten = 0
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) then
      local dx, dy = a.cx - x, a.cy - y
      if dx * dx + dy * dy <= r2 then
        killAlien(state, i, true)
        eaten = eaten + 1
      end
    end
  end
  local b = state.boss
  if b then
    local part = (struck and not Boss.shielded(b, struck)) and struck
      or Boss.nearestVulnerable(b, x, y, r) or struck
    if part then
      hitBoss(state, part, BOSS.JAW_DAMAGE * state.stats.jawRadius / Stats.BASE.jawRadius * Traits.damageMul(state)
        * Traits.bossBiteMul(state))
    end
  end
  clearEnemyBullets(state, x, y, r)
  -- It swallows the meat there too, including what its own kills dropped.
  local pickups = state.pickups
  for i = #pickups, 1, -1 do
    local dx, dy = pickups[i].cx - x, pickups[i].cy - y
    if dx * dx + dy * dy <= r2 then eatPickup(state, i) end
  end
  emit(state, "jawbite", x, y, { radius = r, eaten = eaten })
  if not echo then Traits.onJawStrike(state, x, y, r, "jaw") end
end

-- Spend a charge and send the Jaw out of the maw. In the rescue window it
-- also clears the shots around the creature and buys a moment of safety.
local function launchJaw(state, rescue)
  local p = state.player
  local cx, cy = playerCenter(state)
  state.bombCharges = state.bombCharges - 1
  state.jaw = { x = cx, y = p.y, oy = p.y, traveled = 0, phase = "out", t = 0 }
  Traits.onJaw(state)                          -- Cold Light
  if rescue then
    clearEnemyBullets(state, cx, cy, SHIELD_CLEAR_RADIUS)
    p.invulnerable = math.max(p.invulnerable, RESCUE_INVULN + Traits.rescueSafety(state))
  end
  emit(state, "jaw", cx, p.y, { rescue = rescue or false })
end

-- The Jaw flies straight up, swallowing shots it touches, and strikes at the
-- first fish it meets or at the end of its reach; then it snaps back.
local function updateJaw(state, dt)
  local j = state.jaw
  if not j then return end
  j.t = j.t + dt
  if j.phase ~= "out" then
    if j.t >= JAW_RETRACT then state.jaw = nil end
    return
  end
  local step = JAW_SPEED * dt
  j.y, j.traveled = j.y - step, j.traveled + step
  local box = { x = j.x - JAW_W / 2, y = j.y - JAW_H / 2, w = JAW_W, h = JAW_H }
  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    if bullets[i].owner == "alien" and overlaps(bullets[i], box) then table.remove(bullets, i) end
  end
  local pickups = state.pickups
  for i = #pickups, 1, -1 do
    local k = pickups[i]
    if math.abs(k.cx - j.x) <= JAW_W / 2 and math.abs(k.cy - j.y) <= JAW_H / 2 then eatPickup(state, i) end
  end
  local hit = false
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and overlaps(box, a) then hit = true; break end
  end
  -- It strikes a boss where it meets it, not at the wall behind.
  local b, struck = state.boss, nil
  if not hit and b and b.entering <= 0 then struck = Boss.hitTest(b, box.x, box.y, box.w, box.h) end
  if hit or struck or j.traveled >= JAW_RANGE or j.y <= state.world.top + JAW_H / 2 then
    jawDevour(state, j.x, j.y, struck)
    j.phase, j.t = "back", 0
  end
end

-- A dash-burst creature's burst where its dash ended. A gorge burst (or a
-- rescue) is wider and harder and swallows the enemy shots inside it.
dashBurst = function(state, gorge, x, y, echo)
  if not x then x, y = playerCenter(state) end
  local r = state.stats.burstRadius * (gorge and GORGE_RADIUS or 1)
  local damage = state.stats.damage * BURST_DAMAGE * (gorge and GORGE_DAMAGE or 1) * Traits.damageMul(state)
  Traits.spent(state)
  local r2 = r * r
  local aliens = state.aliens
  local serrated = state.items.serrated_tooth
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) then
      local dx, dy = a.cx - x, a.cy - y
      if dx * dx + dy * dy <= r2 then
        -- Serrated Tooth II and III: poisoned fish take more.
        damageAlien(state, i, damage * ((serrated and a.venom) and Items.SERRATED_HIT[Items.tier(state.items, "serrated_tooth")] or 1))
        if not a.dead then
          if state.sting then stingFish(state, a) end
          if serrated then Game.poison(state, a) end
        end
      end
    end
  end
  if state.boss then
    local part = Boss.nearestVulnerable(state.boss, x, y, r)
    if part then hitBoss(state, part, damage) end
  end
  if gorge then clearEnemyBullets(state, x, y, r) end
  emit(state, "dashburst", x, y, { radius = r, gorge = gorge or false })
  if gorge and not echo then Traits.onJawStrike(state, x, y, r, "gorge") end
end

-- The Jaw button: launch the Jaw, or (for a gorge creature) prime the next
-- dash to gorge.
local function useJaw(state)
  if state.bombCharges < 1 then return end
  if Creatures.get(state.creatureId).jaw == "gorge" then
    if state.gorgeReady then return end
    state.bombCharges = state.bombCharges - 1
    state.gorgeReady = true
    local x, y = playerCenter(state)
    emit(state, "gorge", x, y)
    Traits.onJaw(state)                        -- Cold Light
  elseif not state.jaw then
    launchJaw(state, false)
  end
end

-- ---------------------------------------------------------------------------
-- One tick of combat
-- ---------------------------------------------------------------------------
-- Advance and cull the shots in flight, compacting the list in one pass;
-- returns how many player globs remain. Also run between waves, so globs
-- still flying when a wave ends fly on and away instead of freezing
-- (playtest, 2026-11-29). On Game, not a local: the main chunk is near Lua's
-- 200-local limit.
function Game.advanceShots(state, dt)
  local W = state.world
  local bullets = state.bullets
  local nb, kept, globs = #bullets, 0, 0
  for i = 1, nb do
    local b = bullets[i]
    local gone
    if b.mods and b.owner == "player" then
      gone = Traits.moveGlob(state, b, dt)       -- homing, weaving, bouncing, eggs
    else
      b.x = b.x + (b.vx or 0) * dt
      b.y = b.y + b.vy * dt
    end
    if gone ~= nil then
      -- moveGlob decided.
    elseif b.owner == "player" then
      -- Angled and ring globs can leave by any edge.
      gone = b.y + b.h < W.top or b.y > W.bottom or b.x + b.w < 0 or b.x > W.w
    else
      gone = b.y > W.bottom or b.y + b.h < 0 or b.x + b.w < 0 or b.x > W.w
    end
    if not gone then
      kept = kept + 1
      bullets[kept] = b
      if b.owner == "player" then globs = globs + 1 end
    end
  end
  for i = kept + 1, nb do bullets[i] = nil end
  return globs
end

local function stepWorld(state, dt, input)
  local p = state.player
  local stats = state.stats
  state.waveTime = state.waveTime + dt
  state.run.time = state.run.time + dt

  if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
  if p.dashSafe > 0 then p.dashSafe = math.max(0, p.dashSafe - dt) end
  if state.fireCooldown > 0 then state.fireCooldown = math.max(0, state.fireCooldown - dt) end
  -- Each spent dash charge regrows on its own timer, started with its dash,
  -- so spent charges regrow side by side, not one after another (the user,
  -- 2026-11-29).
  local regen = state.dashRegen
  if #regen > 0 then
    local step = dt * Traits.tempo(state)
    for i = #regen, 1, -1 do
      regen[i] = regen[i] - step
      if regen[i] <= 0 then
        table.remove(regen, i)
        state.dashCharges = math.min(stats.dashCharges, state.dashCharges + 1)
      end
    end
  end
  state.dashCooldown = Game.nextDashRegen(state)
  if state.chainTimer > 0 then
    state.chainTimer = state.chainTimer - dt
    if state.chainTimer <= 0 then state.chain, state.chainTimer = Traits.chainFloor(state), 0 end
  end
  Traits.tick(state, dt)

  -- A Dash press waits up to DASH_BUFFER for a charge, and for the running
  -- dash to be DASH_CHAIN old: then it cuts in (a press made sooner is held,
  -- not lost). The cut-short dash still ends: its burst, its mines and quills.
  if input.dash then state.dashBuffer = DASH_BUFFER end
  if state.dashBuffer > 0 then
    local running = p.dashTimer > 0
    if state.dashCharges >= 1 and (not running or DASH_TIME - p.dashTimer >= DASH_CHAIN - 1e-9) then
      state.dashBuffer = 0
      if running then
        if state.dashBurst and not p.rebound then
          dashBurst(state, state.gorgeReady)
          state.gorgeReady = false
        end
        p.rebound = nil
        Traits.onDashCut(state)
      end
      startDash(state, input)
    else
      state.dashBuffer = math.max(0, state.dashBuffer - dt)
    end
  end
  movePlayer(state, dt, input)
  if input.bomb then useJaw(state) end
  if state.current then Game.stepCurrent(state, dt) end
  local creature = Creatures.get(state.creatureId)
  if p.dashEnded then
    p.dashEnded = false
    if state.dashBurst then
      dashBurst(state, state.gorgeReady)
      state.gorgeReady = false
    end
  end

  -- Guns fire on their own (for a creature that has them).
  if state.fireCooldown <= 0 and creature.weapon == "glob" then
    local cycle = 1
    if (state.shellCharges or 0) > 0 then
      fireShell(state)                              -- a stored charge: one shell instead
    elseif Traits.fireShot(state) then
      cycle = Traits.shotCycle(state) / Stats.BASE.fireCooldown   -- a shot type's attack (shots.lua)
    else
      firePlayerVolley(state)
    end
    state.fireCooldown = stats.fireCooldown * cycle / Traits.tempo(state) / Traits.spitRate(state)
  end
  if state.weapon.sporeStorm then
    state.ringTimer = state.ringTimer - dt
    if state.ringTimer <= 0 then
      fireSporeRing(state, Upgrades.SPORE_RING_GLOBS)
      state.ringTimer = Upgrades.SPORE_RING_EVERY
    end
  end

  -- Formation, enemies, reinforcements.
  updateFormation(state, dt)
  reinforce(state, dt)
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if not tickStatus(state, a, dt) then updateEnemy(state, a, dt) end
    if a.state == "cruise" and (a.cx < -80 or a.cx > state.world.w + 80) then
      table.remove(aliens, i)                       -- the mothership got away
      emit(state, "mothergone", a.cx, a.cy)
    end
  end
  -- Venom and frenzied bites kill here, outside the loop above, so nothing is
  -- removed from the list while it is being walked.
  for i = #aliens, 1, -1 do
    if aliens[i].hp <= 1e-9 then killAlien(state, i) end
  end
  directSwarm(state, dt)
  updateBoss(state, dt)
  dashBite(state)
  updateLures(state, dt)
  Traits.familiars(state, dt)
  Traits.shotsTick(state, dt)
  updateJaw(state, dt)

  local bullets = state.bullets
  local globs = Game.advanceShots(state, dt)
  Traits.shotPass(state)                       -- Ghostwater and Orbit Eggs erase shots

  -- Player shots vs enemies. A piercing glob carries on through its target.
  -- Many globs use the grid (Skewer's splash always does); a few scan the
  -- list. Both pick the same enemy. Spent globs are dropped after the pass.
  local skewer = state.weapon.skewer
  local useGrid = skewer or globs >= GRID_MIN_GLOBS
  if useGrid then gridBuild(state) end
  local anySpent = false
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "player" and not b.spent then
      local target, index
      if useGrid then
        target = gridFirstHit(b)
        if target then index = alienIndex(aliens, target) end
      else
        target, index = scanFirstHit(aliens, b)
      end
      if target then
        if b.pierce and b.pierce > 0 then
          b.pierce = b.pierce - 1
          b.hits[target] = true
        else
          b.spent, anySpent = true, true
        end
        damageAlien(state, index, b.damage or 1)
        if state.sting and not target.dead then stingFish(state, target) end
        Traits.onHit(state, target)                -- Corrosive Maw
        if b.mods then Traits.onGlobHit(state, b, target) end
        if skewer then splashAcid(state, target, b.damage or 1) end
      elseif state.boss then
        local part = Boss.hitTest(state.boss, b.x, b.y, b.w, b.h)
        if part and not (b.hits and b.hits[part]) then
          if b.pierce and b.pierce > 0 then
            b.pierce = b.pierce - 1
            b.hits[part] = true
          else
            b.spent, anySpent = true, true
          end
          hitBoss(state, part, b.damage or 1)
          -- A beaten boss clears the enemy shots, shrinking this list
          -- mid-walk: stop here (the fight is over).
          if not state.boss then break end
        end
      end
    end
  end
  if anySpent then dropSpent(bullets) end
  -- A boss beaten this tick (by any means) ends the fight here.
  if state.mode ~= "playing" then return end

  updatePickups(state, dt)

  -- Wave over once the budget is spent and no slotted enemy remains (a boss
  -- fight ends when the boss does).
  if state.budgetLeft <= 0 and not state.boss then
    local remaining = false
    for _, a in ipairs(aliens) do
      if a.slot then remaining = true; break end
    end
    if not remaining then
      for i = #aliens, 1, -1 do table.remove(aliens, i) end   -- a mothership leaves too
      state.jaw = nil
      state.mode = "waveclear"
      state.waveTimer = WAVE_DELAY
      state.run.wavesCleared = state.wave
      clearEnemyBullets(state)
      emit(state, "wave", state.world.w / 2, state.world.h / 2 - 40)
      return
    end
  end

  -- The Deepshell swallows the enemy shots it dashes through.
  if state.absorbs and p.dashTimer > 0 then
    local box = { x = p.x - state.stats.biteReach, y = p.y - state.stats.biteReach,
                  w = p.w + 2 * state.stats.biteReach, h = p.h + 2 * state.stats.biteReach }
    for i = #bullets, 1, -1 do
      local b = bullets[i]
      if b.owner == "alien" and overlaps(b, box) then
        table.remove(bullets, i)
        addShell(state, b.x + b.w / 2, b.y + b.h / 2)
      end
    end
  end

  if p.invulnerable > 0 or p.dashSafe > 0 then return end

  -- Touching a boss (once it has arrived) costs a shield.
  local boss = state.boss
  if boss and boss.entering <= 0 and Boss.hitTest(boss, p.x, p.y, p.w, p.h) then
    hurtPlayer(state)
    return
  end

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
-- Run loop: growth, draft, trophies, next wave
-- ---------------------------------------------------------------------------
-- What the run summary reports.
local function newRun()
  return { kills = 0, bites = 0, time = 0, bestChain = 0, wavesCleared = 0,
           picks = {}, upgrades = {}, result = nil }
end

-- Rebuild stats and the shot pattern from the mutation stacks and trophies.
-- New chitin layers (Chitinous Layer, Molt Husk) and dash charges (Second
-- Stomach) arrive filled.
local function applyUpgrades(state)
  local before = state.stats
  local creatureDef = Creatures.get(state.creatureId)
  -- Tag sets (traits.lua, phase 4) first: two of them change stats.
  for _, tag in ipairs(Traits.refreshSets(state)) do
    local x, y = playerCenter(state)
    emit(state, "set", x, y, { tag = tag, name = Traits.SETS[tag].name })
  end
  -- The creature's mechanics, plus what the cards grant (traits.lua).
  state.sting = Traits.sting(state, creatureDef.sting)
  state.absorbs = Traits.absorbs(state, creatureDef.absorbs)
  state.dashBurst = Traits.dashBurst(state, creatureDef.dashBurst)
  local mods = {}
  for _, m in ipairs(Creatures.get(state.creatureId).mods) do mods[#mods + 1] = m end
  for _, m in ipairs(Workshop.mods(state.workshop, state.prestige)) do mods[#mods + 1] = m end
  for _, m in ipairs(Upgrades.modifiers(state.upgrades, state.creatureId)) do mods[#mods + 1] = m end
  for _, m in ipairs(Items.modifiers(state.items)) do mods[#mods + 1] = m end
  for _, m in ipairs(Traits.mods(state)) do mods[#mods + 1] = m end
  state.modifiers = mods
  state.stats = Stats.derive(Stats.BASE, mods)
  state.weapon = Upgrades.weapon(state.upgrades, state.items)
  local s = state.stats
  s.dashCooldown = math.max(DASH_COOLDOWN_FLOOR, s.dashCooldown)
  if before and s.shieldMax > before.shieldMax then
    state.shields = math.min(s.shieldMax, state.shields + s.shieldMax - before.shieldMax)
  end
  if before and state.dashCharges then
    if s.dashCharges > before.dashCharges then
      state.dashCharges = state.dashCharges + s.dashCharges - before.dashCharges
    end
    state.dashCharges = math.min(state.dashCharges, s.dashCharges)
    local regen = state.dashRegen
    while regen and #regen > 0 and state.dashCharges + #regen > s.dashCharges do
      table.remove(regen, Game.slowestDashRegen(state))
    end
  end
end

-- A pick's offers (kind "item" for a level, "boss" after a boss falls).
local function offersFor(state, kind, avoid)
  local c = Creatures.get(state.creatureId)
  return Pool.offer(state.draftRng, state, DRAFT_CARDS + state.extraCards, {
    avoid = avoid, boss = (kind == "boss"), passed = state.passed,
    provides = Traits.provides(state, c.provides, c.dashBurst), held = Traits.tagCounts(state),
  })
end

-- The offers not taken were passed over: each weighs half as much next time.
local function markPassed(state, offers, taken)
  for _, id in ipairs(offers or {}) do
    if id ~= taken then state.passed[id] = (state.passed[id] or 0) + 1 end
  end
end

local function openDraft(state, kind)
  state.mode = "draft"
  state.draft = { kind = kind, offers = offersFor(state, kind) }
end

local function beginNextWave(state)
  local p = state.player
  state.draft = nil
  state.wave = state.wave + 1
  state.bullets = {}
  state.dashBuffer = 0
  p.dashEnded = false
  p.invulnerable = math.max(p.invulnerable, 0.6)
  spawnWave(state)
  Traits.onWaveStart(state)
  state.mode = "playing"
end

-- After a wave (or a pick): spend the next banked level, then the trophy if
-- one is due, then start the next wave.
local function continuePicks(state)
  if state.levelsBanked > 0 then
    openDraft(state, "item")
  elseif state.bossPickDue then
    state.bossPickDue = false
    openDraft(state, "boss")
  else
    -- The tide for the next wave (tides.lua): Calm Waters or a riskier one.
    -- From the draft's rng, so the swarm's stream is untouched.
    state.mode = "tide"
    state.tideOffer = require("tides").offer(state.draftRng)
    emit(state, "tideoffer", state.world.w / 2, state.world.h / 2)
  end
end

-- Choose the next wave's tide (index into state.tideOffer) and begin it.
function Game:chooseTide(i)
  local state = self
  if state.mode ~= "tide" then return false end
  local id = state.tideOffer and state.tideOffer[i]
  if not id then return false end
  Game.setTide(state, id)
  state.rerolls = state.rerolls + state.tideRules.rerolls
  state.tideOffer = nil
  emit(state, "tide", state.world.w / 2, state.world.h / 2, { tide = id })
  beginNextWave(state)
  return true
end

function Game.setTide(state, id)
  state.tide = id
  state.tideRules = require("tides").rules(id)
  state.eliteBonus = state.tideRules.eliteBonus
  state.current = state.tideRules.current
    and { phase = "calm", timer = require("tides").CURRENT.gap[1], dir = 1 } or nil
end

-- Riptide's current: calm, a warning, then a surge pushing the creature and
-- the enemy shots sideways; never faster than the creature swims.
function Game.stepCurrent(state, dt)
  local c = state.current
  if not c then return end
  local C = require("tides").CURRENT
  c.timer = c.timer - dt
  if c.phase == "calm" and c.timer <= 0 then
    c.phase, c.timer = "warn", C.warn
    c.dir = (state.rng:random() < 0.5) and -1 or 1
    emit(state, "currentwarn", state.world.w / 2, state.world.h / 2, { dir = c.dir })
  elseif c.phase == "warn" and c.timer <= 0 then
    c.phase, c.timer = "flow", C.flow
    emit(state, "currentflow", state.world.w / 2, state.world.h / 2, { dir = c.dir })
  elseif c.phase == "flow" then
    local push = c.dir * C.push * dt
    local p, W = state.player, state.world
    p.x = clamp(p.x + push, W.left, W.right - p.w)
    for _, b in ipairs(state.bullets) do
      if b.owner == "alien" then b.x = b.x + push end
    end
    if c.timer <= 0 then
      c.phase = "calm"
      c.timer = C.gap[1] + state.rng:random() * (C.gap[2] - C.gap[1])
      emit(state, "currentend", state.world.w / 2, state.world.h / 2)
    end
  end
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
    creatureId = Creatures.DEFS[opts.creature] and opts.creature or Creatures.DEFAULT,
    workshop = opts.workshop or {},   -- Workshop levels (workshop.lua), applied at each run's start
    threat = 0,                -- the Threat level (threat.lua) the next run is played at
    threatRules = require("threat").rules(0),   -- the rules in force this run
    tide = "calm",             -- this wave's tide (tides.lua)
    tideRules = require("tides").rules("calm"),
    molts = 0,                 -- Second Molts left this run
    extraCards = 0,            -- Third Eye: cards added to every pick
    gorgeReady = false,        -- a gorge creature's next dash bursts big
    upgrades = {},             -- [id] = power of each former mutation held (pool.lua)
    items = {},                -- [id] = true for each former trophy held
    passed = {},               -- [id] = times an item was offered and not taken
    tiers = {},                -- [id] = tier (1-3) of each item held
    bossPickDue = false,       -- a rare-or-epic pick follows this wave's levels
    modifiers = {},            -- derived from both, applied through Stats.derive
    stats = stats,
    weapon = Upgrades.weapon({}, {}),
    run = newRun(),
    draft = nil,               -- { kind = "item"|"boss", offers = {ids} } while drafting
    rerolls = REROLLS_PER_RUN, -- reroll charges left this run
    meat = 0,                  -- meat eaten this run
    meatCarry = 0,             -- fractional meat owed by meatMult
    xp = 0,                    -- meat toward the next level
    level = 1,
    levelsBanked = 0,          -- levels gained this wave, spent at its end
    trophyDue = false,         -- a trophy pick follows this wave's levels
    sporeKills = 0,            -- kills toward the next Spore Pod burst
    ringTimer = Upgrades.SPORE_RING_EVERY,
    shields = stats.shieldMax, -- chitin layers
    bombCharge = 0,            -- 0..1 progress toward the next Jaw charge
    bombCharges = 0,           -- Jaw charges held (up to stats.bombMax)
    lures = {},                -- the Anglerfish's lures: { x, y } (for drawing)
    lureAngle = 0,
    jaw = nil,                 -- the Jaw in flight: { x, y, oy, traveled, phase, t }
    dashCharges = stats.dashCharges,
    dashCooldown = 0,          -- seconds until the next dash charge regrows (the soonest of dashRegen)
    dashRegen = {},            -- seconds left for each spent charge, regrowing side by side
    dashBuffer = 0,            -- seconds a buffered Dash press stays valid
    rescueTimer = 0,
    chain = 0, chainTimer = 0, -- kill chain (see CHAIN_TIERS)
    player = { w = PLAYER_W, h = PLAYER_H },
    aliens = {},
    bullets = {},
    pickups = {},
    events = {},
    waveTimer = 0,
    fireCooldown = 0,
    pausedFrom = "playing",
    world = makeWorld(1),      -- the arena at the current depth's scale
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
  Traits.reset(state)
  state.runSeed = seed or state.seedRng:random(1, 2147483646)
  state.rng = RNG.new(state.runSeed)
  state.draftRng = RNG.new(state.runSeed * 31 + 7)
  state.upgrades, state.items, state.passed, state.bossPickDue = {}, {}, {}, false
  state.tiers = {}
  state.stats = nil
  applyUpgrades(state)
  state.threatRules = require("threat").rules(state.threat)
  state.run = newRun()
  state.run.threat = state.threat
  state.draft = nil
  state.rerolls = math.max(0, REROLLS_PER_RUN + Workshop.rerolls(state.workshop) + state.threatRules.rerolls)
  state.molts = Workshop.revives(state.workshop)
  state.extraCards = Workshop.extraCards(state.workshop)      -- Third Eye: a fourth card per pick
  state.meat, state.meatCarry, state.xp = 0, 0, 0
  state.level, state.levelsBanked, state.trophyDue = 1, 0, false
  state.sporeKills = 0
  state.ringTimer = Upgrades.SPORE_RING_EVERY
  state.mode = "playing"
  state.score = 0
  state.shields = state.stats.shieldMax
  state.bombCharge, state.bombCharges, state.jaw, state.gorgeReady = 0, 0, nil, false
  state.bombCharges = math.min(Creatures.get(state.creatureId).startJaw or 0, state.stats.bombMax)
  state.shellCharges = 0
  state.lureAngle = 0
  state.boss, state.bossCtx, state.bossWave, state.bossBiteAt = nil, nil, nil, nil
  state.corpse, state.deathT = nil, nil
  Game.setTide(state, "calm")
  state.dashCharges = state.stats.dashCharges
  state.dashCooldown = 0
  state.dashRegen = {}
  state.dashBuffer = 0
  state.rescueTimer = 0
  state.chain, state.chainTimer = 0, 0
  state.wave = 1
  state.waveTimer = 0
  state.fireCooldown = 0
  resetPlayer(state.player)
  state.world = makeWorld(1)
  state.bullets = {}
  state.pickups = {}
  spawnWave(state)
  local events = state.events
  for i = #events, 1, -1 do events[i] = nil end
end

-- Choose the creature for the next run (only between runs).
-- Put the creature's centre at (x, y), kept where it may swim. The title's
-- swimmer drives it, so a run starts from wherever it was swimming.
function Game:placePlayer(x, y)
  local p, W = self.player, self.world
  p.x = clamp(x - p.w / 2, W.left, W.right - p.w)
  p.y = clamp(y - p.h / 2, W.ceiling, W.zoneBottom - p.h)
end

-- The Workshop levels and prestiges the next run starts with (from the
-- profile), outside a run only.
function Game:setWorkshop(levels, prestige)
  local mode = self.mode
  if not (mode == "title" or mode == "gameover" or mode == "victory") then return false end
  local copy = {}
  for id, n in pairs(levels or {}) do copy[id] = n end
  self.workshop, self.prestige = copy, prestige or 0
  return true
end

-- The Threat level the next run is played at (0..threat.lua's MAX), outside
-- a run only. The profile decides which levels are open (main.lua).
function Game:setThreat(level)
  local mode = self.mode
  if not (mode == "title" or mode == "gameover" or mode == "victory") then return false end
  self.threat = require("threat").clamp(level)
  return true
end

-- The creatures the player has unlocked ({ [id] = true }, from the profile;
-- nil opens them all). A locked one can be looked at but not played.
function Game:setUnlocked(set)
  self.unlocked = set
end

function Game:setCreature(id)
  local mode = self.mode
  if not Creatures.DEFS[id] or not (mode == "title" or mode == "gameover" or mode == "victory") then
    return false
  end
  self.creatureId = id
  return true
end

-- The kill-chain multiplier right now (for the HUD).
function Game:comboMultiplier()
  return chainMultiplier(self.chain)
end

-- Take card i: the item joins the run (Pool.take) and a level pick spends
-- one banked level. Stats are rebuilt, then the next pick or the next wave
-- follows. Returns true and the id; false when there is no such card.
function Game:draftPick(i)
  local state = self
  if state.mode ~= "draft" then return false end
  local d = state.draft
  local id = d.offers[i]
  if not id then return false end
  Pool.take(state, id)
  markPassed(state, d.offers, id)
  if d.kind == "item" then state.levelsBanked = math.max(0, state.levelsBanked - 1) end
  state.run.picks[#state.run.picks + 1] = id
  applyUpgrades(state)
  continuePicks(state)
  return true, id
end

-- Upgrade a held item instead of taking an offer (the user's idea,
-- 2026-11-29: "If you don't like your choice of items, you can choose to
-- upgrade an existing item instead"). It uses up the pick: a level pick
-- spends its level, and the offers count as passed over. Returns true, the
-- id and its new tier; false when id is not held or is already III.
function Game:draftUpgrade(id)
  local state = self
  if state.mode ~= "draft" then return false end
  if not Pool.upgrade(state, id) then return false end
  local d = state.draft
  markPassed(state, d.offers)
  if d.kind == "item" then state.levelsBanked = math.max(0, state.levelsBanked - 1) end
  state.run.upgrades[#state.run.upgrades + 1] = id
  applyUpgrades(state)
  continuePicks(state)
  return true, id, Pool.tier(state, id)
end

-- Whether this pick could upgrade an item (one is held below III).
function Game:canDraftUpgrade()
  return self.mode == "draft" and #Pool.upgradeable(self) > 0
end

-- Spend a reroll charge for new cards (different ones while enough remain).
function Game:draftReroll()
  local state = self
  if state.mode ~= "draft" or state.rerolls <= 0 then return false end
  state.rerolls = state.rerolls - 1
  local d = state.draft
  markPassed(state, d.offers)
  d.offers = offersFor(state, d.kind, d.offers)
  return true
end

-- Whether this pick's level could regrow a chitin layer instead (a level
-- pick, with a layer missing).
function Game:canDraftChitin()
  return self.mode == "draft" and self.draft.kind == "item" and self.shields < self.stats.shieldMax
end

-- Sacrifice this pick's level to regrow one chitin layer (the user's
-- request, 2026-11-28: a level for a layer).
function Game:draftChitin()
  local state = self
  if not state:canDraftChitin() then return false end
  state.levelsBanked = math.max(0, state.levelsBanked - 1)
  markPassed(state, state.draft.offers)
  state.shields = state.shields + 1
  local x, y = playerCenter(state)
  emit(state, "shieldup", x, y, { shields = state.shields })
  continuePicks(state)
  return true
end

-- Pass on this pick (a level pick still spends its level).
function Game:draftSkip()
  local state = self
  if state.mode ~= "draft" then return false end
  markPassed(state, state.draft.offers)
  if state.draft.kind == "item" then
    state.levelsBanked = math.max(0, state.levelsBanked - 1)
  end
  continuePicks(state)
  return true
end

function Game:keypressed(key)
  local state = self
  local mode = state.mode

  if mode == "title" then
    if key == "return" or key == "enter" or key == "kpenter" or key == "space" then
      if state.unlocked and not state.unlocked[state.creatureId] then
        emit(state, "locked", 0, 0, { creature = state.creatureId })
      else
        state:start()
      end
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
     or mode == "draft" or mode == "tide" or mode == "victory" then
    if mode == "gameover" and state.deathT and state.deathT < Game.DEATH_TIME then
      Game.stepFeeding(state, dt)                    -- the swarm feeds on the corpse
    end
    return
  end
  input = input or {}

  if mode == "waveclear" then
    -- The creature can still swim and eat sinking meat between waves, and
    -- its globs still in flight fly on out of the water.
    movePlayer(state, dt, input)
    local p = state.player
    if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
    updatePickups(state, dt)
    Game.advanceShots(state, dt)
    state.waveTimer = state.waveTimer - dt
    if state.waveTimer <= 0 then
      state.waveTimer = 0
      if bossDue(state) then
        startBoss(state)
      elseif state.wave >= LAST_WAVE then
        state.mode = "victory"
        state.run.result = "won"
        emit(state, "victory", state.world.w / 2, state.world.h / 2)
      else
        continuePicks(state)
      end
    end
    return
  end

  if mode == "rescue" then
    -- The world holds still; only the Bomb key matters.
    if input.bomb then
      state.mode = "playing"
      state.rescueTimer = 0
      if Creatures.get(state.creatureId).jaw == "gorge" then
        state.bombCharges = state.bombCharges - 1
        state.player.invulnerable = math.max(state.player.invulnerable, RESCUE_INVULN + Traits.rescueSafety(state))
        dashBurst(state, true)
      else
        launchJaw(state, true)
      end
      return
    end
    state.rescueTimer = state.rescueTimer - dt
    if state.rescueTimer <= 0 then fatalHit(state) end
    return
  end

  stepWorld(state, dt, input)
end

-- Poison a fish with the run's venom (Red Tide, Serrated Tooth, Plague Bloom).
function Game.poison(state, e)
  if e.dead or e.type == "mothership" and false then return end
  local s = state.sting
  e.venom = VENOM_TIME
  e.venomDps = math.max(e.venomDps or 0, VENOM_DPS * state.stats.damage * ((s and s.dpsMul) or 1))
end

-- What traits.lua may do to the world (research/build-design.md).
Traits.bind({
  emit = emit,
  playerCenter = playerCenter,
  isSolid = isSolid,
  addGlob = addGlob,
  damageMul = function(state) return Traits.damageMul(state) end,
  spent = function(state) Traits.spent(state) end,
  sting = function(state, a) if state.sting and not a.dead then stingFish(state, a) end end,
  onHit = function(state, a) Traits.onHit(state, a) end,
  biteBoss = function(state, x, y, w, h, amount, key) return biteBoss(state, x, y, w, h, amount, key) end,
  -- The centre of the boss's nearest open part, to aim at; nil without one.
  bossAim = function(state, x, y)
    local b = state.boss
    if not (b and b.entering and b.entering <= 0) then return nil end
    local part = Boss.nearestVulnerable(b, x, y, 4000)
    if not part then return nil end
    local bx, by, bw, bh = Boss.box(b, part)
    return bx + bw / 2, by + bh / 2
  end,
  -- Hit the boss's nearest open part within r of (x, y), if any.
  hitBossNear = function(state, x, y, r, amount)
    local b = state.boss
    if not b then return end
    local part = Boss.nearestVulnerable(b, x, y, r)
    if part then hitBoss(state, part, amount) end
  end,
  eatPickup = function(state, i) eatPickup(state, i) end,
  -- Damage fish a, found afresh by identity (it may have moved in the list;
  -- the grid's index exists only when the grid was built this tick).
  damageFish = function(state, a, amount)
    if a.dead then return end
    local aliens = state.aliens
    for i = #aliens, 1, -1 do
      if aliens[i] == a then
        damageAlien(state, i, amount)
        return
      end
    end
  end,
  damageAt = function(state, i, amount) damageAlien(state, i, amount) end,
  -- The nearest solid, living fish within range of (x, y), skipping those in
  -- skip; or nil.
  nearestFish = function(state, x, y, range, skip)
    local best, bestD = nil, range * range
    for _, a in ipairs(state.aliens) do
      if isSolid(a) and not a.dead and a.hp > 1e-9 and not (skip and skip[a]) then
        local dx, dy = a.cx - x, a.cy - y
        local d = dx * dx + dy * dy
        if d < bestD then best, bestD = a, d end
      end
    end
    return best
  end,
  -- Thrashing Jaw's extra strikes (Traits.tick).
  jawEcho = function(state, x, y, r, kind)
    if kind == "gorge" then
      dashBurst(state, true, x, y, true)
    else
      jawDevour(state, x, y, nil, r, true)
    end
  end,
  addBombCharge = addBombCharge,
  fireRing = fireSporeRing,
  poison = function(state, a) if not a.dead then Game.poison(state, a) end end,
  clearShots = function(state, x, y, r) clearEnemyBullets(state, x, y, r) end,
  spawnMeat = function(state, x, y, src) spawnPickup(state, "meat", x, y, src) end,
  -- Hurt every solid fish within r of (x, y) (but except).
  hurtAround = function(state, x, y, r, damage, except)
    local aliens = state.aliens
    for i = #aliens, 1, -1 do
      local a = aliens[i]
      if a and a ~= except and isSolid(a) and not a.dead then
        local dx, dy = a.cx - x, a.cy - y
        if dx * dx + dy * dy <= r * r then damageAlien(state, i, damage) end
      end
    end
  end,
  poisonAround = function(state, x, y, r)
    for _, a in ipairs(state.aliens) do
      if isSolid(a) and not a.dead and not a.venom then
        local dx, dy = a.cx - x, a.cy - y
        if dx * dx + dy * dy <= r * r then Game.poison(state, a) end
      end
    end
  end,
  -- Plague Bloom: each poisoned fish passes it to its nearest clean neighbour.
  spreadPoison = function(state, range)
    local carriers = {}
    for _, a in ipairs(state.aliens) do
      if a.venom and not a.dead then carriers[#carriers + 1] = a end
    end
    for _, c in ipairs(carriers) do
      local best, bestD = nil, range * range
      for _, o in ipairs(state.aliens) do
        if not o.venom and not o.dead and isSolid(o) then
          local dx, dy = o.cx - c.cx, o.cy - c.cy
          local d = dx * dx + dy * dy
          if d < bestD then best, bestD = o, d end
        end
      end
      if best then
        Game.poison(state, best)
        emit(state, "plague", best.cx, best.cy, { from = c })
      end
    end
  end,
  -- Storm Heart: a pulse round the creature.
  pulse = function(state, r, damage)
    local x, y = playerCenter(state)
    local aliens = state.aliens
    for i = #aliens, 1, -1 do
      local a = aliens[i]
      if a and isSolid(a) and not a.dead then
        local dx, dy = a.cx - x, a.cy - y
        if dx * dx + dy * dy <= r * r then damageAlien(state, i, damage) end
      end
    end
    clearEnemyBullets(state, x, y, r)
    emit(state, "pulse", x, y, { radius = r })
  end,
  -- Abyssal Constellation: lures eat the meat they touch.
  luresEat = function(state)
    local pickups = state.pickups
    for _, L in ipairs(state.lures or {}) do
      for i = #pickups, 1, -1 do
        local k = pickups[i]
        if k.kind == "meat" then
          local dx, dy = k.cx - L.x, k.cy - L.y
          if dx * dx + dy * dy <= (LURE_HIT + 10) ^ 2 then eatPickup(state, i) end
        end
      end
    end
  end,
})

return Game
