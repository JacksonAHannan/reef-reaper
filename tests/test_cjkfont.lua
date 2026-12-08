-- The CJK pixel font (localisation L4, W62): Fusion Pixel 12 px in
-- assets/fonts/, which say.lua draws Chinese, Japanese and Korean text in,
-- and its notice. The strings here are test input, never to ship.
local Lang = require("lang")
local Say = require("say")

require("love.font")

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function read(path)
    local f = assert(io.open(repoRoot() .. "/" .. path, "rb"), path .. " is missing")
    local text = f:read("*a")
    f:close()
    return text
end

local rasters = {}
local function raster(code, size)
    local path = Say.CJK_FONTS[code]
    local key = code .. size
    rasters[key] = rasters[key] or love.font.newTrueTypeRasterizer(
        love.filesystem.newFileData(read(path), path:match("[^/]+$")), size, "mono")
    return rasters[key]
end

local function count(text)
    local n = 0
    for _ in tostring(text):gmatch(Lang.UTF8) do n = n + 1 end
    return n
end

-- A stand-in font: every character `wide` px, `height` tall.
local function fakeFont(name, height, wide)
    local f = { name = name }
    function f:getWidth(s) return count(s) * (wide or 10) end
    function f:getWrap(s, limit) return limit, { name .. "'s own wrap" } end
    function f:getHeight() return height end
    function f:setLineHeight(h) self.lineHeight = h end
    function f:getLineHeight() return self.lineHeight or 1 end
    return f
end

