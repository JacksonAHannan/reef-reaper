-- Reef Reaper -- the body: organ slots (the item overhaul, phase 3:
-- research/item-overhaul.md 4.2 and 4.9; the owner's answers in
-- research/design-review.md, batches 11-12). Pure Lua: no LOVE calls.
--
-- Every slot card goes in one organ: Maw (your attack), Spine (its shape),
-- Fins (what your dash does or leaves), Gills (what circles you), Eyes (what
-- your hits single out), Belly (what kills and eating do), Hide (what
-- happens when your chitin cracks), Heart (one big pulse) or Crest (a
-- keystone). Spine, Eyes and Belly came with the owner's system (2026-11-30;
-- research/body-system.md): the old passives that change behaviour; the
-- pure numbers became stat buffs (statbuffs.lua). A slot holds
-- one card; taking a card for a full slot replaces the old one, and the new
-- card inherits its tier (the owner: "The new card inherits the old card's
-- tier"). Passives (every other card) have no slot and no limit.
--   * Maw, Spine, Fins, Gills and Belly are open from the start; Hide and
--     Eyes open after the first boss (the first molt), Heart after the
--     second; the molt pick offers cards for the slots just opened.
--   * Twin Maws grows a second Maw: two Maw cards at once.
--   * A negative card takes no slot: it sits beside the slot's card.
--   * The first two picks of a run offer slot cards only (Maw, Fins, Gills).
--   * A card never replaces its own evolution partner: the two halves of an
--     evolution share the organ (Razor Wake's are both Fins), until the
--     evolutions are redesigned (the overhaul's phase 5).

local Upgrades = require("upgrades")
local Items = require("items")
local Cards = require("cards")

local Body = {}

Body.ORDER = { "MAW", "SPINE", "FINS", "GILLS", "EYES", "BELLY", "HIDE", "HEART", "CREST" }
Body.NAME = { MAW = "Maw", SPINE = "Spine", FINS = "Fins", GILLS = "Gills", EYES = "Eyes", BELLY = "Belly",
              HIDE = "Hide", HEART = "Heart", CREST = "Crest" }
Body.OPENING = { MAW = true, SPINE = true, FINS = true, GILLS = true, BELLY = true }   -- open from the start
Body.MOLT_OPENS = { { "HIDE", "EYES" }, { "HEART" } }           -- the first and second molts open these
Body.FIRST_PICKS = 2                                             -- picks that offer slot cards only

-- The parts' cards (cards.lua), in its order.
Body.MEMBERS = {}
for _, slot in ipairs(Body.ORDER) do Body.MEMBERS[slot] = {} end
for _, id in ipairs(Cards.ORDER) do
    local list = Body.MEMBERS[Cards.DEFS[id].part]
    if list then list[#list + 1] = id end
end

-- A card's slot, or nil for an id that is not a card.
function Body.slot(id)
    local d = Cards.DEFS[id]
    return d and d.part or nil
end

local function held(state, id)
    if state.upgrades and (state.upgrades[id] or 0) > 0 then return true end
    return (state.items and state.items[id]) and true or false
end

-- Whether a slot is open: the opening ones and Crest always; Hide and Eyes
-- after the first boss, Heart after the second (state.run.bosses).
function Body.isOpen(state, slot)
    if not slot or Body.OPENING[slot] or slot == "CREST" then return true end
    local bosses = (state.run and state.run.bosses) or 0
    for k, list in ipairs(Body.MOLT_OPENS) do
        for _, s in ipairs(list) do
            if s == slot then return bosses >= k end
        end
    end
    return true
end

-- How many cards a slot holds: one, two Maws with Twin Maws.
function Body.capacity(state, slot)
    if slot == "MAW" and Cards.live("twin_cannons") then          -- the keystone: 2 Maws, 3 at III
        local n = state.items and state.items.twin_cannons
        if n then return n >= 3 and 3 or 2 end
        return 1
    end
    if slot == "MAW" and held(state, "twin_cannons") then return 2 end
    return 1
end

-- The cards in a slot that take it up (a negative card does not), in the
-- order they were taken (state.run.picks), then any others.
function Body.occupants(state, slot)
    local out, seen = {}, {}
    local function add(id)
        if not seen[id] and Body.slot(id) == slot and held(state, id)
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
    local slot = Body.slot(id)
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
