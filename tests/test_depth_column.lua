-- The title's depth column (ui_title.lua): which locked level says what. Drawing
-- runs only in the game, so the rule is lifted out of the source and run here.
local S = love.filesystem.load("source.lua")()

local function rule()
    local src = (S.read("ui_title.lua"):gsub(string.char(13), ""))
    local a = src:find("function ui.depthLockKind", 1, true)
    local b = src:find("\nend\n", a, true)
    local ui = {}
    local env = setmetatable({ ui = ui }, { __index = _G })
    local f = loadstring(src:sub(a, b + 4), "=depthLockKind")
    setfenv(f, env)
    f()
    return ui.depthLockKind
end

return {
    ["a level that is open says nothing locked"] = function(t)
        local kind = rule()
        for open = 0, 9 do
            for lv = 0, open do t.eq(kind(lv, open), nil, "level " .. lv .. " of " .. open) end
        end
    end,

    ["a zone's II alone locked shows its numeral, not the word that would run under the I's bracket"] = function(t)
        local kind = rule()
        t.eq(kind(1, 0), "half")
        t.eq(kind(3, 2), "half")
        t.eq(kind(9, 8), "half")
    end,

    ["a zone wholly locked says LOCKED once, on its whole band, and its II says nothing"] = function(t)
        local kind = rule()
        t.eq(kind(2, 0), "band")
        t.eq(kind(3, 0), nil)
        t.eq(kind(2, 1), "band")
        t.eq(kind(3, 1), nil)
        t.eq(kind(8, 0), "band")
    end,

    ["the word is only ever drawn on a whole band"] = function(t)
        local src = S.read("ui_title.lua")
        local a = src:find('local kind = ui.depthLockKind(lv, open)', 1, true)
        t.ok(a, "the column asks ui.depthLockKind")
        local word = src:find('Lang.t("depth.locked")', a, true)
        local half = src:find('kind == "half"', a, true)
        t.ok(word and half and word < half, "the word is on the band's branch, before the half's")
    end,
}
