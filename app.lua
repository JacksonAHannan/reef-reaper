-- Reef Reaper -- the presentation's shared state.
--
-- main.lua (the LOVE entry point) and the screen and drawing modules beside
-- it share one table: the view's size and the palette, the run being played
-- (app.game), the art (app.sprites), the fonts, the player's settings, the
-- feedback lines and flashes, the input device in use, and the three
-- namespaces the modules fill in: fx (feel, effects and the world's
-- drawing), ui (the screens) and SH (the body and the shop).
-- Values that are set once (the palette, fx, ui) are read into each
-- module's own locals; those that change (app.game, app.sprites,
-- app.settings, app.toast ...) are read through app every time.

local Game = require("game")
local Settings = require("settings")
local Controls = require("controls")

local app = {}

-- The view: 1280 x 720 (16:9), letterboxed or stretched to the window.
app.VIEW_W = Game.WIDTH
app.VIEW_H = Game.HEIGHT
app.HUD_H        = 44
app.FOOT_H       = 34

-- Palette ------------------------------------------------------------------
app.BG    = { 0.063, 0.086, 0.161 }  -- #101629 midnight navy
app.VOID  = { 0.024, 0.035, 0.063 }  -- letterbox bars
app.IVORY = { 0.929, 0.941, 0.875 }  -- #EDF0DF
app.MINT  = { 0.502, 0.878, 0.635 }  -- #80E0A2
app.CORAL = { 1.000, 0.518, 0.486 }  -- #FF847C
app.AMBER = { 0.945, 0.776, 0.416 }  -- #F1C66A
app.PANEL = { 0.055, 0.075, 0.141 }
app.RULE  = { 0.145, 0.184, 0.290 }
app.VIOLET = { 0.616, 0.498, 0.949 } -- #9D7FF2

function app.tint(c, a)
    return c[1], c[2], c[3], a or 1
end

function app.now() return love.timer.getTime() end

app.ROMAN = { "I", "II", "III", "IV", "V" }

-- The art grid: 320x240 art pixels drawn 3x, shared by the water, the menu
-- backdrop and every sprite. Helpers from util.lua.
app.ART_SCALE = 3
app.ART_W, app.ART_H = app.VIEW_W / app.ART_SCALE, app.VIEW_H / app.ART_SCALE

-- Module state -------------------------------------------------------------
app.game = nil       -- simulation handle (Game.new())
app.sprites = nil    -- Sprites set, or nil when the art is unavailable
app.background = nil -- Background (background.lua), made in love.load
app.flash = 0        -- full-screen flash alpha after a bomb
app.dashFx = nil     -- { start, dirX } of the latest dash, for the smear frames
app.playerPose = nil -- (t, art) -> anim, frame, flip of the creature's body; set with the creature's drawing
app.playerArt = nil  -- (state) -> the creature's sprite entity; set with the creature's drawing
app.toast = nil      -- { text, color, t0 }: a short line after a pick or a molt
app.comboPop = 0     -- 1 -> 0 after the combo multiplier rises, for a HUD pop
app.bankDir, app.bankTime = 0, 0
app.fonts = {}
app.settings = Settings.defaults()   -- player options (settings.lua); loaded in love.load

-- Presentation-only feel and camera state, kept in one table.
--   Feel (research/ui-feel.md): freeze frames (hitstop, with a
--   cooldown so freezes never chain), screen shake (trauma; the offset grows
--   with its square, up to SHAKE_MAX px; the HUD never shakes), hit flashes,
--   eaten meat flying into the growth bar (morsels), the feeding-streak
--   slurp ladder and HUD pops.
--   Dash afterimages (ghosts) and the bubble trail.
--   The camera pull-back: viewScale glides toward the world's scale; the
--   world canvas; adult and elder tints until their art exists.
app.fx = {
    hitstop = 0, hitstopCool = 0,
    trauma = 0, SHAKE_MAX = 8,
    hitFlash = setmetatable({}, { __mode = "k" }),   -- [enemy] = seconds of white flash left
    morsels = {}, MORSEL_TIME = 0.38,                -- { wx, wy, t }
    eatStreak = 0, lastEat = -10,
    barPop = 0, lvPop = 0, barShown = 0,
    hudBarX = 0, hudBarY = 0,                        -- where morsels land (set by drawHUD)
    drawMorsels = nil,                               -- (state); set with the camera helpers
    ghosts = {}, GHOST_LIFE = 0.18, GHOST_ALPHA = 0.45, trailTimer = 0,
    viewScale = 1, worldCanvas = nil,
    scoreShown = 0,                  -- the HUD score, rolling up to the real one
    -- Swimming in water: each swimmer's smoothed velocity, lean and bob phase
    -- ([entity] = state); the parallax offset (the camera seems to follow the
    -- creature a little); near-camera motes; seabed shadows.
    swim = setmetatable({}, { __mode = "k" }),
    parX = 0, parY = 0,
    motes = {},
    SHADOW_DX = 8, SHADOW_DY = 16,   -- the seabed shadow's offset (light from the upper left)
    FORM_TINT = { nil, { 1, 0.8, 0.8 }, { 0.85, 0.62, 0.7 } },
}

-- The UI kit (art/STYLE.md, "UI standard"): bone panels and buttons, the jaw
-- focus cursor, bars, pips and shadowed text. Each draws a plain shape when
-- the art is missing. Kept in one table.
app.ui = { footerKey = nil, footerText = nil,
    settingsOpen = false, settingsFocus = 1 }

-- The body and the shop (its parts live in one table).
app.SH = {}

-- On-screen prompts follow the device used most recently.
app.lastDevice = "keyboard"   -- "keyboard" or "gamepad"
app.padFamily = "xbox"        -- prompt family of the last gamepad used
app.lastPad = nil             -- the last gamepad used (for rumble)

function app.prompts()
    return Controls.PROMPTS[app.lastDevice == "gamepad" and app.padFamily or "keyboard"]
end

-- Whether this machine is a Steam Deck: Steam sets SteamDeck=1 in the
-- environment of what it runs there; failing that, a desktop of 1280x800 (the
-- Deck's own screen; an external display is another size).
function app.onDeck()
    if os.getenv("SteamDeck") == "1" then return true end
    local ok, w, h = pcall(love.window.getDesktopDimensions, 1)
    return ok and w == 1280 and h == 800
end

function app.useGamepad(joystick)
    app.lastDevice = "gamepad"
    local okGuid, guid = pcall(joystick.getGUID, joystick)
    app.padFamily = Controls.family(joystick:getName(), okGuid and guid or nil, app.onDeck())
    app.lastPad = joystick
end

-- A short rumble on the pad in use, where the pad and driver support it
-- and the settings' RUMBLE is on.
function app.rumble(left, right, seconds)
    if app.settings.rumble == false then return end
    if app.lastDevice ~= "gamepad" or not app.lastPad or not app.lastPad:isConnected() then return end
    local okSupported, supported = pcall(app.lastPad.isVibrationSupported, app.lastPad)
    if okSupported and supported then pcall(app.lastPad.setVibration, app.lastPad, left, right, seconds) end
end

return app
