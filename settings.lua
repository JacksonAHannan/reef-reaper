-- Reef Reaper -- player options and their save format.
-- Pure Lua (no LOVE calls): main.lua reads and writes the file and applies
-- the options; this module only defines them and parses the text.
--
--   hudScale       how large the in-play UI draws (HUD, footer, toasts,
--                  banners): one of HUD_SCALES.
--   reducedMotion  no screen shake or flashes, no camera glide, still menus
--                  and steady (not pulsing) highlights.
--   fullscreen     desktop fullscreen; the whole game scales with the window.
--   music          the combat song, an id from MUSIC (the user compares them,
--                  2026-11-29); the title always plays Shallows.
--   aimAssist      the dash bends toward the fish in line (game.lua
--                  Game.assistAim): on by default (the user, 2026-11-29).
--   motion         how much things move, one of MOTION_STEPS (0 to 1): screen
--                  shake, the shop's springs, the cards' sway (the visual
--                  polish plan F20). Reduced motion still holds everything.
--   reduceFlash    full-screen flashes capped low and the music light's
--                  colour changing at most three times a second (before the
--                  bosses strobe to the music).
--   tips           the first-time tips (tips.lua), on by default.
--   padSwap        the pad's dash and Jaw traded (controls.lua PAD_SWAP).
--   rumble         the pad's rumble (main.lua rumble), on by default.
--   gameSpeed      the whole game's pace (accessibility: more time to react),
--                  one of GAME_SPEEDS; 1 by default.
--   colourblind    the families in the colour-blind palette (families.lua
--                  Families.COLOURBLIND), off by default.
--   keyDash, keyJaw the keyboard's dash and Jaw keys (controls.lua: a LOVE
--                  key name, or "shift"); a key that may not be bound keeps
--                  its default.
--   keyUp, keyDown, keyLeft, keyRight, keyPause, keyBody, keyMute
--                  the rest of the keyboard's play actions (full remapping,
--                  2026-12-05: controls.lua; "@w" is the key in W's place).
--   padMap         what each of the pad's play buttons does (controls.lua
--                  Controls.padMapText); an older file's padSwap gives the
--                  swapped map.
--   flashNoticeSeen the photosensitivity notice on the first title was
--                  shown (ui_title.lua ui.flashNotice): false until then.
--   creatureMarker, fadeOwnFx, chitinPips
--                  the creature's readability (clarity.lua; 2026-12-05, the
--                  owner's pick: each its own setting, on by default; an
--                  older file without them gets them on).
--   language       the language the player chose (GAME's LANGUAGE row: a
--                  lang.lua code, or "qps", the pseudo-language), nil until
--                  they choose one: the game then starts in Steam's language
--                  if it has it, else English (Settings.firstLanguage). An
--                  older file has none.
--   damageNumbers  the damage numbers over the fish (dmgfeed.lua; W78):
--                  "off", "big" (the big hits only: the default, and an
--                  older file's) or "all".
--   fishBars       the health bars over hit elites, elders, heavies and
--                  champions (fx_damage.lua; the owner, 2026-12-08): on by
--                  default, and for an older file.
--   smoothFrames   frame-time smoothing (frametime.lua; W79): off by default
--                  and for an older file (the owner, 2026-12-08).
--   smoothMotion   each frame drawn between the last two ticks (interp.lua;
--                  W85): on by default, and for an older file.

local Controls = require("controls")
local Lang = require("lang")
local Settings = {}
-- Each keyboard action's field.
Settings.KEY_FIELD = { up = "keyUp", down = "keyDown", left = "keyLeft", right = "keyRight", dash = "keyDash",
    jaw = "keyJaw", pause = "keyPause", body = "keyBody", mute = "keyMute" }
local FIELD_KEY = {}
for a, f in pairs(Settings.KEY_FIELD) do FIELD_KEY[f] = a end
-- The keyboard's bindings in s, by action (for Controls.applyKeys).
function Settings.keys(s)
    local t = {}
    for a, f in pairs(Settings.KEY_FIELD) do t[a] = s[f] end
    return t
end

Settings.FILE = "settings.txt"
-- DAMAGE NUMBERS' values, in the order the row steps (dmgfeed.lua MODES):
-- none, the big hits only (the default, an older file's too), all. Their
-- words: lang/en.lua "setting.value.<value>".
Settings.DAMAGE_NUMBERS = { "off", "big", "all" }
Settings.HUD_SCALES = { 1, 1.25, 1.5 }
Settings.MOTION_STEPS = { 0, 0.25, 0.5, 0.75, 1 }

-- The songs (assets/music/<id>.wav), in the order the MUSIC option cycles;
-- the chosen one plays on every screen, the title too. Their names and
-- styles: lang/en.lua "music.<id>.*".
Settings.MUSIC = {
    { id = "frenzy" },
    { id = "neon" },
    { id = "lumen" },
    { id = "tidal" },
    { id = "shallows" },
}

local function musicIndex(id)
    for i, m in ipairs(Settings.MUSIC) do
        if m.id == id then return i end
    end
    return nil
end

function Settings.musicName(id)
    return Lang.t("music." .. Settings.MUSIC[musicIndex(id) or 1].id .. ".name")
end

function Settings.musicStyle(id)
    return Lang.t("music." .. Settings.MUSIC[musicIndex(id) or 1].id .. ".style")
end

-- The song dir steps away in MUSIC (1 = next), wrapping round.
function Settings.stepMusic(id, dir)
    local list = Settings.MUSIC
    return list[((musicIndex(id) or 1) - 1 + dir) % #list + 1].id
end

function Settings.defaults()
    return { hudScale = 1, reducedMotion = false, fullscreen = false, music = Settings.MUSIC[1].id,
        aimAssist = true, motion = 1, reduceFlash = false, shotContrast = 1, musicVol = 1, sfxVol = 1, tips = true,
        keyDash = "shift", keyJaw = "space", padSwap = false, rumble = true, gameSpeed = 1,
        keyUp = "@w", keyDown = "@s", keyLeft = "@a", keyRight = "@d", keyPause = "p", keyBody = "i", keyMute = "m",
        padMap = Controls.padMapText(Controls.PAD_DEFAULT), colourblind = false,
        creatureMarker = true, fadeOwnFx = true, chitinPips = true, flashNoticeSeen = false, language = nil,
        damageNumbers = Settings.DAMAGE_NUMBERS[2], fishBars = true, smoothFrames = false, smoothMotion = true }
end

-- The languages the LANGUAGE row offers: each whose lang/<code>.lua is in
-- the build, in Lang.ORDER, and the pseudo-language too when pseudo (the F1
-- cheats are on).
function Settings.languages(pseudo)
    local list = Lang.available()
    if pseudo then list[#list + 1] = Lang.PSEUDO end
    return list
end

-- The language dir steps away in list from current (1 = next), wrapping
-- round; a current not in the list steps from before its first.
function Settings.stepLanguage(current, dir, list)
    local at = 0
    for i, code in ipairs(list) do
        if code == current then at = i end
    end
    if at == 0 and dir < 0 then at = 1 end
    return list[(at - 1 + dir) % #list + 1]
end

-- The language the game starts in: the player's choice (saved) when the
-- build has it, else the store's language (storeName: Steam's API name, from
-- platform.lua; nil without a store) when the build has it, else English.
-- A release build never starts in the pseudo-language.
function Settings.firstLanguage(saved, storeName, release)
    local function has(code)
        if code == Lang.PSEUDO then return not release end
        return code ~= nil and Lang.INFO[code] ~= nil and Lang.data(code) ~= nil
    end
    if has(saved) then return saved end
    local store = storeName and Lang.fromSteam(storeName)
    if has(store) then return store end
    return Lang.FALLBACK
end

-- A volume (musicVol, sfxVol: 0..1) dir steps of 10% away, stopping at the
-- ends (research/sound-design.md P9: a level for each kind of sound).
function Settings.stepVolume(current, dir)
    local n = math.floor((current or 1) * 10 + 0.5) + dir
    return math.max(0, math.min(10, n)) / 10
end

-- How strongly enemy shots stand out (main.lua fx.SHOT_LEVELS): research/
-- projectile-clarity.md, R9.
Settings.SHOT_CONTRAST = { "standard", "clear", "high_contrast" }     -- (their words: lang/en.lua "setting.value.<step>")

-- The contrast step dir away (1 = more), stopping at the ends.
function Settings.stepContrast(current, dir)
    return math.max(1, math.min(#Settings.SHOT_CONTRAST, (current or 1) + dir))
end

-- The readability switches (clarity.lua), each on or off.
Settings.CLARITY = { creatureMarker = true, fadeOwnFx = true, chitinPips = true }

local function validScale(n)
    for _, ok in ipairs(Settings.HUD_SCALES) do
        if n and math.abs(n - ok) < 1e-6 then return ok end
    end
    return nil
end

-- Reads "key = value" lines. Unknown keys and bad values keep their
-- defaults, so a damaged or older file never breaks the game.
function Settings.parse(text)
    local s = Settings.defaults()
    local mapSeen = false
    for line in (text or ""):gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)%s*$")
        if k == "hudScale" then
            s.hudScale = validScale(tonumber(v)) or s.hudScale
        elseif k == "motion" then
            local n = tonumber(v)
            for _, ok in ipairs(Settings.MOTION_STEPS) do
                if n and math.abs(n - ok) < 1e-6 then s.motion = ok end
            end
        elseif k == "reducedMotion" or k == "fullscreen" or k == "aimAssist" or k == "reduceFlash" or k == "tips"
            or k == "rumble" or k == "colourblind" or k == "flashNoticeSeen" or k == "fishBars" or k == "smoothFrames" or k == "smoothMotion" or Settings.CLARITY[k] then
            if v == "true" then
                s[k] = true
            elseif v == "false" then
                s[k] = false
            end
        elseif k == "music" and musicIndex(v) then
            s.music = v
        elseif k == "shotContrast" then
            local n = tonumber(v)
            if n and Settings.SHOT_CONTRAST[n] then s.shotContrast = n end
        elseif k == "gameSpeed" then
            local n = tonumber(v)
            for _, ok in ipairs(Settings.GAME_SPEEDS) do
                if n and math.abs(n - ok) < 1e-6 then s.gameSpeed = ok end
            end
        elseif k == "padSwap" then
            s.padSwap = (v == "true")
        elseif FIELD_KEY[k] then
            if Controls.validBinding(FIELD_KEY[k], v) then s[k] = v end
        elseif k == "padMap" then
            s.padMap, mapSeen = Controls.padMapText(Controls.parsePadMap(v)), true
        elseif k == "language" then
            if v ~= "auto" and (Lang.INFO[v] or v == Lang.PSEUDO) then s.language = v end
        elseif k == "damageNumbers" then
            for _, ok in ipairs(Settings.DAMAGE_NUMBERS) do
                if v == ok then s.damageNumbers = ok end
            end
        elseif k == "musicVol" or k == "sfxVol" then
            local n = tonumber(v)
            if n and n >= 0 and n <= 1 then s[k] = math.floor(n * 10 + 0.5) / 10 end
        end
    end
    -- An older file's PAD LAYOUT SWAPPED: the swapped map.
    if not mapSeen and s.padSwap then s.padMap = Controls.padMapText(Controls.PAD_SWAPPED) end
    return s
end

function Settings.serialize(s)
    return string.format("hudScale = %g\nreducedMotion = %s\nfullscreen = %s\nmusic = %s\naimAssist = %s\n" ..
        "motion = %g\nreduceFlash = %s\nshotContrast = %d\nmusicVol = %g\nsfxVol = %g\ntips = %s\n" ..
        "keyDash = %s\nkeyJaw = %s\npadSwap = %s\nrumble = %s\ngameSpeed = %g\n" ..
        "keyUp = %s\nkeyDown = %s\nkeyLeft = %s\nkeyRight = %s\nkeyPause = %s\nkeyBody = %s\nkeyMute = %s\npadMap = %s\ncolourblind = %s\n" ..
        "creatureMarker = %s\nfadeOwnFx = %s\nchitinPips = %s\nflashNoticeSeen = %s\nlanguage = %s\ndamageNumbers = %s\nfishBars = %s\nsmoothFrames = %s\nsmoothMotion = %s\n",
        s.hudScale, tostring(s.reducedMotion == true), tostring(s.fullscreen == true),
        musicIndex(s.music) and s.music or Settings.MUSIC[1].id, tostring(s.aimAssist ~= false),
        s.motion or 1, tostring(s.reduceFlash == true),
        Settings.SHOT_CONTRAST[s.shotContrast or 1] and (s.shotContrast or 1) or 1,
        s.musicVol or 1, s.sfxVol or 1, tostring(s.tips ~= false), s.keyDash or "shift", s.keyJaw or "space",
        tostring(s.padMap == Controls.padMapText(Controls.PAD_SWAPPED)), tostring(s.rumble ~= false), s.gameSpeed or 1,
        s.keyUp or "@w", s.keyDown or "@s", s.keyLeft or "@a", s.keyRight or "@d", s.keyPause or "p", s.keyBody or "i",
        s.keyMute or "m", s.padMap or Controls.padMapText(Controls.PAD_DEFAULT), tostring(s.colourblind == true),
        tostring(s.creatureMarker ~= false), tostring(s.fadeOwnFx ~= false), tostring(s.chitinPips ~= false),
        tostring(s.flashNoticeSeen == true),
        (s.language and (Lang.INFO[s.language] or s.language == Lang.PSEUDO)) and s.language or "auto",
        Settings.damageNumbers(s.damageNumbers), tostring(s.fishBars ~= false), tostring(s.smoothFrames == true),
        tostring(s.smoothMotion ~= false))
end

-- DAMAGE NUMBERS' value: v when it is one, else the default.
function Settings.damageNumbers(v)
    for _, ok in ipairs(Settings.DAMAGE_NUMBERS) do
        if v == ok then return v end
    end
    return Settings.DAMAGE_NUMBERS[2]
end
-- DAMAGE NUMBERS dir steps away (1 = more shown), stopping at the ends.
function Settings.stepDamageNumbers(current, dir)
    local list, at = Settings.DAMAGE_NUMBERS, 2
    for i, v in ipairs(list) do
        if v == current then at = i end
    end
    return list[math.max(1, math.min(#list, at + dir))]
end

-- The game's pace (2026-12-05, the owner's list for 1.0: a slower game speed
-- for accessibility): the whole game, swarm and creature alike, in 10% steps.
Settings.GAME_SPEEDS = { 1, 0.9, 0.8, 0.7, 0.6, 0.5 }
-- The pace dir steps away (1 = faster), stopping at the ends.
function Settings.stepSpeed(current, dir)
    local at = 1
    for i, v in ipairs(Settings.GAME_SPEEDS) do
        if math.abs(v - (current or 1)) < 1e-6 then at = i end
    end
    return Settings.GAME_SPEEDS[math.max(1, math.min(#Settings.GAME_SPEEDS, at - dir))]
end

-- The motion scale dir steps away (1 = more), stopping at the ends.
function Settings.stepMotion(current, dir)
    local list, at = Settings.MOTION_STEPS, #Settings.MOTION_STEPS
    for i, v in ipairs(list) do
        if math.abs(v - (current or 1)) < 1e-6 then at = i end
    end
    return list[math.max(1, math.min(#list, at + dir))]
end

-- The HUD scale dir steps away (1 = larger, -1 = smaller), wrapping round.
function Settings.stepScale(current, dir)
    local list, at = Settings.HUD_SCALES, 1
    for i, v in ipairs(list) do
        if math.abs(v - current) < 1e-6 then at = i end
    end
    return list[(at - 1 + dir) % #list + 1]
end

return Settings
