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
            p.creature[id] = { runs = 1, wins = 1, bestWave = 12, threat = (id == "moray") and 8 or 0 }   -- (Hadal I)
        end
        p.wins = 6
        local ids = {}
        for _, m in ipairs(Milestones.claim(p)) do ids[m.id] = true end
        t.ok(ids.every_predator, "a win with every creature")
        t.ok(ids.rising_tide and ids.deep_wakes, "a win in the Hadal Zone is also a win in the Midnight or deeper")
    end,

    -- The card expansion (the owner's picks, 2026-12-02): a new profile
    -- starts without it; a family opens at rank 4 in a run or for Pearls.
    ["a new profile: every family's expansion cards locked, the core cards not"] = function(t)
        local p = profile()
        local locked = Milestones.locked(p)
        local Cards = require("cards")
        local more, core = 0, 0
        for id, d in pairs(Cards.DEFS) do
            if d.more then
                more = more + 1
                t.ok(locked[id], id .. ": an expansion card, locked")
            elseif not d.keystone then
                core = core + 1
                t.ok(not locked[id], id .. ": a core card, open")
            end
        end
        t.ok(more > 0 and core > 0, "both kinds exist")
        for _, fam in ipairs(require("families").ORDER) do
            t.eq(Milestones.familySize(fam), 18, fam .. ": 18 expansion cards")
        end
    end,

    ["a family grown to rank 4 in a run opens its expansion"] = function(t)
        local p = profile()
        Save.record(p, { wavesCleared = 3, result = "dead", famPeak = { VENOM = 3, ACID = 4 } }, 100, "spitfin")
        local ids = {}
        for _, m in ipairs(Milestones.claim(p)) do ids[m.id] = true end
        t.ok(ids.grown_acid, "Acid Grown")
        t.ok(not ids.grown_venom, "Venom at 3: not yet")
        t.ok(Milestones.familyOpen(p, "ACID") and not Milestones.familyOpen(p, "VENOM"), "Acid open, Venom not")
        local locked = Milestones.locked(p)
        t.ok(not locked.acid_drool, "Acid Drool open")
        t.ok(locked.lionfish_barbs, "Lionfish Barbs (Venom) still locked")
    end,

    ["the Workshop opens a family's expansion for its Pearls"] = function(t)
        local p = profile()
        p.cores = Milestones.EXPANSION_PRICE - 1
        local ok, why = Milestones.buyFamily(p, "INK")
        t.ok(not ok and why == "pearls", "too few Pearls")
        p.cores = Milestones.EXPANSION_PRICE + 5
        t.ok(Milestones.buyFamily(p, "INK"), "bought")
        t.eq(p.cores, 5, "paid")
        t.ok(Milestones.familyOpen(p, "INK"), "Ink open")
        ok, why = Milestones.buyFamily(p, "INK")
        t.ok(not ok and why == "open", "never twice")
        local q = Save.parse(Save.serialize(p))
        t.ok(Milestones.familyOpen(q, "INK") and not Milestones.familyOpen(q, "SHELL"), "kept through a save")
    end,

    ["a run notes each family's highest rank"] = function(t)
        local g = H.started(1, "spitfin")
        H.give(g, "lionfish_barbs")
        H.give(g, "cone_dart")
        t.ok((g.run.famPeak.VENOM or 0) >= 2, "two Venom cards: rank 2 at least")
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
