-- Orbit Defender -- presentation layer.
--
-- Owns keyboard input, the fixed-step driver for the simulation in game.lua,
-- all rendering, and procedurally synthesised audio. No external assets: every
-- pixel is a drawn shape and every sound is generated at load time.

local Game = require("game")

local VIEW_W = Game.WIDTH
local VIEW_H = Game.HEIGHT

local FIXED_DT     = 1 / 120   -- simulation tick
local MAX_FRAME_DT = 0.1       -- frame time clamp (seconds)
local MAX_STEPS    = 24        -- steps per frame ceiling (0.1s needs 12)
local HUD_H        = 44
local FOOT_H       = 34
local MAX_PARTICLES = 320

-- Palette ------------------------------------------------------------------
local BG    = { 0.063, 0.086, 0.161 }  -- #101629 midnight navy
local VOID  = { 0.024, 0.035, 0.063 }  -- letterbox bars
local IVORY = { 0.929, 0.941, 0.875 }  -- #EDF0DF
local MINT  = { 0.502, 0.878, 0.635 }  -- #80E0A2
local CORAL = { 1.000, 0.518, 0.486 }  -- #FF847C
local AMBER = { 0.945, 0.776, 0.416 }  -- #F1C66A
local PANEL = { 0.055, 0.075, 0.141 }
local RULE  = { 0.145, 0.184, 0.290 }

local function tint(c, a)
    return c[1], c[2], c[3], a or 1
end

-- Module state -------------------------------------------------------------
local game          -- simulation handle (Game.new())
local acc = 0        -- fractional leftover of a fixed step
local prevMode       -- mode observed by the driver, for accumulator resets
local particles = {}
local stars = {}
local fonts = {}
local audio          -- table of love Source objects, or nil when unavailable
local muted = false
local WAVE_NOTES = { 523.25, 659.25, 783.99 }

-- Input: one slot per physical key, so releasing one of two keys bound to the
-- same direction never cancels the other one, which may still be held.
local KEY_SLOT = {
    left = "leftArrow", a = "leftA",
    right = "rightArrow", d = "rightD",
    space = "fire",
}
local keys = {}
local input = { move = 0, fire = false }

local function releaseAllKeys()
    keys.leftArrow, keys.leftA = false, false
    keys.rightArrow, keys.rightD = false, false
    keys.fire = false
end

local function moveAxis()
    local left = keys.leftArrow or keys.leftA
    local right = keys.rightArrow or keys.rightD
    if left and not right then return -1 end
    if right and not left then return 1 end
    return 0
end

-- Deterministic RNG (keeps the starfield stable and leaves love.math alone) --
local function lcg(seed)
    return function()
        seed = (seed * 1664525 + 1013904223) % 2147483648
        return seed / 2147483648
    end
end

local function buildStars()
    local rnd = lcg(20260910)
    local list = {}
    for i = 1, 110 do
        list[i] = {
            x = math.floor(rnd() * VIEW_W),
            y = math.floor(rnd() * VIEW_H),
            s = (rnd() < 0.82) and 1 or 2,
            a = 0.16 + rnd() * 0.42,
            p = rnd() * 6.2831853,
            sp = 0.20 + rnd() * 0.45,
        }
    end
    return list
end

-- Particles ----------------------------------------------------------------
local function spawnParticles(x, y, count, color, speed, size)
    for _ = 1, count do
        if #particles >= MAX_PARTICLES then return end
        local ang = love.math.random() * 6.2831853
        local spd = speed * (0.35 + love.math.random() * 0.65)
        local life = 0.22 + love.math.random() * 0.32
        particles[#particles + 1] = {
            x = x, y = y,
            vx = math.cos(ang) * spd,
            vy = math.sin(ang) * spd,
            g = 120,
            life = life,
            max = life,
            size = size,
            c = color,
        }
    end
end

local function updateParticles(dt)
    local count = #particles
    local i = 1
    while i <= count do
        local p = particles[i]
        p.life = p.life - dt
        if p.life <= 0 then
            particles[i] = particles[count]
            particles[count] = nil
            count = count - 1
        else
            p.vy = p.vy + p.g * dt
            p.vx = p.vx * (1 - 2.5 * dt)
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            i = i + 1
        end
    end
