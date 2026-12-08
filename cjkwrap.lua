-- Reef Reaper -- line wrapping for Chinese and Japanese (localisation L4,
-- 2026-12-05). LOVE 11.5 breaks unspaced text between any two characters, so
-- a line can start with a full stop or end with an opening bracket, and a line
-- holding one space breaks back at it. This wrapper breaks:
--   - between CJK characters, and between a CJK character and anything else;
--   - after spaces; Latin words, numbers and "25%" stay whole;
--   - never before a character that may not start a line (closing marks,
--     full stops, Japanese small kana and the long vowel mark), nor after one
--     that may not end it (opening brackets, currency signs), nor inside a
--     pair of dashes or ellipses ("kinsoku");
--   - a piece wider than the line on its own is cut between its characters,
--     keeping those rules where any cut can.
-- Korean wraps at spaces (its syllables count as letters here).
-- Pure Lua: widths come from the font (anything with :getWidth) or a function.

local Wrap = {}

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"

local function codepoint(ch)
    local a, b, c, d = ch:byte(1, 4)
    if a < 128 then return a end
    if a < 224 then return (a - 192) * 64 + (b - 128) end
    if a < 240 then return (a - 224) * 4096 + (b - 128) * 64 + (c - 128) end
    return (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + (d - 128)
end

local function set(text, into)
    into = into or {}
    for ch in text:gmatch(UTF8) do into[ch] = true end
    return into
end

-- May not start a line (JIS X 4051 and the Chinese punctuation rules).
Wrap.NO_START = set(",.!?:;)]}%、。，．！？：；％‰°′″℃）］｝｠」』】〕〉》〙〗»’”")
set("・･‐゠〜～‼⁇⁈⁉…‥—―ー゛゜ゝゞヽヾ々〻", Wrap.NO_START)
set("ぁぃぅぇぉっゃゅょゎゕゖァィゥェォッャュョヮヵヶ", Wrap.NO_START)
set("ㇰㇱㇲㇳㇴㇵㇶㇷㇸㇹㇺㇻㇼㇽㇾㇿ", Wrap.NO_START)
set("｡｣､ｧｨｩｪｫｬｭｮｯｰﾞﾟ￠", Wrap.NO_START)

-- May not end a line.
Wrap.NO_END = set("([{（［｛｟「『【〔〈《〘〖«‘“〝｢$£¥＄￡￥")

-- Doubled, they are one mark: never parted.
Wrap.PAIRS = set("—―…‥")

-- Characters a line may break beside (Han, kana, bopomofo, CJK and
-- full-width punctuation).
local RANGES = {
    { 0x2E80, 0x2FDF }, { 0x3000, 0x312F }, { 0x3190, 0x4DBF }, { 0x4E00, 0xA4CF },
    { 0xF900, 0xFAFF }, { 0xFE30, 0xFE4F }, { 0xFF00, 0xFFEF }, { 0x20000, 0x3FFFF },
}

function Wrap.isCJK(ch)
    local cp = codepoint(ch)
    if cp < 0x2E80 then return false end
    for _, r in ipairs(RANGES) do
        if cp >= r[1] and cp <= r[2] then return true end
    end
    return false
end

local SPACE = { [" "] = true, ["\t"] = true, ["　"] = true }
local ZWSP, JOINER, NBSP = "\226\128\139", "\226\129\160", "\194\160"

-- Whether a line may not be cut between a and b, even to fit.
local function forbidden(a, b)
    if SPACE[b] then return false end
    return Wrap.NO_START[b] or Wrap.NO_END[a] or (a == b and Wrap.PAIRS[a]) or a == JOINER or b == JOINER
        or false
end

-- Whether a line may end after chars[i].
function Wrap.canBreak(chars, i)
    local a, b = chars[i], chars[i + 1]
    if not b then return true end
    if SPACE[b] then return false end                    -- (the break comes after the spaces)
    if a == ZWSP then return not Wrap.NO_START[b] end
    if SPACE[a] then
        local k = i
        while k > 1 and SPACE[chars[k]] do k = k - 1 end
        return not (Wrap.NO_START[b] and Wrap.isCJK(b)) and not Wrap.NO_END[chars[k]]
    end
    if forbidden(a, b) or a == NBSP or b == NBSP then return false end
    return Wrap.isCJK(a) or Wrap.isCJK(b) or Wrap.PAIRS[a] ~= nil or Wrap.PAIRS[b] ~= nil
end

local function measurer(font)
    if type(font) == "function" then return font end
    return function(s) return font:getWidth(s) end
end

-- One hard line (no newlines) into out, each line no wider than limit where
-- the rules allow.
local function wrapHard(text, limit, measure, out)
    local chars = {}
    for ch in text:gmatch(UTF8) do chars[#chars + 1] = ch end
    local n = #chars
    if n == 0 then
        out[#out + 1] = ""
        return
    end
    local function piece(a, b)                           -- chars a..b without trailing spaces
        while b >= a and (SPACE[chars[b]] or chars[b] == ZWSP) do b = b - 1 end
        return (table.concat(chars, "", a, b))
    end
    local a = 1
    while a <= n do
        local cut = nil
        for i = a, n do
            if Wrap.canBreak(chars, i) then
                if measure(piece(a, i)) > limit then break end
                cut = i
            end
        end
        if not cut then                                  -- one piece wider than the line
            local fit = a
            while fit < n and measure(piece(a, fit + 1)) <= limit do fit = fit + 1 end
            cut = fit
            while cut > a and chars[cut + 1] and forbidden(chars[cut], chars[cut + 1]) do cut = cut - 1 end
            if chars[cut + 1] and forbidden(chars[cut], chars[cut + 1]) then cut = fit end
        end
        out[#out + 1] = piece(a, cut)
        a = cut + 1
        while a <= n and (SPACE[chars[a]] or chars[a] == ZWSP) do a = a + 1 end
    end
end

-- text wrapped to limit, as Font:getWrap returns it: the widest line's width,
-- and the lines. font: a LOVE Font (or anything with :getWidth), or a
-- function from a string to its width.
function Wrap.getWrap(font, text, limit)
    local measure = measurer(font)
    local lines = {}
    for hard in (tostring(text):gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
        wrapHard(hard, limit, measure, lines)
    end
    local widest = 0
    for _, l in ipairs(lines) do widest = math.max(widest, measure(l)) end
    return widest, lines
end

-- Stands in for love.graphics.printf for a plain string in the current font:
-- wraps by these rules and prints line by line (justify prints as left).
function Wrap.printf(text, x, y, limit, align, r, sx, sy, ox, oy)
    local g = love.graphics
    local font = g.getFont()
    local _, lines = Wrap.getWrap(font, text, limit)
    local pitch = font:getHeight() * font:getLineHeight()
    g.push()
    g.translate(x or 0, y or 0)
    g.rotate(r or 0)
    g.scale(sx or 1, sy or sx or 1)
    g.translate(-(ox or 0), -(oy or 0))
    for i, line in ipairs(lines) do
        local dx = 0
        if align == "center" then dx = math.floor((limit - font:getWidth(line)) / 2)
        elseif align == "right" then dx = math.floor(limit - font:getWidth(line)) end
        g.print(line, dx, math.floor((i - 1) * pitch))
    end
    g.pop()
end

return Wrap
