-- Reef Reaper -- the descent (the content-depth plan's Phase 4, 2026-12-04,
-- overnight on the owner's standing approval: "a non-combat beat between
-- depths"). Pure Lua: no LOVE calls.
--
-- After the first and second bosses, between their spoils and the molt's
-- shop, the creature sinks to the next depth past something: three of these,
-- drawn from the draft's rng, and it stops at one. Each is a gain, some with
-- a cost; meat scales with the depth just left (d: the bosses beaten), and
-- grows with the wave's fish as the shop's prices do (Descent.meat). What
-- it gives can be spent in the molt's shop that follows.
--   whalefall  every chitin layer mended, and WHALE x d meat
--   nursery    a free upgrade, kept for the shop (as the Blood Tide's)
--   wreck      WRECK x d meat, but two more elites hunt the next wave
--   shrine     three rerolls and a banish, for a chitin layer (offered only
--              with a layer to spare)
--   pearlbed   PEARLS Pearls for the Workshop
-- ON: off in tests/helpers.lua (the tests of a boss's spoils and the molt
-- go straight on); tests/test_descent.lua turns it on.

local Descent = {}

Descent.ON = true
Descent.WHALE, Descent.WRECK, Descent.PEARLS = 25, 60, 60
Descent.WRECK_ELITES = 2

Descent.DEFS = {
    whalefall = { name = "A WHALE FALL", lamp = "mint",
        gain = "Every chitin layer mended, and a feast of meat.", cost = "None." },
    nursery = { name = "A NURSERY", lamp = "glow",
        gain = "A clutch of eggs: a free upgrade, kept for the shop.", cost = "None." },
    wreck = { name = "A WRECK", lamp = "amber",
        gain = "Its hold: a hoard of meat to spend.", cost = "Two more elites hunt the next wave." },
    shrine = { name = "A BONE SHRINE", lamp = "violet",
        gain = "Three pick rerolls and a banish.", cost = "A chitin layer cracked." },
    pearlbed = { name = "A PEARL BED", lamp = "glow",
        gain = "Pearls for the Workshop.", cost = "None." },
}
Descent.ORDER = { "whalefall", "nursery", "wreck", "shrine", "pearlbed" }

-- How much meat an event pays after the bosses beaten (d): WHALE or WRECK a
-- depth, grown by the fish scale the shop prices by at that boss's wave
-- (shop.lua Shop.fishScale; a boss every BOSS_EVERY waves, game.lua's), so
-- the hoard buys what it did before the waves brought more fish.
Descent.BOSS_EVERY = 4
function Descent.meat(id, d)
    local base = (id == "whalefall" and Descent.WHALE) or (id == "wreck" and Descent.WRECK)
    if not base then return 0 end
    return math.floor(base * d * require("shop").fishScale(d * Descent.BOSS_EVERY) + 0.5)
end

-- Three events for state, from rng (the draft's).
function Descent.offer(state, rng)
    local pool = {}
    for _, id in ipairs(Descent.ORDER) do
        if id ~= "shrine" or (state.shields or 0) >= 2 then pool[#pool + 1] = id end
    end
    local out = {}
    for _ = 1, math.min(3, #pool) do
        out[#out + 1] = table.remove(pool, math.floor(rng:random() * #pool) + 1)
    end
    return out
end

-- Take event id (game.lua Game:chooseDescent).
function Descent.apply(state, id)
    local d = math.max(1, state.run and state.run.bosses or 1)
    if id == "whalefall" then
        state.shields = state.stats.shieldMax
        state.purse = (state.purse or 0) + Descent.meat(id, d)
    elseif id == "nursery" then
        state.freeUpgrades = (state.freeUpgrades or 0) + 1
    elseif id == "wreck" then
        state.purse = (state.purse or 0) + Descent.meat(id, d)
        state.descentElites = (state.descentElites or 0) + Descent.WRECK_ELITES
    elseif id == "shrine" then
        state.shields = math.max(1, state.shields - 1)
        state.rerolls = (state.rerolls or 0) + 3
        state.banishes = (state.banishes or 0) + 1
    elseif id == "pearlbed" then
        state.run.bonusPearls = (state.run.bonusPearls or 0) + Descent.PEARLS
    end
end

-- What a card's GAIN row says with its numbers (for d bosses beaten).
function Descent.gainText(id, d)
    local def = Descent.DEFS[id]
    if id == "whalefall" then return "Every chitin layer mended, and " .. Descent.meat(id, d) .. " meat." end
    if id == "wreck" then return "Its hold: " .. Descent.meat(id, d) .. " meat to spend." end
    if id == "pearlbed" then return Descent.PEARLS .. " Pearls for the Workshop." end
    return def.gain
end

return Descent
