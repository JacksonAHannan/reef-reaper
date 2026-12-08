-- The body's cards in the shop and YOUR BODY (ui_shop.lua SH.bodyLayout):
-- an Abyssal card is a card of its part's row like any other (the owner,
-- 2026-12-08: "I don't like the abyssal cards showing up in the corner. I
-- like the 'fan' where you can flip through cards more"; W71), though it
-- still takes no place. The shop's own layout, arrows and selling, with
-- drawing stubbed (as tests/test_ally_light.lua loads the presentation).

local H = love.filesystem.load("helpers.lua")()
local S = love.filesystem.load("source.lua")()
local Game = require("game")
local Body = require("body")
local Fuse = require("fuse")

local MAW, GILLS = Body.MEMBERS.MAW, Body.MEMBERS.GILLS

-- Two cards of a part that make a duo, and the duo.
local function duoIn(slot)
    local m = Body.MEMBERS[slot]
    for i = 1, #m do
        for j = i + 1, #m do
            local d = Fuse.duoOfCards(m[i], m[j])
            if d then return m[i], m[j], d end
        end
    end
end

-- n cards of a part, none of them one of skip.
local function others(slot, n, skip)
    local out = {}
    for _, id in ipairs(Body.MEMBERS[slot]) do
        if #out < n and not (skip and skip[id]) then out[#out + 1] = id end
    end
    return out
end

