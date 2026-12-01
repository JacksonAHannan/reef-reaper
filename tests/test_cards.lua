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

local function texts(def)
    local out = {}
    for _, t in ipairs(def.text) do out[#out + 1] = t end
    for _, list in pairs(def.alt or {}) do
        for _, t in ipairs(list) do out[#out + 1] = t end
    end
    return out
end

-- Run fn with part live (restored after, even on a failure).
local function withLive(part, fn)
    local was = Cards.LIVE[part]
    Cards.setLive(part, true)
    local ok, err = pcall(fn)
    Cards.setLive(part, was)
    if not ok then error(err, 0) end
end

return {
    -- Phase D goes part by part: a live part's new cards replace its old
    -- ones in the pool, the body and the families; the old ones retire.
    ["a part going live swaps its cards in the pool, the body and the families, and back"] = function(t)
        local Pool = require("pool")
        local Body = require("body")
        local Families = require("families")
        local function inOrder(id)
            for _, x in ipairs(Pool.ORDER) do if x == id then return true end end
            return false
        end
        H.withOld(function()                     -- (the old set: Acid Jet in the old Maw)
        local was = Cards.LIVE.MAW
        Cards.setLive("MAW", false)
        t.ok(not inOrder("caustic_spit"), "not live: the new Maw card is not in the pool")
        t.ok(inOrder("acid_jet") and Body.slot("acid_jet") == "MAW", "the old Maw's Acid Jet is")
        withLive("MAW", function()
            t.ok(inOrder("caustic_spit"), "live: in the pool")
            t.eq(Body.slot("caustic_spit"), "MAW")
            t.eq(Pool.source("caustic_spit"), "card")
            t.eq(Families.of("caustic_spit"), "ACID")
            t.eq(#Body.MEMBERS.MAW, 12, "the Maw's twelve")
            t.ok(Body.retired("acid_jet") and not inOrder("acid_jet"), "the old Maw cards retire")
            t.eq(Pool.def("venom_glands").part, "MAW", "a returning id reads its new card")
            local H = love.filesystem.load("helpers.lua")()
            local g = H.started(1, "glass_medusa")
            Pool.take(g, "venom_glands")
            t.ok(Pool.held(g, "venom_glands") and Pool.tier(g, "venom_glands") == 1, "taken, at I")
            t.eq(Pool.text("venom_glands", "glass_medusa", 1), Cards.DEFS.venom_glands.alt.glass_medusa[1], "the Medusa's own text")
            t.ok(Pool.upgrade(g, "venom_glands")); t.eq(Pool.tier(g, "venom_glands"), 2)
            local offered = {}
            for _ = 1, 30 do
                for _, id in ipairs(Pool.offer(g.draftRng, g, 4, { slot = "MAW" })) do offered[id] = true end
            end
            for id in pairs(offered) do
                t.ok(not Body.retired(id), "never a retired card: " .. id)
                t.ok(Cards.forCreature(id, "glass_medusa") or not Cards.live(id), "only cards for the Medusa: " .. id)
            end
        end)
        t.ok(not inOrder("caustic_spit") and inOrder("acid_jet"), "and back")
        t.eq(Body.slot("acid_jet"), "MAW")
        t.eq(#Body.MEMBERS.MAW, 15, "the old Maw's fifteen")
        Cards.setLive("MAW", was)
        end)
    end,

    ["106 cards, each once: 12 in every open part and 10 keystones in the Crest"] = function(t)
        local n, seen, byPart = 0, {}, {}
        each(function(id, def)
            n = n + 1
            t.ok(def, "a definition for " .. id)
            t.ok(not seen[id], "once: " .. id); seen[id] = true
            byPart[def.part] = (byPart[def.part] or 0) + 1
        end)
        t.eq(n, 106)
        for id in pairs(Cards.DEFS) do t.ok(seen[id], "in the order: " .. id) end
        for _, p in ipairs(OPEN) do t.eq(byPart[p], 12, p) end
        t.eq(byPart.CREST, 10, "CREST")
    end,

    ["rarities: 46 common, 32 rare, 18 epic, 10 keystones (the Crest's)"] = function(t)
        local n = {}
        each(function(id, def)
            n[def.rarity] = (n[def.rarity] or 0) + 1
            t.eq(def.keystone == true, def.rarity == "keystone", id)
            if def.keystone then t.eq(def.part, "CREST", id .. " is a keystone in the Crest") end
        end)
        t.eq(n.common, 46); t.eq(n.rare, 32); t.eq(n.epic, 18); t.eq(n.keystone, 10)
    end,

    ["every family has one or two cards in every part; only Twin Maws has none"] = function(t)
        local count = {}
        each(function(id, def)
            if not def.family then
                t.eq(id, "twin_cannons", "the one card with no family")
                return
            end
            for _, f in ipairs({ def.family, def.bridge }) do
                count[def.part] = count[def.part] or {}
                count[def.part][f] = (count[def.part][f] or 0) + 1
            end
        end)
        for _, p in ipairs(OPEN) do
            for _, f in ipairs(FAMILIES) do
                local n = count[p][f] or 0
                t.ok(n >= 1 and n <= 2, p .. " " .. f .. ": " .. n)
            end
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
            for c, list in pairs(def.alt or {}) do
                t.ok(Creatures.DEFS[c], id .. "'s own text for " .. c)
                t.eq(#list, 3, id .. ": three tiers for " .. c)
            end
            t.eq(#def.text, 3, id .. ": three tiers")
        end)
    end,

    ["at most 20 words a tier"] = function(t)
        each(function(id, def)
            for _, s in ipairs(texts(def)) do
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
            for _, s in ipairs(texts(def)) do
                t.ok(not s:lower():find("stun", 1, true), id .. " says paralyse: " .. s)
                for pct in s:gmatch("(%d+)%% [mh]") do               -- "% more", "% harder", "% hotter"
                    t.eq(tonumber(pct) % 10, 0, id .. ": " .. s)
                end
                for pct in s:gmatch("(%d+)%% damage") do t.eq(tonumber(pct) % 10, 0, id .. ": " .. s) end
            end
        end)
        t.ok(Cards.DEFS.sepia_spit.text[1]:find("can't aim", 1, true), "Ink's mark: they can't aim at you")
    end,
}
