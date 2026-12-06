-- Chitin across the shop (game.lua applyUpgrades). Found in a QA sweep
-- (2026-12-05): a card that gives a layer, moved to the tray and back, came
-- back filled, so any shop healed the run to full for nothing, and a sale
-- left more chitin than the most.
local Game = require("game")
local Pool = require("pool")
local H = love.filesystem.load("helpers.lua")()

local A, B = "nacre_throat", "pearl_spit"       -- two SHELL cards: rank 2, a layer more

-- A run in its first shop with ids grown (variant: for each of them).
local function grown(ids, variant)
    local g = H.started(5)
    H.toDraft(g, nil, 0)
    for _, id in ipairs(ids) do
        Pool.take(g, id)
        g.variants[id] = variant
    end
    Game.applyUpgrades(g)
    g.shields = g.stats.shieldMax
    g.tray = {}
    return g
end

local function chitin(g) return g.shields .. "/" .. g.stats.shieldMax end

local function roundTrip(t, g, id)
    t.ok(g:shopToTray(id), "into the tray")
    local away = chitin(g)
    t.ok(g:shopFromTray(#g.tray), "grown again")
    return away
end

return {
    ["a card moved to the tray and back mends no chitin"] = function(t)
        local g = grown({ A, B })
        local most = g.stats.shieldMax
        for _, hurt in ipairs({ 0, 1, most }) do
            g.shields = hurt
            for _ = 1, 3 do
                local away = roundTrip(t, g, A)
                t.eq(away, math.min(hurt, most - 1) .. "/" .. (most - 1), "the empty layer goes first")
                t.eq(chitin(g), hurt .. "/" .. most, "back as it left")
            end
        end
    end,

    ["selling a card of chitin leaves no more than there is room for"] = function(t)
        local g = grown({ A, B }, "foil")                  -- Nacre: a layer each, and the rank's
        local most = g.stats.shieldMax
        t.ok(most >= 4, "layers to lose: " .. most)
        t.ok(g:shopSell(A))
        t.eq(g.shields, g.stats.shieldMax, "full stays full, never over: " .. chitin(g))
        t.ok(g:shopSell(B))
        t.eq(g.shields, g.stats.shieldMax, chitin(g))
    end,

    ["a spare layer over the most is kept when a card goes"] = function(t)
        local g = grown({ A, B })
        local most = g.stats.shieldMax
        g.shields = most + 1
        t.ok(g:shopSell(A))
        t.eq(g.shields, g.stats.shieldMax + 1, chitin(g))
    end,

    ["a level's shell arrives filled, and leaves a bare layer bare"] = function(t)
        local g = grown({ A, B })
        g.shields = 0
        t.ok(g:shopToTray(A))                              -- (one empty layer given up)
        g.levelsBanked = 1
        g:shopGrow()
        t.eq(g.draft and g.draft.kind, "stat")
        g.draft.offers = { "shell" }
        local before = g.stats.shieldMax
        t.ok(g:draftPick(1))
        t.eq(g.stats.shieldMax, before + 1)
        t.eq(g.shields, 1, "the new layer is filled")
        t.ok(g:shopFromTray(#g.tray))
        t.eq(g.shields, 1, "the one given up comes back empty")
    end,

    ["HUNT AGAIN owes no bare layer"] = function(t)
        local g = grown({ A, B })
        g.shields = 0
        t.ok(g:shopToTray(A))
        g.mode = "gameover"
        g:keypressed("return")
        t.eq(g.mode, "playing")
        t.eq(g.layersBare, nil)
        t.eq(g.shields, g.stats.shieldMax)
    end,
}
