-- Reef Reaper -- fitting a translation's longer text into the room a label
-- was drawn for (lang/README.md, "Fit"). Pure measuring, no drawing: the
-- caller (ui_kit.lua ui.fitPrintf, ui.fitBlock) draws what these decide.
-- font: anything with getWidth(text) and getHeight() (Say.width / Say.height
-- are used, so a CJK or shaped language measures as it draws).

local Say = require("say")
local Lang = require("lang")

local Fit = { MIN_FIT = 0.62, STEP = 0.04 }

-- The squeeze (1 when the text fits) a one-line text takes to fit w in font.
function Fit.k(font, text, w)
    local tw = Say.width(font, text)
    if tw <= w or tw <= 0 then return 1 end
    return math.max(Fit.MIN_FIT, w / tw)
end

-- text cut to fit w at scale k: the letters it keeps, then "...".
function Fit.cut(font, text, w, k)
    k = k or 1
    if Say.width(font, text) * k <= w then return text end
    local letters = {}
    for ch in text:gmatch(Lang.UTF8) do letters[#letters + 1] = ch end
    while #letters > 1 do
        letters[#letters] = nil
        local s = table.concat(letters):gsub("%s+$", "") .. "..."
        if Say.width(font, s) * k <= w then return s end
    end
    return text
end

-- A note that must stay on one line (a card's footnote) in a room w wide:
-- its full text when squeezing it to the floor holds it, else its short form
-- (a rank's "BLOOD 2" for "BLOOD 2: BLOOD FRENZY") under the same rule, else
-- whichever is left, to be cut. Returns the text to draw (ui.fitPrintf
-- squeezes or cuts it) and which it is: "full", "short" or "cut".
function Fit.note(font, full, short, w)
    local function holds(s) return Say.width(font, s) * Fit.MIN_FIT <= w end
    if holds(full) then return full, "full" end
    if short and holds(short) then return short, "short" end
    return short or full, "cut"
end

-- Text in a box w wide, h tall: returns k (the squeeze, 1 when it wraps to
-- fit as it is), its wrapped lines at that squeeze, and the text to draw
-- (cut at its last whole line with "..." when even the least squeeze does
-- not hold it).
function Fit.block(font, text, w, h)
    local lh = Say.height(font)
    local function wrapped(k) local _, l = Say.wrap(font, text, w / k); return l end
    local k, lines = 1, wrapped(1)
    while #lines * lh * k > h + 0.5 and k > Fit.MIN_FIT do
        k = math.max(Fit.MIN_FIT, k - Fit.STEP)
        lines = wrapped(k)
    end
    local room = math.max(1, math.floor((h + 0.5) / (lh * k)))
    if #lines > room then
        local keep = {}
        for i = 1, room do keep[i] = lines[i] end
        keep[room] = Fit.cut(font, (keep[room]:gsub("%s+$", "")) .. "...", w / k, 1)
        return k, keep, table.concat(keep, "\n")
    end
    return k, lines, text
end

return Fit
