-- Reef Reaper -- gamepad mapping and on-screen control prompts.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls, so it can be tested headless.
--
-- Button names are SDL's (LOVE's gamepad API): "a" is the bottom face button
-- (Xbox A, PlayStation Cross), "b" the right one (Xbox B, PlayStation Circle).

local Controls = {}

Controls.DEADZONE = 0.25       -- stick travel ignored around the centre
Controls.TRIGGER_PRESS = 0.5   -- trigger travel that counts as a press

-- Radial deadzone, rescaled so movement ramps up smoothly from the edge of
-- the deadzone to full speed. Returns a vector of length 0..1.
function Controls.stick(x, y)
    local mag = math.sqrt(x * x + y * y)
    local dz = Controls.DEADZONE
    if mag <= dz then return 0, 0 end
    local scaled = math.min(1, (mag - dz) / (1 - dz))
    return x / mag * scaled, y / mag * scaled
end

-- What a gamepad button does in the given game mode. Returns
--   key   (string or nil): passed on like a keyboard key
--   dash, bomb (booleans): one-shot actions for the next simulation tick
-- Restart after game over or victory is Start only, so mashing Dash or Bomb
-- as a run ends never skips the summary screen.
-- In the draft, the bottom face button takes the focused card or button
-- and the top one rerolls; the D-pad and stick move the focus (polled, not
-- mapped here).
function Controls.button(button, mode)
    if mode == "draft" then
        if button == "a" then return "return", false, false end
        if button == "x" then return "r", false, false end      -- reroll (Y inspects)
        if button == "y" then return "i", false, false end      -- inspect the focused thing
        return nil, false, false
    end
    if button == "y" and (mode == "playing" or mode == "waveclear" or mode == "paused") then
        return "i", false, false                                -- inspect: YOUR BODY
    end
    -- Y (Triangle) opens the Workshop between runs.
    if button == "y" and (mode == "title" or mode == "gameover" or mode == "victory") then
        return "tab", false, false
    end
    -- On the title screen the D-pad chooses the creature.
    if mode == "title" and (button == "dpleft" or button == "dpright") then
        return (button == "dpleft") and "left" or "right", false, false
    end
    local inMenu = (mode == "title" or mode == "gameover" or mode == "victory")
    if button == "start" then
        return inMenu and "return" or "p", false, false
    elseif button == "back" then
        -- Back (View, Share) opens the settings on the title and pause screens.
        if mode == "title" or mode == "paused" then return "o", false, false end
        if not inMenu then return "p", false, false end
    elseif button == "a" then
        if mode == "title" then return "return", false, false end
        return nil, true, false
    elseif button == "rightshoulder" then
        return nil, true, false
    elseif button == "b" or button == "leftshoulder" then
        return nil, false, true
    end
    return nil, false, false
end

-- Prompt text per input family. RT/R2 also dash and LT/L2 also bomb; they
-- are left out of the prompts to keep them short.
Controls.PROMPTS = {
    keyboard = {
        move = "ARROWS / WASD", dash = "SHIFT", bomb = "SPACE", bombShort = "SPACE",
        pause = "P OR ESC", start = "ENTER", restart = "ENTER OR R",
        mute = "M", settings = "O", workshop = "TAB",
        choose = "ARROWS / 1-3", take = "ENTER", reroll = "R", banish = "B", inspect = "I / MOUSE", sell = "X / RIGHT-CLICK", upgrade = "U", putBack = "ESC",
    },
    xbox = {
        move = "LEFT STICK / D-PAD", dash = "A / RB", bomb = "B / LB", bombShort = "B",
        pause = "START", start = "START OR A", restart = "START",
        choose = "D-PAD", take = "A", reroll = "X", settings = "VIEW", workshop = "Y", inspect = "Y", upgrade = "X", putBack = "B",
        back = "B",
    },
    playstation = {
        move = "LEFT STICK / D-PAD", dash = "CROSS / R1", bomb = "CIRCLE / L1", bombShort = "CIRCLE",
        pause = "OPTIONS", start = "OPTIONS OR CROSS", restart = "OPTIONS",
        choose = "D-PAD", take = "CROSS", reroll = "SQUARE", settings = "SHARE", workshop = "TRIANGLE", inspect = "TRIANGLE", upgrade = "SQUARE", putBack = "CIRCLE",
        back = "CIRCLE",
    },
}

