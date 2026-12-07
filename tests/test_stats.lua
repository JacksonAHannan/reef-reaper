local Stats = require("stats")

return {
    ["original stats keep their old values"] = function(t)
        local b = Stats.BASE
        t.near(b.moveSpeed, 340 * 1.1, 1e-9)    -- 340 px/s until the base buff's +10% (2026-12-06)
        t.eq(b.shieldMax, nil)                  -- two layers (one until 2026-12-06) until W52's health:
        t.eq(b.hpMax, 100); t.eq(b.chitinMax, 20)   -- health and a chitin bar (health.lua)
        t.eq(b.fireCooldown, 0.39)       -- slower since the spit aims itself (2026-11-30; was 0.26)
        t.eq(b.bulletSpeed, 640)
        t.eq(b.invulnTime, 1.0)          -- 1.3 until W52: a light hit gives less (health.lua iframes)
        t.eq(b.damage, 1)
    end,

    ["phase 1 stats exist and are positive"] = function(t)
        local b = Stats.BASE
        t.eq(b.maxLives, nil, "lives were replaced by shields")
        for _, k in ipairs({ "hpMax", "chitinMax", "dashCooldown", "dashDistance",
            "bombKills", "bombRadius", "bombDamage" }) do
            t.ok(type(b[k]) == "number" and b[k] > 0, k)
        end
    end,

    ["no modifiers returns an equal copy"] = function(t)
        local s = Stats.derive(Stats.BASE, {})
        for k, v in pairs(Stats.BASE) do t.eq(s[k], v, k) end
        s.moveSpeed = 1
        t.eq(Stats.BASE.moveSpeed, 374, "derive must not alias the base table")
    end,

    ["adds sum before multipliers apply"] = function(t)
        local s = Stats.derive(Stats.BASE, {
            { stat = "damage", add = 1 },
            { stat = "damage", add = 2 },
            { stat = "damage", mul = 2 },
        })
        t.eq(s.damage, (1 + 1 + 2) * 2)
    end,

    ["multipliers compound"] = function(t)
        local s = Stats.derive(Stats.BASE, {
            { stat = "fireCooldown", mul = 0.5 },
            { stat = "fireCooldown", mul = 0.5 },
        })
        t.near(s.fireCooldown, Stats.BASE.fireCooldown * 0.25)
    end,

    ["deriving twice from the same inputs is stable"] = function(t)
        local mods = { { stat = "moveSpeed", add = 20, mul = 1.1 } }
        local a = Stats.derive(Stats.BASE, mods)
        local b = Stats.derive(Stats.BASE, mods)
        t.near(a.moveSpeed, (Stats.BASE.moveSpeed + 20) * 1.1)
        t.eq(a.moveSpeed, b.moveSpeed)
    end,

    ["unknown stat errors"] = function(t)
        t.errors(function()
            Stats.derive(Stats.BASE, { { stat = "warpFactor", add = 1 } })
        end, "unknown stat")
    end,
}
