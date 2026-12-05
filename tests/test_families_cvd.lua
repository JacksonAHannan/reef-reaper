-- The families' colour-blind palette (families.lua Families.COLOURBLIND;
-- 2026-12-05, the owner's list for 1.0). Its separation was measured with
-- the dataviz validator when chosen; this keeps it whole and keeps the
-- colours apart in plain RGB, so an edit that merges two shows.
local Families = require("families")

return {
    ["every family has a colour-blind colour, each its own"] = function(t)
        local C = Families.COLOURBLIND
        for _, f in ipairs(Families.ORDER) do
            t.ok(C[f] and #C[f] == 3, f .. " has one")
            for _, v in ipairs(C[f]) do t.ok(v >= 0 and v <= 1, f .. ": 0..1") end
        end
        for i, a in ipairs(Families.ORDER) do
            for j = i + 1, #Families.ORDER do
                local b = Families.ORDER[j]
                local d = 0
                for k = 1, 3 do d = d + (C[a][k] - C[b][k]) ^ 2 end
                t.ok(math.sqrt(d) > 0.2, a .. " and " .. b .. " stay apart")
            end
        end
    end,
}
