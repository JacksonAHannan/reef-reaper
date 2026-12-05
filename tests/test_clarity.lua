-- The readability prototypes (clarity.lua; 2026-12-05, the owner's pick:
-- each its own setting, off until kept).
local Clarity = require("clarity")
local Settings = require("settings")

return {
    ["the four prototypes are off by default, kept when on, and an older file keeps them off"] = function(t)
        local d = Settings.defaults()
        for k in pairs(Settings.CLARITY) do t.eq(d[k], false, k .. " off by default") end
        local s = Settings.defaults()
        for k in pairs(Settings.CLARITY) do s[k] = true end
        local back = Settings.parse(Settings.serialize(s))
        for k in pairs(Settings.CLARITY) do t.eq(back[k], true, k .. " kept") end
        local old = Settings.parse("hudScale = 1\n")
        for k in pairs(Settings.CLARITY) do t.eq(old[k], false, k .. " off in an older file") end
        t.eq(Settings.parse("chitinPips = maybe\n").chitinPips, false, "a bad value: off")
        local one = Settings.defaults()
        one.fadeOwnFx = true
        local b1 = Settings.parse(Settings.serialize(one))
        t.eq(b1.fadeOwnFx, true); t.eq(b1.creatureMarker, false); t.eq(b1.growAtMolts, false)
    end,

    ["your effects thin to the floor at the creature and are whole from 80 screen px"] = function(t)
        t.eq(Clarity.FADE_RADIUS, 80)
        t.near(Clarity.fadeAt(0), Clarity.FADE_FLOOR, 1e-9, "at the creature")
        t.near(Clarity.fadeAt(Clarity.FADE_INNER), Clarity.FADE_FLOOR, 1e-9, "inside the inner ring")
        t.near(Clarity.fadeAt(80), 1, 1e-9, "at the radius")
        t.near(Clarity.fadeAt(500), 1, 1e-9, "far away")
        local a, b = Clarity.fadeAt(40), Clarity.fadeAt(60)
        t.ok(a > Clarity.FADE_FLOOR and a < b and b < 1, "rising between")
        t.near(Clarity.fadeAt(160, 160), 1, 1e-9, "a wider radius (a grown creature)")
        t.near(Clarity.fadeAt(Clarity.FADE_INNER * 2, 160), Clarity.FADE_FLOOR, 1e-9, "its inner ring widens with it")
    end,

    ["grown at each molt, the creature reads bigger on screen, never smaller"] = function(t)
        local Waves = require("waves")
        t.near(Clarity.growK(1), 1, 1e-9, "wave 1: its own size")
        local last = 1
        for d, scale in ipairs(Waves.WORLD_SCALE) do
            local on = Clarity.onScreen(scale)
            t.ok(on >= last - 1e-9, "depth " .. d .. ": no smaller on screen than the depth before")
            t.ok(Clarity.growK(scale) >= scale - 1e-9, "depth " .. d .. ": drawn at least the camera's pull-back")
            last = on
        end
        t.near(Clarity.onScreen(1.2), 1.1, 1e-6, "the first molt: 10% bigger on screen")
        t.near(Clarity.onScreen(1.44), 1.21, 1e-6, "the second: 21%")
    end,

    ["the pips: faint at rest, lit by a hit with the lost layer flashing, then faint again"] = function(t)
        local P = Clarity.newPips()
        Clarity.stepPips(P, 1 / 60, 3, 3)
        t.near(Clarity.pipAlpha(P, 3, 3), Clarity.REST_A, 1e-9, "faint at rest")
        t.eq(Clarity.pipKind(P, 3, 3, 0, 1), "full")
        Clarity.stepPips(P, 1 / 60, 2, 3)
        t.eq(P.crackAt, 3, "the third layer cracked")
        t.near(Clarity.pipAlpha(P, 2, 3), 1, 1e-9, "the row lit")
        local seen = {}
        for i = 0, 15 do seen[Clarity.pipKind(P, 3, 2, i / 32, 1)] = true end
        t.ok(seen.crack and seen.empty, "the cracked layer flashes")
        t.eq(Clarity.pipKind(P, 3, 2, 1 / 32, 0), "crack", "reduced flashes: steady")
        t.eq(Clarity.pipKind(P, 2, 2, 0, 1), "full", "the others stay whole")
        for _ = 1, math.ceil(Clarity.ALERT * 60) + 1 do Clarity.stepPips(P, 1 / 60, 2, 3) end
        t.eq(Clarity.pipKind(P, 3, 2, 0, 1), "empty", "the flash ran out")
        t.near(Clarity.pipAlpha(P, 2, 3), Clarity.REST_A, 1e-9, "faint again")
        Clarity.stepPips(P, 1 / 60, 3, 3)
        t.ok(Clarity.pipAlpha(P, 3, 3) > Clarity.REST_A, "a mend lights it too")
        t.eq(P.crackAt, nil, "and cracks nothing")
    end,

    ["low chitin is never faint: the last of several, and none left"] = function(t)
        local P = Clarity.newPips()
        Clarity.stepPips(P, 5, 1, 3)
        t.eq(Clarity.low(1, 3), 1); t.eq(Clarity.low(0, 3), 2); t.eq(Clarity.low(2, 3), 0)
        t.eq(Clarity.low(1, 1), 0, "one of one is the creature's whole shell, not low")
        t.eq(Clarity.low(0, 0), 0, "no chitin to show")
        t.near(Clarity.pipAlpha(P, 1, 3), 1, 1e-9, "the last layer: lit")
        t.near(Clarity.pipAlpha(P, 0, 3), 1, 1e-9, "none left: lit")
    end,
}
