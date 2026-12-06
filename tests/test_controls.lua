local Controls = require("controls")

local function len(x, y) return math.sqrt(x * x + y * y) end

return {
    ["small stick drift is ignored"] = function(t)
        local x, y = Controls.stick(0.2, -0.1)
        t.eq(x, 0); t.eq(y, 0)
    end,

    ["stick output ramps from zero to full"] = function(t)
        local dz = Controls.DEADZONE
        local x1 = Controls.stick(dz + 0.01, 0)
        t.ok(x1 > 0 and x1 < 0.05, "just past the deadzone is slow: " .. x1)
        local x2 = Controls.stick(1, 0)
        t.near(x2, 1, 1e-9, "full tilt is full speed")
        local hx, hy = Controls.stick(0.9, 0.9)          -- corner of a square gate
        t.near(len(hx, hy), 1, 1e-9, "never faster than full speed")
        t.ok(hx > 0 and hy > 0, "keeps the direction")
    end,

    ["face buttons dash and bomb during play"] = function(t)
        local key, dash, bomb = Controls.button("a", "playing")
        t.eq(key, nil); t.eq(dash, true); t.eq(bomb, false)
        key, dash, bomb = Controls.button("b", "rescue")
        t.eq(key, nil); t.eq(dash, false); t.eq(bomb, true)
        _, dash = Controls.button("rightshoulder", "playing"); t.eq(dash, true)
        _, _, bomb = Controls.button("leftshoulder", "playing"); t.eq(bomb, true)
    end,

    ["start starts, pauses and resumes"] = function(t)
        t.eq((Controls.button("start", "title")), "return")
        t.eq((Controls.button("a", "title")), "return")
        t.eq((Controls.button("start", "playing")), "p")
        t.eq((Controls.button("start", "paused")), "p")
        t.eq((Controls.button("back", "playing")), "p")
    end,

    ["back opens the settings on the title and pause screens"] = function(t)
        t.eq((Controls.button("back", "title")), "o")
        t.eq((Controls.button("back", "paused")), "o")
        t.eq((Controls.button("back", "playing")), "p", "in play it still pauses")
        for _, fam in ipairs({ "keyboard", "xbox", "playstation" }) do
            t.ok(type(Controls.PROMPTS[fam].settings) == "string", fam .. ".settings")
        end
    end,

    ["only start restarts after game over or victory"] = function(t)
        for _, mode in ipairs({ "gameover", "victory" }) do
            t.eq((Controls.button("start", mode)), "return", mode)
            for _, b in ipairs({ "a", "b", "back", "leftshoulder", "rightshoulder" }) do
                t.eq((Controls.button(b, mode)), nil, b .. " must not restart from " .. mode)
            end
        end
    end,

    -- (Y / Triangle inspects since the UI overhaul, 2026-11-30; reroll moved to X / Square.)
    ["in the draft, face buttons take, reroll and inspect; dash and bomb do nothing"] = function(t)
        t.eq((Controls.button("a", "draft")), "return")
        t.eq((Controls.button("x", "draft")), "r")
        t.eq((Controls.button("y", "draft")), "i")
        for _, b in ipairs({ "b", "leftshoulder", "rightshoulder", "start", "back" }) do
            local key, dash, bomb = Controls.button(b, "draft")
            t.eq(key, nil, b); t.eq(dash, false, b); t.eq(bomb, false, b)
        end
        for _, fam in ipairs({ "keyboard", "xbox", "playstation" }) do
            for _, k in ipairs({ "choose", "take", "reroll", "inspect" }) do
                t.ok(type(Controls.PROMPTS[fam][k]) == "string", fam .. "." .. k)
            end
        end
    end,

    ["playstation pads get playstation prompts"] = function(t)
        t.eq(Controls.family("PS4 Controller"), "playstation")
        t.eq(Controls.family("DualSense Wireless Controller"), "playstation")
        t.eq(Controls.family("Xbox Series X Controller"), "xbox")
        t.eq(Controls.family(nil), "xbox")
        for _, fam in ipairs({ "keyboard", "xbox", "playstation", "deck" }) do
            local p = Controls.PROMPTS[fam]
            for _, k in ipairs({ "move", "dash", "bomb", "bombShort", "pause", "start", "restart" }) do
                t.ok(type(p[k]) == "string", fam .. "." .. k)
            end
        end
    end,

    -- (The Steam Deck, 2026-12-06, W32. LOVE 11.5 bundles SDL 2.28: the Deck's
    -- own controller is "Steam Deck", vendor 0x28de, product 0x1205; under
    -- Steam's input every pad is the "Steam Virtual Gamepad", 0x28de, 0x11ff.)
    ["a GUID's vendor and product ids are read from SDL's form"] = function(t)
        local vid, pid = Controls.guidIds("03000000de2800000512000011010000")
        t.eq(vid, 0x28de); t.eq(pid, 0x1205)
        vid, pid = Controls.guidIds("03000000de280000ff11000000007700")
        t.eq(vid, 0x28de); t.eq(pid, 0x11ff)
        t.eq((Controls.guidIds("030000005e0400008e02000014010000")), 0x045e)
        t.eq((Controls.guidIds("not a guid")), nil)
        t.eq((Controls.guidIds(nil)), nil)
        t.eq((Controls.guidIds("0300a1c85e040000000000000000a1c8")), nil, "a checksum form has no ids")
    end,

    ["the Deck's own controller gets the Deck's labels, by name or by ids"] = function(t)
        t.eq(Controls.family("Steam Deck"), "deck")
        t.eq(Controls.family("Steam Deck Controller"), "deck")
        t.eq(Controls.family("Controller", "03000000de2800000512000011010000"), "deck")
    end,

    ["the Steam Virtual Gamepad takes the Deck's labels only on a Deck"] = function(t)
        local guid = "03000000de280000ff11000000007700"
        t.eq(Controls.family("Steam Virtual Gamepad", guid, true), "deck")
        t.eq(Controls.family("Xbox 360 Controller", guid, true), "deck", "by its ids when the name is the emulated pad's")
        t.eq(Controls.family("Steam Virtual Gamepad", guid, false), "xbox", "a PC under Steam Input")
        t.eq(Controls.family("Steam Virtual Gamepad"), "xbox")
        t.eq(Controls.family("Xbox Series X Controller", "030000005e040000130b000001050000", true), "xbox", "a real Xbox pad on a Deck's dock")
        t.eq(Controls.family("DualSense Wireless Controller", "03000000de280000ff11000000007700", true), "playstation")
    end,

    ["the Deck's prompts read as the Deck labels its buttons"] = function(t)
        local p = Controls.PROMPTS.deck
        t.eq(p.take, "A"); t.eq(p.back, "B"); t.eq(p.reroll, "X"); t.eq(p.inspect, "Y")
        t.eq(p.pause, "MENU"); t.eq(p.settings, "VIEW")
        t.eq(p.dash, "A / R1"); t.eq(p.bomb, "B / L1")
        t.eq(Controls.PAD_NAMES.deck.shoulders, "L1/R1")
        t.eq(Controls.PAD_NAMES.deck.lefttrigger, "L2"); t.eq(Controls.PAD_NAMES.deck.righttrigger, "R2")
        t.eq(Controls.padNamesOf(Controls.PROMPTS.deck).shoulders, "L1/R1")
        t.eq(Controls.padNamesOf(Controls.PROMPTS.playstation).shoulders, "L1/R1")
        t.eq(Controls.padNamesOf(Controls.PROMPTS.xbox).shoulders, "LB/RB")
        t.eq(Controls.padNamesOf(Controls.PROMPTS.keyboard).shoulders, "LB/RB", "the keyboard's callers never read it; Xbox's is the fallback")
    end,

    ["every family names every button the prompts use"] = function(t)
        for _, fam in ipairs({ "xbox", "playstation", "deck" }) do
            for _, b in ipairs({ "a", "b", "x", "y", "leftshoulder", "rightshoulder", "lefttrigger", "righttrigger",
                "menu", "view", "shoulders" }) do
                t.ok(Controls.PAD_NAMES[fam][b] ~= "pad." .. fam .. "." .. b, fam .. " lacks " .. b)
            end
        end
    end,

    -- (W29's leftover: the settings' footer said UP/DOWN on a pad, whose rows
    -- move on the D-pad only.)
    ["the settings footer names each device's own controls"] = function(t)
        local Lang = require("lang")
        for _, fam in ipairs({ "xbox", "playstation", "deck" }) do
            local names = Controls.padNamesOf(Controls.PROMPTS[fam])
            for _, k in ipairs({ "dpad_up_down", "dpad_left_right", "shoulders" }) do
                local v = names[k]
                t.ok(type(v) == "string" and v ~= "" and not v:find("pad.", 1, true), fam .. "." .. k .. ": " .. tostring(v))
            end
            local foot = Lang.t("settings.footer", { choose = names.dpad_up_down, change = names.dpad_left_right,
                tabs = names.shoulders, back = Controls.PROMPTS[fam].back })
            t.ok(not foot:find("{", 1, true), foot)
        end
        t.eq(Controls.PAD_NAMES.xbox.dpad_up_down, "D-PAD UP/DOWN")
        t.eq(Controls.PAD_NAMES.deck.dpad_left_right, "D-PAD LEFT/RIGHT")
        t.ok(Controls.key("up_down") ~= "key.up_down" and Controls.key("left_right") ~= "key.left_right", "the keyboard's names")
        local S = love.filesystem.load("source.lua")()
        local text = S.read("ui_settings.lua")
        t.ok(text:find("names.dpad_up_down", 1, true) and text:find("names.dpad_left_right", 1, true)
            and text:find("choose = choose, change = change, tabs = tabs", 1, true), "the footer reads the pad's own names")
    end,
}
