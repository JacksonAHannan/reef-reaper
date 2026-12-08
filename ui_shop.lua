-- Reef Reaper -- the shop: its layout, offers, the body's parts and their
-- cards, holding and placing a card, upgrading, selling and leaving, its keys,
-- pad and mouse, the creature in its window, the molt, the small cards, the
-- pane, the waters, and the body screen's drawing. Its parts live in one
-- table, app.SH. Split from main.lua (2026-12-05).

-- ---------------------------------------------------------------------------
-- The body and the shop (the UI overhaul, phases B and C; the owner's vision,
-- 2026-11-30: "on the left side is a big picture of the player's creature
-- along with the card slots around where the body part attaches to ... On
-- the right side is the shop with the selections. I want to be able to pick
-- up and move around the cards for the body parts. The fish body UI should
-- also have current stats displayed somewhere.")
--   Left: the creature, big, swimming up in place (bubbles stream past it);
--   each part's slot beside it, with a line to where the part attaches (the
--   art's sockets: maw, gills, fins ...); its stats under it, the family
--   ranks along the foot.
--   Right: the purse; the offers, each with its price; a panel saying what
--   the card in focus (or under the mouse) does, with buttons for it; the
--   tray, SELL, REROLL, BANISH and MEND (the broken chitin, for meat: W70);
--   and the next wave's two tides: choosing
--   one leaves (the owner put the tide choice here, 2026-11-30).
--   Cards are picked up and moved: drag them with the mouse, or take the
--   card in focus with Enter (A), carry it with the arrows (D-pad) to a place
--   it can go and put it down with Enter (A); Esc (B) puts it back. An offer
--   goes onto its part (bought; a full part's card goes to the tray or is
--   sold) or into the tray (bought, kept for later); a grown card to the tray
--   or SELL; a tray card back onto its part or to SELL. U (pad X) upgrades
--   the grown card in focus; X or a right-click sells it.
--   When the shop opens the creature swims up out of the water into the
--   view, growing; leaving, it swims back down to its place at its own size,
--   and the wave begins (the owner, 2026-11-30).
-- (Its parts live in one table, app.SH, which main.lua and the tools reach.)
-- ---------------------------------------------------------------------------

local Boss = require("boss")
local Lang = require("lang")
local Families = require("families")
local Traits = require("traits")
local Say = require("say")
local Text = require("text")
local app = require("app")
local Game = require("game")
local Inspect = require("inspect")
local Pool = require("pool")
local Sound = require("sound")
local Effects = require("effects")
local Sprites = require("sprites")
local Clarity = require("clarity")
local Creatures = require("creatures")
local Waves = require("waves")
local Player = require("fx_player")
local CardsUI = require("ui_cards")
local Kit = require("ui_kit")
local DmgFeed = require("dmgfeed")
local VIEW_W, VIEW_H, FOOT_H, BG, VOID, IVORY = app.VIEW_W, app.VIEW_H, app.FOOT_H, app.BG, app.VOID, app.IVORY
local MINT, CORAL, AMBER, PANEL, RULE, tint = app.MINT, app.CORAL, app.AMBER, app.PANEL, app.RULE, app.tint
local now, ROMAN, fx, ui, SH, fonts = app.now, app.ROMAN, app.fx, app.ui, app.SH, app.fonts
local prompts = app.prompts
local drawPlayer = Player.drawPlayer
local drawFrame = CardsUI.drawFrame
local drawItemIconPlain, drawHudIcon, hudIconName = Kit.drawItemIconPlain, Kit.drawHudIcon, Kit.hudIconName

SH.Body = require("body")
-- Text on the shop's cards and panel goes through text.lua: LOVE's own calls
-- unless a shaped language is on (localisation L1).
-- The shop is laid out on a 960-wide stage, centred in the 16:9 view (the
-- 1280 x 720 rebuild): SH.OX its left edge, SH.VR its right.
-- (The full 16:9 view, the owner 2026-12-01: "The shop is still sized for
-- the smaller 4:3 ratio". The body's side keeps its 478 px at the left; the
-- shop's side takes the rest: the offers in two rows of three, beside them
-- the pane, the tray and the buttons, the tides along the bottom.)
SH.OX = 20
SH.VR = VIEW_W - 14
SH.PANEL_X = 478 + SH.OX                                  -- the shop's side starts here
ui.BODY_W = SH.PANEL_X                                    -- (the stat pick lays out beside it too)
SH.LEFT = { "MAW", "GILLS", "SPINE", "BELLY", "HIDE" }    -- the slots down the creature's left
SH.RIGHT = { "CREST", "EYES", "FINS", "HEART" }            -- and down its right
-- Where each part attaches: a socket of the creature's art (assets/sprites/
-- manifest.lua), or the point between two.
SH.SOCKET = { MAW = { "maw" }, GILLS = { "gill_l" }, SPINE = { "spine_l" }, BELLY = { "core" }, HIDE = { "tail" },
    CREST = { "crest" }, EYES = { "maw", "gill_r" }, FINS = { "fin_r" }, HEART = { "core", "crest" } }
SH.SLOT_W, SH.SLOT_H, SH.SLOT_Y, SH.SLOT_PITCH = 104, 92, 80, 100
SH.NAME_STRIP = 16                                        -- a part's name, over its cards
SH.CX, SH.CY = 239 + SH.OX, 262                           -- the creature's place on the left
-- (The owner, 2026-12-02: "re-evaluate how the shop is sized for cards and
-- the layout of information"; their pick, "tidy and enlarge": the offers
-- grew from 106 x 132, the pane narrowed to give them room; the stats moved
-- off the creature into two columns under it; the families became seven
-- badges along the bottom, each showing its rules in the pane on focus.)
SH.OFFER_Y, SH.OFFER_W, SH.OFFER_H, SH.TAG_H = 72, 124, 156, 24
SH.GRID_X, SH.GRID_GAP, SH.ROW_PITCH = SH.PANEL_X + 18, 14, 194   -- the offers' grid: three to a row
SH.STATS_X, SH.STATS_Y = 130 + SH.OX, 480                 -- the stats: under the HEART slot, 7 rows at most
SH.STATS_CELLS = 14                                       -- (two columns of 7: the rest are counted in the last)
SH.FAM_Y, SH.FAM_H = 650, 30                              -- the family badges: one row along the bottom
SH.PANE_X = SH.GRID_X + 3 * SH.OFFER_W + 2 * SH.GRID_GAP + 26
SH.PANE_Y, SH.PANE_W, SH.PANE_H = 72, SH.VR - SH.PANE_X, 250
SH.ROW_Y, SH.ROW_H = 328, 94                              -- the tray and SELL, under the pane
SH.TRAY_W = 99                                            -- a tray card: wide and tall enough for any name
SH.BTN_Y, SH.BTN_H = 428, 38                              -- REROLL, BANISH and MEND, under them
SH.TIDE_Y, SH.TIDE_H = 560, 104
SH.TIDE_HEAD = 28                                         -- (the waters' heading, above a focused card's rim)

SH.TIDE_W = math.floor((SH.VR - SH.GRID_X - 16) / 2)
SH.IN_TIME, SH.OUT_TIME = 0.6, 0.65
SH.ui = { shop = nil, inT0 = nil, out = nil, focus = nil, held = nil, press = nil, drag = nil, fly = nil,
    denied = nil, deniedAt = 0, navX = 0, navY = 0, navTimer = 0, lastOffer = 1, buttons = {} }

-- The cards on each part: what grows there (a negative card beside the
-- part's own; Twin Maws, which has no part, with the Maw).
function SH.partCards(state)
    local by = {}
    for _, slot in ipairs(SH.Body.ORDER) do by[slot] = {} end
    for _, id in ipairs(ui.heldItems(state)) do
        local slot = SH.Body.slot(id) or "MAW"
        by[slot] = by[slot] or {}
        table.insert(by[slot], id)
    end
    return by
end

function SH.slotRect(slot)
    for k, s in ipairs(SH.LEFT) do
        if s == slot then return 14 + SH.OX, SH.SLOT_Y + (k - 1) * SH.SLOT_PITCH, SH.SLOT_W, SH.SLOT_H, -1 end
    end
    for k, s in ipairs(SH.RIGHT) do
        if s == slot then return SH.PANEL_X - 14 - SH.SLOT_W, SH.SLOT_Y + (k - 1) * SH.SLOT_PITCH, SH.SLOT_W, SH.SLOT_H, 1 end
    end
end

-- The offers' grid: two rows of three, full-size cards (the owner,
-- 2026-12-01: "I want the cards to be presented in two rows of three"); a
-- seventh (the Third Eye) makes rows of four, a little narrower, and nearer
-- the body and the pane so their names keep their full size.
function SH.offerCols(n) return (n > 6) and 4 or 3 end
SH.SEVEN_X, SH.SEVEN_GAP = SH.GRID_X - 8, 8
function SH.offerW(n)
    if n <= 6 then return SH.OFFER_W end
    return math.floor((SH.PANE_X - 12 - SH.SEVEN_X - 3 * SH.SEVEN_GAP) / 4)
end
function SH.offerX(i, n)
    local x, gap = SH.GRID_X, SH.GRID_GAP
    if n > 6 then x, gap = SH.SEVEN_X, SH.SEVEN_GAP end
    return x + ((i - 1) % SH.offerCols(n)) * (SH.offerW(n) + gap)
end
-- A boss's spoils stand lower, their rows further apart: a keystone's crown
-- rises above its card, into the line under the heading and the price above.
SH.SPOILS_DROP, SH.SPOILS_PITCH = 38, 24
function SH.offerY(i, n, spoils)
    local row = math.floor((i - 1) / SH.offerCols(n))
    return SH.OFFER_Y + row * SH.ROW_PITCH + (spoils and (SH.SPOILS_DROP + row * SH.SPOILS_PITCH) or 0)
end

