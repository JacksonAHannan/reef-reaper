-- Reef Reaper -- gamepad mapping and on-screen control prompts.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls, so it can be tested headless.
--
-- Button names are SDL's (LOVE's gamepad API): "a" is the bottom face button
-- (Xbox A, PlayStation Cross), "b" the right one (Xbox B, PlayStation Circle).

local Lang = require("lang")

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
    local inMenu = (mode == "title" or mode == "gameover" or mode == "victory")
    if inMenu then
        -- Y (Triangle) opens the Workshop between runs; on the title the D-pad
        -- chooses the creature and A hunts.
        if button == "y" then return "tab", false, false end
        if mode == "title" and (button == "dpleft" or button == "dpright") then
            return (button == "dpleft") and "left" or "right", false, false
        end
        if button == "start" then return "return", false, false end
        if button == "back" then return (mode == "title") and "o" or nil, false, false end
        if button == "a" then
            if mode == "title" then return "return", false, false end
            return nil, true, false
        end
        if button == "rightshoulder" then return nil, true, false end
        if button == "b" or button == "leftshoulder" then return nil, false, true end
        return nil, false, false
    end
    -- In play (and paused): Start pauses, Back (View, Share) pauses or, paused,
    -- opens the settings; the play buttons do what the pad's map has them do.
    if button == "start" then return "p", false, false end
    if button == "back" then return (mode == "paused") and "o" or "p", false, false end
    local act = Controls.padMap[button]
    if act == "dash" then return nil, true, false end
    if act == "jaw" then return nil, false, true end
    if act == "body" then
        if mode == "playing" or mode == "waveclear" or mode == "paused" then return "i", false, false end
    end
    return nil, false, false
end

-- Prompt text per input family: PROMPTS[family][what] ("keyboard", "xbox",
-- "playstation", "deck"; take, dash, pause ...), worked out when read: the key and
-- button names from lang/en.lua ("key.<name>", "pad.<family>.<button>"),
-- the keyboard's play keys from its bindings and the pad's from its map
-- (Controls.prompt). RT/R2 also dash and LT/L2 also bomb; they are left
-- out of the prompts to keep them short.
function Controls.key(name) return Lang.t("key." .. name) end
local function either(a, b) return Lang.t("prompt.either", { a = a, b = b }) end
local function orKey(a, b) return Lang.t("prompt.or", { a = a, b = b }) end
-- The keyboard's fixed keys (the menus'), by what they do.
local KEYBOARD_FIXED = { settings = "O", reroll = "R", banish = "B", upgrade = "U" }
-- The pad's menu buttons, by what they do (the same buttons on every pad;
-- their names per family).
local PAD_FIXED = { pause = "menu", restart = "menu", take = "a", reroll = "x", settings = "view", workshop = "y",
    inspect = "y", upgrade = "x", putBack = "b", back = "b" }