end

local function drawParticles()
    for i = 1, #particles do
        local p = particles[i]
        local a = p.life / p.max
        love.graphics.setColor(p.c[1], p.c[2], p.c[3], a)
        love.graphics.rectangle("fill", p.x, p.y, p.size, p.size)
    end
end

-- Audio: everything is synthesised here, and failure is not fatal -----------
local noiseSeed = 98765
local function noise()
    noiseSeed = (noiseSeed * 1664525 + 1013904223) % 2147483648
    return noiseSeed / 1073741824 - 1
end

local function squareAt(t, f)
    return (math.floor(t * f * 2) % 2 == 0) and 1 or -1
end

local function sawAt(t, f)
    return 2 * ((t * f) % 1) - 1
end

local function buildSound(duration, sample)
    local rate = 22050
    local n = math.max(2, math.floor(rate * duration))
    local data = love.sound.newSoundData(n, rate, 16, 1)
    for i = 0, n - 1 do
        local v = sample(i / rate, i / n) or 0
        if v > 1 then v = 1 elseif v < -1 then v = -1 end
        data:setSample(i, v)
    end
    return data
end

local function buildSounds()
    return {
        -- fire: short falling blip
        shoot = buildSound(0.09, function(t, p)
            return squareAt(t, 880 - 420 * p) * (1 - p) * (1 - p) * 0.34
        end),
        -- target destroyed: noise burst
        kill = buildSound(0.16, function(t, p)
            return (noise() * 0.6 + squareAt(t, 300 + 220 * p) * 0.4)
                * (1 - p) * (1 - p) * (1 - p) * 0.40
        end),
        -- player hit: low fall
        hurt = buildSound(0.50, function(t, p)
            return sawAt(t, 220 - 150 * p) * (1 - p) * (1 - p) * 0.42
        end),
        -- wave cleared: three ascending notes
        -- The note table is shared across samples.
        wave = buildSound(0.36, function(t, p)
            local notes = WAVE_NOTES
            local idx = math.min(3, math.floor(p * 3) + 1)
            local np = p * 3 - (idx - 1)
            return squareAt(t, notes[idx]) * (1 - np) * 0.28
        end),
        -- game over: two falling notes
        gameover = buildSound(0.85, function(t, p)
            local f = (p < 0.5) and 392 or 261.63
            return sawAt(t, f) * (1 - p) * 0.32
        end),
    }
end

local function initAudio()
    if not (love.sound and love.audio) then return nil end
    local ok, data = pcall(buildSounds)
    if not ok or type(data) ~= "table" then return nil end
    local sources = {}
    for name, soundData in pairs(data) do
        local okSrc, src = pcall(love.audio.newSource, soundData, "static")
        if okSrc and src then
            src:setVolume(0.7)
            sources[name] = src
        end
    end
    if next(sources) == nil then return nil end
    return sources
end

local function playSound(name)
    if muted or not audio then return end
    local src = audio[name]
    if not src then return end
    src:stop()
    src:play()
end

local function toggleMute()
    muted = not muted
    if love.audio then
        pcall(love.audio.setVolume, muted and 0 or 1)
    end
end

-- Simulation events --------------------------------------------------------
local function handleEvent(e)
    local kind = e.kind
    local x, y = e.x, e.y
    if x == nil or y == nil then
        x, y = VIEW_W * 0.5, VIEW_H * 0.5
    end

    if kind == "shoot" then
        playSound("shoot")
        spawnParticles(x, y, 3, IVORY, 70, 2)
    elseif kind == "kill" then
        playSound("kill")
        spawnParticles(x, y, 12, CORAL, 175, 3)
        spawnParticles(x, y, 6, AMBER, 120, 2)
    elseif kind == "hurt" then
        playSound("hurt")
        spawnParticles(x, y, 18, MINT, 215, 3)
        spawnParticles(x, y, 8, IVORY, 150, 2)
    elseif kind == "wave" then
        playSound("wave")
        spawnParticles(x, y, 12, AMBER, 145, 3)
    elseif kind == "gameover" then
        playSound("gameover")
        spawnParticles(x, y, 26, CORAL, 240, 3)
        spawnParticles(x, y, 14, AMBER, 170, 2)
    end
