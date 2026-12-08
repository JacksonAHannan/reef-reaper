-- First-time tips (tips.lua; 2026-12-04, overnight on the owner's standing
-- approval: the gap to a 1.0 release, "a first-run path"): once a profile,
-- the player's own buttons in the text, kept in the profile, off in the
-- settings.
local Tips = require("tips")
local Save = require("save")
local Settings = require("settings")
local Controls = require("controls")

return {
    ["a tip names the player's own buttons"] = function(t)
        local kb = Tips.text("dash", Controls.PROMPTS.keyboard)
        local pad = Tips.text("dash", Controls.PROMPTS.playstation)
        t.ok(kb:find(Controls.PROMPTS.keyboard.dash, 1, true) == 1, kb)
        t.ok(pad:find("CROSS / R1", 1, true) == 1, pad)
        t.ok(not kb:find("%", 1, true) and not kb:find("{", 1, true), "every placeholder filled")
        for id in pairs(Tips.DEFS) do
            for _, p in pairs(Controls.PROMPTS) do
                t.ok(not Tips.text(id, p):find("%", 1, true) and not Tips.text(id, p):find("{", 1, true), id .. ": filled")
                t.ok(require("lang").has("tip." .. id .. ".title") and require("lang").has("tip." .. id .. ".text"), id .. ": its words")
            end
        end
    end,

    -- (W75, the owner 2026-12-08: three tips told creatures that spit nothing
    -- about their spit, one of them the first of every first run.)
    ["a creature that spits nothing is never told of its spit"] = function(t)
        local Creatures = require("creatures")
        local H = love.filesystem.load("helpers.lua")()
        local spitless = 0
        for _, creature in ipairs(Creatures.ORDER) do
            if Creatures.get(creature).weapon ~= "glob" then
                spitless = spitless + 1
                local run = H.started(1, creature)
                for id in pairs(Tips.DEFS) do
                    for fam, p in pairs(Controls.PROMPTS) do
                        local s = Tips.text(id, p, run)
                        t.ok(not s:lower():find("spit", 1, true), creature .. ", " .. id .. ": " .. s)
                        t.ok(not s:find("{", 1, true), creature .. ", " .. id .. " (" .. fam .. "): filled")
                    end
                end
            end
        end
        t.eq(spitless, 3, "the Tiger, the Moray and the Anglerfish")
        -- A spitter reads the plain text, and so does a screen with no run.
        local kb = Controls.PROMPTS.keyboard
        for _, id in ipairs({ "eat", "champion", "shell" }) do
            t.ok(Tips.text(id, kb, H.started(1, "spitfin")):lower():find("spit", 1, true), id .. ": the Spitfin's")
            t.eq(Tips.text(id, kb), Tips.text(id, kb, H.started(1, "deepshell")), id)
        end
        t.ok(Tips.text("eat", kb, H.started(1, "moray")):find(kb.bomb, 1, true) == 1, "the Moray: its Jaw's button")
    end,

    ["a tip shows once a profile, and never with tips off"] = function(t)
        local p = Save.defaults()
        t.ok(Tips.due(p, true, "shop"))
        t.ok(not Tips.due(p, false, "shop"), "tips off")
        Tips.mark(p, "shop")
        t.ok(not Tips.due(p, true, "shop"), "seen")
        t.ok(Tips.due(p, true, "water"), "the others still to come")
        t.ok(not Tips.due(p, true, "nonsense"), "only tips that exist")
    end,

    ["the tips seen are kept in the profile"] = function(t)
        local p = Save.defaults()
        Tips.mark(p, "eat"); Tips.mark(p, "boss")
        local back = Save.parse(Save.serialize(p))
        t.eq(back.tips.eat, 1); t.eq(back.tips.boss, 1)
        t.eq(back.tips.shop, nil)
        t.ok(Tips.due(Save.parse(""), true, "eat"), "a new profile sees them all")
    end,

    ["the settings keep tips on or off"] = function(t)
        t.eq(Settings.defaults().tips, true, "on by default")
        local s = Settings.defaults()
        s.tips = false
        t.eq(Settings.parse(Settings.serialize(s)).tips, false)
        t.eq(Settings.parse(Settings.serialize(Settings.defaults())).tips, true)
        t.eq(Settings.parse("hudScale = 1").tips, true, "an older file: on")
    end,

    ["each tip belongs to its own screen"] = function(t)
        t.ok(Tips.fits("shop", "shop", "shop"))
        t.ok(not Tips.fits("shop", "shop", "molt"), "the molt's shop has its own")
        t.ok(Tips.fits("molt", "shop", "molt"))
        t.ok(Tips.fits("eat", "playing", nil))
        t.ok(not Tips.fits("eat", "shop", "shop"))
        t.ok(Tips.fits("levels", "draft", "stat") and Tips.fits("trophy", "draft", "trophy"))
        for _, id in ipairs(Tips.SHOP_ORDER) do t.ok(Tips.DEFS[id], id) end
    end,

    -- (A new profile meets some systems in steps: a system's tip shows when
    -- the run first has it.)
    ["a system's tip waits for the system, and no tip speaks of a tray the run lacks"] = function(t)
        local H = love.filesystem.load("helpers.lua")()
        local kb = Controls.PROMPTS.keyboard
        local new, all = H.newPlayer(1), H.started(1)
        H.toDraft(new, nil, 0); H.toDraft(all, nil, 0)
        for _, id in ipairs(Tips.OPENING) do t.ok(not Tips.applies(id, new), id .. ": not yet") end
        for _, id in ipairs({ "shop", "water", "tiers" }) do t.ok(Tips.applies(id, new), id) end
        for _, id in ipairs(Tips.SHOP_ORDER) do
            t.ok(not Tips.text(id, kb, new):lower():find("tray", 1, true) or id == "tray", id)
        end
        t.ok(Tips.text("shop", kb, all):find("tray", 1, true), "with a tray, the tip says so")
        t.ok(Tips.applies("tray", all))
        all.shop.variants, all.shop.routes = {}, nil
        t.ok(not Tips.applies("variants", all), "none offered")
        t.ok(not Tips.applies("routes", all), "no themed wave next")
        all.shop.variants, all.shop.routes = { [2] = "foil" }, { "ring", "bloom" }
        t.ok(Tips.applies("variants", all) and Tips.applies("routes", all))
        for _, id in ipairs(Tips.OPENING) do t.ok(Tips.DEFS[id], id) end
    end,
}
