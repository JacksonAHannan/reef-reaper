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

    -- (The owner's pick, 2026-12-05: First Giant pays Pearls like the early
    -- milestones. A profile that beat its boss before the milestone existed
    -- is paid when it is claimed, as any milestone reached before is.)
    ["First Giant pays 300 Pearls, once"] = function(t)
        local p = profile()
        p.best.bosses = 1
        local now = Milestones.claim(p)
        t.eq(#now, 1); t.eq(now[1].id, "first_boss")
        t.eq(p.cores, 300, "60 before the x5, 2026-12-06"); t.eq(p.coresEarned, 300)
        t.eq(#Milestones.claim(p), 0, "never twice")
        local claimed = profile()
        claimed.best.bosses, claimed.milestone = 1, { first_boss = 1 }
        Milestones.claim(claimed)
        t.eq(claimed.cores, 0, "one already claimed is not paid again")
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
        p.fish = 6600
        Milestones.claim(p)
        local q = Save.parse(Save.serialize(p))
        t.ok(Milestones.done(q, Milestones.BY_ID.devourer), "Devourer is still claimed")
        t.eq(#Milestones.claim(q), 0, "and does not pay again")
        local old = Save.parse("version = 1\ncores = 5\n")
        t.ok(old.milestone ~= nil and next(old.milestone) == nil, "an older profile has none, and loads")
    end,

    -- Progressive disclosure (2026-12-05, the owner's ladder for 1.0): a new
    -- profile meets the game's systems in steps.
    ["a new profile: every later system closed, and its run starts without them"] = function(t)
        local closed = Milestones.closed(Save.defaults())
        local new, all = H.newPlayer(1), H.started(1)
        for _, s in ipairs(Milestones.SYSTEMS) do
            t.ok(closed[s], s .. " closed")
            t.ok(not Game.opened(new, s), s .. ": not in its run")
            t.ok(Game.opened(all, s), s .. ": in a run never gated")
        end
    end,

    ["each milestone opens its own systems"] = function(t)
        local function opened(set)
            local p = profile()
            set(p)
            local closed = Milestones.closed(p) or {}
            local out = {}
            for _, s in ipairs(Milestones.SYSTEMS) do
                if not closed[s] then out[#out + 1] = s end
            end
            return table.concat(out, " ")
        end
        local boss = "tray banish fusions fullpool"
        t.eq(opened(function() end), "")
        t.eq(opened(function(p) p.bosses = 1 end), boss, "a first boss, in a run banked")
        t.eq(opened(function(p) p.best.bosses = 1 end), boss, "or in a run left part way")
        t.eq(opened(function(p) p.beat.eel = 1 end), boss)
        t.eq(opened(function(p) p.best.reached = 8 end), "", "wave 8 is not wave 9")
        t.eq(opened(function(p) p.best.reached = 9 end), "routes descent")
        t.eq(opened(function(p) p.wins = 1 end), "variants", "a win")
        t.eq(opened(function(p) p.bosses, p.best.reached, p.wins = 3, 12, 1 end),
            table.concat(Milestones.SYSTEMS, " "))
        t.eq(opened(function(p) p.milestone = { first_boss = 1, abyss = 1, apex = 1 } end),
            table.concat(Milestones.SYSTEMS, " "), "a claimed milestone keeps them open")
    end,

    ["every system has a milestone that opens it, named in its words"] = function(t)
        for _, s in ipairs(Milestones.SYSTEMS) do
            t.ok(Milestones.opener(s), s)
            t.ok(s == "fullpool" or require("lang").has("system." .. s .. ".name"), s .. " named")
        end
        t.eq(Milestones.opensText(Milestones.BY_ID.first_boss), "THE TRAY, BANISH AND FUSIONS")
        t.eq(Milestones.opensText(Milestones.BY_ID.abyss), "THEMED ROUTES AND THE DESCENT")
        t.eq(Milestones.opensText(Milestones.BY_ID.apex), "CARD VARIANTS")
        t.eq(Milestones.opensText(Milestones.BY_ID.devourer), nil)
    end,

    ["what a run opens: claimed at its end, listed in order"] = function(t)
        local p = profile()
        local before = Milestones.closed(p)
        Save.record(p, { wavesCleared = 8, reached = 9, bosses = 2, result = "dead" }, 100, "spitfin")
        local ids = {}
        for _, m in ipairs(Milestones.claim(p)) do ids[m.id] = true end
        t.ok(ids.first_boss and ids.abyss and not ids.apex)
        t.eq(table.concat(Milestones.newlyOpen(before, Milestones.closed(p)), " "),
            "tray banish fusions fullpool routes descent")
        t.eq(#Milestones.newlyOpen(Milestones.closed(p), Milestones.closed(p)), 0)
        t.eq(#Milestones.newlyOpen(nil, nil), 0, "nothing for a profile with everything")
    end,

    ["the all-open switch opens everything, whatever the profile says"] = function(t)
        Milestones.ALL_OPEN = true
        local closed = Milestones.closed(Save.defaults())
        Milestones.ALL_OPEN = false
        t.eq(closed, nil)
        t.ok(Milestones.closed(Save.defaults()), "and off again")
    end,
}
