-- Reef Reaper -- the cards' shared numbers, a card's tier and its variants.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- This held the former trophies (the old card set) until phase D11 of the
-- card set's rebuild retired them (cards.lua holds every card now). What
-- is left: the numbers the cards that kept an old card's behaviour still
-- read (game.lua, traits.lua, arsenal.lua, familiars.lua, shots.lua), a
-- held card's tier (Items.tier) and the variants (Items.VARIANTS).

local Items = {}

-- Numbers by tier are lists ({ I, II, III }).

-- Meat near you drifts in slowly (the user's playtest notes, 2026-11-29:
-- "light attraction when nearby"): from this many times the pickup radius,
-- at this speed.
Items.MEAT_PULL_RANGE, Items.MEAT_PULL_SPEED = 2, 90
Items.INK_RADIUS = { 120, 170, 170 }   -- Ink Gland: px of enemy shots wiped where a dash starts
Items.SEEKER_RANGE = 420               -- px a seeking glob (a spore) looks for a fish
Items.REBOUNDS = { 1, 2, 3 }           -- Rebound: bounces off the sides and top
Items.GHOST_REACH = { 1, 1.6, 1.6 }    -- Ghostwater: how far past the glob it erases shots
Items.REMORA_EVERY = { 0.8, 0.6, 0.6 }  -- Remora: seconds between its globs
Items.REMORA_DAMAGE = 0.75             -- its globs' share of your damage
Items.PILOT_EVERY = { 3, 2, 2 }        -- Pilot Fish: seconds between blocked shots
Items.PILOT_REACH = 26
Items.BAIT_FISH = { 3, 4, 4 }          -- Bait Ball: fish circling you
Items.BAIT_DAMAGE = { 0.5, 0.5, 0.75 } -- their nip, as a share of your damage
Items.BAIT_ORBIT, Items.BAIT_SPIN, Items.BAIT_HIT, Items.BAIT_REBITE = 44, 4.2, 9, 0.5
Items.BLOOD_RADIUS, Items.BLOOD_SLOW = 36, 0.5   -- a pool's radius when it gives none; how a slowed fish swims
Items.THRASH_DELAY = 0.3               -- Thrashing Jaw: seconds between strikes
Items.THRASH = { { 1 }, { 1.3 }, { 1, 1 } }   -- each extra strike's radius, by tier
Items.COLD_FREEZE = { 1, 1.5, 1.5 }      -- Cold Light: seconds every fish freezes

-- The shot types (shots.lua), by tier. A cycle is in seconds at the base
-- spit rate; the creature's own rate and the spit-rate cards scale it.
Items.JET_CYCLE, Items.JET_TICK = 1.2, 0.15             -- Acid Jet
Items.JET_TIME = { 0.6, 0.75, 0.75 }
Items.JET_DAMAGE = { 0.9, 1.17, 1.17 }                    -- per tick, a share of your damage
Items.JET_WIDTH = { 20, 26, 26 }
Items.SPINE_CYCLE, Items.SPINE_CONE, Items.SPINE_DAMAGE = 1.0, math.rad(40), 0.55   -- Spine Burst
Items.SPINE_COUNT = { 12, 16, 16 }
-- Shock Coil: the weakest item in the balance pass (12 deaths where 4.6 were
-- expected): it was about 1 damage a second per fish, and nothing at range.
Items.COIL_CYCLE = { 0.75, 0.65, 0.65 }          -- faster: its hit is capped (damage-scaling R2)
Items.COIL_RADIUS = { 220, 260, 260 }
Items.COIL_DAMAGE = { 1, 1, 1 }                  -- was 2.5, 3, 3.5
Items.COIL_SPEED = 420
-- The shot types that replace the glob altogether (Spine Burst still fires
-- globs, so the spit cards keep working with it).
Items.SHOTS = { acid_jet = true, spine_burst = true, shock_coil = true }
Items.NOT_GLOB = { acid_jet = true, shock_coil = true }

-- A card's tier in a run's items table: 0 when not held.
function Items.tier(items, id)
    local v = items and items[id]
    if v == true then return 1 end
    return v or 0
end

-- The variants (pool.lua rollVariant), each with its job (the item overhaul
-- 4.9; the owner, "Yes, all three"): a Nacre (foil) card arrives a tier up
-- (tierUp), an Iridescent (holo) one counts twice toward its family's rank
-- (families.lua), an Abyssal (negative) one takes no place in its body part
-- (body.lua). Each is VARIANT_POWER stronger besides (Items.power). The
-- names are deep-sea ones (the owner, 2026-11-30); the keys stay, for saves
-- and badges.
Items.VARIANTS = {
    shiny = { name = "GLOWING", rank = 1 },
    foil = { name = "NACRE", rank = 2, tierUp = 1 },
    holo = { name = "IRIDESCENT", rank = 3, doubleRank = true },
    negative = { name = "ABYSSAL", rank = 4, noSlot = true },
}
Items.VARIANT_ORDER = { "shiny", "foil", "holo", "negative" }
Items.VARIANT_POWER = 1.25

-- How much stronger a held card is (its variant): 1, or VARIANT_POWER.
function Items.power(state, id)
    local v = state and state.variants and state.variants[id]
    return v and Items.VARIANT_POWER or 1
end

return Items
