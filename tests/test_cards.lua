-- The new card set (cards.lua; the UI and item overhaul, phase D), as data:
-- the shape the reviewed draft promised (research/card-set.md, local) and
-- the owner's rules (2026-11-30): "paralyse" everywhere, inked fish can't
-- aim, damage in 10% steps, at most 20 words a tier.
local Cards = require("cards")
local H = love.filesystem.load("helpers.lua")()
local Creatures = require("creatures")

local OPEN = { "MAW", "SPINE", "FINS", "GILLS", "EYES", "BELLY", "HIDE", "HEART" }
local FAMILIES = { "VENOM", "ACID", "LIGHT", "SPORE", "INK", "BLOOD", "SHELL" }

local function each(fn)
    for _, id in ipairs(Cards.ORDER) do fn(id, Cards.DEFS[id]) end
end

-- Every text card id shows: each tier's, for no creature and for each.
local function texts(id)
    local Pool = require("pool")
    local out = {}
    for k = 1, 3 do
        out[#out + 1] = Pool.text(id, nil, k)
        for _, c in ipairs(Creatures.ORDER) do out[#out + 1] = Pool.text(id, c, k) end
    end
    return out
end

local function tiers(id)                -- (a card's texts in lang/en.lua: "card.<id>.text.<tier>")
    local n = 0
    while require("lang").has("card." .. id .. ".text." .. (n + 1)) do n = n + 1 end
    return n
end

-- The creatures with their own text for card id, and how many tiers each.
local function ownTexts(id)
    local out = {}
    for key in pairs(require("lang").data("en").strings) do
        local owner, c = key:match("^card%.([%w_]+)%.alt%.([%w_]+)%.%d$")
        if owner == id then out[c] = (out[c] or 0) + 1 end
    end
    return out
end

local function withLive(_, fn) fn() end   -- (every part is on the new cards)

return {
    -- Phase D goes part by part: a live part's new cards replace its old
    -- ones in the pool, the body and the families; the old ones retire.

    ["106 cards, each once: 12 in every open part and 10 keystones in the Crest; the expansion's 14 a part"] = function(t)
        local n, seen, byPart, more = 0, {}, {}, {}
        each(function(id, def)
            t.ok(def, "a definition for " .. id)
            t.ok(not seen[id], "once: " .. id); seen[id] = true
            if def.more then
                more[def.part] = (more[def.part] or 0) + 1
            elseif not def.crestShop then
                n = n + 1
                byPart[def.part] = (byPart[def.part] or 0) + 1
            end
        end)
        t.eq(n, 106)
        for id in pairs(Cards.DEFS) do t.ok(seen[id], "in the order: " .. id) end
        for _, p in ipairs(OPEN) do t.eq(byPart[p], 12, p) end
        t.eq(byPart.CREST, 10, "CREST")
        -- The expansion (2026-11-30) lands part by part: 14 in a part, or none yet.
        for p, k in pairs(more) do t.eq(k, 14, "the expansion's " .. p) end
    end,

    ["rarities: 46 common, 32 rare, 18 epic, 10 keystones (the Crest's)"] = function(t)
        local n, more = {}, {}
        each(function(id, def)
            if def.more then
                more[def.part] = more[def.part] or {}
                more[def.part][def.rarity] = (more[def.part][def.rarity] or 0) + 1
            elseif def.crestShop then
                t.ok(def.rarity == "common" or def.rarity == "rare", id .. ": the shop's Crest is common or rare")
            else
                n[def.rarity] = (n[def.rarity] or 0) + 1
            end
            t.eq(def.keystone == true, def.rarity == "keystone", id)
            if def.keystone then t.eq(def.part, "CREST", id .. " is a keystone in the Crest") end
        end)
        t.eq(n.common, 46); t.eq(n.rare, 32); t.eq(n.epic, 18); t.eq(n.keystone, 10)
        -- The expansion: 7 common, 5 rare and 2 epic a part; the Crest's 14 keystones.
        for p, r in pairs(more) do
            if p == "CREST" then
                t.eq(r.keystone, 14, p)
            else
                t.eq(r.common, 7, p .. " common"); t.eq(r.rare, 5, p .. " rare"); t.eq(r.epic, 2, p .. " epic")
            end
        end
    end,

    -- The owner's picks (2026-12-02): the shop's Crest cards, two a family:
    -- a crest flash (common) and a banner (rare, from the family's rank 2).
    ["the shop's Crest: 14 cards, a common flash and a rare banner for every family"] = function(t)
        local by = {}
        each(function(id, def)
            if def.crestShop then
                t.eq(def.part, "CREST", id)
                t.ok(not def.keystone, id .. " is no keystone")
                by[def.family] = by[def.family] or {}
                by[def.family][def.rarity] = (by[def.family][def.rarity] or 0) + 1
                t.eq(def.needsRank, (def.rarity == "rare") and 2 or nil, id .. ": a banner needs rank 2")
            end
        end)
        for _, f in ipairs(FAMILIES) do
            t.eq(by[f] and by[f].common, 1, f .. " flash")
            t.eq(by[f] and by[f].rare, 1, f .. " banner")
        end
    end,

    ["every family has one or two cards in every part; only Twin Maws has none"] = function(t)
        local count, more = {}, {}
        each(function(id, def)
            if not def.family then
                t.eq(id, "twin_cannons", "the one card with no family")
                return
            end
            local into = def.more and more or count
            for _, f in ipairs({ def.family, def.bridge }) do
                into[def.part] = into[def.part] or {}
                into[def.part][f] = (into[def.part][f] or 0) + 1
            end
        end)
        for _, p in ipairs(OPEN) do
            for _, f in ipairs(FAMILIES) do
                local n = count[p][f] or 0
                t.ok(n >= 1 and n <= 2, p .. " " .. f .. ": " .. n)
            end
        end
        -- The expansion: two more for every family in every part it has reached.
        for p, fams in pairs(more) do
            for _, f in ipairs(FAMILIES) do t.eq(fams[f] or 0, 2, "the expansion's " .. p .. " " .. f) end
        end
    end,

    ["every creature has at least 6 cards it can use in every open part"] = function(t)
        for _, c in ipairs(Creatures.ORDER) do
            for _, p in ipairs(OPEN) do
                local n = 0
                each(function(id, def)
                    if def.part ~= p then return end
                    if def.creatures then
                        for _, x in ipairs(def.creatures) do if x == c then n = n + 1 end end
                    else
                        n = n + 1
                    end
                end)
                t.ok(n >= 6, c .. " in the " .. p .. ": " .. n)
            end
        end
    end,

    ["a card's creatures and its own texts name real creatures"] = function(t)
        each(function(id, def)
            for _, c in ipairs(def.creatures or {}) do t.ok(Creatures.DEFS[c], id .. ": " .. c) end
            for c, n in pairs(ownTexts(id)) do
                t.ok(Creatures.DEFS[c], id .. "'s own text for " .. c)
                t.eq(n, 3, id .. ": three tiers for " .. c)
            end
            t.eq(tiers(id), 3, id .. ": three tiers")
        end)
    end,

    ["at most 20 words a tier"] = function(t)
        each(function(id, def)
            for _, s in ipairs(texts(id)) do
                local n = 0
                for _ in s:gmatch("%S+") do n = n + 1 end
                t.ok(n <= 20, id .. " (" .. n .. " words): " .. s)
            end
        end)
    end,

    -- The owner's answers (2026-11-30): "paralyse" is the one word; inked fish
    -- can't aim at you; damage bonuses come in 10% steps.
    ["the owner's words and numbers: paralyse, can't aim, 10% steps"] = function(t)
        each(function(id, def)
            for _, s in ipairs(texts(id)) do
                t.ok(not s:lower():find("stun", 1, true), id .. " says paralyse: " .. s)
                for pct in s:gmatch("(%d+)%% [mh]") do               -- "% more", "% harder", "% hotter"
                    t.eq(tonumber(pct) % 10, 0, id .. ": " .. s)
                end
                for pct in s:gmatch("(%d+)%% damage") do t.eq(tonumber(pct) % 10, 0, id .. ": " .. s) end
            end
        end)
        -- (Ink's mark since Crossfire, the owner's pick, 2026-12-01; it was
        -- "they can't aim at you")
        t.ok(require("pool").text("sepia_spit", nil, 1):find("own school", 1, true), "Ink's mark: they fire on their own school")
    end,
}
