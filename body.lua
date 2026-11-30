-- Reef Reaper -- the body: organ slots (the item overhaul, phase 3:
-- research/item-overhaul.md 4.2 and 4.9; the owner's answers in
-- research/design-review.md, batches 11-12). Pure Lua: no LOVE calls.
--
-- Every slot card goes in one organ: Maw (your attack), Fins (what your dash
-- does or leaves), Gills (what circles you), Hide (what happens when your
-- chitin cracks), Heart (one big pulse) or Crest (a keystone). A slot holds
-- one card; taking a card for a full slot replaces the old one, and the new
-- card inherits its tier (the owner: "The new card inherits the old card's
-- tier"). Passives (every other card) have no slot and no limit.
--   * Maw, Fins and Gills are open from the start; Hide opens after the
--     first boss (the first molt), Heart after the second; the molt pick
--     offers cards for the slot just opened.
--   * Twin Maws grows a second Maw: two Maw cards at once.
--   * A negative card takes no slot: it sits beside the slot's card.
--   * The first two picks of a run offer slot cards only (Maw, Fins, Gills).
--   * A card never replaces its own evolution partner: the two halves of an
--     evolution share the organ (Razor Wake's are both Fins), until the
--     evolutions are redesigned (the overhaul's phase 5).

local Upgrades = require("upgrades")
local Items = require("items")

local Body = {}

Body.ORDER = { "MAW", "FINS", "GILLS", "HIDE", "HEART", "CREST" }
Body.NAME = { MAW = "Maw", FINS = "Fins", GILLS = "Gills", HIDE = "Hide", HEART = "Heart", CREST = "Crest" }
Body.OPENING = { MAW = true, FINS = true, GILLS = true }         -- open from the start
Body.MOLT_OPENS = { "HIDE", "HEART" }                            -- the first and second molts open these
Body.FIRST_PICKS = 2                                             -- picks that offer slot cards only

local MEMBERS = {
    MAW   = { "venom_glands", "caustic_burst", "acid_jet", "numbing_barbs", "shock_coil", "roe_mortar",
              "tongue_lash", "rending_teeth", "spine_burst" },
    FINS  = { "serrated_tooth", "scalding_wake", "puffer_gland", "burst_bladder", "ink_gland", "cuttle_decoy",
              "ink_mines", "razor_fins", "death_roll", "pearl_gullet", "quill_trail" },
    GILLS = { "stinging_cells", "jellyfish_halo", "remora", "lantern_bulb", "electric_organ", "bait_ball",
              "leech_tendrils", "pack_hunter", "pilot_fish", "bone_shards" },
    HIDE  = { "evasive", "dying_breath", "last_stand", "molt_husk", "spined_hide" },
    HEART = { "anemone", "hydrothermal_vent", "flare_gland", "hatchlings", "maelstrom", "leviathans_call",
              "reef_heart" },
    CREST = { "thrall", "undertow", "living_jaw", "meat_shield" },
}
local SLOT = {}
for slot, ids in pairs(MEMBERS) do
    for _, id in ipairs(ids) do
        assert(not SLOT[id], "item in two slots: " .. id)
        SLOT[id] = slot
    end
end
Body.MEMBERS = MEMBERS

-- An item's slot, or nil for a passive.
function Body.slot(id) return SLOT[id] end

local function held(state, id)
    if state.upgrades and (state.upgrades[id] or 0) > 0 then return true end
    return (state.items and state.items[id]) and true or false
end

-- Whether a slot is open: Maw, Fins, Gills and Crest always; Hide after the
-- first boss, Heart after the second (state.run.bosses).
function Body.isOpen(state, slot)
    if not slot or Body.OPENING[slot] or slot == "CREST" then return true end
    local bosses = (state.run and state.run.bosses) or 0
    for k, s in ipairs(Body.MOLT_OPENS) do
        if s == slot then return bosses >= k end
    end
    return true
end

-- How many cards a slot holds: one, two Maws with Twin Maws.
function Body.capacity(state, slot)
    if slot == "MAW" and held(state, "twin_cannons") then return 2 end
    return 1
end

-- The cards in a slot that take it up (a negative card does not), in the
-- order they were taken (state.run.picks), then any others.
function Body.occupants(state, slot)
    local out, seen = {}, {}
    local function add(id)
        if not seen[id] and SLOT[id] == slot and held(state, id)
           and not (state.variants and state.variants[id] == "negative") then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    for _, id in ipairs((state.run and state.run.picks) or {}) do add(id) end
    for id in pairs(state.upgrades or {}) do add(id) end
    for id in pairs(state.items or {}) do add(id) end
    return out
end

-- Item id's evolution partner, or nil (as pool.lua Pool.partner).
local function partner(id)
    local u = Upgrades.DEFS[id]
    if u then return u.evolution and u.evolution.item end
    local it = Items.DEFS[id]
    return it and it.partner
end

-- The card that taking id (with variant) would replace, or nil: when its
-- slot is full, the lowest tier there (the earliest taken on a tie). Its
-- evolution partner does not count against the slot.
function Body.replaces(state, id, variant)
    local slot = SLOT[id]
    if not slot or variant == "negative" or held(state, id) then return nil end
    local occ, mate = {}, partner(id)
    for _, o in ipairs(Body.occupants(state, slot)) do
        if o ~= mate and partner(o) ~= id then occ[#occ + 1] = o end
    end
    if #occ < Body.capacity(state, slot) then return nil end
    local best, bestT
    for _, o in ipairs(occ) do
        local t = (state.tiers and state.tiers[o]) or 1
        if not bestT or t < bestT then best, bestT = o, t end
    end
    return best
end

return Body
