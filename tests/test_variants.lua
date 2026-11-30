-- Card variants and levelled-up cards (the user's playtest notes,
-- 2026-11-29): an offered card can come shiny, foil, holographic or negative,
-- each making its item stronger (foil adds damage, holographic growth, and a
-- negative card is free), and a rarer card can come already levelled up.
local Game = require("game")
local Pool = require("pool")
local Items = require("items")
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
            for rarity, id in pairs({ common = "barbed_tongue", rare = "tapeworm", epic = "king_esca" }) do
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

    ["a variant makes its item stronger: its stat bonuses"] = function(t)
        local plain = offered("bitter_bile")
        plain:draftPick(1)
        local shiny = offered("bitter_bile", "shiny")
        shiny:draftPick(1)
        t.eq(shiny.variants.bitter_bile, "shiny")
        local B = Stats.BASE.damage
        local bonus = plain.stats.damage / B - 1
        t.near(shiny.stats.damage / B - 1, bonus * Items.VARIANT_POWER, 1e-9, "Bitter Bile's +50% is +62.5%")
        -- Counts stay whole: a shiny Molt Husk still adds one layer.
        local husk = offered("molt_husk", "shiny")
        husk:draftPick(1)
        t.eq(husk.stats.shieldMax, Stats.BASE.shieldMax + 1)
    end,

    ["a variant makes its item stronger: its damage"] = function(t)
        local g = offered("bone_shards", "shiny")
        g:draftPick(1)
        t.eq(Items.power(g, "bone_shards"), Items.VARIANT_POWER)
        t.eq(Items.power(g, "molt_husk"), 1, "only the variant item")
    end,

    ["foil adds damage, holographic growth, while held"] = function(t)
        local function stats(v)
            local g = offered("lure_light", v)
            g:draftPick(1)
            return g.stats
        end
        local plain, foil, holo = stats(nil), stats("foil"), stats("holo")
        t.near(foil.damage, plain.damage * Items.VARIANTS.foil.damage, 1e-9, "foil: +10% damage")
        t.near(holo.meatMult, plain.meatMult * Items.VARIANTS.holo.growth, 1e-9, "holographic: +15% growth")
    end,

    ["a negative card is free: the pick is not spent"] = function(t)
        local g = offered("bitter_bile", "negative")
        local banked = g.levelsBanked
        g:draftPick(1)
        t.ok(g.items.bitter_bile, "taken")
        t.eq(g.levelsBanked, banked, "the level is still banked")
        t.eq(g.mode, "draft", "and another pick opens")
        local p = offered("bitter_bile")
        p:draftPick(1)
        t.eq(p.levelsBanked, banked - 1, "an ordinary card spends it")
    end,

    ["the run keeps what variants it took"] = function(t)
        local g = offered("tapeworm", "holo")
        g:draftPick(1)
        t.eq(#g.run.variants, 1)
        t.eq(g.run.variants[1].id, "tapeworm"); t.eq(g.run.variants[1].variant, "holo")
    end,
}
