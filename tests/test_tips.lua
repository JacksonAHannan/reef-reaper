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
        t.ok(not kb:find("%", 1, true), "every placeholder filled")
        for id in pairs(Tips.DEFS) do
            for _, p in pairs(Controls.PROMPTS) do
                t.ok(not Tips.text(id, p):find("%", 1, true), id .. ": filled")
            end
        end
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
        t.ok(Tips.fits("levels", "draft", "stat") and Tips.fits("graft", "draft", "graft"))
        for _, id in ipairs(Tips.SHOP_ORDER) do t.ok(Tips.DEFS[id], id) end
    end,
}