-- Every place in the screen: { key, kind, x, y, w, h, ... }. Kinds: offer,
-- body (a grown card), slot (a part with no card), tray, sell, btn, tide.
-- The body's side: each part's slot, the cards grown on it and its free
-- places, added to E.
-- A part with more than it can show (the owner, 2026-12-03: "the card slots
-- when there are more than four of them ... gets compressed too much"; their
-- picks): a fused pair (one place) is one card; and past two (cards and a
-- free place), they fan like a hand at a two-place card's width: the one in
-- focus (focus: the shop's; else the last card) whole, those before it
-- showing their left edge (the gems), those after it their right (the tier).
-- An Abyssal card is a card of the row like any other (the owner, 2026-12-08:
-- "I don't like the abyssal cards showing up in the corner"; it had been a
-- badge in the name strip), though it takes no place: the free places are
-- body.lua's. x, w: where it takes a press (never overlapping); dx, dw:
-- where it is drawn; z: the drawing order.
-- A crowded fan stays readable (W75, the owner 2026-12-08: a six-card Maw's
-- edges were 10 px): a row of SH.FAN_WIDE places or more takes more width
-- than its part (SH.partRect), out toward the screen's edge first, then in
-- toward the creature; and an edge too thin for the tier's numeral shows the
-- family's gem and the tier as pips instead (SH.drawStripMarks).
SH.FAN_WIDE = 5                                           -- places: a row this long is widened ...
SH.FAN_STRIP = 18                                         -- ... to give each edge this, px, while there is room
SH.FAN_STRIP_MIN = 12                                     -- px: past that, the front card narrows to keep it
SH.FAN_L = { 8, 148 }                                     -- as far as a left part's row may reach (the creature: 164 on)
SH.FAN_R = { SH.PANEL_X - 138, SH.PANEL_X + 2 }           -- and a right one's (the creature to 354; the offers from 516)
SH.STRIP_SQUEEZE = 0.6                                    -- of its width: the least a numeral is squeezed to
SH.SHUFFLE = 0.30                                         -- s: a fanned part's shuffle (SH.drawBody)
SH.SHUFFLE_SWAP = 0.45                                    -- of it: when the stack takes its new order
SH.SHUFFLE_RISE = 0.55                                    -- of a card's height: how far the new front is pulled up
function SH.partItems(state, slot, list)
    local fused = state.fusions and state.fusions[slot]
    local here = {}
    for _, id in ipairs(list) do here[id] = true end
    local pair = fused and here[fused.a] and here[fused.b]
    local items = {}
    for _, id in ipairs(list) do
        if pair and id == fused.a then items[#items + 1] = { id = id, fused = fused }   -- (one combined card)
        elseif not (pair and id == fused.b) then items[#items + 1] = { id = id } end
    end
    return items
end

-- A part's row: its cards, its free places (two a part; Twin Maws more; a
-- fused pair one; an Abyssal card none), and how many places it shows (the
-- free ones as one). An empty part shows its slot: none.
function SH.partRow(state, slot, list)
    local items = SH.partItems(state, slot, list)
    if #items == 0 then return items, 0, 0 end
    local free = 0
    if SH.Body.isOpen(state, slot) then
        free = math.max(0, SH.Body.capacity(state, slot) - #SH.Body.occupants(state, slot))
    end
    return items, free, #items + ((free > 0) and 1 or 0)
end

-- The box a part's row takes: its slot's, or wider for a long one (n: its
-- places, else counted). x, y, w, h.
function SH.partRect(state, slot, n)
    local x, y, w, h, side = SH.slotRect(slot)
    n = n or select(3, SH.partRow(state, slot, SH.partCards(state)[slot] or {}))
    if n < SH.FAN_WIDE then return x, y, w, h end
    local span = (side < 0) and SH.FAN_L or SH.FAN_R
    local lo, hi = span[1], span[2]
    -- (A part level with the stats stops short of them: the HIDE.)
    if side < 0 and y + h > SH.STATS_Y - 6 then hi = math.min(hi, SH.STATS_X - 10) end
    local want = math.max(w, math.min(hi - lo, w / 2 + (n - 1) * SH.FAN_STRIP))
    if side < 0 then return math.max(lo, x + w - want), y, want, h end
    return math.min(x, hi - want), y, want, h
end

-- A fanned row's front card and each edge's width, in a row w wide of n
-- places, its part half of pw.
function SH.fanWidths(w, pw, n)
    local cw = pw / 2
    local s = (w - cw) / (n - 1)
    if s < SH.FAN_STRIP_MIN then
        cw = math.max(2 * SH.FAN_STRIP_MIN, w - (n - 1) * SH.FAN_STRIP_MIN)
        s = (w - cw) / (n - 1)
    end
    return cw, s
end

function SH.bodyLayout(state, E, focus)
    local parts = SH.partCards(state)
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, h = SH.slotRect(slot)
        if x then
            local items, free, n = SH.partRow(state, slot, parts[slot] or {})
            local top = SH.NAME_STRIP
            if #items == 0 then
                E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = x, y = y, w = w, h = h }
            else
                local cy, ch = y + top, h - top
                local function add(it, ex, ew, dx, dw, z, side)
                    if it.back then                         -- (first: its band, below the front card, takes a press there)
                        E[#E + 1] = { key = "card:" .. it.back, kind = "body", id = it.back, slot = slot, back = true,
                            x = ex, y = cy + ch - 2, w = ew, h = 8, z = z - 0.5 }
                    end
                    E[#E + 1] = { key = "card:" .. it.id, kind = "body", id = it.id, slot = slot, side = side,
                        x = ex, y = cy, w = ew, h = ch, dx = dx, dw = dw, z = z,
                        stacked = (it.back or it.fused) and true or nil, fused = it.fused }
                end
                if n <= 2 then                              -- (room for all: as ever)
                    local cw = w / n
                    for k, it in ipairs(items) do add(it, x + (k - 1) * cw, cw, x + (k - 1) * cw, cw, k) end
                    if free > 0 then
                        E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = x + #items * cw, y = cy,
                            w = cw, h = ch, free = true }
                    end
                else
                    local rx, _, rw = SH.partRect(state, slot, n)
                    local cw, s = SH.fanWidths(rw, w, n)
                    local front = #items
                    for k, it in ipairs(items) do
                        if focus and (focus == "card:" .. it.id or (it.back and focus == "card:" .. it.back)) then front = k end
                    end
                    if free > 0 and focus == "slot:" .. slot then front = n end
                    local xk = rx
                    for k = 1, n do
                        local side = (k < front) and "left" or ((k > front) and "right" or "front")
                        local wk = (side == "front") and cw or s
                        local dx = (side == "right") and (xk + s - cw) or xk
                        local z = (side == "left") and k or ((side == "right") and (100 + n - k) or 1000)
                        if k <= #items then
                            add(items[k], xk, wk, dx, cw, z, side)
                        else
                            E[#E + 1] = { key = "slot:" .. slot, kind = "slot", slot = slot, x = xk, y = cy, w = wk, h = ch,
                                free = true, side = side }
                        end
                        xk = xk + wk
                    end
                end
            end
        end
    end
    return E
end

function SH.famLabel(fam)                     -- (its name's first three letters, by UTF-8 letter)
    local out = {}
    for ch in Lang.upper(Families.name(fam)):gmatch(Lang.UTF8) do
        if #out == 3 then break end
        out[#out + 1] = ch
    end
    return table.concat(out)
end
-- Where a badge's name and count go, in a badge w wide: the name's x, the
-- count's x (against the right edge), and the name's narrowing when the
-- count is too wide to leave SH.FAM_GAP between them.
SH.FAM_PAD, SH.FAM_GAP = 3, 3                              -- (a glyph already trails 3 px)
function SH.famBadgeText(w, nameW, countW)
    local nx, cx = SH.FAM_PAD, w - SH.FAM_PAD - countW
    return nx, cx, math.min(1, (cx - SH.FAM_GAP - nx) / math.max(1, nameW))
end

-- Every family as a badge, grown or not (all seven, so the row never
-- overflows and an empty family's rules can still be read), in one row of
-- short names (the owner's selected layout: "VEN2 ACI3 ..."; the pane names
-- it in full). One row leaves the stats room for seven rows.
function SH.famBadges(state)
    local counts = Traits.familyCounts(state)
    local out, gap = {}, 4
    local per = #Families.ORDER
    local x0, x1 = 14 + SH.OX, SH.PANEL_X - 14
    local w = math.floor((x1 - x0 - (per - 1) * gap) / per)
    -- (Up by what a larger HUD adds to the foot, its pips clear of it.)
    local y = SH.FAM_Y - math.ceil(FOOT_H * (app.settings.hudScale - 1))
    for k, fam in ipairs(Families.ORDER) do
        out[#out + 1] = { key = "fam:" .. fam, kind = "rank", fam = fam, n = counts[fam] or 0,
            x = x0 + (k - 1) * (w + gap), y = y, w = w, h = SH.FAM_H }
    end
    return out
end

function SH.layout(state)
    local s, E = state.shop, {}
    local n = #s.offers
    for i = 1, n do
        E[#E + 1] = { key = "offer" .. i, kind = "offer", i = i, x = SH.offerX(i, n), y = SH.offerY(i, n, s.spoils),
            w = SH.offerW(n), h = SH.OFFER_H }
    end
    SH.bodyLayout(state, E, SH.ui.focus)
    E[#E + 1] = SH.statsPlace(state)                         -- (the stats: focus shows them all)
    for _, b in ipairs(SH.famBadges(state)) do E[#E + 1] = b end   -- (the family badges: focus shows their rules)
    local pitch = SH.TRAY_W + 8
    for t = 1, Game.Shop.traySize(state) do                    -- (none before the tray is open)
        E[#E + 1] = { key = "tray" .. t, kind = "tray", n = t, x = SH.PANE_X + (t - 1) * pitch, y = SH.ROW_Y,
            w = SH.TRAY_W, h = SH.ROW_H }
    end
    local sx = SH.PANE_X + Game.Shop.TRAY * pitch
    E[#E + 1] = { key = "sell", kind = "sell", x = sx, y = SH.ROW_Y, w = SH.VR - sx, h = SH.ROW_H }
    if (state.levelsBanked or 0) > 0 and not s.spoils then      -- (the Den: the levels' picks, when you like)
        E[#E + 1] = { key = "grow", kind = "grow", x = SH.CX - 70, y = 80, w = 140, h = 28 }
    end
    -- The row under the tray, in equal places: REROLL, BANISH once open, and
    -- MEND (none at a boss's spoils: shop.lua Shop.mend).
    local row = { "reroll" }
    if Game.opened(state, "banish") then row[#row + 1] = "banish" end
    if not s.spoils then row[#row + 1] = "mend" end
    local places = math.max(2, #row)
    local bw = math.floor((SH.PANE_W - 10 * (places - 1)) / places)
    for k, key in ipairs(row) do
        E[#E + 1] = { key = key, kind = "btn", x = SH.PANE_X + (k - 1) * (bw + 10), y = SH.BTN_Y, w = bw, h = SH.BTN_H }
    end
    for i = 1, #(s.tides or {}) do
        E[#E + 1] = { key = "tide" .. i, kind = "tide", i = i, x = SH.GRID_X + (i - 1) * (SH.TIDE_W + 16), y = SH.TIDE_Y,
            w = SH.TIDE_W, h = SH.TIDE_H }
    end
    if s.spoils then                                      -- (a boss's spoils: on, in the tides' place)
        E[#E + 1] = { key = "onward", kind = "onward", x = SH.GRID_X + math.floor((SH.TIDE_W + 16) / 2), y = SH.TIDE_Y,
            w = SH.TIDE_W, h = SH.TIDE_H }
    end
    return E
end

-- The creature's stat rows now: all of them, those the shop's window shows
-- (inspect.lua statRows: what matters to it, and what has changed) and the
-- rest. Its start, which changes are measured from, is kept for the run.
function SH.shownStats(state)
    local c = SH.ui.bare
    if not c or c.run ~= state.run or c.creature ~= state.creatureId then
        c = { run = state.run, creature = state.creatureId, rows = SH.stats(Game.bareState(state)) }
        SH.ui.bare = c
    end
    local all = SH.stats(state)
    local shown, rest = Inspect.statRows(all, c.rows)
    shown, rest = Inspect.capStats(shown, rest, SH.STATS_CELLS)
    return all, shown, rest
end

-- Where the shop's stats stand, in two columns: the rows shown and, with
-- some left out, a last cell saying how many.
function SH.statsPlace(state)
    local _, shown, rest = SH.shownStats(state)
    local half = math.ceil((#shown + ((#rest > 0) and 1 or 0)) / 2)
    return { key = "stats", kind = "stats", x = SH.STATS_X - 8, y = SH.STATS_Y - 6,
        w = SH.PANEL_X - 14 - SH.STATS_X + 16, h = half * (Say.height(fonts.small) + 2) + 10 }
end

function SH.find(E, key)
    for _, e in ipairs(E) do if e.key == key then return e end end
end

-- Where a card put down on e lands: its part, a tray space, or SELL.
function SH.dropKey(e)
    if not e then return nil end
    if e.kind == "body" or e.kind == "slot" then return "slot:" .. e.slot end
    if e.kind == "tray" then return "tray" .. e.n end
    if e.kind == "sell" then return "sell" end
    return nil
end

-- A card picked up from e: { from, i / id / n, key }; nil when e holds none.
function SH.pickup(state, e)
    if not e then return nil end
    if e.kind == "offer" and state.shop.offers[e.i] then return { from = "offer", i = e.i, key = e.key } end
    if e.kind == "body" then return { from = "body", id = e.id, key = e.key } end
    if e.kind == "tray" and state.tray and state.tray[e.n] then return { from = "tray", n = e.n, key = e.key } end
    return nil
end

-- Whether held thing h is still where it was picked up from.
function SH.stillThere(state, h)
    if h.from == "offer" then return state.shop ~= nil and state.shop.offers[h.i] ~= nil end
    if h.from == "body" then return Pool.tier(state, h.id) > 0 end
    return state.tray ~= nil and state.tray[h.n] ~= nil
end

-- The card a held thing is: id, tier, variant.
function SH.heldCard(state, h)
    if h.from == "offer" then
        local s = state.shop
        return s.offers[h.i], s.tiers[h.i] or 1, s.variants[h.i]
    elseif h.from == "body" then
        return h.id, Pool.tier(state, h.id), state.variants and state.variants[h.id]
    end
    local rec = state.tray[h.n]
    return rec.id, rec.tier or 1, rec.variant
end

-- Where a held card can go: { [dropKey] = true }.
function SH.targets(state, h)
    local T = {}
    local function freeTray()
        for t = #(state.tray or {}) + 1, Game.Shop.traySize(state) do T["tray" .. t] = true end
    end
    local id = SH.heldCard(state, h)
    local part = SH.Body.slot(id)
    local open = SH.Body.isOpen(state, part)
    if h.from == "offer" then
        if open then T["slot:" .. (part or "MAW")] = true end
        freeTray()
    elseif h.from == "body" then
        if not require("fuse").ofCard(state, h.id) then freeTray() end   -- (a fused card stays whole)
        T.sell = true
    else
        if open then T["slot:" .. (part or "MAW")] = true end
        T.sell = true
    end
    return T
end

-- Put held card h down at drop key dk. Returns true when something happened.
function SH.place(h, dk)
    local state = app.game
    local id, tier = SH.heldCard(state, h)
    local name = Pool.name(id):upper()
    local ok, a, b, c
    if h.from == "offer" and dk:sub(1, 5) == "slot:" then
        ok, a, b, c = state:shopBuy(h.i)
        if ok then
            local words = { card = name, tier = ROMAN[Pool.tier(state, id)], out = c and Lang.upper(Pool.name(c)) }
            local text = Lang.t((b == "tray") and "toast.bought.tray" or (b == "sold") and "toast.bought.sold" or "toast.bought", words)
            app.toast = { text = text, color = MINT, t0 = now() }
            Sound.play("shieldup")
        end
    elseif h.from == "offer" and dk:sub(1, 4) == "tray" then
        ok = state:shopBuyToTray(h.i)
        if ok then app.toast = { text = Lang.t("toast.into_tray", { card = name }), color = MINT, t0 = now() }; Sound.play("pickup") end
    elseif h.from == "body" and dk:sub(1, 4) == "tray" then
        if require("fuse").ofCard(state, h.id) then
            app.toast = { text = Lang.t("toast.fused_whole"), color = CORAL, t0 = now() }
            return false
        end
        ok = state:shopToTray(h.id)
        if ok then app.toast = { text = Lang.t("toast.to_tray", { card = name }), color = IVORY, t0 = now() }; Sound.play("pickup", 0.8) end
    elseif h.from == "tray" and dk:sub(1, 5) == "slot:" then
        ok, a = state:shopFromTray(h.n)
        if ok then
            app.toast = { text = a and Lang.t("toast.grown_back.out", { card = name, out = Lang.upper(Pool.name(a)) })
                or Lang.t("toast.grown_back", { card = name }), color = MINT, t0 = now() }
            Sound.play("shieldup")
        end
    elseif dk == "sell" then
        local f = h.from == "body" and require("fuse").ofCard(state, h.id)   -- (a fused card sells whole)
        if f then
            name = Lang.t("toast.fused_name", { duo = Lang.upper(require("fuse").name(f.duo)), a = Lang.upper(Pool.name(f.a)),
                b = Lang.upper(Pool.name(f.b)) })
        end
        if h.from == "body" then ok, a = state:shopSell(h.id) else ok, a = state:shopSell(nil, h.n) end
        if ok then
            app.toast = { text = Lang.t("toast.sold", { card = name, meat = a }), color = AMBER, t0 = now() }
            Sound.play("pickup", 0.8)
        end
    end
    if not ok then return false end
    -- The purchase beat (the polish plan A3): a card grown into a slot
    -- springs the slot, the creature shivers, and its socket flashes.
    if dk:sub(1, 5) == "slot:" then
        SH.poke(dk, 1.4)
        SH.ui.beat = { slot = dk:sub(6), t0 = now() }
    end
    ui.spin = 1.0
    return true
end

function SH.deny(key)
    SH.ui.denied, SH.ui.deniedAt = key, now()
    Sound.play("hit")
end
function SH.shake(key)
    if SH.ui.denied ~= key then return 0 end
    local k = now() - SH.ui.deniedAt
    if k > 0.3 then return 0 end
    return math.floor(math.sin(k * 60) * 6 * (1 - k / 0.3) + 0.5)
end

-- One spring for every shop thing (the visual polish plan A1; the owner's
-- pick, "the shop comes alive"): a poke squashes it and lets it ring out
-- over about 0.45 s. Hovering, a click, a buy, a sale, a reroll's deal, a
-- purse step and a changed stat poke what they touch; SH.squash is the
-- scale to draw it at now. Held still with reduced motion.
SH.pokes = {}
function SH.poke(key, strength, delay)
    SH.pokes[key] = { t0 = now() + (delay or 0), k = strength or 1 }
end
function SH.squash(key)
    local p = SH.pokes[key]
    if not p or app.settings.reducedMotion then return 1 end
    local t = now() - p.t0
    if t < 0 then return 1 - 0.05 * p.k end                 -- (a dealt card waiting its turn, tucked in)
    if t > 0.45 then SH.pokes[key] = nil; return 1 end
    return 1 - 0.07 * p.k * (app.settings.motion or 1) * math.exp(-t * 8) * math.cos(t * 26)
end
-- fn drawn at key's spring, about (cx, cy).
function SH.sprung(key, cx, cy, fn)
    local s = SH.squash(key)
    if s == 1 then return fn() end
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.scale(s, s)
    love.graphics.translate(-cx, -cy)
    fn()
    love.graphics.pop()
end

-- How far the view is open: 0 in the water, 1 in the shop (the swim in and
-- out; none with reduced motion).
function SH.openness()
    local u = SH.ui
    if u.out then
        if app.settings.reducedMotion then return 0 end
        return 1 - math.min(1, (now() - u.out.t0) / SH.OUT_TIME)
    end
    if app.settings.reducedMotion or not u.inT0 then return 1 end
    return math.min(1, (now() - u.inT0) / SH.IN_TIME)
end
function SH.busy() return SH.ui.out ~= nil or SH.openness() < 0.85 end

-- A new shop: the creature swims up into view, and the focus goes to the
-- first offer.
function SH.sync()
    local s = app.game and app.game.shop
    if s ~= SH.ui.shop then
        SH.ui.shop = s
        if s then
            SH.ui.inT0, SH.ui.out, SH.ui.held, SH.ui.drag, SH.ui.press, SH.ui.fly = now(), nil, nil, nil, nil, nil
            SH.ui.focus = (#s.offers > 0) and "offer1" or (s.spoils and "onward" or "tide1")
            SH.ui.lastOffer = 1
        end
    end
    if not s then return end
    -- Levels taken on the way out (the Den): now the leave they waited for.
    if app.game.shopLeaveNext and app.game.mode == "shop" and not SH.ui.out then
        local i = app.game.shopLeaveNext
        app.game.shopLeaveNext = nil
        if i ~= true then SH.leave(i) end
    end
    local E = SH.layout(app.game)
    if not SH.find(E, SH.ui.focus) then
        -- What was in focus went (bought, sold): its neighbour, or the first offer.
        local f = SH.ui.focus or ""
        local i = tonumber(f:match("^offer(%d+)$") or "")
        if i and #s.offers > 0 then SH.ui.focus = "offer" .. math.min(i, #s.offers)
        else
            local slot = f:match("^card:") and SH.Body.slot(f:sub(6)) or f:match("^slot:(.+)$")
            if slot and SH.find(E, "slot:" .. slot) then SH.ui.focus = "slot:" .. slot
            elseif #s.offers > 0 then SH.ui.focus = "offer1"
            else SH.ui.focus = s.spoils and "onward" or "tide1" end
        end
    end
    if SH.ui.held and not (SH.find(E, SH.ui.held.key) and SH.stillThere(app.game, SH.ui.held)) then SH.ui.held = nil end
    -- (a card dragged by the mouse can go too: a key sells it mid-drag; the
    -- UI walk, 2026-12-02, crashed the shop's drawing on it)
    if SH.ui.drag and SH.ui.drag.held and not SH.stillThere(app.game, SH.ui.drag.held) then SH.ui.drag = nil end
    local fi = tonumber((SH.ui.focus or ""):match("^offer(%d+)$") or "")
    if fi then SH.ui.lastOffer = fi end
end

function SH.setFocus(key)
    if key and key ~= SH.ui.focus then
        SH.ui.focus = key
        SH.poke(key, 0.5)
        Sound.play("hit", 1.6)
    end
end

-- The arrows (D-pad): to the nearest place that way. Holding a card, only
-- places it can go (and back to where it came from).
function SH.move(dx, dy)
    if not (app.game and app.game.shop) or SH.busy() then return end
    SH.sync()
    local E = SH.layout(app.game)
    local cur = SH.find(E, SH.ui.focus) or E[1]
    local h = SH.ui.held
    local T = h and SH.targets(app.game, h)
    local cx, cy = cur.x + cur.w / 2, cur.y + cur.h / 2
    local best, bestScore
    for _, e in ipairs(E) do
        if e ~= cur and (not T or T[SH.dropKey(e) or ""] or e.key == h.key) then
            local ex, ey = e.x + e.w / 2, e.y + e.h / 2
            local along = (ex - cx) * dx + (ey - cy) * dy
            if along > 4 then
                local across = math.abs((ex - cx) * dy) + math.abs((ey - cy) * dx)
                local score = along + 2 * across
                if not bestScore or score < bestScore then best, bestScore = e, score end
            end
        end
    end
    if best then SH.setFocus(best.key) end
end

-- The first place a held card would likely go: its part, else the tray,
-- else SELL.
function SH.firstTarget(state, h)
    local E = SH.layout(state)
    local T = SH.targets(state, h)
    local order = { "slot:", "tray", "sell" }
    if h.from == "body" then order = { "tray", "sell" } end
    for _, pre in ipairs(order) do
        for _, e in ipairs(E) do
            local dk = SH.dropKey(e)
            if dk and T[dk] and dk:sub(1, #pre) == pre then return e.key end
        end
    end
    return h.key
end

function SH.upgrade(key)
    local e = SH.find(SH.layout(app.game), key or SH.ui.focus)
    if not (e and e.kind == "body") then SH.deny(key or SH.ui.focus); return end
    local ok, tier = app.game:shopUpgrade(e.id)
    if not ok then SH.deny(e.key); return end
    app.toast = { text = Pool.name(e.id):upper() .. " " .. ROMAN[tier], color = AMBER, t0 = now() }
    Sound.play("bombready")
    Effects.spawn(e.x + e.w / 2, e.y + e.h / 2, 24, AMBER, 180, 3, nil, nil, Effects.ui)
end

function SH.sell(key)
    local e = SH.find(SH.layout(app.game), key or SH.ui.focus)
    local h = SH.pickup(app.game, e)
    if not (h and (h.from == "body" or h.from == "tray")) or not SH.place(h, "sell") then SH.deny(key or SH.ui.focus) end
end

function SH.leave(i)
    local spoils = app.game.shop.spoils
    if not spoils and not (app.game.shop.tides and app.game.shop.tides[i]) then return end
    if not spoils and (app.game.levelsBanked or 0) > 0 then     -- (the Den: the levels' picks first, then this leave)
        app.game:shopGrow(i)
        Sound.play("pickup", 1.2)
        return
    end
    SH.ui.held, SH.ui.drag, SH.ui.press = nil, nil, nil
    app.toast = nil
    Sound.play("pickup")
    if spoils then
        app.game:shopLeave()                                  -- (a boss's spoils: on to the next screen)
    elseif app.settings.reducedMotion then
        app.game:shopLeave(i)
    else
        SH.ui.out = { t0 = now(), tide = i }
    end
end

-- Enter (A) on what is in focus.
function SH.activate(key)
    local state = app.game
    if not (state and state.shop) or SH.busy() then return end
    key = key or SH.ui.focus
    local E = SH.layout(state)
    local e = SH.find(E, key)
    if not e then return end
    SH.poke(e.key, 1)
    local h = SH.ui.held
    if h then
        if e.key == h.key then SH.ui.held = nil; Sound.play("hit", 1.2); return end   -- put back
        local dk = SH.dropKey(e)
        if dk and SH.targets(state, h)[dk] and SH.place(h, dk) then
            SH.ui.held = nil
        else
            SH.deny(e.key)
        end
        return
    end
    if e.kind == "tide" then SH.leave(e.i)
    elseif e.kind == "onward" then SH.leave()
    elseif e.kind == "grow" then
        if state:shopGrow() then Sound.play("pickup", 1.2) else SH.deny(e.key) end
    elseif e.key == "reroll" then
        if state:shopReroll() then
            Sound.play("pickup"); ui.spin = 1.0
            for i = 1, #state.shop.offers do SH.poke("offer" .. i, 1.8, (i - 1) * 0.07) end
        else
            SH.deny(e.key)
        end
    elseif e.key == "mend" then
        local ok, mended = state:shopMend()
        if ok then
            Sound.play("shieldup")
            app.toast = { text = Lang.t("toast.chitin_mended", { n = math.ceil(mended - 1e-6) }), color = MINT, t0 = now() }
            SH.poke("stats", 1)
        else
            SH.deny(e.key)
        end
    elseif e.key == "banish" then
        local j = SH.ui.lastOffer or 1
        local id = state.shop.offers[j]
        if id and state:shopBanish(j) then
            Sound.play("pickup", 0.7)
            app.toast = { text = Lang.t("toast.banished", { card = Lang.upper(Pool.name(id)) }), color = CORAL, t0 = now() }
        else
            SH.deny(e.key)
        end
    else
        local p = SH.pickup(state, e)
        if not p then SH.deny(e.key); return end
        SH.ui.held = p
        Sound.play("hit", 1.3)
        SH.setFocus(SH.firstTarget(state, p))
    end
end

function ui.shopKey(key)
    if not (app.game and app.game.shop) then return end
    SH.sync()
    if key == "left" or key == "a" then SH.move(-1, 0)
    elseif key == "right" or key == "d" then SH.move(1, 0)
    elseif key == "up" or key == "w" then SH.move(0, -1)
    elseif key == "down" or key == "s" then SH.move(0, 1)
    elseif key == "return" then SH.activate()
    elseif key == "escape" or key == "backspace" then
        if SH.ui.held then
            SH.setFocus(SH.ui.held.key)
            SH.ui.held = nil
        end
    elseif SH.busy() then return
    elseif key == "u" then SH.upgrade()
    elseif key == "i" then                               -- inspect: a tooltip on the focused thing
        ui.insp.padOn = not ui.insp.padOn
        Sound.play("hit", ui.insp.padOn and 1.4 or 1.1)
    elseif key == "x" or key == "delete" then SH.sell()
    elseif key == "r" then SH.activate("reroll")
    elseif key == "b" then
        local fi = tonumber((SH.ui.focus or ""):match("^offer(%d+)$") or "")
        if fi then SH.ui.lastOffer = fi end
        SH.activate("banish")
    elseif tonumber(key) and app.game.shop.offers[tonumber(key)] and not SH.ui.held then
        SH.ui.focus = "offer" .. tonumber(key)
        SH.activate()
    end
end

-- Stick or D-pad: one step per push, then repeats while held.
function SH.updateNav(dt, x, y)
    local u = SH.ui
    local dx, dy = 0, 0
    if math.abs(x) >= math.abs(y) then
        dx = (x > 0.5) and 1 or ((x < -0.5) and -1 or 0)
    else
        dy = (y > 0.5) and 1 or ((y < -0.5) and -1 or 0)
    end
    if dx ~= u.navX or dy ~= u.navY then
        u.navX, u.navY = dx, dy
        if dx ~= 0 or dy ~= 0 then
            SH.move(dx, dy)
            u.navTimer = 0.38
        end
    elseif dx ~= 0 or dy ~= 0 then
        u.navTimer = u.navTimer - dt
        if u.navTimer <= 0 then
            SH.move(dx, dy)
            u.navTimer = 0.14
        end
    end
end

-- The mouse (view pixels). Pressing on a card and moving picks it up; letting
-- go puts it down where it is, or it flies back.
function SH.at(vx, vy)
    if not (app.game and app.game.shop) then return nil end
    for _, b in ipairs(SH.ui.buttons) do
        if vx >= b.x and vx <= b.x + b.w and vy >= b.y and vy <= b.y + b.h then return b end
    end
    local E = SH.layout(app.game)
    for _, e in ipairs(E) do
        if vx >= e.x and vx <= e.x + e.w and vy >= e.y and vy <= e.y + e.h then return e end
    end
    return nil
end

function SH.viewPoint(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    return (mx - offX) / scale, (my - offY) / scaleY
end

function ui.shopMousePressed(mx, my, button)
    if not (app.game and app.game.shop) or SH.busy() then return end
    SH.sync()
    local vx, vy = SH.viewPoint(mx, my)
    local e = SH.at(vx, vy)
    if not e then return end
    if button == 2 then
        if e.kind == "body" or e.kind == "tray" then SH.sell(e.key) end
        return
    end
    if e.action then e.action(); return end                  -- a button in the panel
    SH.ui.focus = e.key
    if e.kind == "offer" or e.kind == "body" or e.kind == "tray" then
        if SH.ui.held then SH.activate(e.key); return end
        local p = SH.pickup(app.game, e)
        if p then SH.ui.press = { held = p, x0 = vx, y0 = vy, gx = vx - e.x, gy = vy - e.y } end
    else
        SH.activate(e.key)
    end
end

function ui.shopMouseMoved(mx, my)
    if not (app.game and app.game.shop) then return end
    local vx, vy = SH.viewPoint(mx, my)
    local u = SH.ui
    if u.press and not u.drag and (math.abs(vx - u.press.x0) + math.abs(vy - u.press.y0)) > 6 then
        u.drag = { held = u.press.held, gx = u.press.gx, gy = u.press.gy, x = vx - u.press.gx, y = vy - u.press.gy, rot = 0 }
        u.press, u.held = nil, nil
        Sound.play("hit", 1.3)
    end
    if u.drag then
        local nx, ny = vx - u.drag.gx, vy - u.drag.gy
        u.drag.rot = math.max(-0.3, math.min(0.3, (u.drag.rot or 0) * 0.6 + (nx - u.drag.x) * 0.012))
        u.drag.x, u.drag.y = nx, ny
        return
    end
    if not u.held and not SH.busy() then
        local e = SH.at(vx, vy)
        if e and e.key and e.key ~= u.focus then
            u.focus = e.key
            Sound.play("hit", 1.6)
        end
    end
end

function ui.shopMouseReleased(mx, my, button)
    if not (app.game and app.game.shop) then return end
    local u = SH.ui
    u.press = nil
    if not u.drag then return end
    local d = u.drag
    u.drag = nil
    local vx, vy = SH.viewPoint(mx, my)
    -- Where it lands: a part's slot (anywhere on it), a tray space, SELL.
    local dk
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, h = SH.partRect(app.game, slot)
        if x and vx >= x and vx <= x + w and vy >= y and vy <= y + h then dk = "slot:" .. slot end
    end
    if not dk then
        local e = SH.at(vx, vy)
        dk = e and SH.dropKey(e)
    end
    if dk and SH.targets(app.game, d.held)[dk] and SH.place(d.held, dk) then return end
    if dk then SH.deny(dk) end
    u.fly = { key = d.held.key, x = d.x, y = d.y, t0 = now() }    -- back where it came from
end

-- The creature on the left: its world centre, where it is drawn and how big
-- (the swim in and out ease between its place in the water and the view).
function SH.scale(state)
    local e = app.sprites and app.sprites.entities[app.playerArt(state)]
    if not e then return 2 end
    local wpx, hpx = (e.w or 20) * Sprites.SCALE, (e.h or 20) * Sprites.SCALE
    local s = math.min(3, 210 / wpx, 300 / hpx)
    return (s >= 3) and 3 or ((s >= 2) and 2 or s)
end
function SH.creatureAt(state, open)
    local p = state.player
    local wx, wy = p.x + p.w / 2, p.y + p.h / 2
    local sx, sy = fx.toScreen(state, wx, wy)
    local s0 = Clarity.growK(fx.viewScale) / (fx.viewScale or 1)     -- (its grown size in the water)
    local bob = app.settings.reducedMotion and 0 or 5 * math.sin(now() * 1.3)
    local k = open or ui.win.k
    local e = k * k * (3 - 2 * k)
    local S = SH.scale(state)
    return sx + (SH.CX - sx) * e, sy + (SH.CY + bob - sy) * e, s0 + (S - s0) * e, wx, wy, e
end

-- The creature window's openness (the owner, 2026-12-03: "I want the
-- creature to be visible and dynamically moving between each screen"): one
-- for every screen that shows it (the shop, a stat or trophy pick, YOUR
-- BODY), so going from one to the next keeps the creature where it is (it
-- had dropped back into the water and swum up again); it swims up as the
-- first opens and back down as the last closes, into play too (drawn over
-- the water, its world self hidden, until it is home: ui.drawWinCreature).
ui.win = { k = 0 }
function ui.winWanted(state)
    if not state then return false end
    if ui.body.open then return true end
    local m = state.mode
    if m == "shop" then return state.shop ~= nil and not SH.ui.out end
    if m == "draft" then
        local kind = state.draft and state.draft.kind
        return kind == "stat" or kind == "trophy"
    end
    return false
end
function ui.updateWin(dt)
    local want = ui.winWanted(app.game) and 1 or 0
    local w = ui.win
    if app.settings.reducedMotion then w.k = want
    elseif want > w.k then w.k = math.min(want, w.k + dt / SH.IN_TIME)
    else w.k = math.max(want, w.k - dt / SH.OUT_TIME) end
    -- Swimming home in play: its world self waits (drawWorld) for it.
    local m = app.game and app.game.mode
    w.home = w.k > 0.001 and want == 0 and (m == "playing" or m == "waveclear" or m == "rescue")
end
-- The creature on its way home, over the water (love.draw, after the playfield).
function ui.drawWinCreature(state)
    if not (ui.win.home and state and state.player and state.player.w) then return end
    local px, py, sc, wx, wy = SH.creatureAt(state)
    love.graphics.push()
    love.graphics.translate(px, py)
    love.graphics.scale(sc, sc)
    love.graphics.translate(-wx, -wy)
    drawPlayer(state)
    love.graphics.pop()
end

-- Where a part attaches on the drawn creature.
function SH.anchor(state, slot, px, py, sc, wx, wy)
    local art = app.playerArt(state)
    if not (app.sprites and app.sprites.entities[art]) then return px, py end
    local rig = (fx.rig and fx.rig.art == art) and fx.rig or nil
    local frame = app.sprites:frameAt(art, "idle", now())
    local ax, ay, n = 0, 0, 0
    for _, key in ipairs(SH.SOCKET[slot] or {}) do
        local col, row = app.sprites:socket(art, "idle", frame, key)
        if col then
            local x, y
            if rig then
                x, y = fx.rigPoint(rig, col, row, false)
            else
                local left, top = app.sprites:topLeft(art, wx, wy, false)
                x, y = left + (col + 0.5) * Sprites.SCALE, top + (row + 0.5) * Sprites.SCALE
            end
            ax, ay, n = ax + x, ay + y, n + 1
        end
    end
    if n == 0 then return px, py end
    return px + (ax / n - wx) * sc, py + (ay / n - wy) * sc
end

-- The stats now (state.stats), for the panel under the creature.
-- view (optional): other stats to show (a stat card's preview): { stats,
-- buffs, hp }.
-- Each row: { label, value, id }; its words "stat.<id>" (and a short form,
-- "stat.<id>.short", for a column too narrow for the whole), its value's
-- units "unit.*".
local function px(n) return Lang.t("unit.px", { n = n }) end
local function secs(x) return Lang.t("unit.seconds", { n = string.format("%.1f", x) }) end
local function perSec(x) return Lang.t("unit.per_second", { n = string.format("%.1f", x) }) end
local function times(fmt, x) return Lang.t("unit.times", { n = string.format(fmt, x) }) end
local function pct(n) return Lang.t("unit.percent", { n = n }) end
function SH.stats(state, view)
    local s = (view and view.stats) or state.stats
    local buffs = (view and view.buffs) or state.statBuffs or {}
    local hp = (view and view.hp) or state.hp or s.hpMax
    local chitin = (view and view.chitin) or state.chitin or s.chitinMax
    local c = Creatures.get(state.creatureId)
    local prov = Traits.provides(state, c.provides, c.dashBurst) or {}
    local L = {}
    local function add(id, value) L[#L + 1] = { Lang.t("stat." .. id), value, id } end
    -- (Your damage a hit, in the damage numbers' units: a plain hit is 10;
    -- W78, the owner: damage increases should feel important.)
    add("damage", Lang.t("unit.per_hit", { n = DmgFeed.perHit(s) }))
    if c.jawWeapon then                                   -- (the Moray: the Jaw is its weapon)
        add("jaw_every", secs(s.jawRegen or 0))
        add("jaw_speed", tostring(math.floor((s.jawSpeed or Game.JAW_SPEED) + 0.5)))
        add("jaw_bite", px(math.floor(s.jawRadius + 0.5)))
    end
    if c.jawWeapon then add("jaw_charges", tostring(s.bombMax or 3)) end
    if prov.glob then
        add("spit", perSec(1 / math.max(0.01, s.fireCooldown)))
        add("pierce", tostring(math.floor((s.globPierce or 0) + 0.5)))
    end
    -- (each creature's own stat upgrades: their rows; research/creature-builds-study.md)
    if c.dashBurst then                                   -- (the Eel's snap: its length)
        local reach = Game.snapSize(state, false, nil, nil, s)   -- (capped: game.lua SNAP.maxReach)
        add("bite", px(math.floor(reach + 0.5)))   -- (its snap's length; "bite" to the player)
        add("dash_length", px(math.floor(s.dashDistance + 0.5)))
    end
    if c.sting then
        add("venom_time", secs((c.sting.venom or 4) + (s.venomTime or 0)))
        add("numb", pct(math.floor(100 * ((c.sting.para or 0) + (s.stingPara or 0)) + 0.5)))
    end
    if c.absorbs then
        add("shells", times("%.2f", s.shellDamage or 1))
        add("shell_size", times("%.2f", s.shellSize or 1))
        add("swallow", px(math.floor(s.biteReach + 0.5)))
    end
    if c.aura then
        local view = setmetatable({ stats = s }, { __index = state })
        add("aura", px(math.floor(Game.auraReach(view))))
        add("glow_burn", string.format("%.2f", Game.auraBurn(view)))
        add("pulse", perSec(1 / Game.auraEvery(view)))
    end
    add("swim", tostring(math.floor(s.moveSpeed + 0.5)))
    add("dash", Lang.t("unit.of", { a = s.dashCharges or 1, b = secs(s.dashCooldown) }))
    add("health", Lang.t("unit.of", { a = math.ceil(hp - 1e-6), b = math.floor(s.hpMax + 0.5) }))
    add("chitin", Lang.t("unit.of", { a = math.floor(chitin + 1e-6), b = math.floor((s.chitinMax or 0) + 0.5) }))   -- (broken stays broken: W70)
    add("meat", times("%.2f", s.meatMult or 1))
    add("reach", px(math.floor(s.pickupRadius + 0.5)))
    local SB = require("statbuffs")
    -- (Venomous, and each common Venom card grown: families.lua EACH; the
    -- Medusa's poison damage, the others' chance to poison)
    if SB.stinger(state) then
        local pmul = s.poisonMul or 1
        if (buffs.venomous or 0) > 0 or pmul > 1 then add("poison", times("%.1f", (s.venomMul or 1) * pmul)) end
    else
        local chance = SB.poisonChance(state, s, buffs)                       -- (a hit's chance)
        if chance > 0 then add("poison", pct(math.floor(100 * math.min(1, chance) + 0.5))) end
        local crit = SB.poisonCrit(state, s, buffs)                          -- (past 100%: a poisoning's crit)
        if crit > 0 then add("poison_crit", pct(math.floor(100 * crit + 0.5))) end
    end
    if (buffs.acidic or 0) > 0 then add("corrode", pct(math.floor(100 * SB.ACID_CHANCE * buffs.acidic + 0.5))) end   -- (a hit's chance)
    -- (W81's picks: a hit's chance, a kill's, and Pearling's seconds a shell)
    local function chanceRow(id, kind, each, most)
        local n = math.min(buffs[kind] or 0, most or math.huge)
        if n > 0 then add(id, pct(math.floor(100 * each * n + 0.5))) end
    end
    chanceRow("paralyse", "crackling", SB.CRACKLE_CHANCE, SB.CRACKLE_CAP)
    chanceRow("spores", "sporeladen", SB.SPORE_CHANCE)
    chanceRow("ink", "inky", SB.INK_CHANCE, SB.INK_CAP)
    chanceRow("bleed", "bloodletting", SB.BLEED_CHANCE, SB.BLEED_CAP)
    local pearls = math.min(buffs.pearling or 0, SB.PEARL_CAP)
    if pearls > 0 then
        local id = (state.creatureId == "harpoon_eel" and "gorge_every")
            or (state.creatureId == "anglerfish" and "wide_every") or "shell_every"
        add(id, secs(SB.PEARL_EVERY / pearls))
    end
    return L
end

-- What one more of a stat buff makes of the creature's stats: every row
-- after it, and the rows it changes ({ name, now, after }). Kept for the
-- open draft.
function ui.statPreview(state, kind)
    local c = SH.ui.preview
    if not c or c.draft ~= state.draft or c.run ~= state.run then
        c = { draft = state.draft, run = state.run, by = {} }
        SH.ui.preview = c
    end
    if c.by[kind] then return c.by[kind] end
    local buffs = {}
    for k, n in pairs(state.statBuffs or {}) do buffs[k] = n end
    buffs[kind] = (buffs[kind] or 0) + 1
    local st = Game.statsWithBuff(state, kind)
    local hp = (state.hp or st.hpMax) + math.max(0, (st.hpMax or 0) - (state.stats.hpMax or 0))   -- (more health comes filled)
    local chitin = (state.chitin or st.chitinMax) + math.max(0, (st.chitinMax or 0) - (state.stats.chitinMax or 0))   -- (and chitin)
    local rows = SH.stats(state, { stats = st, buffs = buffs, hp = hp, chitin = chitin })
    local was = {}
    for _, row in ipairs(SH.stats(state, { stats = Game.deriveStats(Game.upgradeMods(state), state) })) do was[row[1]] = row[2] end
    local changes = {}
    for _, row in ipairs(rows) do
        if was[row[1]] ~= row[2] then changes[#changes + 1] = { row[1], was[row[1]] or "-", row[2] } end
    end
    c.by[kind] = { rows = rows, changes = changes }
    return c.by[kind]
end

-- What growing the shop's offer under key (its focus, or one in hand) makes
-- of the creature's stats, as the stat pick's preview: { rows, stats, shop },
-- or nil for anything else. It grows on the run's cards in a copy, taking the
-- place of the card it would move off its part (body.lua Body.replaces), its
-- family's count with it; the run is left as it was. Kept while the offer and
-- the stats stand (a new state.stats each time they are rebuilt).
function SH.offerPreview(state, key)
    local s = state.shop
    local i = tonumber((key or ""):match("^offer(%d+)$") or "")
    local id = i and s and s.offers[i]
    if not id then return nil end
    local tier, v = s.tiers[i] or 1, s.variants and s.variants[i]
    local c = SH.ui.offerPrev
    if c and c.stats == state.stats and c.id == id and c.tier == tier and c.v == v then return c.preview end
    local b = {}
    for k, val in pairs(state) do b[k] = val end
    setmetatable(b, getmetatable(state))
    local items, tiers, variants = {}, {}, {}
    for k, val in pairs(state.items or {}) do items[k] = val end
    for k, val in pairs(state.tiers or {}) do tiers[k] = val end
    for k, val in pairs(state.variants or {}) do variants[k] = val end
    local old = SH.Body.replaces(state, id, v)
    if old then items[old], tiers[old], variants[old] = nil, nil, nil end
    items[id], tiers[id], variants[id] = tier, tier, v
    b.items, b.tiers, b.variants = items, tiers, variants
    b.ranks = Traits.familyCounts(b)
    local st = Game.deriveStats(Game.upgradeMods(b), b)
    local preview = { rows = SH.stats(b, { stats = st }), stats = st, shop = true }
    SH.ui.offerPrev = { stats = state.stats, id = id, tier = tier, v = v, preview = preview }
    return preview
end

-- The line a card or pick in focus puts first in what it does when it
-- changes your damage: "DAMAGE 10 > 12 A HIT" (the owner's words, 2026-12-08:
-- "DAMAGE 12 -> 15 a hit"), in the damage numbers' units; nil when it
-- changes none.
function SH.damageLine(state, after)
    if not after then return nil end
    local a, b = DmgFeed.perHit(state.stats), DmgFeed.perHit(after)
    if a == b then return nil end
    return Lang.t("shop.damage_change", { a = a, b = b })
end

-- LAST WAVE (W78): the wave just played's damage by source, its top three
-- and their shares (dmgfeed.lua DmgFeed.lastWave), as { text, lead } (lead:
-- the first, lit); nil when no wave has dealt any.
SH.LAST_WAVE_N = 3
function SH.lastWaveRows(state)
    local list = DmgFeed.lastWave(state.run, SH.LAST_WAVE_N)
    if not list or #list == 0 then return nil end
    local rows = {}
    for k, e in ipairs(list) do
        rows[k] = { text = Lang.t("summary.damage.part", { name = ui.damageSourceName(e.src), pct = e.pct }), lead = k == 1 }
    end
    return rows
end

-- Drawn under the creature's stats, over the family badges: a heading and
-- its three in a row, each narrowed to its third (the shop only: the space
-- between the stats, 4 rows at most, and the badges; the pane and the
-- offers' side are full). Not a place the focus visits: it says, it does
-- nothing.
function SH.drawLastWave(state, fade)
    local rows = SH.lastWaveRows(state)
    if not rows then return end
    local st = SH.statsPlace(state)
    local fh = Say.height(fonts.small) + 2
    local x0, w = st.x, st.w
    local y = st.y + st.h + 6
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.45 * fade)
    love.graphics.rectangle("fill", x0, y - 3, w, 2 * fh + 4, 6, 6)
    love.graphics.setColor(tint(IVORY, 0.55 * fade))
    Say.print(Lang.t("shop.last_wave"), x0 + 8, y)
    local cw = (w - 16) / SH.LAST_WAVE_N
    for k, r in ipairs(rows) do
        local tw = Say.width(fonts.small, r.text)
        local kx = math.min(1, (cw - 10) / math.max(1, tw))
        love.graphics.setColor(tint(r.lead and AMBER or IVORY, (r.lead and 1 or 0.8) * fade))
        Say.print(r.text, x0 + 8 + (k - 1) * cw, y + fh, 0, kx, 1)
    end
end

-- A card's name in lines that fit room at full size (inspect.lua nameLines).
-- Remembered (inspect.lua nameLinesMemo): the same names every frame. What
-- else the widths depend on is the language, how it prints and its scale.
local nameTag, tagCode, tagMode, tagScale
local function nameLinesTag()
    local scale = Text.scale
    if Lang.current ~= tagCode or Say.mode ~= tagMode or scale ~= tagScale then
        tagCode, tagMode, tagScale = Lang.current, Say.mode, scale
        nameTag = tostring(tagCode) .. "/" .. tostring(tagMode) .. "/" .. tostring(tagScale)
    end
    return nameTag
end
function SH.nameLines(font, name, room)
    return Inspect.nameLinesMemo(font, nameLinesTag(), function(s) return Say.width(font, s) end, name, room)
end
-- The room a name has on a small card w wide: clear of the frame's sides, a
-- narrow card's nearer them.
function SH.nameRoom(w) return w - ((w >= SH.NARROW_W) and 10 or 6) end

-- The molt's moment (the systems synthesis, phase 3: the molt is evolution):
-- as a molt's shop opens, over the creature, THE MOLT swells in with what
-- it did: the trophy taken, the fusions made, the parts grown, the depth
-- ahead. It fades after MOLT_TIME s (any key or click moves on as usual).
SH.MOLT_TIME = 4.0
function SH.drawMolt(state)
    local s = state.shop
    local m = state.lastMolt
    if not (s and s.molt and m) then return end
    local t = now() - (SH.ui.inT0 or 0)
    if t > SH.MOLT_TIME or t < 0 then return end
    local a = math.min(1, t / 0.3) * math.min(1, (SH.MOLT_TIME - t) / 0.6)
    local lines = {}
    if m.trophy and Pool.def(m.trophy) then lines[#lines + 1] = { Lang.t("molt.trophy", { card = Lang.upper(Pool.name(m.trophy)) }), AMBER } end
    for _, f in ipairs(m.fusions or {}) do
        local D = require("fuse").DUOS[f.duo]
        if D then lines[#lines + 1] = { Lang.t("molt.fused", { duo = Lang.upper(require("fuse").name(f.duo)) }), AMBER } end
    end
    local parts
    for _, slot in ipairs(m.parts or {}) do
        local part = Lang.upper(SH.Body.name(slot))
        parts = parts and Lang.t("molt.parts.join", { head = parts, tail = part }) or part
    end
    if parts then lines[#lines + 1] = { Lang.t("shop.parts_grow", { parts = parts, count = #m.parts }), MINT } end
    local next = Waves.SECTORS[Waves.sector((m.wave or state.wave) + 1)]
    if next then lines[#lines + 1] = { Lang.t("molt.into", { sector = Lang.t("sector." .. next) }), IVORY } end
    local cx = SH.OX + (SH.PANEL_X - SH.OX) / 2
    -- (A translation's longer line wraps to a second: each line takes the rows it needs.)
    local rows = 0
    for _, L in ipairs(lines) do
        local _, wrapped = Say.wrap(fonts.small, L[1], 380)
        L.rows = math.max(1, #wrapped)
        rows = rows + L.rows
    end
    local h = 64 + rows * Say.height(fonts.small) + #lines * 6
    local y0 = 118
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.82 * a)
    love.graphics.rectangle("fill", cx - 200, y0, 400, h, 8, 8)
    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.7 * a)
    love.graphics.rectangle("line", cx - 200 + 0.5, y0 + 0.5, 399, h - 1, 8, 8)
    local k = app.settings.reducedMotion and 1 or math.min(1, t / 0.5)
    local sc = 1 + 0.35 * (1 - k) ^ 2
    love.graphics.push()
    love.graphics.translate(cx, y0 + 30)
    love.graphics.scale(sc, sc)
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
    Say.printf(Lang.t("molt.title"), -200, -Say.height(fonts.mid) / 2, 400, "center")
    love.graphics.pop()
    love.graphics.setFont(fonts.small)
    local ly = y0 + 54
    for _, L in ipairs(lines) do
        love.graphics.setColor(L[2][1], L[2][2], L[2][3], a)
        Say.printf(L[1], cx - 190, ly, 380, "center")
        ly = ly + L.rows * Say.height(fonts.small) + 6
    end
end

-- How a small card wide enough for words lays out its top: the label and the
-- tier side by side ("row"); on a narrow offer (a shop of seven) the label
-- over the tier ("stack"), where side by side they ran together; on a short
-- narrow card (the tray's) the icon and the tier, the card having no height
-- for the icon under them ("icon").
SH.NARROW_W, SH.TALL_H = 100, 120
function SH.miniTop(w, h)
    if w >= SH.NARROW_W then return "row" end
    return (h >= SH.TALL_H) and "stack" or "icon"
end

-- A small card: its frame, its part (or label), its icon, name and tier.
function SH.miniFace(state, id, tier, x, y, w, h, label, labelColor, variant)
    local def = Pool.def(id)
    drawFrame(ui.frameFor(id), x, y, w, h, 1)
    ui.drawTierMark(id, tier, x, y, w, h)
    local font = fonts.small
    local fh = Say.height(font)
    love.graphics.setFont(font)
    local wide = w >= 70
    local lay = wide and SH.miniTop(w, h) or "row"
    local stripH = (lay == "stack") and (fh + 18) or ((lay == "icon") and (fh + 2) or (fh + 4))
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.75)
    love.graphics.rectangle("fill", x + 6, y + 8, w - 12, stripH)
    local gx, ty = x + 9, y + 10                     -- (the gems' place and the tier's line)
    if lay == "stack" then
        if label then
            love.graphics.setColor(tint(labelColor or IVORY, 0.9))
            Say.printf(label, x, y + 10, w, "center")
        end
        ty = y + 10 + 18                             -- (the small caps' own line)
    elseif lay == "icon" then
        love.graphics.push()
        love.graphics.translate(x + 19, y + 8 + stripH / 2)
        love.graphics.scale(0.4, 0.4)
        drawItemIconPlain(state, id, 0, 0, 1)
        love.graphics.pop()
        love.graphics.setFont(font)
        gx = x + 31
    elseif wide and label then
        love.graphics.setColor(tint(labelColor or IVORY, 0.9))
        Say.print(label, x + 9, y + 10)
        gx = x + 9 + Say.width(font, label) + 5
    end
    -- Its family gems, after the part's name (or alone on a narrow card),
    -- while they clear the tier.
    local fams = ui.cardFamilies(id, variant)
    local room = x + w - 13 - Say.width(font, ROMAN[tier] or "") - 4
    for k, fam in ipairs(fams) do
        local gw = ui.gemsWidth(fams.gems[k])
        if gx + gw > room then break end
        gx = gx + ui.drawGems(fam, fams.gems[k], gx, ty + fh / 2 + 1, 1) + 4
    end
    love.graphics.setColor(tint(AMBER, 1))
    Say.printf(ROMAN[tier] or "", x + 4, ty, w - 13, "right")
    local nameTop = y + h
    if wide then
        local nameW = SH.nameRoom(w)
        local lines = SH.nameLines(font, Pool.name(id):upper(), nameW)
        local nh = Say.height(font)
        local pitch = (#lines > 2) and (nh - 3) or nh        -- (three lines close up)
        -- (A tall card's name stands clear of the frame's foot.)
        nameTop = y + h - ((h >= SH.TALL_H) and 18 or 8) - #lines * pitch
        love.graphics.setColor(tint(IVORY, 0.95))
        for k, line in ipairs(lines) do
            local lw = Say.width(font, line)
            local sx = math.min(1, nameW / math.max(1, lw))
            Say.print(line, math.floor(x + w / 2 - lw * sx / 2), nameTop + (k - 1) * pitch, 0, sx, 1)
        end
    end
    if lay == "icon" then return end
    local top = y + stripH + 10
    local room = nameTop - top - 2
    local isc = math.max(0.4, math.min(1, room / 52, (w - 8) / 52))
    love.graphics.push()
    love.graphics.translate(x + w / 2, top + room / 2)
    love.graphics.scale(isc, isc)
    drawItemIconPlain(state, id, 0, 0, 1)
    love.graphics.pop()
end

-- A fused pair's one combined card (the owner, 2026-12-04: "When a fusion
-- happens, turn them into one combined card with an alternating color
-- scheme of both families"): the two cards' own frames in diagonal bands,
-- one then the other, crawling (still with reduced motion); both families'
-- gems and its tier; both icons side by side; the duo's name.
fx.BAND_SHADER = [[
extern number w;
extern number off;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    if (mod(floor((sc.x + sc.y + off) / w), 2.0) < 1.0) discard;
    return Texel(tex, tc) * color;
}
]]
function fx.bandShader()
    if fx.bandSh == nil then
        local ok, sh = pcall(love.graphics.newShader, fx.BAND_SHADER)
        fx.bandSh = ok and sh or false
    end
    return fx.bandSh or nil
end
function SH.fusedFace(state, f, x, y, w, h, label)
    local D = require("fuse").DUOS[f.duo]
    drawFrame(ui.frameFor(f.a), x, y, w, h, 1)
    local sh = fx.bandShader()
    if sh then
        local prev = love.graphics.getShader()
        sh:send("w", 12)
        sh:send("off", app.settings.reducedMotion and 0 or (now() * 16) % 24)
        love.graphics.setShader(sh)
        drawFrame(ui.frameFor(f.b), x, y, w, h, 1)
        love.graphics.setShader(prev)
    end
    ui.drawTierMark(f.a, 3, x, y, w, h)                   -- (III, in its first card's family)
    local font = fonts.small
    local fh = Say.height(font)
    love.graphics.setFont(font)
    local wide = w >= 70
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.75)
    love.graphics.rectangle("fill", x + 6, y + 8, w - 12, fh + 4)
    local gx = x + 9
    if wide and label then
        love.graphics.setColor(tint(ui.TAG_COLOR[D.fams[1]] or IVORY, 0.9))
        Say.print(label, x + 9, y + 10)
        gx = x + 9 + Say.width(font, label) + 5
    end
    local room = x + w - 13 - Say.width(font, "III") - 4
    for _, fam in ipairs(D.fams) do
        local gw = ui.gemsWidth(1)
        if gx + gw > room then break end
        gx = gx + ui.drawGems(fam, 1, gx, y + 10 + fh / 2 + 1, 1) + 4
    end
    love.graphics.setColor(tint(AMBER, 1))
    Say.printf("III", x + 4, y + 10, w - 13, "right")
    local nameTop = y + h
    if wide then
        local lines = SH.nameLines(font, require("fuse").name(f.duo):upper(), SH.nameRoom(w))
        local nh = Say.height(font)
        nameTop = y + h - ((h >= SH.TALL_H) and 18 or 8) - #lines * nh   -- (clear of the tier ornament)
        for k, line in ipairs(lines) do
            local lw = Say.width(font, line)
            local sx = math.min(1, SH.nameRoom(w) / math.max(1, lw))
            love.graphics.setColor(tint((k % 2 == 1) and AMBER or IVORY, 0.95))
            Say.print(line, math.floor(x + w / 2 - lw * sx / 2), nameTop + (k - 1) * nh, 0, sx, 1)
        end
    end
    local top = y + fh + 14
    local room2 = nameTop - top - 2
    local isc = math.max(0.3, math.min(0.75, room2 / 52, (w / 2 - 4) / 52))
    for k, id in ipairs({ f.a, f.b }) do
        love.graphics.push()
        love.graphics.translate(x + w * ((k == 1) and 0.3 or 0.7), top + room2 / 2 + ((k == 1) and -3 or 3))
        love.graphics.scale(isc, isc)
        drawItemIconPlain(state, id, 0, 0, 1)
        love.graphics.pop()
    end
end

-- The look a fused card wears: Abyssal when either half is (its second half
-- would show no sign of it otherwise), else its first card's.
function SH.fusedVariant(state, f)
    local v = state.variants or {}
    if v[f.b] == "negative" then return "negative" end
    return v[f.a]
end

-- A card drawn through its layer (its variant's shader, a tilt, a shadow).
function SH.drawCard(state, key, id, tier, variant, x, y, w, h, label, labelColor, opts)
    opts = opts or {}
    local motion = not app.settings.reducedMotion
    local rot = opts.rot or (motion and 0.015 * (app.settings.motion or 1) * math.sin(now() * 1.1 + #key) or 0)
    local f = not opts.single and require("fuse").ofCard(state, id)      -- (a fused pair: one combined card)
    if f then variant = SH.fusedVariant(state, f) end
    local asleep = SH.asleep(state, f, id, tier, variant)                -- (dormant under a shot type: shots.lua)
    ui.layer("sh:" .. key, x, y, w, h, function()
        if f then SH.fusedFace(state, f, x, y, w, h, label)
        else SH.miniFace(state, id, tier, x, y, w, h, label, labelColor, variant) end
        if asleep then SH.dormantBand(asleep, x, y, w, h) end
    end, nil, nil, nil, rot, (opts.sc or 1) * SH.squash(key), opts.dy or 0, opts.lift or 0.25, opts.alpha or 1,
        { variant = variant, dim = math.max(opts.dim or 0, (asleep == "dormant") and 0.35 or 0) })
end

-- Whether a small card does nothing under the grown shot type (shots.lua
-- Shots.dormant): "dormant", "half_dormant" for a fused pair with one card
-- so, or nil. Its word: lang/en.lua "shop.<that>".
function SH.asleep(state, f, id, tier, variant)
    local Shots = require("shots")
    if not f then return Shots.dormant(state, id, tier, variant) and "dormant" or nil end
    local a, b = Shots.dormant(state, f.a), Shots.dormant(state, f.b)
    return (a and b) and "dormant" or ((a or b) and "half_dormant") or nil
end

-- That word on a band across the card's middle; a card too narrow for it
-- (a fanned part's edge) is struck through instead.
function SH.dormantBand(asleep, x, y, w, h)
    local font = fonts.small
    local word = Lang.t("shop." .. asleep)
    local lines = (Say.width(font, word) <= w - 4) and { word } or { word:match("^(%S+) (.+)$") }
    if #lines == 0 then lines = { word } end
    local widest = 0
    for _, l in ipairs(lines) do widest = math.max(widest, Say.width(font, l)) end
    if widest > w - 2 then
        love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
        love.graphics.setLineWidth(3)
        love.graphics.line(x + 6, y + h - 10, x + w - 6, y + 10)
        love.graphics.setLineWidth(1)
        return
    end
    local fh = Say.height(font)
    local bh = #lines * fh + 6
    -- (A short card, the tray's: over its top line, clear of its name.)
    local by = (h < SH.TALL_H) and (y + 6) or math.floor(y + h * 0.44 - bh / 2)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.94)
    local bx = math.max(0, math.min(4, math.floor((w - widest) / 2) - 1))     -- (to the edges on a tight card)
    love.graphics.rectangle("fill", x + bx, by, w - 2 * bx, bh)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
    love.graphics.rectangle("line", x + bx + 0.5, by + 0.5, w - 2 * bx - 1, bh - 1)
    love.graphics.setFont(font)
    for i, l in ipairs(lines) do
        Say.printf(l, x, by + 3 + (i - 1) * fh + (fonts.pixel and 1 or 0), w, "center")
    end
end

-- The panel's card text: its own, then only the next tier's (what an
-- upgrade would do: the owner, 2026-12-04, "a player needs to be able to
-- see what an upgrade is going to do for a card before committing to the
-- upgrade"), in the card's colour; the tiers past it give way to the rest.
function SH.nextTierOnly(info, tier)
    if not (info and info.lines) then return info end
    local want = (tier < Pool.MAX_TIER) and (tier + 1) or nil
    local kept = { info.lines[1] }
    for k = 2, #info.lines do
        local l = info.lines[k]
        if l.inspectOnly then                       -- (the inspect's alone: every duo its families make)
        elseif l.atTier then                        -- (a tier to come: Inspect.card)
            if l.atTier == want then
                kept[#kept + 1] = { text = l.text, color = info.color or l.color }
            end
        else
            kept[#kept + 1] = l
        end
    end
    info.lines = kept
    return info
end

-- The panel's buttons, TO TRAY (tray = true) only once the tray is open.
function SH.withTray(state, buttons)
    local out = {}
    for _, b in ipairs(buttons) do
        if not b.tray or Game.Shop.traySize(state) > 0 then out[#out + 1] = b end
    end
    return out
end

-- What the panel says and offers for what is in focus (or under the mouse).
function SH.paneFor(state, e)
    local s, Shop = state.shop, Game.Shop
    if not e then return nil end
    local purse = state.purse or 0
    if e.kind == "offer" then
        local id, tier, v = s.offers[e.i], s.tiers[e.i] or 1, s.variants[e.i]
        local info = SH.nextTierOnly(Inspect.card(state, id, tier, v), tier)
        -- (Growing it changes your damage: that first, from what to what; W78.)
        local dmg = info and SH.damageLine(state, (SH.offerPreview(state, e.key) or {}).stats)
        if dmg then
            local lines = { { text = dmg, color = MINT } }
            for _, l in ipairs(info.lines or {}) do lines[#lines + 1] = l end
            info = setmetatable({ lines = lines }, { __index = info })
        end
        local price = Shop.offerPrice(state, e.i)
        local part = SH.Body.slot(id)
        local open = SH.Body.isOpen(state, part)
        local say = { Inspect.outcome(state, info, id, v, price) }
        local i = e.i
        return info, say, SH.withTray(state, {
            { label = s.spoils and Lang.t("pane.take_free") or Lang.t("pane.buy", { price = price }), ok = purse >= price and open,
              act = function() SH.place({ from = "offer", i = i, key = e.key }, "slot:" .. (part or "MAW")) end },
            { label = Lang.t("pane.to_tray"), tray = true, ok = purse >= price and Shop.trayFree(state),
              act = function() SH.place({ from = "offer", i = i, key = e.key }, "tray1") end },
        })
    elseif e.kind == "body" then
        local id = e.id
        -- A fused pair, one combined card: its fusion, and a sale of both.
        local f = require("fuse").ofCard(state, id)
        if f then
            local value = Shop.sellValue(state, f.a) + Shop.sellValue(state, f.b)
            return Inspect.fusion(state, f), { Lang.t("pane.fused_sell", { value = value }), AMBER }, {
                { label = Lang.t("pane.sell", { value = value }), ok = true, act = function() SH.sell(e.key) end },
            }
        end
        local tier = Pool.tier(state, id)
        local info = SH.nextTierOnly(Inspect.card(state, id, tier, state.variants and state.variants[id]), tier)
        local cost = Shop.upgradeCost(state, id)
        local free = cost and Shop.freeUpgrade(state)      -- (a Blood Tide's, kept)
        local value = Shop.sellValue(state, id)
        local say = cost and { Lang.t(free and "pane.upgrade_free" or "pane.upgrade_for", { tier = ROMAN[tier + 1], cost = cost, value = value }),
                (free or purse >= cost) and AMBER or CORAL }
            or { Lang.t("pane.at_top", { value = value }), IVORY }
        -- What the upgrade would do, before it is bought (the owner,
        -- 2026-12-04): under its own text, the upgrade and its price, then
        -- the next tier's text whole, in place of the price line (the
        -- buttons say the prices); the variant's job gives way first.
        if cost and info then
            local rest = {}
            for k = 2, #info.lines do
                if not info.lines[k].atTier then rest[#rest + 1] = info.lines[k] end
            end
            info.lines = { info.lines[1],
                { text = Lang.t(free and "pane.upgraded_free" or "pane.upgraded_for", { tier = ROMAN[tier + 1], cost = cost }),
                  color = say[2], keep = true },
                { text = Pool.text(id, state.creatureId, tier + 1), color = info.color } }
            for _, l in ipairs(rest) do info.lines[#info.lines + 1] = l end
            say = nil
        end
        return info, say, SH.withTray(state, {
            -- (Its price is on the line above: three buttons have no room for it.)
            { label = Lang.t(cost and "pane.upgrade" or "pane.at_iii"), ok = cost ~= nil and (free or purse >= cost),
              act = function() SH.upgrade(e.key) end },
            { label = Lang.t("pane.to_tray"), tray = true, ok = Shop.trayFree(state),
              act = function() SH.place({ from = "body", id = id, key = e.key }, "tray1") end },
            { label = Lang.t("pane.sell", { value = value }), ok = true, act = function() SH.sell(e.key) end },
        })
    elseif e.kind == "tray" then
        local rec = state.tray and state.tray[e.n]
        if not rec then
            return { title = Lang.t("pane.tray.title"), color = IVORY, sub = Lang.t("pane.tray.sub"),
                lines = { { text = Lang.t("pane.tray.text"), color = IVORY } } }
        end
        local info = SH.nextTierOnly(Inspect.card(state, rec.id, rec.tier or 1, rec.variant), rec.tier or 1)
        local open = SH.Body.isOpen(state, SH.Body.slot(rec.id))
        local n = e.n
        return info, { Lang.t("pane.in_tray"), IVORY }, {
            { label = Lang.t("pane.grow_back"), ok = open, act = function() SH.place({ from = "tray", n = n, key = e.key }, "slot:" .. (SH.Body.slot(rec.id) or "MAW")) end },
            { label = Lang.t("pane.sell", { value = Shop.sellValue(state, rec.id, rec.paid) }), ok = true, act = function() SH.sell(e.key) end },
        }
    elseif e.kind == "slot" then
        return Inspect.part(state, e.slot)
    elseif e.kind == "stats" then
        return Inspect.allStats((SH.shownStats(state)), Creatures.name(state.creatureId))
    elseif e.kind == "sell" then
        return { title = Lang.t("pane.sell.title"), color = AMBER, sub = Lang.t("pane.sell.sub"),
            lines = { { text = Lang.t((Shop.traySize(state) > 0) and "pane.sell.text_tray" or "pane.sell.text"), color = IVORY } } }
    elseif e.kind == "grow" then
        local nb = state.levelsBanked or 0
        return { title = Lang.t("pane.grow.title"), color = MINT, sub = Lang.t("shop.levels_to_spend", { count = nb }),
            lines = { { text = Lang.t("pane.grow.text"), color = IVORY } } }
    elseif e.key == "reroll" then
        return { title = Lang.t("pane.reroll.title"), color = AMBER, sub = Lang.t("pane.reroll.sub", { cost = Shop.rerollCost(state) }),
            lines = { { text = Lang.t("pane.reroll.text"), color = IVORY } } }
    elseif e.key == "mend" then
        local cost, broken = Shop.mendCost(state)
        local now_, most = math.floor((state.chitin or 0) + 1e-6), math.floor((state.stats.chitinMax or 0) + 0.5)
        return { title = Lang.t("pane.mend.title"), color = MINT,
            sub = cost and Lang.t("pane.mend.sub", { cost = cost }) or Lang.t("pane.mend.whole"),
            lines = { { text = Lang.t("pane.mend.chitin", { a = now_, b = most }), color = cost and CORAL or IVORY },
                { text = Lang.t("pane.mend.text"), color = IVORY } } }
    elseif e.key == "banish" then
        local id = s.offers[SH.ui.lastOffer or 1]
        return { title = Lang.t("pane.banish.title"), color = CORAL, sub = Lang.t("pane.banish.sub", { n = state.banishes or 0 }),
            lines = { { text = id and Lang.t("pane.banish.text", { card = Pool.name(id) }) or Lang.t("pane.banish.none"), color = IVORY } } }
    elseif e.kind == "tide" then
        local id = s.tides[e.i]
        return { title = ui.TIDES.name(id), color = ui.LUMEN[ui.TIDES.DEFS[id].lamp][3], sub = Lang.t("tide.panel.sub"),
            lines = { { text = Lang.t("tide.panel.danger", { danger = ui.TIDES.danger(id) }), color = CORAL },
                { text = Lang.t("tide.panel.reward", { reward = (ui.tideReward(id)) }), color = MINT } } }
    elseif e.kind == "onward" then
        return { title = Lang.t(s.taken and "pane.onward.go_on" or "pane.onward.take_nothing"), color = s.taken and MINT or IVORY,
            sub = Lang.t("pane.onward.sub"),
            lines = { { text = Lang.t(s.taken and "pane.onward.text_taken" or "pane.onward.text"), color = IVORY } } }
    elseif e.kind == "rank" then
        return Inspect.rank(e.fam, e.n, state.water and Families.inWater(state.water, e.fam), state.creatureId)
    end
    return nil
end

-- The panel's heights when it grows: over the tray and the buttons, down to
-- the waters' heading, over the waters, or (the longest) to the footer.
-- SH.BELOW_Y: the top of the column under the offers (two rows of them and
-- their prices end above it), where a card longer than the tallest panel
-- goes on: over the waters, never over an offer.
SH.PANE_STOPS = { SH.BTN_Y + SH.BTN_H - SH.PANE_Y, SH.TIDE_Y - SH.TIDE_HEAD - 3 - SH.PANE_Y,
    SH.TIDE_Y + SH.TIDE_H - SH.PANE_Y }
SH.SIDE_W = SH.PANE_X - 12 - SH.GRID_X                    -- (the column beside it: over the offers)
-- The column under the offers takes the grid's width; for the few cards that
-- would not fit it, over the body's stats and family badges too.
SH.WIDE_W = SH.PANE_X - 12 - SH.OX
function SH.sideHead() return Lang.t("pane.more") end   -- (the column's heading)
SH.BELOW_Y = SH.OFFER_Y + SH.ROW_PITCH + SH.OFFER_H + 36
-- That column's top: lower when this shop's last row of offers ends lower.
function SH.belowY(state)
    local s = state.shop
    local n = s and #(s.offers or {}) or 0
    return math.max(SH.BELOW_Y, SH.offerY(n, n, s and s.spoils) + SH.OFFER_H + SH.TAG_H + 12)
end

-- How the panel shows what is in focus (inspect.lua Inspect.layout): its
-- usual height while everything fits, else grown down, and past its tallest
-- on in the column under the offers. What lies under the panel (the tray,
-- SELL, REROLL, BANISH, the waters) keeps its place and takes a column
-- beside it, so it is never covered while in focus. held: a card is
-- carried, and the panel stays out of the tray's way.
function SH.paneLayout(state, e, held)
    local info, say, buttons = SH.paneFor(state, e)
    -- For a moment, what was just done, in place of what the card would do.
    if app.toast and now() - app.toast.t0 < 2.0 then say = { app.toast.text, app.toast.color or MINT } end
    if not info then return { h = SH.PANE_H, say = say } end
    local tw = SH.PANE_W - 24
    local _, tl = Say.wrap(fonts.hud, info.title or "", tw)
    local _, sl = Say.wrap(fonts.small, info.sub or "", tw)
    local titleH = math.max(1, #tl) * Say.height(fonts.hud) + 2
    local lines = {}
    for _, l in ipairs(info.lines or {}) do
        if not l.inspectOnly then lines[#lines + 1] = l end
    end
    local under = e and (e.kind == "tray" or e.kind == "sell" or e.kind == "btn" or e.kind == "tide" or e.kind == "onward")
    -- (To the footer at its tallest: drawFooter draws over what is lower.)
    local max = math.floor(VIEW_H - FOOT_H * app.settings.hudScale) - 4 - SH.PANE_Y
    local belowY = SH.belowY(state)
    local below = SH.PANE_Y + max - belowY
    local lay = Inspect.layout({ lines = lines, say = say and { text = say[1], color = say[2] },
        head = 10 + titleH + #sl * Say.height(fonts.small) + 6, buttons = buttons ~= nil,
        short = SH.PANE_H, max = max, side = under and max or nil, sideHead = Say.height(fonts.small) + 6,
        below = below, fixed = held,
        measure = function(text, level, side)
            local f = fonts[level.font]
            local w = (side == "wide") and SH.WIDE_W or side and SH.SIDE_W or SH.PANE_W
            local _, wl = Say.wrap(f, text, w - 24)
            return #wl * Say.height(f)
        end })
    -- (A column still too tall for the room there stands on the footer.)
    lay.belowY = lay.below and math.min(belowY, SH.PANE_Y + max - lay.side) or belowY
    lay.sideW = lay.wide and SH.WIDE_W or SH.SIDE_W
    lay.sideX = SH.PANE_X - 12 - lay.sideW
    -- Grown, it stops on a clean edge; a family's ladder always covers the
    -- tray and the buttons, which are not in use while a family is in focus.
    if lay.h > SH.PANE_H or (e and e.kind == "rank") then
        for _, stop in ipairs(SH.PANE_STOPS) do
            if lay.h <= stop and stop <= max then lay.h = stop; break end
        end
    end
    lay.info, lay.say, lay.buttons, lay.lines, lay.titleH = info, say, buttons, lines, titleH
    return lay
end

-- Where the panel's other column starts: beside it, or under the offers.
function SH.sideY(lay) return lay.below and lay.belowY or SH.PANE_Y end

-- Whether the panel (or its other column) lies over el.
function SH.paneOver(lay, el)
    local function over(x, y, w, h)
        return el.x + el.w > x and el.x < x + w and el.y + el.h > y and el.y < y + h
    end
    return (lay.h > SH.PANE_H and over(SH.PANE_X, SH.PANE_Y, SH.PANE_W, lay.h))
        or (lay.side and over(lay.sideX, SH.sideY(lay), lay.sideW, lay.side)) or false
end

-- The buttons' widths across w, 8 apart: equal, unless a label would wrap
-- in its share; then each its label's, the room left shared.
function SH.buttonWidths(buttons, w)
    local n, out, words, sum, wraps = #buttons, {}, {}, 0, false
    local room = w - (n - 1) * 8
    for k, b in ipairs(buttons) do
        words[k] = Say.width(fonts.small, b.label)
        sum = sum + words[k]
        wraps = wraps or words[k] > math.floor(room / n)
    end
    for k = 1, n do
        out[k] = wraps and math.floor(words[k] + (room - sum) / n) or math.floor(room / n)
    end
    return out
end

function SH.drawPane(state, lay)
    local x, y, w, h = SH.PANE_X, SH.PANE_Y, SH.PANE_W, lay.h
    local info, say, buttons = lay.info, lay.say, lay.buttons
    local c = (info and info.color) or RULE
    local function box(bx, by, bw, bh, solid)              -- (solid: nothing under it showing through)
        love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], solid and 1 or 0.92)
        love.graphics.rectangle("fill", bx, by, bw, bh, 6, 6)
        love.graphics.setColor(c[1], c[2], c[3], 0.8)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", bx + 1, by + 1, bw - 2, bh - 2, 6, 6)
        love.graphics.setLineWidth(1)
    end
    box(x, y, w, h, h > SH.PANE_H)
    SH.ui.buttons = {}
    local pad = 12
    if not info then
        if say then
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(say[2], 1))
            Say.printf(say[1], x + pad, y + 10, w - 2 * pad, "left")
        end
        return
    end
    local sideY = SH.sideY(lay)
    if lay.side then
        box(lay.sideX, sideY, lay.sideW, lay.side, true)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.55))
        Say.printf(SH.sideHead(), lay.sideX + pad, sideY + 10, lay.sideW - 2 * pad, "left")
    end
    local tw = w - 2 * pad
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    Say.printf(info.title or "", x + pad, y + 10, tw, "left")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.55))
    Say.printf(info.sub or "", x + pad, y + 10 + lay.titleH, tw, "left")
    local level = lay.level
    for _, it in ipairs(lay.items) do
        if it.kind == "buttons" then
            -- Its buttons (for the mouse; the keys do the same).
            local widths, bx = SH.buttonWidths(buttons, w - 2 * pad), x + pad
            for k, b in ipairs(buttons) do
                local bw, by = widths[k], y + it.y + 4
                local hot = ui.mouseView and ui.mouseView[1] >= bx and ui.mouseView[1] <= bx + bw
                    and ui.mouseView[2] >= by and ui.mouseView[2] <= by + 28 and now() - (ui.mouseAt or -9) < 3
                ui.button((not b.ok) and "disabled" or (hot and "focus" or "normal"), bx, by, bw, 28)
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(b.ok and IVORY or IVORY, b.ok and 1 or 0.5))
                Say.printf(b.label, bx, by + (28 - Say.height(fonts.small)) / 2 + (fonts.pixel and 1 or 0), bw, "center")
                if b.ok then
                    SH.ui.buttons[#SH.ui.buttons + 1] = { x = bx, y = by, w = bw, h = 28, action = b.act }
                end
                bx = bx + bw + 8
            end
        else
            local text, color
            if it.kind == "say" then text, color = say[1], say[2]
            else text, color = lay.lines[it.n].text, lay.lines[it.n].color end
            color = color or IVORY
            local lx, ly, lw = x, y, w
            if it.side then lx, ly, lw = lay.sideX, sideY, lay.sideW end
            love.graphics.setFont(fonts[level.font])
            love.graphics.setColor(color[1], color[2], color[3], 1)
            Say.printf(text, lx + pad, ly + it.y, lw - 2 * pad, "left")
        end
    end
end

-- Bubbles streaming down past the creature: it swims up, in place.
function SH.drawStream(alpha)
    if app.settings.reducedMotion then return end
    local t = now()
    for k = 1, 16 do
        local speed = 60 + (k * 37) % 70
        local x = 122 + SH.OX + (k * 53) % 236 + 6 * math.sin(t * 0.8 + k)
        local y = 70 + ((k * 97) + t * speed) % 540
        local r = 1.5 + (k % 3)
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], (0.10 + 0.08 * (k % 2)) * alpha)
        love.graphics.circle("line", math.floor(x), math.floor(y), r, 8)
    end
end

function SH.drawSlot(state, slot, alpha, highlight, el)
    local x, y, w, h, side = SH.slotRect(slot)
    if el then x, y, w, h = el.x, el.y, el.w, el.h end     -- a free place beside the part's cards
    local open = SH.Body.isOpen(state, slot)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.55 * alpha)
    love.graphics.rectangle("fill", x, y, w, h, 6, 6)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], (open and 0.9 or 0.35) * alpha)
    love.graphics.setLineWidth(open and 2 or 1)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 6, 6)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(fonts.small)
    if w >= 70 then
        love.graphics.setColor(tint(IVORY, (open and 0.7 or 0.4) * alpha))
        ui.fitPrintf(Lang.upper(SH.Body.name(slot)), x + 4, y + 10, w - 8, "center")
    end
    if not open then                                       -- (when it opens: its inspect)
        ui.drawLock(x + w / 2, y + h / 2 + 12, CORAL, 0.55 * alpha)
        return
    end
    love.graphics.setColor(tint(IVORY, 0.4 * alpha))
    ui.fitPrintf((w >= 70) and Lang.t("shop.empty") or "+", x + 4, y + h / 2 + 4 - ((w >= 70) and 0 or 10), w - 8, "center")
end

-- A locked part's mark: a padlock in the art's three-pixel squares, its
-- middle at (cx, cy).
function ui.drawLock(cx, cy, color, alpha)
    cx, cy = math.floor(cx), math.floor(cy)
    love.graphics.setColor(color[1], color[2], color[3], alpha)
    love.graphics.rectangle("fill", cx - 6, cy - 15, 12, 3)      -- the shackle
    love.graphics.rectangle("fill", cx - 9, cy - 12, 3, 9)
    love.graphics.rectangle("fill", cx + 6, cy - 12, 3, 9)
    love.graphics.rectangle("fill", cx - 12, cy - 3, 24, 18)     -- the body
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], alpha)
    love.graphics.rectangle("fill", cx - 3, cy + 3, 6, 6)        -- the keyhole
end

-- Whether an edge w wide takes the tiers' numerals: the widest (III, widest
-- px) squeezed no further than SH.STRIP_SQUEEZE.
function SH.stripNumeral(w, widest) return w - 4 >= SH.STRIP_SQUEEZE * widest end

-- The marks on an edge too thin for a numeral (el: its place): its family's
-- gem at the top (two for a bridge or a fused pair), its tier at the foot as
-- one, two or three amber bars.
function SH.drawStripMarks(state, el, alpha)
    local cx = el.x + el.w / 2
    local fams = el.fused and require("fuse").DUOS[el.fused.duo].fams
        or ui.cardFamilies(el.id, state.variants and state.variants[el.id])
    local nf = math.min(2, #fams)
    local gw = math.min(el.w - 2, ui.GEM + 4)
    if nf > 0 then
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.88 * alpha)
        love.graphics.rectangle("fill", math.floor(cx - gw / 2), el.y + 9, gw, nf * (ui.GEM + 3) + 1, 2, 2)
        for k = 1, nf do
            ui.drawGems(fams[k], 1, math.floor(cx - ui.GEM / 2), el.y + 11 + ui.GEM / 2 + (k - 1) * (ui.GEM + 3), alpha)
        end
    end
    local tier = el.fused and 3 or math.max(1, math.min(3, Pool.tier(state, el.id)))
    local bw, bh, gap = math.floor(math.min(10, el.w - 4)), 4, 3
    local foot = el.y + el.h - 7
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.88 * alpha)
    love.graphics.rectangle("fill", math.floor(cx - bw / 2) - 2, foot - tier * (bh + gap) + gap - 2,
        bw + 4, tier * (bh + gap) - gap + 4, 2, 2)
    love.graphics.setColor(tint(AMBER, alpha))
    for k = 1, tier do
        love.graphics.rectangle("fill", math.floor(cx - bw / 2), foot - k * (bh + gap) + gap, bw, bh)
    end
end

-- The body's side (the shop's left; the stat pick's too, the owner
-- 2026-12-01: "redo the stat selection screen to be more similar to the
-- shop"): the creature, its parts and their cards, its stats and families.
-- T and h: a card in hand and where it may go (the shop). preview: a stat
-- card's (ui.statPreview), its changes shown beside the stats.
function SH.drawBody(state, E, px, py, sc, wx, wy, e, fade, T, h, preview)
    local u = SH.ui
    -- The left: the body.
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.35 * e)
    love.graphics.rectangle("fill", 0, 0, SH.PANEL_X - 4, VIEW_H)
    SH.drawStream(e)
    -- Lines from each part's slot to where it attaches (under the creature).
    local parts = SH.partCards(state)
    local anchors = {}
    for _, slot in ipairs(SH.Body.ORDER) do
        local x, y, w, hh, side = SH.slotRect(slot)
        if x then
            local ax, ay = SH.anchor(state, slot, px, py, sc, wx, wy)
            anchors[slot] = { ax, ay }
            local list = parts[slot] or {}
            local fam = list[1] and Families.of(list[1])
            local c = (fam and ui.TAG_COLOR[fam]) or RULE
            local hot = T and T["slot:" .. slot]
            local open = SH.Body.isOpen(state, slot)
            local sx = (side < 0) and (x + w) or x
            love.graphics.setColor(c[1], c[2], c[3], (hot and 0.9 or (open and (#list > 0 and 0.55 or 0.3) or 0.12)) * fade)
            love.graphics.setLineWidth(hot and 3 or 2)
            local mx = sx + (ax - sx) * 0.35
            love.graphics.line(sx, y + hh / 2, mx, y + hh / 2, ax, ay)
            love.graphics.setLineWidth(1)
        end
    end
    -- The creature, big, swimming in place (its world self is hidden).
    local p = state.player
    if p and p.w then
        local inv = p.invulnerable
        p.invulnerable = 0
        -- (The purchase beat: a squash and stretch ringing out, 0.4 s.)
        local q = 0
        local beat = SH.ui.beat
        if beat and not app.settings.reducedMotion then
            local k = now() - beat.t0
            if k < 0.4 then q = 0.07 * (app.settings.motion or 1) * math.exp(-k * 9) * math.sin(k * 40) end
        end
        love.graphics.push()
        love.graphics.translate(px, py)
        love.graphics.scale(sc * (1 + q), sc * (1 - q))
        love.graphics.translate(-wx, -wy)
        drawPlayer(state)
        love.graphics.pop()
        p.invulnerable = inv
    end
    -- The attachment points, over it.
    for slot, a in pairs(anchors) do
        local list = parts[slot] or {}
        local fam = list[1] and Families.of(list[1])
        local c = (fam and ui.TAG_COLOR[fam]) or RULE
        if SH.Body.isOpen(state, slot) then
            love.graphics.setColor(c[1], c[2], c[3], (#list > 0 and 0.95 or 0.5) * fade)
            love.graphics.circle("fill", a[1], a[2], #list > 0 and 3.5 or 2.5, 10)
            -- The socket just grown into flashes: a ring of its family's colour.
            local beat = SH.ui.beat
            local k = beat and beat.slot == slot and (now() - beat.t0) / 0.5
            if k and k < 1 then
                love.graphics.setLineWidth(2)
                love.graphics.setColor(c[1], c[2], c[3], (1 - k) * fade)
                love.graphics.circle("line", a[1], a[2], 4 + 26 * k, 20)
                love.graphics.setColor(1, 1, 1, 0.8 * (1 - k) * fade)
                love.graphics.circle("fill", a[1], a[2], 5 * (1 - k) + 2, 10)
                love.graphics.setLineWidth(1)
            end
        end
    end
    -- The header: who, and how grown.
    love.graphics.setFont(fonts.mid)
    local cdef = Creatures.get(state.creatureId)
    love.graphics.setColor(tint(MINT, fade))
    Say.printf(Creatures.name(cdef.id):upper(), SH.OX, 22, SH.PANEL_X - SH.OX, "center")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.65 * fade))
    Say.printf(Lang.t("shop.level", { n = state.level or 1 }), SH.OX, 54, SH.PANEL_X - SH.OX, "center")
    -- The slots and their cards (a free place beside a part's cards too);
    -- over a part's cards, its name.
    -- (A free place at the front of a fanned part goes over its cards: below.)
    for _, el in ipairs(E) do
        if el.kind == "slot" and el.side ~= "front" then SH.drawSlot(state, el.slot, fade, nil, el.free and el or nil) end
    end
    love.graphics.setFont(fonts.small)
    local named = {}
    for _, el in ipairs(E) do
        if el.kind == "body" then named[el.slot] = true end
    end
    for _, slot in ipairs(SH.Body.ORDER) do
        if named[slot] then
            local x, y, w = SH.partRect(state, slot)
            love.graphics.setColor(tint(IVORY, 0.6 * fade))
            Say.printf(SH.Body.name(slot):upper(), x, y + SH.NAME_STRIP / 2 - Say.height(fonts.small) / 2, w, "center")
        end
    end
    u.fanX = u.fanX or {}
    local ease = app.settings.reducedMotion and 1 or math.min(1, love.timer.getDelta() * 12)
    -- A fanned part's front changing is a shuffle (the owner, 2026-12-03:
    -- "switching between them to look like physically shuffling the cards
    -- back and forth"; 2026-12-04: "the cards taking up the same slot to be
    -- able to shuffle past one another to the front"). A fanned card keeps
    -- its place; only the stacking changes. So the card coming to the front
    -- is pulled up out of the stack still behind the others, the stack
    -- takes its new order at the top of its arc, and it drops in over them;
    -- the one it replaces dips and tilts the other way (SH.SHUFFLE s; none
    -- with reduced motion).
    u.fanFront, u.shuffle, u.fanZ = u.fanFront or {}, u.shuffle or {}, u.fanZ or {}
    for _, el in ipairs(E) do
        if el.side == "front" then
            local was = u.fanFront[el.slot]
            if was and was ~= el.key and not app.settings.reducedMotion then
                local oldZ = {}                          -- (the stacking as last drawn)
                for _, e2 in ipairs(E) do
                    if e2.slot == el.slot and u.fanZ[e2.key] then oldZ[e2.key] = u.fanZ[e2.key] end
                end
                local at, to = u.fanX[was], el.dx or el.x
                u.shuffle[el.slot] = { from = was, to = el.key, t0 = now(), dir = (at and at > to) and -1 or 1, oldZ = oldZ }
            end
            u.fanFront[el.slot] = el.key
        end
    end
    -- The cards, in their drawing order (a fanned part's: its left edges up
    -- to the front card, its right edges from the far end, the front card
    -- last; in a shuffle's first half, its order before).
    local function zOf(el)
        local sw = el.slot and u.shuffle[el.slot]
        if sw and (now() - sw.t0) < SH.SHUFFLE * SH.SHUFFLE_SWAP and sw.oldZ[el.key] then return sw.oldZ[el.key] end
        return el.z or 0
    end
    local order = {}
    for i, el in ipairs(E) do
        if el.kind == "body" then
            order[#order + 1] = { el = el, i = i, z = zOf(el) }
            u.fanZ[el.key] = order[#order].z
        end
    end
    table.sort(order, function(a, b)
        if a.z ~= b.z then return a.z < b.z end
        return a.i < b.i
    end)
    for _, o in ipairs(order) do
        local el = o.el
        local fam = Families.of(el.id)
        local carried = h and h.key == el.key
        local tx, dw, dy, dh = el.dx or el.x, el.dw or el.w, el.dy or el.y, el.dh or el.h
        local cur = u.fanX[el.key] or tx
        cur = cur + (tx - cur) * ease
        u.fanX[el.key] = cur
        local sdy, srot, slift = 0, nil, nil                -- (the shuffle's arc, if it is in one)
        local sw = el.slot and u.shuffle[el.slot]
        if sw then
            local k = (now() - sw.t0) / SH.SHUFFLE
            if k >= 1 then
                u.shuffle[el.slot] = nil
            else
                -- (Up to its height's SH.SHUFFLE_RISE at the swap, quick out
                -- of the stack and settling in: the arc peaks at the swap.)
                local q = SH.SHUFFLE_SWAP
                local arc = (k < q) and math.sin(0.5 * math.pi * k / q) or math.cos(0.5 * math.pi * (k - q) / (1 - q))
                if el.key == sw.to then
                    sdy, srot, slift = -SH.SHUFFLE_RISE * dh * arc, 0.08 * arc * sw.dir, 0.25 + 0.6 * arc
                elseif el.key == sw.from then sdy, srot = 6 * arc, -0.06 * arc * sw.dir end
            end
        end
        if el.back then                              -- (a fused pair's second card: the edge of the stack)
            if fade > 0 and not carried then
                local c = ui.TAG_COLOR[fam] or IVORY
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9 * fade)
                love.graphics.rectangle("fill", el.x + 1, el.y, el.w - 2, el.h - 1, 3, 3)
                love.graphics.setColor(c[1], c[2], c[3], 0.95 * fade)
                love.graphics.rectangle("fill", el.x + 3, el.y + 2, el.w - 6, el.h - 5, 2, 2)
            end
        elseif carried then
            love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.6 * fade)
            love.graphics.rectangle("line", el.x + 2, el.y + 2, el.w - 4, el.h - 4, 6, 6)
        elseif fade > 0 then
            local fx0, fy0 = cur + SH.shake(el.key), dy
            local fl = u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15
            if fl then
                local k = (now() - u.fly.t0) / 0.15
                fx0, fy0 = u.fly.x + (tx - u.fly.x) * k, u.fly.y + (dy - u.fly.y) * k
            end
            local lit = u.famShown and ui.countsFor(el.id, u.famShown)
            SH.drawCard(state, el.key, el.id, Pool.tier(state, el.id), state.variants and state.variants[el.id],
                fx0, fy0, dw, dh, (dw >= 70) and Lang.upper(SH.Body.name(el.slot)) or nil, ui.TAG_COLOR[fam],
                { alpha = fade, dim = (u.famShown and not lit) and 0.6 or 0, dy = sdy, rot = srot, lift = slift })
            if lit then                              -- (a family badge in focus: the cards that make its count)
                local c = ui.TAG_COLOR[u.famShown] or IVORY
                love.graphics.setLineWidth(2)
                love.graphics.setColor(c[1], c[2], c[3], (0.6 + 0.4 * ui.wave(4)) * fade)
                love.graphics.rectangle("line", el.x - 2, el.y - 2, el.w + 4, el.h + 4, 6, 6)
                love.graphics.setLineWidth(1)
            end
        end
    end
    -- A fanned card's edge: its tier along the foot of its strip (the left
    -- edges hide it, and a narrow right edge clips it). One too thin for the
    -- widest numeral shows its marks instead, every tier alike.
    local widest = Say.width(fonts.small, ROMAN[3])
    for _, o in ipairs(order) do
        local el = o.el
        if (el.side == "left" or el.side == "right") and fade > 0 and not (h and h.key == el.key) then
            if not SH.stripNumeral(el.w, widest) then
                SH.drawStripMarks(state, el, fade)
            else
                local fh = Say.height(fonts.small)
                local label = ROMAN[Pool.tier(state, el.id)] or ""
                local lw = Say.width(fonts.small, label)
                local kx = math.min(1, (el.w - 4) / math.max(1, lw))
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.85 * fade)
                love.graphics.rectangle("fill", el.x + 2, el.y + el.h - fh - 6, el.w - 4, fh + 2, 2, 2)
                love.graphics.setColor(tint(AMBER, fade))
                Say.print(label, math.floor(el.x + el.w / 2 - lw * kx / 2), el.y + el.h - fh - 5, 0, kx, 1)
            end
        end
    end
    for _, el in ipairs(E) do
        if el.kind == "slot" and el.side == "front" then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.95 * fade)   -- (over the cards it fans in front of)
            love.graphics.rectangle("fill", el.x, el.y, el.w, el.h, 6, 6)
            SH.drawSlot(state, el.slot, fade, nil, el)
        end
    end
    -- Fusions (fuse.lua): a fused pair joined by a bar with its duo's name;
    -- a pair to fuse, by a dimmer bar, its duo and both tiers ("CAUSTIC ROT:
    -- II + III"), brighter as it nears III + III, when it fuses (the owner,
    -- 2026-12-04; it fused at the molt). A part with several pairs names
    -- them in turn, the named one's bar lit and the others' faint.
    do
        local Fuse = require("fuse")
        local links = {}
        for slot, f in pairs(state.fusions or {}) do links[#links + 1] = { slot = slot, a = f.a, b = f.b, duo = f.duo, done = true } end
        local inPart = {}                                          -- (slot -> its pairs to fuse)
        for _, f in ipairs(Fuse.ready(state)) do
            local list = inPart[f.slot] or {}
            inPart[f.slot] = list
            list[#list + 1] = f
            links[#links + 1] = f
        end
        for _, L in ipairs(links) do
            local ea, eb = SH.find(E, "card:" .. L.a), SH.find(E, "card:" .. L.b)
            local stacked = ea and ea.stacked                      -- (a fused pair drawn as one card: no bar)
            if stacked then eb = ea end
            if L.done and ea and not eb then eb = ea end
            if ea and eb and fade > 0 then
                local ax, ay = ea.x + ea.w / 2, ea.y + ea.h / 2
                local bx, by = eb.x + eb.w / 2, eb.y + eb.h / 2
                local ta, tb = Fuse.tiers(state, L)
                local near = (math.min(3, ta) + math.min(3, tb) - 2) / 4       -- (0 at I + I, 1 at III + III)
                local k = L.done and 1 or (0.4 + 0.35 * near + 0.2 * ui.wave(3))
                local turns = inPart[L.slot]                       -- (3.2 s each: its name, then its tiers)
                local named = L.done or turns[math.floor(now() / 3.2) % #turns + 1] == L
                if not named then k = 0.25 end
                if not stacked then
                    love.graphics.setLineWidth(L.done and 3 or 2)
                    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], k * fade)
                    love.graphics.line(ax, ay, bx, by)
                    love.graphics.setLineWidth(1)
                end
                -- Its label in the part's name strip, over the part's name
                -- (narrowed to fit; clear of the left edge and the shop).
                love.graphics.setFont(fonts.small)
                -- (Over the whole strip: a fanned pair is too narrow to centre
                -- it on.)
                -- (Not an order: it fuses by itself, at III + III. The owner, 2026-12-03,
                -- asked which button fused it; it said TO FUSE.)
                -- (A pair's name and its tiers in turn, 1.6 s each: both
                -- together were squeezed past reading in a narrow part.)
                local label = Fuse.name(L.duo):upper()
                if not L.done and math.floor(now() / 1.6) % 2 == 1 then
                    label = ROMAN[math.min(3, ta)] .. " + " .. ROMAN[math.min(3, tb)]
                end
                local lw = Say.width(fonts.small, label)
                if named then
                    local bx0, by0, bw = SH.partRect(state, L.slot)
                    local span = bw - 4
                    local x0 = bx0 + 2
                    local kx = math.min(1, (span - 8) / math.max(1, lw))
                    local w = lw * kx
                    local lx = math.floor(x0 + span / 2 - w / 2)
                    local ly = by0
                    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.92 * fade)
                    love.graphics.rectangle("fill", x0, ly, span, SH.NAME_STRIP - 2, 3, 3)
                    love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], k * fade)
                    Say.print(label, lx, ly + SH.NAME_STRIP / 2 - Say.height(fonts.small) / 2, 0, kx, 1)
                end
            end
        end
    end
    -- The stats, under the creature, and the family ranks along the foot.
    local L = SH.stats(state)
    -- (A stat card in focus: the rows it changes, and what they become; a
    -- row it adds shows "-" for now.)
    local after = {}
    if preview then
        local have = {}
        for _, row in ipairs(L) do have[row[1]] = true end
        for _, row in ipairs(preview.rows) do
            after[row[1]] = row[2]
            if not have[row[1]] then L[#L + 1] = { row[1], "-", row[3] } end
        end
    end
    -- (A line that changed since it was last drawn, this run, flashes: mint
    -- when its number rose, coral when it fell; the polish plan B8.)
    local u0 = SH.ui
    if u0.statRun ~= state.run then u0.statWas, u0.statFlash, u0.statRun = {}, {}, state.run end
    for _, row in ipairs(L) do
        local was = u0.statWas[row[1]]
        if was and was ~= row[2] then
            local a, b = tonumber(was:match("%-?[%d%.]+")), tonumber(row[2]:match("%-?[%d%.]+"))
            u0.statFlash[row[1]] = { t0 = now(), up = not (a and b) or b >= a }
            SH.poke("stat:" .. row[1], 0.8)
        end
        u0.statWas[row[1]] = row[2]
    end
    -- The shop's window shows what matters to the creature and what has
    -- changed (every line above is still watched, so one that appears
    -- flashes); the rest are on its inspect, counted in the last cell.
    local statsEl = SH.find(E, "stats")
    local more = 0
    if statsEl then
        local _, shown, rest = SH.shownStats(state)
        L, more = shown, #rest
    else
        -- (The stat pick and YOUR BODY show every line, as far as they fit
        -- above the family badges; what the card in focus changes stays.)
        local keep = {}
        for _, row in ipairs(L) do
            if after[row[1]] and after[row[1]] ~= row[2] then keep[row[3]] = true end
        end
        local rest
        L, rest = Inspect.capStats(L, {}, SH.STATS_CELLS, keep)
        more = #rest
    end
    love.graphics.setFont(fonts.small)
    local fh = Say.height(fonts.small) + 2
    local half = math.ceil((#L + ((more > 0) and 1 or 0)) / 2)
    local bx0, bx1 = SH.STATS_X, SH.PANEL_X - 14
    local colW = math.floor((bx1 - bx0 - 16) / 2)
    local sy0 = SH.STATS_Y
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.45 * fade)
    love.graphics.rectangle("fill", bx0 - 8, sy0 - 6, bx1 - bx0 + 16, half * fh + 10, 6, 6)
    for k, row in ipairs(L) do
        local col = (k > half) and 1 or 0
        local sx0, sw = bx0 + col * (colW + 16), colW
        local ry = sy0 + (k - 1 - col * half) * fh
        local to = after[row[1]]
        -- (A label too long beside its value takes its short form: the
        -- columns are tight; the owner, 2026-12-04: text collided here.)
        local label = row[1]
        local shown = (to and to ~= row[2]) and to or row[2]
        if Say.width(fonts.small, label) + Say.width(fonts.small, shown) + 10 > sw and row[3] and Lang.has("stat." .. row[3] .. ".short") then
            label = Lang.t("stat." .. row[3] .. ".short")
        end
        if to and to ~= row[2] then
            -- Lit: what it becomes, in mint (the card in focus says from what).
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.16 * fade)
            love.graphics.rectangle("fill", sx0 - 6, ry - 1, sw + 12, fh, 3, 3)
            love.graphics.setColor(tint(IVORY, 0.95 * fade))
            Say.print(label, sx0, ry)
            local tw = Say.width(fonts.small, to)
            local k = math.min(1, (sw - Say.width(fonts.small, label) - 10) / tw)
            love.graphics.setColor(tint(MINT, fade))
            Say.print(to, sx0 + sw - tw * k, ry, 0, k, 1)
        else
            love.graphics.setColor(tint(IVORY, 0.55 * fade))
            Say.print(label, sx0, ry)
            local fl = u0.statFlash[row[1]]
            local lit = fl and (now() - fl.t0) < 0.9
            love.graphics.setColor(tint(lit and (fl.up and MINT or CORAL) or AMBER, fade))
            -- (narrowed to fit beside a long label: the two columns are tight)
            local vw = Say.width(fonts.small, row[2])
            local kx = math.min(1, (sw - Say.width(fonts.small, label) - 8) / math.max(1, vw))
            SH.sprung("stat:" .. row[1], sx0 + sw - vw * kx / 2, ry + fh / 2, function()
                Say.print(row[2], sx0 + sw - vw * kx, ry, 0, kx, 1)
            end)
        end
    end
    local focused = statsEl ~= nil and u.focus == "stats"
    if more > 0 then
        local k = #L + 1
        local col = (k > half) and 1 or 0
        love.graphics.setColor(tint(MINT, (focused and 1 or 0.65) * fade))
        Say.print(Lang.t("shop.more_stats", { n = more }), bx0 + col * (colW + 16), sy0 + (k - 1 - col * half) * fh)
    end
    if statsEl then
        if focused then
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], fade)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", statsEl.x, statsEl.y, statsEl.w, statsEl.h, 6, 6)
            love.graphics.setLineWidth(1)
        end
    end
    -- The families: all seven as badges, each its count and three pips for
    -- its rules at 2, 4 and 6 (lit when reached), one with none grown just
    -- its gem (the owner, 2026-12-05); hover or focus one and the pane shows
    -- its rules (Inspect.rank).
    love.graphics.setFont(fonts.small)
    u.chips = SH.famBadges(state)
    for _, b in ipairs(u.chips) do
        local c = ui.TAG_COLOR[b.fam] or IVORY
        local held = b.n > 0
        local focused = u.focus == b.key
        if held then
            love.graphics.setColor(c[1], c[2], c[3], 0.2 * fade)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
        end
        if focused then
            love.graphics.setColor(c[1], c[2], c[3], fade)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 4, 4)
            love.graphics.setLineWidth(1)
        end
        if state.water and Families.inWater(state.water, b.fam) then   -- (in the water: a wave along its foot)
            love.graphics.setColor(c[1], c[2], c[3], 0.85 * fade)
            local pts = {}
            for k = 0, 12 do
                local wx = b.x + 4 + (b.w - 8) * k / 12
                pts[#pts + 1] = wx
                pts[#pts + 1] = b.y + b.h + 3 + math.sin(k * 1.3 + now() * 3) * 1.5
            end
            love.graphics.line(pts)
        end
        -- Its short name at the left, its count at the right in ivory: run
        -- together they read as one word ("LIGO", "SHE0").
        if not held then
            ui.drawGems(b.fam, 1, math.floor(b.x + (b.w - ui.GEM) / 2), math.floor(b.y + b.h / 2), 0.7 * fade)
        else
            local name, count = SH.famLabel(b.fam), tostring(b.n)
            local nx, cx, kx = SH.famBadgeText(b.w, Say.width(fonts.small, name), Say.width(fonts.small, count))
            love.graphics.setColor(c[1], c[2], c[3], fade)
            Say.print(name, b.x + nx, b.y + 2, 0, kx, 1)
            love.graphics.setColor(tint(IVORY, fade))
            Say.print(count, b.x + cx, b.y + 2)
            for k, step in ipairs(Families.RANK_STEPS) do
                local px = b.x + 6 + (k - 1) * 8                   -- (three pips under the name: 2, 4, 6)
                local py = b.y + b.h - 7
                if b.n >= step then
                    love.graphics.setColor(c[1], c[2], c[3], fade)
                    love.graphics.rectangle("fill", px, py, 4, 4)
                else
                    love.graphics.setColor(c[1], c[2], c[3], 0.4 * fade)
                    love.graphics.rectangle("line", px + 0.5, py + 0.5, 3, 3)
                end
            end
        end
    end

end

-- The run's trophies as cards, once each, in the order first taken (a
-- deepened one as its deepened card): YOUR BODY's row.
function ui.trophyIds(state)
    local T = require("trophies")
    local out, at = {}, {}
    for _, cardId in ipairs(T.list(state)) do
        local id = T.parse(cardId)
        if id then
            local want = (T.level(state, id) >= 2) and ("trophy:" .. id .. ":deep") or ("trophy:" .. id)
            if not at[id] then at[id] = true; out[#out + 1] = want end
        end
    end
    return out
end

-- The stat pick's body's side: it arrives as the shop's does.
-- (Its openness: the creature window's, ui.win. focus: the key a fanned
-- part brings to the front; fams: its family badges inspectable too, YOUR
-- BODY's.) Returns its places. (A trophy is drawn on no creature: the
-- owner's pick, 2026-12-07; its icon is on the pick's card and YOUR BODY.)
function ui.drawBodySide(state, preview, focus, fams)
    local px, py, sc, wx, wy, e = SH.creatureAt(state)
    local fade = math.max(0, math.min(1, (e - 0.55) / 0.45))
    local E = SH.bodyLayout(state, {}, focus)
    if fams then for _, b in ipairs(SH.famBadges(state)) do E[#E + 1] = b end end
    SH.drawBody(state, E, px, py, sc, wx, wy, e, fade, nil, nil, preview)
    if fade < 0.99 then return E end
    for _, el in ipairs(E) do
        if el.kind == "body" then
            local id = el.id
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function()
                return Inspect.card(state, id, Pool.tier(state, id), state.variants and state.variants[id])
            end)
        elseif el.kind == "slot" then
            local slot = el.slot
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function() return Inspect.part(state, slot) end)
        elseif el.kind == "rank" then
            local fam, n = el.fam, el.n
            ui.inspectable(el.key, el.x, el.y, el.w, el.h, function() return Inspect.rank(fam, n, nil, state.creatureId) end)
        end
    end
    return E
end

-- The creature window the shop and the stat pick show, on the left (the
-- owner, 2026-12-03: "it should have the same creature window that the shop
-- has"): the creature, its parts and their cards, its stats and its family
-- badges, every one inspectable; on the right, the stat buffs taken.
-- YOUR BODY's stat buffs: columns wide enough for the longest name with its
-- count (at two columns of 220 the neighbours ran together).
ui.BUFFS = { cols = 3, pitch = 240 }

function ui.drawBody(state)
    local SB = require("statbuffs")
    local B = ui.body
    love.graphics.setColor(BG[1], BG[2], BG[3], 1)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    local cur = B.entries[B.focus]
    local E = ui.drawBodySide(state, nil, cur and cur.key, true)
    -- The right: the heading, then the stat buffs.
    local rx0 = SH.PANEL_X + 20
    local rw = VIEW_W - rx0 - 20
    love.graphics.setFont(fonts.big)
    ui.heading(Lang.t("body.title"), rx0, 26, rw, IVORY, AMBER, 2)
    local rx, ry = rx0 + 20, 112
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(MINT, 0.9))
    Say.print("STAT BUFFS", rx, ry)
    ry = ry + 34
    local any, col = false, 0
    for _, kind in ipairs(SB.ORDER) do
        local n = SB.count(state, kind)
        if n > 0 then
            any = true
            local bx, by = rx + col * ui.BUFFS.pitch, ry
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(MINT, 1))
            local label = SB.name(SB.def(kind, state)):upper() .. ((n > 1) and (" x" .. n) or "")
            Say.print(label, bx, by)
            local info = function() return Inspect.stat(kind, n, false, state) end
            E[#E + 1] = { key = "stat:" .. kind, x = bx - 4, y = by - 4, w = Say.width(fonts.small, label) + 8,
                h = Say.height(fonts.small) + 8, info = info }
            ui.inspectable("stat:" .. kind, bx - 4, by - 4, Say.width(fonts.small, label) + 8, Say.height(fonts.small) + 8, info)
            col = col + 1
            if col == ui.BUFFS.cols then col, ry = 0, ry + 30 end
        end
    end
    if not any then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.4))
        Say.print("NONE YET: SKIP A PICK TO TAKE ONE", rx, ry)
    end
    if col ~= 0 or not any then ry = ry + 30 end
    -- The boss trophies (trophies.lua): a row of their icons, each
    -- inspectable as a card (on no creature: the owner's pick, 2026-12-07).
    ry = ry + 10
    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(AMBER, 0.9))
    Say.print(Lang.t("body.trophies"), rx, ry)
    ry = ry + 34
    local shown = ui.trophyIds(state)
    if #shown == 0 then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.4))
        Say.print(Lang.t("body.no_trophies"), rx, ry)
        ry = ry + 30
    else
        local size, pitch = 40, 48
        local perRow = math.max(1, math.floor((rw - 20) / pitch))
        for i, id in ipairs(shown) do
            local bx = rx + ((i - 1) % perRow) * pitch
            local by = ry + math.floor((i - 1) / perRow) * pitch
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
            love.graphics.rectangle("fill", bx, by, size, size, 3, 3)
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            love.graphics.rectangle("line", bx + 0.5, by + 0.5, size - 1, size - 1, 3, 3)
            love.graphics.push()
            love.graphics.translate(bx + size / 2, by + size / 2)
            love.graphics.scale((size - 4) / 52, (size - 4) / 52)
            drawItemIconPlain(state, id, 0, 0, 1)
            love.graphics.pop()
            if Pool.def(id).deep then
                love.graphics.setFont(fonts.small)
                love.graphics.setColor(tint(AMBER, 1))
                Say.printf(Lang.t("body.trophy_deep"), bx, by + size - 14, size - 3, "right")
            end
            local key = "trophy:" .. i
            local info = function() return Inspect.card(state, id, 1) end
            E[#E + 1] = { key = key, x = bx, y = by, w = size, h = size, info = info }
            ui.inspectable(key, bx, by, size, size, info)
        end
        ry = ry + math.ceil(#shown / perRow) * pitch
    end
    -- What is in focus is read out here, below them, not over the window.
    ui.insp.anchor = { x = rx - 12, y = ry + 24, w = 0, h = 0, bottom = VIEW_H - 46 }
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    Say.printf((app.lastDevice ~= "gamepad") and Lang.t("body.hint_keys") or Lang.t("body.hint_pad", { back = prompts().back }),
        rx0, VIEW_H - 40, rw, "center")
    -- The focus follows a mouse that moves (a still one leaves the pad's).
    local mx, my = love.mouse.getPosition()
    if B.mx and (mx ~= B.mx or my ~= B.my) then
        local vx, vy = SH.viewPoint(mx, my)
        for i, e in ipairs(E) do
            if vx >= e.x and vx <= e.x + e.w and vy >= e.y and vy <= e.y + e.h then B.focus = i; break end
        end
    end
    B.mx, B.my = mx, my
    B.entries = E
    if B.focus > #E then B.focus = math.max(1, #E) end
    ui.insp.padKey = E[B.focus] and E[B.focus].key or nil
end

-- Whether a route's theme in shop s cannot stand beside its water's name.
function SH.routeBelow(s)
    for i, tide in ipairs(s.tides or {}) do
        local route = s.routes and s.routes[i] and Waves.THEMES[s.routes[i]]
        if route and 32 + Say.width(fonts.hud, ui.TIDES.name(tide)) + 10 + Say.width(fonts.small, Waves.themeName(s.routes[i])) > SH.TIDE_W - 10 then
            return true
        end
    end
    return false
end

function ui.drawShop(state)
    SH.sync()
    local s, Shop = state.shop, Game.Shop
    if not s then return end
    if not SH.colors then
        Inspect.colors({ ivory = IVORY, dim = { 0.6, 0.64, 0.7 }, mint = MINT, amber = AMBER, coral = CORAL,
            family = ui.TAG_COLOR, variant = fx.VARIANT_COLOR })
        SH.colors = true
    end
    local u = SH.ui
    local px, py, sc, wx, wy, e = SH.creatureAt(state)             -- (the creature window's: ui.win)
    local fade = math.max(0, math.min(1, (e - 0.55) / 0.45))      -- the slots and words arrive last
    local ks = SH.openness()
    local es = ks * ks * (3 - 2 * ks)                             -- (the shop's own side: it slides in and out)
    local slide = (1 - es) * 520                                  -- the shop's side slides in from the right
    ui.backdrop("draft", 0.9 * math.max(e, es))
    local ew = e                                                  -- (the body's side: the window's)
    e = math.min(e, es)                                           -- (open: both)
    local E = SH.layout(state)
    local h = u.drag and u.drag.held or u.held
    local T = h and SH.targets(state, h)
    -- What can be inspected (the mouse's tooltip; I, or a pad's Y / Triangle,
    -- for the focused one), once the shop is in and nothing is in hand.
    if e >= 0.99 and not h then
        for _, el in ipairs(E) do
            local info
            if el.kind == "offer" then
                local id, tier, v = s.offers[el.i], s.tiers[el.i] or 1, s.variants[el.i]
                info = function() return Inspect.card(state, id, tier, v) end
            elseif el.kind == "body" then
                local id = el.id
                info = function()
                    local f = require("fuse").ofCard(state, id)
                    if f then return Inspect.fusion(state, f) end
                    return Inspect.card(state, id, Pool.tier(state, id), state.variants and state.variants[id])
                end
            elseif el.kind == "tray" then
                local rec = state.tray and state.tray[el.n]
                if rec then info = function() return Inspect.card(state, rec.id, rec.tier or 1, rec.variant) end end
            elseif el.kind == "slot" then
                local slot = el.slot
                info = function() return Inspect.part(state, slot) end
            end
            if info then ui.inspectable(el.key, el.x, el.y, el.w, el.h, info) end
        end
        if ui.insp.padOn then ui.insp.padKey = u.focus end
    end
    local motion = not app.settings.reducedMotion
    local t = now()

    -- (An offer in focus, or in hand: what it would make of the stats, lit
    -- beside them as a stat pick's are; its damage "10 > 12/HIT".)
    local preview = SH.offerPreview(state, (h and h.from == "offer") and h.key or (not h and u.focus) or nil)
    SH.drawBody(state, E, px, py, sc, wx, wy, ew, fade, T, h, preview)
    SH.drawLastWave(state, fade)                                  -- (the wave just played's damage: W78)

    -- The right: the shop (it slides in and out).
    love.graphics.push()
    love.graphics.translate(slide, 0)
    local purse = state.purse or 0
    love.graphics.setFont(fonts.mid)
    if s.spoils then
        local boss = (s.from and Boss.DEFS[s.from]) and Boss.name(s.from) or s.from or Lang.t("shop.the_boss")
        ui.heading(Lang.upper(Lang.t("shop.head.boss", { boss = boss })), SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, AMBER, CORAL, 3)
    elseif s.molt then
        ui.heading(Lang.t("molt.title"), SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, MINT, AMBER, 3)
    else
        ui.heading(Lang.t("shop.head.wave", { wave = state.wave }), SH.PANEL_X, 18, SH.VR - SH.PANEL_X - 150, AMBER, CORAL, 3)
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.7))
    local sub = Lang.t("shop.sub.spend")
    if s.spoils then
        sub = Lang.t(s.taken and "shop.sub.spoils_taken" or "shop.sub.spoils")
    elseif s.molt then
        local parts
        for _, slot in ipairs(s.molt) do
            local part = Lang.upper(SH.Body.name(slot))
            parts = parts and Lang.t("molt.parts.join", { head = parts, tail = part }) or part
        end
        sub = Lang.t("shop.sub.grew", { parts = parts or "" })
    elseif (state.tierUp or 0) > 0 then
        sub = Lang.t("shop.sub.tier_up")
    end
    local frees = state.freeUpgrades or 0
    if frees > 0 and not s.spoils then
        -- the Blood Tide's free upgrade, kept: pick a grown card to spend it
        love.graphics.setColor(tint(MINT, 0.8 + 0.2 * ui.wave(3)))
        sub = Lang.t("shop.sub.free_upgrades", { count = frees })
    end
    Say.printf(sub, SH.PANEL_X, 48, SH.VR - SH.PANEL_X - 150, "center")
    drawHudIcon(hudIconName("meat", "scrap"), SH.VR - 120, 34, 1)
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    local shown = tostring(math.floor(SH.ui.purseShown or purse))
    SH.sprung("purse", SH.VR - 104 + Say.width(fonts.mid, shown) / 2, 34, function()
        Say.print(shown, SH.VR - 104, 34 - Say.height(fonts.mid) / 2)
    end)
    -- The offers.
    local n = #s.offers
    if n == 0 and not s.spoils then
        love.graphics.setFont(fonts.mid)
        love.graphics.setColor(tint(IVORY, 0.45))
        Say.printf(Lang.t("shop.sold_out"), SH.PANEL_X, SH.OFFER_Y + 50, SH.VR - SH.PANEL_X, "center")
    end
    for _, el in ipairs(E) do
        if el.kind == "offer" then
            local i = el.i
            local id, tier, v = s.offers[i], s.tiers[i] or 1, s.variants[i]
            local price = Shop.offerPrice(state, i)
            local afford = purse >= price
            local carried = h and h.key == el.key
            local focused = u.focus == el.key
            local back = motion and ui.back(((now() - (u.inT0 or 0)) - 0.25 - (i - 1) * 0.07) / 0.32) or 1
            local dy = (1 - back) * 260 - (focused and 6 or 0)
            if carried then
                love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.6)
                love.graphics.rectangle("line", el.x + 2, el.y + 2, el.w - 4, el.h - 4, 6, 6)
            else
                local ox, oy = el.x + SH.shake(el.key), el.y
                if u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15 then
                    local k = (now() - u.fly.t0) / 0.15
                    ox, oy = u.fly.x - slide + (el.x - u.fly.x + slide) * k, u.fly.y + (el.y - u.fly.y) * k
                end
                local part = SH.Body.slot(id)
                SH.drawCard(state, el.key, id, tier, v, ox, oy, el.w, el.h,
                    Lang.upper(SH.Body.name(part or "MAW")), ui.TAG_COLOR[Families.of(id)],
                    { dy = dy, dim = afford and 0 or 0.4, lift = focused and 0.6 or 0.25, sc = focused and 1.05 or 1 })
            end
            -- A card that, grown, would pair with one in its part (the owner,
            -- 2026-12-04: "some kind of indication of which parts create
            -- fusions together"): amber dashes crawl round it; in focus, a
            -- line runs from it to the card it pairs with (after the panel's
            -- shift: below), and its pane names both and the duo.
            local pair = (not carried) and require("fuse").mark(state, id, v)
            if pair then
                ui.tip("fusion")
                local x0, y0, x1, y1 = el.x - 5, el.y + dy - 5, el.x + el.w + 5, el.y + dy + el.h + 5
                local crawl = fx.tellCrawl(now(), 1)
                love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], motion and (0.75 + 0.25 * ui.wave(3)) or 1)
                fx.tellLine(x0, y0, x1, y0, 3, 2, crawl)
                fx.tellLine(x1, y0, x1, y1, 3, 2, crawl)
                fx.tellLine(x1, y1, x0, y1, 3, 2, crawl)
                fx.tellLine(x0, y1, x0, y0, 3, 2, crawl)
                if focused then u.fuseLink = { x = el.x + el.w / 2 + slide, y = el.y + dy + el.h / 2, partner = pair.partner } end
            end
            -- Its price.
            local ty = el.y + el.h + 6 + math.max(0, dy)
            ui.button(afford and "normal" or "disabled", el.x + 12, ty, el.w - 24, SH.TAG_H)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(afford and AMBER or IVORY, afford and 1 or 0.55))
            local gift = (s.gifts and (s.gifts[i] or 0) > 0) and " +I" or ""
            Say.printf((s.spoils and Lang.t("shop.free") or price) .. gift, el.x + 12, ty + (SH.TAG_H - Say.height(fonts.small)) / 2 + (fonts.pixel and 1 or 0),
                el.w - 24, "center")
        end
    end
    love.graphics.pop()
    -- The focused offer's line to the grown card it would fuse with.
    local link = u.fuseLink
    u.fuseLink = nil
    if link then
        local pe = SH.find(E, "card:" .. link.partner)
        if pe then
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.85)
            fx.tellLine(link.x, link.y, pe.x + pe.w / 2, pe.y + pe.h / 2, 2, 2, fx.tellCrawl(now(), -1))
        end
    end

    -- The panel: what is in focus (or under the mouse) does.
    local shown = SH.find(E, u.focus)
    u.famShown = nil                                       -- (set below for a family badge: drawBody lights its cards)
    if app.lastDevice ~= "gamepad" and now() - (ui.mouseAt or -9) < 3 and ui.mouseView and not u.held then
        local mv = ui.mouseView
        for _, c in ipairs(u.chips or {}) do
            if mv[1] >= c.x and mv[1] <= c.x + c.w and mv[2] >= c.y and mv[2] <= c.y + c.h then shown = c end
        end
    end
    if u.drag then
        shown = SH.find(E, u.drag.held.key) or shown
    elseif u.held then
        shown = SH.find(E, u.held.key) or shown
    end
    love.graphics.push()
    love.graphics.translate(slide, 0)
    if shown and shown.kind == "rank" then u.famShown = shown.fam end
    local lay = SH.paneLayout(state, shown, (u.held or u.drag) and true or false)
    -- (Grown, or with a column beside it: drawn after what it lies over.)
    local over = lay.h > SH.PANE_H or lay.side ~= nil
    u.paneBottom, u.sideBottom = SH.PANE_Y + lay.h, lay.side and (SH.sideY(lay) + lay.side) or 0
    ui.tipHidden = lay.below                               -- (that column takes the tip's band: it waits)
    if not over then SH.drawPane(state, lay) end
    -- The tray, SELL, REROLL, BANISH, MEND.
    love.graphics.setFont(fonts.small)
    for _, el in ipairs(E) do
        local sq = (el.kind == "sell" or el.kind == "btn" or el.kind == "tide" or el.kind == "onward" or el.kind == "grow")
            and SH.squash(el.key) or 1
        if sq ~= 1 then
            love.graphics.push()
            love.graphics.translate(el.x + el.w / 2, el.y + el.h / 2)
            love.graphics.scale(sq, sq)
            love.graphics.translate(-(el.x + el.w / 2), -(el.y + el.h / 2))
        end
        if el.kind == "tray" then
            -- (The tray and SELL keep their places but stay quiet until there
            -- is something there, a card is carried that may go there, or
            -- they are in focus: the owner, 2026-12-05.)
            local rec = state.tray and state.tray[el.n]
            local hot = T and T["tray" .. el.n]
            local awake = rec or hot or u.focus == el.key
            if awake then
                love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.6)
                love.graphics.rectangle("fill", el.x, el.y, el.w, el.h, 6, 6)
            end
            love.graphics.setColor(RULE[1], RULE[2], RULE[3], awake and 0.8 or 0.3)
            love.graphics.rectangle("line", el.x + 1, el.y + 1, el.w - 2, el.h - 2, 6, 6)
            if rec and not (h and h.key == el.key) then
                local ox, oy = el.x + SH.shake(el.key), el.y
                if u.fly and u.fly.key == el.key and (now() - u.fly.t0) < 0.15 then
                    local k = (now() - u.fly.t0) / 0.15
                    ox, oy = u.fly.x - slide + (el.x - u.fly.x + slide) * k, u.fly.y + (el.y - u.fly.y) * k
                end
                SH.drawCard(state, el.key, rec.id, rec.tier or 1, rec.variant, ox, oy, el.w, el.h,
                    Lang.t("shop.tray"), IVORY, {})
            else
                love.graphics.setColor(tint(IVORY, awake and 0.55 or 0.3))
                Say.printf(Lang.t("shop.tray"), el.x, el.y + el.h / 2 - 8, el.w, "center")
            end
            if hot then ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.5 + 0.3 * ui.wave(4)) end
        elseif el.kind == "sell" then
            local hot = T and T.sell
            local awake = hot or u.focus == el.key
            if awake then
                love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], hot and 0.22 or 0.1)
                love.graphics.rectangle("fill", el.x + SH.shake(el.key), el.y, el.w, el.h, 6, 6)
                love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
                love.graphics.setLineWidth(2)
            else
                love.graphics.setColor(RULE[1], RULE[2], RULE[3], 0.3)
            end
            love.graphics.rectangle("line", el.x + 1 + SH.shake(el.key), el.y + 1, el.w - 2, el.h - 2, 6, 6)
            love.graphics.setLineWidth(1)
            love.graphics.setFont(fonts.hud)
            if awake then love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 1)
            else love.graphics.setColor(tint(IVORY, 0.3)) end
            Say.printf(Lang.t("shop.sell"), el.x, el.y + el.h / 2 - Say.height(fonts.hud) / 2, el.w, "center")
            if hot then ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.5 + 0.3 * ui.wave(4)) end
        elseif el.kind == "grow" then                         -- the Den's GROW: banked levels glowing
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x + SH.shake(el.key), el.y, el.w, el.h)
            ui.lumenRim(el.x + el.w / 2, el.y + el.h / 2, el.w, el.h, 0.45 + 0.35 * ui.wave(3))
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(MINT, 1))
            local nb = state.levelsBanked or 0
            Say.printf(Lang.t("shop.grow", { n = nb }), el.x + SH.shake(el.key),
                el.y + (el.h - Say.height(fonts.small)) / 2 + (fonts.pixel and 1 or 0), el.w, "center")
        elseif el.kind == "btn" then
            local rc, mc = Shop.rerollCost(state), Shop.mendCost(state)
            local okb, label
            if el.key == "reroll" then
                okb, label = purse >= rc and n > 0, Lang.t("shop.reroll", { cost = rc })
            elseif el.key == "banish" then
                okb, label = (state.banishes or 0) > 0 and n > 0, Lang.t("shop.banish", { n = state.banishes or 0 })
            else
                okb, label = mc ~= nil and purse >= mc, mc and Lang.t("shop.mend", { cost = mc }) or Lang.t("shop.mend_whole")
            end
            local focused = u.focus == el.key
            ui.button((not okb) and "disabled" or (focused and "focus" or "normal"), el.x + SH.shake(el.key), el.y, el.w, el.h)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(IVORY, okb and 1 or 0.6))
            ui.fitPrintf(label, el.x + SH.shake(el.key) + 3, el.y + (el.h - Say.height(fonts.small)) / 2 + (fonts.pixel and 1 or 0), el.w - 6, "center")
        elseif el.kind == "tide" then
            local def = ui.TIDES.DEFS[s.tides[el.i]]
            local ramp = ui.LUMEN[def.lamp]
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x, el.y, el.w, el.h)
            ui.drawOrb(ramp, el.x + 10, el.y + 8)
            local routeName = s.routes and s.routes[el.i] and Waves.THEMES[s.routes[el.i]] and Waves.themeName(s.routes[el.i])
            local routeW = (routeName and not SH.routeBelow(s)) and (Say.width(fonts.small, routeName) + 18) or 0
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(ramp[3][1], ramp[3][2], ramp[3][3], 1)
            ui.fitPrintf(ui.TIDES.name(s.tides[el.i]), el.x + 32, el.y + 6, el.w - 42 - routeW, "left")   -- (a longer name is squeezed clear of the route's)
            love.graphics.setFont(fonts.small)
            local fhh = Say.height(fonts.small)
            -- Before a themed wave each water is a route: its theme on the
            -- title's row (the owner's pick, 2026-12-04).
            -- A theme too long for the title's row at full size takes the
            -- row under it, on both cards alike (SH.routeBelow).
            local route = s.routes and s.routes[el.i] and Waves.THEMES[s.routes[el.i]]
            local below = SH.routeBelow(s)
            if route then
                love.graphics.setColor(tint(AMBER, 1))
                local rn = Waves.themeName(s.routes[el.i])
                if below then Say.print(rn, el.x + 32, el.y + 29)
                else Say.print(rn, el.x + el.w - 10 - Say.width(fonts.small, rn), el.y + 10) end
            end
            local danger = Lang.t("tide.line.danger", { danger = ui.TIDES.dangerShort(s.tides[el.i]) })
            local reward = select(2, ui.tideReward(s.tides[el.i]))
            local dy = below and 52 or 34
            -- (A translation's longer lines are squeezed evenly until both fit the card.)
            local function nlines(text, k) return #select(2, Say.wrap(fonts.small, text, (el.w - 16) / k)) end
            local sq2, room = 1, el.h - dy - (below and 1 or 6) - 6
            while (nlines(danger, sq2) + nlines(reward, sq2)) * fhh * sq2 > room and sq2 > ui.MIN_FIT do sq2 = math.max(ui.MIN_FIT, sq2 - 0.04) end
            local dl = nlines(danger, sq2)
            if sq2 < 1 then
                love.graphics.push()
                love.graphics.translate(el.x + 8, el.y + dy)
                love.graphics.scale(sq2, sq2)
            end
            local ox, oy, lw = (sq2 < 1) and 0 or el.x + 8, (sq2 < 1) and 0 or el.y + dy, (el.w - 16) / sq2
            love.graphics.setColor(tint(CORAL, 0.95))
            Say.printf(danger, ox, oy, lw, "left")
            love.graphics.setColor(tint(MINT, 0.95))
            Say.printf(reward, ox, oy + (below and 1 or 6) + dl * fhh, lw, "left")
            if sq2 < 1 then love.graphics.pop() end
        elseif el.kind == "onward" then
            local focused = u.focus == el.key
            ui.button(focused and "focus" or "normal", el.x, el.y, el.w, el.h)
            love.graphics.setFont(fonts.hud)
            love.graphics.setColor(tint(s.taken and MINT or IVORY, s.taken and 1 or 0.8))
            Say.printf(Lang.t(s.taken and "pane.onward.go_on" or "pane.onward.take_nothing"), el.x, el.y + el.h / 2 - Say.height(fonts.hud) / 2,
                el.w, "center")
        end
        if sq ~= 1 then love.graphics.pop() end
    end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.5))
    if not s.spoils then
        Say.printf(Lang.t(s.routes and "shop.next_route" or "shop.next_water"),
            SH.PANEL_X, SH.TIDE_Y - SH.TIDE_HEAD, SH.VR - SH.PANEL_X, "center")
    end
    if over then SH.drawPane(state, lay) end
    SH.drawMolt(state)                                     -- (a molt's shop: its moment, over the creature)
    love.graphics.pop()

    -- Where a held card can go: lit. The focus: the jellyfish lights.
    if T then
        for _, slot in ipairs(SH.Body.ORDER) do
            if T["slot:" .. slot] then
                local x, y, w, hh = SH.partRect(state, slot)
                ui.lumenRim(x + w / 2, y + hh / 2, w, hh, 0.5 + 0.3 * ui.wave(4))
            end
        end
    end
    local f = SH.find(E, u.focus)
    if f and not u.drag and e >= 0.85 and not SH.paneOver(lay, f) then   -- (no rim over the panel's text)
        local fx0 = (f.kind == "offer" or f.kind == "tray" or f.kind == "sell" or f.kind == "btn" or f.kind == "tide"
            or f.kind == "onward") and slide or 0
        ui.lumenRim(f.x + f.w / 2 + fx0, f.y + f.h / 2, f.w, f.h, 0.9)
    end
    -- The card in hand: over where it would go (keys and pad), or under the
    -- mouse, tilting as it moves.
    local carry = u.drag and u.drag.held or u.held
    if carry then
        local id, tier, v = SH.heldCard(state, carry)
        local cw, ch = SH.OFFER_W, SH.OFFER_H
        local x, y, rot
        if u.drag then
            x, y, rot = u.drag.x, u.drag.y, u.drag.rot or 0
            u.drag.rot = (u.drag.rot or 0) * 0.85
        else
            local at = f or SH.find(E, carry.key)
            x, y = at.x + at.w / 2 - cw / 2, at.y - ch * 0.35
            rot = motion and 0.06 * math.sin(t * 3) or 0
        end
        local part = SH.Body.slot(id)
        SH.drawCard(state, "held", id, tier, v, x, y, cw, ch, Lang.upper(SH.Body.name(part or "MAW")),
            ui.TAG_COLOR[Families.of(id)], { rot = rot, sc = 1.08, lift = 1 })
    end
end

-- For love.update: the swim in place, the stick and D-pad, and the swim out
-- (when it ends, the wave begins).
function ui.shopUpdate(dt, padX, padY)
    if not (app.game and app.game.shop) then return end
    SH.sync()
    fx.inPlace = 260                                   -- the rig swims as if at speed (fx.stepRig)
    local u = SH.ui
    if u.out and now() - u.out.t0 >= SH.OUT_TIME then
        local i = u.out.tide
        u.out = nil
        app.game:shopLeave(i)
        return
    end
    if not SH.busy() then SH.updateNav(dt, padX, padY) end
    -- The purse counts to its value (a run's first shop starts where it is;
    -- later ones count the wave's meat in), a click a step, climbing in pitch
    -- as it gains and falling as it spends (the polish plan B6, E17).
    local purse = app.game.purse or 0
    if u.purseFor ~= app.game.run then u.purseShown, u.purseFor = purse, app.game.run end
    if u.purseShown ~= purse then
        local diff = purse - u.purseShown
        local step = math.max(1, math.floor(math.abs(diff) * math.min(1, dt * 10) + 0.5))
        u.purseShown = u.purseShown + ((diff > 0) and math.min(step, diff) or math.max(-step, diff))
        u.purseTick = (u.purseTick or 0) - dt
        if u.purseTick <= 0 then
            u.purseTick, u.purseSteps = 0.045, (u.purseSteps or 0) + 1
            local pitch = (diff > 0) and math.min(2.2, 1.1 + 0.06 * u.purseSteps) or math.max(0.6, 1.1 - 0.04 * u.purseSteps)
            Sound.play("hit", pitch)
            SH.poke("purse", 0.6)
        end
    else
        u.purseSteps = 0
    end
end
function ui.shopHolding() return SH.ui.held ~= nil end

return {}
