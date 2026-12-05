-- Inspecting (inspect.lua; the UI overhaul, phase A; the owner, 2026-11-30:
-- "What we need is the ability to hover over things or select them with a
-- controller button to inspect them and read what they do"): what a card, a
-- stat buff, a family rank and a body part say.
local Inspect = require("inspect")
local Pool = require("pool")
local H = love.filesystem.load("helpers.lua")()

local function text(info) return Inspect.text(info) end

return {
    -- (Ported from the old cards' versions at the phase D cleanup.)
    ["a card says its part, family, rarity, its text and its text at III"] = function(t)
        local g = H.started(1)
        local s = text(Inspect.card(g, "razor_fins", 1))
        t.ok(s:find("FINS", 1, true) and s:find("BLOOD", 1, true) and s:find("EPIC", 1, true), s)
        t.ok(s:find(Pool.text("razor_fins", g.creatureId, 1), 1, true), "its text")
        t.ok(s:find("AT III: " .. Pool.text("razor_fins", g.creatureId, 3), 1, true), "and at III")
        local top = text(Inspect.card(g, "razor_fins", 3))
        t.ok(not top:find("AT III", 1, true), "no 'at III' at III")
    end,

    -- (The owner, 2026-12-04: "a player needs to be able to see what an
    -- upgrade is going to do for a card before committing to the upgrade":
    -- at I it showed only III, so the shop's upgrade to II was blind.)
    ["a card below III says what its next tier does: at I, II and III; at II, III"] = function(t)
        local g = H.started(1)
        local one = text(Inspect.card(g, "razor_fins", 1))
        t.ok(one:find("AT II: " .. Pool.text("razor_fins", g.creatureId, 2), 1, true), "at I: what II does")
        t.ok(one:find("AT II:", 1, true) < one:find("AT III:", 1, true), "II before III")
        local two = text(Inspect.card(g, "razor_fins", 2))
        t.ok(not two:find("AT II:", 1, true), "at II: not II again")
        t.ok(two:find("AT III: " .. Pool.text("razor_fins", g.creatureId, 3), 1, true), "at II: what III does")
    end,

    ["a card offered says what it ranks up and what its variant does"] = function(t)
        local g = H.started(1)
        g.familyCounts = { BLOOD = 1 }
        local s = text(Inspect.card(g, "razor_fins", 1, "holo"))
        t.ok(s:find("BLOOD 1 TO 2", 1, true), "the rank it reaches")
        t.ok(s:find("IRIDESCENT", 1, true) and s:find("twice", 1, true), "the variant's job")
    end,


    ["a stat buff says what it does and the stacks grown"] = function(t)
        local s = text(Inspect.stat("sharper", 2))
        t.ok(s:find("SHARPER x2", 1, true) and s:find("+10% damage", 1, true) and s:find("YOU HAVE 2", 1, true), s)
        t.ok(text(Inspect.stat("sharper", 0, true)):find("TAKE IT", 1, true), "offered on a level's pick")
    end,

    ["a family's rank lists its rules, marking those reached"] = function(t)
        local s = text(Inspect.rank("VENOM", 4))
        t.ok(s:find("* 2 VIRULENCE", 1, true) and s:find("* 4 CONTAGION", 1, true), "reached")
        t.ok(s:find("6 (2 MORE) PLAGUE CARRIER", 1, true), "not yet: the next, with how many more")
        local s2 = text(Inspect.rank("ACID", 1))
        t.ok(s2:find("2 (1 MORE) CORROSIVE MAW", 1, true) and s2:find("4 BRITTLE", 1, true), "only the next says how many")
        t.ok(text(Inspect.rank("SHELL", 0)):find("RULES AT 2, 4 AND 6", 1, true), "the ladder, even with none grown")
    end,

    -- (The owner, 2026-12-05: "Have the venom class give 10% to poison for
    -- common cards": families.lua EACH, on the card, the family and the Collection.)
    ["a common Venom card and the Venom family say what each grown gives"] = function(t)
        local Families = require("families")
        local E = Families.EACH.VENOM
        local g = H.started(1)
        t.ok(text(Inspect.card(g, "venom_glands", 1)):find(E.text, 1, true), "a common Venom card: chance and damage")
        t.ok(not text(Inspect.card(g, "death_bloom", 1)):find(E.text, 1, true), "an epic: not")
        t.ok(not text(Inspect.card(g, "caustic_spit", 1)):find(E.text, 1, true), "another family's: not")
        local m = H.started(1, "glass_medusa")
        local s = text(Inspect.card(m, "venom_glands", 1))
        t.ok(s:find(E.stinger, 1, true) and not s:find("chance your hits poison", 1, true), "the Medusa's: damage alone")
        t.ok(text(Inspect.rank("VENOM", 1)):find(E.text, 1, true), "the family's rank says it")
        t.ok(not text(Inspect.rank("ACID", 1)):find("Each common", 1, true), "Acid has none")
    end,

    ["a body part says it is locked until it grows, or what it holds"] = function(t)
        local g = H.started(1)
        t.ok(text(Inspect.part(g, "EYES")):find("first boss", 1, true), "locked")
        t.ok(text(Inspect.part(g, "HEART")):find("second boss", 1, true), "locked")
        t.ok(text(Inspect.part(g, "FINS")):find("Empty", 1, true), "empty")
        t.ok(text(Inspect.part(g, "FINS")):find("What your dash does", 1, true), "its job (the systems synthesis)")
        for _, slot in ipairs(require("body").ORDER) do t.ok(require("body").JOB[slot], slot .. " has a job") end
    end,
}