local keyboardPrompt, padPrompt                     -- (below, with the bindings and the pad's map)
Controls.PROMPTS = {}
for _, fam in ipairs({ "keyboard", "xbox", "playstation", "deck" }) do
    Controls.PROMPTS[fam] = setmetatable({}, { __index = function(_, what)
        if fam == "keyboard" then return keyboardPrompt(what) end
        return padPrompt(fam, what)
    end })
end

-- Control remapping (2026-12-04, overnight: the keyboard's dash and Jaw;
-- 2026-12-05, the owner's pick for 1.0: "full key remapping"). Every play
-- action of the keyboard has a binding, and each of the pad's play buttons
-- an action.
--
-- The keyboard. A binding is a LOVE key name ("shift": either Shift), or
-- "@x": the key in x's place on a US keyboard (its scancode), so moving's
-- defaults, WASD, are ZQSD on AZERTY and the same four keys on any layout.
-- The game reads canonical keys: Controls.translate turns a press into the
-- canonical key of the action bound to it (CANON: w a s d moving, p pause, i
-- YOUR BODY, m mute), passes the dash's and the Jaw's keys as they are (play
-- matches them: Controls.matches), and drops a canonical letter no action
-- holds now (W moved off MOVE UP does nothing; an AZERTY A is not a second
-- left). The arrows, Enter, Esc and the menus' letters never move (FIXED),
-- so no binding can lock a player out of the menus.
Controls.KEY_ACTIONS = { "up", "down", "left", "right", "dash", "jaw", "pause", "body", "mute" }
-- A play action's name (the KEYBOARD tab's rows): lang/en.lua "control.key.<action>".
function Controls.actionName(a) return Lang.t("control.key." .. a) end
Controls.CANON = { up = "w", down = "s", left = "a", right = "d", pause = "p", body = "i", mute = "m" }
Controls.KEY_DEFAULTS = { up = "@w", down = "@s", left = "@a", right = "@d", dash = "shift", jaw = "space",
    pause = "p", body = "i", mute = "m" }
Controls.DEFAULT_KEYS = Controls.KEY_DEFAULTS                    -- (its first name)
Controls.FIXED = {
    escape = true, ["return"] = true, kpenter = true, backspace = true, tab = true,
    up = true, down = true, left = true, right = true, pageup = true, pagedown = true,
    r = true, b = true, u = true, x = true, o = true,                -- (the shop's and the title's letters)
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true,
    lalt = true, ralt = true, lgui = true, rgui = true, menu = true, application = true,
}
Controls.RESERVED = Controls.FIXED                               -- (its first name)
-- The Collection's letters: no moving action may take them (a menu would
-- read the move instead); the dash and the Jaw may (they act only in play).
local MENU_LETTERS = { q = true, e = true, v = true }
local CANON_LETTER = {}
for _, c in pairs(Controls.CANON) do CANON_LETTER[c] = true end
Controls.keys = {}

-- Whether binding b suits action (a canonical action may take a canonical
-- letter or a place; the dash and the Jaw neither).
function Controls.validBinding(action, b)
    if type(b) ~= "string" or b == "" then return false end
    local canon = Controls.CANON[action] ~= nil
    if b:sub(1, 1) == "@" then return canon and #b == 2 and b:sub(2):match("^%l$") ~= nil end
    if Controls.FIXED[b] or b:match("^f%d+$") then return false end
    if canon then return not MENU_LETTERS[b] end
    return not CANON_LETTER[b]
end
-- Whether key may be bound to the dash or the Jaw (its first use).
function Controls.bindable(key) return Controls.validBinding("dash", key) end

-- Whether a pressed key is the binding (shift: either Shift; a Shift or
-- Ctrl key bound on one side takes both sides).
function Controls.matches(key, binding)
    if not binding then return false end
    if binding == "shift" then return key == "lshift" or key == "rshift" end
    if binding == "lshift" or binding == "rshift" then return key == "lshift" or key == "rshift" end
    if binding == "lctrl" or binding == "rctrl" then return key == "lctrl" or key == "rctrl" end
    return key == binding
end
-- Whether a press (key, scancode) is binding b (a place: by its scancode).
function Controls.pressed(b, key, scancode)
    if not b then return false end
    if b:sub(1, 1) == "@" then return scancode ~= nil and scancode == b:sub(2) end
    return Controls.matches(key, b)
end

-- The bindings in force: t[action] for each, the default where t has none
-- or one unfit; a binding taken twice (a hand-edited file) goes back to its
-- default.
function Controls.setKeys(t)
    t = t or {}
    local K, seen = {}, {}
    for _, a in ipairs(Controls.KEY_ACTIONS) do
        local b = t[a]
        if not Controls.validBinding(a, b) then b = Controls.KEY_DEFAULTS[a] end
        local same = (b:sub(1, 1) == "@") and b:sub(2) or b
        if seen[same] then b = Controls.KEY_DEFAULTS[a]; same = (b:sub(1, 1) == "@") and b:sub(2) or b end
        seen[same] = true
        K[a] = b
    end
    Controls.keys = K
    return K