-- Run fn(SH, game) in a shop whose body is cards ({ id, tier, abyssal }) and
-- fusions, the presentation loaded and put back after.
local function inShop(cards, fusions, fn)
    assert(loadstring(S.read("main.lua"), "=main.lua"))()
    local app = require("app")
    local SH = app.SH
    local g = H.started()
    g.items, g.tiers, g.variants, g.fusions = {}, {}, {}, fusions or {}
    for _, c in ipairs(cards) do
        g.items[c[1]], g.tiers[c[1]] = c[2] or 1, c[2] or 1
        if c[3] then g.variants[c[1]] = "negative" end
    end
    Fuse.refresh(g)
    Game.applyUpgrades(g)
    g.mode = "shop"
    g.shop = { rerolls = 0, offers = {}, variants = {}, tiers = {}, gifts = {}, tides = {} }
    local was = { game = app.game, still = app.settings.reducedMotion, height = app.fonts.small, ui = {} }
    for k, v in pairs(SH.ui) do was.ui[k] = v end
    app.game, app.settings.reducedMotion = g, true
    app.fonts.small = { getHeight = function() return 18 end, getWidth = function(_, s) return 8 * #s end }
    SH.ui.shop, SH.ui.out, SH.ui.held, SH.ui.drag, SH.ui.buttons = g.shop, nil, nil, nil, {}
    SH.ui.focus = nil
    local ok, err = xpcall(function() fn(SH, g, app) end, debug.traceback)
    app.game, app.settings.reducedMotion, app.fonts.small, app.toast = was.game, was.still, was.height, nil
    for _, k in ipairs({ "shop", "out", "held", "drag", "buttons", "focus", "lastOffer", "bare" }) do SH.ui[k] = was.ui[k] end
    assert(ok, err)
end

-- A part's places as laid out (focus: the key in focus), by x.
local function places(SH, g, slot, focus)
    SH.ui.focus = focus
    local out = {}
    for _, e in ipairs(SH.layout(g)) do
        if (e.kind == "body" or e.kind == "slot") and e.slot == slot then out[#out + 1] = e end
    end
    table.sort(out, function(a, b) return a.x < b.x end)
    return out
end

-- Every place of a part lies in its row's box (its slot, or wider for a long
-- row: W75) under its name, and none over another.
local function apart(t, SH, slot, list)
    local x, y, w, h = SH.partRect(require("app").game, slot, #list)
    for i, e in ipairs(list) do
        t.ok(e.x >= x - 1e-6 and e.x + e.w <= x + w + 1e-6, e.key .. " inside its part")
        if e.kind == "body" then
            t.ok(e.y == y + SH.NAME_STRIP and e.y + e.h <= y + h, e.key .. " a card's height, under the name")
        end
        if i > 1 then t.ok(e.x >= list[i - 1].x + list[i - 1].w - 1e-6, e.key .. " clear of " .. list[i - 1].key) end
    end
end

-- Every part with a normal card and as many Abyssal ones as make `places`
-- places with its one free one (or all its cards, if it has fewer).
local function crowded(places_)
    local cards = {}
    for _, slot in ipairs(Body.ORDER) do
        for k, id in ipairs(others(slot, places_ - 1)) do cards[#cards + 1] = { id, 3, k > 1 } end
    end
    return cards
end

local function overlap(a, b)
    return a.x < b.x + b.w - 1e-6 and b.x < a.x + a.w - 1e-6 and a.y < b.y + b.h - 1e-6 and b.y < a.y + a.h - 1e-6
end

local function keys(list)
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = e.key end
    return table.concat(out, " ")
end

return {
    ["a part with an Abyssal card fans it as a card in focus, its place still free"] = function(t)
        inShop({ { MAW[1] }, { MAW[2], 1, true } }, nil, function(SH, g)
            local x, _, w = SH.slotRect("MAW")
            local list = places(SH, g, "MAW")
            t.eq(#list, 3, "two cards and the free place the Abyssal one does not take")
            apart(t, SH, "MAW", list)
            for _, id in ipairs({ MAW[1], MAW[2] }) do
                local fan = places(SH, g, "MAW", "card:" .. id)
                local e = SH.find(fan, "card:" .. id)
                t.eq(e.side, "front", id .. " to the front")
                t.near(e.w, w / 2, 1e-6, id .. " whole, at a two-place card's width")
                t.near(e.dw, w / 2, 1e-6)
                apart(t, SH, "MAW", fan)
                t.near(fan[#fan].x + fan[#fan].w, x + w, 1e-6, "the fan fills the part")
            end
            t.eq(#Body.occupants(g, "MAW"), 1, "the rules are body.lua's, unchanged")
            t.eq(Body.PLACES, 2)
        end)
    end,

    ["a lone Abyssal card is a card beside the free places, not a mark over an empty part"] = function(t)
        inShop({ { MAW[1], 1, true } }, nil, function(SH, g)
            local _, _, w = SH.slotRect("MAW")
            local list = places(SH, g, "MAW")
            t.eq(keys(list), "card:" .. MAW[1] .. " slot:MAW")
            t.near(list[1].w, w / 2, 1e-6)
            t.near(list[2].w, w / 2, 1e-6)
            apart(t, SH, "MAW", list)
        end)
    end,

    ["the arrows step along a fan through its Abyssal cards and back, and a press lands on each"] = function(t)
        local f = others("GILLS", 4)
        inShop({ { f[1] }, { f[2], 1, true }, { f[3] }, { f[4], 1, true } }, nil, function(SH, g)
            local order = {}
            for _, e in ipairs(places(SH, g, "GILLS")) do order[#order + 1] = e.key end
            t.eq(#order, 4, "four cards, no place free")
            SH.ui.focus = order[1]
            for k = 2, #order do
                SH.move(1, 0)
                t.eq(SH.ui.focus, order[k], "right, step " .. k)
            end
            for k = #order - 1, 1, -1 do
                SH.move(-1, 0)
                t.eq(SH.ui.focus, order[k], "left, step " .. k)
            end
            for _, key in ipairs(order) do
                local e = SH.find(places(SH, g, "GILLS", order[1]), key)
                local hit = SH.at(e.x + e.w / 2, e.y + e.h / 2)
                t.eq(hit and hit.key, key, "the mouse on its strip")
                -- (Brought to the front, it is still under the mouse.)
                SH.ui.focus = key
                local again = SH.at(e.x + e.w / 2, e.y + e.h / 2)
                t.eq(again and again.key, key, "and stays there")
            end
        end)
    end,

    ["the fullest Maw keeps every card's place apart"] = function(t)
        local a, b, duo = duoIn("MAW")
        local m = others("MAW", 5, { [a] = true, [b] = true })
        local cards = { { a, 3 }, { b, 3 }, { m[1] }, { m[2] }, { m[3] }, { m[4], 1, true }, { m[5], 1, true },
            { "twin_cannons", 3 } }
        inShop(cards, { MAW = { a = a, b = b, duo = duo } }, function(SH, g)
            t.eq(Body.capacity(g, "MAW"), 5, "Twin Maws III and a fusion")
            local list = places(SH, g, "MAW")
            t.eq(#list, 6, "the fused card, three more and two Abyssal ones")
            apart(t, SH, "MAW", list)
            for _, e in ipairs(list) do
                local fan = places(SH, g, "MAW", e.key)
                t.eq(SH.find(fan, e.key).side, "front", e.key)
                apart(t, SH, "MAW", fan)
                -- (Its edges were 10.4 px; W75.)
                for _, o in ipairs(fan) do
                    if o.side ~= "front" then t.ok(o.w >= 17, o.key .. " an edge " .. o.w .. " px wide") end
                end
            end
        end)
    end,

    ["a crowded part's row is wider, and every edge keeps a readable width"] = function(t)
        for n = 3, 9 do
            inShop(crowded(n), nil, function(SH, g)
                for _, slot in ipairs(Body.ORDER) do
                    local list = places(SH, g, slot)
                    if #list >= 3 then
                        local _, _, pw = SH.slotRect(slot)
                        local _, _, w = SH.partRect(g, slot)
                        if #list < SH.FAN_WIDE then t.eq(w, pw, slot .. ": a short row keeps its part's width")
                        else t.ok(w > pw, slot .. ": " .. #list .. " places, widened") end
                        local least = (#list <= 6) and 16 or SH.FAN_STRIP_MIN
                        for _, focus in ipairs(list) do
                            local fan = places(SH, g, slot, focus.key)
                            apart(t, SH, slot, fan)
                            for _, e in ipairs(fan) do
                                if e.side == "front" then t.ok(e.w >= 44, slot .. ": the front card " .. e.w)
                                else t.ok(e.w >= least - 1e-6, slot .. " of " .. #list .. ": an edge " .. e.w) end
                            end
                        end
                    end
                end
            end)
        end
    end,

    ["widened rows reach over no other part, nor the stats, the creature or the offers"] = function(t)
        inShop(crowded(9), nil, function(SH, g)
            local all = {}
            for _, e in ipairs(SH.layout(g)) do
                if e.kind == "body" or e.kind == "slot" then all[#all + 1] = e end
            end
            local stats = SH.statsPlace(g)
            local half = 189 / 2                                 -- (the widest creature in the window, px)
            for i, a in ipairs(all) do
                t.ok(not overlap(a, stats), a.key .. " clear of the stats")
                t.ok(a.x >= 0 and (a.x + a.w <= SH.CX - half or a.x >= SH.CX + half), a.key .. " clear of the creature")
                t.ok(a.x + a.w <= SH.offerX(1, 7), a.key .. " clear of the offers")
                for j = i + 1, #all do t.ok(not overlap(a, all[j]), a.key .. " over " .. all[j].key) end
            end
            for _, slot in ipairs(Body.ORDER) do
                local x, y, w, h = SH.partRect(g, slot)
                for _, e in ipairs(places(SH, g, slot)) do
                    t.ok(e.x >= x - 1e-6 and e.x + e.w <= x + w + 1e-6, e.key .. " within where a dropped card lands")
                end
            end
        end)
    end,

    ["an edge too thin for III shows its marks, not a squashed numeral"] = function(t)
        inShop({}, nil, function(SH)
            local III = 36                                       -- (its width in the game's small font)
            t.ok(SH.stripNumeral(26, III), "a three-place fan's edges keep their numerals")
            for _, w in ipairs({ 10.4, 13, 17.3, 18, 23 }) do t.ok(not SH.stripNumeral(w, III), w .. " px: marks") end
        end)
    end,

    ["an Abyssal card sells from the fan, and goes to the tray"] = function(t)
        inShop({ { MAW[1] }, { MAW[2], 1, true } }, nil, function(SH, g)
            SH.ui.focus = "card:" .. MAW[2]
            local e = SH.find(SH.layout(g), SH.ui.focus)
            local h = SH.pickup(g, e)
            local T = SH.targets(g, h)
            t.ok(T.sell and T.tray1, "to SELL or the tray")
            SH.sell()
            t.eq(g.items[MAW[2]], nil, "sold")
            t.ok(g.items[MAW[1]], "the other stays")
            t.eq(SH.find(SH.layout(g), "card:" .. MAW[2]), nil, "and its card is gone")
        end)
    end,

    ["a fused pair with an Abyssal half is one card, whichever half, and wears its look"] = function(t)
        local a, b, duo = duoIn("GILLS")
        for _, half in ipairs({ a, b }) do
            inShop({ { a, 3, half == a }, { b, 3, half == b } }, { GILLS = { a = a, b = b, duo = duo } }, function(SH, g)
                local list = places(SH, g, "GILLS")
                t.eq(list[1].key, "card:" .. a, "the combined card")
                t.eq(list[1].fused, g.fusions.GILLS)
                t.eq(SH.find(list, "card:" .. b), nil, "its second card is in it")
                t.eq(SH.fusedVariant(g, g.fusions.GILLS), "negative", "the Abyssal look")
                apart(t, SH, "GILLS", list)
                SH.ui.focus = "card:" .. a
                SH.sell()
                t.ok(not g.items[a] and not g.items[b], "sold whole")
            end)
        end
    end,

    ["nothing draws a card in a part's corner any more"] = function(t)
        local src = S.read("ui_shop.lua")
        t.ok(not src:find("SH.BADGE", 1, true) and not src:find("drawBadge", 1, true))
        t.ok(src:find("variant = SH.fusedVariant(state, f)", 1, true), "the fused card's look is the one drawn")
    end,
}
