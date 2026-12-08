-- Chitin across the shop (game.lua applyUpgrades). Found in a QA sweep
-- (2026-12-05): a card that gives a layer, moved to the tray and back, came
-- back filled, so any shop healed the run to full for nothing, and a sale
-- left more chitin than the most. Since W70 broken chitin stays broken until
-- the shop mends it for meat, so a card moved out and back mends nothing
-- (health.lua Health.refit), health too.
local Game = require("game")
local Pool = require("pool")
local Health = require("health")
local H = love.filesystem.load("helpers.lua")()

local A, B = "nacre_throat", "pearl_spit"       -- two SHELL cards: rank 2, 10 chitin more

-- A run in its first shop with ids grown (variant: for each of them).
local function grown(ids, variant)
    local g = H.started(5)
    H.toDraft(g, nil, 0)
    for _, id in ipairs(ids) do
        Pool.take(g, id)
        g.variants[id] = variant
    end
    Game.applyUpgrades(g)
    H.whole(g)
    g.tray = {}
    return g
end

local function chitin(g) return g.chitin .. "/" .. g.stats.chitinMax end

local function roundTrip(t, g, id)
    t.ok(g:shopToTray(id), "into the tray")
    local away = chitin(g)
    t.ok(g:shopFromTray(#g.tray), "grown again")
    return away
end

return {
    ["a card moved to the tray and back mends no chitin and heals no health"] = function(t)
        local g = grown({ A, B })
        local most = g.stats.chitinMax
        for _, hurt in ipairs({ 0, 5, most }) do
            g.chitin, g.hp = hurt, 40
            for _ = 1, 3 do
                local now = g.chitin
                local away = roundTrip(t, g, A)
                t.eq(away, math.max(0, now - Health.LAYER) .. "/" .. (most - Health.LAYER), "the card takes its chitin filled")
                t.eq(g.chitin, now, "what was broken stays broken: " .. chitin(g))
                t.eq(g.stats.chitinMax, most, "back as it left")
                t.eq(g.hp, 40, "no health mended")
            end
        end
    end,

    ["selling a card of chitin leaves no more than there is room for"] = function(t)
        local g = grown({ A, B }, "foil")                  -- Nacre: chitin each, and the rank's
        local most = g.stats.chitinMax
        t.ok(most >= 4 * Health.LAYER, "chitin to lose: " .. most)
        t.ok(g:shopSell(A))
        t.eq(g.chitin, g.stats.chitinMax, "full stays full, never over: " .. chitin(g))
        t.ok(g:shopSell(B))
        t.eq(g.chitin, g.stats.chitinMax, chitin(g))
    end,

    ["a spare layer over the chitin is kept when a card goes"] = function(t)
        local g = grown({ A, B })
        g.spare = 1
        t.ok(g:shopSell(A))
        t.eq(g.spare, 1)
        t.eq(g.chitin, g.stats.chitinMax, chitin(g))
    end,

    ["a level's shell arrives grown"] = function(t)
        local g = grown({ A, B })
        g.chitin = 0
        g.levelsBanked = 1
        g:shopGrow()
        t.eq(g.draft and g.draft.kind, "stat")
        g.draft.offers = { "shell" }
        local before = g.stats.chitinMax
        t.ok(g:draftPick(1))
        t.eq(g.stats.chitinMax, before + Health.LAYER)
        t.eq(g.chitin, Health.LAYER, "the new chitin is grown")
    end,

    ["selling a card of chitin while broken keeps what is broken"] = function(t)
        local g = grown({ A, B }, "foil")
        g.chitin = g.stats.chitinMax - 5
        t.ok(g:shopSell(A))
        t.eq(g.chitin, g.stats.chitinMax - 5, "5 still broken: " .. chitin(g))
        t.eq(g.chitinDebt, nil)
    end,

    ["HUNT AGAIN starts whole"] = function(t)
        local g = grown({ A, B })
        g.chitin, g.hp, g.spare = 0, 10, 1
        t.ok(g:shopToTray(A))
        g.mode = "gameover"
        g:keypressed("return")
        t.eq(g.mode, "playing")
        t.eq(g.hp, g.stats.hpMax); t.eq(g.chitin, g.stats.chitinMax); t.eq(g.spare, 0)
        t.eq(g.chitinDebt, nil); t.eq(g.hpDebt, nil)
    end,
}
