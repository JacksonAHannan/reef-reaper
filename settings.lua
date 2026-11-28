-- Reef Reaper -- player options and their save format.
-- Pure Lua (no LOVE calls): main.lua reads and writes the file and applies
-- the options; this module only defines them and parses the text.
--
--   hudScale       how large the in-play UI draws (HUD, footer, toasts,
--                  banners): one of HUD_SCALES.
--   reducedMotion  no screen shake or flashes, no camera glide, still menus
--                  and steady (not pulsing) highlights.
--   fullscreen     desktop fullscreen; the whole game scales with the window.

local Settings = {}

Settings.FILE = "settings.txt"
Settings.HUD_SCALES = { 1, 1.25, 1.5 }

function Settings.defaults()
    return { hudScale = 1, reducedMotion = false, fullscreen = false }
end

local function validScale(n)
    for _, ok in ipairs(Settings.HUD_SCALES) do
        if n and math.abs(n - ok) < 1e-6 then return ok end
    end
    return nil
end

-- Reads "key = value" lines. Unknown keys and bad values keep their
-- defaults, so a damaged or older file never breaks the game.
function Settings.parse(text)
    local s = Settings.defaults()
    for line in (text or ""):gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)%s*$")
        if k == "hudScale" then
            s.hudScale = validScale(tonumber(v)) or s.hudScale
        elseif k == "reducedMotion" or k == "fullscreen" then
            if v == "true" then
                s[k] = true
            elseif v == "false" then
                s[k] = false
            end
        end
    end
    return s
end

function Settings.serialize(s)
    return string.format("hudScale = %g\nreducedMotion = %s\nfullscreen = %s\n",
        s.hudScale, tostring(s.reducedMotion == true), tostring(s.fullscreen == true))
end

-- The HUD scale dir steps away (1 = larger, -1 = smaller), wrapping round.
function Settings.stepScale(current, dir)
    local list, at = Settings.HUD_SCALES, 1
    for i, v in ipairs(list) do
        if math.abs(v - current) < 1e-6 then at = i end
    end
    return list[(at - 1 + dir) % #list + 1]
end

return Settings
