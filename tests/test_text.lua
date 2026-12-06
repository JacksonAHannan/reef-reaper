-- text.lua: shaped text behind its switch. The plain parts run everywhere; the
-- shaping ones need tools/shaping/build.ps1's DLLs and fonts (runtime/shaping,
-- or REEF_SHAPING_DIR) and pass without checking where there are none.
-- The strings are test input, not translations.
local Text = require("text")
local utf8 = require("utf8")

local function cps(s) return (Text.flatten(s)) end
local function str(list)
    local out = {}
    for i, c in ipairs(list) do
        out[i] = (c == 0x2066) and "<" or (c == 0x2069) and ">" or utf8.char(c)
    end
    return table.concat(out)
end

local function libsDir()
    local env = os.getenv("REEF_SHAPING_DIR")
    local dir = (env and env ~= "") and env
        or ((love.filesystem.getSource():gsub("[/\\]+$", ""):match("^(.*)[/\\][^/\\]+$") or ".") .. "/runtime/shaping")
    local f = io.open(dir .. "/harfbuzz.dll", "rb")
    if f then f:close(); return dir end
end

-- Runs fn with language code on, if the DLLs are here.
local function shaped(t, code, fn)
    local dir = libsDir()
    if not dir then return end
    local was = Text.dir
    Text.dir = dir
    local ok, err = Text.setLanguage(code)
    t.ok(ok, "shaping starts: " .. tostring(err))
    local done, why = pcall(fn)
    Text.setLanguage(nil)
    Text.dir = was
    if not done then error(why, 0) end
end

-- Where each source character's glyphs start (the leftmost), in a line.
local function places(line)
    local at = {}
    for _, g in ipairs(line.glyphs) do at[g.cp] = math.min(at[g.cp] or 1e9, g.x) end
    return at
end

local function find(P, cp, from)
    for i = from or 1, #P.cps do if P.cps[i] == cp then return i end end
end

