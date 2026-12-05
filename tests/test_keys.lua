-- The keyboard's dash and Jaw keys, rebindable (controls.lua, settings.lua;
-- 2026-12-04, overnight on the owner's standing approval).
local Controls = require("controls")
local Settings = require("settings")

return {
    ["the default keys: Shift dashes, Space is the Jaw"] = function(t)
        t.ok(Controls.matches("lshift", "shift") and Controls.matches("rshift", "shift"), "either Shift")
        t.ok(Controls.matches("space", "space"))
        t.ok(not Controls.matches("space", "shift"))
        local s = Settings.defaults()
        t.eq(s.keyDash, "shift"); t.eq(s.keyJaw, "space")
    end,

    ["a key the game uses for something else cannot be bound"] = function(t)
        for _, k in ipairs({ "escape", "return", "up", "w", "a", "s", "d", "p", "m", "i", "tab", "f11", "f3", "r", "b", "u", "x", "1", "" }) do
            t.ok(not Controls.bindable(k), k .. " is taken")
        end
        for _, k in ipairs({ "space", "lshift", "lctrl", "j", "k", "l", "z", "c", "v" }) do
            t.ok(Controls.bindable(k), k .. " may be bound")
        end
    end,

    ["the bindings are saved, a bad one keeps its default"] = function(t)
        local s = Settings.defaults()
        s.keyDash, s.keyJaw = "j", "k"
        local back = Settings.parse(Settings.serialize(s))
        t.eq(back.keyDash, "j"); t.eq(back.keyJaw, "k")
        t.eq(Settings.parse("keyDash = escape").keyDash, "shift", "a taken key: its default")
        t.eq(Settings.parse("hudScale = 1").keyJaw, "space", "an older file: the defaults")
    end,

    ["the prompts show the keys as bound"] = function(t)
        Controls.applyKeys({ dash = "j", jaw = "lctrl" })
        t.eq(Controls.PROMPTS.keyboard.dash, "J")
        t.eq(Controls.PROMPTS.keyboard.bomb, "CTRL")
        Controls.applyKeys({})
        t.eq(Controls.PROMPTS.keyboard.dash, "SHIFT", "back to the defaults")
        t.eq(Controls.PROMPTS.keyboard.bomb, "SPACE")
    end,
}