end

-- Drawing helpers ----------------------------------------------------------
local function buildFonts()
    fonts.hud   = love.graphics.newFont(19)
    fonts.body  = love.graphics.newFont(17)
    fonts.small = love.graphics.newFont(14)
    fonts.mid   = love.graphics.newFont(26)
    fonts.big   = love.graphics.newFont(48)
end

local function drawStars()
    local t = love.timer.getTime()
    for i = 1, #stars do
        local s = stars[i]
        local a = s.a * (0.72 + 0.28 * math.sin(t * s.sp + s.p))
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], a)
        love.graphics.rectangle("fill", s.x, s.y, s.s, s.s)
    end
end

-- 8x8 pixel creatures, drawn with the alien's own w/h so any grid size works.
local ALIEN_SPRITES = {
    {
        "..####..",
        ".######.",
        "##.##.##",
        "########",
        "#.####.#",
        "#.####.#",
        "..#..#..",
        ".#....#.",
    },
    {
        "..#..#..",
        ".######.",
        "##.##.##",
        "########",
        ".##..##.",
        "##....##",
        "#......#",
        ".#....#.",
    },
    {
        "..####..",
        ".#.##.#.",
        "########",
        "##.##.##",
        "########",
        ".#.##.#.",
        "#.#..#.#",
        "..#..#..",
    },
}

local function drawAliens(state)
    local aliens = state.aliens
    if not aliens then return end
    for i = 1, #aliens do
        local a = aliens[i]
        if a and a.w and a.h then
            local row = a.row or 0
            local sprite = ALIEN_SPRITES[(row % 3) + 1]
            local col = ((row % 2) == 0) and CORAL or AMBER
            local cw, ch = a.w / 8, a.h / 8
            love.graphics.setColor(col[1], col[2], col[3], 1)
            for ry = 1, 8 do
                local line = sprite[ry]
                for rx = 1, 8 do
                    if line:sub(rx, rx) == "#" then
                        love.graphics.rectangle("fill",
                            a.x + (rx - 1) * cw, a.y + (ry - 1) * ch, cw + 0.5, ch + 0.5)
                    end
                end
            end
        end
    end
end

-- The simulation stores invulnerability as a countdown (0 = vulnerable), so a
-- bare truth test would keep the ship blinking forever: 0 is truthy in Lua.
local function isBlinking(p)
    local inv = p.invulnerable
    if inv == true then return true end
    if type(inv) == "number" and inv > 0 then
        return math.floor(love.timer.getTime() * 9) % 2 == 0
    end
    return false
end

local function drawPlayer(p, blink)
    if not p or not p.w or not p.h then return end
    local x, y, w, h = p.x, p.y, p.w, p.h
    local a = blink and 0.35 or 1

    love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.26 * a)
    love.graphics.polygon("fill",
        x + w * 0.36, y + h, x + w * 0.64, y + h, x + w * 0.50, y + h * 1.5)

    love.graphics.setColor(MINT[1], MINT[2], MINT[3], a)
    love.graphics.polygon("fill",
        x + w * 0.50, y,
        x + w * 0.78, y + h * 0.62,
        x + w,      y + h * 0.82,
        x + w * 0.72, y + h,
        x + w * 0.28, y + h,
        x,          y + h * 0.82,
        x + w * 0.22, y + h * 0.62)

    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], a)
    love.graphics.polygon("fill",
        x + w * 0.50, y + h * 0.22,
        x + w * 0.62, y + h * 0.60,
        x + w * 0.38, y + h * 0.60)

    love.graphics.rectangle("fill", x + w * 0.47, y - h * 0.22, w * 0.06, h * 0.28)
end

