-- The fish book (fishbook.lua; 2026-12-04, overnight on the owner's
-- standing approval): every fish in the game in it, each with its words;
-- a fish a run meets is marked met, and the profile keeps it.
local Game = require("game")
local Swarm = require("swarm")
local Save = require("save")
local Fishbook = require("fishbook")
local H = love.filesystem.load("helpers.lua")()

return {
    ["every fish is in the book, with its words and its name"] = function(t)
        local inBook = {}
        for _, kind in ipairs(Fishbook.ORDER) do
            t.ok(not inBook[kind], kind .. " once"); inBook[kind] = true
            t.ok(Game.ENEMY_TYPES[kind], kind .. " is a fish")
            t.ok(require("lang").has("fish." .. kind .. ".book") and #Fishbook.text(kind) > 20, kind .. " has its words")
            t.ok(require("lang").has("fish." .. kind .. ".name") and #Game.fishName(kind) > 0, kind .. " has a name")
        end
        for kind in pairs(Game.ENEMY_TYPES) do t.ok(inBook[kind], kind .. " is in the book") end
        for _, id in ipairs(Fishbook.CHAMPIONS) do t.ok(require("champions").DEFS[id], id .. " is a champion") end
    end,

    ["a fish a run meets is marked met, and the profile keeps it"] = function(t)
        local g = H.started(1)
        g.wave = 9
        Swarm.spawnWave(g)
        t.ok(g.run.seen[Fishbook.key("shieldback")], "met as it spawns")
        local p = Save.defaults()
        Save.see(p, g.run)
        local back = Save.parse(Save.serialize(p))
        t.ok(Save.hasSeen(back, Fishbook.key("shieldback")), "kept")
        t.ok(not Save.hasSeen(back, Fishbook.key("convoy")), "only what was met")
    end,
}