-- The keyboard's dash and Jaw keys can be rebound (2026-12-04, overnight on
-- the owner's standing approval: control remapping, a 1.0 basic). A binding
-- is a LOVE key name; "shift" is either Shift. Keys the game already uses
-- for moving, menus and the rest cannot be taken.
Controls.DEFAULT_KEYS = { dash = "shift", jaw = "space" }
Controls.RESERVED = {
    escape = true, ["return"] = true, kpenter = true, backspace = true, tab = true,
    up = true, down = true, left = true, right = true, w = true, a = true, s = true, d = true,
    p = true, m = true, o = true, i = true, r = true, b = true, u = true, x = true, f11 = true,
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true,
}
-- Whether key may be bound (a function key, the reserved and the empty may not).
function Controls.bindable(key)
    if type(key) ~= "string" or key == "" or Controls.RESERVED[key] then return false end
    if key:match("^f%d+$") then return false end
    return true
end
-- Whether a pressed key is the binding (shift: either Shift; a Shift or
-- Ctrl key bound on one side takes both sides).
function Controls.matches(key, binding)
    if not binding then return false end
    if binding == "shift" then return key == "lshift" or key == "rshift" end
    if binding == "lshift" or binding == "rshift" then return key == "lshift" or key == "rshift" end
    if binding == "lctrl" or binding == "rctrl" then return key == "lctrl" or key == "rctrl" end
    return key == binding
end
-- A binding as a prompt shows it.
function Controls.keyName(binding)
    local names = { shift = "SHIFT", lshift = "SHIFT", rshift = "SHIFT", lctrl = "CTRL", rctrl = "CTRL",
        lalt = "ALT", ralt = "ALT", space = "SPACE", lgui = "SUPER", rgui = "SUPER" }
    return names[binding] or tostring(binding):upper()
end
-- Moving by place, not by letter (2026-12-05, overnight: other keyboard
-- layouts): W, A, S and D are read where they sit on a US keyboard, so ZQSD
-- moves on AZERTY and the same four keys on any layout; a W, A, S or D
-- printed elsewhere does nothing (nil), so no direction has two keys. Every
-- other key keeps its letter. scancode nil (a key sent by a script): as is.
Controls.MOVE_LETTERS = { w = true, a = true, s = true, d = true }
function Controls.positional(key, scancode)
    if scancode == nil then return key end
    if Controls.MOVE_LETTERS[scancode] then return scancode end
    if Controls.MOVE_LETTERS[key] then return nil end
    return key
end
-- The move prompt with the four keys as this keyboard prints them (keyAt:
-- love.keyboard.getKeyFromScancode); WASD when they can't be read.
function Controls.applyLayout(keyAt)
    local s = ""
    for _, sc in ipairs({ "w", "a", "s", "d" }) do
        local ok, k = pcall(keyAt, sc)
        if not ok or type(k) ~= "string" or #k ~= 1 then s = "WASD"; break end
        s = s .. k:upper()
    end
    Controls.PROMPTS.keyboard.move = "ARROWS / " .. s
end
-- The keyboard prompts with the bindings in them.
function Controls.applyKeys(keys)
    local K = Controls.PROMPTS.keyboard
    K.dash = Controls.keyName(keys.dash or Controls.DEFAULT_KEYS.dash)
    K.bomb = Controls.keyName(keys.jaw or Controls.DEFAULT_KEYS.jaw)
    K.bombShort = K.bomb
end

-- The pad's layout (2026-12-05, overnight: the pad's half of control
-- remapping): SWAPPED trades the dash and the Jaw, A/RB/RT with B/LB/LT, in
-- play only (the menus keep A to choose and B to go back: PROMPTS.back).
Controls.PAD_SWAP = false
local PAD_BASE = {}
for _, fam in ipairs({ "xbox", "playstation" }) do
    local P = Controls.PROMPTS[fam]
    PAD_BASE[fam] = { dash = P.dash, bomb = P.bomb, bombShort = P.bombShort, dashShort = P.dash:match("^(%S+)") }
end
function Controls.applyPad(swap)
    Controls.PAD_SWAP = swap and true or false
    for fam, b in pairs(PAD_BASE) do
        local P = Controls.PROMPTS[fam]
        if Controls.PAD_SWAP then P.dash, P.bomb, P.bombShort = b.bomb, b.dash, b.dashShort
        else P.dash, P.bomb, P.bombShort = b.dash, b.bomb, b.bombShort end
    end
end
-- A pad press's dash and Jaw, as the layout has them.
function Controls.padActions(dash, bomb)
    if Controls.PAD_SWAP then return bomb, dash end
    return dash, bomb
end

-- Which prompt family suits a controller, from the name the OS reports.
function Controls.family(name)
    local n = (name or ""):lower()
    if n:find("ps%d") or n:find("playstation") or n:find("dualshock")
        or n:find("dualsense") or n:find("wireless controller") then
        return "playstation"
    end
    return "xbox"
end

return Controls
