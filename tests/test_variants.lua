-- Card variants and levelled-up cards (the user's playtest notes,
-- 2026-11-29): an offered card can come shiny, foil, holographic or negative,
-- each making its item stronger (foil adds damage, holographic growth, and a
-- negative card is free), and a rarer card can come already levelled up.
local Game = require("game")
local Cards = require("cards")
local Pool = require("pool")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at its first pick, offered id as variant v at tier.
local function offered(id, v, tier)
    local g = Game.new({ seed = 3 })
    g:keypressed("return")
    H.toDraft(g, { id }, 1)
    g.draft.variants, g.draft.tiers = { v }, { tier or 1 }
    return g
end

return {
    ["variants come at their odds, the rarest first"] = function(t)
        local rng = RNG.new(11)
        local n, seen = 120000, {}
        for _ = 1, n do
            local v = Pool.rollVariant(rng)
            if v then seen[v] = (seen[v] or 0) + 1 end
        end
        for _, v in ipairs(Pool.VARIANT_CHANCE) do
            local want = n * v[2]
            t.near(seen[v[1]] or 0, want, want * 0.12, v[1] .. " about 1 in " .. math.floor(1 / v[2] + 0.5))
        end
    end,

    ["rarer cards can come levelled up; commons never"] = function(t)
        local rng = RNG.new(4)
        local tiers = { common = {}, rare = {}, epic = {} }
        for _ = 1, 4000 do
            for rarity, id in pairs({ common = "venom_glands", rare = "glow_decoy", epic = "razor_fins" }) do
                local k = Pool.rollTier(rng, id)
                tiers[rarity][k] = (tiers[rarity][k] or 0) + 1
            end
        end
        t.eq(tiers.common[1], 4000, "a common is always tier I")
        t.ok((tiers.rare[2] or 0) > 400 and not tiers.rare[3], "a rare comes at II about 15% of the time")
        t.ok((tiers.epic[3] or 0) > 100 and (tiers.epic[2] or 0) > 600, "an epic at II, or even III")
    end,

    ["a levelled-up card is taken at its tier"] = function(t)
        local g = offered("bitter_bile", nil, 3)
        g:draftPick(1)
        t.eq(Pool.tier(g, "bitter_bile"), 3)
    end,

    -- The variants as stat buffs while grown (the owner's picks, 2026-12-02):
    -- Glowing +20% damage, Nacre +1 chitin layer, Iridescent +20% meat; the
    -- card itself no stronger. Abyssal keeps its slot (below).
    ["a variant is a stat buff while its card is grown"] = function(t)
        local base = offered("bone_shards", nil)
        base:draftPick(1)
        local g = offered("bone_shards", "shiny")
        g:draftPick(1)
        t.near(g.stats.damage, base.stats.damage * 1.2 / 1, 1e-9, "Glowing: +20% damage")
        t.eq(Cards.power(g, "bone_shards"), 1, "the card itself no stronger")
        local n = offered("bone_shards", "foil")
        n:draftPick(1)
        t.eq(n.stats.shieldMax, base.stats.shieldMax + 1, "Nacre: +1 chitin layer")
        t.eq(n.shields, base.shields + 1, "arriving filled")
        local m = offered("bone_shards", "holo")
        m:draftPick(1)
        t.near(m.stats.meatMult, base.stats.meatMult * 1.2, 1e-9, "Iridescent: +20% meat")
        -- Sold (gone), its buff goes with it.
        m.items.bone_shards = nil
        local mods = Game.upgradeMods(m)
        t.near(Game.deriveStats(mods, m).meatMult, base.stats.meatMult, 1e-9, "not grown: no buff")
    end,

    -- No variant raises its card's tier or counts twice for its family any
    -- more (the owner's pick, 2026-12-02); Abyssal still takes no slot.
    ["a Nacre card arrives at its own tier"] = function(t)
        local g = Game.new({ seed = 3 })
        g:keypressed("return")
        local rollVariant, rollTier = Pool.rollVariant, Pool.rollTier
        Pool.rollTier = function() return 1 end
        Pool.rollVariant = function() return "foil" end
        local d = { offers = { "bitter_bile" } }
        Game.dressOffers(g, d)
        Pool.rollVariant = function() return nil end
        local plain = { offers = { "bitter_bile" } }
        Game.dressOffers(g, plain)
        Pool.rollVariant, Pool.rollTier = rollVariant, rollTier
        t.eq(d.tiers[1], 1, "Nacre: I")
        t.eq(plain.tiers[1], 1, "plain: I")
    end,

    ["an Iridescent card counts once toward its family's rank"] = function(t)
        local g = offered("caustic_spit", "holo")
        g:draftPick(1)
        t.eq(g.ranks.ACID, 1, "one Acid card, rank 1")
    end,

    ["a negative card takes no slot: it grows beside the slot's card"] = function(t)
        local function second(g, v)
            H.calmTide(g)
            g.mode, g.levelsBanked, g.bossPickDue = "draft", 1, false
            g.draft = { kind = "item", offers = { "quill_trail" }, variants = { v }, tiers = { 1 } }
            g.wave = g.wave - 1
            g:draftPick(1)
            return g
        end
        -- (Two places a part: the Fins full with Acid Wake and Glow Decoy.)
        local function full()
            local g = offered("acid_wake")
            g:draftPick(1)
            H.calmTide(g)
            g.mode, g.levelsBanked, g.bossPickDue = "draft", 1, false
            g.draft = { kind = "item", offers = { "glow_decoy" }, variants = {}, tiers = { 1 } }
            g.wave = g.wave - 1
            g:draftPick(1)
            return g
        end
        local g = full()
        second(g, "negative")
        t.ok(Pool.held(g, "acid_wake") and Pool.held(g, "glow_decoy") and Pool.held(g, "quill_trail"), "three Fins grown")
        local p = full()
        second(p, nil)
        t.ok(Pool.held(p, "quill_trail") and not Pool.held(p, "acid_wake"), "an ordinary one replaces")
    end,

    ["the run keeps what variants it took"] = function(t)
        local g = offered("tapeworm", "holo")
        g:draftPick(1)
        t.eq(#g.run.variants, 1)
        t.eq(g.run.variants[1].id, "tapeworm"); t.eq(g.run.variants[1].variant, "holo")
    end,
}
