-- Phase 6 milestones (milestones.lua): goals across runs that pay Cores
-- once, four of them opening the keystones; saved in the profile.
local Milestones = require("milestones")
local Save = require("save")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()

local function profile()
    local p = Save.defaults()
    p.creature = {}
    return p
end

return {
    ["a milestone pays once, when reached"] = function(t)
        local p = profile()
        t.eq(#Milestones.claim(p), 0, "nothing reached yet")
        p.best.wave = 9
        local now = Milestones.claim(p)
        t.eq(#now, 1); t.eq(now[1].id, "abyss")
        t.eq(p.cores, Milestones.BY_ID.abyss.cores, "it paid its Cores")
        t.eq(#Milestones.claim(p), 0, "and never twice")
        t.eq(p.cores, Milestones.BY_ID.abyss.cores)
    end,

    ["the keystones stay locked until their milestones"] = function(t)
        local p = profile()
        local locked = Milestones.lockedKeystones(p)
        for _, id in ipairs({ "undertow", "living_jaw", "thrall", "meat_shield" }) do
            t.ok(locked[id], id .. " starts locked")
        end
        p.wins = 1
        p.creature.spitfin = { runs = 1, wins = 1, bestWave = 12, threat = 0 }
        Milestones.claim(p)
        locked = Milestones.lockedKeystones(p)
        t.ok(not locked.living_jaw, "a win opens Living Jaw")
        t.ok(locked.undertow, "the others stay locked")
        local g = Game.new({ seed = 1 })
        g:setLockedItems(locked)
        g:keypressed("return")
        t.eq(g.lockedItems, locked, "the game keeps them out of its offers")
    end,

    ["creature wins count toward Every Predator and the Threat milestones"] = function(t)
        local p = profile()
        for _, id in ipairs({ "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }) do
            p.creature[id] = { runs = 1, wins = 1, bestWave = 12, threat = (id == "moray") and 4 or 0 }
        end
        p.wins = 6
        local ids = {}
        for _, m in ipairs(Milestones.claim(p)) do ids[m.id] = true end
        t.ok(ids.every_predator, "a win with every creature")
        t.ok(ids.rising_tide and ids.deep_wakes, "a win in the Hadal Zone is also a win in the Midnight or deeper")
    end,

    ["claimed milestones survive a save"] = function(t)
        local p = profile()
        p.fish = 2600
        Milestones.claim(p)
        local q = Save.parse(Save.serialize(p))
        t.ok(Milestones.done(q, Milestones.BY_ID.devourer), "Devourer is still claimed")
        t.eq(#Milestones.claim(q), 0, "and does not pay again")
        local old = Save.parse("version = 1\ncores = 5\n")
        t.ok(old.milestone ~= nil and next(old.milestone) == nil, "an older profile has none, and loads")
    end,
}