local function drawBullets(state)
    local bullets = state.bullets
    if not bullets then return end
    for i = 1, #bullets do
        local b = bullets[i]
        if b and b.w and b.h then
            local col = (b.owner == "alien") and CORAL or IVORY
            love.graphics.setColor(col[1], col[2], col[3], 0.22)
            love.graphics.rectangle("fill", b.x - b.w * 0.6, b.y - b.h * 0.2, b.w * 2.2, b.h * 1.4)
            love.graphics.setColor(col[1], col[2], col[3], 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end
end

local function drawShipIcon(x, y, w, h)
    love.graphics.polygon("fill",
        x + w * 0.5, y,
        x + w,       y + h * 0.72,
        x + w * 0.78, y + h,
        x + w * 0.22, y + h,
        x,           y + h * 0.72)
end

local function drawHUD(state)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, HUD_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, HUD_H - 2, VIEW_W, 2)

    local ty = math.floor((HUD_H - fonts.hud:getHeight()) / 2)

    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.print(string.format("SCORE %06d", math.max(0, math.floor(state.score or 0))), 22, ty)

    love.graphics.setColor(tint(IVORY, 0.85))
    love.graphics.printf("WAVE " .. math.max(1, math.floor(state.wave or 1)), 0, ty, VIEW_W, "center")

    local lives = math.max(0, math.floor(state.lives or 0))
    local iconW, iconH = 18, 13
    local step = iconW + 6
    local iconY = math.floor((HUD_H - iconH) / 2)
    love.graphics.setColor(tint(IVORY, 0.6))
    love.graphics.printf("LIVES", VIEW_W - 24 - lives * step - 78, ty, 72, "right")
    love.graphics.setColor(tint(MINT, 1))
    for i = 1, lives do
        drawShipIcon(VIEW_W - 24 - i * step, iconY, iconW, iconH)
    end
end

local function drawFooter()
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, VIEW_H - FOOT_H, VIEW_W, FOOT_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, VIEW_H - FOOT_H, VIEW_W, 2)

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.66))
    love.graphics.printf(
        "ARROWS / A D   MOVE        SPACE   FIRE        P   PAUSE        M   MUTE        ESC   QUIT",
        0, VIEW_H - FOOT_H + 11, VIEW_W, "center")

    if muted then
        love.graphics.setColor(tint(AMBER, 0.9))
        love.graphics.printf("MUTED", VIEW_W - 150, VIEW_H - FOOT_H + 11, 128, "right")
    end
end

local function drawPanel(x, y, w, h)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    love.graphics.setColor(tint(MINT, 0.7))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 10, 10)
    love.graphics.setLineWidth(1)
end

local function drawDim(alpha)
    love.graphics.setColor(0, 0, 0, alpha)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
end

local function drawTitle()
    drawDim(0.68)
    local w, h = 620, 400
    local x, y = (VIEW_W - w) / 2, 132
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    love.graphics.setColor(tint(MINT, 1))
    love.graphics.printf("ORBIT DEFENDER", x, y + 32, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.78))
    love.graphics.printf("Hold the line against the descending swarm.", x, y + 100, w, "center")

    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("PRESS ENTER TO START", x, y + 148, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.82))
    local lines = {
        "MOVE      LEFT / RIGHT ARROWS  or  A / D",
        "FIRE      SPACE",
        "PAUSE     P",
        "MUTE      M",
        "QUIT      ESC",
    }
    local top = y + 208
    for i = 1, #lines do
        love.graphics.printf(lines[i], x + 60, top + (i - 1) * 26, w - 120, "center")
    end
end

local function drawPause()
    drawDim(0.62)
    local w, h = 460, 190
    local x, y = (VIEW_W - w) / 2, 250
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf("PAUSED", x, y + 34, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("PRESS P TO RESUME", x, y + 116, w, "center")
end

local function drawGameOver(state)
    drawDim(0.7)
    local w, h = 560, 300
    local x, y = (VIEW_W - w) / 2, 176
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    love.graphics.setColor(tint(CORAL, 1))
    love.graphics.printf("GAME OVER", x, y + 28, w, "center")

    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(IVORY, 1))
    love.graphics.printf(string.format("SCORE %06d", math.max(0, math.floor(state.score or 0))),
        x, y + 106, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.75))
    love.graphics.printf("REACHED WAVE " .. math.max(1, math.floor(state.wave or 1)),
        x, y + 156, w, "center")

    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("PRESS ENTER OR R TO RESTART", x, y + 216, w, "center")
