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
    },
    playstation = {
        move = "LEFT STICK / D-PAD", dash = "CROSS / R1", bomb = "CIRCLE / L1", bombShort = "CIRCLE",
        pause = "OPTIONS", start = "OPTIONS OR CROSS", restart = "OPTIONS",
        choose = "D-PAD", take = "CROSS", reroll = "SQUARE", settings = "SHARE", workshop = "TRIANGLE", inspect = "TRIANGLE", upgrade = "SQUARE", putBack = "CIRCLE",
    },
}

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
