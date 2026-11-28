-- Reef Reaper -- small shared helpers (pure Lua).

local Util = {}

-- "#RRGGBB" as { r, g, b } in 0..1.
function Util.hex(h)
    return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255 }
end

-- A deterministic generator of numbers in [0, 1) (keeps decorative layouts,
-- such as the marine snow, stable and leaves love.math alone).
function Util.lcg(seed)
    return function()
        seed = (seed * 1664525 + 1013904223) % 2147483648
        return seed / 2147483648
    end
end

return Util
