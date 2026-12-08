-- HUNT AGAIN (the summary's Enter: Game:keypressed) restarts this game, not
-- a new one (Game:start), so a run's own state must not reach the next. The
-- owner's report (2026-12-03): a restarted run kept the last run's graft,
-- its family lit with no card behind it and acid pools on every hit (the
-- Spitfin's Tentacle Tongue: Acid, Corrosive Maw at rank 2; its trophies
-- now, W60).
-- A run played to its second boss at the game level, as the screen walk
-- plays one (tools/walk: every wave cleared by the dev tools, every pick
-- taken, the shop bought from), then restarted, against a fresh run: every
-- field the same shape.
local Game = require("game")
local Dev = require("dev")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function shape(v)
    local t = type(v)
    if t == "table" then
        local n = 0
        for _ in pairs(v) do n = n + 1 end
        return n == 0 and "{}" or ("{" .. n .. "}")
    elseif t == "number" then return string.format("%.4g", v)
    end
    return tostring(v)
end

local function fresh(creature)
    local g = Game.new({ seed = 7 })
    g:setCreature(creature)
    g:keypressed("return")
    return g
end

local function playTo(creature, bosses)
    local g = fresh(creature)
    local seen = -1
    for _ = 1, 200000 do
        if (g.run.bosses or 0) >= bosses then break end
        local m = g.mode
        if m == "playing" then
            g.devGod = true
            Dev.refill(g)
            if g.wave ~= seen then seen = g.wave; Dev.levelUp(g); g.purse = (g.purse or 0) + 200 end
            Dev.clearWave(g)
            for _ = 1, 20 do g:update(DT, {}) end
        elseif m == "draft" then
            if not (g.draft and g.draft.offers and #g.draft.offers > 0 and g:draftPick(1)) then g:draftSkip() end
        elseif m == "shop" then
            for i = 1, 3 do g:shopBuy(i) end
            g:shopLeave(1)
        elseif m == "tide" then g:chooseTide(1)
        elseif m == "gameover" or m == "victory" then break
        else g:update(DT, {}) end
    end
    return g
end

-- A new run's seed differs; the dev tools' god mode is the tester's.
local SKIP = { runSeed = true, devGod = true }

return {
    ["HUNT AGAIN after two bosses starts the run a fresh one does"] = function(t)
        local g = playTo("spitfin", 2)
        t.eq(g.run.bosses, 2, "two bosses down")
        t.ok(g.trophies and next(g.trophies), "a trophy taken")
        t.ok(next(g.items), "cards grown")
        g.mode = "gameover"
        g:keypressed("return")                     -- HUNT AGAIN
        t.eq(g.mode, "playing", "a new run")
        t.eq(g.trophies, nil, "no trophy")
        t.eq(g.trophyfx, nil, "nor its clocks")
        t.eq(next(g.ranks), nil, "no family lit")
        local f = fresh("spitfin")
        local keys = {}
        for k in pairs(g) do keys[k] = true end
        for k in pairs(f) do keys[k] = true end
        for k in pairs(keys) do
            if not SKIP[k] then t.eq(shape(rawget(g, k)), shape(rawget(f, k)), "state." .. k) end
        end
        for k in pairs(g.player) do t.eq(shape(g.player[k]), shape(f.player[k]), "player." .. k) end
    end,
}
