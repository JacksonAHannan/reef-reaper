-- Reef Reaper -- item families (the item overhaul, phase 2:
-- research/item-overhaul.md 4.1, 4.4, 6 and 7; the owner's answers in
-- research/design-review.md, batches 11-13). Pure Lua: no LOVE calls.
--
-- Every item belongs to one family, or to Gut (neutral growth: no family).
-- A few bridge cards count for a second family too (the owner: "a bridge
-- card counts toward both families' ranks"). A family's rank is how many of
-- its cards a run has grown (a holographic card counts twice); at ranks 2, 4
-- and 6 it adds a rule (RANKS; 2, 3 and 4 while a part held one card, back to
-- 2, 4 and 6 with two a part: the owner, 2026-11-30). The ranks replace the old tag sets; the
-- rules that need the fish marks (phase 4) or the evolutions' move into
-- ranks (phase 5) come with those phases.
--
-- Offers draw a family first (pool.lua): the Build card from the families a
-- run holds, the Native card leaning to the creature's two native families,
-- the Wild card from any.

local Lang = require("lang")

local Families = {}

Families.ORDER = { "VENOM", "ACID", "LIGHT", "SPORE", "INK", "BLOOD", "SHELL" }
Families.GUT = "GUT"

-- Each creature's two native families (the owner: "as proposed").
Families.NATIVE = {
    spitfin = { "ACID", "INK" }, harpoon_eel = { "BLOOD", "INK" }, moray = { "BLOOD", "SHELL" },
    glass_medusa = { "VENOM", "LIGHT" }, deepshell = { "SHELL", "ACID" }, anglerfish = { "LIGHT", "SPORE" },
}
Families.NATIVE_LEAN = 1.5        -- the Native card weighs native families this much more

-- The water (the systems synthesis, phase 4, "Currents"; the owner's pick,
-- 2026-12-02): a run has WATER families in the water, its creature's two
-- natives and two drawn. The shop deals mostly from them and from families
-- grown; others weigh OUT_OF_WATER as much (about one card in six). The
-- water is the start's for the whole run: a tide no longer brings a family
-- in (the owner, 2026-12-05: a tide is danger against reward, and a route).
-- Pure: the rng and counts come in.
Families.WATER, Families.OUT_OF_WATER = 4, 0.25
-- aspect: a family the creature's aspect keeps in the water (the
-- Workshop's prestige opens it; the owner's pick, 2026-12-02), in place of
-- a drawn one.
function Families.rollWater(rng, creature, aspect)
    local water, inW = {}, {}
    for _, f in ipairs(Families.NATIVE[creature] or {}) do water[#water + 1] = f; inW[f] = true end
    if aspect and Families.inWater(Families.ORDER, aspect) and not inW[aspect] then water[#water + 1] = aspect; inW[aspect] = true end
    local rest = {}
    for _, f in ipairs(Families.ORDER) do if not inW[f] then rest[#rest + 1] = f end end
    while #water < Families.WATER and #rest > 0 do
        local k = math.floor(rng:random() * #rest) + 1
        water[#water + 1] = table.remove(rest, k)
    end
    return water
end
-- The families a creature's aspect may keep in the water: those not
-- native to it, in ORDER.
function Families.aspectChoices(creature)
    local native, out = {}, {}
    for _, f in ipairs(Families.NATIVE[creature] or {}) do native[f] = true end
    for _, f in ipairs(Families.ORDER) do if not native[f] then out[#out + 1] = f end end
    return out
end

function Families.inWater(water, fam)
    for _, f in ipairs(water or {}) do if f == fam then return true end end
    return false
end

-- A family's name: lang/en.lua "family.<id>.name" (fam itself if it has none).
function Families.name(fam)
    local k = "family." .. fam:lower() .. ".name"
    return Lang.has(k) and Lang.t(k) or fam
end

-- The rank rules: [family][2|4|6], each { family, step }, its name and words
-- in lang/en.lua ("family.<id>.rank.<step>.name" and ".text": rankName and
-- rankText). (Acid 4 and 6, Light 6, Spore 4 and 6, Shell 4: the owner's
-- picks, 2026-12-01, from research/item-rework-study.md, local. Ink's:
-- clouds and cover, the owner's rework, 2026-12-04: research/ink-rework.md,
-- local; ink.lua. Ink takes enemy shots, which become yours, and hides you.
-- Were Deep Ink, Phantom and Spreading Ink.) The rest
-- (research/item-overhaul.md 4.4) need the marks or the evolutions' move.
Families.RANK_STEPS = { 2, 4, 6 }
Families.RANKS = {}
for _, fam in ipairs(Families.ORDER) do
    Families.RANKS[fam] = {}
    for _, step in ipairs(Families.RANK_STEPS) do Families.RANKS[fam][step] = { family = fam, step = step } end
end
function Families.rankName(r) return Lang.t("family." .. r.family:lower() .. ".rank." .. r.step .. ".name") end
-- (creature: its own words when it has them, ".alt.<creature>": the Tiger's
-- and the Anglerfish's Coral Crown, W74.)
function Families.rankText(r, creature)
    local k = "family." .. r.family:lower() .. ".rank." .. r.step
    if creature and Lang.has(k .. ".alt." .. creature) then return Lang.t(k .. ".alt." .. creature) end
    return Lang.t(k .. ".text")
end

-- A family's bonus for each of its cards of one rarity grown, whatever the
-- tier (traits.lua Traits.mods). Venom's (the owner, 2026-12-05: "get rid of
-- poison upgrades for all creatures other than Medusa. Have the venom class
-- give 10% to poison for common cards so that other creatures can still
-- build poison"; the Venomous stat pick is back for the others since
-- 2026-12-08, once a Venom card is grown: statbuffs.lua):
-- each common Venom card grown, +10% chance a hit poisons (summed, no cap:
-- from 100% every hit poisons; the glow at half, as Venomous is:
-- statbuffs.lua onHit). A creature whose own hits poison (the Glass Medusa)
-- gets +10% poison damage instead, every poison of hers (stats.poisonMul).
-- (Every creature but her had both until the owner's pick the same day,
-- after the doubled poison measured on a Spitfin: the chance alone; and
-- for her, "Get rid of chance for medusa and replace it with damage".) Its
-- words (Families.each, lang/en.lua "family.<id>.each.*"): text, the rule;
-- stinger, that creature's; note, where no creature is in view (a family's
-- inspect); short, the Collection's note under its grid (its panel is full
-- with the ranks).
Families.EACH = {
    VENOM = { rarity = "common", chance = 0.10, damage = 0.10 },
}

-- One of fam's EACH words: "text", "stinger", "note" or "short".
function Families.each(fam, part) return Lang.t("family." .. fam:lower() .. ".each." .. part) end

-- How many cards the run has grown that earn fam's EACH bonus (items: the
-- run's grown cards, id -> tier).
function Families.eachCount(fam, items)
    local E = Families.EACH[fam]
    if not E then return 0 end
    local Cards, n = require("cards"), 0
    for id in pairs(items or {}) do
        local d = Cards.DEFS[id]
        if d and d.family == fam and (d.rarity or "common") == E.rarity then n = n + 1 end
    end
    return n
end

-- An item's family ("GUT" for the neutral growth cards), or nil for an id
-- that is not an item.
function Families.of(id)
    local d = require("cards").DEFS[id]
    if d then return d.family or Families.GUT end                   -- (Twin Maws: none; a trophy is in no family)
    return nil
end

-- The families an item counts for: its own, and a bridge's second. Gut
-- counts for none.
-- (Kept per id: the performance pass, 2026-12-04, found the shop making a
-- new list 137 times a frame. The list is shared: never change it.)
local LISTS = {}
function Families.list(id)
    local l = LISTS[id]
    if l then return l end
    local d = require("cards").DEFS[id]
    if not (d and d.family) then l = {}
    else l = d.bridge and { d.family, d.bridge } or { d.family } end
    LISTS[id] = l
    return l
end

-- How many cards of each family the run has grown (a card whose variant
-- doubles counts twice: Cards.doubles, a Glowing one since 2026-12-08).
-- held(id) answers whether the run holds it; variants maps id -> variant.
function Families.counts(heldIds, variants)
    local n = {}
    for _, id in ipairs(heldIds) do
        local w = require("cards").doubles(variants and variants[id]) and 2 or 1    -- (a Glowing card counts twice)
        for _, f in ipairs(Families.list(id)) do n[f] = (n[f] or 0) + w end
    end
    return n
end

-- The next rank step above count c that has a rule, or nil.
function Families.nextRule(fam, c)
    local R = Families.RANKS[fam] or {}
    for _, step in ipairs(Families.RANK_STEPS) do
        if c < step and R[step] then return step, R[step] end
    end
    return nil
end

-- The next rank step above count c (rule or not), for "2/4" progress.
function Families.nextStep(c)
    for _, step in ipairs(Families.RANK_STEPS) do
        if c < step then return step end
    end
    return nil
end

-- The families' colours for colour-blind players (2026-12-05, the owner's
-- list for 1.0: a colourblind option). The standard colours (main.lua
-- ui.TAG_COLOR) fail the dataviz validator on the game's navy (#101629):
-- Spore's lime and Light's amber are one colour to a deuteranope (OKLab
-- Delta E 0.6) and Acid and Spore are near even to full colour vision (7.2,
-- under the floor of 15). These were searched in OKLCH (each family kept
-- near its own hue where it could be; Light kept bright) and scored by the
-- validator: every pair at least 14.2 apart under deutan and protan, 7.6
-- under tritan (legal with the families' names beside them, as on every
-- badge and card), 19.4 to full colour vision, all at least 3:1 on the
-- navy. Shell stays ivory. RGB 0..1.
Families.COLOURBLIND = {
    VENOM = { 0.569, 0.420, 0.565 },   -- #916B90 mauve
    ACID = { 0.247, 0.765, 0.675 },    -- #3FC3AC teal
    LIGHT = { 0.827, 0.827, 0.000 },   -- #D3D300 yellow
    SPORE = { 0.875, 0.514, 0.078 },   -- #DF8314 orange
    INK = { 0.102, 0.573, 1.000 },     -- #1A92FF blue
    BLOOD = { 0.831, 0.031, 0.118 },   -- #D4081E red
    SHELL = { 0.929, 0.941, 0.875 },   -- #EDF0DF ivory
}

return Families
