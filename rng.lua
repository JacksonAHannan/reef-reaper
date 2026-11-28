-- Ocean Roguelike -- seeded random numbers for the simulation.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls, no global math.random state.
--
-- A Lehmer (MINSTD) generator. Every intermediate value stays below 2^47, so
-- plain doubles compute it exactly and the same seed gives the same sequence
-- on every machine. Call signatures mirror math.random:
--   rng:random()      -> float in [0, 1)
--   rng:random(n)     -> integer in [1, n]
--   rng:random(m, n)  -> integer in [m, n]

local RNG = {}
RNG.__index = RNG

local MODULUS = 2147483647   -- 2^31 - 1 (prime)
local MULTIPLIER = 48271

local function step(self)
  self.state = (self.state * MULTIPLIER) % MODULUS
  return self.state
end

function RNG.new(seed)
  local s = math.floor(tonumber(seed) or 1) % MODULUS
  if s == 0 then s = 1 end
  local self = setmetatable({ state = s }, RNG)
  -- Small seeds start with small outputs; burn a few steps to spread them.
  for _ = 1, 4 do step(self) end
  return self
end

function RNG:random(m, n)
  local r = (step(self) - 1) / (MODULUS - 1)
  if m == nil then return r end
  if n == nil then m, n = 1, m end
  m, n = math.floor(m), math.floor(n)
  if n < m then error("rng:random: empty interval [" .. m .. ", " .. n .. "]", 2) end
  return m + math.floor(r * (n - m + 1))
end

return RNG