end

local function drawWaveClear()
    local w, h = 520, 104
    local x, y = (VIEW_W - w) / 2, 296
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.88)
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    love.graphics.setColor(tint(AMBER, 0.8))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 10, 10)
    love.graphics.setLineWidth(1)

    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("WAVE CLEARED", x, y + 20, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.8))
    love.graphics.printf("NEXT WAVE INCOMING", x, y + 60, w, "center")
end

local function drawPlayfield(state)
    love.graphics.setColor(BG[1], BG[2], BG[3], 1)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)

    drawStars()

    drawAliens(state)

    if state.mode ~= "title" and state.player then
        drawPlayer(state.player, isBlinking(state.player))
    end

    drawBullets(state)
    drawParticles()
end

local function drawOverlay(state)
    local mode = state.mode
    if mode == "title" then
        drawTitle()
    elseif mode == "paused" then
        drawPause()
    elseif mode == "gameover" then
        drawGameOver(state)
    elseif mode == "waveclear" then
        drawWaveClear()
    end
end

-- LOVE callbacks -----------------------------------------------------------
function love.load()
    love.graphics.setBackgroundColor(VOID[1], VOID[2], VOID[3], 1)

    buildFonts()
    stars = buildStars()
    particles = {}
    releaseAllKeys()
    audio = initAudio()
    muted = false

    game = Game.new()
    prevMode = game.mode
    acc = 0
end

function love.update(dt)
    if dt > MAX_FRAME_DT then dt = MAX_FRAME_DT end

    updateParticles(dt)

    if not game then return end

    -- A mode change (start, pause, wave clear, game over) invalidates any time
    -- carried over from the previous mode, so the new mode never inherits it.
    if game.mode ~= prevMode then
        acc = 0
        if game.mode == "playing" and (prevMode == "title" or prevMode == "gameover") then
            particles = {}
        end
        prevMode = game.mode
    end

    if game.mode == "paused" then return end

    acc = acc + dt
    input.move, input.fire = moveAxis(), keys.fire
    local steps = 0
    while acc >= FIXED_DT and steps < MAX_STEPS do
        acc = acc - FIXED_DT
        steps = steps + 1

        Game.update(game, FIXED_DT, input)

        local events = game.events
        if events then
            for i = 1, #events do
                handleEvent(events[i])
            end
        end

        if game.mode ~= prevMode then
            acc = 0
            prevMode = game.mode
            break
        end
    end
end

function love.draw()
    local winW, winH = love.graphics.getWidth(), love.graphics.getHeight()
    local scale = math.min(winW / VIEW_W, winH / VIEW_H)
    local offX = math.floor((winW - VIEW_W * scale) / 2)
    local offY = math.floor((winH - VIEW_H * scale) / 2)

    love.graphics.setScissor(offX, offY, math.floor(VIEW_W * scale), math.floor(VIEW_H * scale))
    love.graphics.push()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scale)

    if game then
        drawPlayfield(game)
        drawHUD(game)
        drawFooter()
        drawOverlay(game)
    end

    love.graphics.pop()
    love.graphics.setScissor()
end

function love.keypressed(key, scancode, isrepeat)
    if isrepeat then return end

    if key == "escape" then
        love.event.quit()
        return
    end
    if key == "m" then
        toggleMute()
        return
    end

    local slot = KEY_SLOT[key]
    if slot then keys[slot] = true end

    if key == "kpenter" then key = "return" end
    if game and Game.keypressed then
        Game.keypressed(game, key)
    end
end

function love.keyreleased(key)
    local slot = KEY_SLOT[key]
    if slot then keys[slot] = false end
end

function love.focus(focused)
    if not focused then
        releaseAllKeys()
        acc = 0
        if game and (game.mode == "playing" or game.mode == "waveclear") then
            game:keypressed("p")
        end
    end
end
