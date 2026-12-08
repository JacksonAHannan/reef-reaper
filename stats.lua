-- Reef Reaper -- player stat derivation.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- Effective stats are always rebuilt from a base table plus a list of
-- modifiers, never edited in place, so stacking and removing sources (ship,
-- permanent perks, run upgrades) cannot drift.
--
-- A modifier is { stat = "fireCooldown", add = -0.02 } and/or { mul = 0.85 }.
-- All adds for a stat are summed first, then all multipliers are applied.

local Stats = {}

Stats.BASE = {
  -- Swim speed: 340 px/s until the owner's base buff (2026-12-06: "buff the
  -- base of all the creatures a little bit"), x1.1. The chasers' and the
  -- bosses' chase lanes are measured against it (attackers.lua CHASE,
  -- bosskit.lua), so they swim 10% quicker too: it does not turn a chase
  -- into an easier one.
  moveSpeed    = 374,    -- px/second
  -- Seconds between automatic shots: 0.39 since the spit aims itself, a
  -- third fewer than the 0.26 it fired straight up at (the user, 2026-11-30:
  -- "make the rate of fire start slower").
  fireCooldown = 0.39,
  bulletSpeed  = 640,    -- px/second, upward
  -- Seconds of invulnerability after a hit of 25 or more (health.lua: a
  -- lighter hit's is shorter, down to 0.6 of it). 1.3 s while every hit cost
  -- a whole chitin layer; W52's health pools wear down a hit at a time.
  invulnTime   = 1.0,
  damage       = 1,      -- HP removed per player bullet

  -- Health and chitin (W52, the owner, 2026-12-07: health pools in place of
  -- the one-hit end; health.lua). Health: 50 (W70, the owner, 2026-12-08:
  -- halved from 100; the Workshop and Belly cards add to it). Chitin: a shell
  -- bar over it that soaks a hit first and stays broken until mended, 20
  -- points (the two layers the run started with, 2026-12-06, at Health.LAYER =
  -- 10 points a layer).
  hpMax        = 50,     -- health at most
  chitinMax    = 20,     -- chitin points at most
  dashCooldown = 0.9,    -- seconds to regrow one dash charge
  dashDistance = 220,    -- px covered by one dash (the owner, 2026-12-01: 155 -> 220, the same speed)
  dashCharges  = 1,      -- dashes available back to back
  dashGrace    = 0.06,   -- seconds still untouchable after a dash ends
  bombKills    = 30,     -- kills to grow one Jaw charge (the player-facing name of the Bomb)
  bombMax      = 3,      -- Jaw charges that can be held at once
  jawRegen     = 0,      -- s for a Jaw charge to regrow on its own (0: kills only; the Moray's is 4)
  jawRadius    = 120,    -- px around the Jaw's strike: every fish inside is devoured
  burstRadius  = 80,     -- px; a dash-burst creature's burst at the end of each dash
  bombRadius   = 260,    -- px; Living Carapace's burst hits enemies inside for bombDamage
  bombDamage   = 1.5,    -- Living Carapace's burst: an area hit (damage-scaling R2; was 6)

  -- Phase 2: pickups are collected within this distance of the ship's centre.
  pickupRadius = 48,     -- px; 36 before the user's playtest notes (2026-11-29)
  chainWindow  = 1.6,    -- seconds a kill chain waits for the next kill

  -- Phase 3b: each piece of meat eaten is worth this much growth.
  meatMult     = 1,

  -- Dash bites reach this many px past the hitbox (Razor Fins adds).
  biteReach    = 6,

  -- Phase 3c: the Anglerfish's lures orbit the creature (none for the rest).
  lureCount    = 0,      -- lures orbiting
  lureOrbit    = 76,     -- px from the creature's centre
  lureSpin     = 3.4,    -- rad/second
  -- per bite on a fish (each fish at most every LURE_REBITE s). 1.5 one-bit an
  -- early fish (1 HP); the user (playtest, 2026-11-29): "it should take two
  -- ticks". A boss's parts take double (game.lua BOSS.LURE_BITE).
  lureDamage   = 1.0,    -- orbitals hit like direct fire, re-biting a fish slowly (research/damage-scaling.md R3)

  -- Each creature's own Workshop tree (workshop.lua SIGNATURE) tunes these.
  -- The damage law (research/damage-scaling.md R5, the user's choice): the
  -- items' general damage bonuses add into this one sum, and damage is x(1 +
  -- it) once (game.lua applyUpgrades); the bonuses that come and go (Momentum,
  -- Bloodlust, Giant's Bane ...) join the same sum when they apply
  -- (traits.lua damageMul, arsenal.lua hitMul). Each family's payoff multiplies.
  damageBonus   = 0,
  globPierce    = 0,     -- fish a glob runs on through, more
  snapFinish    = 0,     -- the Tiger: share of health added to its bite's finish (SNAP.execute)
  snapWidth     = 1,     -- its cone's width, times
  venomMul      = 1,     -- the Glass Medusa: venom's bite, times
  globMul       = 1,     -- its globs' damage alone, times (the Glass Medusa's weak globs)
  venomRate     = 1,     -- how fast all its poison burns, times (Quicker Venom, the Medusa's)
  venomTime     = 0,     -- s it lasts, more
  -- Each common Venom card grown (families.lua EACH): a hit's chance to
  -- poison (statbuffs.lua onHit), and every poison's damage, times.
  poisonChance  = 0,
  poisonMul     = 1,
  stingPara     = 0,     -- chance a sting freezes, more
  escaStrike    = 0,     -- the Anglerfish: its pulse burns the nearest again, times the burn
  baitSlow      = 0,     -- the fish its pulse holds swim this share slower still
  shellMax      = 3,     -- the Deepshell: shells it can store
  shellDamage   = 1,     -- their damage, times
  shellSize     = 1,     -- their size, times (hitbox and art)
}

function Stats.derive(base, modifiers)
  local out = {}
  for k, v in pairs(base) do out[k] = v end

  local add, mul = {}, {}
  local list = modifiers or {}
  for i = 1, #list do
    local m = list[i]
    if out[m.stat] == nil then
      error("Stats.derive: unknown stat '" .. tostring(m.stat) .. "'", 2)
    end
    if m.add then add[m.stat] = (add[m.stat] or 0) + m.add end
    if m.mul then mul[m.stat] = (mul[m.stat] or 1) * m.mul end
  end

  for k, v in pairs(add) do out[k] = out[k] + v end
  for k, v in pairs(mul) do out[k] = out[k] * v end
  return out
end

return Stats
