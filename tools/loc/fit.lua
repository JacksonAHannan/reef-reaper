-- The fit report: how much of the game's text overflows its room as the text
-- grows longer (localisation L5; the owner's L6: taller cards, tighter
-- English, a short text plus inspect on narrow picks). A translation into
-- German or French runs about 15-30% longer than the English; the
-- pseudo-language (lang.lua, accents off) lengthens every string by a growth
-- and measures it in the game's own pixel fonts.
--
--   lovec tools/loc fit [--growth 0,0.15,0.3] [--list layout]
--
-- Card texts (every card's text at every tier, for every creature that reads
-- its own, and the grafts' and stat upgrades'), each in the rooms it is
-- drawn in, read from the drawing code (Fit.geometry), so a change of layout
-- is measured as drawn:
--   collection   the roomiest card: the Collection's, CARD_W wide, no footnote
--   pick         the three-card pick: 224 wide, a one-line footnote
--   pick4        the four-card pick (the Third Eye): DRAFT_NARROW_W wide, a
--                one-line footnote; a card's short text where it has one
--   graft        a graft's card (ui.GRAFT_CARD), a one-line footnote
--   rank note, replaces note, shapes note, shaped-by note (each on pick and
--                pick4)   a footnote on the pick's cards: a family rank's
--                ("BLOOD 2: BLOOD FRENZY"), "REPLACES {card} {tier}", "SHAPES
--                YOUR {card}", "SHAPED BY {card}". Each is always one line
--                (fit.lua Fit.note), so the texts above count it as one. It is
--                squeezed, else its short form ("BLOOD 2", "REPLACES {card}"),
--                else a card's name cut with "...", else cut: "over" is the
--                ones that lose more than a name's end (a rank note cut whole;
--                a card's name cut).
--   stat4        a stat upgrade on the four-card pick (no art)
--   tooltip      the pick's inspect pane (ui.drawTooltip): a card's whole
--                inspect (its text, the tiers to come, its family's bonus)
--                in one pane on the screen
--   pane         the shop's inspect pane at its tallest, one column
-- "with a variant": the same card with a variant's pill on its foot.
-- Then every other string with a box in lang/en.lua's meta (width and lines:
-- the settings, footers, the HUD's words ...) as tools/loc check measures
-- it, by area.

local Lang = require("lang")
local Common = require("tools.loc.common")
local Check = require("tools.loc.check")

local Fit = {}

-- The numbers the drawing code sets, read from it: each pattern's captures.
-- A pattern the code no longer has stops the report (a layout moved).
Fit.SOURCES = {
    card = { "ui_cards.lua", "local CARD_W, CARD_H, CARD_GAP, CARD_Y = (%d+), (%d+)" },
    pickW = { "ui_cards.lua", "draftUI%.cardW = %(n >= 4%) and ui%.DRAFT_NARROW_W or (%d+)" },
    narrowW = { "ui_cards.lua", "ui%.DRAFT_NARROW_W = (%d+)" },
    graft = { "ui_cards.lua", "ui%.GRAFT_CARD = { w = (%d+), gap = %d+, h = (%d+)" },
    art = { "ui_cards.lua", "ui%.ART_W, ui%.ART_H = %d+, (%d+)" },
    artTop = { "ui_cards.lua", "local ax, ay = math%.floor%(x %+ %(w %- aw%) / 2%), y %+ (%d+)" },
    nameGap = { "ui_cards.lua", "nameY = ay %+ ah %+ (%d+)" },
    statTop = { "ui_cards.lua", "or %(high and (%d+) or %d+%)" },
    tooltip = { "ui_cards.lua", "local W, pad = (%d+), (%d+)" },
    wider = { "ui_cards.lua", "ui%.TOOLTIP_WIDER = { (%d+), (%d+) }" },
    offer = { "ui_shop.lua", "SH%.OFFER_Y, SH%.OFFER_W, SH%.OFFER_H, SH%.TAG_H = (%d+), (%d+)" },
    grid = { "ui_shop.lua", "SH%.GRID_X, SH%.GRID_GAP, SH%.ROW_PITCH = SH%.PANEL_X %+ (%d+), (%d+)" },
    panel = { "ui_shop.lua", "SH%.PANEL_X = (%d+) %+ SH%.OX" },
    ox = { "ui_shop.lua", "SH%.OX = (%d+)" },
    vr = { "ui_shop.lua", "SH%.VR = VIEW_W %- (%d+)" },
    paneX = { "ui_shop.lua", "SH%.PANE_X = SH%.GRID_X %+ 3 %* SH%.OFFER_W %+ 2 %* SH%.GRID_GAP %+ (%d+)" },
    foot = { "app.lua", "app%.FOOT_H%s*= (%d+)" },
}

function Fit.geometry(root)
    local G, files = {}, {}
    for name, src in pairs(Fit.SOURCES) do
        files[src[1]] = files[src[1]] or assert(Common.read(root .. "/" .. src[1]), "cannot read " .. src[1])
        local found = { files[src[1]]:match(src[2]) }
        assert(#found > 0, src[1] .. " no longer has " .. src[2] .. " (tools/loc/fit.lua Fit.SOURCES)")
        for i, v in ipairs(found) do found[i] = tonumber(v) end
        G[name] = found
    end
    local oy = G.offer[1]
    local gridX = G.panel[1] + G.ox[1] + G.grid[1]
    local paneX = gridX + 3 * G.offer[2] + 2 * G.grid[2] + G.paneX[1]
    return {
        cardW = G.card[1], cardH = G.card[2], pickW = G.pickW[1], narrowW = G.narrowW[1],
        graftW = G.graft[1], graftH = G.graft[2], artH = G.art[1], artTop = G.artTop[1], nameGap = G.nameGap[1],
        statTop = G.statTop[1], tipW = G.tooltip[1], tipPad = G.tooltip[2], tipWider = G.wider,
        paneW = (1280 - G.vr[1]) - paneX, paneY = oy, paneMax = 720 - G.foot[1] - 4 - oy,
    }
end

-- Every card text, once: { id, creature, tier, en } (a creature's own text
-- only where it differs), the grafts' and the stat upgrades' by creature.
function Fit.texts()
    local Pool, Creatures = require("pool"), require("creatures")
    local Grafts, SB = require("grafts"), require("statbuffs")
    local cards, seen = {}, {}
    local was = Lang.current
    Lang.setLanguage("en")
    for _, id in ipairs(Pool.ORDER) do
        for tier = 1, Pool.MAX_TIER do
            local base = Pool.text(id, nil, tier)
            local k = id .. "|" .. tier .. "|" .. base
            if not seen[k] then seen[k] = true; cards[#cards + 1] = { id = id, tier = tier, en = base } end
            for _, c in ipairs(Creatures.ORDER) do
                local s = Pool.text(id, c, tier)
                k = id .. "|" .. tier .. "|" .. s
                if not seen[k] then seen[k] = true; cards[#cards + 1] = { id = id, creature = c, tier = tier, en = s } end
            end
        end
    end
    local grafts = {}
    local gids = Common.keys(Grafts.DEFS)
    for _, id in ipairs(gids) do grafts[#grafts + 1] = { id = id, tier = 1, en = Pool.text(id, nil, 1) } end
    local stats = {}
    for _, c in ipairs(Creatures.ORDER) do
        for _, k in ipairs(SB.ORDER) do
            local S = SB.def(k, { creatureId = c })
            stats[#stats + 1] = { key = k, creature = c, en = SB.text(S) .. "." }
        end
    end
    Lang.setLanguage(was)
    return cards, grafts, stats
end

-- Runs fn with the text grown by g (0: English; else the pseudo-language,
-- unaccented, g longer, in brackets).
function Fit.grown(g, fn)
    local was, growth, accents = Lang.current, Lang.PSEUDO_GROWTH, Lang.pseudoAccents
    if g > 0 then
        Lang.PSEUDO_GROWTH, Lang.pseudoAccents = g, false
        Lang.setLanguage(Lang.PSEUDO)
    else
        Lang.setLanguage("en")
    end
    local ok, a, b = pcall(fn)
    Lang.setLanguage(was)
    Lang.PSEUDO_GROWTH, Lang.pseudoAccents = growth, accents
    if not ok then error(a, 0) end
    return a, b
end

-- The line height and wrapped line count of the small (body) font.
local function measurer(fonts)
    local face = "font_pixel_small"
    local lh = 7 * 3
    return lh, function(text, width)
        return Check.lines(function(t) return fonts.width(face, t) end, text, width)
    end
end

-- Whether a card's text (n lines) fits an art card's face, w by h, with
-- noteLines of footnote, and a variant's pill or not (ui_cards.lua
-- drawCardShell: the text 2 under the name at least, ending by the
-- footnote).
function Fit.faceRoom(G, h, noteLines, variant, lh)
    local Sprites = require("sprites")
    local below = G.artTop + G.artH + G.nameGap + lh
    local floor = Sprites.cardFoot(h, lh, variant) - noteLines * lh
    return math.floor((floor - below - 2) / lh)
end

-- The pick's inspect pane (ui.drawTooltip) for card e, W wide: its height.
local function tooltipH(G, e, lh, lines, W)
    local Inspect = require("inspect")
    local info = Inspect.card(nil, e.id, e.tier)
    local tw = W - 2 * G.tipPad
    local h = G.tipPad + lh + 4 + lines(info.sub or "", tw) * lh + 8
    for _, l in ipairs(info.lines or {}) do h = h + lines(l.text, tw) * lh + 6 end
    return h + G.tipPad - 6
end

-- The shop's pane at its tallest, one column, its smallest spacing: the
-- card's title, sub, lines and buttons (inspect.lua Inspect.layout).
local function paneH(G, e, lh, lines)
    local Inspect = require("inspect")
    local info = Inspect.card(nil, e.id, e.tier)
    local tw = G.paneW - 24
    local h = 10 + lines(info.title or "", tw) * lh + 2 + lines(info.sub or "", tw) * lh + 6
    for _, l in ipairs(info.lines or {}) do h = h + lines(l.text, tw) * lh + 2 end
    return h + Inspect.BUTTON_ROW + Inspect.FOOT
end

-- Every family rank's footnote on a pick card: { text, short }, in the language
-- now set (ui_cards.lua drawItemCard builds the same two).
function Fit.rankNotes()
    local Families = require("families")
    local out = {}
    for _, f in ipairs(Common.keys(Families.RANKS)) do
        for _, step in ipairs(Families.RANK_STEPS) do
            local r = Families.RANKS[f][step]
            if r then
                local words = { family = Lang.upper(Families.name(f)), step = step, rank = Lang.upper(Families.rankName(r)) }
                out[#out + 1] = { family = f, step = step, text = Lang.t("card.note.rank", words),
                    short = Lang.t("card.note.rank_short", words) }
            end
        end
    end
    return out
end

-- Every footnote that names a card, as ui_cards.lua drawItemCard builds them:
-- "REPLACES {card} {tier}" for each card that can be replaced at each tier (a
-- slot card), "SHAPES YOUR {card}" for each shot card the Twin Maws shapes,
-- "SHAPED BY {card}" for the Twin Maws. Each { text, short, build, name }, in
-- the language now set.
function Fit.cardNotes(FitLib)
    local Pool, Body, Shots = require("pool"), require("body"), require("shots")
    local replaces, shapes, shapedBy = {}, {}, {}
    local function add(list, key, shortKey, card, extra)
        local name = Lang.upper(Pool.name(card))
        local text, short, build = FitLib.named(key, shortKey, name, extra)
        list[#list + 1] = { id = card, text = text, short = short, build = build, name = name }
        return list[#list]
    end
    for _, slot in ipairs(Body.ORDER) do
        for _, id in ipairs(Body.MEMBERS[slot]) do
            for tier = 1, Pool.MAX_TIER do
                add(replaces, "card.note.replaces", "card.note.replaces_short", id, { tier = Pool.ROMAN[tier] }).tier = tier
            end
        end
    end
    for _, sid in ipairs(Common.keys(Shots.NOT_GLOB)) do
        add(shapes, "card.note.shapes", "card.note.shapes_short", sid)
    end
    add(shapedBy, "card.note.shaped_by", "card.note.shaped_by_short", "twin_cannons")
    return replaces, shapes, shapedBy
end

-- The footnote rows (rank, replaces, shapes, shaped-by) on each pick.
Fit.NOTE_ROWS = {}
for _, kind in ipairs({ "rank note", "replaces note", "shapes note", "shaped-by note" }) do
    for _, pick in ipairs({ "pick", "pick4" }) do Fit.NOTE_ROWS[#Fit.NOTE_ROWS + 1] = kind .. ", " .. pick end
end

-- A card's short text on a narrow pick, where it has one (pool.lua Pool.short).
function Fit.shortText(e)
    return e.id and not e.key and require("pool").short(e.id, e.creature, e.tier) or nil
end

-- Overflows by layout at growth g: { name = { over, total, list } }.
function Fit.measure(root, G, sets, g)
    local Pool, SB = require("pool"), require("statbuffs")
    local fonts = require("tools.loc.fonts").coverage(root):language("en")
    local lh, lines = measurer(fonts)
    local out = {}
    local function count(name, list, fits)
        local r = { over = 0, total = #list, list = {} }
        for _, e in ipairs(list) do
            local ok, why = fits(e)
            if not ok then
                r.over = r.over + 1
                r.list[#r.list + 1] = (e.id or e.key) .. (e.creature and ("/" .. e.creature) or "") .. " "
                    .. (e.tier and Pool.ROMAN[e.tier] or "") .. ": " .. why
            end
        end
        out[name] = r
    end
    return Fit.grown(g, function()
        local function textOf(e)
            if e.key then return SB.text(SB.def(e.key, { creatureId = e.creature })) .. "." end
            return Pool.text(e.id, e.creature, e.tier)
        end
        local function face(w, h, note, variant, short)
            local room = Fit.faceRoom(G, h, note, variant, lh)
            return function(e)
                local s = short and Fit.shortText(e) or textOf(e)
                local n = lines(s, w - 36)
                return n <= room, n .. " lines of " .. room
            end
        end
        count("collection", sets.cards, face(G.cardW, G.cardH, 0, false))
        count("collection, with a variant", sets.cards, face(G.cardW, G.cardH, 0, true))
        count("pick", sets.cards, face(G.pickW, G.cardH, 1, false))
        count("pick, with a variant", sets.cards, face(G.pickW, G.cardH, 1, true))
        count("pick4", sets.cards, face(G.narrowW, G.cardH, 1, false, true))
        count("pick4, with a variant", sets.cards, face(G.narrowW, G.cardH, 1, true, true))
        count("pick4, full text", sets.cards, face(G.narrowW, G.cardH, 1, false))
        count("graft", sets.grafts, face(G.graftW, G.graftH, 1, false))
        -- A rank note is one line on a card, whatever it says (Fit.note): how
        -- many are squeezed, take their short form or are cut (the last is
        -- "over"). Its room is the card's text width, w - 36.
        local face = "font_pixel_small"
        -- (The game's fit.lua by its path: from here "fit" is this file.)
        local FitLib = assert(loadfile(root .. "/fit.lua"))()
        local font = { getWidth = function(_, s) return fonts.width(face, s) end }
        local replaces, shapes, shapedBy = Fit.cardNotes(FitLib)
        local groups = { { "rank note", Fit.rankNotes() }, { "replaces note", replaces }, { "shapes note", shapes },
            { "shaped-by note", shapedBy } }
        for _, grp in ipairs(groups) do
            for _, room in ipairs({ { grp[1] .. ", pick", G.pickW - 36 }, { grp[1] .. ", pick4", G.narrowW - 36 } }) do
                local how = { as_is = 0, squeezed = 0, short = 0, cut = 0 }
                count(room[1], grp[2], function(e)
                    local shown, kind = FitLib.note(font, e.text, e.short, room[2], e.build, e.name)
                    local tw = fonts.width(face, shown)
                    local which = (kind == "full") and ((tw <= room[2]) and "as_is" or "squeezed") or kind
                    how[which] = how[which] + 1
                    return kind ~= "cut", shown .. " is wider than " .. room[2] .. " even squeezed"
                end)
                out[room[1]].how = how
            end
        end
        count("stat4", sets.stats, function(e)
            local room = math.floor((G.cardH - 20 - lh - 8 - G.statTop) / lh)
            local n = lines(textOf(e), G.narrowW - 36)
            return n <= room, n .. " lines of " .. room
        end)
        count("tooltip", sets.cards, function(e)
            local h = tooltipH(G, e, lh, lines, G.tipW)
            for _, W in ipairs(G.tipWider) do                 -- (it widens to fit)
                if h <= 720 - 16 then break end
                h = tooltipH(G, e, lh, lines, W)
            end
            return h <= 720 - 16, h .. " px of " .. (720 - 16)
        end)
        count("pane", sets.cards, function(e)
            local h = paneH(G, e, lh, lines)
            return h <= G.paneMax, h .. " px of " .. G.paneMax
        end)
        return out
    end)
end

-- Every other boxed string (en.meta width and lines), as tools/loc check
-- measures it at growth g: overflows by area (the key's first part).
function Fit.boxes(root, en, g)
    local fonts = require("tools.loc.fonts").coverage(root):language("en")
    local data
    if g > 0 then
        local growth = Lang.PSEUDO_GROWTH
        Lang.PSEUDO_GROWTH = g
        data = Check.pseudoTable(en, true)
        Lang.PSEUDO_GROWTH = growth
    else
        data = { lang = "en", strings = en.strings }
    end
    local R = Check.language(en, g > 0 and Lang.PSEUDO or "en", data, fonts, { partial = true })
    local boxed, areas = {}, {}
    for _, key in ipairs(Common.keys(en.strings)) do
        local m = Common.meta(en, key)
        if m.width and not key:find("^card%.") and not key:find("^graft%.") then
            local area = key:match("^[^.]+")
            boxed[key] = area
            areas[area] = areas[area] or { over = 0, total = 0, list = {} }
            areas[area].total = areas[area].total + 1
        end
    end
    for _, i in ipairs(R.issues) do
        local key = i.key:gsub("#.*$", "")
        if i.kind == "box" and boxed[key] then
            local a = areas[boxed[key]]
            if not a.list[key] then
                a.over = a.over + 1
                a.list[key] = i.text
            end
        end
    end
    return areas
end

function Fit.run(root, words, opts)
    local growths = {}
    for g in tostring(opts.growth or "0,0.15,0.3"):gmatch("[^,]+") do growths[#growths + 1] = tonumber(g) end
    local G = Fit.geometry(root)
    local en = assert(Common.loadLang(root, "en"), "lang/en.lua is missing")
    local cards, grafts, stats = Fit.texts()
    local sets = { cards = cards, grafts = grafts, stats = stats }
    io.write(string.format("Card texts: %d (cards at every tier and creature), %d grafts, %d stat upgrades\n",
        #cards, #grafts, #stats))
    io.write(string.format("Rooms: card %dx%d, pick %d, four-card pick %d, graft %dx%d, inspect pane %d wide (to %d px), shop pane %d wide (to %d px)\n",
        G.cardW, G.cardH, G.pickW, G.narrowW, G.graftW, G.graftH, G.tipW, 720 - 16, G.paneW, G.paneMax))
    local results, boxes = {}, {}
    for i, g in ipairs(growths) do
        results[i] = Fit.measure(root, G, sets, g)
        boxes[i] = Fit.boxes(root, en, g)
    end
    local function head(wide)
        local s = string.format("  %-28s", "")
        for _, g in ipairs(growths) do s = s .. string.format("%" .. (wide or 12) .. "s", g == 0 and "English" or string.format("+%d%%", g * 100 + 0.5)) end
        io.write(s .. "\n")
    end
    io.write("\nCard texts overflowing (of the texts that layout draws):\n")
    head()
    local order = { "collection", "collection, with a variant", "pick", "pick, with a variant", "pick4", "pick4, with a variant",
        "pick4, full text", "graft", "stat4", "tooltip", "pane" }
    for _, n in ipairs(Fit.NOTE_ROWS) do order[#order + 1] = n end
    for _, name in ipairs(order) do
        local s = string.format("  %-28s", name)
        for i in ipairs(growths) do s = s .. string.format("%12s", results[i][name].over .. "/" .. results[i][name].total) end
        io.write(s .. "\n")
    end
    io.write("\nFootnotes, one line on a card (as is / squeezed / short form / cut):\n")
    head(16)
    for _, name in ipairs(Fit.NOTE_ROWS) do
        local s = string.format("  %-28s", name)
        for i in ipairs(growths) do
            local h = results[i][name].how
            s = s .. string.format("%16s", h.as_is .. "/" .. h.squeezed .. "/" .. h.short .. "/" .. h.cut)
        end
        io.write(s .. "\n")
    end
    io.write("\nOther boxed strings overflowing (lang/en.lua meta width and lines), by area:\n")
    head()
    local areas = Common.keys(boxes[1])
    for _, a in ipairs(areas) do
        local s = string.format("  %-28s", a)
        for i in ipairs(growths) do s = s .. string.format("%12s", boxes[i][a].over .. "/" .. boxes[i][a].total) end
        io.write(s .. "\n")
    end
    if opts.list then
        for i, g in ipairs(growths) do
            local r = results[i][opts.list]
            local list = r and r.list
            if not list and boxes[i][opts.list] then
                list = {}
                for key, why in pairs(boxes[i][opts.list].list) do list[#list + 1] = key .. ": " .. why end
                table.sort(list)
            end
            io.write(string.format("\n%s at %s:\n", opts.list, g == 0 and "English" or string.format("+%d%%", g * 100 + 0.5)))
            for _, line in ipairs(list or {}) do io.write("  " .. line .. "\n") end
        end
    end
    return 0
end

return Fit
