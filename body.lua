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
-- two cards (Body.PLACES); taking a card for a full slot replaces one, and
-- the new card inherits its tier (the owner: "The new card inherits the old
-- card's tier").
--   * Maw, Spine, Fins, Gills and Belly are open from the start; Hide and
--     Eyes open after the first boss (the first molt), Heart after the
--     second; the molt pick offers cards for the slots just opened.
--   * Twin Maws grows another Maw (two more at III).
--   * A negative card takes no slot: it sits beside the slot's card.
--   * The first two picks of a run offer slot cards only (Maw, Fins, Gills).

local Cards = require("cards")

local Body = {}

Body.ORDER = { "MAW", "SPINE", "FINS", "GILLS", "EYES", "BELLY", "HIDE", "HEART", "CREST" }
Body.NAME = { MAW = "Maw", SPINE = "Spine", FINS = "Fins", GILLS = "Gills", EYES = "Eyes", BELLY = "Belly",
              HIDE = "Hide", HEART = "Heart", CREST = "Crest" }
Body.OPENING = { MAW = true, SPINE = true, FINS = true, GILLS = true, BELLY = true }   -- open from the start
-- Each part's job (the systems synthesis, 2026-12-02, the owner's pick: a
-- card belongs in the part whose job it does; the audit then found only the
-- Crest's flashes off theirs, since moved).
Body.JOB = {
    MAW = "The marks your attack leaves on fish, and the Jaw. Each card past the first: +1 glob, Jaw or bite, or +20% glow.",
    SPINE = "Your attack's shape.",
    FINS = "What your dash does. Each card grown here: +1 dash.",
    GILLS = "Companions and orbiters that fight beside you.",
    EYES = "Payoffs that read marks, and stances.",
    BELLY = "Kills and eating.",
    HIDE = "Cracks and defence.",
    HEART = "Pulses on a clock.",
    CREST = "Rules: keystones, and your families' crests and banners.",
}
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

-- How many cards are grown in a slot (a negative card too: it is grown
-- there, though it takes no place).
function Body.grown(state, slot)
    local n = 0
    for id in pairs(state.items or {}) do
        if Body.slot(id) == slot then n = n + 1 end
    end
    return n
end

-- How many cards a slot holds: two (the owner, 2026-11-30: "double the
-- amount of body slots per creature"); Twin Maws, one more Maw, two at III.
Body.PLACES = 2
function Body.capacity(state, slot)
    local more = require("fuse").places(state, slot)            -- (a fused pair takes one place)
    local n = slot == "MAW" and state.items and state.items.twin_cannons
    if n then return Body.PLACES + (n >= 3 and 2 or 1) + more end
    return Body.PLACES + more
end

-- How many Maws the creature attacks with (the owner, 2026-12-04: "adding a
-- maw part adds a glob source (ie two maws = old double shot, three maws =
-- old fan shot)"; their picks: each Maw card, a fused pair one, at least
-- one; 2026-12-05: an Abyssal one counts too, though it takes no place, as
-- an Abyssal Fins card adds its dash). A spitter's globs, the Moray's Jaws,
-- the Tiger's bites a dash; the Anglerfish's glow grows instead (game.lua
-- MAW_GLOW).
function Body.maws(state)
    local n = Body.grown(state, "MAW") - require("fuse").places(state, "MAW")
    return math.max(1, n)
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
    for id in pairs(state.items or {}) do add(id) end
    return out
end

-- The card that taking id (with variant) would replace, or nil: when its
-- slot is full, the lowest tier there (the earliest taken on a tie).
function Body.replaces(state, id, variant)
    local slot = Body.slot(id)
    if not slot or variant == "negative" or held(state, id) then return nil end
    local occ = Body.occupants(state, slot)
    if #occ < Body.capacity(state, slot) then return nil end
    local best, bestT
    local Fuse = require("fuse")
    for _, o in ipairs(occ) do
        local t = (state.tiers and state.tiers[o]) or 1
        -- (A fused card is one combined card with its partner: never the
        -- one that makes room.)
        if not Fuse.ofCard(state, o) and (not bestT or t < bestT) then best, bestT = o, t end
    end
    return best
end

return Body
