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

    -- The pad's layout (2026-12-05): SWAPPED trades the dash and the Jaw.
    ["the pad's layout: swapped, the dash and the Jaw trade buttons, the menus' back stays"] = function(t)
        local d, b = Controls.padActions(true, false)
        t.ok(d and not b, "standard: A dashes")
        Controls.applyPad(true)
        d, b = Controls.padActions(true, false)
        t.ok(b and not d, "swapped: A is the Jaw")
        t.eq(Controls.PROMPTS.xbox.dash, "B / LB"); t.eq(Controls.PROMPTS.xbox.bomb, "A / RB")
        t.eq(Controls.PROMPTS.xbox.bombShort, "A", "the Jaw's short prompt")
        t.eq(Controls.PROMPTS.playstation.bombShort, "CROSS")
        t.eq(Controls.PROMPTS.xbox.back, "B", "menus still go back on B")
        Controls.applyPad(false)
        t.eq(Controls.PROMPTS.xbox.dash, "A / RB", "standard again")
        t.eq(Controls.PROMPTS.xbox.bombShort, "B")
        -- (Saved as the pad's map since full remapping: settings.lua padMap.)
        local s = Settings.defaults()
        t.eq(s.padMap, Controls.padMapText(Controls.PAD_DEFAULT))
        s.padMap = Controls.padMapText(Controls.PAD_SWAPPED)
        t.eq(Settings.parse(Settings.serialize(s)).padMap, s.padMap, "saved")
    end,

    ["the prompts show the keys as bound"] = function(t)
        Controls.applyKeys({ dash = "j", jaw = "lctrl" })
        t.eq(Controls.PROMPTS.keyboard.dash, "J")
        t.eq(Controls.PROMPTS.keyboard.bomb, "CTRL")
        Controls.applyKeys({})
        t.eq(Controls.PROMPTS.keyboard.dash, "SHIFT", "back to the defaults")
        t.eq(Controls.PROMPTS.keyboard.bomb, "SPACE")
    end,

    ["WASD moves by place on any keyboard layout"] = function(t)
        for _, k in ipairs({ "w", "a", "s", "d", "q", "e", "space", "lshift" }) do
            t.eq(Controls.positional(k, k), k, "US layout: " .. k .. " as is")
        end
        -- AZERTY: Z, Q, S, D sit where W, A, S, D are on a US keyboard.
        t.eq(Controls.positional("z", "w"), "w", "AZERTY Z moves up")
        t.eq(Controls.positional("q", "a"), "a", "AZERTY Q moves left")
        t.eq(Controls.positional("a", "q"), nil, "AZERTY A: not a second left")
        t.eq(Controls.positional("w", "z"), nil, "AZERTY W: not a second up")
        t.eq(Controls.positional("e", "e"), "e", "other letters keep theirs")
        t.eq(Controls.positional("w", nil), "w", "a key without a place: as is")
        Controls.applyLayout(function(sc) return ({ w = "z", a = "q", s = "s", d = "d" })[sc] end)
        t.eq(Controls.PROMPTS.keyboard.move, "ARROWS / ZQSD")
        Controls.applyLayout(function() error("no keyboard") end)
        t.eq(Controls.PROMPTS.keyboard.move, "ARROWS / WASD", "unreadable: WASD")
        Controls.applyLayout(function(sc) return sc end)
        t.eq(Controls.PROMPTS.keyboard.move, "ARROWS / WASD")
    end,

    ["full remapping: every play action rebinds; a key another holds swaps them"] = function(t)
        Controls.applyKeys({})
        t.eq(Controls.translate("w", "w"), "w", "the default: W moves up")
        -- MOVE UP onto I: YOUR BODY, which held I, takes W's place.
        local ok, swapped = Controls.bind("up", "i", "i")
        t.ok(ok, "bound"); t.eq(swapped, "body", "swapped with YOUR BODY")
        t.eq(Controls.translate("i", "i"), "w", "I moves up now")
        t.eq(Controls.translate("w", "w"), "i", "and W opens YOUR BODY")
        -- PAUSE onto K: the old P does nothing.
        t.ok(Controls.bind("pause", "k", "k"))
        t.eq(Controls.translate("k", "k"), "p")
        t.eq(Controls.translate("p", "p"), nil, "P no longer pauses")
        -- The dash and the Jaw swap too.
        local ok2, sw2 = Controls.bind("dash", "space", "space")
        t.ok(ok2); t.eq(sw2, "jaw")
        t.eq(Controls.keys.jaw, "shift"); t.eq(Controls.keys.dash, "space")
        Controls.applyKeys({})
        t.eq(Controls.translate("i", "i"), "i", "reset: back to the defaults")
    end,

    ["what a binding may take"] = function(t)
        Controls.applyKeys({})
        for _, k in ipairs({ "escape", "return", "tab", "up", "left", "r", "b", "u", "x", "o", "1", "f5", "lalt", "" }) do
            t.ok(not Controls.validBinding("up", k), k .. ": fixed, for every action")
            t.ok(not Controls.validBinding("dash", k), k .. ": fixed for the dash too")
        end
        t.ok(not Controls.validBinding("up", "e"), "a moving key never takes the Collection's letters")
        t.ok(Controls.validBinding("dash", "e"), "the dash may (it acts only in play)")
        t.ok(not Controls.validBinding("dash", "w"), "the dash never takes a moving letter")
        t.ok(Controls.validBinding("up", "@w") and not Controls.validBinding("dash", "@w"), "a place: moving only")
        t.ok(not Controls.bind("up", "escape", "escape"), "refused")
        t.eq(Controls.keys.up, "@w", "unchanged")
        -- A swap that would hand the dash a moving letter is refused.
        Controls.applyKeys({})
        t.ok(not Controls.bind("dash", "w", "w"), "the dash onto MOVE UP's key: refused")
        t.ok(not Controls.bind("up", "lshift", "lshift"), "MOVE UP onto the dash's Shift would hand it W's place: refused")
        -- A file with one key twice: the second goes back to its default.
        local K = Controls.setKeys({ up = "k", pause = "k" })
        t.eq(K.up, "k"); t.eq(K.pause, "p")
        Controls.applyKeys({})
    end,

    ["the prompts read every binding"] = function(t)
        Controls.applyLayout(function(sc) return sc end)
        Controls.applyKeys({ up = "i", body = "@w", pause = "k", mute = "n", dash = "j" })
        local P = Controls.PROMPTS.keyboard
        t.eq(P.move, "ARROWS / IASD")
        t.eq(P.pause, "K OR ESC"); t.eq(P.mute, "N"); t.eq(P.dash, "J")
        t.eq(P.inspect, "W / MOUSE"); t.eq(P.body, "W")
        Controls.applyKeys({})
        t.eq(P.move, "ARROWS / WASD")
    end,

    ["the pad: each play button does the action its map gives it; the menus keep theirs"] = function(t)
        Controls.setPadMap({})
        local _, d, b = Controls.button("a", "playing")
        t.ok(d and not b, "A dashes by default")
        Controls.setPadMap({ x = "dash", a = "none", y = "jaw", b = "body" })
        _, d = Controls.button("x", "playing"); t.ok(d, "X dashes now")
        local k
        k, d = Controls.button("a", "playing"); t.ok(not d and k == nil, "A does nothing in play")
        k = Controls.button("b", "playing"); t.eq(k, "i", "B opens YOUR BODY")
        _, _, b = Controls.button("y", "playing"); t.ok(b, "Y is the Jaw")
        t.eq(Controls.button("a", "title"), "return", "the title's A still hunts")
        t.eq(Controls.button("y", "draft"), "i", "the picks' Y still inspects")
        t.eq(Controls.button("start", "playing"), "p", "Start still pauses")
        t.eq(Controls.PROMPTS.xbox.dash, "X / RB", "the prompts follow")
        t.eq(Controls.PROMPTS.xbox.body, "B")
        -- Stepping a button's action; the map kept as text.
        Controls.setPadMap({})
        t.eq(Controls.stepPadAction("x", 1), "dash", "none -> dash (wraps)")
        t.eq(Controls.stepPadAction("x", -1), "none")
        local back = Controls.parsePadMap(Controls.padMapText(Controls.PAD_SWAPPED))
        for _, btn in ipairs(Controls.PAD_BUTTONS) do t.eq(back[btn], Controls.PAD_SWAPPED[btn], btn) end
        t.eq(Controls.parsePadMap("a:fly,zz:dash,b:jaw").b, "jaw", "the unknown left out")
        -- The triggers.
        Controls.setPadMap({ lefttrigger = "body" })
        local td, tj, tb = Controls.triggerActions(true, true)
        t.ok(td and not tj and tb, "RT dashes, LT opens YOUR BODY")
        Controls.setPadMap({})
    end,
}
