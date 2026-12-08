-- The screens' text fits its room (main.lua and its screens): a longer card
-- or creature text added later fails here instead of running off a card or
-- the screen. Widths come from the pixel fonts' own sheets, read as images
-- (no window needed); the sizes of the places from the lines that set them.

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function read(path)
    local f = assert(io.open(repoRoot() .. "/" .. path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local SCALE, VIEW_H = 3, 720
local manifest

-- A pixel font as the game makes it (sprites.lua Sprites:font): its glyphs
-- lie along a strip, parted by columns of the first pixel's colour.
local function font(name)
    manifest = manifest or assert(loadstring(read("assets/sprites/manifest.lua")))()
    local e = manifest[name]
    local data = love.image.newImageData(love.filesystem.newFileData(read("assets/sprites/" .. e.image), e.image))
    local sr, sg, sb, sa = data:getPixel(0, 0)
    local function parts(x)
        local r, g, b, a = data:getPixel(x, 0)
        return r == sr and g == sg and b == sb and a == sa
    end
    local adv, x, W = {}, 0, data:getWidth()
    for ch in e.glyphs:gmatch(".") do
        while x < W and parts(x) do x = x + 1 end
        local from = x
        while x < W and not parts(x) do x = x + 1 end
        adv[ch] = (x - from + (e.extraSpacing or 0)) * SCALE
    end
    local F = { height = (e.glyphHeight or e.frameH) * SCALE }
    function F.width(text)
        local w = 0
        for ch in text:gmatch(".") do w = w + (adv[ch] or 0) end
        return w
    end
    -- Its lines in a room w wide, broken at spaces.
    function F.lines(text, w)
        local n = 0
        for para in (text .. "\n"):gmatch("([^\n]*)\n") do
            local cur
            n = n + 1
            for word in para:gmatch("%S+") do
                local try = cur and (cur .. " " .. word) or word
                if cur and F.width(try) > w then n, cur = n + 1, word else cur = try end
            end
        end
        return n
    end
    return F
end

-- The numbers main.lua or its screens set on the line matching pattern.
local presentation
local function setting(pattern)
    presentation = presentation or love.filesystem.load("source.lua")().all()
    local found = { presentation:match(pattern) }
    assert(#found > 0, "main.lua and its screens no longer have " .. pattern)
    for i, v in ipairs(found) do found[i] = tonumber(v) end
    return unpack(found)
end

return {
    -- (The owner, 2026-12-05: the long names were squeezed to half their
    -- width on a seven-card shop, the tray and the route cards.)
    ["every card's and fusion's name fits a shop card at full size, in three lines at most"] = function(t)
        local Pool, Cards, Fuse, Inspect = require("pool"), require("cards"), require("fuse"), require("inspect")
        local small = font("font_pixel_small")
        local ox = setting("SH%.OX = (%d+)")
        local panel = setting("SH%.PANEL_X = (%d+) %+ SH%.OX") + ox
        local offer = setting("SH%.OFFER_Y, SH%.OFFER_W, SH%.OFFER_H, SH%.TAG_H = %d+, (%d+)")
        local gx, gap = setting("SH%.GRID_X, SH%.GRID_GAP, SH%.ROW_PITCH = SH%.PANEL_X %+ (%d+), (%d+)")
        gx = panel + gx
        local pane = gx + 3 * offer + 2 * gap + setting("SH%.PANE_X = SH%.GRID_X %+ 3 %* SH%.OFFER_W %+ 2 %* SH%.GRID_GAP %+ (%d+)")
        local back, sgap = setting("SH%.SEVEN_X, SH%.SEVEN_GAP = SH%.GRID_X %- (%d+), (%d+)")
        local edge = setting("return math%.floor%(%(SH%.PANE_X %- (%d+) %- SH%.SEVEN_X")
        local seven = math.floor((pane - edge - (gx - back) - 3 * sgap) / 4)
        local tray = setting("SH%.TRAY_W = (%d+)")
        local trayH = setting("SH%.ROW_Y, SH%.ROW_H = %d+, (%d+)")
        local narrow = setting("SH%.NARROW_W, SH%.TALL_H = (%d+)")
        local wideBy, narrowBy = setting("return w %- %(%(w >= SH%.NARROW_W%) and (%d+) or (%d+)%)")
        local names = {}
        for _, id in ipairs(Cards.ORDER) do names[#names + 1] = Pool.name(id):upper() end
        for _, d in ipairs(Fuse.ORDER) do names[#names + 1] = Fuse.name(d):upper() end
        local words = {}
        for _, w in ipairs({ offer, seven, tray }) do
            local room = w - ((w >= narrow) and wideBy or narrowBy)
            for _, name in ipairs(names) do
                local lines = Inspect.nameLines(small.width, name, room)
                t.ok(#lines <= 3, name .. " takes " .. #lines .. " lines on a card " .. w .. " wide")
                for _, line in ipairs(lines) do
                    t.ok(small.width(line) <= room, name .. ": " .. line .. " is " .. small.width(line) .. " of " .. room
                        .. " (a break for inspect.lua BREAKS)")
                end
                for word in name:gmatch("%S+") do words[word] = true end
            end
        end
        for word, at in pairs(Inspect.BREAKS) do
            t.ok(words[word], word .. " is in no name")
            t.eq((at[1]:gsub("%-$", "")) .. at[2], word, "its two parts")
        end
        -- Three lines (closed up by 3 px) fit a tray card under its top strip.
        local strip = 8 + small.height + 2
        t.ok(3 * (small.height - 3) <= trayH - 8 - strip, "a tray card " .. trayH .. " high")
    end,

    -- (Localisation: where a word may break is a language's own.)
    ["a name breaks by its language's own table: English's as it was, none for the rest until a translator supplies one"] = function(t)
        local Lang, Inspect = require("lang"), require("inspect")
        local was = Lang.current
        local function w(text) return #text * 10 end
        t.eq(table.concat(Inspect.nameLines(w, "ANEMONE", 50), "|"), "ANEM-|ONE", "English breaks ANEMONE")
        Lang.setLanguage("qps")
        t.eq(table.concat(Inspect.nameLines(w, "ANEMONE", 50), "|"), "ANEMONE", "the pseudo-language has no table")
        t.eq(Inspect.breaksFor("de"), Inspect.breaksFor("fr"), "a language with none breaks nothing")
        Inspect.BREAKS_BY_LANG.zz = { ANEMONE = { "AN-", "EMONE" } }
        Lang.setLanguage(was)
        t.eq(table.concat(Inspect.nameLines(w, "ANEMONE", 50), "|"), "ANEM-|ONE", "English again")
        t.eq(Inspect.breaksFor("zz").ANEMONE[1], "AN-", "a translator's table is read by its code")
        Inspect.BREAKS_BY_LANG.zz = nil
    end,

    ["every route's theme fits its water's card at full size, under the name if need be"] = function(t)
        local Tides, Waves = require("tides"), require("waves")
        local small = font("font_pixel_small")
        local ox = setting("SH%.OX = (%d+)")
        local panel = setting("SH%.PANEL_X = (%d+) %+ SH%.OX") + ox
        local gx = panel + setting("SH%.GRID_X, SH%.GRID_GAP, SH%.ROW_PITCH = SH%.PANEL_X %+ (%d+)")
        local vr = 1280 - setting("SH%.VR = VIEW_W %- (%d+)")
        local w = math.floor((vr - gx - setting("SH%.TIDE_W = math%.floor%(%(SH%.VR %- SH%.GRID_X %- (%d+)%) / 2%)")) / 2)
        local h = setting("SH%.TIDE_Y, SH%.TIDE_H = %d+, (%d+)")
        local below = setting("local dy = below and (%d+) or %d+")
        for id in pairs(Waves.THEMES) do
            t.ok(32 + small.width(Waves.themeName(id)) <= w - 10, Waves.themeName(id))
        end
        local Lang = require("lang")
        for id in pairs(Tides.DEFS) do
            -- One line each, or the theme's own row would push the reward out.
            t.ok(small.width(Lang.t("tide.line.danger", { danger = Tides.dangerShort(id) })) <= w - 16, id .. "'s danger")
            t.ok(small.width(select(2, Tides.reward(id))) <= w - 16, id .. "'s reward")
            t.ok(small.width(select(2, Tides.reward(id, { banish = true }))) <= w - 16,
                id .. "'s reward before the banish opens")
        end
        t.ok(below + 2 * small.height + 1 <= h - 6, "the two lines under a theme end inside the card")
    end,

    ["every trophy's text and rank line fit its card"] = function(t)
        local Pool, Trophies, Families = require("pool"), require("trophies"), require("families")
        local small = font("font_pixel_small")
        local w, h = setting("ui%.TROPHY_CARD = { w = (%d+), gap = %d+, h = (%d+)")
        t.eq(small.width("0"), 12, "the sheet reads as the game's font does")
        for id in pairs(Trophies.CARDS) do
            local note = 1
            for _, f in ipairs(Families.list(id)) do
                for _, step in ipairs(Families.RANK_STEPS) do
                    local r = Families.RANKS[f][step]
                    if r then note = math.max(note, small.lines(f .. " " .. step .. ": " .. Families.rankName(r):upper(), w - 36)) end
                end
            end
            -- drawCardShell: the text from 146 down, 8 clear of the footnote.
            local need = 146 + small.lines(Pool.text(id, nil, 1), w - 36) * small.height + 8 + note * small.height + 20
            t.ok(need <= h, id .. " needs " .. need .. " px of " .. h)
        end
    end,

    -- (The owner, 2026-12-05: the variant's label above the tier ornament,
    -- the footnote above the label.) An item's card is the Collection's: play
    -- opens no item pick (its card, ui.ITEM_CARD, went with it).
    ["every item's text clears its Collection card's variant label and ornament"] = function(t)
        local Pool, Creatures = require("pool"), require("creatures")
        local Sprites = require("sprites")
        local small, mid = font("font_pixel_small"), font("font_pixel")
        local lh = small.height
        local artH = setting("ui%.ART_W, ui%.ART_H = %d+, (%d+)")
        local below = 16 + artH + 10 + mid.height                    -- (drawCardShell: where an art card's name ends)
        local cw, ch = setting("local CARD_W, CARD_H, CARD_GAP, CARD_Y = (%d+), (%d+)")

        -- The label ends above the ornament, a footnote above the label.
        local foot, centre = Sprites.cardFoot(ch, lh, true)
        local _, _, ornament = Sprites.tierPlace(cw, ch)
        t.ok(centre + (lh + 8) / 2 <= ornament, "the label clears the ornament")
        t.ok(foot <= centre - (lh + 8) / 2, "the footnote clears the label")
        t.ok(Sprites.cardFoot(ch, lh, false) <= ornament, "and without a variant, the ornament")

        local function lines(id, w)
            local n = 0
            for tier = 1, 3 do
                for _, c in ipairs(Creatures.ORDER) do n = math.max(n, small.lines(Pool.text(id, c, tier), w - 36)) end
            end
            return n
        end
        for _, id in ipairs(Pool.ORDER) do
            for _, variant in ipairs({ false, true }) do
                -- The Collection's card: no footnote (ui.drawCollCard).
                local tall = lines(id, cw) * lh
                local floor = Sprites.cardFoot(ch, lh, variant)
                local bottom = Sprites.cardTextTop(below, tall, floor) + tall
                t.ok(bottom <= floor, id .. " ends at " .. bottom .. " of the Collection's " .. floor)
            end
        end
    end,

    ["every stat upgrade's text fits a card of the four-card pick"] = function(t)
        local SB, Creatures = require("statbuffs"), require("creatures")
        local small = font("font_pixel_small")
        local w = setting("ui%.DRAFT_NARROW_W = (%d+)")
        local h = setting("local CARD_W, CARD_H, CARD_GAP, CARD_Y = %d+, (%d+)")
        local room = h - 20 - small.height - 8      -- (above one line of the stat's values)
        for _, c in ipairs(Creatures.ORDER) do
            for _, k in ipairs(SB.ORDER) do
                local need = 146 + small.lines(SB.text(SB.def(k, { creatureId = c })) .. ".", w - 36) * small.height
                t.ok(need <= room, c .. " " .. k .. " needs " .. need .. " px of " .. room)
            end
        end
    end,

    ["every creature's panel ends on the screen, its warning too"] = function(t)
        local Creatures = require("creatures")
        local small, big = font("font_pixel_small"), font("font_pixel_large")
        local w, rw = setting("ui%.TITLE_W, ui%.TITLE_RIGHT_W = (%d+), (%d+)")
        local logoScale = setting("ui%.LOGO_SMALL = ([%d%.]+)")
        local roster = setting("ui%.ROSTER_H = (%d+)")
        local lw = w - 48 - 40 - rw
        manifest = manifest or assert(loadstring(read("assets/sprites/manifest.lua")))()
        local top = 34 + math.floor(manifest.logo.frameH * SCALE * logoScale)
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.get(id)
            -- drawTitle's left column: the name, the description, the traits
            -- (the longest ASPECT line) and the record.
            local name = (big.width(Creatures.name(id):upper()) <= lw) and big.height or small.height
            local spitNote = Creatures.note(id, "spit")
            local traits = { (c.weapon == "glob") and ("automatic" .. (spitNote and (", " .. spitNote) or ""))
                or (Creatures.note(id, "weapon") or ""),
                (c.weapon == "none" and c.dashBurst) and "bites through fish" or "darts through danger",
                "none: choose a family always in the water" }
            if c.jaw then traits[#traits + 1] = Creatures.note(id, "jaw") or "" end
            local left = name + 6 + small.lines(Creatures.blurb(id), lw) * small.height + 12
            for _, line in ipairs(traits) do left = left + small.lines(line, lw - 96) * (small.height + 2) end
            left = left + 12 + small.height
            local warn = "One hit with no chitin left ends the run." .. ((not c.jaw) and ""
                or ((c.jaw == "gorge") and " A Gorge charge used as you're hit can save you."
                    or " A Jaw charge used as you're hit can save you."))
            local bottom = top + 12 + 12 + roster + 18 + left + 22 + (21 + 6) + 24 + 8
                + small.lines(warn, w - 48) * small.height
            t.ok(bottom <= VIEW_H - 14, id .. "'s panel ends at " .. bottom)
        end
    end,

    -- (W32, 2026-12-06: RECORDS' ACHIEVEMENTS page shows each badge, 64 px, beside its
    -- name and its words; the words keep to the badge's height.)
    ["every achievement's name and words fit their cell beside the badge, the words in two lines"] = function(t)
        local Achievements = require("achievements")
        local small = font("font_pixel_small")
        local cols, icon, row, gap, tick, pad = setting("ui%.ACH = { cols = (%d+), icon = (%d+), row = (%d+), gap = (%d+), tick = (%d+), pad = (%d+) }")
        local w = setting("local w, h = (%d+), 560")
        local areaW = w - 80 - 10 - 8
        local textW = math.floor(areaW / cols) - icon - gap - tick - pad
        t.ok(textW >= 200, "the text room is " .. textW)
        t.eq(icon, 64, "a badge's sheet is 64 px, drawn one pixel to a pixel")
        -- name, a gap, two lines of words: inside the cell, and the badge inside its row
        t.ok(small.height + 3 + 2 * (small.height + 1) <= row, "a cell's words fit its row")
        t.ok(icon + 3 <= row, "the badge fits its row")
        for _, a in ipairs(Achievements.LIST) do
            local name = Achievements.name(a):upper()
            t.ok(small.width(name) <= textW, name .. " is " .. small.width(name) .. " of " .. textW .. " (it would be squeezed)")
            local lines = small.lines(Achievements.desc(a), textW)
            t.ok(lines <= 2, a.id .. "'s words take " .. lines .. " lines in " .. textW)
        end
    end,

    -- (W35's QA sweep: in the pseudo-language the four-card stat pick's
    -- "STAT UPGRADE" header ran 3 px past the view on the fourth card.)
    ["a card's lone header wider than the four-card pick's room is squeezed to it"] = function(t)
        local Lang = require("lang")
        local small = font("font_pixel_small")
        local w = setting("ui%.DRAFT_NARROW_W = (%d+)")
        local room = w - 24                                  -- (drawCardLabel: the margins the names keep)
        local en = Lang.t("card.stat.kind")
        t.ok(small.width(en) <= room, "English's header fits: " .. small.width(en) .. " of " .. room)
        -- A translation's is longer; the pseudo-language's growth stands for it
        -- (its letters are accented, so their width is the plain ones' by count).
        local was = Lang.current
        Lang.setLanguage(Lang.PSEUDO)
        local pseudo = Lang.t("card.stat.kind")
        Lang.setLanguage(was)
        local letters = 0
        for _ in pseudo:gmatch(Lang.UTF8) do letters = letters + 1 end
        t.ok(letters / #en * small.width(en) > room,
            "the pseudo-language's header is wider than the room (else this checks nothing)")
        local body = love.filesystem.load("source.lua")().read("ui_cards.lua"):match("function ui%.drawCardLabel(.-)\nend")
        t.ok(body, "drawCardLabel is in ui_cards.lua")
        local lone = body:match("if #parts == 1 and not parts%[1%]%.fam and width%(0%) > w %- 24 then(.-)\n    end")
        t.ok(lone and lone:find("ui.fitPrintf(parts[1][1], x + 12, y, w - 24", 1, true) and lone:find("return", 1, true),
            "a lone header wider than the room is squeezed with ui.fitPrintf and drawn no other way")
    end,
}
