-- The tier ornament on a card's frame (art/QUEUE.md job 36; the owner,
-- 2026-12-05): one drawing a tier, recoloured per family, and left off the
-- short cards.
local Sprites = require("sprites")
local Families = require("families")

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

local manifest = assert(loadstring(read("assets/sprites/manifest.lua")))()
local palette = assert(loadstring(read("art/palette.lua")))()

local function sheet()
    local e = manifest.card_tiers
    return love.image.newImageData(love.filesystem.newFileData(read("assets/sprites/" .. e.image), e.image))
end

local function hex(r, g, b)
    return string.format("#%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- main.lua and its screens (tests/source.lua).
local function presentation() return love.filesystem.load("source.lua")().all() end

-- A constant pair from main.lua or its screens, such as "SH.ROW_Y, SH.ROW_H = 334, 82".
local function mainPair(a, b)
    local x, y = presentation():match("\n" .. a:gsub("%.", "%%.") .. ", " .. b:gsub("%.", "%%.") .. " = (%d+), (%d+)")
    return tonumber(x), tonumber(y)
end

-- art/STYLE.md "Card frames by family": gem glint, lit, body, shadow.
local RAMPS = {
    venom = { "violet_light", "violet", "violet_dark", "violet_deep" },
    acid = { "mint_light", "mint", "mint_mid", "mint_dark" },
    light = { "amber_light", "amber", "amber_mid", "amber_dark" },
    spore = { "amber_light", "acid", "acid_mid", "acid_dark" },
    ink = { "glow_light", "glow", "glow_mid", "glow_dark" },
    blood = { "coral_light", "coral", "coral_mid", "coral_dark" },
    shell = { "ivory", "bone_warm", "haze", "steel" },
}

return {
    ["every family has the tier ornament's ramp, in its frame gem's colours"] = function(t)
        for _, family in ipairs(Families.ORDER) do
            local key = family:lower()
            local ramp = Sprites.TIER_RAMPS[key]
            t.ok(ramp, key .. " has a ramp")
            for k, name in ipairs(RAMPS[key]) do t.eq(ramp[k], palette.hex[name], key .. " step " .. k) end
        end
        for k, name in ipairs({ "haze", "steel", "slate", "rule" }) do
            t.eq(Sprites.TIER_REF[k], palette.hex[name], "reference " .. name)
        end
    end,

    ["each family's copy of each tier swaps the four greys and nothing else"] = function(t)
        local e = manifest.card_tiers
        t.eq(e.anims.tier.frames, 3, "tiers I, II, III")
        local src = sheet()
        local sheets = Sprites.tierSheets(src)
        local keep = { [palette.hex.void] = true, [palette.hex.ivory] = true }
        for _, family in ipairs(Families.ORDER) do
            local key = family:lower()
            local out = sheets[key]
            t.ok(out, key .. " is recoloured")
            for tier = 1, 3 do
                local swapped = 0
                for y = e.anims.tier.row * e.frameH, (e.anims.tier.row + 1) * e.frameH - 1 do
                    for x = (tier - 1) * e.frameW, tier * e.frameW - 1 do
                        local r, g, b, a = src:getPixel(x, y)
                        local r2, g2, b2, a2 = out:getPixel(x, y)
                        t.eq(a2, a, "alpha kept")
                        if a > 0 then
                            local from, want = hex(r, g, b), nil
                            for k, ref in ipairs(Sprites.TIER_REF) do
                                if from == ref then want, swapped = Sprites.TIER_RAMPS[key][k], swapped + 1 end
                            end
                            if not want then t.ok(keep[from], "only void and ivory are not references: " .. from) end
                            t.eq(hex(r2, g2, b2), want or from, key .. " tier " .. tier)
                        end
                    end
                end
                t.ok(swapped > 0, key .. " tier " .. tier .. " takes the family's colours")
            end
        end
    end,

    ["the ornament is 3x on pick and shop cards and 2x on a shop of seven's"] = function(t)
        local function at(w, h)
            local s, dx, dy = Sprites.tierPlace(w, h)
            return string.format("%s %s %s", tostring(s), tostring(dx), tostring(dy))
        end
        local offerW, offerH = presentation():match("\nSH%.OFFER_Y, SH%.OFFER_W, SH%.OFFER_H, SH%.TAG_H = %d+, (%d+), (%d+)")
        offerW, offerH = tonumber(offerW), tonumber(offerH)
        t.eq(at(offerW, offerH), "3 " .. (offerW / 2 - 36) .. " " .. (offerH - 18), "a shop offer")
        t.eq(at(120, offerH), "3 24 138", "120 wide is still full size")
        t.eq(at(99, offerH), "2 25 141", "a shop of seven's narrow offer")
        t.eq(at(224, 330), "3 76 312", "a pick card")
        t.eq(at(210, 330), "3 69 312", "a four-card pick's")
    end,

    ["the tray's cards and the body's, fanned or not, go without it"] = function(t)
        local _, rowH = mainPair("SH.ROW_Y", "SH.ROW_H")
        t.eq(Sprites.tierPlace(99, rowH), nil, "a tray card")
        local main = presentation()
        local slotW, slotH = main:match("\nSH%.SLOT_W, SH%.SLOT_H, SH%.SLOT_Y, SH%.SLOT_PITCH = (%d+), (%d+)")
        local strip = tonumber(main:match("\nSH%.NAME_STRIP = (%d+)"))
        local h = tonumber(slotH) - strip
        -- (A part's one card, its two, and a fanned stack's, each half its width.)
        for _, w in ipairs({ tonumber(slotW), tonumber(slotW) / 2 }) do
            t.eq(Sprites.tierPlace(w, h), nil, "a body card " .. w .. " wide")
        end
        local _, tall = mainPair("SH.NARROW_W", "SH.TALL_H")
        t.eq(Sprites.TIER_MIN_H, tall, "short as the small cards' layout has it")
    end,
}
