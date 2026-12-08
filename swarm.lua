-- Reef Reaper -- the swarm: formation and waves, and every fish's flight,
-- dives and the director that sends them (moved out of game.lua, 2026-11-29,
-- to give game.lua room under Lua's 200-local limit; the code is unchanged).
-- Pure Lua: no LOVE calls. game.lua binds its helpers (Swarm.bind) and calls
-- Swarm.spawnWave, Swarm.updateFormation, Swarm.reinforce, Swarm.directSwarm
-- and Swarm.updateEnemy each tick.

local Waves = require("waves")
local Flight = require("flight")
local Champions = require("champions")
local Attackers = require("attackers")
local Beat = require("beat")

local Swarm = {}
-- The dive timer's pace: the fast rate a thinned formation used to reach,
-- now from the start of every wave (see directSwarm).
Swarm.DIVE_PACE = 0.45

-- The flanks (the user, 2026-11-30: "enemies coming on screen to create
-- formations and attack you from the top, right, and left"): a column on
-- each wall at mid-height, INSET px from the wall to the first column, COL
-- between columns, ROW between rows, swaying SWAY px up and down.
local FLANK = { INSET = 34, COL = 46, ROW = 48, SWAY = 14, SWAY_RATE = 0.8 }
Swarm.FLANK = FLANK
-- A wave comes in pulses: the top first, then one flank, then the other.
-- The next opens once KILLS of the last pulse's fish have been killed and
-- MIN_GAP s have passed, or LATEST s after the last, or as soon as nothing
-- is left alive. Each flight is warned ENTRY_WARN s ahead by a ripple where
-- it will enter (the "entrywarn" event).
Swarm.PULSE = { KILLS = 0.6, MIN_GAP = 4, LATEST = 12, THIN_GAP = 2 }
local ENTRY_WARN = 0.6
Swarm.ENTRY_WARN = ENTRY_WARN

-- Formation motion.
local SWAY, SWAY_RATE = 28, 0.55          -- px, radians/second
local BREATHE, BREATHE_RATE = 0.06, 1.7   -- fraction, radians/second
Swarm.BREATHE = BREATHE

-- Flight. Entries swim a third faster than they did (300), and a wave's
-- first flights launch FIRST s in, GAP s apart by row (were 1.0 and 0.85):
-- the user, 2026-11-30, "the enemies collecting and attacking too slowly".
local ENTRY_SPEED = 400
local OPENING = { FIRST = 0.7, GAP = 0.45, SIDE = 0.2 }
local ENTRY_TURN = 3.6            -- radians/second
local HOME_TURN = 6
local HOME_SNAP = 40              -- px: inside this, glide straight to the slot
local RETURN_SPEED = 260
local DIVE_TURN = 3.2
-- The hunt (the user, 2026-11-30: "divers should be more aggressive about
-- diving AT the player to try and get them. Make it feel like the player
-- is being hunted"): a diving Comb Jelly swims straight at where the
-- creature is going (LEAD s of its swimming ahead), turning at TURN and
-- SPEED times faster; a miss brings it back in from wherever it left the
-- water, PASSES times in all by form; each pass gives up after PASS_TIME s.
-- The creature's swimming, for the lead, is smoothed over about 1/SMOOTH s
-- and capped at MAX_V (a dash is a dodge, not a heading).
local HUNT = { TURN = 4.6, SPEED = 1.1, LEAD = 0.3, PASSES = { 2, 3, 3 }, PASS_TIME = 2.2, SMOOTH = 8, MAX_V = 420 }
Swarm.HUNT = HUNT
local WARP_TIME = 0.45
local SNIPER_CHARGE = 0.85        -- seconds of telegraph before the shot
local SCHOOL_GAP = 0.12           -- seconds between fish launching in a school's line
local SNIPER_RECOIL = 0.24
-- Refills (reinforce): from `start` s into a wave, every `every` s, about
-- `share` of the empty slots (at least 4) fly in, as flights of at most
-- `flight` fish `gap` s apart, each on its own path. When the water is thin
-- (fewer fish alive than `thin` of the open slots, or than `thinMin`), they
-- come every `thinEvery` s and fill the whole gap: a wave cleared quickly
-- loads in faster (the user, 2026-11-30: "if they get cleared quickly load
-- in enemies faster"). In thin water a fish still swimming in may break off
-- and dive (directSwarm). start was 5.
local REINFORCE = { start = 2, every = 1.3, share = 0.5, flight = 8, gap = 0.35,
                    thin = 0.35, thinMin = 6, thinEvery = 0.35 }
Swarm.REINFORCE = REINFORCE
local MOTHER_SPEED = 115
local SNIPER_CHARGE_ELDER = 1.0           -- elder lanternmaws telegraph longer...
local SNIPER_FAN = math.rad(12)           -- ...and fire a 3-bolt fan
local SECOND_BOLT = 0.2                   -- adult lanternmaws fire a second bolt this much later
local PLATED_FAN = math.rad(15)           -- adult bonehelms fire a 3-pellet fan
local WAKE_EVERY, WAKE_PELLETS, WAKE_SPEED = 0.3, 3, 140   -- elder lancers' pellet wake

-- From game.lua (Swarm.bind).
local place, emit, makeWorld, playerCenter, fireAlien, rotateAim, countAlienBullets, maxAlienBullets
local ENEMY_TYPES, FORM_HP, BOLT_SPEED, PELLET_SPEED
local SHIELD                                  -- (game.lua Game.SHIELD: the Shieldback's shell)

function Swarm.bind(t)
  place, emit, makeWorld, playerCenter = t.place, t.emit, t.makeWorld, t.playerCenter
  fireAlien, rotateAim = t.fireAlien, t.rotateAim
  countAlienBullets, maxAlienBullets = t.countAlienBullets, t.maxAlienBullets
  ENEMY_TYPES, FORM_HP, BOLT_SPEED, PELLET_SPEED = t.ENEMY_TYPES, t.FORM_HP, t.BOLT_SPEED, t.PELLET_SPEED
  SHIELD = t.SHIELD
  Attackers.bind(t)
  Champions.bind(t)
  Beat.bind({ fireAlien = fireAlien, emit = emit, countAlienBullets = countAlienBullets, maxAlienBullets = maxAlienBullets,
    playerCenter = playerCenter, ENEMY_TYPES = ENEMY_TYPES, PELLET_SPEED = PELLET_SPEED })
end

-- Where diving fish aim: the newest glowing decoy (Glow Decoy: cardfx.lua,
-- kept by the arsenal), else the creature, or where it was last seen while
-- it hides in ink, or where it was as fish e was inked (ink.lua). true third
-- when lured.
local function preyAt(state, e)
  local ds = state.arsenal and state.arsenal.decoys
  if ds then
    for i = #ds, 1, -1 do
      if ds[i].lure then return ds[i].x, ds[i].y, true end
    end
  end
  if e and e.lostX and (e.inkT or 0) > 0 then return e.lostX, e.lostY end
  local sx, sy = require("ink").seenAt(state)
  if sx then return sx, sy end
  return playerCenter(state)
end

Swarm.WARP_TIME, Swarm.SNIPER_CHARGE, Swarm.SNIPER_CHARGE_ELDER = WARP_TIME, SNIPER_CHARGE, SNIPER_CHARGE_ELDER
Swarm.SECOND_BOLT, Swarm.WAKE_PELLETS = SECOND_BOLT, WAKE_PELLETS

-- ---------------------------------------------------------------------------
-- Formation and waves
-- ---------------------------------------------------------------------------
local function isFlank(slot) return slot ~= nil and (slot.zone == "left" or slot.zone == "right") end
-- A themed wave's shapes (waves.lua THEMES). The ring follows the creature
-- slowly, opening wide as it forms and closing in over CLOSE_TIME s; the
-- ball spins at the middle of the water, its inner rings faster.
Swarm.RING = { SPIN = 0.25, FLAT = 0.85, START = 1.7, FORM = 5, CLOSE = 0.72, CLOSE_TIME = 30, FOLLOW = 0.45 }
Swarm.BALL = { SPIN = 0.9, AT = 0.42 }
-- Battle Lines (W55, waves.lua THEMES.lines): the top's rows slide SLIDE px
-- to and fro at RATE radians/s, each line the other way from the one
-- before it.
Swarm.LINES = { SLIDE = 80, RATE = 0.6 }
-- Sweeping Columns (W55, waves.lua THEMES.columns): tall columns of fish,
-- each resting at a wall, then crossing the water to the other in CROSS s;
-- one column crosses at a time, REST s apart (FIRST s into the wave the
-- first), each told WARN s ahead by the flank sweep's whoosh. A column's
-- missing places are its gap: be level with it as it passes, or dash.
-- INSET px from the wall, the next column INSET_STEP further in; its fish
-- from BELOW px under the formation's lowest row to the creature's floor
-- (no water left between the two to wait in).
Swarm.COLUMNS = { CROSS = 4.2, REST = 1.8, FIRST = 6, WARN = 0.8, INSET = 40, INSET_STEP = 56, BELOW = 36 }
local MAIN_ZONE = { top = true, ring = true, ball = true, conga = true, column = true }   -- (the walls open in their pulses)
-- The Conga (waves.lua THEMES.conga): chains that wind a figure-eight
-- through the water, each fish on its leader's trail GAP px behind; a
-- chain's head shoots at the creature every FIRE s. Kill a link and the
-- chain splits: the fish behind it leads a chain of its own, heading off
-- round the eight. SPEED px/s; RATE radians/s round the eight; AT/WIDE/TALL
-- its middle and size in the water.
Swarm.CONGA = { SPEED = 200, TURN = 3.2, GAP = 30, RATE = 0.5, FIRE = 2.6, AT = 0.5, WIDE = 0.4, TALL = 0.24,
                CHAIN_GAP = 1.0 }   -- (2026-12-05, the owner's playtest: was 165, 0.42, AT 0.42, TALL 0.3, 2.4 s; the eight below the new formation)
-- From Below: a rising flight's warning, longer than the others' (it comes
-- from behind the creature).
Swarm.RISE_WARN = 1.3
Swarm.isFlank = isFlank

local function slotPos(state, slot)
  local f = state.formation
  if isFlank(slot) then
    local W = state.world
    local dir = (slot.zone == "left") and 1 or -1
    local wall = (dir == 1) and W.left or W.right
    local mid = (W.top + W.zoneBottom) / 2
    return wall + dir * (FLANK.INSET + (slot.col - 1) * FLANK.COL),
      mid + (slot.row - ((slot.rows or 1) + 1) / 2) * FLANK.ROW + FLANK.SWAY * math.sin(f.t * FLANK.SWAY_RATE + dir)
  end
  if slot.zone == "champion" then return Champions.place(state) end   -- (champions.lua)
  if slot.zone == "conga" then                      -- (no place of its own: where its fish is)
    local o = slot.occupant
    if o and not o.dead then return o.cx, o.cy end
    return f.cx, state.world.formationTop
  end
  if slot.zone == "ring" then
    local R = Swarm.RING
    local a = 2 * math.pi * (slot.col - 1) / slot.count + f.t * R.SPIN * ((slot.row % 2 == 1) and 1 or -1)
    local r = slot.r0 * (f.ringK or 1)
    return (f.rx or f.cx) + math.cos(a) * r, (f.ry or state.world.formationTop) + math.sin(a) * r * R.FLAT
  elseif slot.zone == "column" then
    return Swarm.columnPos(state, slot)
  elseif slot.zone == "ball" then
    local B, W = Swarm.BALL, state.world
    local a = 2 * math.pi * (slot.col - 1) / slot.count + f.t * B.SPIN / slot.row * ((slot.row % 2 == 1) and 1 or -1)
    local r = slot.r0 * f.k
    return f.cx + math.cos(a) * r, W.top + (W.zoneBottom - W.top) * B.AT + math.sin(a) * r
  end
  local x = f.cx + slot.x0 * f.k
  if f.shape == "lines" then                        -- (Battle Lines: each line slides, the next the other way)
    local L = Swarm.LINES
    x = x + L.SLIDE * math.sin(f.t * L.RATE) * (((slot.line or slot.row) % 2 == 1) and 1 or -1)
  end
  return x, state.world.formationTop + slot.y0 * (1 + (f.k - 1) * 0.5)
end

-- A column's place in its cycle at formation time t (Swarm.COLUMNS): the
-- crossings it has made, whether it is crossing now and how far (0 to 1),
-- and the s until its next crossing.
function Swarm.columnPhase(t, c, n)
  local C = Swarm.COLUMNS
  local len = C.CROSS + C.REST
  local u = t - C.FIRST
  if u < 0 then
    return 0, false, 0, ((c - 1) * len) - u
  end
  local k = math.floor(u / len)                     -- the crossing in turn (column (k mod n) + 1)
  local into = u - k * len
  local done = math.max(0, math.floor((k - c) / n) + 1)  -- (its crossings in the turns before)
  local mine = (k % n) == (c - 1)
  if mine and into >= C.CROSS then done = done + 1 end
  local crossing = mine and into < C.CROSS
  local p = crossing and into / C.CROSS or 0
  -- (its next turn: the first k' >= k + 1 with k' mod n = c - 1, or this one's)
  local nextK = k + 1
  while nextK % n ~= c - 1 do nextK = nextK + 1 end
  local untilNext = crossing and 0 or (nextK * len - u)
  return done, crossing, p, untilNext
end

function Swarm.columnPos(state, slot)
  local C, W, f = Swarm.COLUMNS, state.world, state.formation
  local n = slot.cols or 1
  local done, crossing, p = Swarm.columnPhase(f.t, slot.col, n)
  local inset = C.INSET + (slot.col - 1) * C.INSET_STEP
  local a, b = W.left + inset, W.right - inset
  if slot.col % 2 == 0 then a, b = b, a end         -- (the even columns start on the right)
  if done % 2 == 1 then a, b = b, a end
  local x = a
  if crossing then
    local e = p * p * (3 - 2 * p)                   -- (eased off the wall and onto the other)
    x = a + (b - a) * e
  end
  local top = f.colTop or (W.formationTop + C.BELOW)
  local y = top + (W.zoneBottom - top) * (slot.row - 0.5) / (slot.count or 1)
  return x, y
end

local function updateFormation(state, dt)
  local f = state.formation
  f.t = f.t + dt
  f.cx = state.world.formationX + SWAY * math.sin(f.t * SWAY_RATE)
  f.k = 1 + BREATHE * math.sin(f.t * BREATHE_RATE)
  if f.shape == "ring" then
    -- Wide as it forms, then closing in; its middle drifts after the
    -- creature, kept where the ring stays in the water.
    local R, W, p = Swarm.RING, state.world, state.player
    local close = math.min(1, math.max(0, (f.t - R.FORM) / R.CLOSE_TIME))
    f.ringK = (f.t < R.FORM) and (R.START + (1 - R.START) * (f.t / R.FORM)) or (1 + (R.CLOSE - 1) * close)
    f.ringK = f.ringK * (1 + 0.04 * math.sin(f.t * 1.7))
    local reach = (f.ringR or 200) * f.ringK
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local k = math.min(1, dt * R.FOLLOW)
    f.rx, f.ry = (f.rx or px) + (px - (f.rx or px)) * k, (f.ry or py) + (py - (f.ry or py)) * k
    -- (Kept so the whole ring stays in the water: near the bottom, the
    -- creature is inside it by its lower edge.)
    local function keep(v, lo, hi) if lo > hi then return (lo + hi) / 2 end return math.max(lo, math.min(hi, v)) end
    f.rx = keep(f.rx, W.left + reach * 0.9, W.right - reach * 0.9)
    f.ry = keep(f.ry, W.top + reach * R.FLAT * 0.9, W.bottom - reach * R.FLAT * 0.92)
  elseif f.shape == "columns" and f.cols then
    -- A column about to cross: the flank sweep's whoosh from its wall.
    local C = Swarm.COLUMNS
    f.warned = f.warned or {}
    for c = 1, f.cols do
      local done, crossing, _, untilNext = Swarm.columnPhase(f.t, c, f.cols)
      local key = done + (crossing and 1 or 0)
      if not crossing and untilNext <= C.WARN and f.warned[c] ~= key then
        f.warned[c] = key
        local slot = { zone = "column", col = c, row = 1, count = 1, cols = f.cols }
        local x = Swarm.columnPos(state, slot)
        local W = state.world
        emit(state, "sweepwarn", x, (W.top + W.zoneBottom) / 2, { zone = (x < (W.left + W.right) / 2) and "left" or "right", column = c })
      end
    end
  end
end

local function newEnemy(state, kind, slot)
  local t = ENEMY_TYPES[kind]
  local form = Waves.sector(state.wave)
  local older = state.threatRules.older
  if older > 0 and form < #FORM_HP and state.rng:random() < older then form = form + 1 end
  local grow = (kind == "fry" or kind == "parasite") and 1 or Waves.hpScale(state.wave)
  local e = { type = kind, hp = t.hp * FORM_HP[form] * grow, w = t.w, h = t.h, slot = slot,
              form = form, state = "queued", cx = 0, cy = 0, vx = 0, vy = 0 }
  e.maxHp = e.hp
  place(e)
  if slot then slot.occupant = e end
  state.aliens[#state.aliens + 1] = e
  if state.run and state.mode ~= "title" then           -- (met: the Collection's fish book, fishbook.lua)
    state.run.seen = state.run.seen or {}
    state.run.seen["fish_" .. kind] = true
  end
  return e
end

-- Queue a flight of flyers into their slots along one entry path, warned
-- ENTRY_WARN s ahead by a ripple where it enters.
local function queueFlight(state, slots, pathName, side, at)
  local warn = (pathName == "rise") and Swarm.RISE_WARN or ENTRY_WARN
  local launch = math.max(at, (state.waveTime or 0) + warn)
  local k = state.world.scale
  local mx = 0                                     -- (a rising flight comes up under its middle)
  for _, slot in ipairs(slots) do mx = mx + slotPos(state, slot) end
  mx = mx / #slots / k
  for i, slot in ipairs(slots) do
    local e = newEnemy(state, slot.type, slot)
    e.launchAt = launch + (i - 1) * 0.13
    e.entry, e.side, e.entryX = pathName, side, mx
  end
  local _, y = slotPos(state, slots[1])
  local sx, sy = Flight.ENTRY[pathName](side, y / k, mx)
  state.warns = state.warns or {}
  state.warns[#state.warns + 1] = { at = launch - warn, x = sx * k, y = sy * k, side = side, path = pathName, t = warn }
end

-- A Conga chain: its fish in order, the first its head, all from one top
-- corner, each following the one before onto the water (the theme's).
local function queueChain(state, slots, at, n)
  local W = state.world
  local side = (n % 2 == 1) and 1 or -1
  local launch = math.max(at, (state.waveTime or 0) + ENTRY_WARN)
  local prev
  local x = (side == 1) and (W.left - 30) or (W.right + 30)
  local y = W.top + (W.zoneBottom - W.top) * 0.15
  for _, slot in ipairs(slots) do
    local e = newEnemy(state, slot.type, slot)
    e.launchAt, e.entry, e.side, e.pred = launch, "conga", side, prev
    e.congaU = (n - 1) * 2.1 + (side == 1 and math.pi or 0)
    e.congaX, e.congaY = x, y
    prev = e
  end
  state.warns = state.warns or {}
  state.warns[#state.warns + 1] = { at = launch - ENTRY_WARN, x = x, y = y, side = side, path = "conga", t = ENTRY_WARN }
end

local queueFlank                       -- (below: a pincer's walls fly in with the wave)

local function queueWarp(state, slot, at)
  local e = newEnemy(state, slot.type, slot)
  e.launchAt = at
  e.entry = "warp"
end

local function spawnWave(state, instant)
  local spec = Waves.build(state.wave, state.run and state.run.themes and state.run.themes[state.wave])
  local R = state.threatRules
  Waves.thin(spec, R.budget, R.fish)                  -- (the Threat's fish: waves.lua Waves.thin)
  spec.dive = spec.dive * R.dive
  spec.speed = spec.speed * R.speed
  -- The Torchfins are a difficulty (threat.lua, from Midnight I; the owner,
  -- 2026-12-04): below it, no beams, and a Loosejaw in each of their places.
  if not R.torchfin then
    spec.beam = nil
    for _, s in ipairs(spec.slots) do if s.type == "torchfin" then s.type = "sniper" end end
  end
  state.spec = spec
  require("pacelog").startWave(state)                -- (the wave's pace record: pacelog.lua)
  state.aliens = {}
  state.slots = {}
  for i, s in ipairs(spec.slots) do
    state.slots[i] = { x0 = s.x0, y0 = s.y0, row = s.row, col = s.col, type = s.type, zone = s.zone or "top", rows = s.rows,
      count = s.count, r0 = s.r0, cols = s.cols, line = s.line }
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
      end
    end
  end
  state.formation = { t = 0, cx = state.world.formationX, k = 1, shape = spec.shape }
  Beat.reset(state)                                   -- (the volleys' clock and the stage: beat.lua)
  local low = 0
  for _, s in ipairs(spec.slots) do
    if s.zone == "column" then state.formation.cols = math.max(state.formation.cols or 0, s.cols or s.col) end
    if s.zone == "top" then low = math.max(low, s.y0) end
  end
  if state.formation.cols then                        -- (Sweeping Columns: under the formation's lowest row)
    state.formation.colTop = state.world.formationTop + low * (1 + Swarm.BREATHE) + Swarm.COLUMNS.BELOW * state.world.scale
  end
  if spec.shape == "ring" then
    local outer = 0
    for _, s in ipairs(spec.slots) do outer = math.max(outer, s.r0 or 0) end
    state.formation.ringR, state.formation.ringK = outer, Swarm.RING.START
  end
  if spec.theme and not instant then
    emit(state, "theme", state.world.w / 2, state.world.h / 2, { id = spec.theme })
  end
  -- A new depth's first wave: its biome's banner (waves.lua Waves.BIOMES).
  local sec = Waves.sector(state.wave)
  local first = state.wave == 1 or Waves.sector(state.wave - 1) ~= sec
  if not instant and first and state.wave <= Waves.LAST_DEFINED then
    local bio = Waves.BIOMES[sec]
    if bio then emit(state, "biome", state.world.w / 2, state.world.h / 2, { id = bio }) end
  end
  state.waveTime = 0
  state.budgetLeft = spec.budget - #state.slots
  state.diveTimer = spec.dive
  state.fireTimer = spec.fire + 1.0
  state.snipeTimer = (spec.snipe or 0) + 2.0
  state.reinforceTimer = 0
  state.motherAt = spec.mothership and (8 + 12 * state.rng:random()) or nil
  state.nextSchool = 0
  state.motherDone = false
  -- The pulses: the top opens now; each flank waits its turn, its fish
  -- held in the budget (so reinforcements cannot spend them).
  state.warns = {}
  state.zoneOpen = { top = true, ring = true, ball = true, conga = true, column = true }
  if spec.flanksOpen then state.zoneOpen.left, state.zoneOpen.right = true, true end   -- (a pincer)
  state.pulses = {}
  local first = (state.rng:random(2) == 1) and "left" or "right"
  local nTop = 0
  for _, zone in ipairs({ first, first == "left" and "right" or "left" }) do
    local n = 0
    for _, slot in ipairs(state.slots) do if slot.zone == zone then n = n + 1 end end
    if n > 0 and not spec.flanksOpen then state.pulses[#state.pulses + 1] = { zone = zone, size = n } end
  end
  for _, slot in ipairs(state.slots) do if MAIN_ZONE[slot.zone] or spec.flanksOpen then nTop = nTop + 1 end end
  state.budgetLeft = spec.budget - nTop
  state.pulseBase, state.pulseAt, state.pulseSize = (state.run and state.run.kills) or 0, 0, nTop

  if instant then
    -- Title backdrop: the top formation already in place.
    for _, slot in ipairs(state.slots) do
      if MAIN_ZONE[slot.zone] then
        local e = newEnemy(state, slot.type, slot)
        e.state = "formation"
        e.cx, e.cy = slotPos(state, slot)
        place(e)
      end
    end
    state.budgetLeft, state.pulses = 0, {}
    return
  end

  -- Anchors warp in first; flyers arrive in flights, back rows first, each
  -- row split into a left flight and a right flight.
  local anchors, rows, walls, chains = {}, {}, { left = {}, right = {} }, {}
  for _, slot in ipairs(state.slots) do
    if slot.zone == "conga" then
      chains[slot.row] = chains[slot.row] or {}
      table.insert(chains[slot.row], slot)
    elseif isFlank(slot) then
      if spec.flanksOpen then table.insert(walls[slot.zone], slot) end   -- (a pincer's: at once; else its pulse)
    elseif ENEMY_TYPES[slot.type].anchor then
      anchors[#anchors + 1] = slot
    else
      rows[slot.row] = rows[slot.row] or { left = {}, right = {} }
      local cols = 0
      for _, s in ipairs(spec.slots) do if s.zone == slot.zone and s.row == slot.row and s.col > cols then cols = s.col end end
      local half = (slot.col <= cols / 2) and "left" or "right"
      table.insert(rows[slot.row][half], slot)
    end
  end
  for i, slot in ipairs(anchors) do queueWarp(state, slot, 0.5 + (i - 1) * 0.06) end
  for n, chain in ipairs(chains) do
    table.sort(chain, function(a, b) return a.col < b.col end)
    queueChain(state, chain, OPENING.FIRST + (n - 1) * Swarm.CONGA.CHAIN_GAP, n)
  end
  for _, zone in ipairs({ "left", "right" }) do
    if #walls[zone] > 0 then queueFlank(state, walls[zone], OPENING.FIRST + ((zone == "left") and 0 or OPENING.SIDE)) end
  end

  local group = 0
  local rowNumbers = {}
  for r in pairs(rows) do rowNumbers[#rowNumbers + 1] = r end
  table.sort(rowNumbers)
  for _, r in ipairs(rowNumbers) do
    local left, right = rows[r].left, rows[r].right
    table.sort(left, function(a, b) return a.col < b.col end)    -- outermost first
    table.sort(right, function(a, b) return a.col > b.col end)
    local path = spec.entry or Flight.ENTRY_NAMES[group % #Flight.ENTRY_NAMES + 1]
    if #left > 0 then queueFlight(state, left, path, 1, OPENING.FIRST + group * OPENING.GAP) end
    if #right > 0 then queueFlight(state, right, path, -1, OPENING.FIRST + group * OPENING.GAP + OPENING.SIDE) end
    group = group + 1
  end
  Swarm.makeElites(state)
end

-- The wave's elites (elites.lua): its cap, plus any a tide adds, among its
-- formation fish. The rng is drawn only when the wave has elites.
function Swarm.makeElites(state)
  local Elites = require("elites")
  local n = Elites.cap(state.wave, (state.eliteBonus or 0) + (state.descentElites or 0))   -- (a Wreck's: descent.lua)
  state.descentElites = nil
  if n <= 0 then return end
  local pool = {}
  for _, a in ipairs(state.aliens) do
    if a.slot and Elites.CAN[a.type] then pool[#pool + 1] = a end
  end
  local rng = state.rng
  for _ = 1, math.min(n, #pool) do
    local a = table.remove(pool, math.floor(rng:random() * #pool) + 1)
    Elites.apply(a, Elites.roll(rng, a.type))
    if state.run and state.mode ~= "title" then          -- (met: the Collection's ELITES tab, fishbook.lua)
      state.run.seen = state.run.seen or {}
      state.run.seen["elite_" .. a.elite] = true
    end
  end
end

-- A free formation slot nearest (x, y), or nil.
function Swarm.nearestFreeSlot(state, x, y)
  local best, bestD
  for _, slot in ipairs(state.slots or {}) do
    if not slot.occupant and slot.zone ~= "conga" and (not state.zoneOpen or state.zoneOpen[slot.zone or "top"]) then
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
-- One fish at (x, y), crawling at the creature (a boss's summons:
-- bosskit.lua), at speed px/s.
function Swarm.spawnCrawler(state, kind, x, y, speed)
  local e = newEnemy(state, kind, nil)
  e.cx, e.cy = x, y
  e.state, e.crawl, e.summoned = "crawling", speed or ENEMY_TYPES[kind].crawl or 110, true
  place(e)
  return e
end

function Swarm.spawnBrood(state, a, brood)
  local rng = state.rng
  for i = 1, brood.n do
    local e = newEnemy(state, brood.kind, nil)
    local ang = i / brood.n * 2 * math.pi + rng:random()
    e.cx, e.cy = a.cx + math.cos(ang) * 14, a.cy + math.sin(ang) * 14
    e.vx, e.vy = math.cos(ang) * 120, math.sin(ang) * 120
    local slot = (brood.kind == "fry") and Swarm.nearestFreeSlot(state, e.cx, e.cy) or nil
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
-- Flights of a flank's fish in from its wall, REINFORCE.flight at a time.
queueFlank = function(state, slots, at)
  table.sort(slots, function(a, b) if a.row ~= b.row then return a.row < b.row end return a.col < b.col end)
  for k = 0, math.ceil(#slots / REINFORCE.flight) - 1 do
    local flight = {}
    for j = k * REINFORCE.flight + 1, math.min(#slots, (k + 1) * REINFORCE.flight) do flight[#flight + 1] = slots[j] end
    queueFlight(state, flight, "flank", (flight[1].zone == "left") and 1 or -1, at + k * REINFORCE.gap)
  end
end

-- The ripples that warn of each flight (queueFlight), when their time comes.
local function sendWarns(state)
  local w = state.warns
  if not w then return end
  for i = #w, 1, -1 do
    if state.waveTime >= w[i].at then
      emit(state, "entrywarn", w[i].x, w[i].y, { side = w[i].side, path = w[i].path, t = w[i].t or ENTRY_WARN })
      table.remove(w, i)
    end
  end
end

-- Open the next pulse: its flank fills from its wall.
local function openPulse(state)
  local p = table.remove(state.pulses, 1)
  state.zoneOpen[p.zone] = true
  state.pulseBase, state.pulseAt, state.pulseSize = state.run.kills, state.waveTime, p.size
  local slots = {}
  for _, slot in ipairs(state.slots) do
    if slot.zone == p.zone and not slot.occupant and #slots < state.budgetLeft then slots[#slots + 1] = slot end
  end
  if #slots > 0 then queueFlank(state, slots, state.waveTime) end
  state.budgetLeft = state.budgetLeft - #slots
  local W = state.world
  emit(state, "pulse", (p.zone == "left") and W.left or W.right, (W.top + W.zoneBottom) / 2, { zone = p.zone })
end

-- Whether the water is thin: fewer slotted fish alive than REINFORCE.thin
-- of the open zones' slots, or than REINFORCE.thinMin.
local function thinWater(state)
  local alive, open = 0, 0
  for _, a in ipairs(state.aliens) do
    if a.slot then alive = alive + 1 end
  end
  for _, slot in ipairs(state.slots or {}) do
    if not state.zoneOpen or state.zoneOpen[slot.zone or "top"] then open = open + 1 end
  end
  return alive < math.max(REINFORCE.thinMin, open * REINFORCE.thin)
end
Swarm.thinWater = thinWater

local function updatePulses(state)
  local p = state.pulses and state.pulses[1]
  if not p or state.budgetLeft <= 0 or state.boss then return end
  local since = state.waveTime - state.pulseAt
  local killed = state.run.kills - state.pulseBase
  if (killed >= Swarm.PULSE.KILLS * state.pulseSize and since >= Swarm.PULSE.MIN_GAP)
     or since >= Swarm.PULSE.LATEST
     or (since >= Swarm.PULSE.THIN_GAP and state.waveTime >= REINFORCE.start and thinWater(state)) then
    openPulse(state)
  end
end

-- Stragglers (2026-12-04, overnight; the bot's sweep found a creature with
-- no spit left hunting a lone Bonehelm in a wall's column): once the
-- budget is spent and STRAGGLE.N or fewer fish have held their places
-- STRAGGLE.WAIT s, they leave them and come for the creature, crawling at
-- STRAGGLE.CRAWL px/s. A champion keeps its own moves.
-- The pacing proposal's switches (W5, 2026-12-05; research/pacing-proposal.md,
-- local):
--   STILL  true: the clock waits for still water (any fish diving, swimming
--          in or back restarts it; measured, that was 75% of a wave's tail,
--          so the rule almost never fired). false: it counts whenever few
--          enough fish are left; the ones holding their places then come.
--   SHARE  the count rises to this share of the wave's places (0: N alone).
-- The owner's pick (2026-12-05, the proposal's A2): STILL off, WAIT 2 s (was
-- 12), SHARE 0.1, CRAWL 220 px/s (was 110): the last tenth of a wave comes
-- for the creature 2 s after the count drops (with STILL on and SHARE 0 the
-- rule is as first built).
Swarm.STRAGGLE = { N = 3, WAIT = 2, CRAWL = 220, STILL = false, SHARE = 0.1 }
local function stragglers(state, dt)
  local G = Swarm.STRAGGLE
  if (state.budgetLeft or 0) > 0 or state.boss then state.straggleT = 0; return end
  local held, left = {}, 0
  for _, a in ipairs(state.aliens) do
    if a.slot and not a.dead then
      if a.state ~= "formation" and a.state ~= "warping" and G.STILL then state.straggleT = 0; return end   -- (the water still moving)
      if not a.champion then
        left = left + 1
        if a.state == "formation" or G.STILL then held[#held + 1] = a end
      end
    end
  end
  local most = math.max(G.N, math.floor(G.SHARE * #(state.slots or {})))
  if left == 0 or left > most then state.straggleT = 0; return end
  state.straggleT = (state.straggleT or 0) + dt
  if state.straggleT < G.WAIT then return end
  state.straggleT = 0
  if #held == 0 then return end                  -- (all already coming: STILL off)
  for _, a in ipairs(held) do
    if a.state == "formation" then
      a.state, a.crawl, a.vx, a.vy = "crawling", G.CRAWL, 0, 0
    end
  end
  emit(state, "stragglers", state.world.w / 2, state.world.h / 2, { n = #held })
end

local function reinforce(state, dt)
  Champions.update(state, dt)                       -- (its arrival judged before the wave's end)
  stragglers(state, dt)
  sendWarns(state)
  updatePulses(state)
  -- The budget held for flanks still to open.
  local reserved = 0
  for _, p in ipairs(state.pulses or {}) do reserved = reserved + p.size end
  local spend = state.budgetLeft - reserved
  if spend <= 0 or state.waveTime < REINFORCE.start then return end
  local thin = thinWater(state)
  state.reinforceTimer = state.reinforceTimer - dt
  if thin then state.reinforceTimer = math.min(state.reinforceTimer, REINFORCE.thinEvery) end
  if state.reinforceTimer > 0 then return end
  state.reinforceTimer = REINFORCE.every

  local empty = {}
  for _, slot in ipairs(state.slots) do
    if not slot.occupant and (not state.zoneOpen or state.zoneOpen[slot.zone or "top"]) then empty[#empty + 1] = slot end
  end
  if #empty == 0 then return end
  for i = #empty, 2, -1 do                       -- seeded shuffle
    local j = state.rng:random(i)
    empty[i], empty[j] = empty[j], empty[i]
  end
  local share = thin and 1 or REINFORCE.share         -- thin water: the whole gap at once
  local n = math.min(math.max(4, math.ceil(#empty * share)), #empty, spend)
  local flyers, flank, chain = {}, { left = {}, right = {} }, {}
  for i = 1, n do
    local slot = empty[i]
    if slot.zone == "conga" then
      chain[#chain + 1] = slot                      -- (a Conga's: a new chain)
    elseif isFlank(slot) then
      table.insert(flank[slot.zone], slot)
    elseif ENEMY_TYPES[slot.type].anchor then
      queueWarp(state, slot, state.waveTime + (i - 1) * 0.1)
    else
      flyers[#flyers + 1] = slot
    end
  end
  for _, zone in ipairs({ "left", "right" }) do
    if #flank[zone] > 0 then queueFlank(state, flank[zone], state.waveTime) end
  end
  if #chain > 0 then
    state.chainsSent = (state.chainsSent or 0) + 1
    queueChain(state, chain, state.waveTime, state.chainsSent)
  end
  if #flyers > 0 then
    local side = (state.rng:random(2) == 1) and 1 or -1
    for k = 0, math.ceil(#flyers / REINFORCE.flight) - 1 do
      local flight = {}
      for j = k * REINFORCE.flight + 1, math.min(#flyers, (k + 1) * REINFORCE.flight) do flight[#flight + 1] = flyers[j] end
      local path = state.spec.entry or Flight.ENTRY_NAMES[state.rng:random(#Flight.ENTRY_NAMES)]
      queueFlight(state, flight, path, side, state.waveTime + k * REINFORCE.gap)
      side = -side
    end
  end
  state.budgetLeft = state.budgetLeft - n
end


-- ---------------------------------------------------------------------------
-- Flight, dives and the director
-- ---------------------------------------------------------------------------
local function beginEntry(state, e)
  if e.entry == "warp" then
    e.state, e.warp = "warping", WARP_TIME
    e.cx, e.cy = slotPos(state, e.slot)
    emit(state, "warp", e.cx, e.cy, { type = e.type })
  elseif e.entry == "conga" then
    e.state = "conga"
    e.cx, e.cy, e.vx, e.vy = e.congaX, e.congaY, 0, 0
    e.trail = { e.cx, e.cy }
    e.fireAt = Swarm.CONGA.FIRE * (0.6 + 0.8 * state.rng:random())
  else
    local k = state.world.scale                       -- entry paths are drawn for the screen
    local _, slotY = slotPos(state, e.slot)
    local sx, sy, wps = Flight.ENTRY[e.entry](e.side, slotY / k, e.entryX)
    for _, wp in ipairs(wps) do wp[1], wp[2] = wp[1] * k, wp[2] * k end
    e.state = "entering"
    e.cx, e.cy, e.vx, e.vy = sx * k, sy * k, 0, 0
    e.wps, e.wp = wps, 1
  end
  place(e)
end

-- The point gap px back along a trail (flat x, y pairs, oldest first) from
-- (x, y), and whether the trail reached that far (else its oldest point).
local function trailBack(trail, x, y, gap)
  local px, py, left = x, y, gap
  for i = #trail - 1, 1, -2 do
    local tx, ty = trail[i], trail[i + 1]
    local d = math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2)
    if d >= left and d > 0 then
      local u = left / d
      return px + (tx - px) * u, py + (ty - py) * u, true
    end
    left = left - d
    px, py = tx, ty
  end
  return px, py, false
end

-- One Conga fish's swim (Swarm.CONGA): a head steers round the eight and
-- shoots at the creature; a follower lies on its leader's trail GAP px back.
-- A follower whose leader is dead (or torn from the chain) leads the rest
-- of its chain on round the eight from there.
function Swarm.congaStep(state, e, dt)
  local C, W = Swarm.CONGA, state.world
  local lead = e.pred
  if lead and (lead.dead or lead.state ~= "conga") then
    e.pred = nil
    e.congaU = (lead.congaU or e.congaU or 0) + math.pi * 0.6
    e.fireAt = (state.spec.congaFire or C.FIRE) * 0.5
    emit(state, "congasplit", e.cx, e.cy, { type = e.type })
    lead = nil
  end
  local ox, oy = e.cx, e.cy
  if lead then
    e.cx, e.cy = trailBack(lead.trail, lead.cx, lead.cy, C.GAP * W.scale)
    e.congaU = lead.congaU
    if dt > 0 then e.vx, e.vy = (e.cx - ox) / dt, (e.cy - oy) / dt end
  else
    local speed = C.SPEED * W.scale * state.spec.speed
    e.congaU = (e.congaU or 0) + C.RATE * state.spec.speed * dt
    local zt, zb = W.top, W.zoneBottom
    local tx = (W.left + W.right) / 2 + (W.right - W.left) * C.WIDE * math.sin(e.congaU)
    local ty = zt + (zb - zt) * C.AT + (zb - zt) * C.TALL * math.sin(2 * e.congaU)
    Flight.steer(e, tx, ty, speed, C.TURN, dt)
    e.fireAt = (e.fireAt or C.FIRE) - dt
    if e.fireAt <= 0 and state.spec.beat then
      e.fireAt = state.spec.congaFire or C.FIRE           -- (on the beat the heads fire together: beat.lua)
    elseif e.fireAt <= 0 then
      e.fireAt = state.spec.congaFire or C.FIRE
      if e.cx > W.left and e.cx < W.right and e.cy > zt and countAlienBullets(state) < maxAlienBullets(state) then
        local px, py = preyAt(state, e)
        fireAlien(state, e.cx, e.cy, px, py, PELLET_SPEED, nil, e.type, e)
      end
    end
  end
  -- Its own trail, for the fish behind it.
  local tr = e.trail
  if (e.cx - tr[#tr - 1]) ^ 2 + (e.cy - tr[#tr]) ^ 2 >= 9 then
    tr[#tr + 1], tr[#tr + 2] = e.cx, e.cy
    if #tr > 80 then table.remove(tr, 1); table.remove(tr, 1) end
  end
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
  for i, wp in ipairs(list) do out[i] = { wp[1], wp[2], track = wp.track, tracky = wp.tracky, hunt = wp.hunt } end
  return out
end

-- A dive: a hook, a swing, a run at the ship and out the bottom. A school
-- follower flies its leader's path (as it was at launch), so the school
-- strings out in a line behind it.
local function startDive(state, e)
  local t = ENEMY_TYPES[e.type]
  local px, py = preyAt(state, e)
  local side = (px < e.cx) and -1 or 1
  e.state = "diving"
  e.shot = false
  e.looped, e.wakes, e.wakeTimer = false, 0, WAKE_EVERY
  e.diveX0 = isFlank(e.slot) and e.cx or nil
  e.huntT, e.passes = 0, (e.type == "diver") and HUNT.PASSES[math.min(3, e.form or 1)] or 1
  if e.leader and e.leader.diveWps then
    e.wps = copyWaypoints(e.leader.diveWps)
  elseif e.type == "diver" then
    -- A Comb Jelly hunts: a short hook, then straight at the creature.
    local hook
    if isFlank(e.slot) then
      local dir = (e.slot.zone == "left") and 1 or -1
      hook = { e.cx - dir * 20, e.cy - 30 }
    else
      hook = { e.cx - side * 30, e.cy + 25 }
    end
    e.wps = { hook, { px, py, hunt = true } }
    e.diveWps = copyWaypoints(e.wps)
  elseif isFlank(e.slot) then
    -- From a flank: a rear-up against the wall, then across at the
    -- creature's height and out the far wall.
    local dir = (e.slot.zone == "left") and 1 or -1
    local W = state.world
    e.wps = {
      { e.cx - dir * 20, e.cy - 40 },
      { e.cx + dir * 140, (e.cy + py) / 2 },
      { px, py, track = true, tracky = true },
      { (dir == 1) and (W.w + 140) or -140, py + (py - e.cy) * 0.3 },
    }
    e.diveWps = copyWaypoints(e.wps)
  else
    e.wps = {
      { e.cx - side * 50, e.cy + 40 },                 -- a small hook away first
      { e.cx + side * 110, e.cy + 150 },
      { px, math.max(py, e.cy + 80), track = true, tracky = true },  -- toward the creature, at its height
      { px + side * 90, state.world.h + 60 },          -- and out the bottom
    }
    e.diveWps = copyWaypoints(e.wps)
  end
  e.wp, e.vx, e.vy = 1, 0, 1
  e.speed = t.diveSpeed * state.spec.speed * (e.diveSpeedMul or 1) * ((e.type == "diver") and HUNT.SPEED or 1)
  emit(state, "dive", e.cx, e.cy, { type = e.type })
end

-- Spineburr (research/enemy-design.md 2.1 #5): its ring of spines, n spokes
-- (four more from the adult on).
local function mineRing(state, e, phase)
  local mine = ENEMY_TYPES[e.type].mine
  local n = (e.form >= 2) and (mine.spokes + 4) or mine.spokes
  local v = PELLET_SPEED * mine.speed
  for k = 0, n - 1 do
    local a = phase + k / n * 2 * math.pi
    fireAlien(state, e.cx, e.cy, e.cx + math.cos(a) * 100, e.cy + math.sin(a) * 100, v, nil, e.type, e)
  end
end

-- Its fuse runs out: the ring, and (an elder) a second one offset 22 degrees
-- half a second later; then it is spent.
local function burstMine(state, e)
  e.ringPhase = state.rng:random() * 2 * math.pi
  mineRing(state, e, e.ringPhase)
  emit(state, "mineburst", e.cx, e.cy, { form = e.form })
  if e.form >= 3 then
    e.state, e.ringT = "burst", 0.5
  else
    e.gone = true
  end
end

-- A Lantern Shoal's leader dies (killAlien): its school scatters outward
-- ("flash expansion", research 2.2 #1), then swims home; an adult leader's
-- death also throws 4 pellets.
function Swarm.scatter(state, lead)
  local n = 0
  for _, a in ipairs(state.aliens) do
    if a.leader == lead and (a.state == "windup" or a.state == "diving") then
      local dx, dy = a.cx - lead.cx, a.cy - lead.cy
      local d = math.sqrt(dx * dx + dy * dy)
      if d < 1 then dx, dy, d = state.rng:random() - 0.5, -1, 1 end
      a.state, a.scatterT = "scatter", 0.6
      a.vx, a.vy = dx / d * 320, dy / d * 320
      a.leader, a.school = nil, nil
      n = n + 1
    end
  end
  if n > 0 then
    if (lead.form or 1) >= 2 then
      for k = 0, 3 do
        local ang = k * math.pi / 2 + math.pi / 4
        fireAlien(state, lead.cx, lead.cy, lead.cx + math.cos(ang) * 100, lead.cy + math.sin(ang) * 100, PELLET_SPEED * 0.8, nil, lead.type, lead)
      end
    end
    emit(state, "scatter", lead.cx, lead.cy, { n = n })
  end
end

-- Flashstep (elites.lua): a short hop sideways every few seconds, a flash
-- first. Only a fish swimming free can hop (one in formation keeps its slot).
local FREE = { diving = true, returning = true, entering = true, scatter = true, crawling = true }
local function flashstep(state, e, dt)
  e.blinkAt = (e.blinkAt or (3 + 3 * state.rng:random())) - dt
  if e.blinkAt <= 0.5 and not e.blinkTell then
    e.blinkTell = true
    emit(state, "blinktell", e.cx, e.cy)
  end
  if e.blinkAt <= 0 then
    e.blinkAt, e.blinkTell = 5.5 + 3.5 * state.rng:random(), false
    if FREE[e.state] then
      local W = state.world
      local side = (state.rng:random() < 0.5) and -1 or 1
      local x0 = e.cx
      e.cx = math.max(W.left + e.w, math.min(W.right - e.w, e.cx + side * (70 + 40 * state.rng:random())))
      emit(state, "blink", x0, e.cy, { tx = e.cx })
    end
  end
end

-- A Shieldback turns its shell toward the creature (game.lua Game.SHIELD).
local function turnShell(state, e, dt)
  if (e.shellOpen or 0) > 0 then e.shellOpen = e.shellOpen - dt end       -- (cracked open: a while)
  -- (The chips mend only once it is left alone a MEND s.)
  if (e.shellChips or 0) > 0 and (state.waveTime or 0) - (e.chipAt or -99) > SHIELD.MEND then
    e.shellChips = math.max(0, e.shellChips - dt / SHIELD.MEND)
  end
  local px, py = playerCenter(state)
  local want = math.atan2(py - e.cy, px - e.cx)
  local face = e.face or want
  local d = (want - face + math.pi) % (2 * math.pi) - math.pi
  local step = SHIELD.TURN * dt
  e.face = face + math.max(-step, math.min(step, d))
end

local function updateEnemy(state, e, dt)
  if e.type == "shieldback" and e.state ~= "queued" then turnShell(state, e, dt) end
  if e.champion and Champions.updateEnemy(state, e, dt) then
    place(e)
    return
  end
  local real = dt
  if e.slowT then                          -- Blood in the Water: half speed in a pool
    e.slowT = e.slowT - dt
    if e.slowT <= 0 then e.slowT = nil end
    dt = dt * require("traits").BLOOD_SLOW
  end
  if e.baitT then                          -- Bright Bait: slower still (cardfx.lua CardFx.bait)
    dt = dt * e.baitSpeed
    e.baitT = e.baitT - real
    if e.baitT <= 0 then e.baitT, e.baitSpeed = nil, nil end
  end
  if e.elite == "flashstep" then flashstep(state, e, dt) end
  if e.volley then Beat.tick(state, e, dt) end        -- (a volley's tell and its fire: beat.lua)
  if Attackers.updateEnemy(state, e, dt) then         -- the new attackers' swimming (attackers.lua)
    place(e)
    return
  end
  local s = e.state
  if s == "queued" then
    if state.waveTime >= e.launchAt then beginEntry(state, e) end
    return
  elseif s == "warping" then
    e.cx, e.cy = slotPos(state, e.slot)
    e.warp = e.warp - dt
    if e.warp <= 0 then e.state = "formation" end
  elseif s == "conga" then
    Swarm.congaStep(state, e, dt)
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
    if e.charge and not e.volley then
      e.charge = e.charge - dt
      if e.charge <= 0 then
        e.charge = nil
        e.recoil = SNIPER_RECOIL
        local x, y = e.cx, e.cy + e.h / 2
        fireAlien(state, x, y, e.aimX, e.aimY, BOLT_SPEED, "bolt", e.type, e)
        if e.fan then
          for _, ang in ipairs({ -SNIPER_FAN, SNIPER_FAN }) do
            local tx, ty = rotateAim(x, y, e.aimX, e.aimY, ang)
            fireAlien(state, x, y, tx, ty, BOLT_SPEED, "bolt", e.type, e)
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
        fireAlien(state, e.cx, e.cy + e.h / 2, e.aimX, e.aimY, BOLT_SPEED, "bolt", e.type, e)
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
      local px, py = preyAt(state, e)
      wp[1] = wp[1] + (px - wp[1]) * math.min(1, dt * t.homing)
      if wp.tracky then wp[2] = wp[2] + (py - wp[2]) * math.min(1, dt * t.homing) end
    end
    if wp and wp.hunt then
      -- On the creature, and where it is swimming; a pass gives up in time.
      local px, py, lured = preyAt(state, e)
      local lead = lured and 0 or HUNT.LEAD
      wp[1] = px + (state.preyVX or 0) * lead
      wp[2] = py + (state.preyVY or 0) * lead
      e.huntT = (e.huntT or 0) + dt
      if e.huntT > HUNT.PASS_TIME then e.wp, wp = e.wp + 1, nil end
    end
    if wp then
      local turn = wp.hunt and HUNT.TURN or DIVE_TURN
      Flight.steer(e, wp[1], wp[2], e.speed, turn, dt)
      if Flight.reached(e, wp[1], wp[2], e.speed, turn) then e.wp = e.wp + 1 end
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
          fireAlien(state, e.cx, e.cy + e.h / 2, nil, nil, WAKE_SPEED, nil, e.type, e)
        end
      end
    end
    local shotDue
    if e.diveX0 then shotDue = math.abs(e.cx - e.diveX0) >= 150 * state.world.scale     -- a flank's, across
    else shotDue = e.cy >= 300 * state.world.scale and e.vy > 0 end
    if not e.shot and shotDue then
      e.shot = true
      if not state.spec.beat and state.rng:random() < t.diveShot and countAlienBullets(state) < maxAlienBullets(state) then
        local px, py = playerCenter(state)
        fireAlien(state, e.cx, e.cy + e.h / 2, px, py, PELLET_SPEED, nil, e.type, e)
      end
    end
    local outBottom = e.cy > state.world.h + 40
    local outAny = outBottom or e.cy < -50 or e.cx < -60 or e.cx > state.world.w + 60
    if outAny and (e.passes or 1) > 1 then
      -- A hunter missed: it turns back in at the creature for another pass.
      e.passes, e.huntT, e.looped = e.passes - 1, 0, true
      local px, py = preyAt(state, e)
      e.wps, e.wp = { { px, py, hunt = true } }, 1
      local dx, dy = px - e.cx, py - e.cy
      local d = math.sqrt(dx * dx + dy * dy)
      if d > 1 then e.vx, e.vy = dx / d * e.speed, dy / d * e.speed end
      emit(state, "dive", e.cx, e.cy, { type = e.type, again = true })
    elseif outBottom or (e.looped and e.cy < -50)
        or e.cx < -100 or e.cx > state.world.w + 100 or e.cy < -100 then
      -- Out of the water: re-enter from the top and fly home. Out of the
      -- sides or the top too: a fast diver can count its last waypoint
      -- reached mid-turn and fly on heading away (a softlock the balance
      -- bot found at Threat 10: the wave could never end).
      e.state = "returning"
      e.cx, e.cy = slotPos(state, e.slot)
      if isFlank(e.slot) then                         -- a flank's: back in from its own wall
        local dir = (e.slot.zone == "left") and 1 or -1
        e.cx = (dir == 1) and -40 or (state.world.w + 40)
        e.vx, e.vy = dir * RETURN_SPEED, 0
      else
        e.cy = -40
        e.vx, e.vy = 0, RETURN_SPEED
      end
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
  elseif s == "drifting" then
    -- A Spineburr sinking from its slot to the edge of the creature's zone.
    local mine = ENEMY_TYPES[e.type].mine
    local stopY = state.world.zoneTop - 30 * state.world.scale
    e.vx, e.vy = 0, mine.drift * state.spec.speed
    e.cy = math.min(stopY, e.cy + e.vy * dt)
    if e.cy >= stopY then
      e.state, e.fuse, e.vy = "fusing", mine.fuse, 0
      emit(state, "minefuse", e.cx, e.cy, { form = e.form })
    end
  elseif s == "fusing" then
    e.fuse = e.fuse - dt
    if e.fuse <= 0 then burstMine(state, e) end
  elseif s == "burst" then
    e.ringT = e.ringT - dt
    if e.ringT <= 0 then
      mineRing(state, e, e.ringPhase + math.rad(22))
      e.gone = true
    end
  elseif s == "hooking" then
    -- A Hookfang (research 2.2 #2) swims to hang above the zone, following
    -- the creature as it comes.
    local hook = ENEMY_TYPES[e.type].hook
    local px = playerCenter(state)
    local W = state.world
    e.hookX = e.hookX + (px - e.hookX) * math.min(1, dt * 1.5)
    local tx = math.max(W.left + e.w, math.min(W.right - e.w, e.hookX))
    local ty = W.zoneTop - 70 * W.scale
    local dx, dy = tx - e.cx, ty - e.cy
    local d = math.sqrt(dx * dx + dy * dy)
    local step = hook.glide * state.spec.speed * dt
    if d <= step then
      e.cx, e.cy, e.vx, e.vy = tx, ty, 0, 0
      e.state, e.lock, e.laneX = "locking", hook.lock, tx
      emit(state, "hooklock", e.cx, e.cy, { form = e.form })
    else
      e.vx, e.vy = dx / d * hook.glide, dy / d * hook.glide
      e.cx, e.cy = e.cx + dx / d * step, e.cy + dy / d * step
    end
  elseif s == "locking" then
    -- Its lane drawn (main.lua), its jaw opening: then the rush.
    e.lock = e.lock - dt
    if e.lock <= 0 then
      local hook = ENEMY_TYPES[e.type].hook
      e.state, e.vx, e.vy = "rushing", 0, hook.rush
      e.wakeLeft = hook.wake
      e.wakeStep = (state.world.h - e.cy) / (hook.wake + 1)
      e.nextWake = e.cy + e.wakeStep
      emit(state, "hookrush", e.cx, e.cy)
    end
  elseif s == "rushing" then
    -- Straight down its lane, leaving a line of slow pellets; an adult rushes
    -- back up it.
    e.cy = e.cy + e.vy * dt
    if e.vy > 0 and e.wakeLeft > 0 and e.cy >= e.nextWake then
      e.wakeLeft, e.nextWake = e.wakeLeft - 1, e.nextWake + e.wakeStep
      fireAlien(state, e.cx, e.cy, nil, nil, 40, nil, e.type, e)
    end
    if e.vy > 0 and e.cy > state.world.h + 60 then
      if e.form >= 2 and not e.backRush then
        e.backRush, e.vy = true, -ENEMY_TYPES[e.type].hook.rush
        emit(state, "hookrush", e.cx, state.world.h)
      else
        e.state, e.backRush = "returning", nil
        e.cx, e.cy = slotPos(state, e.slot)
        e.cy, e.vx, e.vy = -40, 0, RETURN_SPEED
      end
    elseif e.vy < 0 and e.cy < -60 then
      e.state, e.backRush = "returning", nil
      e.cx = slotPos(state, e.slot)
      e.vx, e.vy = 0, RETURN_SPEED
    end
  elseif s == "scatter" then
    e.scatterT = e.scatterT - dt
    local k = 1 - math.min(1, dt * 2)
    e.vx, e.vy = e.vx * k, e.vy * k
    e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
    if e.scatterT <= 0 then e.state = "returning" end
  elseif s == "rifttell" then
    -- A Riftworm (hazards.lua): its lane telegraphed at the seabed, then the
    -- strike up the lane, then its head lies exposed.
    e.riftT = e.riftT - dt
    if e.riftT <= 0 then
      local W = state.world
      e.state, e.riftT = "riftstrike", 0.3
      e.h = e.fullH
      e.cy = W.bottom - e.h / 2
      emit(state, "riftstrike", e.cx, W.bottom, { h = e.h })
    end
  elseif s == "riftstrike" then
    e.riftT = e.riftT - dt
    if e.riftT <= 0 then
      local W = state.world
      e.state, e.riftT = "riftexposed", 1.0
      e.h = e.fullH * 0.3
      e.cy = W.bottom - e.h / 2
    end
  elseif s == "riftexposed" then
    e.riftT = e.riftT - dt
    if e.riftT <= 0 then e.gone = true end
  end
  place(e)
end

-- Send out a school led by leader: up to spec.school - 1 of its nearest
-- row-mates that can dive follow it, launching SCHOOL_GAP apart.
local launchSchool
-- A school's line: the top's rows; a flank's columns.
local function lineOf(slot)
  if isFlank(slot) then return slot.zone .. slot.col end
  if slot.zone ~= "top" then return slot.zone .. slot.row end   -- (a ring's or a ball's: its ring)
  return slot.row
end
local function posIn(slot) return isFlank(slot) and slot.row or slot.col end

launchSchool = function(state, leader, inFormation, extra)
  state.nextSchool = state.nextSchool + 1
  local id = state.nextSchool
  local windup = ENEMY_TYPES[leader.type].windup * require("trophyfx").tellMul(state)   -- (Lateral Line, a trophy: longer)
  leader.state, leader.windup, leader.school, leader.leader = "windup", windup, id, nil
  local mates = {}
  local line = lineOf(leader.slot)
  for _, a in ipairs(inFormation) do
    if a ~= leader and a.state == "formation" and lineOf(a.slot) == line
       and (ENEMY_TYPES[a.type].diveWeight or 0) > 0 and a.slot.zone ~= "column" then
      mates[#mates + 1] = a
    end
  end
  local col = posIn(leader.slot)
  table.sort(mates, function(x, y)
    local dx, dy = math.abs(posIn(x.slot) - col), math.abs(posIn(y.slot) - col)
    if dx ~= dy then return dx < dy end
    return posIn(x.slot) < posIn(y.slot)
  end)
  for i = 1, math.min((state.spec.school or 1) - 1, #mates) do
    local m = mates[i]
    m.state, m.windup = "windup", windup + i * SCHOOL_GAP
    m.school, m.leader = id, leader
  end
  emit(state, "school", leader.cx, leader.cy, { size = 1 + math.min((state.spec.school or 1) - 1, #mates) })

  -- Adult gnashers dive as a mirrored pair of schools; elders add a third
  -- from the middle of the row.
  if leader.type == "drone" and (leader.form or 1) >= 2 and not extra and leader.slot.zone == "top" then
    local lo, hi = math.huge, -math.huge
    for _, sl in ipairs(state.slots) do
      if sl.zone == "top" and sl.row == leader.slot.row then lo, hi = math.min(lo, sl.col), math.max(hi, sl.col) end
    end
    local cols = { lo + hi - leader.slot.col }
    if leader.form >= 3 then cols[2] = math.floor((lo + hi) / 2 + 0.5) end
    -- Each extra school is led by the fish still in formation nearest that
    -- column that can dive (a fry settled in the row cannot: no windup).
    for _, c in ipairs(cols) do
      local best, bestD
      for _, a in ipairs(inFormation) do
        if a.state == "formation" and not isFlank(a.slot) and a.slot.row == leader.slot.row
           and (ENEMY_TYPES[a.type].diveWeight or 0) > 0 then
          local d = math.abs(a.slot.col - c)
          if not bestD or d < bestD then best, bestD = a, d end
        end
      end
      if best and Beat.mayDive(state) then launchSchool(state, best, inFormation, true) end   -- (the beat's cap counts them)
    end
  end
end

-- Pick dives, formation shots, sniper charges and the mothership.
local formationScratch = {}       -- reused each tick (read only within it)
local PLATED_FAN_ANGLES = { -PLATED_FAN, 0, PLATED_FAN }

local function directSwarm(state, dt)
  local spec, rng = state.spec, state.rng
  local px, py = playerCenter(state)
  -- How the creature is swimming (smoothed), for the hunters' lead.
  if state.preyX and dt > 0 then
    local k = math.min(1, dt * HUNT.SMOOTH)
    local vx = math.max(-HUNT.MAX_V, math.min(HUNT.MAX_V, (px - state.preyX) / dt))
    local vy = math.max(-HUNT.MAX_V, math.min(HUNT.MAX_V, (py - state.preyY) / dt))
    state.preyVX = (state.preyVX or 0) + (vx - (state.preyVX or 0)) * k
    state.preyVY = (state.preyVY or 0) + (vy - (state.preyVY or 0)) * k
  end
  state.preyX, state.preyY = px, py

  local inFormation, nForm, alive, chargingSniper = formationScratch, 0, 0, false
  for _, a in ipairs(state.aliens) do
    if a.slot then
      if a.state ~= "queued" then alive = alive + 1 end
      if a.state == "formation" and not a.para and not a.champion and not a.volley then   -- (a champion keeps its own moves; a volley's fish its aim)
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

  -- Dives go out as schools: a leader and its nearest row-mates launch one
  -- after another and follow it in a line, then each swims back to its slot.
  -- A school goes out every time the timer fires, however many are already
  -- hunting (no cap: late waves swamp the screen). It used to dive at half
  -- pace while the formation was full and speed up as it thinned; now it
  -- dives at the full pace from the start (the user, 2026-11-30: "You should
  -- constantly be getting swarmed").
  state.diveTimer = state.diveTimer - dt
  if state.diveTimer <= 0 then
    state.diveTimer = spec.dive * (0.7 + 0.6 * rng:random()) * Swarm.DIVE_PACE / spec.speed
    -- On the beat (beat.lua): at most Beat.SCHOOLS schools out, each from
    -- the other half of the formation than the last (when it has divers
    -- there); a Sweeping Column's fish never dive (they are its wall).
    local side = spec.beat and Beat.nextSide(state)
    local function weight(a)
      if spec.beat and a.slot.zone == "column" then return 0 end
      if side and (a.cx < state.formation.cx and -1 or 1) ~= side then return 0 end
      return (ENEMY_TYPES[a.type].diveWeight or 0) * (a.diveWeightMul or 1)
    end
    if Beat.mayDive(state) then
      local total = 0
      for _, a in ipairs(inFormation) do total = total + weight(a) end
      if total <= 0 and side then
        side = nil                                    -- (none on that side: either)
        for _, a in ipairs(inFormation) do total = total + weight(a) end
      end
      if total > 0 then
        local pick = rng:random() * total
        for _, a in ipairs(inFormation) do
          local w = weight(a)
          pick = pick - w
          if w > 0 and pick <= 0 then
            launchSchool(state, a, inFormation)
            Beat.dived(state, a)
            break
          end
        end
      elseif thinWater(state) then
        -- Nothing formed up and the water thin: one still swimming in, in
        -- the water, breaks off its entry and dives at once.
        local W = state.world
        local cands = {}
        for _, a in ipairs(state.aliens) do
          if a.state == "entering" and not a.para and (ENEMY_TYPES[a.type].diveWeight or 0) > 0
             and not (a.slot and a.slot.zone == "column")
             and a.cx > W.left and a.cx < W.right and a.cy > W.top then
            cands[#cands + 1] = a
          end
        end
        if #cands > 0 then startDive(state, cands[rng:random(#cands)]) end
      end
    end
  end

  -- Formation fire: straight down, mostly from Plated. On the beat (from
  -- wave 5: beat.lua) the formation fires in volleys instead.
  if spec.beat then
    Beat.update(state, dt, inFormation)
  else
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
              if isFlank(a.slot) then
                -- A flank shoots straight across, at its own height.
                local dir = (a.slot.zone == "left") and 1 or -1
                local x = a.cx + dir * a.w / 2
                if a.type == "plated" and a.form >= 2 then
                  for _, ang in ipairs(PLATED_FAN_ANGLES) do
                    fireAlien(state, x, a.cy, x + dir * math.cos(ang) * 100, a.cy + math.sin(ang) * 100, PELLET_SPEED, nil, a.type, a)
                  end
                else
                  fireAlien(state, x, a.cy, x + dir * 100, a.cy, PELLET_SPEED, nil, a.type, a)
                end
              elseif a.slot.zone == "ring" or a.slot.zone == "ball" then
                -- A ring or a ball round the creature shoots at it.
                local tx, ty = preyAt(state, a)
                fireAlien(state, a.cx, a.cy, tx, ty, PELLET_SPEED, nil, a.type, a)
              elseif a.type == "plated" and a.form >= 2 then
                for _, ang in ipairs(PLATED_FAN_ANGLES) do
                  fireAlien(state, a.cx, a.cy + a.h / 2,
                    a.cx + math.sin(ang) * 100, a.cy + a.h / 2 + math.cos(ang) * 100, PELLET_SPEED, nil, a.type, a)
                end
              else
                fireAlien(state, a.cx, a.cy + a.h / 2, nil, nil, PELLET_SPEED, nil, a.type, a)
              end
              break
            end
          end
        end
      end
    end
  end

  -- Snipers: one at a time, aim locked at the start of a visible charge (on
  -- the beat, in their turn: beat.lua).
  if spec.snipe then
    state.snipeTimer = state.snipeTimer - dt
    if state.snipeTimer <= 0 and not Beat.busy(state) then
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
          Beat.claim(state)
          emit(state, "snipercharge", a.cx, a.cy, { aimX = px, aimY = py })
        end
      end
    end
  end

  -- Spineburrs: every spec.mine s one in formation drifts down to the zone's
  -- edge and fuses; at most two at once.
  if spec.mine then
    state.mineTimer = (state.mineTimer or spec.mine) - dt
    if state.mineTimer <= 0 and not Beat.busy(state) then
      state.mineTimer = spec.mine * (0.7 + 0.6 * rng:random())
      local live, burrs = 0, {}
      for _, a in ipairs(state.aliens) do
        if a.state == "drifting" or a.state == "fusing" or a.state == "burst" then live = live + 1 end
      end
      for _, a in ipairs(inFormation) do
        if a.type == "spineburr" then burrs[#burrs + 1] = a end
      end
      if live < 2 and #burrs > 0 then
        local a = burrs[rng:random(#burrs)]
        a.state = "drifting"
        Beat.claim(state)
        emit(state, "minedrift", a.cx, a.cy)
      end
    end
  end

  -- Hookfangs: every spec.hook s one leaves the formation to hang over the
  -- zone and rush a lane; one at a time.
  if spec.hook then
    state.hookTimer = (state.hookTimer or spec.hook) - dt
    if state.hookTimer <= 0 and not Beat.busy(state) then
      state.hookTimer = spec.hook * (0.7 + 0.6 * rng:random())
      local busy, fangs = false, {}
      for _, a in ipairs(state.aliens) do
        if a.state == "hooking" or a.state == "locking" or a.state == "rushing" then busy = true end
      end
      for _, a in ipairs(inFormation) do
        if a.type == "hookfang" then fangs[#fangs + 1] = a end
      end
      if not busy and #fangs > 0 then
        local a = fangs[rng:random(#fangs)]
        a.state, a.hookX = "hooking", px
        Beat.claim(state)
      end
    end
  end

  -- The new attackers: sacs, rings, beams, ambushes, flank sweeps.
  Attackers.direct(state, dt, inFormation)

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

Swarm.slotPos, Swarm.newEnemy = slotPos, newEnemy
Attackers.bind({ slotPos = slotPos, newEnemy = newEnemy, spawnBrood = Swarm.spawnBrood })
Champions.bind({ slotPos = slotPos, newEnemy = newEnemy, spawnCrawler = Swarm.spawnCrawler })
Swarm.spawnWave, Swarm.updateFormation, Swarm.reinforce = spawnWave, updateFormation, reinforce
Swarm.updateEnemy, Swarm.directSwarm = updateEnemy, directSwarm

return Swarm
