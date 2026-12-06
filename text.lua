-- Reef Reaper -- text in scripts the pixel fonts cannot draw (the owner's
-- pick, localisation L1: HarfBuzz at run time and a bidi step). Off by
-- default: with Text.lang nil every call is LOVE's own, unchanged.
--
-- With a language on (Text.setLanguage), print, printf, getWidth, getWrap and
-- getHeight shape the text themselves:
--   1. each hard line is one paragraph: SheenBidi (Unicode's bidi algorithm)
--      gives its levels; a right-to-left language's paragraphs start
--      right to left;
--   2. wrapping is greedy, in logical order, at spaces;
--   3. each line's visual runs are split by script and font, and HarfBuzz
--      shapes them with the paragraph as context;
--   4. LOVE 11.5 draws only codepoints, so each font is loaded with every
--      glyph id mapped into the Private Use Area (patched in memory:
--      Text.puaPatch) and a line's glyphs are placed in a love Text object.
-- Coloured text ({ colour, text, ... }) colours each glyph by its character,
-- so a change of colour never breaks a word's shaping. Paragraphs, wraps and
-- Text objects are cached.
--
-- It needs Windows, harfbuzz.dll and SheenBidi.dll (beside the exe in a
-- fused build; else runtime/shaping/, or the folder in REEF_SHAPING_DIR) and
-- the Noto fonts (assets/fonts/, else fonts/ beside them): tools/shaping.
-- Without them setLanguage says why and the game stays as it was.
--
-- A font argument is the game's own (pixel) font: its height picks the size,
-- so callers keep their font roles.

local utf8 = require("utf8")

local Text = {
    lang = nil,                 -- a Text.LANGS key, or nil: off
    scale = 1,                  -- device pixels a unit (main.lua: ui.screenScale)
    dir = nil,                  -- where the DLLs and fonts/ are (nil: found)
    isolateNumbers = true,      -- right to left: "+10%" stays one left-to-right piece
    CACHE_MAX = 3000,           -- entries kept before the caches are emptied
}

-- Each language: its font; its size, line pitch and baseline as shares of the
-- game font's height (21 for the small pixel fonts); right to left or not.
Text.LANGS = {
    hi = { font = "NotoSansDevanagari", em = 0.90, line = 1.24, base = 0.86 },
    te = { font = "NotoSansTelugu",     em = 0.86, line = 1.33, base = 0.86 },
    bn = { font = "NotoSansBengali",    em = 0.90, line = 1.28, base = 0.86 },
    ar = { font = "NotoNaskhArabic",    em = 0.96, line = 1.38, base = 0.90, rtl = true },
    fa = { font = "NotoNaskhArabic",    em = 0.96, line = 1.38, base = 0.90, rtl = true },
    ur = { font = "NotoNaskhArabic",    em = 0.96, line = 1.38, base = 0.90, rtl = true },
}
Text.FONTS = { "NotoSansDevanagari", "NotoNaskhArabic", "NotoSansTelugu", "NotoSansBengali" }

-- Counts, for measuring: paragraphs analysed, lines shaped, hb_shape calls,
-- Text objects built, glyphs missing from every font, caches emptied.
Text.stats = { paragraphs = 0, lines = 0, shapes = 0, objects = 0, missing = 0, flushes = 0 }

---------------------------------------------------------------------------
-- Plain Lua parts (no DLLs: tests/test_text.lua).

local PUA = 0xF0000
local LRI, PDI = 0x2066, 0x2069

local function u16(s, o) local a, b = s:byte(o + 1, o + 2); return a * 256 + b end
local function u32(s, o) return u16(s, o) * 65536 + u16(s, o + 2) end
local function p16(n) return string.char(math.floor(n / 256) % 256, n % 256) end
local function p32(n) return p16(math.floor(n / 65536)) .. p16(n % 65536) end

-- A TrueType font's bytes with its cmap replaced by one that maps U+F0000 +
-- gid to glyph gid, for every glyph. (Only for LOVE's copy: HarfBuzz reads
-- the file as it is.)
function Text.puaPatch(data)
    local tables, rec = {}, nil
    for k = 0, u16(data, 4) - 1 do
        local o = 12 + k * 16
        local tag = data:sub(o + 1, o + 4)
        tables[tag] = u32(data, o + 8)
        if tag == "cmap" then rec = o end
    end
    assert(rec and tables.maxp, "not a TrueType font")
    local n = u16(data, tables.maxp + 4)
    assert(n <= 0xFFFE, "too many glyphs for one Private Use plane")
    local cmap = p16(0) .. p16(1) .. p16(3) .. p16(10) .. p32(12)               -- one full-Unicode subtable
        .. p16(12) .. p16(0) .. p32(28) .. p32(0) .. p32(1)                      -- format 12, one group
        .. p32(PUA) .. p32(PUA + n - 1) .. p32(0)
    local pad = (4 - #data % 4) % 4
    local at = #data + pad
    return data:sub(1, rec + 8) .. p32(at) .. p32(#cmap) .. data:sub(rec + 17) .. string.rep("\0", pad) .. cmap, n
end

-- A string, or LOVE's coloured text { colour, text, ... }, as its codepoints,
-- each one's colour (nil: the current one) and a key naming the colours.
function Text.flatten(s)
    local cps, colors, key = {}, nil, ""
    local function add(str, color)
        for _, cp in utf8.codes(str) do
            cps[#cps + 1] = cp
            if color then
                colors = colors or {}
                colors[#cps] = color
            end
        end
    end
    if type(s) ~= "table" then
        add(tostring(s))
    else
        local color
        for _, part in ipairs(s) do
            if type(part) == "table" then color = part
            else
                if color then key = key .. #cps .. ":" .. table.concat(color, ",") .. ";" end
                add(tostring(part), color)
            end
        end
    end
    return cps, colors, key
end

-- The hard lines of codepoints (and colours): split at newlines.
function Text.hardLines(cps, colors)
    local out, cur, col = {}, {}, nil
    local function push()
        out[#out + 1] = { cps = cur, colors = col }
        cur, col = {}, nil
    end
    for i, cp in ipairs(cps) do
        if cp == 10 then push()
        elseif cp ~= 13 then
            cur[#cur + 1] = cp
            if colors and colors[i] then
                col = col or {}
                col[#cur] = colors[i]
            end
        end
    end
    push()
    return out
end

local function digit(c) return c ~= nil and c >= 48 and c <= 57 end
local SIGN = { [43] = true, [45] = true, [0x2212] = true, [0x00B1] = true, [0x00D7] = true }
local function wordish(c) return digit(c) or (c ~= nil and ((c >= 65 and c <= 90) or (c >= 97 and c <= 122))) end

-- In a right-to-left paragraph Unicode's rules alone put a leading sign or a
-- trailing % on the far side of its number ("+10%" after Arabic reads
-- "%10+"). Each number with a sign or a % is set in a left-to-right isolate,
-- so it reads as in English and on the HUD. Returns new cps and colors.
function Text.isolate(cps, colors)
    local out, col, i, n = {}, colors and {} or nil, 1, #cps
    local function put(cp, from)
        out[#out + 1] = cp
        if col then col[#out] = colors[from] end
    end
    while i <= n do
        local c = cps[i]
        local sign = SIGN[c] and digit(cps[i + 1]) and not wordish(cps[i - 1])
        if sign or (digit(c) and not digit(cps[i - 1])) then
            local j = sign and i + 1 or i
            while digit(cps[j + 1]) or ((cps[j + 1] == 46 or cps[j + 1] == 44) and digit(cps[j + 2])) do j = j + 1 end
            local percent = cps[j + 1] == 37
            if percent then j = j + 1 end
            local isolated = sign or percent
            if isolated then put(LRI, i) end
            for k = i, j do put(cps[k], k) end
            if isolated then put(PDI, j) end
            i = j + 1
        else
            put(c, i)
            i = i + 1
        end
    end
    return out, col
end

-- Whether a line may end after cps[i]: after a space or a zero-width space,
-- or a hyphen between two words.
function Text.breakAfter(cps, i)
    local c, nxt = cps[i], cps[i + 1]
    if c == 32 or c == 0x3000 or c == 0x200B then return nxt ~= 32 end
    return c == 45 and i > 1 and cps[i - 1] ~= 32 and nxt ~= 32 and not digit(nxt)
end

-- Greedy wrap in logical order: ranges { a, b } of cps no wider than limit.
-- adv[i] is cps[i]'s advance; starts[i] true where a cluster starts (a word
-- too wide for the limit is parted between clusters). measure(a, b), if
-- given, checks a line's width as shaped by itself.
function Text.breakLines(cps, adv, starts, limit, measure)
    local n, lines = #cps, {}
    local a = 1
    if n == 0 then return { { 1, 0 } } end
    local function trim(b)
        while b >= a and (cps[b] == 32 or cps[b] == 0x3000) do b = b - 1 end
        return b
    end
    while a <= n do
        local w, i, cut = 0, a, nil
        while i <= n do
            w = w + (adv[i] or 0)
            if w > limit and cps[i] ~= 32 and cps[i] ~= 0x3000 then break end
            if i == n or Text.breakAfter(cps, i) then cut = i end
            i = i + 1
        end
        if i > n then cut = n
        elseif not cut then                          -- one word wider than the line
            cut = i - 1
            while cut > a and not starts[cut + 1] do cut = cut - 1 end
            if cut < a then cut = a end
        end
        local b = trim(cut)
        if measure then                              -- (shaped alone it may differ: give a word back)
            while b > a and measure(a, b) > limit do
                local back = b - 1
                while back > a and not Text.breakAfter(cps, back) do back = back - 1 end
                if back <= a then break end
                cut, b = back, trim(back)
            end
        end
        lines[#lines + 1] = { a, b }
        a = cut + 1
        while a <= n and (cps[a] == 32 or cps[a] == 0x3000) do a = a + 1 end
    end
    return lines
end

---------------------------------------------------------------------------
-- HarfBuzz and SheenBidi.

local ffi, hb, sb
local faces = {}                 -- by font name
local loveFonts, fontScale = {}, 1   -- by font name and size, at one pixel scale
local paragraphs, wraps, entries = {}, {}, 0

local function declare(f)
    f.cdef [[
typedef struct hb_blob_t hb_blob_t;  typedef struct hb_face_t hb_face_t;
typedef struct hb_font_t hb_font_t;  typedef struct hb_buffer_t hb_buffer_t;
typedef struct hb_unicode_funcs_t hb_unicode_funcs_t;
typedef const struct hb_language_impl_t *hb_language_t;
typedef struct { uint32_t codepoint, mask, cluster, var1, var2; } hb_glyph_info_t;
typedef struct { int32_t x_advance, y_advance, x_offset, y_offset; uint32_t var; } hb_glyph_position_t;
const char *hb_version_string(void);
hb_blob_t *hb_blob_create(const char *data, unsigned int length, int mode, void *user, void *destroy);
hb_face_t *hb_face_create(hb_blob_t *blob, unsigned int index);
unsigned int hb_face_get_upem(const hb_face_t *face);
hb_font_t *hb_font_create(hb_face_t *face);
int hb_font_get_nominal_glyph(hb_font_t *font, uint32_t unicode, uint32_t *glyph);
hb_buffer_t *hb_buffer_create(void);
void hb_buffer_clear_contents(hb_buffer_t *buffer);
void hb_buffer_add_codepoints(hb_buffer_t *buffer, const uint32_t *text, int length, unsigned int offset, int count);
void hb_buffer_set_direction(hb_buffer_t *buffer, int direction);
void hb_buffer_set_script(hb_buffer_t *buffer, uint32_t script);
void hb_buffer_set_language(hb_buffer_t *buffer, hb_language_t language);
void hb_buffer_set_flags(hb_buffer_t *buffer, int flags);
hb_language_t hb_language_from_string(const char *str, int len);
hb_unicode_funcs_t *hb_unicode_funcs_get_default(void);
uint32_t hb_unicode_script(hb_unicode_funcs_t *funcs, uint32_t unicode);
void hb_shape(hb_font_t *font, hb_buffer_t *buffer, const void *features, unsigned int count);
hb_glyph_info_t *hb_buffer_get_glyph_infos(hb_buffer_t *buffer, unsigned int *length);
hb_glyph_position_t *hb_buffer_get_glyph_positions(hb_buffer_t *buffer, unsigned int *length);

typedef struct { uint32_t stringEncoding; const void *stringBuffer; uintptr_t stringLength; } SBCodepointSequence;
typedef struct _SBAlgorithm *SBAlgorithmRef;
typedef struct _SBParagraph *SBParagraphRef;
typedef struct _SBLine *SBLineRef;
typedef struct { uintptr_t offset; uintptr_t length; uint8_t level; } SBRun;
SBAlgorithmRef SBAlgorithmCreate(const SBCodepointSequence *sequence);
SBParagraphRef SBAlgorithmCreateParagraph(SBAlgorithmRef algorithm, uintptr_t offset, uintptr_t length, uint8_t base);
SBLineRef SBParagraphCreateLine(SBParagraphRef paragraph, uintptr_t offset, uintptr_t length);
uintptr_t SBLineGetRunCount(SBLineRef line);
const SBRun *SBLineGetRunsPtr(SBLineRef line);
void SBLineRelease(SBLineRef line);
void SBParagraphRelease(SBParagraphRef paragraph);
void SBAlgorithmRelease(SBAlgorithmRef algorithm);
]]
end

local function fused() return love.filesystem.isFused() end

local function root()
    if Text.dir then return Text.dir end
    local env = os.getenv("REEF_SHAPING_DIR")
    if env and env ~= "" then return env end
    if fused() then return nil end
    return love.filesystem.getSource() .. "/runtime/shaping"
end

local function loadLib(name)
    local dir = root()
    -- Fused: by name, which Windows looks for beside the exe first (and which
    -- works from a folder whose path ffi.load could not spell).
    if not dir then return ffi.load(name) end
    return ffi.load(dir .. "/" .. name .. ".dll")
end

local function loadLibs()
    if hb and sb then return end
    ffi = ffi or require("ffi")
    assert(ffi.os == "Windows", "text shaping is built for Windows")
    if not Text.declared then declare(ffi); Text.declared = true end
    hb = loadLib("harfbuzz")
    sb = loadLib("SheenBidi")
    Text.libs = { hb = hb, sb = sb }
end

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local d = f:read("*a")
    f:close()
    return d
end

local function fontBytes(name)
    local file = name .. ".ttf"
    if love.filesystem.getInfo("assets/fonts/" .. file) then
        return (love.filesystem.read("assets/fonts/" .. file))
    end
    local dir = root()
    if dir then return assert(readFile(dir .. "/fonts/" .. file), "missing font " .. dir .. "/fonts/" .. file) end
    -- Fused: fonts/ beside the exe, mounted (love.filesystem reads any path).
    if not Text.mounted then
        Text.mounted = love.filesystem.mount(love.filesystem.getSourceBaseDirectory(), "beside_exe")
    end
    return assert(love.filesystem.read("beside_exe/fonts/" .. file), "missing font fonts/" .. file .. " beside the exe")
end

local function face(name)
    local F = faces[name]
    if F then return F end
    local data = fontBytes(name)
    local blob = hb.hb_blob_create(data, #data, 0, nil, nil)        -- (0: HarfBuzz keeps its own copy)
    local f = hb.hb_face_create(blob, 0)
    F = { name = name, data = data, font = hb.hb_font_create(f), upem = hb.hb_face_get_upem(f), has = {} }
    faces[name] = F
    return F
end

local function covers(F, cp)
    local hit = F.has[cp]
    if hit == nil then
        local g = ffi.new("uint32_t[1]")
        hit = hb.hb_font_get_nominal_glyph(F.font, cp, g) ~= 0
        F.has[cp] = hit
    end
    return hit
end

-- Controls that need no glyph (HarfBuzz hides them): they stay with whatever
-- font is beside them.
local function ignorable(cp)
    return (cp >= 0x200B and cp <= 0x200F) or (cp >= 0x202A and cp <= 0x202E)
        or (cp >= 0x2060 and cp <= 0x2069) or cp == 0xFEFF or (cp >= 0xFE00 and cp <= 0xFE0F)
end

local COMMON, INHERITED, UNKNOWN, LATIN = 0x5A797979, 0x5A696E68, 0x5A7A7A7A, 0x4C61746E

-- Each character's script (common and inherited ones take their neighbour's)
-- and font (the language's, else the first that has it).
local function itemise(P)
    local funcs = hb.hb_unicode_funcs_get_default()
    local main = face(Text.LANGS[Text.lang].font)
    local scripts, fonts, last = {}, {}, nil
    for i, cp in ipairs(P.cps) do
        local s = hb.hb_unicode_script(funcs, cp)
        if s == COMMON or s == INHERITED or s == UNKNOWN then s = last else last = s end
        scripts[i] = s
    end
    local first = LATIN
    for i = 1, #P.cps do if scripts[i] then first = scripts[i]; break end end
    for i = 1, #P.cps do
        if scripts[i] then break end
        scripts[i] = first
    end
    for i, cp in ipairs(P.cps) do
        local F = main
        if not ignorable(cp) and not covers(main, cp) then
            F = nil
            for _, name in ipairs(Text.FONTS) do
                if covers(face(name), cp) then F = face(name); break end
            end
            if not F then F = main; Text.stats.missing = Text.stats.missing + 1 end
        elseif ignorable(cp) and i > 1 then
            F = fonts[i - 1]
        end
        fonts[i] = F
    end
    P.scripts, P.fonts = scripts, fonts
end

local buffer, language

-- One run of cps a..b (one script, one font, one direction) shaped into
-- glyphs appended to line, from line.width (font units).
local function shapeItem(P, a, b, rtl, line)
    local F, n = P.fonts[a], #P.cps
    hb.hb_buffer_clear_contents(buffer)
    hb.hb_buffer_add_codepoints(buffer, P.buf, n, a - 1, b - a + 1)
    hb.hb_buffer_set_direction(buffer, rtl and 5 or 4)
    hb.hb_buffer_set_script(buffer, P.scripts[a])
    hb.hb_buffer_set_language(buffer, language)
    hb.hb_buffer_set_flags(buffer, 8 + (a == 1 and 1 or 0) + (b == n and 2 or 0))   -- (no glyphs for controls)
    hb.hb_shape(F.font, buffer, nil, 0)
    Text.stats.shapes = Text.stats.shapes + 1
    local count = ffi.new("unsigned int[1]")
    local info = hb.hb_buffer_get_glyph_infos(buffer, count)
    local pos = hb.hb_buffer_get_glyph_positions(buffer, count)
    local k = 1 / F.upem                                       -- (positions in ems)
    for i = 0, tonumber(count[0]) - 1 do
        local g = line.glyphs
        g[#g + 1] = { face = F, gid = info[i].codepoint, cp = info[i].cluster + 1,
            x = line.width + pos[i].x_offset * k, y = -pos[i].y_offset * k, adv = pos[i].x_advance * k }
        line.width = line.width + pos[i].x_advance * k
    end
end

-- The line of cps a..b: bidi's visual runs, left to right, each split where
-- the script or font changes (in a right-to-left run the pieces go in reverse).
local function shapeLine(P, a, b)
    local key = a .. ":" .. b
    local line = P.lines[key]
    if line then return line end
    line = { glyphs = {}, width = 0, a = a, b = b, objects = {}, runs = {} }
    P.lines[key] = line
    Text.stats.lines = Text.stats.lines + 1
    if b < a then return line end
    local L = sb.SBParagraphCreateLine(P.paragraph, a - 1, b - a + 1)
    assert(L ~= nil, "SheenBidi made no line")
    local runs = sb.SBLineGetRunsPtr(L)
    for r = 0, tonumber(sb.SBLineGetRunCount(L)) - 1 do
        local lo = tonumber(runs[r].offset) + 1
        local hi = lo + tonumber(runs[r].length) - 1
        local rtl = runs[r].level % 2 == 1
        line.runs[#line.runs + 1] = { lo, hi, tonumber(runs[r].level) }
        local items, s = {}, lo
        for i = lo + 1, hi + 1 do
            if i > hi or P.scripts[i] ~= P.scripts[s] or P.fonts[i] ~= P.fonts[s] then
                items[#items + 1] = { s, i - 1 }
                s = i
            end
        end
        for k = 1, #items do
            local it = items[rtl and (#items - k + 1) or k]
            shapeItem(P, it[1], it[2], rtl, line)
        end
    end
    sb.SBLineRelease(L)
    return line
end

local function room()
    entries = entries + 1
    if entries > Text.CACHE_MAX then
        Text.flush()
        Text.stats.flushes = Text.stats.flushes + 1
        entries = 1
    end
end

-- A hard line (cps, colors) analysed: its bidi paragraph, scripts and fonts.
local function paragraph(cps, colors)
    local L = Text.LANGS[Text.lang]
    if L.rtl and Text.isolateNumbers then cps, colors = Text.isolate(cps, colors) end
    local P = { cps = cps, colors = colors, lines = {} }
    local n = #cps
    if n > 0 then
        P.buf = ffi.new("uint32_t[?]", n, cps)
        local seq = ffi.new("SBCodepointSequence", 2, P.buf, n)              -- (2: UTF-32)
        P.sequence = seq
        P.algorithm = ffi.gc(sb.SBAlgorithmCreate(seq), sb.SBAlgorithmRelease)
        P.paragraph = ffi.gc(sb.SBAlgorithmCreateParagraph(P.algorithm, 0, n, L.rtl and 1 or 0), sb.SBParagraphRelease)
        itemise(P)
    end
    Text.stats.paragraphs = Text.stats.paragraphs + 1
    return P
end

-- Text s as its paragraphs (cached), and the key naming its colours.
local function analyse(s)
    local plain, cps, colors, key
    if type(s) == "table" then
        cps, colors, key = Text.flatten(s)
        local parts = {}
        for _, p in ipairs(s) do if type(p) ~= "table" then parts[#parts + 1] = tostring(p) end end
        plain = table.concat(parts) .. "\1" .. key
    else
        plain, key = tostring(s), ""
    end
    local hit = paragraphs[plain]
    if hit then return hit, plain, key end
    room()
    if not cps then cps, colors = Text.flatten(plain) end
    hit = {}
    for _, h in ipairs(Text.hardLines(cps, colors)) do hit[#hit + 1] = paragraph(h.cps, h.colors) end
    paragraphs[plain] = hit
    return hit, plain, key
end

-- The lines of s: each hard line whole, or wrapped to limit ems. Each
-- { P (its paragraph), line (shaped) }.
local function layout(s, limit)
    local paras, plain = analyse(s)
    local key = plain .. "\2" .. (limit and string.format("%.3f", limit) or "")
    local hit = wraps[key]
    if hit then return hit end
    room()
    hit = {}
    for _, P in ipairs(paras) do
        local n = #P.cps
        if not limit then
            hit[#hit + 1] = { P = P, line = shapeLine(P, 1, n) }
        else
            local whole = shapeLine(P, 1, n)
            if whole.width <= limit then
                hit[#hit + 1] = { P = P, line = whole }
            else
                local adv, starts = {}, { [n + 1] = true }
                for _, g in ipairs(whole.glyphs) do
                    adv[g.cp] = (adv[g.cp] or 0) + g.adv
                    starts[g.cp] = true
                end
                for _, r in ipairs(Text.breakLines(P.cps, adv, starts, limit,
                    function(a, b) return shapeLine(P, a, b).width end)) do
                    hit[#hit + 1] = { P = P, line = shapeLine(P, r[1], r[2]) }
                end
            end
        end
    end
    wraps[key] = hit
    return hit
end
Text.layout = layout

function Text.flush()
    paragraphs, wraps, entries = {}, {}, 0
end

-- Turns shaping on for language code (a Text.LANGS key), or off (nil).
-- Returns true, or false and why (the game then stays as it was).
function Text.setLanguage(code)
    Text.flush()
    if not code then
        Text.lang = nil
        return true
    end
    if not Text.LANGS[code] then return false, "no shaping set up for " .. tostring(code) end
    local ok, err = pcall(function()
        loadLibs()
        buffer = buffer or hb.hb_buffer_create()
        language = hb.hb_language_from_string(code, -1)
        face(Text.LANGS[code].font)
    end)
    if not ok then
        Text.lang = nil
        return false, tostring(err)
    end
    Text.lang = code
    return true
end

function Text.version()
    return hb and ffi.string(hb.hb_version_string()) or nil
end

---------------------------------------------------------------------------
-- The calls that stand in for LOVE's.

-- The size, line pitch and baseline, in units, for the game font.
local function style(font)
    local L, h = Text.LANGS[Text.lang], font:getHeight()
    return math.floor(h * L.em + 0.5), math.floor(h * L.line + 0.5), math.floor(h * L.base + 0.5)
end

-- (A text's lines as strings, without the isolates this module added.)
local function lineString(P, line)
    local out = {}
    for i = line.a, line.b do
        local cp = P.cps[i]
        if cp ~= LRI and cp ~= PDI then out[#out + 1] = utf8.char(cp) end
    end
    return table.concat(out)
end

function Text.getHeight(font)
    if not Text.lang then return font:getHeight() end
    local _, pitch = style(font)
    return pitch
end

function Text.getWidth(font, s)
    if not Text.lang then return font:getWidth(s) end
    local em = style(font)
    local w = 0
    for _, l in ipairs(layout(s)) do w = math.max(w, l.line.width) end
    return math.ceil(w * em)
end

function Text.getWrap(font, s, limit)
    if not Text.lang then return font:getWrap(s, limit) end
    local em = style(font)
    local w, out = 0, {}
    for _, l in ipairs(layout(s, limit / em)) do
        w = math.max(w, l.line.width)
        out[#out + 1] = lineString(l.P, l.line)
    end
    return math.ceil(w * em), out
end

local function loveFont(F, em, k)
    local key = F.name .. ":" .. em
    local f = loveFonts[key]
    if not f then
        F.patched = F.patched or love.filesystem.newFileData(Text.puaPatch(F.data), F.name .. ".ttf")
        f = love.graphics.newFont(F.patched, em, "light", k)
        f:setFilter("linear", "linear")
        loveFonts[key] = f
    end
    return f
end

-- A line's love Text objects (one a font), at size em and pixel scale k.
local function objects(P, line, em, base, k, colorKey)
    local key = em .. ":" .. base .. ":" .. colorKey
    local list = line.objects[key]
    if list then return list end
    list = {}
    local byFace, white = {}, { 1, 1, 1, 1 }
    local function snap(v) return math.floor(v * k + 0.5) / k end
    for _, g in ipairs(line.glyphs) do
        local t = byFace[g.face]
        if not t then
            local f = loveFont(g.face, em, k)
            t = { text = love.graphics.newText(f), top = base - f:getBaseline() }
            byFace[g.face] = t
            list[#list + 1] = t.text
            Text.stats.objects = Text.stats.objects + 1
        end
        local color = P.colors and P.colors[g.cp]
        t.text:add({ color or white, utf8.char(PUA + g.gid) }, snap(g.x * em), snap(t.top + g.y * em))
    end
    line.objects[key] = list
    return list
end

local function draw(s, x, y, limit, align, r, sx, sy)
    local font = love.graphics.getFont()
    local em, pitch, base = style(font)
    local rtl = Text.LANGS[Text.lang].rtl
    -- (Right to left, "left" means where its lines start: the right.)
    if rtl and limit and (align == nil or align == "left" or align == "justify") then align = "right" end
    local colorKey = type(s) == "table" and select(3, Text.flatten(s)) or ""
    local k = math.max(1, math.floor((Text.scale or 1) * 100 + 0.5) / 100)
    if k ~= fontScale then                              -- (a resized window: its fonts anew)
        loveFonts, fontScale = {}, k
        Text.flush()
    end
    local lines = layout(s, limit and limit / em)
    r, sx = r or 0, sx or 1
    sy = sy or sx
    love.graphics.push()
    love.graphics.translate(x or 0, y or 0)
    love.graphics.rotate(r)
    love.graphics.scale(sx, sy)
    for n, l in ipairs(lines) do
        local dx = 0
        if limit then
            local w = l.line.width * em
            if align == "right" then dx = math.floor(limit - w)
            elseif align == "center" then dx = math.floor((limit - w) / 2) end
        end
        for _, t in ipairs(objects(l.P, l.line, em, base, k, colorKey)) do
            love.graphics.draw(t, dx, (n - 1) * pitch)
        end
    end
    love.graphics.pop()
end

function Text.print(s, x, y, ...)
    if not Text.lang then return love.graphics.print(s, x, y, ...) end
    return draw(s, x, y, nil, nil, ...)
end

function Text.printf(s, x, y, limit, ...)
    if not Text.lang then return love.graphics.printf(s, x, y, limit, ...) end
    return draw(s, x, y, limit, ...)
end

return Text
