-- The run's log of what reached the creature and what stopped it (the
-- owner, 2026-12-03, after a run they could not lose and could not say why;
-- main.lua writes it to lastrun.txt at the run's end): run.hits.counts by
-- outcome, run.hits.causes by what reached it.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function ready(seed)
    local g = H.started(seed or 1, "spitfin")
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    g.player.invulnerable, g.player.dashSafe = 0, 0
    H.whole(g)
    return g
end

return {
    ["the run's log: a shot that cracks, one that passes while untouchable, and the god mode"] = function(t)
        local g = ready()
        t.ok(g.run.hits and g.run.hits.counts and g.run.hits.causes, "a fresh run has its log")
        H.shootPlayer(g); g:update(DT, {})
        t.eq(g.run.hits.counts["cracked chitin"], 1, "a crack")
        t.near(g.run.hits.taken.chitin, 15, 1e-6, "the damage the chitin took (W52)"); t.eq(g.run.hits.taken.health, 0)
        local shot = 0
        for k, n in pairs(g.run.hits.causes) do if k:match("^shot") then shot = shot + n end end
        t.eq(shot, 1, "what reached it: a shot")
        -- untouchable after the crack: the next shot passes, logged once
        t.ok(g.player.invulnerable > 0, "untouchable after a crack")
        H.shootPlayer(g)
        for _ = 1, 3 do g:update(DT, {}) end
        t.eq(g.run.hits.counts["untouchable: after a hit"], 1, "passed while untouchable, once")
        -- the dev god mode
        local g2 = ready(2)
        g2.devGod = true
        H.shootPlayer(g2); g2:update(DT, {})
        t.eq(g2.run.hits.counts["dev god mode"], 1, "god mode: named")
        t.eq(g2.run.hits.counts["cracked chitin"], nil, "and no crack")
    end,
}