end

-- A press as the game reads it (see above). scancode nil (a key sent by a
-- script): as it is.
function Controls.translate(key, scancode)
    if scancode == nil then return key end
    local K = Controls.keys
    for _, a in ipairs(Controls.KEY_ACTIONS) do
        local canon = Controls.CANON[a]
        if canon and Controls.pressed(K[a], key, scancode) then return canon end
    end
    if Controls.pressed(K.dash, key, scancode) or Controls.pressed(K.jaw, key, scancode) then return key end
    if CANON_LETTER[key] then return nil end
    return key
end
Controls.positional = Controls.translate                         -- (its first name: WASD by place)

-- Bind action to the press (key, scancode). A press another action holds
-- swaps the two (that one takes this one's old key), unless the old key
-- does not suit it. Returns whether it was bound, and the action swapped.
function Controls.bind(action, key, scancode)
    local want = (key == "lshift" or key == "rshift") and "shift" or key
    if not Controls.validBinding(action, want) then return false end
    local K = Controls.keys
    local old = K[action]
    for _, other in ipairs(Controls.KEY_ACTIONS) do
        if other ~= action and Controls.pressed(K[other], key, scancode) then
            if not Controls.validBinding(other, old) then return false end
            K[other], K[action] = old, want
            return true, other
        end
    end
    K[action] = want
    return true
end

-- A binding as a prompt shows it (a place: the key this keyboard has there,
-- when known: Controls.applyLayout).
-- (The named keys: "key.<name>".)
local KEY_NAMES = { shift = "shift", lshift = "shift", rshift = "shift", lctrl = "ctrl", rctrl = "ctrl",
    lalt = "alt", ralt = "alt", space = "space", lgui = "super", rgui = "super" }
function Controls.keyName(binding)
    binding = tostring(binding)
    if binding:sub(1, 1) == "@" then
        local k
        if Controls.keyAt then
            local ok, got = pcall(Controls.keyAt, binding:sub(2))
            if ok and type(got) == "string" and #got == 1 then k = got end
        end
        return (k or binding:sub(2)):upper()
    end
    return KEY_NAMES[binding] and Controls.key(KEY_NAMES[binding]) or binding:upper()
end

-- A keyboard prompt: the play keys from the bindings (and the four moving
-- keys as this keyboard prints them), the menus' keys fixed.
function keyboardPrompt(what)
    local K = Controls.keys or {}
    local function name(a) return Controls.keyName(K[a] or Controls.KEY_DEFAULTS[a]) end
    if what == "move" then
        local move = name("up") .. name("left") .. name("down") .. name("right")
        return either(Controls.key("arrows"),
            (#move == 4) and move or (name("up") .. " " .. name("left") .. " " .. name("down") .. " " .. name("right")))
    elseif what == "dash" then return name("dash")
    elseif what == "bomb" or what == "bombShort" then return name("jaw")
    elseif what == "pause" then return orKey(name("pause"), Controls.key("esc"))
    elseif what == "mute" then return name("mute")
    elseif what == "inspect" then return either(name("body"), Controls.key("mouse"))
    elseif what == "body" then return name("body")
    elseif what == "start" or what == "take" then return Controls.key("enter")
    elseif what == "restart" then return orKey(Controls.key("enter"), "R")
    elseif what == "workshop" then return Controls.key("tab")
    elseif what == "choose" then return either(Controls.key("arrows"), "1-3")
    elseif what == "sell" then return either("X", Controls.key("right_click"))
    elseif what == "putBack" then return Controls.key("esc")
    end
    return KEYBOARD_FIXED[what]
end
-- The keys' layout: keyAt is love.keyboard.getKeyFromScancode (nil: unknown).
function Controls.applyLayout(keyAt)
    Controls.keyAt = keyAt
end
-- The bindings in force (all of them: t[action], defaults for the rest),
-- and the keyboard's prompts with them.
function Controls.applyKeys(t)
    Controls.setKeys(t)
end

-- The pad (the owner's pick: full remapping). Each of its play buttons
-- (PAD_BUTTONS) does one action in play (PAD_ACTIONS: the dash, the Jaw,
-- YOUR BODY, or nothing); the menus keep their own (A chooses, B goes back,
-- Y inspects, Start pauses, View opens the settings). PAD_SWAPPED is the
-- old PAD LAYOUT's SWAPPED.
Controls.PAD_BUTTONS = { "a", "b", "x", "y", "leftshoulder", "rightshoulder", "lefttrigger", "righttrigger" }
Controls.PAD_ACTIONS = { "dash", "jaw", "body", "none" }
-- What a button does, by name (the CONTROLLER tab's values): "control.pad.<action>".
function Controls.padActionName(act) return Lang.t("control.pad." .. act) end
Controls.PAD_DEFAULT = { a = "dash", b = "jaw", x = "none", y = "body", leftshoulder = "jaw", rightshoulder = "dash",
    lefttrigger = "jaw", righttrigger = "dash" }
Controls.PAD_SWAPPED = { a = "jaw", b = "dash", x = "none", y = "body", leftshoulder = "dash", rightshoulder = "jaw",
    lefttrigger = "dash", righttrigger = "jaw" }
-- A pad's buttons by name, per family: PAD_NAMES[family][button]
-- ("pad.<family>.<button>": a, b, x, y, the shoulders and triggers; menu
-- and view, its Start and View buttons; shoulders, both shoulders at once).
Controls.PAD_NAMES = {}
for _, fam in ipairs({ "xbox", "playstation", "deck" }) do
    Controls.PAD_NAMES[fam] = setmetatable({}, { __index = function(_, b) return Lang.t("pad." .. fam .. "." .. b) end })
end
Controls.padMap = {}
local PAD_ACTION_OK = { dash = true, jaw = true, body = true, none = true }

-- A pad prompt: a play action's face and shoulder buttons from the pad's
-- map (its triggers only when it has nothing else), "-" when none; the
-- menus' buttons fixed.
function padPrompt(fam, what)
    local names = Controls.PAD_NAMES[fam]
    local function list(action)
        local out, triggers = {}, {}
        for _, b in ipairs(Controls.PAD_BUTTONS) do
            if Controls.padMap[b] == action then
                if b:find("trigger") then triggers[#triggers + 1] = names[b] else out[#out + 1] = names[b] end
            end
        end
        if #out == 0 then out = triggers end
        return out
    end
    local function all(action)
        local got
        for _, n in ipairs(list(action)) do got = got and either(got, n) or n end
        return got or "-"
    end
    if what == "dash" then return all("dash")
    elseif what == "bomb" then return all("jaw")
    elseif what == "bombShort" then return list("jaw")[1] or "-"
    elseif what == "dashShort" then return list("dash")[1] or "-"
    elseif what == "body" then return list("body")[1] or "-"
    elseif what == "move" then return either(Controls.key("left_stick"), Controls.key("d_pad"))
    elseif what == "choose" then return Controls.key("d_pad")
    elseif what == "start" then return orKey(names.menu, names.a)
    end
    return PAD_FIXED[what] and names[PAD_FIXED[what]]
end
-- The pad's map: map[button] for each, the default where map has none.
function Controls.setPadMap(map)
    map = map or {}
    local M = {}
    for _, b in ipairs(Controls.PAD_BUTTONS) do
        M[b] = PAD_ACTION_OK[map[b]] and map[b] or Controls.PAD_DEFAULT[b]
    end
    Controls.padMap = M
    Controls.PAD_SWAP = (M.a == "jaw" and M.b == "dash")                -- (its first form's flag)
    return M
end
-- The map as settings.lua keeps it ("a:dash,b:jaw,..."), and back.
function Controls.padMapText(map)
    local out = {}
    for _, b in ipairs(Controls.PAD_BUTTONS) do out[#out + 1] = b .. ":" .. tostring((map or {})[b] or Controls.PAD_DEFAULT[b]) end
    return table.concat(out, ",")
end
function Controls.parsePadMap(text)
    local map = {}
    for b, a in tostring(text or ""):gmatch("(%w+):(%w+)") do
        if Controls.PAD_DEFAULT[b] and PAD_ACTION_OK[a] then map[b] = a end
    end
    return map
end
-- The next action for button (dir 1 the next, -1 the one before).
function Controls.stepPadAction(button, dir)
    local cur, at = Controls.padMap[button] or Controls.PAD_DEFAULT[button], 1
    for i, a in ipairs(Controls.PAD_ACTIONS) do if a == cur then at = i end end
    local n = #Controls.PAD_ACTIONS
    Controls.padMap[button] = Controls.PAD_ACTIONS[(at - 1 + dir) % n + 1]
    Controls.setPadMap(Controls.padMap)
    return Controls.padMap[button]
end
-- The triggers' presses (rt, lt: newly pressed) as the dash, the Jaw and
-- YOUR BODY.
function Controls.triggerActions(rt, lt)
    local M = Controls.padMap
    local function did(action) return (rt and M.righttrigger == action) or (lt and M.lefttrigger == action) or false end
    return did("dash"), did("jaw"), did("body")
end
-- (Its first forms: PAD LAYOUT's SWAPPED, and the triggers' dash and Jaw.)
function Controls.applyPad(swap) Controls.setPadMap(swap and Controls.PAD_SWAPPED or Controls.PAD_DEFAULT) end
function Controls.padActions(rt, lt)
    local d, b = Controls.triggerActions(rt, lt)
    return d, b
end

-- A controller's vendor and product ids, from the 32 hex characters
-- Joystick:getGUID reports (SDL's form: bus, then the ids little-endian, each
-- followed by two zero bytes). nil, nil where the GUID carries none (a
-- checksum form, or not a GUID).
function Controls.guidIds(guid)
    local g = tostring(guid or ""):lower()
    if #g ~= 32 or g:find("%X") or g:sub(5, 8) ~= "0000" or g:sub(13, 16) ~= "0000" then return nil, nil end
    return tonumber(g:sub(11, 12) .. g:sub(9, 10), 16), tonumber(g:sub(19, 20) .. g:sub(17, 18), 16)
end

-- Which prompt family suits a controller, from the name the OS reports, its
-- GUID, and onDeck (whether the machine is a Steam Deck: app.lua app.onDeck).
-- The Deck's own controller says so, as "Steam Deck" (SDL's hidapi driver,
-- vendor 0x28de, product 0x1205) when Steam Input is off. Under Steam's
-- input (the way a Steam game runs on a Deck) every pad, the Deck's too, is
-- the "Steam Virtual Gamepad" (0x28de, 0x11ff), which says nothing of the
-- machine behind it: it takes the Deck's labels only where onDeck. Anything
-- else is Xbox's.
function Controls.family(name, guid, onDeck)
    local n = (name or ""):lower()
    if n:find("ps%d") or n:find("playstation") or n:find("dualshock")
        or n:find("dualsense") or n:find("wireless controller") then
        return "playstation"
    end
    local vid, pid = Controls.guidIds(guid)
    if n:find("steam%sdeck") or (vid == 0x28de and pid == 0x1205) then return "deck" end
    local virtual = n:find("steam%svirtual%sgamepad") or (vid == 0x28de and pid == 0x11ff)
    if virtual and onDeck then return "deck" end
    return "xbox"
end

-- The button names of the family the prompts table p belongs to (Xbox's for
-- the keyboard's: the callers use it only on a pad).
function Controls.padNamesOf(p)
    for fam, tbl in pairs(Controls.PROMPTS) do
        if tbl == p and Controls.PAD_NAMES[fam] then return Controls.PAD_NAMES[fam] end
    end
    return Controls.PAD_NAMES.xbox
end

Controls.setKeys({})
Controls.setPadMap({})

return Controls
