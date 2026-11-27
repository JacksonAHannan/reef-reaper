-- Orbit Defender -- player stat derivation.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- Effective stats are always rebuilt from a base table plus a list of
-- modifiers, never edited in place, so stacking and removing sources (ship,
-- permanent perks, run upgrades) cannot drift.
--
-- A modifier is { stat = "fireCooldown", add = -0.02 } and/or { mul = 0.85 }.
-- All adds for a stat are summed first, then all multipliers are applied.

local Stats = {}

-- Values match the original constants, so a run with no modifiers plays as
-- the game always has.
Stats.BASE = {
  moveSpeed    = 340,    -- px/second
  fireCooldown = 0.26,   -- seconds between held-fire shots
  bulletSpeed  = 640,    -- px/second, upward
  invulnTime   = 1.3,    -- seconds after taking a hit
  maxLives     = 3,
  damage       = 1,      -- HP removed per player bullet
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