return {
    ["off, every call is the font's own"] = function(t)
        t.eq(Text.lang, nil, "off by default")
        local seen = {}
        local font = {
            getWidth = function(_, s) seen[#seen + 1] = s; return 77 end,
            getWrap = function(_, s, w) seen[#seen + 1] = s .. w; return 5, { s } end,
            getHeight = function() return 21 end,
        }
        t.eq(Text.getWidth(font, "AB"), 77)
        t.eq(Text.getHeight(font), 21)
        local w, lines = Text.getWrap(font, "CD", 90)
        t.eq(w, 5); t.eq(lines[1], "CD")
        t.eq(table.concat(seen, ","), "AB,CD90")
    end,

    ["the Private Use patch maps every glyph id and leaves the other tables"] = function(t)
        local function p16(n) return string.char(math.floor(n / 256), n % 256) end
        local function p32(n) return p16(math.floor(n / 65536)) .. p16(n % 65536) end
        -- A tiny font file: a header, two table records, maxp (7 glyphs), cmap.
        local head = p32(0x00010000) .. p16(2) .. p16(0) .. p16(0) .. p16(0)
        local font = head .. "cmap" .. p32(0) .. p32(50) .. p32(4) .. "maxp" .. p32(0) .. p32(44) .. p32(6)
            .. p32(0x00005000) .. p16(7) .. "ABCDEFG"
        local out, n = Text.puaPatch(font)
        t.eq(n, 7)
        local function u16(o) local a, b = out:byte(o + 1, o + 2); return a * 256 + b end
        local function u32(o) return u16(o) * 65536 + u16(o + 2) end
        local at, len = u32(12 + 8), u32(12 + 12)
        t.eq(at % 4, 0, "aligned")
        t.eq(at + len, #out)
        t.eq(u16(at + 12), 12, "format 12")
        t.eq(u32(at + 28), 0xF0000, "from U+F0000")
        t.eq(u32(at + 32), 0xF0006, "to the last glyph")
        t.eq(u32(at + 36), 0, "glyph 0 first")
        t.eq(out:sub(29, #font), font:sub(29), "maxp's record and the table data as they were")
    end,

    ["coloured text flattens to characters and their colours"] = function(t)
        local red = { 1, 0, 0, 1 }
        local c, colors, key = Text.flatten({ { 1, 1, 1, 1 }, "ab", red, "é!" })
        t.eq(#c, 4)
        t.eq(c[3], 0xE9)
        t.eq(colors[4], red)
        t.ok(key ~= "", "the colours name a key")
    end,

    ["a signed number or a percent is isolated; a range and a plain number are not"] = function(t)
        local function iso(s) return str((Text.isolate(cps(s)))) end
        t.eq(iso("a +10% b"), "a <+10%> b")
        t.eq(iso("-5"), "<-5>")
        t.eq(iso("10%."), "<10%>.")
        t.eq(iso("×2.5"), "<×2.5>")
        t.eq(iso("2-3 x4 25"), "2-3 x4 25")
        local _, colors = Text.isolate(cps("a +1"), { [3] = "plus" })
        t.eq(colors[4], "plus", "colours move with their characters")
    end,

    ["newlines part paragraphs"] = function(t)
        local h = Text.hardLines(cps("ab\r\n\ncd"))
        t.eq(#h, 3)
        t.eq(str(h[1].cps), "ab"); t.eq(#h[2].cps, 0); t.eq(str(h[3].cps), "cd")
    end,

    ["wrapping is greedy at spaces and hyphens, and parts only a word too wide"] = function(t)
        local function wrap(s, limit)
            local c = cps(s)
            local adv, starts = {}, {}
            for i = 1, #c do adv[i], starts[i] = 1, true end
            local out = {}
            for _, r in ipairs(Text.breakLines(c, adv, starts, limit)) do
                local part = {}
                for i = r[1], r[2] do part[#part + 1] = utf8.char(c[i]) end
                out[#out + 1] = table.concat(part)
            end
            return table.concat(out, "|")
        end
        t.eq(wrap("aaa bbb ccc", 7), "aaa bbb|ccc")
        t.eq(wrap("aaa   bbb", 3), "aaa|bbb")
        t.eq(wrap("abcdefgh ij", 3), "abc|def|gh|ij")
        t.eq(wrap("BLOOD-HOUND", 7), "BLOOD-|HOUND")
        t.eq(wrap("a -5 b", 4), "a -5|b")
        t.eq(wrap("", 4), "")
    end,

    ["Devanagari: the short i is drawn before its consonant"] = function(t)
        shaped(t, "hi", function()
            local l = Text.layout("कि")[1].line
            t.eq(#l.glyphs, 2)
            local ka = Text.layout("क")[1].line.glyphs[1].gid
            t.eq(l.glyphs[2].gid, ka, "KA second on screen")
            t.ok(l.glyphs[1].gid ~= ka)
        end)
    end,

    ["Arabic with a number, +10% and a Latin name: right to left, they left to right"] = function(t)
        shaped(t, "ar", function()
            local l = Text.layout("ضرر +10% لمدة 25 ثانية (Spitfin)")[1]
            local P, line = l.P, l.line
            local at = places(line)
            local plus, S = find(P, 43), find(P, 83)
            t.ok(at[1] > at[plus], "the first letter is right of +10%")
            t.ok(at[plus] < at[plus + 1] and at[plus + 1] < at[plus + 2] and at[plus + 2] < at[plus + 3], "+10% in order")
            local two = find(P, 50, plus)
            t.ok(at[two] < at[two + 1] and at[two] < at[plus], "25 in order, left of +10%")
            for i = S, S + 5 do t.ok(at[i] < at[i + 1], "the name in order") end
            t.ok(at[S - 1] > at[S + 6], "its first bracket on the right")
        end)
    end,

    ["a colour change inside a word does not change its shaping"] = function(t)
        shaped(t, "ar", function()
            local function gids(s)
                local out = {}
                for _, g in ipairs(Text.layout(s)[1].line.glyphs) do out[#out + 1] = g.gid end
                return table.concat(out, " ")
            end
            t.eq(gids({ { 1, 1, 1, 1 }, "الأس", { 1, 0, 0, 1 }, "ماك" }), gids("الأسماك"))
        end)
    end,

    ["wrapped lines fit and keep every word, in all four of the shop's languages"] = function(t)
        local font = { getHeight = function() return 21 end }
        local samples = {
            hi = "आपके हमले की चोटें मछलियों को ज़हर देती हैं और Spitfin का नुकसान +10% बढ़ता है",
            ar = "ضربات هجومك تسمّم الأسماك ويزيد ضرر Spitfin بمقدار +10% لمدة 25 ثانية",
            fa = "ضربه‌های حمله‌ات ماهی‌ها را مسموم می‌کند و آسیب Spitfin تا 25 ثانیه +10% بیشتر می‌شود",
            ur = "آپ کے حملے مچھلیوں کو زہر دیتے ہیں اور Spitfin کا نقصان 25 سیکنڈ تک +10% بڑھتا ہے",
        }
        for code, s in pairs(samples) do
            shaped(t, code, function()
                local missing = Text.stats.missing
                local w, lines = Text.getWrap(font, s, 200)
                t.ok(#lines > 2, code .. " wraps")
                t.ok(w <= 200, code .. " fits: " .. w)
                t.eq(table.concat(lines, " "), s, code .. " keeps its words")
                t.eq(Text.stats.missing, missing, code .. " has every glyph")
                t.ok(Text.getHeight(font) > 21, code .. " has taller lines")
            end)
        end
    end,
}