-- fn(log, base) with love.graphics stood in for: log holds every print as
-- { text, font name, y, oy }, base is the pixel font set (21 px, as the
-- game's). Say.newFont makes stand-ins named by their file and size.
local function drawing(code, fn)
    Lang.reset()
    if code ~= "en" then Lang.register(code, { lang = code, strings = {} }) end
    assert(Say.setLanguage(code))
    local graphics, newFont = love.graphics, Say.newFont
    local base = fakeFont("pixel", 21)
    local current, log = base, {}
    love.graphics = {
        getFont = function() return current end,
        setFont = function(f) current = f end,
        print = function(text, x, y, r, sx, sy, ox, oy)
            log[#log + 1] = { text = text, font = current.name, y = y, oy = oy }
        end,
        printf = function(text, x, y, limit, align, r, sx, sy, ox, oy)
            log[#log + 1] = { text = text, font = current.name, y = y, oy = oy, printf = true }
        end,
        push = function() end, pop = function() end, translate = function() end,
        rotate = function() end, scale = function() end,
    }
    Say.newFont = function(path, size)
        return fakeFont(path:match("proportional%-([%a_]+)%.") .. " " .. size, size * 4 / 3, size)
    end
    Say.forgetFonts()
    local ok, err = xpcall(function() fn(log, base) end, debug.traceback)
    love.graphics, Say.newFont = graphics, newFont
    Say.forgetFonts()
    Say.pin()
    Say.setLanguage("en")
    Lang.reset()
    if not ok then error(err, 0) end
end

return {
    ["the three CJK fonts are in assets/fonts/, as recorded"] = function(t)
        local source = read("assets/fonts/SOURCE.txt"):gsub("\r", "")
        local n = 0
        for code, path in pairs(Say.CJK_FONTS) do
            n = n + 1
            local want = source:match("\n(%x+)  " .. path:match("[^/]+$"):gsub("%p", "%%%0") .. "\n")
            t.ok(want, code .. ": SOURCE.txt records its hash")
            t.eq(love.data.encode("string", "hex", love.data.hash("sha256", read(path))), want, code)
        end
        t.eq(n, 3, "zh, ja and ko")
        t.ok(read("assets/fonts/OFL.txt"):find("SIL OPEN FONT LICENSE Version 1.1", 1, true), "with their licence")
    end,

    ["each loads, and draws every CJK language's own name"] = function(t)
        for code in pairs(Say.CJK_FONTS) do
            t.eq(Say.faceOf(code), code, "a language lang.lua gives the cjk fonts")
            local r = raster(code, 24)
            for _, other in ipairs({ "zh", "ja", "ko" }) do
                t.ok(r:hasGlyphs(Lang.INFO[other].native), code .. " lacks " .. Lang.INFO[other].native)
            end
            t.ok(r:hasGlyphs("毒鳍。，！？ABCxyz0123%+-…あアー한국어"), code .. ": sentences, Latin and digits")
        end
        for _, code in ipairs(Lang.ORDER) do
            t.eq(Say.faceOf(code) ~= nil, Say.CJK_FONTS[code] ~= nil, code)
        end
    end,

    ["at 24 px every design pixel is a whole 2x2 block"] = function(t)
        for code in pairs(Say.CJK_FONTS) do
            local r = raster(code, 24)
            for ch in ("毒鳍简体中文日本語あア한국어Ag7。"):gmatch(Lang.UTF8) do
                local g = r:getGlyphData(ch)
                local w, h = g:getDimensions()
                t.ok(w > 0 and w % 2 == 0 and h % 2 == 0, code .. " " .. ch)
                local s = g:getString()
                local bpp = #s / (w * h)
                local function alpha(x, y) return s:byte((y * w + x) * bpp + bpp) end
                for y = 0, h - 1 do
                    for x = 0, w - 1 do
                        local a = alpha(x, y)
                        if (a ~= 0 and a ~= 255) or a ~= alpha(x - x % 2, y - y % 2) then
                            t.ok(false, code .. " " .. ch .. " is off its pixel grid")
                        end
                    end
                end
            end
        end
    end,

    ["CJK text is told from the text the pixel fonts draw"] = function(t)
        for _, s in ipairs({ "毒", "あ", "ー", "한", "ㄱ", "。", "！", "VENOM 毒 +25%" }) do
            t.ok(Say.isCJK(s), s)
        end
        t.ok(Say.isCJK({ { 1, 1, 1 }, "A ", { 1, 0, 0 }, "毒" }), "coloured text")
        for _, s in ipairs({ "", "FANG +25%", "Größe", "Щука", "„quoted“ – …", "[NÉÉ]" }) do
            t.ok(not Say.isCJK(s), s)
        end
        t.ok(not Say.isCJK(12))
    end,

    ["CJK text is drawn in Fusion Pixel, every other text in its pixel font"] = function(t)
        for _, code in ipairs({ "zh", "ja", "ko" }) do
            drawing(code, function(log, base)
                local file = (code == "zh") and "zh_hans" or code
                Say.print(Lang.INFO[code].native, 0, 10)
                Say.print("BUILD 1.0", 0, 10)
                t.eq(log[1].font, file .. " 24", code .. ": its own file, at 2x")
                t.eq(log[1].oy, 5, "lifted to the pixel font's top")
                t.eq(log[2].font, "pixel", "Latin keeps the pixel font")
                t.eq(love.graphics.getFont(), base, "the caller's font is set again")
                t.eq(Say.width(base, "毒鳍"), 48)
                t.eq(Say.width(base, "AB"), 20)
                t.eq(Say.width(fakeFont("large", 45), "毒"), 48, "the large font's CJK at 4x")
                t.eq(Say.width(fakeFont("badge", 7), "毒"), 12, "a 1x badge's at 1x")
                t.eq(Say.height(base), 26, "rows are laid out for its line")
                t.eq(Say.height(fakeFont("large", 45)), 52)
            end)
        end
        drawing("en", function(log, base)
            Say.print("毒", 0, 0)
            t.eq(log[1].font, "zh_hans 24", "met in another language: the Chinese file")
            t.eq(Say.height(base), 21, "English's rows stay")
        end)
    end,

    ["Chinese and Japanese still wrap by cjkwrap.lua, in the CJK font's widths"] = function(t)
        for _, code in ipairs({ "zh", "ja" }) do
            drawing(code, function(log, base)
                local _, lines = Say.wrap(base, "毒鳍毒鳍。", 96)    -- (four at 24 px; the full stop goes with the last)
                t.eq(table.concat(lines, "|"), "毒鳍毒|鳍。", code)
                Say.printf("毒鳍毒鳍。", 0, 0, 96)
                t.eq(#log, 2, "printed line by line")
                t.eq(log[1].text, "毒鳍毒")
                t.eq(log[2].text, "鳍。")
                t.ok(not log[1].printf and log[1].font:find(" 24"), "by cjkwrap, in the CJK font")
            end)
        end
        drawing("ko", function(log, base)
            local _, lines = Say.wrap(base, "한국어 한국어", 96)
            t.eq(lines[1], "ko 24's own wrap", "Korean wraps at spaces: LOVE's, in the CJK font")
            Say.printf("한국어", 0, 0, 96, "center")
            t.ok(log[1].printf and log[1].font == "ko 24")
        end)
    end,

    ["a word drawn letter by letter takes one font throughout"] = function(t)
        drawing("zh", function(log, base)
            Say.pin("第3波")
            Say.print("3", 0, 0)
            t.eq(Say.width(base, "3"), 24)
            Say.pin()
            Say.print("3", 0, 0)
            t.eq(log[1].font, "zh_hans 24")
            t.eq(log[2].font, "pixel")
        end)
    end,

    ["a CJK language whose font is not there is refused"] = function(t)
        drawing("en", function()
            -- (The tests' own folder has no assets/: as a build without them.)
            Lang.register("ja", { lang = "ja", strings = {} })
            local ok, why = Say.setLanguage("ja")
            t.ok(not ok and why:find("font_missing", 1, true), tostring(why))
            t.eq(Lang.current, "en")
            t.eq(Say.face, nil)
        end)
    end,

    ["the notices carry Fusion Pixel's copyrights and licence"] = function(t)
        local notices = read("THIRD-PARTY-NOTICES.txt"):gsub("\r", "")
        local section = notices:match("\n(2%.1 Fusion Pixel.-)\n\n\n3%. SOUND")
        t.ok(section, "section 2.1")
        for _, line in ipairs({ "version 2026.11.10", "Copyright (c) 2022, TakWolf", "Copyright (c) 2021, TakWolf",
                "Lee Minseo", "M+ FONTS PROJECT", "Copyright (C) 2002-2004 COZ",
                "SIL OPEN FONT LICENSE Version 1.1", "PERMISSION & CONDITIONS", "DISCLAIMER" }) do
            t.ok(section:find(line, 1, true), line)
        end
        -- (tools/release/shaping.ps1 asks runtime\shaping for every licenses\
        -- file the notices name: these fonts' licences are in the game.)
        t.ok(not section:find("licenses\\", 1, true))
    end,

    ["the packaging carries the fonts and the release check reads their list"] = function(t)
        local archive = read("Package.cmd"):match("git archive %-%-format=zip[^\r\n]*") or ""
        t.ok(archive:find(" assets ", 1, true), "assets/ goes into the .love: " .. archive)
        local block = read("say.lua"):gsub("\r", ""):match("\nSay%.CJK_FONTS = {\n(.-)\n}")
        t.ok(block, "say.lua's Say.CJK_FONTS table, as tools/release/common.ps1 finds it")
        local n = 0
        for _ in block:gmatch('"assets/fonts/[^"]+"') do n = n + 1 end
        t.eq(n, 3)
        t.ok(read("tools/release/check.ps1"):find("Get-CjkFonts", 1, true), "check.ps1 checks them")
    end,
}
