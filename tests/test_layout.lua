-- The screens' text fits its room (main.lua): a longer card or creature text
-- added later fails here instead of running off a card or the screen. Widths
-- come from the pixel fonts' own sheets, read as images (no window needed);
-- the sizes of the places from main.lua's lines that set them.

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

-- The numbers main.lua sets on the line matching pattern.
local function setting(pattern)
    local found = { read("main.lua"):match(pattern) }
    assert(#found > 0, "main.lua no longer has " .. pattern)
    for i, v in ipairs(found) do found[i] = tonumber(v) end
    return unpack(found)
end

return {
    ["every graft's text and rank line fit its card"] = function(t)
        local Pool, Grafts, Families = require("pool"), require("grafts"), require("families")
        local small = font("font_pixel_small")
        local w, h = setting("ui%.GRAFT_CARD = { w = (%d+), gap = %d+, h = (%d+)")
        t.eq(small.width("0"), 12, "the sheet reads as the game's font does")
        for id in pairs(Grafts.DEFS) do
            local note = 1
            for _, f in ipairs(Families.list(id)) do
                for _, step in ipairs(Families.RANK_STEPS) do
                    local r = Families.RANKS[f][step]
                    if r then note = math.max(note, small.lines(f .. " " .. step .. ": " .. r.name:upper(), w - 36)) end
                end
            end
            -- drawCardShell: the text from 146 down, 8 clear of the footnote.
            local need = 146 + small.lines(Pool.text(id, nil, 1), w - 36) * small.height + 8 + note * small.height + 20
            t.ok(need <= h, id .. " needs " .. need .. " px of " .. h)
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
                local need = 146 + small.lines(SB.def(k, { creatureId = c }).text .. ".", w - 36) * small.height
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
            local name = (big.width(c.name:upper()) <= lw) and big.height or small.height
            local traits = { (c.weapon == "glob") and ("automatic" .. (c.spitNote and (", " .. c.spitNote) or ""))
                or (c.weaponNote or ""):lower(),
                (c.weapon == "none" and c.dashBurst) and "bites through fish" or "darts through danger",
                "none: choose a family always in the water" }
            if c.jaw then traits[#traits + 1] = c.jawNote or "" end
            local left = name + 6 + small.lines(c.blurb, lw) * small.height + 12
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
}
