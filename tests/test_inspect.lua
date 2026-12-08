-- Inspecting (inspect.lua; the UI overhaul, phase A; the owner, 2026-11-30:
-- "What we need is the ability to hover over things or select them with a
-- controller button to inspect them and read what they do"): what a card, a
-- stat buff, a family rank and a body part say.
local Inspect = require("inspect")
local Pool = require("pool")
local H = love.filesystem.load("helpers.lua")()

local function text(info) return Inspect.text(info) end

-- The shop's panel as main.lua measures it, with a stand-in for its pixel
-- font: 12 px a letter, 21 px a line, wrapped by words.
local function measure(str, level, side)
    local width = ((side == "wide") and 910 or side and 414 or 324) - 24
    local n, used = 1, 0
    for word in str:gmatch("%S+") do
        local w = #word * 12
        if used > 0 and used + 12 + w > width then n, used = n + 1, w
        else used = used + ((used > 0) and 12 or 0) + w end
    end
    return n * 21
end

local function pane(info, over)
    local lines = {}
    for _, l in ipairs(info.lines) do if not l.inspectOnly then lines[#lines + 1] = l end end
    local P = { lines = lines, say = { text = "ON YOUR FINS, BARRACUDA FANG GOES TO THE TRAY" }, head = 81,
        buttons = true, short = 250, max = 610, sideHead = 27, measure = measure }
    for k, v in pairs(over or {}) do P[k] = v end
    if over and over.say == false then P.say = nil end
    return P, Inspect.layout(P)
end

-- Every line and the outcome placed once, in reading order, inside their
-- column and over nothing; the buttons within the panel's usual height.
local function whole(t, P, out, what)
    local seen, says, ends = {}, 0, { [false] = P.head, [true] = 0 }
    local last = 0
    for _, it in ipairs(out.items) do
        local side = it.side or false
        local h
        if it.kind == "buttons" then
            h = Inspect.BUTTON_ROW
            t.ok(it.y + h <= P.short + 0.5, what .. ": the buttons below the usual panel")
        else
            local str = P.say and P.say.text
            if it.kind == "line" then
                str = P.lines[it.n].text
                t.eq(it.n, last + 1, what .. ": in order")
                last, seen[it.n] = it.n, true
            else says = says + 1 end
            h = measure(str, out.level, side and out.wide and "wide" or side)
            t.ok(it.y + h <= (side and out.side or out.h) + 0.5, what .. ": below its column: " .. str)
        end
        t.ok(it.y >= ends[side] - 0.5, what .. ": over the text above")
        ends[side] = it.y + h
    end
    for k = 1, #P.lines do t.ok(seen[k], what .. ": dropped: " .. P.lines[k].text) end
    t.eq(says, P.say and 1 or 0, what .. ": the outcome")
    t.ok(out.h <= P.max, what .. ": no taller than the screen allows")
    t.ok(not out.level.scale, what .. ": at full size")
    if out.below then t.ok(out.side <= P.below, what .. ": the column under the offers fits") end
    if P.side then
        t.eq(out.h, P.short, what .. ": beside, never over what is under it")
        t.ok((out.side or 0) <= P.side, what .. ": the column beside fits")
    end
end

-- A mid-run body: a card in several parts, so offers pair and rank up.
local function midRun()
    local g = H.started(1)
    g.run.bosses = 1
    for _, id in ipairs({ "venom_glands", "pierce", "razor_fins", "ink_veil", "rupture_cysts", "spined_hide" }) do
        assert(Pool.def(id), id)
        Pool.take(g, id)
    end
    require("game").applyUpgrades(g)
    return g
end

return {
    -- (W75, the owner 2026-12-08: it was Abyssal's near-black on a dark panel.)
    ["the Abyssal line is written in ivory, another variant's in its colour"] = function(t)
        local ivory, dark, shiny = { 0.9, 0.9, 0.85 }, { 0.2, 0.2, 0.3 }, { 0.55, 1, 0.85 }
        Inspect.colors({ ivory = ivory, variant = { negative = dark, shiny = shiny } })
        local g = H.started(1)
        local function line(variant)
            local want = require("cards").variantName(variant)
            for _, l in ipairs(Inspect.card(g, "razor_fins", 1, variant).lines) do
                if l.text:find(want, 1, true) == 1 then return l.color end
            end
        end
        t.eq(line("negative"), ivory)
        t.eq(line("shiny"), shiny)
        Inspect.colors({ variant = false })
    end,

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
        local Families, Body = require("families"), require("body")
        local blood                                          -- (a Blood card grown, outside the Fins: BLOOD 1)
        for _, id in ipairs(require("cards").ORDER) do
            local l = Families.list(id)
            if not blood and #l == 1 and l[1] == "BLOOD" and Body.slot(id) ~= "FINS" then blood = id end
        end
        Pool.take(g, blood)
        t.eq(require("traits").familyCounts(g).BLOOD, 1)
        local s = text(Inspect.card(g, "razor_fins", 1, "shiny"))
        t.ok(s:find("BLOOD 1 TO 2", 1, true), "the rank it reaches")
        t.ok(s:find("GLOWING", 1, true) and s:find("twice", 1, true), "the variant's job (Glowing since 2026-12-08)")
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
        local E = { text = Families.each("VENOM", "text"), stinger = Families.each("VENOM", "stinger") }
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

    -- (The coherence audit, 2026-12-05: the panel dropped every line from the
    -- first that did not fit, so most offers lost their next tier, their
    -- fusion or the rank they reach.)
    ["no offer drops a line: each card, plain and iridescent, mid-run"] = function(t)
        local g = midRun()
        local grew, n = 0, 0
        for _, id in ipairs(require("cards").ORDER) do
            if not Pool.held(g, id) then
                for _, variant in ipairs({ false, "holo" }) do
                    local P, out = pane(Inspect.card(g, id, 1, variant or nil), { below = 207 })
                    whole(t, P, out, id)
                    n = n + 1
                    if out.h > P.short then grew = grew + 1 end
                    local Q, tray = pane(Inspect.card(g, id, 1, variant or nil), { side = 610 })
                    whole(t, Q, tray, id .. " in the tray")
                end
            end
        end
        t.ok(n > 300 and grew > 100, "and many need the panel grown (" .. grew .. " of " .. n .. ")")
    end,

    ["no family's ladder drops a rule, in the water or out"] = function(t)
        for _, fam in ipairs(require("families").ORDER) do
            for n = 0, 8 do
                for _, water in ipairs({ true, false }) do
                    local P, out = pane(Inspect.rank(fam, n, water), { say = false, buttons = false })
                    whole(t, P, out, fam .. " " .. n)
                end
            end
        end
    end,

    ["a short card keeps the usual panel, its buttons at the foot"] = function(t)
        local P, out = pane({ lines = { { text = "Short." } } })
        whole(t, P, out, "short")
        t.eq(out.h, 250)
        t.eq(out.items[#out.items].kind, "buttons")
        t.eq(out.items[#out.items].y, 250 - Inspect.BUTTON_ROW)
    end,

    -- (The owner, 2026-12-05: the longest panels drew at two thirds, too
    -- small to read.)
    ["past its tallest the panel closes its lines up, then goes on under the offers, never smaller"] = function(t)
        for _, level in ipairs(Inspect.LEVELS) do t.ok(not level.scale, "no level draws smaller") end
        local long = { lines = {} }
        for k = 1, 8 do long.lines[k] = { text = string.rep("word ", 20) } end
        local P, out = pane(long, { max = 5000 })
        whole(t, P, out, "room to grow")
        t.eq(out.level.gap, 4)
        local full = out.h
        P, out = pane(long, { max = full - 4 })
        whole(t, P, out, "closed up")
        t.eq(out.level.gap, 2)
        P, out = pane(long, { max = 600, below = 600 })
        whole(t, P, out, "under the offers")
        t.ok(out.below and out.side, "the rest goes on")
        local under, panel = 0, 0
        for _, it in ipairs(out.items) do
            if it.side then under = under + 1 else panel = panel + 1 end
            t.ok(not (it.kind == "buttons" and it.side), "the buttons stay in the panel")
        end
        t.ok(under > 0 and panel > under, "the panel filled first")
        -- A heading goes with its text.
        local first
        for _, it in ipairs(out.items) do if it.side and not first then first = it.n end end
        long.lines[first - 1].keep = true
        P, out = pane(long, { max = 600, below = 600 })
        whole(t, P, out, "a heading at the cut")
        for _, it in ipairs(out.items) do
            if it.kind == "line" and it.n == first - 1 then t.ok(it.side, "the heading goes with its text") end
        end
    end,

    -- (Each partner's own line said "once both are at III" again, and a card
    -- with three took nine rows.)
    ["a card with several partners names them all on one line"] = function(t)
        local Fuse, Body = require("fuse"), require("body")
        local found
        for _, slot in ipairs(Body.ORDER) do
            local m = Body.MEMBERS[slot]
            for a = 1, #m do for b = a + 1, #m do for c = 1, #m do
                if not found and c ~= a and c ~= b then
                    local g = H.started(1)
                    g.run.bosses = 2
                    Pool.take(g, m[a]); Pool.take(g, m[b])
                    g.variants = { [m[a]] = "negative" }              -- (a place stays free: none makes room)
                    local with = Fuse.partnersFor(g, m[c])
                    if #with == 2 then found = { g = g, id = m[c], with = with } end
                end
            end end end
        end
        t.ok(found, "a card with two partners")
        local lines = {}
        for _, l in ipairs(Inspect.card(found.g, found.id, 1).lines) do
            if not l.inspectOnly and l.text:find("^FUSES WITH") then lines[#lines + 1] = l.text end
        end
        t.eq(#lines, 1, "one line")
        for _, p in ipairs(found.with) do
            t.ok(lines[1]:find(Pool.name(p.partner):upper() .. ": " .. Fuse.name(p.duo):upper(), 1, true), lines[1])
        end
        local _, twice = lines[1]:gsub("AT III", "")
        t.eq(twice, 1)
    end,

    ["while a card is carried the panel keeps its height, the card's text and outcome first"] = function(t)
        local g = midRun()
        local P, out = pane(Inspect.card(g, "pearl_gullet", 1, "holo"), { fixed = true })
        t.eq(out.h, P.short)
        t.eq(out.items[1].n, 1, "the card's own text")
        local said
        for _, it in ipairs(out.items) do if it.kind == "say" then said = true end end
        t.ok(said, "and the outcome")
    end,

    ["a heading is never parted from its text by the buttons"] = function(t)
        local info = { lines = { { text = string.rep("word ", 12) }, { text = "UPGRADED TO II (459 MEAT):", keep = true },
            { text = string.rep("word ", 12) } } }
        local P, out = pane(info, { say = false })
        whole(t, P, out, "upgrade")
        for i, it in ipairs(out.items) do
            if it.kind == "line" and it.n == 2 then t.eq(out.items[i + 1].n, 3, "its text follows it") end
        end
    end,

    -- (pool.lua thins only the families neither in the water nor grown.)
    ["a family's water line is true grown or not"] = function(t)
        t.ok(text(Inspect.rank("VENOM", 0, true)):find("IN THE WATER: the shop deals it.", 1, true))
        t.ok(text(Inspect.rank("VENOM", 0, false)):find("OUT OF THE WATER: dealt rarely, until you grow one of its cards.", 1, true))
        t.ok(not text(Inspect.rank("VENOM", 0, false)):find("tide", 1, true), "no tide brings it")
        local grown = text(Inspect.rank("VENOM", 5, false))
        t.ok(grown:find("NOT IN THE WATER, BUT GROWN", 1, true) and not grown:find("rarely", 1, true), grown)
    end,

    -- (A pair fuses once both cards are at III: fuse.lua, 2026-12-04.)
    ["a part with a pair says it fuses at III + III, with their tiers"] = function(t)
        local g = H.started(1)
        Pool.take(g, "razor_fins"); Pool.take(g, "pearl_gullet")
        require("game").applyUpgrades(g)
        local ready = require("fuse").ready(g)
        t.eq(#ready, 1, "a pair")
        Pool.upgrade(g, ready[1].b)
        local s = text(Inspect.part(g, "FINS"))
        t.ok(s:find("Fuses once both its cards are at III (now I + II): Ironjaw", 1, true), s)
        t.ok(not s:find("molt", 1, true), s)
    end,

    -- (The coherence audit and its panel fix, 2026-12-05: what was left.)
    ["an offer that would take its partner's place doesn't say it fuses with it"] = function(t)
        local Fuse, Body = require("fuse"), require("body")
        local found
        for _, slot in ipairs(Body.ORDER) do
            local m = Body.MEMBERS[slot]
            for a = 1, #m do for b = 1, #m do for c = 1, #m do
                if not found and a ~= b and c ~= a and c ~= b then
                    local g = H.started(1)
                    g.run.bosses = 2
                    Pool.take(g, m[a]); Pool.take(g, m[b])
                    g.run.picks = { m[a], m[b] }
                    local out = Body.replaces(g, m[c])
                    for _, p in ipairs(Fuse.partnersFor(g, m[c])) do
                        if p.partner == out then found = { g = g, id = m[c], out = out, duo = p.duo, other = (out == m[a]) and m[b] or m[a] } end
                    end
                end
            end end end
        end
        t.ok(found, "an offer whose partner makes room for it")
        local name = Pool.name(found.out):upper()
        local s = text(Inspect.card(found.g, found.id, 1))
        for line in s:gmatch("[^\n]+") do
            if line:find("^FUSES WITH YOUR") then t.ok(not line:find("YOUR " .. name .. ":", 1, true), line) end
        end
        t.ok(s:find("TO FUSE WITH YOUR " .. name .. " (" .. Fuse.name(found.duo):upper()
            .. " AT III + III), FREE ANOTHER PLACE FIRST.", 1, true), s)
        -- Free the other card's place and it is true again: nothing makes room.
        found.g.items[found.other] = nil
        t.eq(Body.replaces(found.g, found.id), nil)
        s = text(Inspect.card(found.g, found.id, 1))
        t.ok(s:find("FUSES WITH YOUR " .. name, 1, true), s)
        t.ok(not s:find("FREE ANOTHER PLACE", 1, true), s)
    end,

    -- (The owner, 2026-12-05: count the leaving card's gems, and name any
    -- rank a swap would lose.)
    ["a swapping offer names only the ranks the swap reaches, and those it loses"] = function(t)
        local Families, Body, Traits = require("families"), require("body"), require("traits")
        local function counts(g, id, variant, out)
            -- The truth: the counts after really swapping.
            local was = Traits.familyCounts(g)
            local items, variants = {}, {}
            for k, v in pairs(g.items) do items[k] = v end
            for k, v in pairs(g.variants or {}) do variants[k] = v end
            if out then items[out] = nil; variants[out] = nil end
            items[id] = 1; variants[id] = variant
            local after = Traits.familyCounts({ items = items, variants = variants, upgrades = g.upgrades })
            return was, after
        end
        local cards = require("cards").ORDER
        local seen = { gain = 0, lost = 0, kept = 0 }
        for seed = 1, 6 do
            local g = H.started(seed)
            g.run.bosses = 2
            g.variants = g.variants or {}
            for k = seed, #cards, 3 do
                local id = cards[k]
                local slot = Body.slot(id)
                if slot and not Pool.held(g, id) and #Body.occupants(g, slot) < Body.capacity(g, slot) then
                    Pool.take(g, id)
                    g.run.picks[#g.run.picks + 1] = id
                    if k % 5 == 0 then g.variants[id] = "holo" end
                end
            end
            for _, id in ipairs(cards) do
                local out = not Pool.held(g, id) and Body.replaces(g, id)
                if out then
                    for _, variant in ipairs({ false, "holo" }) do
                        local was, after = counts(g, id, variant or nil, out)
                        local s = text(Inspect.card(g, id, 1, variant or nil))
                        for _, fam in ipairs(Families.ORDER) do
                            for _, step in ipairs(Families.RANK_STEPS) do
                                local r = Families.RANKS[fam] and Families.RANKS[fam][step]
                                if r then
                                    local a, b = (was[fam] or 0) >= step, (after[fam] or 0) >= step
                                    local gain = s:find(fam .. " " .. (was[fam] or 0) .. " TO " .. step .. ": " .. Families.rankName(r):upper(), 1, true)
                                    local line = s:match("SWAPPING [^\n]- OUT LOSES [^\n]+")
                                    local lost = line and line:find(fam .. " " .. step .. ": " .. Families.rankName(r):upper(), 1, true)
                                    t.eq(gain ~= nil, (not a) and b, id .. " for " .. out .. ": " .. fam .. " " .. step .. " reached\n" .. s)
                                    t.eq(lost ~= nil, a and not b, id .. " for " .. out .. ": " .. fam .. " " .. step .. " lost\n" .. s)
                                    if gain then seen.gain = seen.gain + 1 end
                                    if lost then seen.lost = seen.lost + 1 end
                                    if a and b and Families.counts({ out }, g.variants)[fam] then seen.kept = seen.kept + 1 end
                                end
                            end
                        end
                    end
                end
            end
        end
        t.ok(seen.gain > 0 and seen.lost > 0 and seen.kept > 0,
            "gains, losses and ranks kept all seen (" .. seen.gain .. ", " .. seen.lost .. ", " .. seen.kept .. ")")
    end,

    -- (The shop's declutter, the owner, 2026-12-05: stat rows show what
    -- matters to the creature and what has changed; the rest on inspect.)
    ["the shop's stat rows: what matters to the creature, and any other once it has changed"] = function(t)
        local bare = { { "DAMAGE", "+0%", "damage" }, { "SPIT", "2.6/S", "spit" }, { "GLOBS", "X1.00", "globs" }, { "SWIM", "340", "swim" } }
        local now = { { "DAMAGE", "+0%", "damage" }, { "SPIT", "2.6/S", "spit" }, { "GLOBS", "X1.00", "globs" }, { "SWIM", "370", "swim" },
            { "POISON", "10%", "poison" } }
        local shown, rest = Inspect.statRows(now, bare)
        local function labels(list)
            local out = {}
            for i, r in ipairs(list) do out[i] = r[1] end
            return table.concat(out, ",")
        end
        t.eq(labels(shown), "DAMAGE,SPIT,SWIM,POISON", "core rows, a changed one, a new one")
        t.eq(labels(rest), "GLOBS", "the rest")
        local info = Inspect.allStats(now, "Spitfin")
        t.eq(#info.lines, #now, "the inspect has every row")
        t.ok(text(info):find("GLOBS:  X1.00", 1, true), "the hidden one too")
    end,

    ["a creature's start is what its run began with, whatever it has grown since"] = function(t)
        local Game = require("game")
        for _, creature in ipairs(require("creatures").ORDER) do
            local g = H.started(1, creature)
            local start = {}
            for k, v in pairs(g.stats) do start[k] = v end
            local function same(why)
                local b = Game.bareState(g)
                for k, v in pairs(start) do
                    if type(v) == "number" then t.near(b.stats[k], v, 1e-9, creature .. " " .. k .. " " .. why) end
                end
            end
            same("at the start")
            Pool.take(g, "venom_glands")
            g.variants = { venom_glands = "shiny" }
            require("statbuffs").take(g, "sharper", 1)
            Game.applyUpgrades(g)
            local now = g.stats.damageBonus
            t.ok(now > start.damageBonus, "grown since")
            same("grown")
            t.eq(g.stats.damageBonus, now, "the run is left as it is")
            t.eq(g.items.venom_glands, 1)
            t.eq(g.variants.venom_glands, "shiny")
            t.eq(g.statBuffs.sharper, 1)
        end
    end,

    ["an offer that swaps nothing loses nothing"] = function(t)
        local g = H.started(1)
        for _, id in ipairs(require("cards").ORDER) do
            if require("body").slot(id) then
                t.ok(not text(Inspect.card(g, id, 1, "holo")):find("OUT LOSES", 1, true), id)
            end
        end
    end,

    ["an offer for a locked part says so once"] = function(t)
        local Shop = require("shop")
        local function said(g, purse)
            g.purse = purse
            local id = require("body").MEMBERS.HEART[1]
            local info = Inspect.card(g, id, 1)
            local say = Inspect.outcome(g, info, id, nil, 100)
            local n = 0
            for line in (text(info) .. "\n" .. say):gmatch("[^\n]+") do
                if line:find("NOT GROWN YET", 1, true) then n = n + 1 end
            end
            return n, say
        end
        local g = H.started(1)
        local heart = require("body").MEMBERS.HEART[1]
        local n, say = said(g, 500)
        t.eq(n, 1, say)
        t.eq(say, "YOUR HEART IS NOT GROWN YET: INTO THE TRAY IT CAN GO")
        n, say = said(g, 10)
        t.eq(n, 1, "short of meat, the card's line says it")
        t.eq(say, "YOU NEED 90 MORE MEAT")
        g.tray = {}
        for k = 1, Shop.TRAY do g.tray[k] = { id = "pierce", tier = 1 } end
        n, say = said(g, 500)
        t.eq(n, 1)
        t.eq(say, "YOUR HEART IS NOT GROWN YET, AND THE TRAY IS FULL")
    end,

    ["a Fins offer says its dash, and a Maw offer its glob, Jaw, bite or glow"] = function(t)
        local Body = require("body")
        local function rule(g, id, variant)
            for _, l in ipairs(Inspect.card(g, id, 1, variant).lines) do
                if l.text:find("^FINS: ") or l.text:find("^MAW: ") then return l.text end
            end
        end
        local fins, maw = Body.MEMBERS.FINS, {}
        for _, id in ipairs(Body.MEMBERS.MAW) do if id ~= "twin_cannons" then maw[#maw + 1] = id end end
        local g = H.started(1)
        t.eq(rule(g, fins[1]), "FINS: +1 DASH, +20% SPEED FOR EACH CARD GROWN HERE.")
        t.eq(rule(g, maw[1]), "MAW: +1 GLOB FOR EACH CARD PAST THE FIRST.", "the first adds none")
        Pool.take(g, maw[1]); Pool.take(g, fins[1])
        require("game").applyUpgrades(g)
        local dashes, speed = g.stats.dashCharges, g.stats.moveSpeed
        t.eq(rule(g, maw[2]), "MAW: +1 GLOB FOR EACH CARD PAST THE FIRST. THIS IS ONE.")
        t.eq(rule(g, maw[2], "negative"), "MAW: +1 GLOB FOR EACH CARD PAST THE FIRST. THIS IS ONE.",
            "an Abyssal one counts (the owner, 2026-12-05)")
        t.eq(rule(g, fins[2], "negative"), "FINS: +1 DASH, +20% SPEED FOR EACH CARD GROWN HERE.")
        t.eq(rule(g, maw[1]), nil, "not on a grown card: its part's tooltip says it")
        Pool.take(g, maw[2]); Pool.take(g, fins[2])
        require("game").applyUpgrades(g)
        t.eq(g.stats.dashCharges, dashes + 1, "as the line said")
        t.near(g.stats.moveSpeed, speed * 1.4 / 1.2, 1e-6, "+20% speed a card, added (the owner, 2026-12-08)")
        t.eq(Body.maws(g), 2)
        -- Full: the new card swaps one out, and adds no more.
        t.eq(rule(g, maw[3]), "MAW: +1 GLOB FOR EACH CARD PAST THE FIRST. IT SWAPS ONE OUT: NO MORE.")
        t.eq(rule(g, fins[3]), "FINS: +1 DASH, +20% SPEED FOR EACH CARD GROWN HERE. IT SWAPS ONE OUT: NO MORE.")
        for creature, word in pairs({ moray = "+1 JAW", harpoon_eel = "+1 BITE A DASH", anglerfish = "+20% GLOW",
            deepshell = "+1 GLOB", glass_medusa = "+1 GLOB" }) do
            local r = rule(H.started(1, creature), maw[1])
            t.ok(r:find("MAW: " .. word .. " FOR EACH", 1, true), creature .. ": " .. r)
        end
    end,

    ["the run's rerolls are pick rerolls wherever they are named"] = function(t)
        local Threat = require("threat")
        local texts = { require("descent").gainText("shrine", 0), require("workshop").text("instinct") }
        for _, r in ipairs(Threat.RULES) do
            if r.rule.rerolls then texts[#texts + 1] = Threat.ruleText(r); texts[#texts + 1] = Threat.ruleShort(r) end
        end
        t.eq(#texts, 4)
        for _, s in ipairs(texts) do t.ok(s:lower():find("pick reroll", 1, true), s) end
        local src = love.filesystem.load("source.lua")().all()             -- (main.lua and its screens)
        t.ok(src:find('Lang.t("draft.rerolls", { n = rr })', 1, true), "the pick screen's button")
        t.ok(require("lang").t("draft.rerolls", { n = 2 }):find("PICK REROLLS", 1, true), "its words")
    end,

    ["a body part says it is locked until it grows, or what it holds"] = function(t)
        local g = H.started(1)
        t.ok(text(Inspect.part(g, "EYES")):find("first boss", 1, true), "locked")
        t.ok(text(Inspect.part(g, "HEART")):find("second boss", 1, true), "locked")
        t.ok(text(Inspect.part(g, "FINS")):find("Empty", 1, true), "empty")
        t.ok(text(Inspect.part(g, "FINS")):find("What your dash does", 1, true), "its job (the systems synthesis)")
        for _, slot in ipairs(require("body").ORDER) do t.ok(require("body").job(slot), slot .. " has a job") end
    end,

    -- (W35's QA sweep: the shop rebuilt every card's name lines each frame.)
    ["a card's name lines are remembered by font, tag, room and name, and equal the lines built fresh"] = function(t)
        local font = {}                                          -- (any table: the key the widths come from)
        local function width(s) return #s * 10 end
        local builds = 0
        local function counted(s) builds = builds + 1; return width(s) end
        for _, name in ipairs({ "SPIT", "ANEMONE SPIT", "PESTILENCE OF THE DEEP" }) do
            local fresh = Inspect.nameLines(width, name, 120)
            local first = Inspect.nameLinesMemo(font, "en", counted, name, 120)
            t.eq(table.concat(first, "|"), table.concat(fresh, "|"), name .. " as built fresh")
            local made = builds
            t.ok(Inspect.nameLinesMemo(font, "en", counted, name, 120) == first, name .. ": the same lines again")
            t.eq(builds, made, name .. ": nothing measured the second time")
        end
        local a = Inspect.nameLinesMemo(font, "en", width, "ANEMONE SPIT", 120)
        t.ok(Inspect.nameLinesMemo(font, "qps", width, "ANEMONE SPIT", 120) ~= a, "another tag builds its own")
        t.ok(Inspect.nameLinesMemo(font, "en", width, "ANEMONE SPIT", 60) ~= a, "another room builds its own")
        t.ok(Inspect.nameLinesMemo({}, "en", width, "ANEMONE SPIT", 120) ~= a, "another font builds its own")
        local narrow = Inspect.nameLinesMemo(font, "en", width, "PESTILENCE OF THE DEEP", 60)
        t.eq(table.concat(narrow, "|"), table.concat(Inspect.nameLines(width, "PESTILENCE OF THE DEEP", 60), "|"), "a narrow room")
    end,
}
