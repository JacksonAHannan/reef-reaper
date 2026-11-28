local Settings = require("settings")

return {
    ["defaults: normal HUD, full motion, windowed"] = function(t)
        local s = Settings.defaults()
        t.eq(s.hudScale, 1); t.eq(s.reducedMotion, false); t.eq(s.fullscreen, false)
    end,

    ["settings survive a save and load"] = function(t)
        local s = { hudScale = 1.5, reducedMotion = true, fullscreen = true }
        local back = Settings.parse(Settings.serialize(s))
        t.eq(back.hudScale, 1.5); t.eq(back.reducedMotion, true); t.eq(back.fullscreen, true)
    end,

    ["a damaged or foreign file falls back to defaults"] = function(t)
        local s = Settings.parse("hudScale = 7\nreducedMotion = maybe\ngarbage line\nfullscreen=true\r\n")
        t.eq(s.hudScale, 1, "an unknown scale is ignored")
        t.eq(s.reducedMotion, false, "a non-boolean is ignored")
        t.eq(s.fullscreen, true, "good lines still apply, with any spacing and line ending")
        local empty = Settings.parse(nil)
        t.eq(empty.hudScale, 1)
    end,

    ["the HUD scale steps through its sizes and wraps"] = function(t)
        t.eq(Settings.stepScale(1, 1), 1.25)
        t.eq(Settings.stepScale(1.25, 1), 1.5)
        t.eq(Settings.stepScale(1.5, 1), 1, "wraps to the smallest")
        t.eq(Settings.stepScale(1, -1), 1.5, "and backwards to the largest")
    end,
}
