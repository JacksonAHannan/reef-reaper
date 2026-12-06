-- The Collection's RECORDS tab lists the achievements (1.0 readiness, the
-- owner's list): drawing and keys run only in the game, so these read the
-- source for the wiring and check the data the page lists.
local Achievements = require("achievements")
local Lang = require("lang")

local S = love.filesystem.load("source.lua")()

return {
    ["every achievement has a name and a line to say how, and none is hidden"] = function(t)
        t.ok(#Achievements.LIST >= 40, "the list is the whole store's")
        local seen = {}
        for _, a in ipairs(Achievements.LIST) do
            t.ok(Achievements.name(a) ~= "" and not Lang.missing["achievement." .. a.id .. ".name"], a.id .. " has a name")
            t.ok(Achievements.desc(a) ~= "" and not Lang.missing["achievement." .. a.id .. ".desc"], a.id .. " has words")
            t.ok(not a.hidden, a.id .. " is not hidden: the page shows every one")
            t.ok(not seen[a.id], a.id .. " twice")
            seen[a.id] = true
        end
    end,

    ["the page's words are Lang keys that exist"] = function(t)
        for _, k in ipairs({ "records.page.stats", "records.page.achievements", "records.ach.count",
            "records.hint.page_kb", "records.hint.scroll_kb", "records.hint.pad" }) do
            t.ok(Lang.t(k) ~= k, k .. " is missing from lang/en.lua")
        end
        t.eq(Lang.t("records.ach.count", { done = 3, total = 44 }), "3 / 44")
    end,

    ["the page is reachable by key, pad, wheel and click, and nothing on it waits on the pointer"] = function(t)
        local c = S.read("ui_collection.lua")
        t.ok(c:find('records and (key == "left"', 1, true), "LEFT/RIGHT (the D-pad) change the page")
        t.ok(c:find("ui.scrollAchievements((key", 1, true), "UP/DOWN scroll")
        t.ok(c:find('return "recpage", i', 1, true), "a click on a page button")
        t.ok(c:find('return "recscroll"', 1, true), "a click on the scroll track")
        local i = S.read("ui_input.lua")
        t.ok(i:find("ui.scrollAchievements(-dy)", 1, true), "the wheel")
        t.ok(i:find('what == "collrecpage"', 1, true) and i:find('what == "collrecscroll"', 1, true), "the clicks are handled")
        local draw = c:sub(c:find("function ui.drawAchievements", 1, true), c:find("function ui.drawRecordsFooter", 1, true))
        t.ok(not draw:find("mouseView", 1, true) and not draw:find("mouseAt", 1, true), "no hover-only information")
    end,

    ["a done achievement is marked by a tick as well as a colour"] = function(t)
        local c = S.read("ui_collection.lua")
        local draw = c:sub(c:find("function ui.drawAchievements", 1, true), c:find("function ui.drawRecordsFooter", 1, true))
        t.ok(draw:find("love.graphics.line", 1, true) and draw:find('rectangle("line"', 1, true), "a box, ticked when done")
    end,

    -- (W32, 2026-12-06: a badge beside each name, art/QUEUE.md job 39.)
    ["every achievement has a badge in the sprites, drawn whole-pixel, and an unearned one dimmed by alpha"] = function(t)
        local manifest = S.read("assets/sprites/manifest.lua")
        local from = manifest:find("achievement_icons = {", 1, true)
        t.ok(from, "the sheet is in the manifest")
        local sheet = manifest:sub(from, (manifest:find("\n    },\n", from, true)) or #manifest)
        t.ok(sheet:find("frameW = 64", 1, true) and sheet:find("frameH = 64", 1, true), "64 x 64 badges")
        for _, a in ipairs(Achievements.LIST) do
            t.ok(sheet:find("\n            " .. a.id .. " = {", 1, true), a.id .. " has no badge")
        end
        local c = S.read("ui_collection.lua")
        local draw = c:sub(c:find("function ui.drawAchievements", 1, true), c:find("function ui.drawRecordsFooter", 1, true))
        t.ok(draw:find('drawTopLeftAt("achievement_icons", a.id, 1, cx, cy + 3, 1, got and 1 or 0.5)', 1, true),
            "one screen pixel to a sheet pixel, dimmed by alpha until earned")
    end,
}
