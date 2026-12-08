-- The Collection's ELITES tab (W75; the owner, 2026-12-08: each affix's name,
-- tell and line were in elites.lua and never shown): every affix listed, its
-- words in lang/en.lua, shown once a run has met it, as the fish book's fish
-- are (fishbook.lua).
local Lang = require("lang")
local Elites = require("elites")
local Fishbook = require("fishbook")
local Save = require("save")
local Swarm = require("swarm")
local H = love.filesystem.load("helpers.lua")()
local S = love.filesystem.load("source.lua")()

local function tabOf(ui, id)
    for i, tab in ipairs(ui.COLLECTION_TABS) do if tab == id then return i end end
end

-- Run fn(ui, entries) with the presentation loaded, a profile that has seen
-- `seen` and no run under way.
local function book(seen, fn)
    assert(loadstring(S.read("main.lua"), "=main.lua"))()
    local app = require("app")
    local ui = app.ui
    local was, game = ui.profile, app.game
    ui.profile, app.game = Save.defaults(), nil
    for _, key in ipairs(seen) do ui.profile.seen[key] = 1 end
    local ok, err = pcall(function() fn(ui, ui.collectionItems(tabOf(ui, "elites"))) end)
    ui.profile, app.game = was, game
    assert(ok, err)
end

return {
    ["every affix has its name, its tell and its words in lang"] = function(t)
        local count = 0
        for id in pairs(Elites.AFFIXES) do
            count = count + 1
            for _, part in ipairs({ "name", "tell", "text" }) do
                t.ok(Lang.has("elite." .. id .. "." .. part), id .. ": " .. part)
                t.ok(#Elites[part](id) > 2, id .. ": " .. part .. " says something")
            end
        end
        t.eq(count, #Elites.ORDER, "every affix is in the order")
        local src = S.read("elites.lua")
        t.ok(not src:find("tell = \"", 1, true) and not src:find("text = \"", 1, true), "no words left in the code")
        t.ok(Lang.has("collection.tab.elites"))
    end,

    ["the ELITES tab lists every affix, each with its tell and what it does"] = function(t)
        local all = {}
        for _, id in ipairs(Elites.ORDER) do all[#all + 1] = Fishbook.eliteKey(id) end
        book(all, function(ui, entries)
            t.eq(tabOf(ui, "elites"), tabOf(ui, "fish") + 1, "beside the fish book")
            t.eq(#entries, #Elites.ORDER)
            for i, id in ipairs(Elites.ORDER) do
                local e = entries[i]
                t.eq(e.name, Elites.name(id))
                t.ok(e.text:find(Elites.tell(id), 1, true), id .. ": its tell")
                t.ok(e.text:find(Elites.text(id), 1, true), id .. ": what it does")
                t.ok(not e.locked, id)
                t.ok(e.note:find(#Elites.ORDER .. " OF " .. #Elites.ORDER, 1, true), e.note)
            end
        end)
    end,

    ["an affix not met yet is a ?, as a fish is"] = function(t)
        book({ Fishbook.eliteKey("ink") }, function(_, entries)
            for i, id in ipairs(Elites.ORDER) do
                local e = entries[i]
                if id == "ink" then t.eq(e.name, Elites.name("ink"))
                else
                    t.eq(e.name, "???", id)
                    t.ok(e.locked and not e.text:find(Elites.text(id), 1, true), id .. ": nothing told")
                end
            end
        end)
    end,

    ["an elite a run meets is marked met, and the profile keeps it"] = function(t)
        local g = H.started(1)
        t.eq(next(g.run.seen or {}) and g.run.seen[Fishbook.eliteKey("armoured")], nil, "none at wave 1")
        g.wave = 10
        Swarm.spawnWave(g)
        local met = {}
        for _, a in ipairs(g.aliens) do if a.elite then met[a.elite] = true end end
        t.ok(next(met), "wave 10 has elites")
        for _, id in ipairs(Elites.ORDER) do
            t.eq(g.run.seen[Fishbook.eliteKey(id)] == true, met[id] == true, id)
        end
        local p = Save.defaults()
        Save.see(p, g.run)
        local back = Save.parse(Save.serialize(p))
        for id in pairs(met) do t.ok(Save.hasSeen(back, Fishbook.eliteKey(id)), id .. " kept") end
    end,

    ["the tabs are each as wide as their label needs, none over another"] = function(t)
        book({}, function(ui)
            -- (English in the HUD's small caps, 12 px a letter; then labels
            -- too long for the strip.)
            for _, labels in ipairs({ { 108, 60, 96, 120, 48, 72, 84 }, { 200, 150, 180, 220, 90, 130, 160 } }) do
                local rects = ui.collTabRects(labels, 100, 800)
                local x = 100
                for i, r in ipairs(rects) do
                    t.near(r[1], x, 1e-6, "in a row, 10 apart")
                    x = r[1] + r[2] + 10
                    if labels[1] == 108 then t.ok(r[2] >= labels[i] + ui.COLL_TAB_PAD, "whole, tab " .. i) end
                end
                t.near(x - 10, 900, 1e-6, "filling the strip")
            end
        end)
    end,
}
