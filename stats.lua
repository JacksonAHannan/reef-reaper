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
  -- Unchanged from the original game.
  moveSpeed    = 340,    -- px/second
  fireCooldown = 0.26,   -- seconds between automatic shots
  bulletSpeed  = 640,    -- px/second, upward
  invulnTime   = 1.3,    -- seconds of invulnerability after a shield breaks
  damage       = 1,      -- HP removed per player bullet

  -- Phase 1: one hit with no shield layers ends the run.
  shieldMax    = 1,      -- shield layers at the start of a run
  dashCooldown = 0.9,    -- seconds between dashes
  dashDistance = 155,    -- px covered by one dash (research/dash-feel.md)
  bombKills    = 30,     -- kills needed to charge the Bomb
  bombRadius   = 260,    -- px; enemies inside take bombDamage
  bombDamage   = 6,

  -- Phase 2: pickups are collected within this distance of the ship's centre.
  pickupRadius = 36,

  -- Phase 3: each scrap picked up is worth this much (Salvager raises it).
  scrapMult    = 1,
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
