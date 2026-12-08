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
local Health = require("health")
local Waves = require("waves")
local Clarity = require("clarity")                  -- (the creature's hurt box, grown at each molt)
local Cards = require("cards")
local Pool = require("pool")
local Creatures = require("creatures")
local Boss = require("boss")
local Workshop = require("workshop")
local Traits = require("traits")
local Marks = require("marks")
local StatBuffs = require("statbuffs")
local CardFx = require("cardfx")
local TrophyFx = require("trophyfx")                -- (the boss trophies' rules: trophies.lua)
local Swarm = require("swarm")
local PaceLog = require("pacelog")                 -- (each wave's pace, for the playtests' numbers)
local DmgFeed = require("dmgfeed")                 -- (each hit reported: the damage numbers, fish bars, big hits; W78)
local Hazards = require("hazards")

local Game = {}

-- (from items.lua, D11) Meat near you drifts in slowly (the user's playtest
-- notes, 2026-11-29: "light attraction when nearby"): from this many times
-- the pickup radius, at this speed. Ink Gland: px of enemy shots wiped
-- where a dash starts, by tier.
Game.MEAT_PULL_RANGE, Game.MEAT_PULL_SPEED = 2, 90
Game.CLEAR_PULL, Game.CLEAR_PULL_SPEED = 1.0, 1400   -- the meat phase's last second: all meat comes in
Game.WIDTH = 1280      -- 16:9, the average monitor (the owner, 2026-11-30: "a wider sea"; was 960, 4:3)
Game.HEIGHT = 720

-- ---------------------------------------------------------------------------
-- Layout and tuning
-- ---------------------------------------------------------------------------
local HUD_H = 64
local ARENA_LEFT = 48
local ARENA_RIGHT = Game.WIDTH - 48
local ARENA_TOP = HUD_H
local ARENA_BOTTOM = Game.HEIGHT

-- The creature's base box is the Interceptor's 5x8 art-pixel core at 3x; the
-- sprite is drawn around it and is much larger. What hurts it reads a box
-- grown at each molt (clarity.lua hurtBox).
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
local DASH_TIME = 0.24            -- seconds a dash takes (0.17 for 155 px until 2026-12-01: the same speed)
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
-- The dash's refill (the owner's pick, 2026-12-02: spamming dashes kept a
-- creature untouchable all the time once it had three charges; "why don't we
-- just start the cooldown after the last dash each time? Instead of having
-- them independently recharge"): every dash is untouchable, and the spent
-- charges regrow together on one timer that every dash restarts, all coming
-- back stats.dashCooldown s after the last dash (Game.spendDash). Three
-- charges are untouchable at most about 40% of the time. (It replaced the
-- same day's tired fins and spent fins: a third dash unprotected, then rows
-- of three locking the dash.)
-- A dash-burst creature (the Harpoon Eel): every dash ends in its snap (the
-- owner, 2026-12-04: "Instead of a harpoon that shoots out on a dash, have a
-- cone extended out for a 'bite' on each dash"; their picks: it replaces the
-- harpoon and the round burst, it finishes fish left under a quarter health,
-- and a Maw past the first snaps once more). A cone along the dash's aim,
-- SNAP.reach x stats.burstRadius long and SNAP.half either side, biting
-- every fish in it for SNAP.damage x stats.damage (below); a fish it leaves
-- under SNAP.execute of its health dies. A
-- gorge dash (primed by spending a Jaw charge) snaps a half-circle
-- GORGE_RADIUS times longer and GORGE_DAMAGE times harder, and swallows the
-- shots inside.
-- (The gorge's length 1.6x a bite's, 243 px: at 2.2x, 334 px, it and
-- Thrashing Jaw II's 30% longer echo nearly filled the screen; the owner's
-- pick, 2026-12-04.) The gorge's cards (Bone Crusher, Gastric Jaw) take an
-- area of their own: SNAP.gorgeArea x stats.burstRadius (the old burst's
-- 176 px), where the bite lands (SNAP.areaAt of its length on).
-- Its damage is the Spitfin's glob's (creatures.lua spitfin.volley, x2.4;
-- it was x5) and its size is capped (Game.snapSize): at most SNAP.maxReach
-- times its base length (the base burstRadius's, every source counting),
-- and SNAP.maxHalf either side (a gorge SNAP.gorgeMaxHalf, its base: it
-- never widens). (The owner, 2026-12-05: "Jaw size needs to be capped ...
-- Jaws should share glob base damage of spitfin.")
local SNAP = { reach = 1.9, half = math.rad(35), gorgeHalf = math.rad(90),
  damage = Creatures.DEFS.spitfin.volley, execute = 0.25,
  maxReach = 2, maxHalf = math.rad(60), gorgeMaxHalf = math.rad(90),
  mawGap = 0.12, close = 24, gorgeArea = 2.2, areaAt = 0.5,
  -- W65: the fish the Tiger's dash touches are bitten, and die outright as
  -- every creature's do; its snap (the cone of jaws, the gorge, their
  -- echoes) is its attack and keeps its damage (the owner, 2026-12-07: "the
  -- tiger only has to worry about the jaws being overpowered"). true: the
  -- cone kills every fish in it outright, a champion aside (an owner's
  -- question).
  biteKills = false }
local BURST_DAMAGE = SNAP.damage
local GORGE_RADIUS, GORGE_DAMAGE = 1.6, 3
local SHIELD_CLEAR_RADIUS = 180   -- enemy shots this close vanish when a shield breaks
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
-- The Moray (the owner's picks, 2026-12-02, research/moray-review.md, local):
-- after its Jaw saves it, the Jaw grows nothing for JAW_TIRED s (a charge
-- that regrew every 2 s had been an extra life every 2 s); the meat its Jaw
-- takes is pulled home over JAW_MEAT_HOME s, not eaten at the strike.
local JAW_TIRED = 4.0
local JAW_MEAT_HOME = 0.4
-- The fish in its strike's ring take a bite of JAW_RING_DAMAGE x its damage
-- (the owner's pick, 2026-12-02: Sharper Jaw did nothing to fish). An area's
-- hit, as the glow's burn: a wave-1 drone (2 HP) takes two.
local JAW_RING_DAMAGE = 1.25
Game.JAW_TIRED, Game.JAW_MEAT_HOME, Game.JAW_RING_DAMAGE = JAW_TIRED, JAW_MEAT_HOME, JAW_RING_DAMAGE

-- Formation motion.
local FORMATION_X = Game.WIDTH / 2

local MOTHER_Y = 70                -- the mothership's height (its speed: swarm.lua)

-- Kill chains: each kill within stats.chainWindow of the last extends the
-- chain; longer chains multiply score, meat and Bomb charge. Losing a chitin
-- layer ends it.
local CHAIN_WINDOW = Stats.BASE.chainWindow
local CHAIN_TIERS = { { 30, 3 }, { 15, 2 }, { 5, 1.5 } }   -- {kills, multiplier}
-- The meat a chain brings stops at x1.5 (score goes on): x2 until the
-- owner's pick, 2026-12-01 (a Moray run's meat ran away).
local CHAIN_MEAT_CAP = 1.5

-- Pickups: "meat", and "shield" (a chitin shard: it mends chitin and heals).
local PICKUP_SINK = { meat = 65, shield = 45 }    -- px/second, terminal sink speed
local MAX_PICKUPS = 160
local SPARE_SHARD_MEAT = 5        -- a chitin shard caught with chitin and health full is eaten instead

local WAVE_DELAY = 2.0            -- seconds of "waveclear" before the draft
local MAX_DT = 0.1                -- hard clamp, mirrors the UI frame clamp

-- Growth and the run. Every level needs LEVEL_MEAT meat (the owner,
-- 2026-12-01: "increase the amount of meat for the first level, but make all
-- levels require the same amount of meat so that +meat skill actually means
-- something"; their pick, 80). A wave's meat grows about 9x over a run, so
-- the levels come as the meat does: under one a wave early, about five in a
-- late wave, about 30 a run before meat bonuses (the lab's wave model; it
-- was 6 n^2 a level, about 10 a run, where +10% meat was +3% levels).
-- Then the owner's analysis of a Moray run, 2026-12-01: "Meat scaling was
-- the problem, way too many levels" (about 39 levels by wave 5, where the
-- plan had 6): its Jaw's double meat, the chain's x2, the Workshop and
-- Hungrier stacked on a flat cost while a wave's meat grows ~9x. Their
-- picks: every level of a wave still costs the same (so more meat is that
-- much more growth), but the cost grows with the wave as the shop's prices
-- do (LEVEL_DEPTH a wave after the first: 80 at wave 1, 432 at wave 12);
-- the Moray's Jaw kills pay plain meat; Hungrier stops at 5 stacks; the
-- chain's meat at x1.5.
-- Then the owner, 2026-12-06, playtesting the gentler start: "Raise the base
-- rate at which you level up with meat, players should get two level ups
-- after wave 1." Wave 1's meat (at Threat 0, 105 fish) was worth 1.2-1.5
-- levels of the Spitfin at 80 (the lab's beginner yardstick, a new profile's
-- first run, both skills); at 44 it is worth 2.1-2.8, two levels. The whole
-- curve follows (every level 0.55 as dear: 44 at wave 1, 238 at wave 12, before
-- the fish scale).
-- Rerolls are a per-run supply. Bosses arrive in Phase 4; until then
-- clearing wave 12 wins.
local LEVEL_MEAT = 44
local LEVEL_DEPTH = 0.4                  -- (as the shop's prices: shop.lua Shop.DEPTH)
-- Bites. A fish the Jaw devours drops JAW_MEAT times its meat. A dash bite
-- eats the fish whole (the user's call, 2026-11-28: a bigger reward for the
-- risk): nothing drops, and DASH_XP times its meat goes straight to growth.
-- A dash bite kills any fish outright, once a fish per dash (W65, the owner,
-- 2026-12-07: "make the dash kills a one hit ko no matter the creature";
-- it reverses 2026-11-29's three times your damage, which spared elders and
-- heavies): every kind, form, elite and summon (Game.biteKills). A champion
-- (champions.lua) and a boss part still take DASH_DAMAGE x damage, the
-- bite's nominal damage (and the riders' "a bite's damage"; the Tiger's
-- lifesteal counts at most it on a kill: credit).
-- A fish a dash bite kills slows the dash's refill (W68, the owner's pick,
-- 2026-12-08: once every bite killed, chained dashes through a school were
-- untouchable and safe): each kill adds KILL_REGROW of a cooldown to the
-- spent charges' shared wait (Game.biteRegrow), so a chain of kills buys
-- its dashes back slower than dashes that kill nothing; the wait never
-- grows past KILL_REGROW_MAX cooldowns. The cards that give dash back
-- (Barracuda Fang, Hunter's Lunge, Razor Fins III, Apex Predator III ...)
-- take their share off the longer wait, so they still pay in full. The
-- Tiger's snap cone is not a bite and costs nothing.
local BITE = { JAW_MEAT = 2, DASH_XP = 4, DASH_DAMAGE = 3, KILL_REGROW = 0.25, KILL_REGROW_MAX = 2 }
Game.BITE = BITE
local JAW_RING = 1.5                     -- the Jaw marks fish out to this x its bite (game.lua jawDevour)
Game.JAW_RING = JAW_RING
local LAST_WAVE = Waves.LAST_DEFINED
local DRAFT_CARDS = 3             -- items offered per pick (the user: 2, then "pick three", 2026-11-29)
-- The molt pick (the design review, 2026-11-30): after the first and second
-- bosses, as the creature molts into the next depth, one more pick of
-- MOLT_CARDS cards, one of them from the build. At normal odds since the
-- user's playtest, 2026-11-30 ("getting these items is too consistent").
local MOLT_CARDS = 4
-- No pick shows more than MAX_CARDS: four is all the pick screen fits (the
-- user, 2026-11-30: the molt pick plus the Third Eye dealt five, off screen).
local MAX_CARDS = 4
local REROLLS_PER_RUN = 3
-- Banishes a run, and the Pearls a level pick skipped at full chitin pays
-- (the design review, 2026-11-30; SKIP_PEARLS an Estimate: a wave pays 2).
local BANISHES_PER_RUN = 2
local SKIP_PEARLS = 3

-- Enemy types. w/h is the hitbox (generous: the art bodies at 3x).
--   flyer: enters along a path and can dive; anchor: warps in, never dives.
--   meat = pieces dropped on death (times the chain multiplier);
--   diveShot = chance of one aimed shot per dive; fireWeight = share of
--   formation fire; shieldChance = chance of dropping a chitin shard.
-- HP (the user, 2026-11-29: "We need enemies to just be overall more
-- durable. There's too many things that can chain to clear an entire wave
-- without any upgrades in damage just because most enemies are 1 hp"): about
-- doubled, so a kill's knock-on (sprays, ruptures, arcs, rings) no longer
-- one-shots the next fish without damage behind it. The small brood (fry,
-- parasites) stays at one hit.
local ENEMY_TYPES = {
  drone  = { hp = 2, w = 33, h = 30, score = 50,  flyer = true, diveWeight = 1, windup = 0.15,
             diveSpeed = 250, homing = 0.6, diveShot = 0.4, fireWeight = 1, meat = 1 },
  diver  = { hp = 2, w = 33, h = 30, score = 80,  flyer = true, diveWeight = 3, windup = 0.40,
             diveSpeed = 330, homing = 1.4, diveShot = 0.7, fireWeight = 0, meat = 1 },
  plated = { hp = 5, w = 39, h = 33, score = 120, anchor = true, fireWeight = 3, meat = 2 },
  sniper = { hp = 4, w = 33, h = 33, score = 150, anchor = true, fireWeight = 0, meat = 2 },
  mothership = { hp = 8, w = 66, h = 24, score = 300, meat = 8, shieldChance = 0.4 },
  -- Phase 6. The Sporepuff is the Splitter (research/enemy-design.md 2.1 #6):
  -- a formation fish that bursts into fry when it dies. Fry swim to free
  -- slots; parasites crawl out of a parasitic elite (elites.lua). Both crawl
  -- at the creature (crawl px/s) when they have no slot, never dive or shoot.
  sporepuff = { hp = 2, w = 33, h = 33, score = 70, flyer = true, diveWeight = 1, windup = 0.3,
                diveSpeed = 220, homing = 0.5, diveShot = 0.2, fireWeight = 1, meat = 1,
                deathSpawn = { kind = "fry", n = 3 } },
  fry      = { hp = 1, w = 21, h = 21, score = 20, meat = 1, crawl = 115 },
  parasite = { hp = 1, w = 18, h = 18, score = 15, meat = 0, crawl = 80 },
  -- The content pass (2026-11-29; research/enemy-design.md 2.1-2.3; swarm.lua
  -- and hazards.lua run them). The Spineburr: a mine that drifts to the
  -- zone's edge and bursts into spines (mine). The Lantern Shoal: schooling
  -- fish that brighten before they dive, no shots, scattering when their
  -- leader dies. The Hookfang: hangs over the zone, locks a lane, rushes it
  -- (hook). The Riftworm: strikes up from the seabed (h is its whole strike).
  spineburr   = { hp = 3, w = 33, h = 33, score = 90, anchor = true, fireWeight = 0, meat = 1,
                  mine = { drift = 55, fuse = 1.2, spokes = 8, speed = 0.75 } },
  lanternfish = { hp = 2, w = 27, h = 27, score = 40, flyer = true, diveWeight = 2, windup = 0.5,
                  diveSpeed = 300, homing = 1.0, diveShot = 0, fireWeight = 0, meat = 1 },
  hookfang    = { hp = 4, w = 39, h = 57, score = 110, anchor = true, fireWeight = 0, meat = 2,
                  hook = { glide = 300, lock = 0.8, rush = 720, wake = 6 } },
  riftworm    = { hp = 4, w = 21, h = 120, score = 120, meat = 3 },
  -- The new attackers (attackers.lua; the user, 2026-11-30: "drastically
  -- increase the variety of enemies as well as their attack patterns"). All
  -- warp into the top formation and attack from their slots; the Shadowfin
  -- leaves its slot to strike.
  bombardier  = { hp = 4, w = 36, h = 33, score = 110, anchor = true, fireWeight = 0, meat = 2 },
  pulsejelly  = { hp = 3, w = 33, h = 33, score = 90, anchor = true, fireWeight = 0, meat = 1 },
  torchfin    = { hp = 4, w = 33, h = 36, score = 130, anchor = true, fireWeight = 0, meat = 2 },
  shadowfin   = { hp = 3, w = 36, h = 33, score = 120, anchor = true, fireWeight = 0, meat = 2 },
  -- The support fish (the design review, batch 6; research/review-combat.md
  -- I7; attackers.lua): the Bellshell wards the fish around it, the Brooder
  -- lays fry, the Pilferer steals meat (no slot: the wave does not wait).
  bellshell   = { hp = 5, w = 36, h = 36, score = 140, anchor = true, fireWeight = 0, meat = 2 },
  brooder     = { hp = 8, w = 42, h = 39, score = 160, anchor = true, fireWeight = 0, meat = 3 },
  pilferer    = { hp = 2, w = 27, h = 24, score = 100, meat = 1 },
  -- The fish built around the dash (the content-depth plan's Phase 3,
  -- 2026-12-04, overnight on the owner's standing approval). The Shieldback:
  -- a shell over its face, turned to the creature, that spits glance off
  -- (Game.SHIELD), screening the fish behind it; a dash bite (or anything
  -- but a glob) goes through.
  shieldback  = { hp = 5, w = 39, h = 36, score = 130, anchor = true, fireWeight = 0, meat = 2 },
  -- The Cleaner Wrasse: leaves its slot to mend the most wounded fish near
  -- it (attackers.lua Attackers.MEND), then the next, then swims home. Quick
  -- and frail: bite it first.
  wrasse      = { hp = 2, w = 27, h = 21, score = 100, anchor = true, fireWeight = 0, meat = 1 },
  -- The Coiler: an eel that leaves its slot, rings the creature and closes
  -- (attackers.lua Attackers.COIL). The ring follows faster than the
  -- creature swims; a dash out of it as it tightens breaks it.
  coiler      = { hp = 5, w = 33, h = 33, score = 150, anchor = true, fireWeight = 0, meat = 2 },
  -- Chain Jellies: pairs that leave their slots together and drift down the
  -- water, a current live between them in pulses (attackers.lua
  -- Attackers.CHAIN). Slip through while it is dim, dash through it, or
  -- eat one end and the current dies.
  chainjelly  = { hp = 3, w = 30, h = 30, score = 110, anchor = true, fireWeight = 0, meat = 1 },
  -- The Latcher (a remora): dives as a Comb Jelly does, but on touching the
  -- creature it clings instead of ramming (attackers.lua Attackers.LATCH):
  -- it slows the creature, and bites a layer if left on; a dash shakes it
  -- off, bitten.
  latcher     = { hp = 2, w = 24, h = 21, score = 90, flyer = true, diveWeight = 2, windup = 0.4,
                  diveSpeed = 330, homing = 1.4, diveShot = 0, fireWeight = 0, meat = 1 },
  -- The Electric Ray: from its slot it charges, then sends a line of current
  -- down the whole width of the water (attackers.lua Attackers.RAY): no gap
  -- to slip through, so a dash timed through it as it reaches you.
  eray        = { hp = 5, w = 39, h = 30, score = 140, anchor = true, fireWeight = 0, meat = 2 },
}
DmgFeed.setTypes(ENEMY_TYPES)                      -- (the heavies' fish bars: their base health)
-- Fish whose art is still to be drawn (in Pixelorama, as each design
-- settles) and the art standing in for it meanwhile, tinted (main.lua
-- fx.STANDIN_TINT). Empties as the art lands (tests/test_assets.lua).
Game.ART_STANDIN = {}
-- The Shieldback's shell: globs from within ARC of where it faces glance
-- off; it turns TURN rad/s toward the creature, so a creature that swims
-- round it (or dashes past) gets at its flank.
-- Every glob that glances off chips it; CRACK chips crack it open for OPEN
-- s (everything hits), and the chips mend one each MEND s it is left alone
-- (the bot's sweep, 2026-12-04: a spit build could never get through, so
-- waves of Shieldbacks never ended; as the bosses' armour, it gives way to
-- hitting that keeps on).
-- Its forms (2026-12-05, the owner's pick: one new trick each, as the older
-- fish): an adult's shell takes ADULT_CRACK chips to crack; an elder's turns
-- a glob that glances off back at the creature, a pellet at most every
-- REFLECT s (attackers.lua has the other new fish's).
Game.SHIELD = { ARC = math.rad(62), TURN = 1.1, CRACK = 8, OPEN = 3.0, MEND = 1.5, ADULT_CRACK = 12, REFLECT = 0.3 }
function Game.shellCrack(a) return ((a.form or 1) >= 2) and Game.SHIELD.ADULT_CRACK or Game.SHIELD.CRACK end
-- The names a player reads (the summary's cause of death), after each fish's
-- reference animal (art/REFERENCES.md).
-- A fish's name: lang/en.lua "fish.<kind>.name".
function Game.fishName(kind) return require("lang").t("fish." .. kind .. ".name") end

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
-- Venom stacks (research/damage-scaling.md R4, the user's rule: poison
-- starts below a direct shot and passes it after a few seconds): each sting
-- adds a stack, up to VENOM_STACKS; every stack burns VENOM_DPS x damage a
-- second; a new sting refreshes the VENOM_TIME s for all of them.
-- (VENOM_DPS 0.75, from 0.5: every poison burns 1.5x as fast, the owner's
-- pick, 2026-12-02; on one tough fish the Medusa's poison now passes the
-- Spitfin's spit at about 2 s, was 3, still behind it at 1 s.)
local VENOM_TIME, VENOM_DPS, VENOM_STACKS = 4, 0.75, 8
local PARA_TIME, PARA_MEAT = 1.5, 1.5
-- A frenzy (the user's playtest notes, 2026-11-29: a fish turned on its
-- school "aggressively attacking an enemy until it dies"): it leaves the
-- school and chases the nearest fish within FRENZY_RANGE px at
-- FRENZY_SPEED, biting it every FRENZY_BITE_EVERY s for FRENZY_DAMAGE of its
-- health ("one friendly attack shouldn't be enough to one-shot"), or all of
-- it when the biter is an older form than its prey ("unless it's a tier-2
-- enemy on a tier-1 enemy"). The frenzy ends with its prey (at most
-- FRENZY_TIME s), and the fish swims home.
local FRENZY_TIME, FRENZY_BITE_EVERY, FRENZY_RANGE, FRENZY_DAMAGE = 6, 0.35, 320, 0.5
local FRENZY_SPEED = 260

-- The Deepshell (the user's design): dashing through enemy shots swallows
-- them, and each swallowed shot or dash bite stores a charge (up to
-- SHELL_MAX). A stored charge turns the next volley into one shell: a huge
-- glob that pierces everything and hits SHELL_DAMAGE times as hard.
local SHELL_MAX, SHELL_DAMAGE, SHELL_SPEED = 3, 6, 1.1
-- A borrowed shell (any creature's but the Deepshell's: Pearl Gullet, Pilot
-- Fish) hits this many fish, then is spent; the Deepshell's pierce all. (The
-- owner's pick, 2026-12-02: the lab found a Spitfin's borrowed shells, one
-- from every fish its dash touched, out-hitting the Deepshell's own, x13.)
local SHELL_BORROWED_HITS = 3

-- The Anglerfish's lures (research/creatures-and-shots.md, "Starting creatures"):
-- glowing lures orbit the creature, biting the fish they touch (each fish at
-- most every LURE_REBITE s), pulling loose fish toward them, and swallowing
-- the enemy shots they meet. LURE_REBITE was 0.3 s with a bite of 1.5; the
-- user (playtest, 2026-11-29) wanted an early fish to take two bites, so the
-- bite halved (stats.lua) and so did the wait. Its damage over time is the
-- same, and a diving fish still takes both bites as it crosses a lure (at
-- 0.3 s, 85 of 150 bot runs died in waves 1-5; at 0.15 s, 37).
local LURE_HIT, LURE_REBITE, LURE_PULL, LURE_PULL_RANGE = 16, 0.3, 140, 120
-- The Anglerfish's aura (creatures.lua aura; the user, 2026-11-30). Every
-- TICK s (faster with lureSpin and tempo) it burns each fish within RADIUS
-- (x lureOrbit, wider each level by GROW) for DAMAGE (x lureDamage, the
-- damage law, and DMG_GROW a level), and fish inside are slowed. A tick is
-- at most half an early fish at the start (research/damage-scaling.md R2):
-- two ticks to kill, and the slow gives time for the second. (It reached
-- 1.5x wider while a boss was up until the owner's call, 2026-12-06: "Get rid
-- of the bonus radius for bosses".) RADIUS was 70 until the owner's call,
-- 2026-11-30: "Anglerfish aura needs to start out bigger"; then 100 until
-- 2026-12-02 ("Angler is way too weak for the current version of the game.
-- Initial light needs to be both wider and kill lvl 1 enemies in two
-- ticks"; their picks): 130 px, growing to 227 at most, and a burn of 1.25
-- (was 1.0) kills a Crown Jelly in two pulses through wave 2 (2.4 HP), and
-- still not in one in wave 1. The attack speed (Quicker Glow) quickens the
-- pulse: Game.deriveStats.
-- BOSS_BURN: the glow burns a boss part this many times hotter (the owner's
-- pick, 2026-12-02, "anglerfish damage on bosses ... too little damage"): its
-- burn is an area attack's, two pulses for an early fish the spit kills in
-- one, and a boss is one target; at 2.5 the bare glow on a boss matches the
-- bare spit (6.5 hp/s to 6.2). Its build's strength (meat and kill chains)
-- never reaches a boss.
local AURA = { RADIUS = 130, TICK = 0.5, DAMAGE = 1.25, GROW = 0.05, DMG_GROW = 0.04, MAX_GROW = 1.75,
               SLOW = 0.55, BOSS_BURN = 2.5 }
Game.AURA = AURA   -- 0.3 s, a bite of 1.0: orbitals (research/damage-scaling.md R3)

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
-- ends a dash inside the body), untouchable BOSS.REBOUND_SAFE s from the
-- bite, in place of the dash's own (not on top of it); a burst creature
-- bursts on contact. The beaten boss bursts into a cloud of BOSS.CLOUD times
-- its meat, flung out at up to BOSS.CLOUD_SPEED.
-- Dashing at a boss (the user's playtest notes, 2026-11-29: "dashing can
-- be viable if we just make a few tweaks to how it interacts with bosses"):
-- a dash bite hits BITE_DAMAGE x damage (4 before). A parry or a close dodge
-- gives back DASH_REFUND of a dash (the regrowing charge nearest done); until
-- 2026-12-02 every bite did, and the bounce was untouchable REBOUND_SAFE s
-- past its end, which kept a creature untouchable at a boss.
local BOSS = { EVERY = 4, REBITE = 0.3, BITE_DAMAGE = 5, JAW_DAMAGE = 20,
               HP_PER_KILL = 4, REBOUND = 95, REBOUND_SAFE = 0.5, CLOUD = 3, CLOUD_SPEED = 420,
               DASH_REFUND = 0.5,
               PART_MEAT = 4, PART_SCORE = 250, CLEAR_DELAY = 4.0,
               -- Second Molt (Workshop): a killing blow sheds the skin
               -- instead, once per level per run; the creature is then
               -- untouchable this long.
               MOLT_INVULN = 2.0,
               -- The lures (Anglerfish, Lantern Bulb) bite a boss's parts
               -- LURE_BITE times harder (the lure's bite was halved so it no
               -- longer one-bites early fish; this keeps its boss damage).
               -- (They grew 1.75x while a boss was up until the owner's
               -- call, 2026-12-06: "Get rid of the bonus radius for bosses".)
               LURE_BITE = 2,
               -- A stinging glob poisons a boss part (the Glass Medusa: the
               -- balance pass found its poison never touched a boss). The
               -- venom stacks with each sting, up to VENOM_STACKS, each stack
               -- eating what venom eats from a fish; all of it falls away
               -- VENOM_TIME s after the last sting.
               VENOM_STACKS = 5,
               -- From the lab's boss step (the owner's picks, 2026-12-02): the
               -- Deepshell's shells (the shots it swallowed, spat back) hit a
               -- boss part SHELL_DEEPSHELL times harder, the slowest at every
               -- boss; the Moray's Jaw (its weapon) JAW_MORAY times, the
               -- fastest at most.
               SHELL_DEEPSHELL = 1.5, JAW_MORAY = 0.8,
               -- The Harpoon Eel hits the squids (the old one and the Dread
               -- Squid) EEL_SQUID times as hard (the owner's pick, 2026-12-03:
               -- its dashes beat them in 8 s and 32 s, aimed at two minutes;
               -- at the other bosses it was in line).
               EEL_SQUID = 0.6,
               -- The Deepshell's dash bites on a boss load a shell every
               -- SHELL_BITE_EVERY-th bite (its own; the owner's pick,
               -- 2026-12-03: every bite overshot, the Dread Squid in 98 s;
               -- every 3rd, 147 s, 75 s dashing whenever ready, was 204/114).
               SHELL_BITE_EVERY = 3,
               -- A boss counts as KILLS kills for the kill cards, by health
               -- (the owner's pick, 2026-12-07: "a boss part breaking counts
               -- as kills"): Game.bossKills.
               KILLS = 24 }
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
-- A fish's first sting bites at once: STING_BITE s of its poison on the hit
-- (the owner's pick, 2026-12-02: a stung fish lived long enough to dive into
-- the Medusa; in wave 1, standing still, 35 fish reached her and 5 the
-- Spitfin; with the bite, 5). Its poison ramps on after it.
Game.STING_BITE = 1.0
Game.VENOM_STACKS = VENOM_STACKS
Game.FRENZY_TIME, Game.FRENZY_BITE_EVERY, Game.FRENZY_RANGE, Game.FRENZY_DAMAGE =
  FRENZY_TIME, FRENZY_BITE_EVERY, FRENZY_RANGE, FRENZY_DAMAGE
Game.FRENZY_SPEED = FRENZY_SPEED
Game.SHELL_MAX, Game.SHELL_DAMAGE, Game.SHELL_BORROWED_HITS = SHELL_MAX, SHELL_DAMAGE, SHELL_BORROWED_HITS
Game.VENOM_STACKS = VENOM_STACKS                  -- (fuse.lua: a fish at full poison)
Game.LURE_HIT, Game.LURE_REBITE, Game.LURE_PULL, Game.LURE_PULL_RANGE = LURE_HIT, LURE_REBITE, LURE_PULL, LURE_PULL_RANGE
Game.BOSS_EVERY, Game.BOSS_CLEAR_DELAY, Game.JAW_BOSS_DAMAGE = BOSS.EVERY, BOSS.CLEAR_DELAY, BOSS.JAW_DAMAGE
Game.BOSS = BOSS
Game.SNIPER_CHARGE_ELDER, Game.SECOND_BOLT = Swarm.SNIPER_CHARGE_ELDER, Swarm.SECOND_BOLT
Game.WAKE_PELLETS, Game.DEATH_RING = Swarm.WAKE_PELLETS, DEATH_RING
Game.makeElites, Game.nearestFreeSlot, Game.spawnBrood = Swarm.makeElites, Swarm.nearestFreeSlot, Swarm.spawnBrood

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
Game.SNAP = SNAP
Game.THEMES_ON = true                   -- a run draws its themed waves (waves.lua THEMES)
Game.RESCUE_WINDOW = RESCUE_WINDOW
Game.JAW_SPEED, Game.JAW_RANGE, Game.JAW_RETRACT = JAW_SPEED, JAW_RANGE, JAW_RETRACT
Game.JAW_FAN = 0.22                -- rad between the Moray's Jaws (one a Maw: body.lua Body.maws)
Game.MAW_GLOW = 0.20               -- the Anglerfish's glow reach a Maw past the first (the owner's pick)
-- Whether the Jaw is tired after a rescue (it grows nothing: Traits.tick).
function Game.jawTired(state) return (state.jawTiredT or 0) > 0 end
Game.WARP_TIME = Swarm.WARP_TIME
Game.SNIPER_CHARGE = Swarm.SNIPER_CHARGE
Game.CHAIN_WINDOW = CHAIN_WINDOW
Game.ENEMY_TYPES = ENEMY_TYPES
Game.LAST_WAVE = LAST_WAVE
Game.REROLLS_PER_RUN = REROLLS_PER_RUN
Game.MOLT_CARDS, Game.MAX_CARDS = MOLT_CARDS, MAX_CARDS
Game.BANISHES_PER_RUN, Game.SKIP_PEARLS = BANISHES_PER_RUN, SKIP_PEARLS
Game.DRAFT_CARDS = DRAFT_CARDS
Game.DASH_MEAT_MULT, Game.BITE_XP, Game.BITE_DAMAGE = BITE.JAW_MEAT, BITE.DASH_XP, BITE.DASH_DAMAGE
Game.SPARE_SHARD_MEAT = SPARE_SHARD_MEAT

-- Meat needed to go from level n to n + 1 in wave: the same for every level
-- of a wave, more each wave deeper.
-- The pace table (waves.lua Waves.BUDGET_BY_WAVE; the owner, 2026-12-05):
-- a wave holding x times the fish brings x times the meat, so its levels
-- cost x times as much (Waves.fishScale) and come at about the waves they did.
-- At a Threat level (threat: a run's state.threat) its fish factor too (threat.lua
-- Threat.fishFactor: the base game's wave holds 0.70 of the fish, the owner,
-- 2026-12-06), so the levels come at the waves they did.
function Game.levelNeed(n, wave, threat)
  return math.floor(LEVEL_MEAT * (1 + LEVEL_DEPTH * math.max(0, (wave or 1) - 1)) * Waves.fishScale(wave or 1, threat) + 0.5)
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
  p.invulnerable = 0     -- after a hit (the ship blinks)
  p.dashTimer = 0        -- seconds of dash movement left
  p.dashSafe = 0         -- seconds the dash keeps the ship untouchable
  p.dashDirX, p.dashDirY = 0, 0   -- unit direction of the current dash
  p.dashDist = 0         -- px the current dash covers
  p.dashGhosts = 0       -- afterimage events sent for the current dash
  p.recover = 0          -- seconds of post-dash slowdown left
  p.swimSpeed = 0        -- px/s it truly swam last tick (a graze pays only while it swims)
  p.lastDirX, p.lastDirY = 0, -1   -- a dash with no input goes this way
  p.bank = 0             -- horizontal movement in [-1, 1], for banking art
  p.dashEnded = nil
end

-- ---------------------------------------------------------------------------
-- Formation and waves
-- ---------------------------------------------------------------------------
-- (Formation, waves and refills live in swarm.lua.)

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
-- plain (or made while a hit's or kill's effects resolve: state.plain): a
-- secondary glob, a Shrapnel splinter or a kill's spores. It deals its damage
-- and sets off nothing more: no pierce, none of the spit's cards, no on-hit
-- effects (the owner's pick, 2026-12-01: "secondary hits stay plain", after
-- a run that snowballed).
local function addGlob(state, cx, top, vx, vy, look, damageMul, plain)
  plain = plain or state.plain or nil
  local size = GLOB_SIZE[look]
  if math.abs(vx) > math.abs(vy) * 0.6 then         -- flying sideways: a square box the size of its middle
    local m = math.floor((size[1] + size[2]) / 2)
    size = { m, m }
    top = top - m / 2
  end
  local pierce = plain and 0 or (state.weapon.pierce + state.stats.globPierce)
  local b = {
    x = cx - size[1] / 2, y = top, w = size[1], h = size[2],
    owner = "player", look = look,
    vx = vx, vy = vy,
    damage = state.stats.damage * Traits.damageMul(state) * (state.weapon.globDamage or 1) * (damageMul or 1)
      * state.stats.globMul,                       -- (the Glass Medusa's weak globs)
    pierce = pierce, hits = (pierce > 0) and {} or nil,
    src = state.dmgSrc,                       -- what made it (credit): nil for the spit
    plain = plain,
  }
  if not plain then Traits.decorateGlob(state, b) end   -- the phase 2 glob items (b.mods)
  state.bullets[#state.bullets + 1] = b
  return b
end

-- A glob a Maw (cardfx.lua CardFx.weapon: two side by side, the rest fanned
-- from the centre), each at full damage; every few volleys Spore Sacs adds
-- its sac.
-- The spit goes where it is aimed (state.aimX, aimY: a unit vector; the
-- user, 2026-11-30: "you have to aim your spit to fire it"). Straight up
-- (0, -1) is the old volley exactly. The maws sit side by side across the
-- aim; the fan spreads around it.
local function firePlayerVolley(state)
  local p, w = state.player, state.weapon
  local ax, ay = state.aimX or 0, state.aimY or -1
  local cx = p.x + p.w / 2
  local speed = state.stats.bulletSpeed
  local vm = state.volleyMul or 1                -- the Spitfin's x2.4 (creatures.lua volley)
  local up = (ax == 0 and ay == -1)
  -- (From the maw as grown with the creature: clarity.lua mouthY. An aimed
  -- volley leaves as far past its middle.)
  local mouth, out = Clarity.mouthY(state), 18 + Clarity.mouthOut(state)
  local straightTop, fanTop = mouth - GLOB_SIZE[w.look][2], mouth - GLOB_SIZE.spread[2]
  local mx, my = cx, p.y + p.h / 2                 -- its middle, for an aimed volley
  for _, dx in ipairs(w.barrels) do
    if up then
      addGlob(state, cx + dx, straightTop, 0, -speed, w.look, vm).volley = vm
    else
      local ox, oy = mx - ay * dx, my + ax * dx    -- across the aim
      local g = addGlob(state, ox + ax * out, oy + ay * out, ax * speed, ay * speed, w.look, vm)
      g.volley = vm
    end
  end
  for _, a in ipairs(w.fan) do
    local c, s = math.cos(a), math.sin(a)
    local fx, fy = ax * c - ay * s, ax * s + ay * c   -- the aim turned by the fan's angle
    if up then
      addGlob(state, cx, fanTop, math.sin(a) * speed, -math.cos(a) * speed, "spread", vm).volley = vm
    else
      addGlob(state, mx + fx * out, my + fy * out, fx * speed, fy * speed, "spread", vm).volley = vm
    end
  end
  if up then CardFx.sac(state, cx, fanTop, 0, -1, speed, vm)
  else CardFx.sac(state, mx + ax * out, my + ay * out, ax, ay, speed, vm) end   -- Spore Sacs
  CardFx.volley(state, mx, my, ax, ay, speed, vm)   -- Siphon Spout's globs behind you (cardfx2.lua)
  Traits.spent(state)
  emit(state, "shoot", cx, mouth, { owner = "player" })
end

-- The Deepshell stores a charge (capped at stats.shellMax: SHELL_MAX, and
-- more with its Workshop tree's Deep Store).
local function addShell(state, x, y)
  if (state.shellCharges or 0) >= (state.stats.shellMax or SHELL_MAX) then return end
  state.shellCharges = (state.shellCharges or 0) + 1
  emit(state, "absorb", x, y, { charges = state.shellCharges })
  Traits.onShellLoaded(state)                      -- Coral Crown (Shell 4)
end

-- One shell from the maw: huge, piercing everything, SHELL_DAMAGE x damage.
-- (ox, oy, ax, ay: from a point along a direction, the Moray's Jaw strike.)
local function fireShell(state, ox, oy, dirX, dirY)
  local p = state.player
  local cx = p.x + p.w / 2
  local k = state.stats.shellSize or 1             -- Thicker Nacre (statbuffs.lua)
  local size = { GLOB_SIZE.shell[1] * k, GLOB_SIZE.shell[2] * k }
  state.shellCharges = state.shellCharges - 1
  local ax, ay = dirX or state.aimX or 0, dirY or state.aimY or -1   -- aimed, as the spit is
  local sw = (ax == 0 and ay == -1) and size[1] or math.floor((size[1] + size[2]) / 2)
  local sh = (ax == 0 and ay == -1) and size[2] or sw
  local mouth, out = Clarity.mouthY(state), 20 + Clarity.mouthOut(state)   -- (the grown maw)
  local sx = (ax == 0 and ay == -1) and (cx - sw / 2) or (cx + ax * out - sw / 2)
  local sy = (ax == 0 and ay == -1) and (mouth - sh) or (p.y + p.h / 2 + ay * out - sh / 2)
  if ox then sx, sy = ox - sw / 2, oy - sh / 2 end
  state.bullets[#state.bullets + 1] = {
    x = sx, y = sy, w = sw, h = sh,
    owner = "player", look = "shell", shell = true, shellScale = k,
    vx = ax * state.stats.bulletSpeed * SHELL_SPEED, vy = ay * state.stats.bulletSpeed * SHELL_SPEED,
    damage = state.stats.damage * SHELL_DAMAGE * Traits.damageMul(state) * state.stats.shellDamage
      * CardFx.pearlHit(state),
    -- (pierce: the fish it passes through before the one that spends it)
    pierce = (state.creatureId == "deepshell") and math.huge or (SHELL_BORROWED_HITS - 1), hits = {},
  }
  emit(state, "shell", cx, mouth, { charges = state.shellCharges })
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

-- Crossfire (Ink's mark, the owner's pick, 2026-12-01; since the rework,
-- 2026-12-04, one case of ink taking shots: ink.lua): an inked fish's shot
-- goes at the nearest other fish within CROSSFIRE.reach instead, as your
-- glob: your damage (the volley's), a plain hit that sets off nothing more,
-- CROSSFIRE.rate a second at most across all ink (the rest are lost). At
-- Ink's rank 6 (Black Tide) it inks the fish it hits for CROSSFIRE.ink s.
-- Enemies that can't be shot or rammed right now: not a spent Spineburr
-- waiting on its second ring, nor a Riftworm still under the seabed
-- (isSolid, below).
local NOT_SOLID = { queued = true, warping = true, burst = true, rifttell = true, lurking = true }
Game.CROSSFIRE = require("ink").TAKE
local function crossfire(state, who, x, y)
  require("ink").shotAt(state, x, y, who)
end

-- An enemy shot from (x, y) toward (tx, ty), or straight down when no target.
-- from: the type of fish that fired it (the cause of death if it lands).
-- who: the fish firing it (an inked one fires at its school instead:
-- crossfire).
local function fireAlien(state, x, y, tx, ty, speed, kind, from, who)
  if who and Marks.inked(who) then return crossfire(state, who, x, y) end
  speed = speed * state.threatRules.shotSpeed
  tx, ty = require("ink").aimAt(state, tx, ty)     -- hidden in ink: where it last saw you (ink.lua)
  tx, ty = CardFx.aimAt(state, tx, ty)             -- Shadow Twin: some shots aim at the double (cardfx.lua)
  local dx, dy = 0, 1
  if tx then
    dx, dy = tx - x, ty - y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1e-6 then dx, dy = 0, 1 else dx, dy = dx / len, dy / len end
  end
  local b = {
    x = x - PELLET_W / 2, y = y - PELLET_H / 2, w = PELLET_W, h = PELLET_H,
    owner = "alien", kind = kind or "pellet",
    vx = dx * speed, vy = dy * speed, from = from,
    shooter = who,                                 -- (the fish: the Moray's Jaw swallows its shots with it)
  }
  state.bullets[#state.bullets + 1] = b
  emit(state, kind == "bolt" and "snipershot" or "shoot", x, y, { owner = "alien" })
end
Game.fireAlien = fireAlien                         -- (tests: a fish's shot)

local function chainMultiplier(chain)
  for _, tier in ipairs(CHAIN_TIERS) do
    if chain >= tier[1] then return tier[2] end
  end
  return 1
end

-- Kills grow Jaw charges: bombCharge is the progress (0..1) toward the next
-- one, bombCharges the whole charges held (up to stats.bombMax).
local function addBombCharge(state, amount)
  -- Only a creature with a Jaw grows charges (the Jaw is the Moray's, and the
  -- Eel's gorge; the user's playtest notes, 2026-11-29), so the others never
  -- hold one, nor its rescue from a killing hit.
  if not Creatures.get(state.creatureId).jaw then
    state.bombCharge = 0
    return
  end
  local max = state.stats.bombMax
  -- (The Moray's Jaw keeps its next charge's progress at full, ready the
  -- moment one is spent: the owner's pick, 2026-12-02; it had been thrown
  -- away, up to 6 s of regrowth while it waited.)
  local keep = Creatures.get(state.creatureId).jawWeapon
  if state.bombCharges >= max then
    state.bombCharge = keep and math.min(1, state.bombCharge + amount) or 0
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
  if state.bombCharges >= max then state.bombCharge = keep and math.min(1, state.bombCharge) or 0 end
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
  if a.carrier then                                  -- (a Convoy's carrier eaten: its hold, attackers.lua)
    state.freeUpgrades = (state.freeUpgrades or 0) + 1
    emit(state, "convoyloot", a.cx, a.cy, { n = state.freeUpgrades })
  end
  if a.champion then                                 -- (a depth's champion eaten: champions.lua)
    Game.feat(state, "champBeat", a.champion)
    if state.championAt == a then state.championAt = nil end
    emit(state, "championdown", a.cx, a.cy, { id = a.champion })
  end

  local before = chainMultiplier(CardFx.chainSteps(state, state.chain))
  -- A kill the lice made is still the run's, but it does not carry the kill
  -- chain (it ran on with no hand in it; the user's playtest notes).
  if not state.liceKill then
    state.chain = state.chain + 1
    state.chainTimer = state.stats.chainWindow
  end
  local run = state.run
  run.kills = run.kills + 1
  PaceLog.kill(state, a)
  if bite then run.bites = run.bites + 1 end
  if state.chain > run.bestChain then run.bestChain = state.chain end
  local mult = chainMultiplier(CardFx.chainSteps(state, state.chain))
  if mult > before then emit(state, "combo", a.cx, a.cy, { mult = mult, chain = state.chain }) end

  local diving = (a.state == "diving" or a.state == "windup" or a.state == "returning")
  state.score = state.score + math.floor(t.score * (diving and 2 or 1) * mult * (a.worthMul or 1))
  emit(state, "kill", a.cx, a.cy, { type = a.type, diving = diving, bite = bite or false, enemy = a })   -- (enemy: its dissolve, main.lua)
  if (a.venomStacks or 0) > 0 and (a.venom or 0) > 0 then Game.spreadVenom(state, a) end   -- Spreading Venom
  -- (The Moray's Jaw refills a flat share a kill, not the chain's multiple:
  -- the owner's pick, 2026-12-02; the chain had paid 89% of its strikes in a
  -- thick school. Nothing while its Jaw is tired after a rescue.)
  -- (Its kills a charge scale with the Jaws it throws: a Jaw a Maw bit
  -- twice as often for the same throw, and in a school the doubled kills
  -- regrew doubled throws, x6 a school in the lab; the owner's pick,
  -- 2026-12-04.)
  local jawWeapon = Creatures.get(state.creatureId).jawWeapon
  if not Game.jawTired(state) then
    addBombCharge(state, (jawWeapon and 1 / (state.jawMaws or 1) or mult) / state.stats.bombKills)
  end

  local held = (bite and a.para) and PARA_MEAT or 1      -- a paralysed fish bitten pays more
  -- The chain's meat bonus is capped at x2 (the owner, 2026-11-30: it fills
  -- growth and the purse; Endless Hunger's endless chain included).
  local worth = (t.meat or 0) * math.min(CHAIN_MEAT_CAP, mult) * held * (a.worthMul or 1)
  if bite ~= "dash" then
    -- (a Jaw kill pays double, but not the Moray's: its Jaw is its weapon,
    -- not a rare bomb; the owner's pick, 2026-12-01)
    local jawMul = (bite and not Creatures.get(state.creatureId).jawWeapon) and BITE.JAW_MEAT or 1
    local n = math.floor(worth * jawMul + 0.5)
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
        a.cx + math.sin(ang) * 100, a.cy + math.cos(ang) * 100, DEATH_RING_SPEED, nil, a.type, a)
    end
  end

  local brood = a.deathSpawn or t.deathSpawn
  if brood then Swarm.spawnBrood(state, a, brood) end
  if a.deathCloud then Hazards.cloud(state, a.deathCloud, a.cx, a.cy) end   -- Venomous, Ink elites
  if Marks.inked(a) then require("ink").onInkedDeath(state, a.cx, a.cy) end   -- Spilled Ink (Ink 2)
  if a.type == "lanternfish" and a.school and not a.leader then Swarm.scatter(state, a) end

  -- A kill's effects resolve plain (their damage sets off nothing more), and
  -- a kill by secondary damage is a plain kill (Arsenal.onKill: no
  -- splinters from it).
  local prevPlain, prevKill = state.plain, state.plainKill
  state.plainKill = (a.plainHit or state.plain) and true or false
  state.plain = true
  Traits.onKill(state, a, bite)
  CardFx.onKill(state, a, bite)                     -- the new cards (cardfx.lua)
  state.plain, state.plainKill = prevPlain, prevKill
  return worth
end

-- Apply damage; the enemy dies once its HP reaches zero. Damage can be
-- fractional, so a rounding-error sliver of HP counts as zero.
-- Damage by source (the summary's damage screen; the design review,
-- 2026-11-30): every hit credits what dealt it, by the health it took
-- (overkill left out), in state.run.damage. src: an item id, "set:<TAG>",
-- one of the creature's own attacks ("spit", "shell", "bite",
-- "burst", "jaw", "lures"), "poison" or "frenzy". Without one, the item
-- whose effect is running (state.dmgSrc, set by withSrc and the item
-- modules), else "other".
-- stealCap: a dash bite's kill (W65) counts at most its nominal damage
-- toward the Tiger's lifesteal, however much health the fish had left.
local function credit(state, src, dealt, stealCap)
  if not (dealt and dealt > 0 and state.run) then return end
  PaceLog.dealt(state, dealt)                     -- (the wave's damage dealt: pacelog.lua)
  local d = state.run.damage
  if not d then d = {}; state.run.damage = d end
  src = src or state.dmgSrc or "other"
  d[src] = (d[src] or 0) + dealt
  DmgFeed.credit(state, src, dealt)               -- (the wave's damage by source: the shop's LAST WAVE)
  -- The Tiger's lifesteal (W52, the owner's pick, 2026-12-07): its dash
  -- bites heal a share of what they deal, on a fish or a boss's part.
  local steal = Health.lifestealFor(state, src, stealCap and math.min(dealt, stealCap) or dealt)
  if steal > 0 and state.hp and state.hp > 0 then
    local healed = Health.heal(state, steal)          -- (no burst of sparkles a bite: the HUD's bar shows it)
    state.run.healed = (state.run.healed or 0) + healed
    state.run.stolen = (state.run.stolen or 0) + healed
  end
end
Game.credit = credit

-- fn with state.dmgSrc set to src while it runs (its hits credit src).
local function withSrc(src, fn)
  return function(state, ...)
    local prev = state.dmgSrc
    state.dmgSrc = src
    local r1, r2, r3 = fn(state, ...)
    state.dmgSrc = prev
    return r1, r2, r3
  end
end
Game.withSrc = withSrc

local function damageAlien(state, index, amount, src)
  local a = state.aliens[index]
  -- Secondary damage (a splash, an arc, a splinter: while a hit's or a
  -- kill's effects resolve) sets off nothing more; a kill by it is a plain
  -- kill (killAlien).
  local plain = state.plain or (state.hitGlob and state.hitGlob.plain) or nil
  a.plainHit = plain
  local hp0 = math.max(0, a.hp)
  local cover = plain and 1 or require("ink").coverMul(state)      -- Cover (Ink 4): the first hit out of ink
  a.hp = a.hp - amount * (a.taken or 1) * Traits.hitMul(state, a) * cover   -- phase 5 (arsenal.lua)
    * TrophyFx.hitMul(state, a, src or state.dmgSrc)                         -- (the trophies': the eye, the lure)
  local dealt = hp0 - math.max(0, a.hp)
  credit(state, src, dealt)
  DmgFeed.hit(state, a, a.cx, a.cy - a.h / 2, dealt)
  if a.warded then                                -- (what a Bellshell's ward took away: pacelog.lua)
    local W = require("attackers").WARD
    PaceLog.warded(state, (hp0 - math.max(0, a.hp)) * (1 / W.TAKEN - 1))
  end
  if a.hp <= 1e-9 then
    killAlien(state, index)
  else
    if not plain then Traits.onAnyHit(state, a) end   -- Rending Teeth
    emit(state, "hit", a.cx, a.cy, { type = a.type, enemy = a, dealt = dealt })   -- (dealt: a big hit's sound)
    -- An Ink elite leaves ink when hit, at most every INK_EVERY s.
    if a.inky and (state.waveTime or 0) >= (a.inkAt or 0) then
      a.inkAt = (state.waveTime or 0) + Hazards.INK_EVERY
      Hazards.cloud(state, "ink", a.cx, a.cy)
    end
  end
end

-- Enemies that can be shot or rammed right now (NOT_SOLID, above).
-- (Nil-safe: a kill's cards may kill other fish mid-loop, so a loop by index
-- can find the list shorter than it was.)
local function isSolid(a)
  return a ~= nil and not NOT_SOLID[a.state]
end

-- Whether a dash bite kills fish a outright (W65: every fish but a
-- champion; a boss part is never in the swarm).
function Game.biteKills(a)
  return a ~= nil and not a.champion and not a.bossPart
end

-- A dash bite kills fish i outright (W65): its health left is the bite's
-- (the damage screen's "bite"), at most nominal of it toward the Tiger's
-- lifesteal; then killAlien (bite: "dash" for the dash's own bite, eaten
-- whole). Returns killAlien's meat worth.
function Game.biteKill(state, i, nominal, bite, src)
  local a = state.aliens[i]
  if src ~= "burst" then Game.biteRegrow(state) end  -- (before the kill's cards give dash back: W68)
  credit(state, src or "bite", math.max(0, a.hp), nominal)
  DmgFeed.hit(state, a, a.cx, a.cy - a.h / 2, math.max(0, a.hp))
  a.hp = 0                                        -- (eaten: none left)
  return killAlien(state, i, bite)
end

-- A dash bite's kill slows the spent charges' shared refill: BITE.KILL_REGROW
-- of a cooldown more to wait, at most BITE.KILL_REGROW_MAX cooldowns (W68).
-- Nothing when no charge is regrowing.
function Game.biteRegrow(state)
  local regen = state.dashRegen
  if not regen or #regen == 0 then return end
  local cd = state.stats.dashCooldown
  for k, left in ipairs(regen) do
    regen[k] = math.max(left, math.min(cd * BITE.KILL_REGROW_MAX, left + cd * BITE.KILL_REGROW))
  end
  state.dashCooldown = Game.nextDashRegen(state)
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
  Marks.tick(a, dt)                                 -- corrode and ink run down (marks.lua)
  if a.venom then
    if not CardFx.endlessPoison(state) then a.venom = a.venom - dt end   -- Pestilence: it never wears off
    local hp0 = math.max(0, a.hp)
    a.hp = a.hp - (a.venomDps or VENOM_DPS) * (a.venomStacks or 1) * dt
      * require("fuse").poisonTick(state, a, dt)     -- (fusions: Caustic Rot, Neurotoxin)
      * state.stats.venomRate                       -- (Quicker Venom, the Medusa's)
      * (state.stats.poisonMul or 1)                -- (the common Venom cards: families.lua EACH)
    a.plainHit = nil                                -- (your poison: its kill is your own)
    credit(state, "poison", hp0 - math.max(0, a.hp))
    DmgFeed.hit(state, a, a.cx, a.cy - a.h / 2, hp0 - math.max(0, a.hp), "poison")   -- (a tick: gathered a fish)
    if a.venom <= 0 then a.venom, a.venomDps, a.venomStacks = nil, nil, nil end
  end
  if a.frenzy then
    if a.state ~= "frenzied" then a.frenzyFrom, a.state = a.state, "frenzied" end
    a.frenzy = a.frenzy - dt
    a.frenzyCD = (a.frenzyCD or 0) - dt
    local prey = a.frenzyPrey
    if prey and (prey.dead or prey.hp <= 1e-9) then
      if (a.huntKills or 1) > 1 then
        a.huntKills = a.huntKills - 1               -- (Mindrot II, the Medusa's: it hunts on)
        prey = nearestOther(state, a, FRENZY_RANGE)
        a.frenzyPrey = prey
        if not prey then a.frenzy = 0 end
      else
        a.frenzy = 0                                -- its prey is dead: the frenzy is spent
      end
    elseif not prey then
      prey = nearestOther(state, a, FRENZY_RANGE)
      a.frenzyPrey = prey
      if not prey then a.frenzy = 0 end             -- nothing to hunt
    end
    if a.frenzy > 0 then
      -- The chase: straight at the prey, until they touch.
      local dx, dy = prey.cx - a.cx, prey.cy - a.cy
      local d = math.sqrt(dx * dx + dy * dy)
      local reach = (math.max(a.w, a.h) + math.max(prey.w, prey.h)) / 2
      if d > 1e-6 then a.vx, a.vy = dx / d * FRENZY_SPEED, dy / d * FRENZY_SPEED end
      if d > reach then
        local step = math.min(d - reach, FRENZY_SPEED * dt)
        a.cx, a.cy = a.cx + dx / d * step, a.cy + dy / d * step
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
      elseif a.frenzyCD <= 0 then
        a.frenzyCD = FRENZY_BITE_EVERY
        local hp0 = math.max(0, prey.hp)
        -- (Its bite: a fixed bite scaled by your damage, the owner's call,
        -- 2026-11-30; it was half its prey's health. marks.lua turnBite.)
        prey.hp = prey.hp - Marks.turnBite(state, a, prey)
        credit(state, "frenzy", hp0 - math.max(0, prey.hp))
        DmgFeed.hit(state, prey, prey.cx, prey.cy - prey.h / 2, hp0 - math.max(0, prey.hp))
        emit(state, "frenzybite", prey.cx, prey.cy, { enemy = prey })
      end
    end
    if a.frenzy <= 0 then
      -- Back to the school: home to its place, or on as it was.
      a.frenzy, a.frenzyCD, a.frenzyPrey = nil, nil, nil
      a.state = (a.slot and "returning") or a.frenzyFrom or "returning"
      a.frenzyFrom = nil
    else
      return true                                   -- hunting: no ordinary update this tick
    end
  end
  if a.para then
    if not (CardFx.stills(state) and not a.boss) then a.para = a.para - dt end   -- Stilling Light: held until hit
    if a.para > 0 then return true end
    a.para = nil
  end
  return false
end

-- A sting from a stinging creature's glob (creatures.lua `sting`): venom,
-- a chance to paralyse, and a chance (frenzyChance) it sends the fish into a
-- frenzy. The mothership cannot be paralysed (it would stop mid-crossing).
local function stingFish(state, e)
  local s, stats = state.sting, state.stats
  e.venom = (s.venom or VENOM_TIME) + stats.venomTime
  e.venomStacks = math.min(VENOM_STACKS + Traits.venomCap(state), (e.venomStacks or 0) + 1)
  e.venomDps = VENOM_DPS * stats.damage * (s.dpsMul or 1) * stats.venomMul   -- a stack's
  if not e.stingBitten then                         -- (its first sting: the bite; stepWorld resolves a kill)
    e.stingBitten = true
    local hp0 = math.max(0, e.hp)
    e.hp = e.hp - e.venomDps * stats.venomRate * (stats.poisonMul or 1) * Game.STING_BITE
    e.plainHit = nil                                -- (your poison: its kill is your own)
    credit(state, "poison", hp0 - math.max(0, e.hp))
    DmgFeed.hit(state, e, e.cx, e.cy - e.h / 2, hp0 - math.max(0, e.hp))
  end
  e.stings = (e.stings or 0) + 1
  -- (A chance a sting, the owner's pick, 2026-12-02: the third sting on a
  -- fish rarely came, the fish dead first.)
  if s.frenzyChance and not e.frenzy and e.type ~= "mothership" and state.rng:random() < s.frenzyChance then
    e.stings = 0
    Marks.turn(state, e)
  end
  local para = (s.para or 0) + stats.stingPara
  if para > 0 and e.type ~= "mothership" and state.rng:random() < para then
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

local splashList = {}
local function byGridIndexDesc(x, y) return x.gridIndex > y.gridIndex end

-- Skewer: a hit splashes acid on every other enemy near the one hit. Only
-- the grid cells around it are searched; they are damaged from the end of
-- the list backwards, the order a full scan used.
local function splashAcid(state, target, damage)
  local R = CardFx.SKEWER_RADIUS
  local r2 = R * R
  -- (The stamp is the run's own, saved with it: a counter of the whole
  -- program stamped a fish with a number a run loaded in another process
  -- would count up to again, and that fish then missed one splash.)
  state.splashStamp = (state.splashStamp or 0) + 1
  local splashStamp = state.splashStamp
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
    if not a.dead then   -- (credited to Skewer: it took the last source set, such as "pierce")
      damageAlien(state, alienIndex(aliens, a), damage * (CardFx.skewerShare(state) or CardFx.SKEWER_SPLASH), "skewer")
    end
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
  state.purse = (state.purse or 0) + whole          -- currency too (shop.lua)
  while state.xp >= Game.levelNeed(state.level, state.wave, state.threat or 0) do
    state.xp = state.xp - Game.levelNeed(state.level, state.wave, state.threat or 0)
    state.level = state.level + 1
    state.levelsBanked = state.levelsBanked + 1
    local x, y = playerCenter(state)
    emit(state, "levelup", x, y, { level = state.level, banked = state.levelsBanked })
  end
  return whole
end

Game.gainMeat = gainMeat

-- Remove enemy shots, optionally only those within radius of (cx, cy).
-- Returns how many it removed.
local function clearEnemyBullets(state, cx, cy, radius)
  local bullets = state.bullets
  local r2 = radius and radius * radius
  local n = 0
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "alien" then
      local inside = true
      if r2 then
        local dx, dy = b.x + b.w / 2 - cx, b.y + b.h / 2 - cy
        inside = dx * dx + dy * dy <= r2
      end
      if inside then
        table.remove(bullets, i)
        n = n + 1
      end
    end
  end
  return n
end

-- THE WAVE'S END (W67; the owner, 2026-12-07: "re-animated enemies and other
-- projectiles persisting frozen after a level has been cleared"). The clear
-- moves no fish and the screens after it move nothing, so what may not
-- outlive the wave goes here (tests/test_clear.lua).

-- Its fish still about leave, marked dead so that what holds one lets go (a
-- latch, a lamprey, a seeking shot).
function Game.dismissFish(state)
  local aliens = state.aliens
  for i = #aliens, 1, -1 do aliens[i].dead, aliens[i] = true, nil end
end

-- Each tick of the clear, before anything moves. A boss's fall leaves its
-- summons, and the tick it fell in can still fire or queue a rise.
function Game.holdClear(state)
  Game.dismissFish(state)
  clearEnemyBullets(state)
  Traits.onClear(state)                             -- the thralls fall in behind you; nothing more rises
  local T = state.trophyfx                          -- (their marks, and an embrace not yet closed)
  if T then T.eye, T.lure, T.embrace = nil, nil, nil end
end

-- The clear's end: the water emptied before the picks, the boss or the
-- victory.
function Game.emptyWater(state)
  state.bullets = {}                                -- your shots still in flight
  Traits.settle(state)
  CardFx.settle(state)
  require("ink").settle(state)
  Hazards.dismiss(state)
end

local function triggerGameover(state)
  local x, y = playerCenter(state)
  state.hp, state.chitin, state.spare = 0, 0, 0
  state.bullets = {}
  state.jaw, state.jawsExtra = nil, nil
  state.mode = "gameover"
  PaceLog.endWave(state, "died")
  state.waveTimer = 0
  state.run.result = "dead"
  state.run.cause = state.lastHit             -- what landed the killing hit (hurtPlayer)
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
-- (a sliver of health, no chitin, untouchable for a moment, the shots
-- around it swallowed); otherwise the run ends.
local function fatalHit(state)
  if (state.molts or 0) <= 0 then
    triggerGameover(state)
    return
  end
  state.molts = state.molts - 1
  state.hp, state.chitin = math.max(1, state.hp or 0), 0
  local p = state.player
  local x, y = playerCenter(state)
  state.mode, state.rescueTimer = "playing", 0
  p.invulnerable = math.max(p.invulnerable, BOSS.MOLT_INVULN)
  clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS * 2)
  emit(state, "secondmolt", x, y, { left = state.molts })
end

-- What a hit cause (hurtPlayer) reads as, finishing the summary's DEVOURED:
-- "a Comb Jelly's ram", "the Bloom Matriarch's spiral". Nil for no cause.
-- Its words are lang/en.lua's "cause.*": a whole phrase each, with the fish's
-- or boss's name and the move's word as placeholders. A fish, or a boss move
-- whose id has no word there (a new pattern), still reads as the id.
local RAM_WORD = { riftworm = "strike", hookfang = "rush", fry = "bite", parasite = "bite", shadowfin = "ambush",
  latcher = "bite", coiler = "coil" }
local function causeWord(group, id, default)
  local key = "cause." .. group .. "." .. tostring(id):gsub(" ", "_")
  local Lang = require("lang")
  if Lang.has(key) then return Lang.t(key) end
  return default or tostring(id)
end
function Game.causeText(cause)
  if not cause then return nil end
  local Lang = require("lang")
  if cause.kind == "boss" then
    local def = Boss.DEFS[cause.who or ""]
    return Lang.t("cause.boss", { boss = def and Boss.name(cause.who) or Lang.t("cause.boss_unknown"),
      move = cause.move and causeWord("move", cause.move) or Lang.t("cause.move.shot") })
  elseif cause.champ then                           -- (a champion's body or its shot: champions.lua)
    local part = (cause.kind == "shot") and "shot" or "bulk"
    if not require("champions").DEFS[cause.champ] then return Lang.t("cause.champion_" .. part) end
    return Lang.t("champion." .. cause.champ .. "." .. part)
  elseif cause.who == "vent" then                   -- (the Vent Field: attackers.lua)
    return Lang.t("cause.vent")
  elseif cause.kind == "ram" or cause.kind == "shot" then
    local t = ENEMY_TYPES[cause.who or ""]
    if not t then return Lang.t("cause.stray") end
    local word
    if cause.kind == "ram" then
      word = RAM_WORD[cause.who] and causeWord("ram", RAM_WORD[cause.who]) or Lang.t("cause.ram.ram")
    elseif cause.who == "spineburr" then
      word = Lang.t("cause.shot.spines")
    else
      word = cause.move and causeWord("shot", cause.move, Lang.t("cause.shot.shot")) or Lang.t("cause.shot.shot")
    end
    local fish = Game.fishName(cause.who)
    -- (A language with no a/an gives both forms the same text.)
    return Lang.t(fish:match("^[AEIOU]") and "cause.fish_vowel" or "cause.fish", { fish = fish, word = word })
  elseif cause.kind == "cloud" then
    return Lang.t("cause.cloud")
  elseif cause.kind == "gape" then
    return Lang.t("cause.gape")
  end
  return nil
end

-- The same cause as a short code for the bot's CSV ("ram:diver",
-- "shot:sniper/bolt", "boss:bloom/spiral", "cloud:venom", "gape").
function Game.causeCode(cause)
  if not cause then return "" end
  local s = cause.kind
  if cause.who then s = s .. ":" .. cause.who end
  if cause.move then s = s .. "/" .. cause.move end
  return s
end

-- cause: what hit the creature, kept as state.lastHit (a death's cause on
-- the summary and in the bot's CSV): { kind = "shot" | "ram" | "boss" |
-- "cloud" | "gape", who = a fish type or boss kind, move = a boss move or a
-- shot's kind }.
-- The run's log of what reached the creature and what stopped it (the owner,
-- 2026-12-03, after a run they could not lose and could not say why): counts
-- by outcome, causes by what reached it. main.lua writes it to lastrun.txt at
-- the run's end (ui.writeRunLog).
-- soaked, hurt: what the chitin (or a spare layer) and the health took (a
-- hit that cost nothing passes neither).
local function logHit(state, outcome, cause, soaked, hurt)
  PaceLog.hit(state, outcome, cause)
  local L = state.run and state.run.hits
  if not L then return end
  L.counts[outcome] = (L.counts[outcome] or 0) + 1
  if (soaked or 0) > 0 or (hurt or 0) > 0 then          -- (the damage the run took: lastrun.txt)
    L.taken = L.taken or { chitin = 0, health = 0 }
    L.taken.chitin = L.taken.chitin + (soaked or 0)
    L.taken.health = L.taken.health + (hurt or 0)
  end
  if cause then
    local c = tostring(cause.kind) .. (cause.who and (":" .. tostring(cause.who)) or "")
    L.causes[c] = (L.causes[c] or 0) + 1
  end
end
Game.logHit = logHit

-- Heal the creature amount (health.lua Health.heal), shown at (x, y) (the
-- creature, by default) when it healed any. Returns what it healed. What
-- regrew a chitin layer before W52 heals through this.
function Game.heal(state, amount, x, y)
  local healed = Health.heal(state, amount)
  if healed > 0 then
    if state.run then state.run.healed = (state.run.healed or 0) + healed end
    if not x then x, y = playerCenter(state) end
    emit(state, "shieldup", x, y, { heal = healed })
  end
  return healed
end

-- Mend the creature's broken chitin by mend (all of it with math.huge) and
-- heal it heal, shown once at (x, y) (W73: a chitin shard, Calm Waters).
-- Returns what it mended and what it healed.
function Game.restore(state, mend, heal, x, y)
  local mended = (mend and mend > 0) and Health.mend(state, mend) or 0
  local healed = (heal and heal > 0) and Health.heal(state, heal) or 0
  if healed > 0 and state.run then state.run.healed = (state.run.healed or 0) + healed end
  if mended > 0 or healed > 0 then
    if not x then x, y = playerCenter(state) end
    emit(state, "shieldup", x, y, { heal = (healed > 0) and healed or nil, mend = (mended > 0) and mended or nil })
  end
  return mended, healed
end

-- A hit on the creature (W52, health.lua): its source's damage
-- (Health.damageFor), soaked first by a spare layer (whole) or the chitin,
-- the rest off the health. Every hit that lands is a crack, on the chitin or
-- the health (W73, the owner's pick, 2026-12-08: "A crack is any hit that
-- lands"; it was a hit the chitin took any of, and the chitin no longer
-- regrows): the crack cards go off once (Traits.onCrack), a hit that breaks
-- the last chitin and spills into the health too, and the shots around are
-- wiped further (Ink Sac, Gulping Hide III); it leaves the creature
-- untouchable a while (Health.iframes). At 0 health the
-- Jaw or the Gorge may rescue it; else the hit is fatal.
local function hurtPlayer(state, cause)
  if state.devGod then logHit(state, "dev god mode", cause); return end   -- the dev cheat (dev.lua)
  if CardFx.guard(state) then logHit(state, "Still Water or Sea Turtle", cause); return end   -- (cardfx.lua guard)
  if TrophyFx.gullet(state, Health.damageFor(state, cause)) then          -- the Elastic Gullet: it misses (trophyfx.lua)
    state.lastHit = cause
    logHit(state, "the Elastic Gullet", cause)
    return
  end
  state.lastHit = cause
  local p = state.player
  local x, y = playerCenter(state)
  if not CardFx.keepsChain(state) then          -- Blood Oath: a crack (any hit) keeps the chain
    state.chain, state.chainTimer = 0, 0
  end
  if Traits.meatShield(state) then logHit(state, "Meat Shield", cause); return end   -- Meat Shield: purse meat takes the hit
  local amount = Health.damageFor(state, cause)
  local chitin0 = state.chitin
  local soaked, hurt, spare = Health.take(state, amount)
  state.spareTook = spare                       -- (Coral Heart: its coral is the spare that went)
  TrophyFx.hurt(state, soaked, hurt, chitin0, spare)   -- the Photophore Belt, the Jet Funnel
  if hurt > 0 and state.boss then state.boss.cracked = true end   -- (health lost: not a flawless fight)
  p.invulnerable = math.max(p.invulnerable, Health.iframes(state, amount))
  local cracked = soaked + hurt > 0                 -- (a hit that lands: one crack, whatever took it)
  if cracked then
    -- Ink Sac, Gulping Hide III: twice as far; how many (Gulping Hide: cardfx2.lua).
    state.crackWiped = clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS * CardFx.crackReach(state))
  else
    state.crackWiped = 0
    clearEnemyBullets(state, x, y, SHIELD_CLEAR_RADIUS)
  end
  if state.hp > 0 then
    logHit(state, (hurt <= 0) and "cracked chitin" or ((soaked > 0) and "chitin+health" or "health"), cause, soaked, hurt)
    emit(state, "shieldbreak", x, y, { chitin = state.chitin, hp = state.hp, damage = amount, hurt = hurt, spare = spare })
    if cracked then Traits.onCrack(state) end         -- Living Reef, the crack cards
  elseif state.bombCharges >= 1 then
    logHit(state, "a rescue (the Jaw or Gorge)", cause, soaked, hurt)
    if cracked then Traits.onCrack(state) end
    state.mode = "rescue"
    state.rescueTimer = RESCUE_WINDOW
    emit(state, "rescue", x, y)
  else
    logHit(state, "fatal", cause, soaked, hurt)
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

-- Endless (past wave LAST_WAVE): the bosses come round again in order, every
-- fourth wave, their health grown with the depth (the wave over the wave
-- each first closed).
function Game.endlessBoss(wave)
  local i = (math.floor(wave / BOSS.EVERY) - 1) % #Boss.ORDER + 1
  local kind = Boss.ORDER[i]
  return kind, wave / (i * BOSS.EVERY)
end

-- force: a boss kind to fight instead of the depth's (tests; the dev keys).
local function startBoss(state, force)
  if Game.onCheckpoint and not force then Game.onCheckpoint(state, "boss") end   -- (the run saved: runsave.lua)
  local kind, grow = force or Boss.forDepth(Waves.sector(state.wave)), 1
  if state.wave > LAST_WAVE and not force then kind, grow = Game.endlessBoss(state.wave) end
  local b = Boss.new(kind, state.world)
  b.tellMul = TrophyFx.tellMul(state)              -- (Lateral Line: its tells longer; bosskit.lua Kit.tell)
  for _, part in ipairs(b.list) do
    part.hp = part.hp * state.threatRules.bossHp * grow
    part.max = part.hp
  end
  state.boss, state.bossWave, state.bossShots = b, state.wave, 0
  PaceLog.startBoss(state, kind)
  -- Fresh re-bite timers: they count in waveTime, which the next wave resets,
  -- so a long earlier fight's timers must not lock this boss's bites.
  state.bossBiteAt = {}
  state.aliens, state.bullets = {}, {}
  state.budgetLeft, state.motherAt, state.motherDone = 0, nil, true
  state.pulses, state.warns, state.lobs = {}, {}, {}   -- no flanks or sacs in a boss fight
  state.dashBuffer = 0
  state.mode = "playing"
  TrophyFx.waveMend(state)                         -- (the Cranial Plate, as the fight begins)
  Traits.onBossStart(state)                        -- (the thralls shoot off)
  -- What the boss sees and does (made once per fight).
  -- Its shots may carry a pattern (pat: they curve, brake and re-aim, weave
  -- or burst; Boss.moveShot); a heavy orb (pat.big) is twice the size. At
  -- most Boss.SHOT_CAP in the water at once (live: counted each tick).
  local ctx
  ctx = {
    world = state.world, pelletSpeed = PELLET_SPEED * state.threatRules.shotSpeed, px = 0, py = 0, live = 0,
    -- move: the pattern it belongs to (boss.lua sets ctx.move; a split shell's
    -- pieces keep their parent's), for the cause of death.
    fire = function(x, y, ang, speed, pat, move)
      if ctx.live >= Boss.SHOT_CAP then return end
      ang = require("ink").bossAng(state, x, y, ang)   -- hidden in ink: aimed where it last saw you (ink.lua)
      ctx.live = ctx.live + 1
      local bs = state.bullets
      local w = (pat and pat.big) and PELLET_W * 2 or PELLET_W
      bs[#bs + 1] = { x = x - w / 2, y = y - w / 2, w = w, h = w, pat = pat,
        owner = "alien", kind = "pellet", vx = math.cos(ang) * speed, vy = math.sin(ang) * speed,
        from = "boss", bossKind = kind, move = move or ctx.move }
      state.bossShots = state.bossShots + 1
    end,
    emit = function(kind2, x, y, extra) emit(state, kind2, x, y, extra) end,
    swim = state.stats.moveSpeed,               -- (the chase is measured against it: bosskit.lua)
    -- A summoned fish (bosskit.lua), crawling at the creature.
    spawn = function(fish, x, y, speed) return Swarm.spawnCrawler(state, fish, x, y, speed) end,
    -- The Dread Squid's finale (dreadsquid.lua): its eye bursts; it is beaten.
    finish = function() Game.finishBoss(state) end,
    -- The gulper's snap (gulper.lua): the creature is swallowed, unless it
    -- is untouchable (a dash through the closing mouth is a close dodge).
    -- The swallow is the hit (a heavy one: health.lua). True when swallowed.
    swallow = function(what)
      local p = state.player
      if not p or state.swallowed or state.mode ~= "playing" then return false end
      if p.dashTimer > 0 or p.dashSafe > 0 then
        local b = state.boss
        if b and Boss.closeDodge(b, what) then
          emit(state, "closedodge", p.x + p.w / 2, p.y + p.h / 2, { boss = b })
          Game.dodgeRefund(state, p.x + p.w / 2, p.y + p.h / 2)
        end
        return false
      end
      if p.invulnerable > 0 then return false end
      hurtPlayer(state, { kind = "boss", who = kind, move = "swallow" })
      if state.mode ~= "playing" then return false end   -- (the run ended, or a Jaw's rescue)
      state.swallowed = { t = 0 }
      emit(state, "swallowed", p.x + p.w / 2, p.y + p.h / 2)
      return true
    end,
  }
  state.bossCtx = ctx
  emit(state, "bossenter", b.cx, state.world.top + 120, { bossKind = kind })
end

Game.startBoss = startBoss

local function bossDefeated(state)
  local b = state.boss
  local x, y = b.cx, b.cy
  state.boss, state.bossCtx = nil, nil
  state.swallowed = nil                            -- (beaten from inside: it lets the creature go)
  state.score = state.score + b.def.score
  state.run.bosses = (state.run.bosses or 0) + 1
  state.bossPickDue = true                 -- its spoils: rare and epic items only (shop.lua openSpoils)
  state.spoilsFrom = b.kind                -- (the shop names it: ui_shop.lua)
  -- Its trophies (trophies.lua; W60, the owner's picks, 2026-12-07): three
  -- offered, one taken, after every boss, before its spoils. The final
  -- boss's opens on DIVE DEEPER (Game:diveDeeper calls continuePicks); a run
  -- that ends at the victory never sees it.
  state.trophyPicks = state.trophyPicks or {}       -- (the boss kinds whose picks are owed, oldest first)
  state.trophyPicks[#state.trophyPicks + 1] = b.kind
  -- After bosses 1 and 2 its spoils are a keystone pick (pool.lua
  -- keystoneOnly; the fallback to rare and epic cards when none can open).
  if state.wave < LAST_WAVE and state.run.bosses <= 2 then state.keystoneSpoils = true end
  -- The first and second bosses close a depth: the creature molts, and a
  -- molt pick follows the spoils (not in endless).
  if state.wave < LAST_WAVE and state.wave % BOSS.EVERY == 0 then
    state.moltPickDue = true
    -- (the descent first, once it is open: descent.lua)
    state.descentDue = (require("descent").ON and Game.opened(state, "descent")) or nil
  end
  state.run.beaten = state.run.beaten or {}
  state.run.beaten[b.kind] = true
  if not (b.cracked or state.devGod) then Game.feat(state, "flawless", b.kind) end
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
  state.jaw, state.jawsExtra = nil, nil
  clearEnemyBullets(state)
  state.mode = "waveclear"
  CardFx.onClear(state)                            -- (Nacre Bulwark)
  PaceLog.endWave(state, "cleared")
  state.waveTimer = BOSS.CLEAR_DELAY
  emit(state, "bossdead", x, y, { bossKind = b.kind, boss = b })
end

-- The creature's own share of its hits on boss b (the Harpoon Eel's on the
-- squids, BOSS.EEL_SQUID), 1 for the rest; none on the finale's blow.
function Game.bossCut(state, b)
  if state.creatureId == "harpoon_eel" and b.kind == "squid" and not state.finishing then return BOSS.EEL_SQUID end
  return 1
end

-- A boss part as the cards' target (the owner's picks, 2026-12-07: what
-- counts a fish counts a part): its centre (cx, cy), its full health as a
-- fish's (maxHp) and boss, so marks.lua never paralyses, inks or turns it and
-- cardfx2.lua's isFish refuses it (no execute). bossPart: Game.poison and
-- the damageFish route take it for a part. Returns the part.
local function partTarget(b, part)
  local px, py, pw, ph = Boss.box(b, part)
  part.cx, part.cy, part.maxHp, part.boss, part.bossPart = px + pw / 2, py + ph / 2, part.max, true, true
  return part
end
Game.partTarget = partTarget

-- The kills a boss counts as (BOSS.KILLS in all, by health; the owner's pick,
-- 2026-12-07). A part pays its share of the boss's health in kills when it
-- breaks (at least one); the core, whose break ends the fight, pays as it
-- wears down: a kill each 1/BOSS.KILLS of the boss's health it loses. Its
-- killing blow pays none (the fight is over). The jellyfish is all core.
function Game.partKills(b, part)
  local total = 0
  for _, p in ipairs(b.list) do total = total + p.max end
  if total <= 0 then return 0 end
  return math.max(1, math.floor(BOSS.KILLS * part.max / total + 0.5))
end
function Game.coreKills(b, dealt)
  local total = 0
  for _, p in ipairs(b.list) do total = total + p.max end
  if total <= 0 or dealt <= 0 then return 0 end
  local per = total / BOSS.KILLS
  b.killHp = (b.killHp or 0) + dealt
  local n = math.floor(b.killHp / per)
  b.killHp = b.killHp - n * per
  return n
end

-- n kills at boss part part: each adds to the chain and runs the kill cards
-- at the part, as a fish's death does (traits.lua onKill, cardfx.lua onKill),
-- the part standing in for the dead fish (its venom, corrode, bleed and
-- marks). Thrall's risen fish are the boss's own small fish (its summons'
-- kind). It is no fish: no fish count, score, meat or Pearls (a broken part
-- spills its own meat), and its kill hooks resolve plain. bite: "dash" when
-- the dash bite broke it (Razor Fins III, Blood Oath: a bite kill).
function Game.bossKills(state, part, n, bite)
  local b = state.boss
  if not b or n <= 0 then return end
  local kind = (b.rig and b.rig.SUMMON) or "diver"
  for _ = 1, n do
    if state.boss ~= b then return end
    state.chain = state.chain + 1
    state.chainTimer = state.stats.chainWindow
    if state.run and state.chain > state.run.bestChain then state.run.bestChain = state.chain end
    local prevPlain, prevKill, prevType = state.plain, state.plainKill, part.type
    state.plain, state.plainKill, state.bossKill, part.type = true, false, part, kind
    Traits.onKill(state, part, bite)
    CardFx.onKill(state, part, bite)
    state.plain, state.plainKill, state.bossKill, part.type = prevPlain, prevKill, nil, prevType
  end
end

-- Hurt one boss part. Returns Boss.damage's result.
-- quiet: venom eating at the part (no flash, no spark, no Giant's Bane, as
-- venom on a fish takes no hit multiplier); "bleed" for its bleed (a tick of
-- each, W86). shred: a dash bite's multiplier
-- against a rigged boss's armor (Boss.damage).
-- A hit that is not quiet takes the "hits on" payoffs a part can count
-- (CardFx.partHitMul: the owner's pick, 2026-12-07).
local function hitBoss(state, part, amount, quiet, src, shred)
  local b = state.boss
  partTarget(b, part)
  local x, y = part.cx, part.cy
  local hp0 = part.hp
  amount = amount * Game.bossCut(state, b)
  local plain = quiet or state.plain or (state.hitGlob and state.hitGlob.plain)
  if not plain then amount = amount * require("ink").coverMul(state) end   -- Cover (Ink 4): the first hit out of ink
  local r = Boss.damage(b, part, amount * (quiet and 1 or Traits.bossHitMul(state) * CardFx.partHit(state, part)   -- Giant's Bane
    * CardFx.partHitMul(state, b, part)                                                                             -- the "hits on" payoffs
    * TrophyFx.hitMul(state, part, src or state.dmgSrc)), quiet, shred)                                             -- (the trophies': the eye, the lure)
  local dealt = math.max(0, hp0) - math.max(0, part.hp)
  credit(state, src, dealt)
  -- (Its venom and its bleed tick as on a fish; the finishing bite, quiet
  -- too, shows no number.)
  local tick = quiet and ((quiet == "bleed" and "bleed") or (src == "poison" and "poison")) or nil
  if dealt > 0 and (tick or not quiet) then
    local _, top = Boss.box(b, part)
    DmgFeed.hit(state, part, x, top, dealt, tick)
  end
  if not plain and r ~= "blocked" and not part.dead then Traits.onAnyHit(state, part) end   -- Rending Teeth (a bleed, as on a fish)
  -- (The Jaw's own strikes and Jaw Volley's spores grow no charge: the
  -- owner's pick, 2026-12-02. A boss probe found the Moray's Jaw refilling
  -- itself, about half a charge a strike, beating each boss in 4-7 s.)
  local by = src or state.dmgSrc
  if r ~= "blocked" and by ~= "jaw" and by ~= "jaw_volley" then
    if not Game.jawTired(state) then addBombCharge(state, (hp0 - part.hp) / BOSS.HP_PER_KILL / state.stats.bombKills) end
  end
  if r == "blocked" then
    if not quiet then emit(state, "bossblock", x, y) end
  elseif r == "hit" then
    if not quiet then emit(state, "bosshit", x, y, { part = part.id, dealt = dealt }) end   -- (dealt: a big hit's sound)
  elseif r == "armor" then                    -- (its armor took it: bosskit.lua)
    if not quiet then emit(state, "bossarmor", x, y, { part = part.id }) end
  elseif r == "part" then
    state.score = state.score + BOSS.PART_SCORE
    for _ = 1, BOSS.PART_MEAT do spawnPickup(state, "meat", x, y, "mothership") end
    emit(state, "bosspart", x, y, { part = part.id, boss = b })
  else
    bossDefeated(state)
  end
  -- Kills for the kill cards (Game.partKills): a broken part's share; the
  -- core's as it wears down (its armor taking a hit is none).
  local bite = shred and "dash" or nil                  -- (only the dash bite shreds)
  if r == "part" then
    Game.bossKills(state, part, Game.partKills(b, part), bite)
  elseif r == "hit" and part.core and state.boss == b then
    Game.bossKills(state, part, Game.coreKills(b, dealt), bite)
  end
  return r
end

-- The Dread Squid's finale (dreadsquid.lua ctx.finish): its eye bursts; the
-- last blow beats it.
function Game.finishBoss(state)
  local b = state.boss
  if not b then return end
  local core = b.parts.core
  b.open = math.max(b.open or 0, 1)
  local finale = b.finale
  b.finale = nil                                -- (unshielded for the last blow)
  state.finishing = true                        -- (the last blow, whole: no creature's boss cut)
  hitBoss(state, core, core.hp + 1, true, "bite")
  state.finishing = nil
  if state.boss then b.finale = finale end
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
  local part = Boss.hitTest(b, x, y, w, h, "bite")
  if not part then return nil end
  at[key] = state.waveTime + BOSS.REBITE
  local px, py, pw, ph = Boss.box(b, part)
  -- A rigged boss may answer a dash bite (the eel's jaw: a parry, eel.lua).
  -- Each rig counts its parries in b.parried.
  local parried = false
  if key == "dash" and b.rig and b.rig.onBite then
    local before = b.parried or 0
    local k = b.rig.onBite(b, part)
    parried = (b.parried or 0) > before
    if k and k ~= 1 then
      amount = amount * k
      emit(state, "bossblock", px + pw / 2, py + ph / 2, { parry = true })
    end
  end
  -- The dash bite's riders, before the bite as on a fish (the owner's pick,
  -- 2026-12-07: what of them a boss can take; cardfx.lua partBit).
  if key == "dash" and not Boss.shielded(b, part) then
    amount = amount * TrophyFx.bite(state, partTarget(b, part))   -- (the trophies' bite: before its riders' venom)
    CardFx.partBit(state, partTarget(b, part))
    if state.boss ~= b or part.dead then return part, px + pw / 2, py + ph / 2, parried end
  end
  -- The creature's own dash bite shreds armor (the owner's pick, 2026-12-06:
  -- bosskit.lua T.armor.dash); a lure's or a beam's bite does not.
  hitBoss(state, part, amount, nil, nil, key == "dash" and require("bosskit").T.armor.dash or nil)
  return part, px + pw / 2, py + ph / 2, parried
end

-- One tick of the boss: move, telegraph and fire.
local function updateBoss(state, dt)
  local b = state.boss
  if not b then return end
  local ctx = state.bossCtx
  ctx.px, ctx.py = playerCenter(state)
  ctx.live = countAlienBullets(state)
  ctx.swim = state.stats.moveSpeed
  state.bossShots = 0
  Boss.update(b, dt * state.threatRules.bossTempo, ctx)
  if not state.boss then return end                -- (beaten in its own update: the Dread Squid's finale)
  -- A boss that pulls (the eel's gulp): the creature drifts toward it.
  local pull = b.pull
  if pull and state.player then
    local p = state.player
    local x, y = playerCenter(state)
    local dx, dy = pull.x - x, pull.y - y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 1 then
      local step = math.min(d, pull.speed * dt)
      p.x, p.y = p.x + dx / d * step, p.y + dy / d * step
    end
  end
  if state.bossShots > 0 then
    emit(state, "bossfire", b.cx, b.cy, { n = state.bossShots })
  end
  -- Venom on its parts (BOSS.VENOM_STACKS). Outside every shot loop: it can
  -- beat the boss, which clears the enemy shots.
  for _, part in ipairs(b.list) do
    Marks.tick(part, dt)                        -- its corrode runs down (Acidic, Giant's Bane)
    if part.venom then
      part.venom = part.venom - dt
      if part.dead or part.venom <= 0 then
        part.venom, part.venomStacks, part.venomDps = nil, nil, nil
      else
        hitBoss(state, part, part.venomDps * part.venomStacks * dt * state.stats.venomRate * (state.stats.poisonMul or 1),
          true, "poison")
        if not state.boss then return end
      end
    end
    -- Bleed on its parts, as on a fish (arsenal.lua's tick; the owner's
    -- pick, 2026-12-07: bleed sticks to a boss part; Arsenal.BLEED_PART_STACKS
    -- at most, as its venom's, W86).
    if part.bleed then
      part.bleed = part.bleed - dt
      if part.dead or part.bleed <= 0 then
        part.bleed, part.bleedStacks, part.bleedDps = nil, nil, nil
      else
        hitBoss(state, part, (part.bleedDps or 0) * dt, "bleed", part.bleedSrc or "rending_teeth")
        if not state.boss then return end
      end
    end
  end
end

-- Venomous and Acidic on a boss part, as on a fish (StatBuffs.onHit; the
-- owner's pick, 2026-12-03: they set off on fish only, nothing in a boss
-- fight): Venomous a stack of venom (as Game.poison's, BOSS.VENOM_STACKS at
-- most), Acidic a stack of corrode (CardFx.partHit: it takes more).
local function poisonPart(state, part)
  local s = state.sting
  part.venom = math.max(part.venom or 0, CardFx.poisonTime(state, VENOM_TIME))
  part.venomDps = math.max(part.venomDps or 0, VENOM_DPS * state.stats.damage * ((s and s.dpsMul) or 1))
  part.venomStacks = math.min(BOSS.VENOM_STACKS, (part.venomStacks or 0) + CardFx.poisonStacks(state))   -- (Fevered Hide: more)
end
-- dmg, src, glob: the hit's, for the cards' own marks on a part
-- (CardFx.partOnHit: venom, corrode and bleed, the owner's pick, 2026-12-07).
local function markPart(state, part, chance, dmg, src, glob)
  if part and not part.dead then StatBuffs.onHit(state, part, poisonPart, chance) end
  if part and not part.dead and state.boss then
    local prevPlain = state.plain
    state.plain = true                          -- (the hit's effects: secondary)
    CardFx.partOnHit(state, partTarget(state.boss, part), dmg or state.stats.damage, src, glob)
    state.plain = prevPlain
  end
end

-- A sting on a boss part: one more stack of venom (BOSS.VENOM_STACKS), and the
-- venom's time starts again.
local function stingPart(state, part)
  local s = state.sting
  part.venom = (s.venom or VENOM_TIME) + state.stats.venomTime
  part.venomDps = VENOM_DPS * state.stats.damage * (s.dpsMul or 1) * state.stats.venomMul
  part.venomStacks = math.min(BOSS.VENOM_STACKS, (part.venomStacks or 0) + 1)
end

-- ---------------------------------------------------------------------------
-- Player
-- ---------------------------------------------------------------------------
-- Distance covered u (0..1) of the way through a dash of length dist. Speed
-- falls from v0 to DASH_EXIT_SPEED as v(u) = vEnd + (v0 - vEnd) * (1 - u)^2,
-- with v0 chosen so the whole dash covers exactly dist in its time (len:
-- DASH_TIME, longer for the Loose Hinge's: trophyfx.lua).
local function dashProgress(dist, u, len)
  len = len or DASH_TIME
  local vEnd = math.min(DASH_EXIT_SPEED, dist / len)
  local v0 = 3 * (dist / len - vEnd) + vEnd
  return len * (vEnd * u + (v0 - vEnd) * (1 - (1 - u) ^ 3) / 3)
end

-- Aim assist (the user, 2026-11-29: "more precision with the dash
-- directions"; a stick aims at any angle, the keyboard and D-pad only 8
-- ways). A dash bends up to CONE toward the fish or open boss part most in
-- line within RANGE times its length: the straightest first, then the
-- nearest. Off with the setting (Game:setAimAssist).
-- A boss's open parts count from anywhere on screen (BOSS_RANGE px) and in a
-- wider cone (BOSS_CONE): it sits far above, and a dash at it should land
-- (the user's playtest notes, 2026-11-29).
Game.AIM_ASSIST = { CONE = math.rad(22.5), RANGE = 2.2, BOSS_CONE = math.rad(30), BOSS_RANGE = 800 }
function Game.assistAim(state, dx, dy)
  local px, py = playerCenter(state)
  local A = Game.AIM_ASSIST
  local fishRange = state.stats.dashDistance * A.RANGE
  local best, bx, by = math.huge, nil, nil
  local function consider(x, y, boss)
    local range = boss and A.BOSS_RANGE or fishRange
    local ox, oy = x - px, y - py
    local d = math.sqrt(ox * ox + oy * oy)
    if d < 1 or d > range then return end
    local c = (ox * dx + oy * dy) / d
    if c < math.cos(boss and A.BOSS_CONE or A.CONE) then return end
    local score = (1 - c) * 20 + d / range         -- the angle off weighs most
    if score < best then best, bx, by = score, ox / d, oy / d end
  end
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and not a.dead then consider(a.cx, a.cy) end
  end
  local b = state.boss
  if b and (b.entering or 0) <= 0 then
    for _, part in ipairs(b.list) do
      if not part.dead and not Boss.shielded(b, part) then
        local x, y, w, h = Boss.box(b, part)
        consider(x + w / 2, y + h / 2, true)
      end
    end
  end
  if bx then return bx, by end
  return dx, dy
end

-- The spit aims itself (the user, 2026-11-30: "Change it so that the spit
-- auto-aims for the nearest enemy instead of having to control it ... On a
-- controller, it is impossible to fire and dash at the same time"): at the
-- nearest solid fish in the water, or open boss part. Straight up when
-- there is none. The shot types and the Moray's Jaw follow the same aim.
-- A stinging creature (the Medusa) passes over the fish its poison has
-- already doomed while another is in the water (the owner's pick,
-- 2026-12-02: a quarter of her hits landed on them); with only doomed ones
-- left, the nearest of them.
function Game.doomed(state, a)
  if not a.venom or not a.venomDps then return false end
  if CardFx.endlessPoison(state) then return true end            -- (Pestilence: it never wears off)
  return a.venomDps * (a.venomStacks or 1) * state.stats.venomRate * (state.stats.poisonMul or 1) * a.venom >= a.hp - 1e-9
end
-- Whether a Shieldback's shell covers the way to (x, y).
function Game.shieldFacing(a, x, y)
  if a.type ~= "shieldback" or not a.face or (a.shellOpen or 0) > 0 then return false end
  local d = math.atan2(y - a.cy, x - a.cx) - a.face
  d = (d + math.pi) % (2 * math.pi) - math.pi
  return math.abs(d) <= Game.SHIELD.ARC
end

-- Whether glob b glances off a's shell: it came in from within the shell's
-- arc (against where it faces). Globs only: bites, beams, bursts, poison
-- and the rest go through.
function Game.shieldBlocks(a, b)
  if a.type ~= "shieldback" or not a.face then return false end
  local vx, vy = b.vx or 0, b.vy or 0
  if vx == 0 and vy == 0 then return false end
  return Game.shieldFacing(a, a.cx - vx, a.cy - vy)
end

function Game.autoAim(state)
  local px, py = playerCenter(state)
  local ex, ey = TrophyFx.aim(state)                -- (the Deep Eye's target first, while it lives in view)
  if ex and (ex - px) ^ 2 + (ey - py) ^ 2 > 1 then return normalize(ex - px, ey - py) end
  local W = state.world
  local best, bx, by = math.huge, nil, nil
  local alt, ax, ay = math.huge, nil, nil
  local function consider(x, y, doomed)
    if x < 0 or x > W.w or y < W.top or y > W.h then return end
    local d = (x - px) ^ 2 + (y - py) ^ 2
    if d <= 1 then return end
    if doomed then
      if d < alt then alt, ax, ay = d, x, y end
    elseif d < best then best, bx, by = d, x, y end
  end
  local sting = state.sting
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and not a.dead then
      consider(a.cx, a.cy, (sting and Game.doomed(state, a)) or Game.shieldFacing(a, px, py))   -- (a shell turned to you: last)
    end
  end
  local b = state.boss
  if b and (b.entering or 0) <= 0 then
    for _, part in ipairs(b.list) do
      if not part.dead and not Boss.shielded(b, part) then
        local x, y, w, h = Boss.box(b, part)
        consider(x + w / 2, y + h / 2)
      end
    end
  end
  bx, by = bx or ax, by or ay
  if not bx then return 0, -1 end
  return normalize(bx - px, by - py)
end

-- On unless the player turned it off (nil: on, as in the tests and the bot).
function Game:setAimAssist(on)
  self.aimAssist = on
end

local function startDash(state, input)
  local p = state.player
  local dx, dy = normalize(input.moveX or 0, input.moveY or 0)
  if dx == 0 and dy == 0 then dx, dy = p.lastDirX, p.lastDirY end
  -- Full length whatever the stick tilt: the dash only takes its direction.
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-9 then dx, dy, len = 0, -1, 1 end
  dx, dy = dx / len, dy / len
  if state.aimAssist ~= false then dx, dy = Game.assistAim(state, dx, dy) end
  p.dashDirX, p.dashDirY = dx, dy
  p.dashAimX, p.dashAimY = dx, dy              -- the Eel's snap goes this way, rebound or not
  p.dashDist = state.stats.dashDistance
  p.dashTimer, p.dashLen = DASH_TIME, DASH_TIME  -- (dashLen: this dash's whole time)
  p.dashSafe = DASH_TIME + state.stats.dashGrace
  p.dashGhosts = 1
  p.recover = 0
  p.bitten = {}                                 -- each fish bitten once a dash
  p.seepRode = nil                              -- (a Cold Seep's ride: once a dash, attackers.lua)
  p.netTore = nil                               -- (a Ghost Net's tear: once a dash, attackers.lua)
  p.snapped = nil                               -- (the Eel: snapped yet this dash)
  Game.spendDash(state)
  local x, y = playerCenter(state)
  -- Latchers clinging are shaken off, bitten (attackers.lua Attackers.LATCH).
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if a and a.state == "latched" then
      local L = require("attackers").LATCH
      a.state, a.dazeT = "flung", L.DAZE
      a.vx, a.vy = math.cos(a.latchA or 0) * L.FLING, math.sin(a.latchA or 0) * L.FLING
      emit(state, "unlatch", a.cx, a.cy)
      local bite = state.stats.damage * BITE.DASH_DAMAGE * Traits.damageMul(state)
      if Game.biteKills(a) then Game.biteKill(state, i, bite * Traits.hitMul(state, a))   -- (shaken off, bitten: W65)
      else damageAlien(state, i, bite, "bite") end
    end
  end
  emit(state, "dash", x, y, { dirX = dx, dirY = dy })
  emit(state, "dashghost", x, y, { dirX = dx, dirY = dy })
  -- Ink Gland: an ink cloud where the dash begins (and ends: cardfx.lua
  -- dashEnd); III inks the fish in it. Cover (Ink 4): a smaller one.
  if state.items.ink_gland then
    local n = Cards.tier(state.items, "ink_gland")
    local G = require("ink").GLAND
    require("ink").cloud(state, x, y, G.r[n], G.life, n >= 3 and CardFx.F.ink.time or nil)
  end
  require("ink").onDash(state, x, y)
  Traits.onDash(state)
  TrophyFx.onDash(state)                            -- (Clear Mesoglea's window, Loose Hinge's long dash)
end

-- Swallowed by the gulper (gulper.lua; the owner's pick, 2026-12-02): the
-- creature rides the bulge down its throat, untouchable from outside. Each
-- dash (spending a charge, as a dash does) is a bite on the throat from
-- inside, a dash bite's damage past the armor; the last bursts it out, the
-- gulper stunned and open. Not out in time, it is digested: spat out with
-- the water, a layer more lost.
Game.SWALLOW_SAFE = 0.8                            -- s untouchable after it bursts out or is spat out
function Game.swallowedTick(state, dt, input)
  local b, s, p = state.boss, state.swallowed, state.player
  if not (b and b.rig and b.rig.inside and b.swallow) then state.swallowed = nil; return end
  s.t = s.t + dt
  local x, y = b.rig.inside(b)
  p.x, p.y = x - p.w / 2, y - p.h / 2
  p.invulnerable = math.max(p.invulnerable, 0.2)
  p.dashTimer, p.dashSafe = 0, 0
  if input.dash then state.dashBuffer = DASH_BUFFER end
  if state.dashBuffer > 0 and state.dashCharges >= 1 then
    state.dashBuffer = 0
    Game.spendDash(state)
    local open = b.open or 0
    b.open = math.max(open, 0.01)                  -- (from inside, the armor is behind it)
    hitBoss(state, b.parts.core, state.stats.damage * BOSS.BITE_DAMAGE * Traits.damageMul(state)
      * Traits.bossBiteMul(state), nil, "bite")
    if not state.boss then state.swallowed = nil; return end
    b.open = math.max(b.open - 0.01, open)
    emit(state, "dash", x, y, { dirX = 0, dirY = -1 })
    local out, ox, oy = b.rig.biteInside(b, state.bossCtx)
    if out then
      state.swallowed = nil
      p.x, p.y = ox - p.w / 2, oy - p.h / 2
      p.invulnerable = math.max(p.invulnerable, Game.SWALLOW_SAFE)
      emit(state, "swallowburst", ox, oy)
    end
    return
  end
  state.dashBuffer = math.max(0, state.dashBuffer - dt)
  if b.rig.digested(b) then
    state.swallowed = nil
    local sx, sy, dx, dy = b.rig.spit(b, state.bossCtx)
    p.x, p.y = sx + dx * 40 - p.w / 2, sy + dy * 40 - p.h / 2
    p.invulnerable = 0
    hurtPlayer(state, { kind = "boss", who = b.kind, move = "digest" })
    p.invulnerable = math.max(p.invulnerable, Game.SWALLOW_SAFE)
  end
end

-- CLOSE CALLS PAY (clarity.lua Clarity.GRAZE; W56, the owner, 2026-12-07:
-- "We should be rewarding skill and swim speed more"): the near miss's other
-- half beside the close dodge (below), for the shots the creature swims past.
-- Each tick, every enemy shot is measured against the hurt box: one that
-- comes within the graze band (Clarity.grazePad) is marked, spoilt for good
-- if the creature is untouchable after a hit then, seen to swim by if it
-- swims, and a dash graze if a dash keeps the creature untouchable (W59);
-- once it leaves the band it has grazed (each shot once). One that touches
-- the box never grazes (a hit is a hit; one met while untouchable is a
-- pass). A dash can cross a shot's whole width between two ticks, so its
-- ticks are measured along the way (Game.grazeGap).
function Game.grazePass(state, hurt)
  local p, G = state.player, Clarity.GRAZE
  local dashing = p.dashTimer > 0 or p.dashSafe > 0
  local swimming = p.dashTimer > 0 or (p.swimSpeed or 0) >= G.MIN_SWIM * state.stats.moveSpeed
  local pad = Clarity.grazePad(state)
  for _, b in ipairs(state.bullets) do
    if b.owner == "alien" and not b.grazed then
      local near, now = Game.grazeGap(b, hurt, dashing)
      if near <= 0 then
        b.grazed = true
        -- Clear Mesoglea (trophyfx.lua; its own rule, apart from W56's): a
        -- shot that passes through the creature in its glassy window grazes.
        if TrophyFx.glassy(state) then Game.grazed(state, b, hurt) end
      else
        if near <= pad then
          b.grazeNear = true
          if p.invulnerable > 0 then b.grazeSpoilt = true
          else
            if swimming then b.grazeSwim = true end
            if dashing then b.grazeDash = true end
          end
        end
        if now > pad and b.grazeNear then
          b.grazed = true
          if b.grazeSwim and not b.grazeSpoilt then Game.grazed(state, b, hurt, b.grazeDash) end
        end
      end
    end
  end
end

-- The nearest a shot has been to the hurt box since the last tick, and how
-- near it is now (Clarity.gap). along: step through where each was to the
-- other (a dash's ticks); else only now. The shot keeps where it was beside
-- the box (offX, offY).
local GRAZE_STEP = 4    -- (px between the places measured)
function Game.grazeGap(b, hurt, along)
  local now = Clarity.gap(b, hurt)
  local near = now
  local ox, oy = b.x - hurt.x, b.y - hurt.y
  if along and b.offX then
    local dx, dy = ox - b.offX, oy - b.offY
    local n = math.ceil(math.sqrt(dx * dx + dy * dy) / GRAZE_STEP)
    for i = 1, n - 1 do
      local k = i / n
      local at = { x = hurt.x + b.offX + dx * k, y = hurt.y + b.offY + dy * k, w = b.w, h = b.h }
      near = math.min(near, Clarity.gap(at, hurt))
    end
  end
  b.offX, b.offY = ox, oy
  return near, now
end

-- A graze (Game.grazePass): counted in the run's log and the wave's pace
-- record (logHit's "graze", or "dashgraze"), and paid, at most once each
-- GRAZE.GAP s and GRAZE.CAP times a wave: GRAZE.DASH of a dash back
-- (quietly: the graze's own cue is its event) and GRAZE.MEAT meat, each
-- GRAZE.DASHING of that for a dash graze. Returns whether it paid. The run
-- keeps the tally (run.grazes: n, paid, meat, dash (the dash grazes among
-- n); and the wave's: wave, wavePaid, at, the run's time of the last paid; a
-- finite number, which run.sav keeps).
function Game.grazed(state, b, hurt, dash)
  local R = state.run
  local Z = R.grazes
  if not Z then
    Z = { n = 0, paid = 0, meat = 0, wave = state.wave, wavePaid = 0, at = -1e9 }
    R.grazes = Z
  end
  if Z.wave ~= state.wave then Z.wave, Z.wavePaid = state.wave, 0 end
  Z.n = Z.n + 1
  if dash then Z.dash = (Z.dash or 0) + 1 end
  logHit(state, dash and "dashgraze" or "graze")
  local now = R.time or 0
  local paid = Z.wavePaid < Clarity.GRAZE.CAP and now - Z.at >= Clarity.GRAZE.GAP - 1e-9
  local x, y = playerCenter(state)
  if paid then
    local pay = TrophyFx.grazePay(state)                -- (Lateral Line: double)
    Z.wavePaid, Z.at, Z.paid = Z.wavePaid + 1, now, Z.paid + 1
    local share = (dash and Clarity.GRAZE.DASHING or 1) * pay   -- (a dash graze half; Lateral Line double)
    CardFx.refundDash(state, Clarity.GRAZE.DASH * share, x, y, true)
    state.dashCooldown = Game.nextDashRegen(state)
    Z.meat = Z.meat + gainMeat(state, Clarity.GRAZE.MEAT * share)
  end
  TrophyFx.onGraze(state, x, y)                         -- (every graze, paid or not: the trophies' one graze hook)
  -- (At the edge of the box nearest the shot, as it went by.)
  local bx, by = b.x + b.w / 2, b.y + b.h / 2
  emit(state, "graze", clamp(bx, hurt.x, hurt.x + hurt.w), clamp(by, hurt.y, hurt.y + hurt.h),
    { paid = paid, fromX = bx, fromY = by, dash = dash or nil })
  return paid
end

-- A parry or a close dodge at a boss gives back BOSS.DASH_REFUND of a dash:
-- the shared refill's wait is that share of a cooldown shorter (the
-- Tiger's half that: cardfx.lua CardFx.refundShare).
function Game.dodgeRefund(state, x, y)
  CardFx.refundDash(state, BOSS.DASH_REFUND, x, y)
  state.dashCooldown = Game.nextDashRegen(state)
end

-- Spend a dash charge: it joins the charges regrowing, and every one of them
-- starts over (one shared timer the dash restarts: they all come back
-- stats.dashCooldown s after the last dash).
function Game.spendDash(state)
  PaceLog.dash(state)
  state.dashCharges = state.dashCharges - 1
  local regen = state.dashRegen
  regen[#regen + 1] = 0
  for i = 1, #regen do regen[i] = state.stats.dashCooldown end
  state.dashCooldown = Game.nextDashRegen(state)
end

-- Counts down a dash's untouchable time.
function Game.tickDashSafe(p, dt)
  if p.dashSafe > 0 then p.dashSafe = math.max(0, p.dashSafe - dt) end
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
  local x0, y0 = p.x, p.y
  local mx, my = normalize(input.moveX or 0, input.moveY or 0)
  if p.dashTimer > 0 then
    local len = p.dashLen or DASH_TIME
    local u0 = 1 - p.dashTimer / len
    p.dashTimer = math.max(0, p.dashTimer - dt)
    local u1 = 1 - p.dashTimer / len
    local step = dashProgress(p.dashDist, u1, len) - dashProgress(p.dashDist, u0, len)
    p.x = p.x + p.dashDirX * step
    p.y = p.y + p.dashDirY * step
    p.bank = clamp(p.dashDirX, -1, 1)
    -- Afterimages mark the halfway point (by distance, so the three sit
    -- evenly along the path despite the ease-out) and the end of the dash.
    local covered = dashProgress(p.dashDist, u1, len) / p.dashDist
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
    local speed = state.stats.moveSpeed * (state.latchSlow or 1)   -- (Latchers clinging: attackers.lua)
      * (state.netSlow or 1)                                        -- (a Ghost Net: attackers.lua)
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
  local arena = state.boss and state.boss.arena      -- (the Dread Squid's gripping arms: dreadsquid.lua)
  if arena then p.x = clamp(p.x, arena.left + 28, arena.right - 28 - p.w) end
  -- How fast it truly swam (px/s; a wall held against is still): a graze
  -- pays only while it swims, or dashes (Game.grazePass).
  p.swimSpeed = (dt > 0) and math.sqrt((p.x - x0) ^ 2 + (p.y - y0) ^ 2) / dt or 0
end

-- Eat pickup i: meat is growth; a chitin shard mends Health.SHARD_MEND
-- chitin and heals Health.SHARD_HEAL of the most (W73; eaten as meat with
-- both full).
local function eatPickup(state, i)
  local k = table.remove(state.pickups, i)
  if k.kind == "shield" then
    if Health.wounded(state) or not Health.whole(state) then
      Game.restore(state, Health.SHARD_MEND, Health.of(state, Health.SHARD_HEAL), k.cx, k.cy)
    else
      emit(state, "pickup", k.cx, k.cy, { kind = "shield", meat = gainMeat(state, SPARE_SHARD_MEAT) })
    end
  else
    local meat = gainMeat(state, 1)
    emit(state, "pickup", k.cx, k.cy, { kind = "meat", meat = meat, src = k.src })
    Traits.onEat(state, meat)
  end
end

-- Pickups sink like debris in water; swimming through one eats it, and
-- meat a little way off drifts toward the creature.
local function updatePickups(state, dt)
  local px, py = playerCenter(state)
  local r2 = state.stats.pickupRadius ^ 2
  -- Every creature draws near meat in a little (Game.MEAT_PULL_*).
  local pull2 = (state.stats.pickupRadius * Game.MEAT_PULL_RANGE) ^ 2
  local pullSpeed = Game.MEAT_PULL_SPEED
  -- The meat phase's last moments (the Den, 2026-12-02): every piece left
  -- comes to you, fast, so the wait never costs meat.
  if state.mode == "waveclear" and (state.waveTimer or 99) <= Game.CLEAR_PULL then
    pull2, pullSpeed = math.huge, Game.CLEAR_PULL_SPEED
  end
  local list = state.pickups
  for i = #list, 1, -1 do
    local k = list[i]
    k.t = k.t + dt
    if k.home then
      -- Taken by the Moray's Jaw: pulled home, arriving in JAW_MEAT_HOME s.
      k.home = k.home - dt
      local f = (k.home <= 0) and 1 or math.min(1, dt / (k.home + dt))
      k.cx, k.cy = k.cx + (px - k.cx) * f, k.cy + (py - k.cy) * f
    else
      k.vy = k.vy + (PICKUP_SINK[k.kind] - k.vy) * math.min(1, dt * 2.5)
      k.vx = k.vx * (1 - math.min(1, dt * 2))
      k.cx = k.cx + (k.vx + math.sin(k.t * 3 + k.phase) * 14) * dt
      k.cy = k.cy + k.vy * dt
    end
    local dx, dy = k.cx - px, k.cy - py
    local d2 = dx * dx + dy * dy
    if k.home and k.home <= 0 then d2 = 0 end
    if not k.home and k.kind == "meat" and d2 <= pull2 and d2 > 1e-6 then
      local d = math.sqrt(d2)
      local step = math.min(d, pullSpeed * dt)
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
-- (Fish flight, dives and the swarm director live in swarm.lua.)

-- A dashing creature bites every fish it passes through: each dies at once
-- and drops extra meat. The bite reaches stats.biteReach px past the hitbox.
-- The Anglerfish casts (creatures.lua castLure; the balance pass, 2026-11-29:
-- with only its 76 px ring it had to hug a boss to hurt it, and 26 of 40 bot
-- runs died at the first boss). Every EVERY s, sooner with a faster ring,
-- the lure nearest its prey darts OUT s to the nearest boss part or loose
-- fish beyond the ring (within RANGE px, farther with a wider ring), bites it
-- for MUL lure bites and swims back over BACK s.
-- MUL was 3 at first: 46% of 150 bot runs won, far above the others; at 2, 37%.
local LURE_CAST = { EVERY = 1.2, RANGE = 300, OUT = 0.14, BACK = 0.2, MUL = 2 }
Game.LURE_CAST = LURE_CAST

local function stepLureCast(state, dt, lures, n, px, py)
  local stats = state.stats
  local c = state.lureCast
  if not c then
    state.lureCastTimer = (state.lureCastTimer or 0) - dt
    if state.lureCastTimer > 0 then return end
    local range = LURE_CAST.RANGE * stats.lureOrbit / Stats.BASE.lureOrbit
    local tx, ty, part, fish
    local b = state.boss
    if b and (b.entering or 0) <= 0 then
      part = Boss.nearestVulnerable(b, px, py, range)
      if part then
        local bx, by, bw, bh = Boss.box(b, part)
        tx, ty = bx + bw / 2, by + bh / 2
      end
    end
    if not part then
      local best, inner = range * range, (stats.lureOrbit + LURE_HIT) ^ 2
      for _, e in ipairs(state.aliens) do
        if isSolid(e) and not e.dead then
          local d = (e.cx - px) ^ 2 + (e.cy - py) ^ 2
          if d < best and d > inner then best, fish = d, e end
        end
      end
      if fish then tx, ty = fish.cx, fish.cy end
    end
    if not tx then
      state.lureCastTimer = 0.1                       -- nothing in reach: look again soon
      return
    end
    local k, kd = 1, math.huge
    for i = 1, n do
      local d = (lures[i].x - tx) ^ 2 + (lures[i].y - ty) ^ 2
      if d < kd then k, kd = i, d end
    end
    c = { k = k, t = 0, tx = tx, ty = ty, part = part, fish = fish, bitten = false }
    state.lureCast = c
    state.lureCastTimer = LURE_CAST.EVERY * Stats.BASE.lureSpin / stats.lureSpin
    emit(state, "lurecast", px, py, { x = tx, y = ty })
  end
  if c.k > n then
    state.lureCast = nil                               -- the ring shrank under it
    return
  end
  c.t = c.t + dt
  local L = lures[c.k]
  local rx, ry = L.x, L.y                              -- its place on the ring
  if c.fish and not c.bitten and not c.fish.dead then c.tx, c.ty = c.fish.cx, c.fish.cy end
  if c.t < LURE_CAST.OUT then
    local u = c.t / LURE_CAST.OUT
    L.x, L.y = rx + (c.tx - rx) * u, ry + (c.ty - ry) * u
  else
    if not c.bitten then
      c.bitten = true
      local amount = stats.lureDamage * LURE_CAST.MUL * Traits.damageMul(state)
      local hit = false
      if c.part then
        hit = biteBoss(state, c.tx - LURE_HIT, c.ty - LURE_HIT, 2 * LURE_HIT, 2 * LURE_HIT,
          amount * BOSS.LURE_BITE, "cast") ~= nil
      elseif c.fish and not c.fish.dead then
        local aliens = state.aliens
        for i = #aliens, 1, -1 do
          if aliens[i] == c.fish then
            damageAlien(state, i, amount)
            if state.sting and not c.fish.dead then stingFish(state, c.fish) end
            hit = true
            break
          end
        end
      end
      if hit then emit(state, "lurebite", c.tx, c.ty) end
    end
    local u = math.min(1, (c.t - LURE_CAST.OUT) / LURE_CAST.BACK)
    L.x, L.y = c.tx + (rx - c.tx) * u, c.ty + (ry - c.ty) * u
    if u >= 1 then state.lureCast = nil end
  end
  L.cast = state.lureCast ~= nil
end

-- The Anglerfish's lures: place them round the creature, then bite, pull and
-- block. state.lures keeps their positions for drawing.
-- The aura's reach and a tick's burn right now (also drawn by main.lua).
function Game.auraReach(state)
  local stats = state.stats
  local lv = math.max(0, (state.level or 1) - 1)
  local grow = math.min(AURA.MAX_GROW, 1 + AURA.GROW * lv)
  return AURA.RADIUS * (stats.lureOrbit / Stats.BASE.lureOrbit) * grow
    * (1 + Game.MAW_GLOW * Game.mawGlowSteps(state))  -- (the Anglerfish's Maws, within GLOW_CAP)
end
function Game.auraBurn(state)
  local lv = math.max(0, (state.level or 1) - 1)
  return AURA.DAMAGE * state.stats.lureDamage * Traits.damageMul(state) * (1 + AURA.DMG_GROW * lv)
end
-- Seconds between pulses: TICK, quicker with lureSpin (the attack speed's,
-- for the Anglerfish) and tempo.
function Game.auraEvery(state)
  local rate = (state.stats.lureSpin / Stats.BASE.lureSpin) * Traits.tempo(state)
  return AURA.TICK / math.max(0.25, rate)
end

-- Biting Esca (the Workshop, W76): after a pulse at (x, y), reach r, the
-- nearest fish it reaches or open boss part, to its near edge, burns again,
-- for stats.escaStrike times the pulse's burn (a part hotter, AURA). Damage
-- only: the cards' on-hit effects ran on the pulse's own burn. (On Game, not
-- a local: the main chunk is near Lua's 200-local limit.)
function Game.escaStrike(state, x, y, r, burn, shape, bossUp)
  local k = state.stats.escaStrike or 0
  if k <= 0 then return end
  local fish, best = nil, math.huge
  local aliens = state.aliens
  for i = 1, #aliens do
    local a = aliens[i]
    if isSolid(a) and not a.dead then
      local half = math.max(a.w, a.h) / 2
      local d = math.sqrt((a.cx - x) ^ 2 + (a.cy - y) ^ 2)
      local inside
      if shape == "beam" then inside = CardFx.inBeam(state, a, x, y, r)
      else inside = d <= r + half end
      if inside and d - half < best then fish, best = i, d - half end
    end
  end
  local b = bossUp and state.boss
  local part = b and Boss.nearestVulnerable(b, x, y, r)
  if part then
    local px, py, pw, ph = Boss.box(b, part)
    local dx, dy = math.max(px - x, 0, x - (px + pw)), math.max(py - y, 0, y - (py + ph))
    if math.sqrt(dx * dx + dy * dy) <= best then
      emit(state, "escabite", px + pw / 2, py + ph / 2)
      hitBoss(state, part, burn * k * AURA.BOSS_BURN, nil, "aura")
      return
    end
  end
  if fish then
    local a = aliens[fish]
    emit(state, "escabite", a.cx, a.cy, { enemy = a })
    damageAlien(state, fish, burn * k, "aura")
  end
end

local function updateAura(state, dt)
  if not Creatures.get(state.creatureId).aura then return end
  local bossUp = state.boss and (state.boss.entering or 0) <= 0
  state.auraT = (state.auraT or 0) - dt
  if state.auraT > 0 then return end
  state.auraT = Game.auraEvery(state)
  local r, burn = Game.auraReach(state), Game.auraBurn(state)
  Traits.spent(state)                                  -- a pulse is an attack: it spends charges (Heart, Slipstream)
  local x, y = playerCenter(state)
  local wide = state.widePulse                         -- (a wide pulse is the Anglerfish's shell: Pearl Lance)
  r = r * CardFx.pulse(state, x, y, r)                 -- Nacre Throat (cardfx.lua): a swallow, a wide pulse
  -- A Spine card shapes the glow (cardfx.lua): a beam ahead (Acid Jet), or a
  -- ring rolling out (Shock Coil, which then burns nothing in the circle).
  local shape = CardFx.auraShape(state)
  state.auraShape = shape
  if shape == "ring" then CardFx.ringPulse(state, x, y, r, burn) end
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if a and isSolid(a) and not a.dead and shape ~= "ring" then
      local reach = r + math.max(a.w, a.h) / 2
      local dx, dy = a.cx - x, a.cy - y
      local inside
      if shape == "beam" then inside = CardFx.inBeam(state, a, x, y, r)
      else inside = dx * dx + dy * dy <= reach * reach end
      if inside then
        a.slowT = math.max(a.slowT or 0, state.auraT + 0.05)   -- held in the glow until the next pulse
        CardFx.bait(state, a, state.auraT + 0.05)              -- Bright Bait (the Workshop): slower still
        damageAlien(state, i, burn, "aura")
        local prevPlain = state.plain
        state.plain = true                         -- (the hit's effects: secondary)
        CardFx.onHit(state, a, burn, "aura")       -- the glow is the Anglerfish's attack (cardfx.lua)
        if wide then require("fuse").lanceHit(state, a) end   -- Pearl Lance (W74)
        if not a.dead then                         -- Venomous, Acidic (the glow's at half chance)
          require("statbuffs").onHit(state, a, Game.poison, require("statbuffs").GLOW_CHANCE)
        end
        state.plain = prevPlain
      end
    end
  end
  local boss = state.boss
  if bossUp then
    local part = Boss.nearestVulnerable(boss, x, y, r)
    if part then
      hitBoss(state, part, burn * AURA.BOSS_BURN, nil, "aura")              -- (hotter on a boss: AURA)
      markPart(state, part, StatBuffs.GLOW_CHANCE, burn, "aura")           -- Venomous, Acidic (half)
    end
  end
  Game.escaStrike(state, x, y, r, burn, shape, bossUp) -- Biting Esca (the Workshop)
  CardFx.afterPulse(state, x, y, r, burn)              -- edge arcs, spores, the shove, nettles (cardfx.lua)
  state.auraPulse = (state.auraPulse or 0) + 1                  -- main.lua flashes the glow
  emit(state, "aurapulse", x, y, { radius = r })
end
Game.updateAura = updateAura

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
    L.cast = nil
    lures[k] = L
  end
  for i = #lures, n + 1, -1 do lures[i] = nil end
  if Creatures.get(state.creatureId).castLure then stepLureCast(state, dt, lures, n, px, py) end

  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local e = aliens[i]
    if isSolid(e) then
      for k = 1, n do
        local L = lures[k]
        local dx, dy = L.x - e.cx, L.y - e.cy
        local reach = LURE_HIT + math.max(e.w, e.h) / 2
        local d2 = dx * dx + dy * dy
        if L.cast then
          -- A cast lure bites once, where it lands (stepLureCast).
        elseif d2 <= reach * reach then
          if state.waveTime >= (e.lureAt or -1) then
            e.lureAt = state.waveTime + LURE_REBITE
            emit(state, "lurebite", e.cx, e.cy, { enemy = e })
            state.lureKill = true                   -- a kill now is a lure's (cardfx.lua: Lantern Bulb III)
            damageAlien(state, i, stats.lureDamage * Traits.damageMul(state))
            state.lureKill = nil
            if state.sting and not e.dead then stingFish(state, e) end
            break
          end
        end
      end
    end
  end

  for k = 1, n do
    local L = lures[k]
    local h = LURE_HIT
    if not L.cast and biteBoss(state, L.x - h, L.y - h, 2 * h, 2 * h,
        stats.lureDamage * BOSS.LURE_BITE * Traits.damageMul(state), k) then
      emit(state, "lurebite", L.x, L.y)
    end
  end

end

local dashBurst                     -- below; a dash bite on a boss bursts on contact

local function dashBite(state)
  local p = state.player
  if p.dashTimer <= 0 then return end
  local reach = state.stats.biteReach
  reach = math.max(reach, CardFx.razorReach(state))                   -- Razor Fins cuts wide (cardfx.lua)
  local box = { x = p.x - reach, y = p.y - reach, w = p.w + 2 * reach, h = p.h + 2 * reach }
  local victims = {}
  p.bitten = p.bitten or {}
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and not p.bitten[a] and overlaps(box, a) then victims[#victims + 1] = a end
  end
  local bite = state.stats.damage * BITE.DASH_DAMAGE * Traits.damageMul(state) * CardFx.beatMul(state)   -- Pounding Heart
    * require("fuse").biteMul(state)                -- (Ironjaw, a fusion)
  if #victims > 0 then CardFx.beatBit(state, playerCenter(state)) end
  -- The Eel snaps the moment its dash reaches a fish, ahead from there (the
  -- owner's pick, 2026-12-04: at the dash's end, a fish it ran through was
  -- left behind the cone); a dash that reaches none snaps at its end.
  local snapNow = #victims > 0 and state.dashBurst and not p.snapped and not p.rebound
  for _, v in ipairs(victims) do
    p.bitten[v] = true
    -- (A fish the riders' spread killed first is not bitten: W65.)
    if not v.dead then
    -- Every fish the dash touches loads a shell, killed or only wounded
    -- (the Deepshell, Pearl Gullet; the owner, 2026-11-30).
    if state.absorbs then addShell(state, v.cx, v.cy) end
    -- The bite kills it outright (W65) but a champion. The riders that mark
    -- the bitten fish mark the fish around a kill instead (kills: cardfx.lua
    -- CardFx.biteTargets).
    local kills = Game.biteKills(v)
    local tbite = TrophyFx.bite(state, v, kills)    -- the trophies' (before the riders' venom: trophyfx.lua)
    CardFx.dashBit(state, v, kills)                 -- Barbed Fins (cardfx.lua)
    local aliens = state.aliens
    for i = #aliens, 1, -1 do                       -- barbs may have killed it already
      local vbite = bite * (v.biteMul or 1) * tbite  -- (a champion: bites go through its armour)
      if aliens[i] == v and not kills and v.hp - vbite * (v.taken or 1) * Traits.hitMul(state, v) > 1e-9 then
        damageAlien(state, i, vbite)                -- a wound, not a kill
        break
      elseif aliens[i] == v then
        local worth
        if kills then
          local x, y = v.cx, v.cy
          worth = Game.biteKill(state, i, vbite * Traits.hitMul(state, v), "dash")
          CardFx.beatBurst(state, v, x, y)          -- Pounding Heart: a kill in the beat bursts (W65)
        else
          local hp0 = math.max(0, v.hp)             -- (a champion's last bite)
          credit(state, "bite", hp0)
          DmgFeed.hit(state, v, v.cx, v.cy - v.h / 2, hp0)
          worth = killAlien(state, i, "dash")
        end
        -- Explosive Bite bursts a dash bite's kill too (W74), at a plain
        -- cone's damage (cardfx2.lua X.tipBurst).
        if state.dashBurst then require("cardfx2").tipBurst(state, v, Game.snapDamage(state)) end
        local meat = gainMeat(state, worth * BITE.DASH_XP)      -- eaten whole
        emit(state, "bite", v.cx, v.cy, { type = v.type, meat = meat })
        Traits.onEat(state, meat)
        Traits.onBite(state, v)
        break
      end
    end
    end
  end
  if snapNow then
    p.snapped = true
    local gorge = state.gorgeReady
    state.gorgeReady = false
    dashBurst(state, gorge)
  end
  if p.rebound then return end                     -- bouncing off: no second bite
  local part, cx, cy, parried = biteBoss(state, box.x, box.y, box.w, box.h,
    state.stats.damage * BOSS.BITE_DAMAGE * Traits.damageMul(state) * Traits.bossBiteMul(state) * CardFx.beatMul(state)
    * require("fuse").biteMul(state), "dash")       -- (Ironjaw on a part too: W65, a fish's bite kills anyway)
  if part then
    -- The Deepshell's dash bite on a boss loads a shell, as one on a fish
    -- does (the owner's pick, 2026-12-03: a boss that fires few shots left
    -- it few to swallow; the Dread Squid took it 204 s).
    if Creatures.get(state.creatureId).absorbs then
      state.bossBites = (state.bossBites or 0) + 1
      if state.bossBites >= BOSS.SHELL_BITE_EVERY then state.bossBites = 0; addShell(state, cx, cy) end
    end
    CardFx.bossBite(state)                         -- Heart of the Eaten III (cardfx.lua)
    CardFx.beatBit(state, playerCenter(state))     -- Pounding Heart III
    local x, y = playerCenter(state)
    emit(state, "bite", x, y - p.h / 2, { type = "boss" })
    -- Rebound away from the bitten part (and a little down, away from the
    -- boss's row): the rest of the dash becomes a short bounce back out.
    local dx, dy = normalize(x - cx, y - cy)
    dx, dy = normalize(dx, dy + 0.6)
    p.dashDirX, p.dashDirY = dx, dy
    p.dashDist, p.dashTimer, p.dashGhosts, p.rebound = BOSS.REBOUND, DASH_TIME, 1, true
    p.dashLen = DASH_TIME
    -- The bounce out is untouchable REBOUND_SAFE s from the bite, in place of
    -- what was left of the dash's, not on top of it (the owner, 2026-12-02).
    p.dashSafe = math.max(p.dashSafe, BOSS.REBOUND_SAFE)
    emit(state, "rebound", x, y, { dirX = dx, dirY = dy })
    -- Only a parry gives half a dash back (the owner, 2026-12-02: a bite on
    -- any part did, which kept a creature untouchable at a boss).
    if parried then Game.dodgeRefund(state, x, y); TrophyFx.parry(state) end   -- (the Polyp Bud)
    -- The Eel snaps on contact, not where the bounce ends.
    if state.dashBurst and not p.snapped then
      p.snapped = true
      local gorge = state.gorgeReady
      state.gorgeReady = false                       -- (first: a gorge the snap primes, Nacre Throat's, stays)
      dashBurst(state, gorge)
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
  local eaten, gone = 0, {}
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) then
      local dx, dy = a.cx - x, a.cy - y
      if dx * dx + dy * dy <= r2 then
        Game.credit(state, nil, math.max(0, a.hp))     -- the Jaw devours it whole
        DmgFeed.hit(state, a, a.cx, a.cy - a.h / 2, math.max(0, a.hp))
        gone[a] = true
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
      -- The Jaw cracks a boss's armor off first (bosskit.lua Kit.crack), so
      -- its own bite goes to the core.
      if b.rig and require("bosskit").crack(b) then emit(state, "armorcrack", x, y) end
      -- (a Jaw that is the weapon takes the spit's damage: the Moray's)
      local weapon = Creatures.get(state.creatureId).jawWeapon
      local own = weapon and state.stats.damage * BOSS.JAW_MORAY or 1
      hitBoss(state, part, BOSS.JAW_DAMAGE * state.stats.jawRadius / Stats.BASE.jawRadius * Traits.damageMul(state)
        * Traits.bossBiteMul(state) * own)
      if state.boss == b then markPart(state, part, nil, nil, "jaw") end   -- Venomous, Acidic
    end
  end
  -- The fish its strike reaches but does not swallow, out to JAW_RING x its
  -- bite, take its marks: the cards' on-hit effects, Venomous, Acidic (the
  -- owner's pick, 2026-12-01: a devoured fish takes no hit, so the Moray's
  -- on-hit cards did nothing).
  local ring2 = (r * JAW_RING) ^ 2
  local prevPlain = state.plain
  state.plain = true                                 -- (secondary: they set off nothing more)
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if a and isSolid(a) and not a.dead then
      local dx, dy = a.cx - x, a.cy - y
      if dx * dx + dy * dy <= ring2 then
        local bite = state.stats.damage * JAW_RING_DAMAGE * Traits.damageMul(state)
        damageAlien(state, i, bite)
        if not a.dead and a.hp > 1e-9 then
          CardFx.onHit(state, a, bite, "jaw")
          if not a.dead then require("statbuffs").onHit(state, a, Game.poison) end
          require("cardfx2").jawMark(state, a)     -- Acid Lance (the Moray's)
        end
      end
    end
  end
  require("cardfx2").jawStrike(state, x, y)          -- Bursting Globs, Flash Bulbs (the Moray's)
  state.plain = prevPlain
  -- It swallows the shots of the fish it devoured (the owner's pick,
  -- 2026-12-02: no longer every shot in its bite).
  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    local bl = bullets[i]
    if bl.owner == "alien" and bl.shooter and gone[bl.shooter] then
      table.remove(bullets, i)
    end
  end
  -- Its stored shells ride the strike (the owner's pick, 2026-12-02: the
  -- Moray has no spit to fire them), each on from where it struck.
  if not echo and (state.shellCharges or 0) > 0 then
    local j = state.jaw
    local ax, ay = (j and j.dx) or state.aimX or 0, (j and j.dy) or state.aimY or -1
    local n = state.shellCharges
    for s = 1, n do
      local a = math.atan2(ay, ax) + (s - (n + 1) / 2) * 0.14
      fireShell(state, x, y, math.cos(a), math.sin(a))
    end
  end
  -- The meat there, its own kills' too, is pulled home (no longer eaten at
  -- the strike: the owner's pick, 2026-12-02).
  for _, k in ipairs(state.pickups) do
    local dx, dy = k.cx - x, k.cy - y
    if dx * dx + dy * dy <= r2 then k.home = k.home or JAW_MEAT_HOME end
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
  if state.bombCharge >= 1 - 1e-9 then addBombCharge(state, 0) end   -- (a full next charge: ready now)
  -- Where it is aimed (the last aim: the user, 2026-11-30), else straight up.
  local dx, dy = state.aimX or 0, state.aimY or -1
  local mouth = Clarity.mouthY(state)               -- (the grown maw: clarity.lua)
  state.jaw = { x = cx, y = mouth, oy = mouth, traveled = 0, phase = "out", t = 0, dx = dx, dy = dy }
  -- The Moray throws a Jaw a Maw, in a fan, for the one charge (the owner,
  -- 2026-12-04: "moray shoots two jaws at a time"); each strikes on its own.
  state.jawsExtra = nil
  local n = Creatures.get(state.creatureId).jawWeapon and require("body").maws(state) or 1
  if n > 1 then
    local base, list = math.atan2(dy, dx), {}
    for k = 1, n do
      local a = base + (k - (n + 1) / 2) * Game.JAW_FAN
      local j = { x = cx, y = mouth, oy = mouth, traveled = 0, phase = "out", t = 0, dx = math.cos(a), dy = math.sin(a) }
      if k == 1 then state.jaw = j else list[#list + 1] = j end
    end
    state.jawsExtra = list
  end
  Traits.onJaw(state)                          -- Cold Light
  if rescue then
    clearEnemyBullets(state, cx, cy, SHIELD_CLEAR_RADIUS)
    p.invulnerable = math.max(p.invulnerable, RESCUE_INVULN)
  end
  emit(state, "jaw", cx, mouth, { rescue = rescue or false })
end

-- The Jaw flies straight up, swallowing shots it touches, and strikes at the
-- first fish it meets or at the end of its reach; then it snaps back.
local stepJaw
local function updateJaw(state, dt)
  if state.jaw and stepJaw(state, state.jaw, dt) then state.jaw = nil end
  local extra = state.jawsExtra                    -- (the Moray's other Maws' Jaws)
  if extra then
    for i = #extra, 1, -1 do
      if stepJaw(state, extra[i], dt) then table.remove(extra, i) end
    end
    if #extra == 0 then state.jawsExtra = nil end
  end
end
-- One Jaw a tick; true once it is home.
stepJaw = function(state, j, dt)
  j.t = j.t + dt
  local speed = (state.stats.jawSpeed or JAW_SPEED) * require("cardfx2").jawSpeed(state)   -- (Acid Lance)
  if j.phase ~= "out" then
    -- (Its return is as quick as its flight: Swifter Jaw, the owner's pick,
    -- 2026-12-02; in a thick school the return had been its cap.)
    return j.t >= JAW_RETRACT * JAW_SPEED / speed
  end
  local step = speed * dt
  j.x, j.y, j.traveled = j.x + (j.dx or 0) * step, j.y + (j.dy or -1) * step, j.traveled + step
  local box = { x = j.x - JAW_W / 2, y = j.y - JAW_H / 2, w = JAW_W, h = JAW_H }
  local bullets = state.bullets
  for i = #bullets, 1, -1 do
    if bullets[i].owner == "alien" and overlaps(bullets[i], box) then table.remove(bullets, i) end
  end
  local pickups = state.pickups
  for i = #pickups, 1, -1 do
    local k = pickups[i]
    if math.abs(k.cx - j.x) <= JAW_W / 2 and math.abs(k.cy - j.y) <= JAW_H / 2 then k.home = k.home or JAW_MEAT_HOME end
  end
  local hit = false
  for _, a in ipairs(state.aliens) do
    if isSolid(a) and overlaps(box, a) then hit = true; break end
  end
  -- It strikes a boss where it meets it, not at the wall behind.
  local b, struck = state.boss, nil
  if not hit and b and b.entering <= 0 then struck = Boss.hitTest(b, box.x, box.y, box.w, box.h) end
  local W = state.world
  if hit or struck or j.traveled >= JAW_RANGE or j.y <= W.top + JAW_H / 2
     or j.x <= JAW_W / 2 or j.x >= W.w - JAW_W / 2 or j.y >= W.bottom - JAW_H / 2 then
    jawDevour(state, j.x, j.y, struck)
    j.phase, j.t = "back", 0
  end
  return false
end

-- The Tiger's bite's length and half-width (a gorge's if gorge): every
-- source multiplied, then capped (SNAP.maxReach of its base length, base
-- the stats.lua burstRadius; SNAP.maxHalf, a gorge's SNAP.gorgeMaxHalf).
-- reach, wide: a Thrashing Jaw echo's own, capped the same; stats: a
-- preview's (the stats screen's), default the run's; steady: its lasting
-- size, the overcharge's doubling (a few seconds') left out.
function Game.snapSize(state, gorge, reach, wide, stats, steady)
  stats = stats or state.stats
  local X = require("cardfx2")
  local long = SNAP.reach * (gorge and GORGE_RADIUS or 1)
  local r = reach or (stats.burstRadius * long
    * X.snapReach(state))                            -- Barbed Spines, Acid Lance III
  r = math.min(r, Stats.BASE.burstRadius * long * SNAP.maxReach)
  local half = (gorge and SNAP.gorgeHalf or SNAP.half) * X.snapWidth(state)   -- Heavy Pearls
    * (stats.snapWidth or 1)                         -- Hunter's Eye (the Workshop)
    * (wide or 1)                                    -- (a Thrashing Jaw echo's own: none since 2026-12-05)
  return r, math.min(half, gorge and SNAP.gorgeMaxHalf or SNAP.maxHalf)
end

-- A pick that would give the Tiger nothing, its bite at a cap (the owner,
-- 2026-12-05: no dead picks at the cap; Game.snapSize's lasting size, the
-- plain bite's): Longer Bite (the stat pick "burst") at its reach cap,
-- Heavy Pearls at its width cap. Not offered then (statbuffs.lua allowed;
-- pool.lua offer: drafts, the shop, rerolls). id: a stat kind or a card's.
Game.CAPPED_PICKS = { burst = "reach", heavy_pearls = "width" }

-- The Anglerfish's glow-widening picks (the owner, 2026-12-06: "We need to
-- cap the number of area upgrades that the angler gets"; their pick: at most
-- GLOW_CAP a run). Counted together, as the run has them: each Wider Glow
-- taken (statbuffs.lua glow, +10% reach) and each Maw past the first
-- (MAW_GLOW, +20%). (The plated bell graft counted too, till the grafts
-- went: W60.) The level's growth (AURA.GROW) and the Workshop's Wide Ring are not picks
-- and stay outside it. A card's tier-up widens nothing more, so counts none.
Game.GLOW_CAP = 5
function Game.glowParts(state)
  local c = state and state.creatureId and Creatures.get(state.creatureId)
  if not (c and c.aura) then return 0, 0 end
  local stacks = (state.statBuffs and state.statBuffs.glow) or 0
  local maws = require("body").maws(state) - 1
  return stacks, maws
end
function Game.glowPicks(state)
  local stacks, maws = Game.glowParts(state)
  return stacks + maws
end
-- The Maws' steps of glow the reach takes: those within the cap (a Maw put
-- back from the tray past it widens nothing; old runs keep their stacks).
function Game.mawGlowSteps(state)
  local stacks, maws = Game.glowParts(state)
  return math.max(0, math.min(maws, Game.GLOW_CAP - stacks))
end
-- Whether taking id (with variant) would widen the Anglerfish's glow: Wider
-- Glow, or a Maw card that grows a Maw past the first (one
-- that swaps into a full Maw part widens nothing; a negative one sits beside
-- the part's cards, so grows one).
function Game.glowGrows(state, id, variant)
  local c = state and state.creatureId and Creatures.get(state.creatureId)
  if not (c and c.aura) then return false end
  if id == "glow" then return true end
  local Body = require("body")
  local slot = Body.slot(id)
  if slot ~= "MAW" or Pool.held(state, id) then return false end
  if Body.grown(state, slot) < 1 then return false end   -- (the first Maw)
  return variant == "negative" or Body.replaces(state, id, variant) == nil
end
-- Whether offering id now could take the run past the cap (not offered:
-- the level picks, the drafts, the shop, rerolls, the trophy pick).
function Game.glowDead(state, id, variant)
  return Game.glowPicks(state) >= Game.GLOW_CAP and Game.glowGrows(state, id, variant)
end
function Game.deadPick(state, id)
  if Game.glowDead(state, id) then return true end    -- (the Anglerfish's glow at its cap)
  local cap = Game.CAPPED_PICKS[id]
  if not (cap and state and state.stats and state.creatureId and Creatures.get(state.creatureId).dashBurst) then
    return false
  end
  local r, half = Game.snapSize(state, false, nil, nil, nil, true)
  if cap == "reach" then return r >= Stats.BASE.burstRadius * SNAP.reach * SNAP.maxReach - 1e-9 end
  return half >= SNAP.maxHalf - 1e-9
end

-- A dash-burst creature's burst where its dash ended. A gorge burst (or a
-- rescue) is wider and harder and swallows the enemy shots inside it.
local dashBurstInner
dashBurst = function(...) return dashBurstInner(...) end
-- A plain cone's damage now (no gorge, no Rebound III): Explosive Bite's
-- burst on a dash bite's kill reads it.
function Game.snapDamage(state)
  return state.stats.damage * SNAP.damage * Traits.damageMul(state)
end

dashBurstInner = function(state, gorge, x, y, echo, ang, reach, wide)
  state.burstGorge = gorge and true or nil          -- (Thrashing Jaw III counts a gorge's kills: cardfx.lua)
  local p = state.player
  if not x then x, y = playerCenter(state) end
  -- Its aim: the dash's (as aimed, rebound or not); its echoes keep it.
  if not ang then
    if echo and state.snapAng then ang = state.snapAng
    else ang = math.atan2(p.dashAimY or -1, p.dashAimX or 0) end
  end
  if not echo then state.snapAng = ang end
  local X = require("cardfx2")
  local r, half = Game.snapSize(state, gorge, reach, wide)
  local damage = state.stats.damage * SNAP.damage * (gorge and GORGE_DAMAGE or 1) * Traits.damageMul(state)
    * X.snapMul(state, echo)                         -- Rebound III
  Traits.spent(state)
  local ux, uy, cosHalf = math.cos(ang), math.sin(ang), math.cos(half)
  -- Whether (px, py) is in the cone (anything right at the jaws is).
  local function inCone(px, py)
    local dx, dy = px - x, py - y
    local d2 = dx * dx + dy * dy
    if d2 > r * r then return false end
    if d2 <= SNAP.close * SNAP.close then return true end
    return dx * ux + dy * uy >= cosHalf * math.sqrt(d2)
  end
  local aliens = state.aliens
  -- (The fish in reach first: a hit's cards may kill others, shrinking the
  -- list, so each is then hit by identity.)
  local inside = {}
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if isSolid(a) and inCone(a.cx, a.cy) then inside[#inside + 1] = a end
  end
  local info = { x = x, y = y, ang = ang, r = r, half = half, damage = damage, gorge = gorge or false,
    echo = echo or false, inCone = inCone, hits = {}, kills = 0 }
  for _, a in ipairs(inside) do
    if not a.dead then
      for i = #aliens, 1, -1 do
        if aliens[i] == a then
          if SNAP.biteKills and Game.biteKills(a) then Game.biteKill(state, i, damage * Traits.hitMul(state, a), nil, "burst")
          else damageAlien(state, i, damage) end
          break
        end
      end
      local prevPlain = state.plain
      state.plain = true                         -- (the hit's effects: secondary)
      CardFx.onHit(state, a, damage, "burst")   -- the snap is the Eel's attack (cardfx.lua)
      if gorge then require("fuse").lanceHit(state, a) end   -- Pearl Lance: a gorge is the Tiger's shell (W74)
      if not a.dead then require("statbuffs").onHit(state, a, Game.poison) end   -- Venomous, Acidic
      state.plain = prevPlain
      if not a.dead then
        if state.sting then stingFish(state, a) end
      end
      -- It finishes a fish it leaves under a quarter of its health, an
      -- armoured elite too (2026-12-08, W74: since W65 a dash bite kills one);
      -- half, at Dissolving Spit's corrode stacks (cardfx2.lua, W74). Barbed
      -- Teeth raise the quarter for fish, to 40% at most (the Workshop, W76).
      local below, dissolving = X.snapExecute(state, a, SNAP.execute)
      if not a.dead and a.maxHp and a.hp < below * a.maxHp then
        for i = #aliens, 1, -1 do
          if aliens[i] == a then killAlien(state, i); break end
        end
        if dissolving and a.dead then X.snapDissolved(state, a) end
      end
      info.hits[#info.hits + 1] = a
      if a.dead then info.kills = info.kills + 1 end
      X.snapHit(state, a, info)                     -- the Spine's snap cards (cardfx2.lua)
    end
  end
  if state.boss then
    -- The nearest open part whose nearest edge is in the cone.
    local b, best, bestD = state.boss, nil, r * r
    for _, part in ipairs(b.list) do
      if not part.dead and not Boss.shielded(b, part) then
        local px, py, pw, ph = Boss.box(b, part)
        local nx, ny = math.max(px, math.min(x, px + pw)), math.max(py, math.min(y, py + ph))
        local d = (nx - x) ^ 2 + (ny - y) ^ 2
        if d <= bestD and inCone(nx, ny) then best, bestD = part, d end
      end
    end
    if best then
      hitBoss(state, best, damage)
      if state.boss == b then markPart(state, best, nil, damage, "burst") end   -- Venomous, Acidic
    end
  end
  if gorge then
    -- The shots inside a gorging snap are swallowed.
    local bullets, kept, wiped = state.bullets, 0, 0
    for i = 1, #bullets do
      local e = bullets[i]
      if e.owner == "alien" and inCone(e.x + e.w / 2, e.y + e.h / 2) then wiped = wiped + 1
      else kept = kept + 1; bullets[kept] = e end
    end
    for i = #bullets, kept + 1, -1 do bullets[i] = nil end
    CardFx.gorgeWiped(state, wiped, x, y)
  end
  emit(state, "dashburst", x, y, { radius = r, gorge = gorge or false, ang = ang, half = half })
  if gorge and not echo then
    local d = r * SNAP.areaAt
    Traits.onJawStrike(state, x, y, r, "gorge",
      { x = x + ux * d, y = y + uy * d, r = state.stats.burstRadius * SNAP.gorgeArea })
  end
  X.snapDone(state, info)                           -- the Spine's snap cards (cardfx2.lua)
  -- A Maw past the first snaps once more, SNAP.mawGap s apart (the owner's
  -- pick), from where the creature is then, the same way.
  if not echo and (state.snapMaws or 1) > 1 then
    Traits.queueSnaps(state, state.snapMaws - 1, SNAP.mawGap, ang, gorge)
  end
end

-- The Jaw button: launch the Jaw, or (for a gorge creature) prime the next
-- dash to gorge.
local function useJaw(state)
  if not Creatures.get(state.creatureId).jaw or state.bombCharges < 1 then return end
  if Creatures.get(state.creatureId).jaw == "gorge" then
    if state.gorgeReady then return end
    state.bombCharges = state.bombCharges - 1
    state.gorgeReady = true
    local x, y = playerCenter(state)
    emit(state, "gorge", x, y)
    Traits.onJaw(state)                        -- Cold Light
    Traits.onShellLoaded(state)                -- Coral Crown: a primed gorge is a loaded shell (W74)
  elseif not state.jaw and not state.jawsExtra then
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
  -- A boss's pattern shots (Boss.moveShot); a burst's shots join once the
  -- list is compacted.
  local ctx, spawned = state.bossCtx, nil
  local tx, ty
  if ctx then tx, ty = ctx.px, ctx.py else tx, ty = playerCenter(state) end
  local parentMove                              -- a splitting shell's pieces keep its move
  local function burst(x, y, ang, speed, pat)
    spawned = spawned or {}
    spawned[#spawned + 1] = { x, y, ang, speed, pat, parentMove }
  end
  for i = 1, nb do
    local b = bullets[i]
    local gone
    if b.mods and b.owner == "player" then
      gone = Traits.moveGlob(state, b, dt)       -- homing, weaving, bouncing, eggs
    else
      parentMove = b.move
      if b.pat and Boss.moveShot(b, dt, tx, ty, burst) then gone = true end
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
    elseif b.owner == "player" then
      CardFx.globGone(state, b)                     -- Spine Burst III's spines stick (cardfx.lua)
    end
  end
  -- Shots added during the walk (eggs hatching, spines sticking) sit past
  -- nb: move them down after the kept, or they would be left past a hole.
  local tail = nb + 1
  while bullets[tail] ~= nil do
    kept = kept + 1
    bullets[kept] = bullets[tail]
    tail = tail + 1
  end
  for i = kept + 1, tail - 1 do bullets[i] = nil end
  if spawned and ctx then
    for _, s in ipairs(spawned) do ctx.fire(s[1], s[2], s[3], s[4], s[5], s[6]) end
  end
  return globs
end

-- The spent dash charges regrow on one shared timer that every dash
-- restarts (Game.spendDash), so they all come back together.
local function regrowDashes(state, dt)
  local regen = state.dashRegen
  if #regen > 0 then
    local step = dt * Traits.tempo(state) * TrophyFx.regrowMul(state)   -- (Flaring Rhopalia: faster while flared)
    for i = #regen, 1, -1 do
      regen[i] = regen[i] - step
      if regen[i] <= 0 then
        table.remove(regen, i)
        state.dashCharges = math.min(state.stats.dashCharges, state.dashCharges + 1)
      end
    end
  end
  state.dashCooldown = Game.nextDashRegen(state)
end

-- A dash that ran to its end: its snap (the Eel's), unless it snapped on
-- reaching a fish.
local function endDash(state)
  local p = state.player
  if not p.dashEnded then return end
  p.dashEnded = false
  if state.dashBurst and not p.snapped then
    local gorge = state.gorgeReady
    state.gorgeReady = false                       -- (first: a gorge the snap primes, Nacre Throat's, stays)
    dashBurst(state, gorge)
  end
end

local function stepWorld(state, dt, input)
  state.dmgSrc = nil                            -- no item's effect is running yet (credit)
  local p = state.player
  local stats = state.stats
  state.waveTime = state.waveTime + dt
  state.run.time = state.run.time + dt
  if state.mode == "playing" and state.run.paceCur then
    local left = state.budgetLeft or 0
    PaceLog.tick(state, dt, { budgetLeft = left, boss = state.boss ~= nil, latched = state.latchSlow ~= nil,
      thin = left > 0 and Swarm.thinWater(state) })
  end

  if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
  Game.tickDashSafe(p, dt)
  if state.fireCooldown > 0 then state.fireCooldown = math.max(0, state.fireCooldown - dt) end
  regrowDashes(state, dt)
  if state.chainTimer > 0 and not CardFx.endlessChain(state) then   -- Endless Hunger: only a hit ends it
    state.chainTimer = state.chainTimer - dt
    if state.chainTimer <= 0 then state.chain, state.chainTimer = Traits.chainFloor(state), 0 end
  end
  Traits.tick(state, dt)

  -- A Dash press waits up to DASH_BUFFER for a charge, and for the running
  -- dash to be DASH_CHAIN old: then it cuts in (a press made sooner is held,
  -- not lost). The cut-short dash still ends: its burst, its mines and quills.
  if state.swallowed then
    Game.swallowedTick(state, dt, input)           -- (inside the gulper: its dashes bite; gulper.lua)
  else
  if input.dash then state.dashBuffer = DASH_BUFFER end
  if state.dashBuffer > 0 then
    local running = p.dashTimer > 0
    if state.dashCharges >= 1 and (not running or (p.dashLen or DASH_TIME) - p.dashTimer >= DASH_CHAIN - 1e-9) then
      state.dashBuffer = 0
      if running then
        if state.dashBurst and not p.rebound and not p.snapped then
          local gorge = state.gorgeReady
          state.gorgeReady = false                       -- (first: a gorge the snap primes, Nacre Throat's, stays)
          dashBurst(state, gorge)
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
  end
  if state.current and not state.swallowed then Game.stepCurrent(state, dt) end
  local creature = Creatures.get(state.creatureId)
  endDash(state)

  -- The spit fires on its own, aimed at the nearest enemy (Game.autoAim).
  -- input.aimX, aimY override the aim and input.fire = false holds it: for
  -- the tests only; the game sends neither.
  local firing = input.fire ~= false and not state.swallowed   -- (none from inside the gulper)
  local ax, ay = normalize(input.aimX or 0, input.aimY or 0)
  if ax == 0 and ay == 0 then ax, ay = Game.autoAim(state) end
  state.aimX, state.aimY = ax, ay
  if firing and state.fireCooldown <= 0 and creature.weapon == "glob" then
    local cycle = 1
    if (state.shellCharges or 0) > 0 then
      fireShell(state)                              -- a stored charge: one shell instead
    elseif Traits.fireShot(state) then
      cycle = Traits.shotCycle(state) / Stats.BASE.fireCooldown   -- a shot type's attack (shots.lua)
    else
      firePlayerVolley(state)
    end
    state.fireCooldown = stats.fireCooldown * cycle / Traits.tempo(state)
  end

  -- Formation, enemies, reinforcements.
  Swarm.updateFormation(state, dt)
  Swarm.reinforce(state, dt)
  local aliens = state.aliens
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if not tickStatus(state, a, dt) then Swarm.updateEnemy(state, a, dt) end
    if a.state == "cruise" and (a.cx < -80 or a.cx > state.world.w + 80) then
      table.remove(aliens, i)                       -- the mothership got away
      emit(state, "mothergone", a.cx, a.cy)
    elseif a.gone then
      -- Spent: a Spineburr that burst, a Riftworm gone back under. No payout.
      table.remove(aliens, i)
      if a.slot and a.slot.occupant == a then a.slot.occupant = nil end
    end
  end
  Hazards.update(state, dt)
  require("ink").update(state, dt)               -- your ink's clouds take shots and hide you (ink.lua)
  -- Venom and frenzied bites kill here, outside the loop above, so nothing is
  -- removed from the list while it is being walked.
  for i = #aliens, 1, -1 do
    local a = aliens[i]                           -- (a kill's cards may kill others: the list can shrink)
    if a and a.hp <= 1e-9 then killAlien(state, i) end
  end
  Swarm.directSwarm(state, dt)
  updateBoss(state, dt)
  dashBite(state)
  updateLures(state, dt)
  updateAura(state, dt)
  Traits.familiars(state, dt)
  Traits.shotsTick(state, dt)
  updateJaw(state, dt)

  local bullets = state.bullets
  local globs = Game.advanceShots(state, dt)
  Traits.shotPass(state)                       -- Ghostwater and Orbit Eggs erase shots
  CardFx.swallowPass(state)                    -- Nacre Throat swallows them (cardfx.lua)
  CardFx.tick(state, dt)                       -- nettles, stuck spines, rolling rings (cardfx.lua)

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
      if target and Game.shieldBlocks(target, b) then
        -- A Shieldback's shell: the glob glances off, spent (pierce or not),
        -- and chips it; enough chips crack it open (Game.SHIELD).
        b.spent, anySpent = true, true
        PaceLog.blocked(state)
        emit(state, "shieldblock", b.x + b.w / 2, b.y + b.h / 2, { face = target.face })
        target.shellChips, target.chipAt = (target.shellChips or 0) + 1, state.waveTime
        -- An elder's shell turns it back at the creature.
        if (target.form or 1) >= 3 and (state.waveTime - (target.reflectAt or -1)) >= Game.SHIELD.REFLECT
           and countAlienBullets(state) < maxAlienBullets(state) then
          target.reflectAt = state.waveTime
          local px, py = playerCenter(state)
          local n = #state.bullets
          fireAlien(state, b.x + b.w / 2, b.y + b.h / 2, px, py, PELLET_SPEED, nil, "shieldback", target)
          local nb = state.bullets[#state.bullets]
          if #state.bullets > n and nb.owner == "alien" and nb.shooter == target then
            nb.move = "reflect"
            emit(state, "shellreflect", nb.x + nb.w / 2, nb.y + nb.h / 2)
          end
        end
        if target.shellChips >= Game.shellCrack(target) then
          target.shellChips, target.shellOpen = 0, Game.SHIELD.OPEN
          emit(state, "shellcrack", target.cx, target.cy)
        end
      elseif target then
        if b.pierce and b.pierce > 0 then
          b.pierce = b.pierce - 1
          b.hits[target] = true
        else
          b.spent, anySpent = true, true
        end
        state.hitGlob = b                          -- (Brood Eye: a spore's hit is brood: cardfx.lua)
        local amount = b.damage or 1
        damageAlien(state, index, amount, b.src or (b.shell and "shell") or "spit")
        state.hitGlob = nil
        if b.inkOnHit and not target.dead then Marks.ink(state, target, b.inkOnHit) end   -- Black Tide (Ink 6), Ghostwater III
        if b.inkSplash then                                                   -- (the Ink Banner: the fish around it too)
          require("cardfx2").near(state, target.cx, target.cy, b.inkSplash, function(o) Marks.ink(state, o, b.inkOnHit) end, target)
        end
        -- (A plain glob's hit sets off nothing; a spit's effects resolve
        -- plain: their splashes and arcs set off nothing more.)
        if not b.plain then
          local prevPlain = state.plain
          state.plain = true
          if state.sting and not target.dead then stingFish(state, target) end
          Traits.onHit(state, target)                -- Corrosive Maw
          CardFx.onHit(state, target, b.damage or 1, "attack", b)   -- the new cards' marks (cardfx.lua)
          if skewer and not b.spore then splashAcid(state, target, (b.damage or 1) / (b.volley or 1)) end   -- area: not the volley's x (a spore's is the brood's)
          state.plain = prevPlain
        end
      elseif state.boss then
        local part = Boss.hitTest(state.boss, b.x, b.y, b.w, b.h)
        if part and not (b.hits and b.hits[part]) then
          if b.pierce and b.pierce > 0 then
            b.pierce = b.pierce - 1
            b.hits[part] = true
          else
            b.spent, anySpent = true, true
          end
          local hurt = (b.damage or 1)
            * ((b.shell and Creatures.get(state.creatureId).absorbs) and BOSS.SHELL_DEEPSHELL or 1)   -- (the Deepshell's own)
          state.hitGlob = b                          -- (Brood Eye: a spore's hit is brood: cardfx.lua)
          local r = hitBoss(state, part, hurt, nil,
            b.src or (b.shell and "shell") or "spit")
          state.hitGlob = nil
          -- A beaten boss clears the enemy shots, shrinking this list
          -- mid-walk: stop here (the fight is over).
          if not state.boss then break end
          if b.sporeSac then CardFx.sacBurst(state, b, b.x + b.w / 2, b.y + b.h / 2) end   -- Spore Sacs
          if state.sting and r == "hit" and not b.plain then stingPart(state, part) end
          if r == "hit" and not b.plain then
            state.hitGlob = b
            markPart(state, part, nil, b.damage or 1, "attack", b)           -- Venomous, Acidic
            state.hitGlob = nil
          end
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
      Game.dismissFish(state)                        -- a mothership leaves too
      state.jaw, state.jawsExtra = nil, nil
      state.mode = "waveclear"
      CardFx.onClear(state)                        -- (Nacre Bulwark)
      PaceLog.endWave(state, "cleared")
      state.waveTimer = WAVE_DELAY
      state.run.wavesCleared = state.wave
      clearEnemyBullets(state)
      emit(state, "wave", state.world.w / 2, state.world.h / 2 - 40)
      return
    end
  end

  if p.dashTimer > 0 then
    CardFx.slip(state)                              -- Slip Skin: a dash through a shot (cardfx.lua)
    TrophyFx.dashPass(state)                        -- the trophies' slip and swallow (trophyfx.lua)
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
        Traits.onSwallow(state)                     -- Return to Sender (Shell rank 6)
        TrophyFx.onSwallow(state)                   -- (a slip; the Distending Stomach)
      end
    end
  end

  -- What can hurt, catch or cling to the creature reads its hurt box, grown
  -- at each molt (clarity.lua; the owner, 2026-12-05), and so does a close
  -- dodge: it counts the strikes that would have hit. The dash's slip and the
  -- Deepshell's swallow, above, keep the base box, p.
  local hurt = Clarity.hurtBox(state)
  if state.mode == "playing" and not state.swallowed then Game.grazePass(state, hurt) end   -- (close calls pay: W56)

  -- A close dodge: a dash through a rigged boss's strike as it lands opens
  -- its core (boss.lua closeDodge; the owner, 2026-12-01) and gives back
  -- half a dash (2026-12-02).
  local hunter = state.boss
  if p.dashTimer > 0 and hunter and hunter.rig and hunter.entering <= 0 then
    local hit, what = Boss.hurts(hunter, hurt.x, hurt.y, hurt.w, hurt.h)
    if hit and Boss.closeDodge(hunter, what) then
      emit(state, "closedodge", p.x + p.w / 2, p.y + p.h / 2, { boss = hunter })
      Game.dodgeRefund(state, p.x + p.w / 2, p.y + p.h / 2)
    end
  end

  if p.invulnerable > 0 or p.dashSafe > 0 then
    -- (The run's log: the shots and fish that touched it while it was
    -- untouchable, each once.)
    if state.run and state.run.hits then
      local key = (p.dashSafe > 0) and "untouchable: dashing" or "untouchable: after a hit"
      for _, b in ipairs(bullets) do
        if b.owner == "alien" and not b.passLogged and overlaps(b, hurt) then
          b.passLogged = true
          logHit(state, key, { kind = (b.from == "boss") and "boss" or "shot", who = (b.from == "boss") and b.bossKind or b.from })
        end
      end
      for _, a in ipairs(aliens) do
        if not a.passLogged and isSolid(a) and overlaps(a, hurt) then
          a.passLogged = true
          logHit(state, key, { kind = "ram", who = a.type })
        end
      end
    end
    return
  end

  -- Touching a boss (once it has arrived) costs a shield.
  local boss = state.boss
  if boss and boss.entering <= 0 then
    local hit, what = Boss.hurts(boss, hurt.x, hurt.y, hurt.w, hurt.h)
    if hit then
      hurtPlayer(state, { kind = "boss", who = boss.kind, move = what or (boss.lunge and boss.lunge.kind) or "touch" })   -- (its strike: health.lua)
      return
    end
  end

  -- A Latcher touching it clings instead (attackers.lua Attackers.LATCH).
  for i = #aliens, 1, -1 do
    local a = aliens[i]
    if a.type == "latcher" and a.state ~= "latched" and isSolid(a) and overlaps(a, hurt) then
      local x, y = playerCenter(state)
      a.state, a.latchT, a.latchA = "latched", 0, math.atan2(a.cy - y, a.cx - x)
      a.vx, a.vy = 0, 0
      emit(state, "latch", a.cx, a.cy)
    end
  end

  -- Ramming: an enemy touching the ship dies and costs a shield.
  for i = #aliens, 1, -1 do
    if isSolid(aliens[i]) and overlaps(aliens[i], hurt) and aliens[i].champion then
      -- A champion (champions.lua): touching it costs a layer, as a boss's
      -- body does; it does not die of it.
      hurtPlayer(state, { kind = "ram", who = aliens[i].type, champ = aliens[i].champion,
        move = require("champions").strike(aliens[i]) })   -- (its lunge or ring hits harder: health.lua)
      return
    end
    -- (A Latcher clings instead: above.)
    if aliens[i].type ~= "latcher" and isSolid(aliens[i]) and overlaps(aliens[i], hurt) then
      local who = aliens[i].type
      local spared = CardFx.thornback(state, aliens[i])   -- Thornback (the Crest): it dies, you don't crack
      killAlien(state, i)
      if spared then logHit(state, "Thornback", { kind = "ram", who = who }) end
      if not spared then hurtPlayer(state, { kind = "ram", who = who }) end
      return
    end
  end

  -- Enemy shots vs the player.
  for i = #bullets, 1, -1 do
    local b = bullets[i]
    if b.owner == "alien" and overlaps(b, hurt) then
      table.remove(bullets, i)
      if b.from == "boss" then
        hurtPlayer(state, { kind = "boss", who = b.bossKind, move = b.move, shot = true })
      else
        hurtPlayer(state, { kind = "shot", who = b.from, move = b.move or b.kind, champ = b.champ })   -- (a champion's: champions.lua)
      end
      return
    end
  end
end

-- ---------------------------------------------------------------------------
-- Run loop: growth, draft, trophies, next wave
-- ---------------------------------------------------------------------------
-- What the run summary reports.
local function newRun()
  -- reached: the deepest wave begun. closed (set at Game:start, Game:setGates):
  -- the systems this run goes without, or nil for none (milestones.lua).
  return { kills = 0, bites = 0, time = 0, bestChain = 0, wavesCleared = 0, reached = 1,
           picks = {}, upgrades = {}, variants = {}, result = nil,
           seen = {},                          -- the cards offered (the Collection's discovery: save.lua)
           hits = { counts = {}, causes = {} } }   -- what reached the creature and what stopped it (logHit)
end

-- Note a feat the profile keeps (save.lua Save.FEATS: a champion eaten, a
-- fusion made, a boss beaten untouched; the achievements ask after them).
function Game.feat(state, key, id)
  local run = state.run
  if not run then return end
  run[key] = run[key] or {}                   -- (a run saved before feats were kept)
  run[key][id] = true
end

-- The run's stat modifiers: the creature's, the Workshop's, the cards' and
-- the stat buffs'.
function Game.upgradeMods(state)
  local mods = {}
  for _, m in ipairs(Creatures.get(state.creatureId).mods) do mods[#mods + 1] = m end
  local levels, prestige = Game.workshopOf(state)
  for _, m in ipairs(Workshop.mods(levels, prestige, state.creatureId)) do mods[#mods + 1] = m end
  for _, m in ipairs(Traits.mods(state)) do mods[#mods + 1] = m end
  for _, m in ipairs(require("statbuffs").mods(state)) do mods[#mods + 1] = m end   -- stat buffs
  for _, m in ipairs(CardFx.mods(state)) do mods[#mods + 1] = m end   -- the new cards (cardfx.lua)
  for _, m in ipairs(TrophyFx.mods(state)) do mods[#mods + 1] = m end   -- the trophies (trophyfx.lua: the Cranial Plate)
  for _, m in ipairs(Cards.variantMods(state)) do mods[#mods + 1] = m end   -- the variants' buffs (cards.lua)
  return mods
end
function Game.deriveStats(mods, state)
  local s = Stats.derive(Stats.BASE, mods)
  s.damage = s.damage * (1 + s.damageBonus)          -- the items' general bonuses, added (the damage law)
  s.dashCooldown = math.max(DASH_COOLDOWN_FLOOR, s.dashCooldown)
  -- A creature whose weapon is the Jaw (the Moray, the owner, 2026-12-01):
  -- the spit's rate regrows the Jaw sooner and its speed flies it faster
  -- (its damage: jawDevour).
  s.jawSpeed = JAW_SPEED
  local c = state and state.creatureId and Creatures.get(state.creatureId)
  if c and c.jawWeapon then
    s.jawRegen = s.jawRegen * s.fireCooldown / Stats.BASE.fireCooldown
    s.jawSpeed = JAW_SPEED * s.bulletSpeed / Stats.BASE.bulletSpeed
  end
  -- The Anglerfish (its glow is its weapon; the owner, 2026-12-02: "Attack
  -- speed stat upgrades should upgrade the ticks"): the spit's rate quickens
  -- its pulse.
  if c and c.aura then
    s.lureSpin = s.lureSpin * Stats.BASE.fireCooldown / s.fireCooldown
  end
  return s
end

-- The stats one more stack of a stat buff would bring (the stat pick shows
-- them; the owner, 2026-12-01: "we should see how much they're buffing the
-- creatures stats by"). The run is left as it was.
function Game.statsWithBuff(state, kind)
  local buffs, more = state.statBuffs, {}
  for k, n in pairs(buffs or {}) do more[k] = n end
  more[kind] = (more[kind] or 0) + 1
  state.statBuffs = more
  local mods = Game.upgradeMods(state)
  state.statBuffs = buffs
  return Game.deriveStats(mods, state)
end

-- The run's creature as it started: no cards, stat buffs, ranks or trophies
-- (the shop's stat rows show what differs from it: inspect.lua statRows). A
-- copy; the run is left as it is.
function Game.bareState(state)
  local b = {}
  for k, v in pairs(state) do b[k] = v end
  setmetatable(b, getmetatable(state))
  b.items, b.upgrades, b.tiers, b.variants, b.statBuffs, b.ranks = {}, {}, {}, {}, {}, {}
  b.trophies, b.fusions, b.duos = nil, nil, nil
  b.stats = Game.deriveStats(Game.upgradeMods(b), b)
  return b
end

-- Rebuild stats and the shot pattern from the mutation stacks and trophies.
-- New chitin layers (Chitinous Layer, Molt Husk) and dash charges (Second
-- Stomach) arrive filled.
local function applyUpgrades(state)
  local before = state.stats
  local creatureDef = Creatures.get(state.creatureId)
  require("fuse").refresh(state)                    -- (a fusion whose card went is broken)
  -- A pair whose two cards are both at III fuses now (the owner, 2026-12-04:
  -- it was at the molt), announced with its fanfare (main.lua).
  for _, f in ipairs(require("fuse").check(state)) do
    Game.feat(state, "fused", f.duo)
    local x, y = playerCenter(state)
    emit(state, "fusion", x, y, { duo = f.duo, slot = f.slot, a = f.a, b = f.b })
    PaceLog.choice(state, "fusion", "fuse", { id = f.duo, note = f.a .. "+" .. f.b })
  end
  -- Family ranks (traits.lua; the item overhaul) first: some change stats.
  for _, r in ipairs(Traits.refreshRanks(state)) do
    local x, y = playerCenter(state)
    emit(state, "rank", x, y, r)
  end
  -- The creature's mechanics, plus what the cards grant (traits.lua).
  state.sting = Traits.sting(state, creatureDef.sting)
  state.absorbs = Traits.absorbs(state, creatureDef.absorbs)
  state.dashBurst = Traits.dashBurst(state, creatureDef.dashBurst)
  state.volleyMul = creatureDef.volley or 1
  local mods = Game.upgradeMods(state)
  state.modifiers = mods
  state.stats = Game.deriveStats(mods, state)
  state.weapon = CardFx.baseWeapon()
  CardFx.weapon(state, state.weapon)              -- a glob a Maw (cardfx.lua)
  -- (The Anglerfish's glow grows a step a Maw past the first instead, the
  -- owner's pick, 2026-12-04: +20% reach a Maw, its own glow only; counted
  -- as the reach is taken, Game.mawGlowSteps, within Game.GLOW_CAP.)
  state.jawMaws = creatureDef.jawWeapon and require("body").maws(state) or nil   -- (the Moray's kills a charge)
  state.snapMaws = creatureDef.dashBurst and require("body").maws(state) or nil   -- (the Eel's snaps a dash)
  local s = state.stats
  -- New chitin and health arrive filled; what is given up with a card (the
  -- tray, a sale, a swap) leaves filled, so what is broken or hurt stays so
  -- and a card moved out and back mends nothing (health.lua Health.refit).
  if before and state.chitin then Health.refit(state, before) end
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

-- A lasting change (a level's stat, a boss's trophy): chitin it adds arrives
-- grown, as any does since W52 (applyUpgrades).
local function applyLasting(state)
  applyUpgrades(state)
end

-- Whether the run under way has system (milestones.lua: a new profile meets
-- them in steps; a run keeps what it started with).
function Game.opened(state, system) return require("milestones").runHas(state, system) end
Game.PLAIN_WAVES = 2                       -- (the shops after these waves deal the plain pool, until "fullpool" opens)

-- A pick's offers (kind "item" for a level, "boss" after a boss falls).
-- n: how many (default the pick's card count; a banish draws one).
local function offersFor(state, kind, avoid, n)
  local c = Creatures.get(state.creatureId)
  if kind == "trophy" then                           -- (the boss's trophies: trophies.lua; every one offered is seen)
    local out = require("trophies").offers(state, state.trophyFrom, state.draftRng)
    local seen = state.run.seen or {}
    state.run.seen = seen
    for _, id in ipairs(out) do seen[id] = true end
    return out
  end
  if kind == "stat" then
    -- A level's stat upgrade pick (statbuffs.lua): distinct kinds.
    local SB = require("statbuffs")
    local out, seen = {}, {}
    for _, a in ipairs(avoid or {}) do seen[a] = true end
    local want = n or math.min(MAX_CARDS, DRAFT_CARDS + state.extraCards)
    local prov = Traits.provides(state, c.provides, c.dashBurst)
    for _ = 1, 40 do
      if #out >= want then break end
      local k = SB.roll(state.draftRng, state, prov, c.aura, Waves.sector(state.wave))
      if k and not seen[k] then seen[k] = true; out[#out + 1] = k end
    end
    -- Too few kinds left for a reroll to show only new ones (a creature with
    -- no family's pick open has few, and the Third Eye shows four): the rest
    -- from those it replaced, so a pick keeps its count.
    local function fill(list, anyFamily)
      for _, a in ipairs(list) do
        if #out >= want then break end
        local taken = false
        for _, k in ipairs(out) do if k == a then taken = true end end
        if not taken and SB.allowed(state, a, prov, c.aura, Waves.sector(state.wave), anyFamily) then out[#out + 1] = a end
      end
    end
    fill(avoid or {})
    fill(SB.ORDER)                                     -- (any open kind the draws missed)
    -- Still short (a late run: the Tiger with Longer Bite and Hungrier at
    -- their caps and this depth's Thicker Shell taken has two kinds): the
    -- families' picks, their cards grown or not (W77).
    fill(SB.ORDER, true)
    return out
  end
  local count = math.min(MAX_CARDS, ((kind == "molt") and MOLT_CARDS or DRAFT_CARDS) + state.extraCards)
  local out = Pool.offer(state.draftRng, state, n or count, {
    avoid = avoid, boss = (kind == "boss"), passed = state.passed, banished = state.banished,
    -- (after a trophy: the keystone pick; its rerolls and banishes too, the
    -- owner's pick, 2026-12-05: they had dealt ordinary spoils)
    keystoneOnly = (kind == "boss") and (state.keystoneSpoils or (state.shop and state.shop.spoils and state.shop.keystones)) or nil,
    build = (kind == "molt"),                        -- a card from the build (at normal odds since 2026-11-30)
    provides = Traits.provides(state, c.provides, c.dashBurst), held = Traits.familyCounts(state),
    natives = require("families").NATIVE[state.creatureId],
    water = state.water,                             -- (the water's families: Currents)
    -- The pity rule: after PITY_AFTER level picks with no rare or better,
    -- the Wild card is one (the item overhaul, section 6).
    pity = (kind == "item" or kind == "shop") and (state.pityCount or 0) >= Pool.PITY_AFTER,
    locked = state.lockedItems,
    -- A new profile's first shops, after waves 1 and 2, deal plain cards
    -- (pool.lua; milestones.lua fullpool).
    plain = (kind == "shop" and state.wave <= Game.PLAIN_WAVES and not Game.opened(state, "fullpool")) or nil,
    emptyBias = (kind == "shop") and Pool.EMPTY_BIAS or nil,   -- (empty body parts, a little likelier)
    -- The body (body.lua): a run's first picks are slot cards, and the molt's
    -- shop opens with cards for the parts it just grew (shop.lua Shop.open).
    slotOnly = (kind == "item" or (kind == "shop" and not state.shopSlots)) and #state.run.picks < require("body").FIRST_PICKS,
    slot = ((kind == "molt") and require("body").MOLT_OPENS[state.run.bosses or 0])
      or ((kind == "shop") and state.shop and state.shop.newParts) or nil,   -- the slots just opened
    -- Until the run's first item is taken, its offers hold one the creature
    -- builds on (the Tiger: a card shaping its bite).
    guarantee = (c.firstPick and kind ~= "boss" and #state.run.picks == 0 and (not n or n > 1)) and c.firstPick or nil,
  })
  -- Every card offered is seen (the Collection's discovery: save.lua).
  local seen = state.run.seen or {}
  state.run.seen = seen
  for _, id in ipairs(out) do seen[id] = true end
  return out
end

-- The offers not taken were passed over: each weighs half as much next time.
local function markPassed(state, offers, taken)
  for _, id in ipairs(offers or {}) do
    if id ~= taken then state.passed[id] = (state.passed[id] or 0) + 1 end
  end
end

-- An offer's variant, or nil. The draw is made either way (so a seed's picks
-- run the same), and kept only once variants are open (milestones.lua).
function Game.rollVariant(state, id)
  local v = Pool.rollVariant(state.draftRng)
  -- (A negative card sits beside a full part's cards: a negative Maw would
  -- grow a Maw, so none past the Anglerfish's glow cap: Game.GLOW_CAP.)
  if v == "negative" and id and Game.glowDead(state, id, v) then v = nil end
  return Game.opened(state, "variants") and v or nil
end

-- Each offer's variant and tier (pool.lua rollVariant, rollTier), from the
-- draft's rng.
local function dressOffers(state, d)
  d.variants, d.tiers = {}, {}
  for i, id in ipairs(d.offers) do
    d.variants[i] = Game.rollVariant(state, id)
    -- The Deep Dark's gift (state.tierUp): the next item arrives higher.
    -- (A foil card arrives a tier up: its job in the body.)
    d.tiers[i] = math.min(Pool.MAX_TIER, Pool.rollTier(state.draftRng, id) + (state.tierUp or 0))
  end
end
Game.dressOffers = dressOffers

local function openDraft(state, kind)
  state.mode = "draft"
  state.draft = { kind = kind, offers = offersFor(state, kind) }
  if kind == "stat" or kind == "trophy" then         -- a stat pick (a trophy's too): no variants, no tiers
    state.draft.variants, state.draft.tiers = {}, {}
    local x, y = playerCenter(state)
    emit(state, "statpick", x, y)
    return
  end
  if kind == "item" then                             -- the pity count (Pool.PITY_AFTER)
    local rare = false
    for _, id in ipairs(state.draft.offers) do
      if Pool.rarity(id) ~= "common" then rare = true end
    end
    state.pityCount = rare and 0 or ((state.pityCount or 0) + 1)
  end
  dressOffers(state, state.draft)
  if kind == "molt" then emit(state, "moltpick", state.world.w / 2, state.world.h / 2) end
end

local function beginNextWave(state)
  local p = state.player
  state.draft = nil
  state.shopDone = false
  state.wave = state.wave + 1
  state.run.reached = math.max(state.run.reached or 0, state.wave)
  state.bullets = {}
  state.dashBuffer = 0
  p.dashEnded = false
  p.invulnerable = math.max(p.invulnerable, 0.6)
  Hazards.reset(state)
  if Game.onCheckpoint then Game.onCheckpoint(state, "wave") end   -- (the run saved: runsave.lua)
  Swarm.spawnWave(state)
  Traits.onWaveStart(state)
  state.mode = "playing"
end

-- The run saved mid-way (runsave.lua; the owner's decision for 1.0): main.lua
-- sets Game.onCheckpoint(state, kind), called at the start of every wave
-- ("wave", just before its fish) and every boss fight ("boss"); a state
-- restored from one goes on from there with Game.resumeCheckpoint, as the
-- game it was taken from did.
-- A run saved before the trophies (W60; the owner's pick, 2026-12-07: "the
-- graft goes, and one trophy pick opens per boss beaten"): its graft and the
-- graft's own state are dropped (the bell's chitin comes back as the stats
-- are rebuilt from the mods), and a trophy pick is owed for each boss it beat,
-- oldest first (the k-th boss: Boss.ORDER's, round again in endless).
-- Returns the owed boss kinds, or nil for a run that needs nothing.
function Game.convertGrafts(state)
  local run = state.run or {}
  if state.trophies ~= nil or not (state.graft or run.grafts or (run.bosses or 0) > 0) then return nil end
  state.graft, state.bell, state.lantern = nil, nil, nil
  state.graftThisBoss, state.graftPickDue = nil, nil
  state.graftDash, state.graftEchoes, state.jawLure = nil, nil, nil
  run.grafts = nil
  if state.lastMolt then state.lastMolt.graft = nil end
  state.trophies = {}
  local owed = {}
  for k = 1, run.bosses or 0 do owed[#owed + 1] = Boss.ORDER[(k - 1) % #Boss.ORDER + 1] end
  return owed
end

local continuePicks                                 -- (below: the picks after a wave)

-- The saved wave (or fight) begins.
local function resumePlay(state, kind)
  if kind == "boss" then
    startBoss(state)
  else
    Swarm.spawnWave(state)
    Traits.onWaveStart(state)
    state.mode = "playing"
  end
end

function Game.resumeCheckpoint(state, kind)
  -- The build is worked out afresh, so a run saved by a build that counted
  -- its gems another way (attunement, cut 2026-12-05) comes back counted from
  -- its cards; a rank lost takes what it held with it.
  -- (A run saved before W52's health: its chitin layers become health,
  -- health.lua Health.migrate.)
  Health.migrate(state)
  local owed = Game.convertGrafts(state)            -- (a run saved with a graft: W60)
  local shells = state.stats.shellMax
  -- (A resumed run keeps the health and chitin it was saved with, no more
  -- than the stats now give: a run saved before W70 had 100 health.)
  local hp, chitin, hpDebt, chitinDebt = state.hp, state.chitin, state.hpDebt, state.chitinDebt
  applyUpgrades(state)
  state.hp, state.chitin, state.hpDebt, state.chitinDebt = hp, chitin, hpDebt, chitinDebt
  Health.finishMigrate(state)
  state.chitin = math.min(state.chitin or 0, state.stats.chitinMax)
  state.hp = math.min(state.hp or state.stats.hpMax, state.stats.hpMax)
  if (state.stats.shellMax or 0) < (shells or 0) then state.shellCharges = math.min(state.shellCharges or 0, state.stats.shellMax) end
  TrophyFx.reset(state)
  if owed and #owed > 0 then
    -- Its owed trophy picks first, then the wave (continuePicks).
    state.trophyPicks, state.resumeAfterPicks, state.draft = owed, kind, nil
    continuePicks(state)
    return
  end
  resumePlay(state, kind)
end

-- After a wave (or a pick): spend the next banked level, then the trophy if
-- one is due, then start the next wave.
continuePicks = function(state)
  -- The Den (the systems synthesis, 2026-12-02, the owner's pick): a level's
  -- pick opened from the shop goes back to it when the levels are spent (or
  -- on to the leave that asked for them).
  if state.draft and state.draft.fromShop then
    if state.levelsBanked > 0 then
      openDraft(state, "stat")
      state.draft.fromShop = true
      return
    end
    state.draft = nil
    state.mode = "shop"
    if state.growthLeave then
      state.shopLeaveNext, state.growthLeave = state.growthLeave, nil   -- (main.lua swims out; the bot leaves again)
    end
    return
  end
  -- A level is a stat upgrade (the owner, 2026-11-30); cards come from the
  -- shop. Every level banked is picked here, in a row, before anything else
  -- (the owner, 2026-12-04: "I'd prefer to get all of them done at once";
  -- their pick: all before the shop; they had waited in the Den, the shop's
  -- GROW, but before a boss came first, and the boss's levels waited for the
  -- next shop). The Den's GROW stays for a level banked in the shop itself.
  if state.levelsBanked > 0 then
    openDraft(state, "stat")
  elseif state.trophyPicks and #state.trophyPicks > 0 then
    -- A boss's trophies (trophies.lua): three offered, one taken; the
    -- oldest boss's first (a resumed run's owed picks: resumeCheckpoint).
    -- Nothing left to offer: the pick is skipped.
    state.trophyFrom = table.remove(state.trophyPicks, 1)
    openDraft(state, "trophy")
    if #state.draft.offers == 0 then
      state.draft = nil
      return continuePicks(state)
    end
  elseif state.resumeAfterPicks then
    -- A resumed run's owed picks are spent (Game.resumeCheckpoint): its wave begins.
    local kind = state.resumeAfterPicks
    state.resumeAfterPicks, state.draft = nil, nil
    resumePlay(state, kind)
  elseif state.bossPickDue then
    state.bossPickDue = false
    -- Its spoils, in the shop's layout (shop.lua; the owner's pick,
    -- 2026-12-01: it was the old centred draft).
    require("shop").openSpoils(state)
  elseif state.descentDue then
    -- The descent (descent.lua): sinking to the next depth, the creature
    -- stops at one of three things; what it gives is spent in the molt's shop.
    state.descentDue = false
    state.mode = "descent"
    state.descentOffer = require("descent").offer(state, state.draftRng)
    emit(state, "descentoffer", state.world.w / 2, state.world.h / 2)
  elseif state.moltPickDue then
    -- The molt: the shop that follows offers cards for the parts it grew.
    state.moltPickDue = false
    state.shopSlots = require("body").MOLT_OPENS[state.run.bosses or 0]
    -- What this molt did, for its moment in the shop (main.lua SH.drawMolt):
    -- the trophy taken at its boss, the parts grown. (Fusions no longer wait
    -- for it: a pair fuses once both are at III, fuse.lua.)
    state.lastMolt = { trophy = state.trophyThisBoss, parts = state.shopSlots, wave = state.wave }
    state.trophyThisBoss = nil
    continuePicks(state)
  elseif state.spoilsPickDue then
    state.spoilsPickDue = false
    -- The Blood Tide's spoils: a free upgrade of a card grown (the user,
    -- 2026-11-30; was a rare pick), kept for the shop (the owner's pick,
    -- 2026-12-01; it was a screen of its own): an upgrade there costs
    -- nothing while one is kept (shop.lua Shop.upgrade).
    state.freeUpgrades = (state.freeUpgrades or 0) + 1
    local x, y = playerCenter(state)
    emit(state, "freeupgrade", x, y, { n = state.freeUpgrades })
    continuePicks(state)
  elseif state.bossAfterPicks then
    state.bossAfterPicks = false                    -- the picks are spent: now the boss
    startBoss(state)
  elseif not state.shopDone and not state.noShop then
    -- The shop, after every wave (shop.lua; after the boss when there is
    -- one), before the next tide.
    require("shop").open(state)
  else
    -- The tide for the next wave (tides.lua): Calm Waters or a riskier one.
    -- From the draft's rng, so the swarm's stream is untouched.
    state.mode = "tide"
    state.tideOffer = state.pendingTides or require("tides").offer(state.draftRng)   -- (the shop's, when it rolled them)
    -- Before a themed wave each water is a route with its theme (waves.lua),
    -- once the routes are open: until then the wave keeps the theme drawn.
    state.tideRoutes = Game.opened(state, "routes") and (state.pendingRoutes or Waves.routes(state.run, state.wave + 1)) or nil
    state.pendingTides, state.pendingRoutes = nil, nil
    emit(state, "tideoffer", state.world.w / 2, state.world.h / 2)
  end
end

-- Stop at descent event i (descent.lua), then on to the molt's shop.
function Game:chooseDescent(i)
  local state = self
  if state.mode ~= "descent" then return false end
  local id = state.descentOffer and state.descentOffer[i]
  if not id then return false end
  PaceLog.pickOne(state, "descent", state.descentOffer, i)
  require("descent").apply(state, id)
  state.descentOffer = nil
  local x, y = playerCenter(state)
  emit(state, "descent", x, y, { id = id })
  continuePicks(state)
  return true
end

-- Choose the next wave's tide (index into state.tideOffer) and begin it.
function Game:chooseTide(i)
  local state = self
  if state.mode ~= "tide" then return false end
  local id = state.tideOffer and state.tideOffer[i]
  if not id then return false end
  PaceLog.pickOne(state, "tide", state.tideOffer, i, state.tideRoutes)
  Game.setTide(state, id)
  local R = state.tideRules
  state.rerolls = state.rerolls + R.rerolls
  -- Each tide's reward (tides.lua): Calm mends the chitin and heals (or pays
  -- Pearls when both are full),
  -- Riptide banishes, Blood a rare pick after the wave, Deep Dark a tier.
  -- Until banish opens, a pick reroll in each banish's place (the owner's
  -- pick, 2026-12-05).
  if Game.opened(state, "banish") then state.banishes = (state.banishes or 0) + R.banishes
  else state.rerolls = state.rerolls + R.banishes end
  if R.mend then
    local x, y = playerCenter(state)
    if Health.wounded(state) or not Health.whole(state) then
      Game.restore(state, math.huge, Health.of(state, Health.HEAL), x, y)
    else
      state.run.bonusPearls = (state.run.bonusPearls or 0) + SKIP_PEARLS
      emit(state, "skippearls", x, y, { pearls = SKIP_PEARLS })
    end
  end
  if R.spoils then state.spoilsPickDue = true end
  state.tierUp = (state.tierUp or 0) + R.tierUp
  -- The route's theme for the wave it leads to (waves.lua).
  local route = state.tideRoutes and state.tideRoutes[i]
  if route then Waves.takeRoute(state.run, state.wave + 1, route) end
  state.tideOffer, state.tideRoutes = nil, nil
  emit(state, "tide", state.world.w / 2, state.world.h / 2, { tide = id, theme = route })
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
-- What each attack's hits credit (the damage screen; withSrc above).
splashAcid = withSrc("pierce", splashAcid)            -- Skewer
stepLureCast = withSrc("lures", stepLureCast)
updateLures = withSrc("lures", updateLures)
dashBite = withSrc("bite", dashBite)
jawDevour = withSrc("jaw", jawDevour)
updateJaw = withSrc("jaw", updateJaw)
dashBurstInner = withSrc("burst", dashBurstInner)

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
    weapon = CardFx.baseWeapon(),
    run = newRun(),
    draft = nil,               -- { kind = "item"|"boss", offers = {ids} } while drafting
    rerolls = REROLLS_PER_RUN, -- reroll charges left this run
    banishes = BANISHES_PER_RUN, -- banishes left this run (Game:draftBanish)
    banished = {},             -- { [id] = true }: banished from this run's pool
    meat = 0,                  -- meat eaten this run
    meatCarry = 0,             -- fractional meat owed by meatMult
    xp = 0,                    -- meat toward the next level
    level = 1,
    levelsBanked = 0,          -- levels gained this wave, spent at its end
    trophyDue = false,         -- a trophy pick follows this wave's levels
    hp = stats.hpMax,          -- health (health.lua)
    chitin = stats.chitinMax,  -- chitin: the shell bar over it, soaking a hit first
    spare = 0,                 -- spare layers over the chitin, each taking a hit whole
    bombCharge = 0,            -- 0..1 progress toward the next Jaw charge
    bombCharges = 0,           -- Jaw charges held (up to stats.bombMax)
    lures = {},                -- the Anglerfish's lures: { x, y } (for drawing)
    lureAngle = 0,
    lureCast = nil, lureCastTimer = 0,   -- the Anglerfish's cast lure (stepLureCast)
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
  Swarm.spawnWave(state, true)
  return state
end

-- seed (optional) overrides the session's next run seed.
-- Endless (the user's next steps, 2026-11-29): from a win's summary the run
-- dives deeper, everything held, past wave LAST_WAVE until it dies. The win
-- stays banked; the deeper waves are their own record (Save.recordEndless).
function Game:diveDeeper()
  if self.mode ~= "victory" or self.endless then return false end
  self.endless = true
  -- (The dive is this run's depth still: the picker may have set the next
  -- run's on the victory screen, ui_title.lua ui.followOpened.)
  self.threat = self.run.threat or self.threat
  self.run.endlessFrom = self.wave
  continuePicks(self)                    -- any banked levels, the last boss's trophy pick, then wave 13
  return true
end

function Game:start(seed)
  self.endless = false
  local state = self
  Traits.reset(state)
  -- The last run's own state goes too, before the ranks and stats are rebuilt
  -- below: HUNT AGAIN restarts this game, not a new one (the owner's report,
  -- 2026-12-03: a restarted run kept its graft, the graft's family lit with
  -- no card and its acid pools on every hit; its trophies now). tests/
  -- test_restart.lua holds a restarted run to a fresh one's state.
  state.trophies, state.trophyPicks, state.trophyFrom, state.trophyThisBoss = nil, nil, nil, nil
  TrophyFx.reset(state)
  state.keystoneSpoils, state.spoilsFrom, state.lastMolt = nil, nil, nil
  state.pityCount = nil                                         -- (the pity rule counts a run's shops: shop.lua)
  state.cardfx, state.cardfx2, state.fusions = nil, nil, nil     -- the cards' clocks and counters
  state.aimX, state.aimY, state.bossShots = nil, nil, nil
  state.mineTimer, state.hookTimer = nil, nil                    -- (the swarm's: a new run's first come on time)
  state.preyX, state.preyY, state.preyVX, state.preyVY = nil, nil, nil, nil
  state.inkClouds, state.inkHide, state.inkCover, state.inkTake = nil, nil, nil, nil   -- (ink.lua)
  -- (Cleared before applyUpgrades below, which built the new run's stats
  -- from the last run's stat buffs and variants until its first pick.)
  state.variants = {}                      -- the held items' variants (cards.lua VARIANTS)
  state.statBuffs, state.shellDepths = {}, {}   -- stat buffs (statbuffs.lua)
  state.pearlingT = nil                          -- (Pearling's clock)
  state.runSeed = seed or state.seedRng:random(1, 2147483646)
  state.rng = RNG.new(state.runSeed)
  state.draftRng = RNG.new(state.runSeed * 31 + 7)
  state.upgrades, state.items, state.passed, state.bossPickDue = {}, {}, {}, false
  state.tiers = {}
  state.grownAt, state.grownN = {}, 0            -- (the order cards were grown: pool.lua Pool.take)
  state.stats = nil
  applyUpgrades(state)
  state.threatRules = require("threat").rules(state.threat)
  state.run = newRun()
  state.run.threat = state.threat
  if state.nextClosed then                          -- (its own copy: Game:setGates)
    state.run.closed = {}
    for k, v in pairs(state.nextClosed) do state.run.closed[k] = v end
  end
  -- Its themed waves (waves.lua; the owner, 2026-12-04): drawn from their
  -- own stream, so the swarm's and the picks' stay as they were. (The tests
  -- of one wave's own fish turn them off: tests/helpers.lua.)
  if Game.THEMES_ON then
    state.run.themes, state.run.themeAlts = Waves.drawThemes(RNG.new(state.runSeed * 17 + 3), Waves.LAST_DEFINED + 40)
  else
    state.run.themes, state.run.themeAlts = {}, {}
  end
  state.draft = nil
  local tree = Game.workshopOf(state)
  state.rerolls = math.max(0, REROLLS_PER_RUN + Workshop.rerolls(tree) + state.threatRules.rerolls)
  state.banishes, state.banished = BANISHES_PER_RUN, {}
  state.molts = Workshop.revives(tree)
  state.extraCards = Workshop.extraCards(tree)      -- Third Eye: a fourth card per pick
  state.meat, state.meatCarry, state.xp = 0, 0, 0
  state.level, state.levelsBanked, state.trophyDue = 1, 0, false
  state.purse, state.tray, state.paid, state.shopDone, state.shopSlots = 0, {}, {}, false, nil   -- the shop
  state.descentDue, state.descentOffer, state.descentElites = nil, nil, nil                    -- the descent
  state.bossPickDue, state.moltPickDue, state.spoilsPickDue, state.tierUp = false, false, false, 0
  state.freeUpgrades = 0                            -- the Blood Tide's, kept for the shop
  -- The water's families (Currents, families.lua), from the draft's rng.
  -- (its aspect: a family kept in the water; Game:setAspects)
  state.aspect = state.aspects and state.aspects[state.creatureId] or nil
  state.water = require("families").rollWater(state.draftRng, state.creatureId, state.aspect)
  state.mode = "playing"
  state.score = 0
  Health.init(state)
  state.bombCharge, state.bombCharges, state.jaw, state.gorgeReady = 0, 0, nil, false
  state.jawsExtra = nil
  -- The creature's own, plus its tree's Deep Marrow (the Moray).
  state.bombCharges = math.min((Creatures.get(state.creatureId).startJaw or 0)
    + (Creatures.get(state.creatureId).jaw and Workshop.startJaw((Game.workshopOf(state))) or 0), state.stats.bombMax)
  state.shellCharges = 0
  state.lureAngle = 0
  state.lureCast, state.lureCastTimer = nil, 0
  state.bossAfterPicks = nil
  state.boss, state.bossCtx, state.bossWave, state.bossBiteAt = nil, nil, nil, nil
  state.swallowed = nil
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
  Hazards.reset(state)
  Swarm.spawnWave(state)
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

-- Each creature's own Workshop tree (workshop.lua; the user's playtest
-- notes, 2026-11-29): { [creature] = levels } and { [creature] = prestiges },
-- outside a run only. A run uses its creature's; without trees, the flat
-- levels of setWorkshop (the tests).
function Game:setTrees(trees, prestiges)
  local mode = self.mode
  if not (mode == "title" or mode == "gameover" or mode == "victory") then return false end
  local copy = {}
  for c, levels in pairs(trees or {}) do
    copy[c] = {}
    for id, n in pairs(levels) do copy[c][id] = n end
  end
  self.trees, self.prestiges = copy, prestiges or {}
  return true
end

-- The Workshop levels and prestiges this run's creature has.
function Game.workshopOf(state)
  if state.trees then
    local c = state.creatureId
    return state.trees[c] or {}, (state.prestiges and state.prestiges[c]) or 0
  end
  return state.workshop or {}, state.prestige or 0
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

-- Items kept out of every offer until a milestone opens them (the keystones;
-- milestones.lua): { [id] = true }, or nil for none (the tests and the bot).
function Game:setLockedItems(set)
  self.lockedItems = set
end

-- The systems the next run goes without ({ [system] = true }, from the
-- profile: milestones.lua Milestones.closed), or nil for none (the tests, the
-- lab and the bot). A run under way keeps what it started with.
function Game:setGates(closed)
  self.nextClosed = closed
end

-- Lasting perks the milestones opened (milestones.lua): { [id] = true }, or
-- nil for none (the tests and the bot).
function Game:setPerks(set)
  self.perks = set
end

-- Each creature's aspect: { [creature] = family } kept in its water
-- (families.lua rollWater; main.lua hands over the prestiged creatures').
function Game:setAspects(map)
  self.aspects = map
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
  PaceLog.draftOffer(state, i, "pick")                 -- (the choices log: playtest/choices-v1.csv)
  PaceLog.draftPass(state, i)
  if d.kind == "trophy" then
    -- A boss's trophy (trophies.lua; its rules, trophyfx.lua): it stays all
    -- run, in no slot and no family.
    require("trophies").take(state, id)
    state.trophyThisBoss = id                         -- (the molt's moment names it)
    applyLasting(state)                               -- (the Cranial Plate's chitin arrives grown)
    local x, y = playerCenter(state)
    emit(state, "trophy", x, y, { id = id, taken = true })
    continuePicks(state)
    return true, id
  end
  if d.kind == "stat" then
    -- A level's stat upgrade (statbuffs.lua).
    require("statbuffs").take(state, id, Waves.sector(state.wave))
    state.levelsBanked = math.max(0, state.levelsBanked - 1)
    state.run.stats = state.run.stats or {}
    state.run.stats[#state.run.stats + 1] = id
    applyLasting(state)
    local x, y = playerCenter(state)
    emit(state, "statbuff", x, y, { stat = id })
    continuePicks(state)
    return true, id
  end
  local variant = d.variants and d.variants[i]
  local tier = (d.tiers and d.tiers[i]) or 1
  -- A full slot: the old card goes, and the new one inherits its tier
  -- (body.lua; a higher tier it came at is kept).
  local old = require("body").replaces(state, id, variant)
  if old then
    tier = math.max(tier, Pool.tier(state, old))
    Pool.remove(state, old)
    state.run.swaps = state.run.swaps or {}
    state.run.swaps[#state.run.swaps + 1] = { from = old, to = id, wave = state.wave }
    local x, y = playerCenter(state)
    emit(state, "swap", x, y, { from = old, to = id, tier = tier })
  end
  Pool.take(state, id)
  for _ = 2, tier do Pool.upgrade(state, id) end   -- it came levelled up
  markPassed(state, d.offers, id)
  if variant then
    state.variants[id] = variant
    state.run.variants[#state.run.variants + 1] = { id = id, variant = variant }
  end
  if d.kind == "item" then state.levelsBanked = math.max(0, state.levelsBanked - 1) end
  state.tierUp = 0                                  -- the Deep Dark's gift is spent
  state.run.picks[#state.run.picks + 1] = id
  applyUpgrades(state)
  continuePicks(state)
  return true, id
end

-- Spend a reroll charge for new cards (different ones while enough remain).
function Game:draftReroll()
  local state = self
  if state.mode ~= "draft" or state.rerolls <= 0 then return false end
  if state.draft.kind == "trophy" then return false end   -- (a boss's trophies are what they are)
  state.rerolls = state.rerolls - 1
  local d = state.draft
  PaceLog.draftPass(state)
  PaceLog.choice(state, d.kind, "reroll")
  if d.kind == "stat" then                        -- new stat upgrades, no variants or tiers
    d.offers = offersFor(state, "stat", d.offers)
    return true
  end
  markPassed(state, d.offers)
  d.offers = offersFor(state, d.kind, d.offers)
  dressOffers(state, d)
  return true
end

-- Whether skipping this pick also heals: "chitin" (a level pick below full
-- health: Health.HEAL), or nil. (The id stays "chitin": lang/en.lua's words,
-- the draft screen.)
function Game:skipReward()
  if self.mode ~= "draft" or (self.draft.kind ~= "item" and self.draft.kind ~= "stat") then return nil end
  return Health.wounded(self) and "chitin" or nil
end

-- Pass on this pick. A level pick still spends its level, and pays for it
-- with a heal below full health (skipping no longer pays Pearls). (Its stat buff, on the Skip for a while on 2026-11-30, is the
-- level's own pick now: shop.lua.) Returns true.
function Game:draftSkip()
  local state = self
  if state.mode ~= "draft" then return false end
  local d = state.draft
  if d.kind == "trophy" and #d.offers > 0 then return false end   -- (a boss's trophy is a pure gain: no skip)
  PaceLog.draftPass(state)
  markPassed(state, d.offers)
  local reward = state:skipReward()
  if d.kind == "item" or d.kind == "stat" then
    state.levelsBanked = math.max(0, state.levelsBanked - 1)
  end
  local x, y = playerCenter(state)
  if reward == "chitin" then
    Game.heal(state, Health.of(state, Health.HEAL), x, y)
  end
  continuePicks(state)
  return true
end

-- Banish offer i: it leaves the run's pool for good, and one new card takes
-- its place. BANISHES_PER_RUN a run (the design review, 2026-11-30).
function Game:draftBanish(i)
  local state = self
  local d = state.draft
  if state.mode ~= "draft" or (state.banishes or 0) <= 0 or not (d and d.offers[i]) then return false end
  if d.kind == "stat" or d.kind == "trophy" then return false end   -- stat upgrades and trophies are never banished
  if not Game.opened(state, "banish") then return false end
  state.banishes = state.banishes - 1
  state.banished[d.offers[i]] = true
  PaceLog.draftOffer(state, i, "banish")
  local new = offersFor(state, d.kind, d.offers, 1)[1]
  if new then
    d.offers[i] = new
    d.variants[i] = Game.rollVariant(state, new)
    d.tiers[i] = Pool.rollTier(state.draftRng, new)
  else
    -- (variants has holes, which table.remove does not shift past: shift
    -- each list by the offers' count, so they stay in step.)
    local n = #d.offers
    for _, list in ipairs({ d.offers, d.variants, d.tiers }) do
      for k = i, n - 1 do list[k] = list[k + 1] end
      list[n] = nil
    end
  end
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
  -- (A pick and the shop pause too, the owner, 2026-12-04: "Allow the
  -- player to pause in the stat selection and shop"; resuming goes back to
  -- the same pick or shop, untouched. The tide and the descent pause too
  -- (the Steam Deck audit: no settings or quit were reachable there).)
  elseif mode == "playing" or mode == "waveclear" or mode == "rescue" or mode == "draft" or mode == "shop"
      or mode == "tide" or mode == "descent" then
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
     or mode == "draft" or mode == "tide" or mode == "victory" or mode == "shop" or mode == "descent" then
    if mode == "gameover" and state.deathT and state.deathT < Game.DEATH_TIME then
      Game.stepFeeding(state, dt)                    -- the swarm feeds on the corpse
    end
    return
  end
  input = input or {}

  if mode == "waveclear" then
    -- The creature can still swim and eat sinking meat between waves, and
    -- its globs still in flight fly on out of the water. Everything else
    -- that moves or counts down keeps going too: a phase that skips one
    -- leaves it frozen on screen (the user's playtest, 2026-11-29: lure
    -- orbitals and poison clouds froze here). Dash recharge and a dash's
    -- end, the per-tick traits (pools, wakes, thralls, timers), the lures,
    -- the familiars and the shot types. (A Jaw in flight is called back as
    -- the wave ends.) No fish stay here (Game.holdClear), and what is still
    -- going when the clear ends goes then (Game.emptyWater): the screens
    -- after it tick nothing. tests/test_clear.lua holds this.
    Game.holdClear(state)
    movePlayer(state, dt, input)
    local p = state.player
    if p.invulnerable > 0 then p.invulnerable = math.max(0, p.invulnerable - dt) end
    Game.tickDashSafe(p, dt)                    -- (and a full row's lock: no frozen effects)
    regrowDashes(state, dt)
    endDash(state)
    Traits.tick(state, dt)
    CardFx.tick(state, dt)                      -- the cards' nettles, spines, trails (no frozen effects)
    updateLures(state, dt)
    updateAura(state, dt)                       -- its pulse keeps time in the clear (no frozen effects)
    Traits.familiars(state, dt)
    Traits.shotsTick(state, dt)
    updatePickups(state, dt)
    Game.advanceShots(state, dt)
    Traits.shotPass(state)
    Hazards.settle(state, dt)          -- clouds fade, a crossing shadow finishes (no gape now)
    require("ink").update(state, dt)   -- your ink's clouds fade too (no frozen effects)
    state.waveTimer = state.waveTimer - dt
    if state.waveTimer <= 0 then
      state.waveTimer = 0
      Game.emptyWater(state)
      if bossDue(state) then
        -- The banked levels are spent first (the user's playtest notes,
        -- 2026-11-29: "It doesn't make sense not to spend meat before the
        -- bosses spawn in"): the picks, then the boss (continuePicks).
        if state.levelsBanked > 0 then
          state.bossAfterPicks = true
          continuePicks(state)
        else
          startBoss(state)
        end
      elseif state.wave >= LAST_WAVE and not state.endless then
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
      state.hp = math.max(1, state.hp or 0)         -- (saved at a sliver of health)
      if Creatures.get(state.creatureId).jaw == "gorge" then
        state.bombCharges = state.bombCharges - 1
        state.player.invulnerable = math.max(state.player.invulnerable, RESCUE_INVULN)
        dashBurst(state, true)
      else
        -- A Jaw already out strikes where it is first (it had vanished,
        -- its charge spent for nothing); then the rescue's own; then the
        -- Jaw is tired (the owner's pick, 2026-12-02).
        local j = state.jaw
        if j and j.phase == "out" then jawDevour(state, j.x, j.y, nil) end
        for _, e in ipairs(state.jawsExtra or {}) do
          if e.phase == "out" then jawDevour(state, e.x, e.y, nil) end
        end
        launchJaw(state, true)
        state.jawTiredT = JAW_TIRED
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
-- Spreading Venom (the Glass Medusa's stat buff, statbuffs.lua SPREAD): a
-- poisoned fish that dies may pass its poison, every stack of it, to the
-- nearest fish within its reach.
function Game.spreadVenom(state, a)
  local n = (state.statBuffs and state.statBuffs.linger) or 0
  if n <= 0 then return end
  local S = StatBuffs.SPREAD
  if state.rng:random() >= math.min(1, S.chance * n) then return end
  local best, bestD = nil, S.r * S.r
  for _, o in ipairs(state.aliens) do
    if o ~= a and not o.dead and isSolid(o) then
      local d = (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2
      if d <= bestD then best, bestD = o, d end
    end
  end
  if not best then return end
  best.venom = math.max(best.venom or 0, CardFx.poisonTime(state, VENOM_TIME))
  best.venomStacks = math.min(VENOM_STACKS + Traits.venomCap(state), (best.venomStacks or 0) + a.venomStacks)
  best.venomDps = math.max(best.venomDps or 0, a.venomDps or 0)
  best.bloomFed = nil
end

function Game.poison(state, e)
  if e.bossPart then if not e.dead then poisonPart(state, e) end return end   -- (a boss part's own venom: BOSS.VENOM_STACKS)
  if e.dead or e.type == "mothership" and false then return end
  local s = state.sting
  e.venom = math.max(e.venom or 0, CardFx.poisonTime(state, VENOM_TIME))          -- (Fevered Hide: longer)
  e.venomStacks = math.min(VENOM_STACKS + Traits.venomCap(state),
    (e.venomStacks or 0) + CardFx.poisonStacks(state))   -- every poisoning adds a stack (Fevered Hide: more)
  e.bloomFed = nil                                  -- (your poisoning: Toxic Bloom may burst it again)
  e.venomDps = math.max(e.venomDps or 0, VENOM_DPS * state.stats.damage * ((s and s.dpsMul) or 1))
end

-- What traits.lua may do to the world (research/build-design.md).
Hazards.bind({
  hurtFish = function(state, a, amount)            -- (by identity: the Vent Field's scald, attackers.lua)
    for i = #state.aliens, 1, -1 do
      if state.aliens[i] == a then damageAlien(state, i, amount); return end
    end
  end,
  emit = emit, playerCenter = playerCenter, hurtPlayer = hurtPlayer, killAlien = killAlien,
  newEnemy = function(state, kind, slot) return Swarm.newEnemy(state, kind, slot) end, place = place,
  spawnPickup = function(state, kind, x, y) spawnPickup(state, kind, x, y, "whale") end,   -- (the Whale Fall's meat)
})

require("ink").bind({
  emit = emit, playerCenter = playerCenter,
  nearestFish = function(state, x, y, range, skip) return Traits.api().nearestFish(state, x, y, range, skip) end,
  bossAim = function(state, x, y) return Traits.api().bossAim(state, x, y) end,
  -- A taken shot: your plain glob, at the creature's volley's worth.
  addGlob = function(state, x, y, vx, vy)
    return addGlob(state, x, y - GLOB_SIZE.spread[2] / 2, vx, vy, "spread", Creatures.get(state.creatureId).volley or 1, true)
  end,
})

Marks.bind({ emit = emit, playerCenter = playerCenter, poison = function(state, a) return Game.poison(state, a) end,
  FRENZY_TIME = FRENZY_TIME, damageMul = function(state) return Traits.damageMul(state) end })

Swarm.bind({
  place = place, emit = emit, makeWorld = makeWorld, playerCenter = playerCenter,
  fireAlien = fireAlien, rotateAim = rotateAim,
  countAlienBullets = countAlienBullets, maxAlienBullets = maxAlienBullets,
  ENEMY_TYPES = ENEMY_TYPES, FORM_HP = FORM_HP, BOLT_SPEED = BOLT_SPEED, PELLET_SPEED = PELLET_SPEED,
  SHIELD = Game.SHIELD, isSolid = isSolid,
})

Traits.bind({
  emit = emit,
  heal = function(state, amount, x, y) return Game.heal(state, amount, x, y) end,   -- (health.lua: what regrew a layer)
  restore = function(state, mend, heal, x, y) return Game.restore(state, mend, heal, x, y) end,   -- (chitin mended and health healed, one cue)
  credit = credit,                               -- damage by source (the damage screen)
  playerCenter = playerCenter,
  isSolid = isSolid,
  addGlob = addGlob,
  damageMul = function(state) return Traits.damageMul(state) end,
  spent = function(state) Traits.spent(state) end,
  sting = function(state, a) if state.sting and not a.dead then stingFish(state, a) end end,
  onHit = function(state, a)
    local prevPlain = state.plain
    state.plain = true                          -- (the hit's effects: secondary)
    Traits.onHit(state, a); CardFx.onHit(state, a, nil, "shot")
    state.plain = prevPlain
  end,
  biteBoss = function(state, x, y, w, h, amount, key) return biteBoss(state, x, y, w, h, amount, key) end,
  -- A hit on boss part part (a thrall's bite, keystones.lua W84): no dash's
  -- shred on the armor, none of the rig's answers to a bite.
  hitPart = function(state, part, amount) hitBoss(state, part, amount) end,
  -- The centre of the boss's nearest open part, to aim at, and the part;
  -- nil without one.
  bossAim = function(state, x, y)
    local b = state.boss
    if not (b and b.entering and b.entering <= 0) then return nil end
    local part = Boss.nearestVulnerable(b, x, y, 4000)
    if not part then return nil end
    local bx, by, bw, bh = Boss.box(b, part)
    return bx + bw / 2, by + bh / 2, part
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
    if a.bossPart then                            -- a boss part (the cards' riders on it: cardfx.lua partBit)
      local b = state.boss
      if b and b.parts[a.id] == a then hitBoss(state, a, amount) end
      return
    end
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
  jawEcho = function(state, x, y, r, kind, e)
    if kind == "snap" then                        -- a Maw's snap: from where the creature is now
      dashBurst(state, e.gorge, nil, nil, true, e.ang)
    elseif kind == "gorge" then
      dashBurst(state, true, x, y, true, nil, nil, e and e.mul)   -- (Thrashing Jaw II: its echo 30% wider)
    else
      jawDevour(state, x, y, nil, r, true)
    end
  end,
  addBombCharge = addBombCharge,
  addShell = addShell,                            -- (Nacre Throat: cardfx.lua)
  fireRing = fireSporeRing,
  poison = function(state, a) if not a.dead then Game.poison(state, a) end end,
  clearShots = function(state, x, y, r) return clearEnemyBullets(state, x, y, r) end,   -- (how many)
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
})

-- The shop (shop.lua; the UI overhaul, phase B).
local Shop = require("shop")
Shop.bind({ emit = emit, playerCenter = playerCenter, apply = applyUpgrades, continue = continuePicks, maxCards = MAX_CARDS,
  heal = function(state, amount) return Game.heal(state, amount) end,
  grow = function(state, i) return Game.shopGrow(state, i) end,
  chooseTide = function(state, i) return Game.chooseTide(state, i) end,
  offers = function(state, n, avoid)                  -- (a boss's spoils: its rare and epic cards)
    return offersFor(state, (state.shop and state.shop.spoils) and "boss" or "shop", avoid, n)
  end, dress = dressOffers })
Game.Shop = Shop
Game.applyUpgrades = applyUpgrades                -- (rebuild the stats: tests)
function Game:shopBuy(i) return Shop.buy(self, i) end
-- The Den's GROW: the banked levels' picks, over the shop; leave: the tide
-- to leave by when they are spent (Shop.leave asks for them first).
function Game:shopGrow(leave)
  local state = self
  if state.mode ~= "shop" or (state.levelsBanked or 0) <= 0 or (state.shop and state.shop.spoils) then return false end
  state.growthLeave = leave
  openDraft(state, "stat")
  state.draft.fromShop = true
  return true
end
-- Back to the Den from a level's pick opened there (its level still banked).
function Game:growthBack()
  local state = self
  if state.mode ~= "draft" or not (state.draft and state.draft.fromShop) then return false end
  state.draft, state.growthLeave = nil, nil
  state.mode = "shop"
  return true
end
function Game:shopSell(id, n) return Shop.sell(self, id, n) end
function Game:shopFromTray(n) return Shop.fromTray(self, n) end
function Game:shopUpgrade(id) return Shop.upgrade(self, id) end
function Game:shopReroll() return Shop.reroll(self) end
function Game:shopMend() return Shop.mend(self) end
function Game:shopBanish(i) return Shop.banish(self, i) end
function Game:shopLeave(i) return Shop.leave(self, i) end
function Game:shopBuyToTray(i) return Shop.buyToTray(self, i) end
function Game:shopToTray(id) return Shop.toTray(self, id) end

return Game
