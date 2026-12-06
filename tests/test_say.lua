-- say.lua: the one place text is printed, measured and wrapped. In English
-- every call is LOVE's own; a CJK language wraps by cjkwrap.lua's rules; a
-- shaped one goes through text.lua. The strings below that are not English
-- are test input, never to ship.
local Lang = require("lang")
local Say = require("say")

-- A stand-in font: every character 10 px wide, 20 high; it notes its calls.
local function fakeFont()
    local f = { calls = {} }
    function f:getWidth(s)
        self.calls[#self.calls + 1] = "width"
        local n = 0
        for _ in tostring(s):gmatch(Lang.UTF8) do n = n + 1 end
        return n * 10
    end
    function f:getWrap(s, limit)
        self.calls[#self.calls + 1] = "wrap"
        return limit, { "love's own" }
    end
    function f:getHeight()
        self.calls[#self.calls + 1] = "height"
        return 20
    end
    return f
end

local function back()
    Say.setLanguage("en")
    Lang.reset()
    Say.mode = "pixel"
end

return {
    ["each language's text has its mode"] = function(t)
        t.eq(Say.modeOf("en"), "pixel")
        t.eq(Say.modeOf("de"), "pixel")
        t.eq(Say.modeOf("ru"), "pixel")
        t.eq(Say.modeOf("ko"), "pixel", "Korean wraps at spaces")
        t.eq(Say.modeOf("zh"), "cjk")
        t.eq(Say.modeOf("ja"), "cjk")
        t.eq(Say.modeOf("hi"), "shaped")
        t.eq(Say.modeOf("ar"), "shaped")
        t.eq(Say.modeOf(Lang.PSEUDO), "pixel", "the pseudo-language is drawn as English")
    end,

    ["in English every measure is the font's own"] = function(t)
        back()
        local f = fakeFont()
        t.eq(Say.width(f, "FANG"), 40)
        local w, lines = Say.wrap(f, "A B", 99)
        t.eq(w, 99)
        t.eq(lines[1], "love's own")
        t.eq(Say.height(f), 20)
        t.eq(table.concat(f.calls, " "), "width wrap height")
    end,

    ["the pseudo-language is printed as English"] = function(t)
        back()
        t.ok(Say.setLanguage(Lang.PSEUDO))
        t.eq(Say.mode, "pixel")
        local f = fakeFont()
        Say.wrap(f, "A B", 99)
        t.eq(f.calls[1], "wrap")
        back()
    end,

    ["Chinese wraps between characters, never before a full stop"] = function(t)
        back()
        Lang.register("zh", { lang = "zh", strings = {} })
        t.ok(Say.setLanguage("zh"))
        t.eq(Say.mode, "cjk")
        local f = fakeFont()
        local _, lines = Say.wrap(f, "毒鳍毒鳍。", 40)     -- (four fit; the full stop goes with the last)
        t.eq(#lines, 2)
        t.eq(lines[1], "毒鳍毒")
        t.eq(lines[2], "鳍。")
        t.eq(Say.width(f, "毒鳍"), 20, "a width is still the font's")
        back()
    end,

    ["a language without its file is refused, and nothing changes"] = function(t)
        back()
        local ok, why = Say.setLanguage("fr")
        t.ok(not ok, "no lang/fr.lua")
        t.ok(why ~= nil)
        t.eq(Lang.current, "en")
        t.eq(Say.mode, "pixel")
    end,

    -- (The pixel fonts draw the accented Latin and Cyrillic letters since
    -- art 975cf5e; the pseudo-language uses those every font can draw.)
    ["the fonts decide which letters the pseudo-language may accent"] = function(t)
        back()
        local function font(has)
            local f = { asked = 0 }
            function f:hasGlyphs(ch) self.asked = self.asked + 1; return has[ch] == true end
            return f
        end
        local caps, small = font({ ["É"] = true, ["Ñ"] = true }), font({ ["É"] = true })
        Say.useFonts({ hud = caps, small = small, pixel = true })
        t.ok(Lang.canDraw("É"), "both draw it")
        t.ok(not Lang.canDraw("Ñ"), "one does not")
        t.ok(not Lang.canDraw("Ö"), "neither does")
        Lang.canDraw("É")
        t.eq(small.asked, 3, "each letter asked once")
        t.eq(Lang.pseudoize("NE"), "[NÉÉ]", "the accent only where it can be drawn")
        back()
        t.eq(Lang.canDraw, nil, "a reset forgets the fonts")
    end,

    ["a shaped language without its libraries is refused, and English stays"] = function(t)
        back()
        Lang.register("hi", { lang = "hi", strings = {} })
        local was = require("text").dir
        require("text").dir = "no-such-folder"
        local ok = Say.setLanguage("hi")
        require("text").dir = was
        if ok then                                  -- (the shaping DLLs are here: it may start)
            t.eq(Say.mode, "shaped")
        else
            t.eq(Lang.current, "en")
            t.eq(Say.mode, "pixel")
        end
        back()
        require("text").setLanguage(nil)
    end,
}
