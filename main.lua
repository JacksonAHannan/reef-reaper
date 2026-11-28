-- Ocean Roguelike -- presentation layer.
--
-- Owns keyboard and gamepad input, the fixed-step driver for the simulation
-- in game.lua, all rendering, and audio. Sprites come from assets/sprites (see
-- sprites.lua); sound effects and music from assets/sfx and assets/music (see
-- audio/AUDIO.md). Missing art falls back to drawn shapes, and a missing sound
-- effect falls back to a synthesised one.

local Game = require("game")
local Sprites = require("sprites")
local Controls = require("controls")
local Waves = require("waves")

local VIEW_W = Game.WIDTH
local VIEW_H = Game.HEIGHT

local FIXED_DT     = 1 / 120   -- simulation tick
local MAX_FRAME_DT = 0.1       -- frame time clamp (seconds)
local MAX_STEPS    = 24        -- steps per frame ceiling (0.1s needs 12)
local HUD_H        = 44
local FOOT_H       = 34
local MAX_PARTICLES = 320
local RESCUE_FX_SPEED = 0.2    -- effects crawl during the rescue window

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
local sprites       -- Sprites set, or nil when the art is unavailable
local acc = 0        -- fractional leftover of a fixed step
local prevMode       -- mode observed by the driver, for accumulator resets
local particles = {}
local effects = {}   -- one-shot sprite animations (explosions, sparks)
local rings = {}     -- expanding bomb shock rings
local flash = 0      -- full-screen flash alpha after a bomb
local dashFx         -- { start, dirX } of the latest dash, for the smear frames
local comboPop = 0   -- 1 -> 0 after the combo multiplier rises, for a HUD pop
local bankDir, bankTime = 0, 0
local fonts = {}
local audio          -- [name] = { voices = {Source...}, nextVoice }, or nil
local music          -- looping streamed Source, or nil when unavailable
local musicVol, musicPitch, musicMuffled = 0, 1, nil
local muted = false
local WAVE_NOTES = { 523.25, 659.25, 783.99 }

-- Input: one slot per physical key, so releasing one of two keys bound to the
-- same direction never cancels the other one, which may still be held.
local KEY_SLOT = {
    left = "leftArrow", a = "leftA",
    right = "rightArrow", d = "rightD",
    up = "upArrow", w = "upW",
    down = "downArrow", s = "downS",
}
local keys = {}
local input = { moveX = 0, moveY = 0, dash = false, bomb = false }
-- Dash and Bomb fire once per key press; a press waits here until a
-- simulation tick consumes it.
local pending = { dash = false, bomb = false }

-- On-screen prompts follow the device used most recently.
local lastDevice = "keyboard"   -- "keyboard" or "gamepad"
local padFamily = "xbox"        -- prompt family of the last gamepad used
local triggerHeld = {}          -- [joystick id] = { rt = bool, lt = bool }

local function releaseAllKeys()
    for _, slot in pairs(KEY_SLOT) do keys[slot] = false end
    pending.dash, pending.bomb = false, false
end

local function axis(neg, pos)
    if neg and not pos then return -1 end
    if pos and not neg then return 1 end
    return 0
end

local function prompts()
    return Controls.PROMPTS[lastDevice == "gamepad" and padFamily or "keyboard"]
end

local function useGamepad(joystick)
    lastDevice = "gamepad"
    padFamily = Controls.family(joystick:getName())
end

-- Reads every connected gamepad: returns the strongest movement (D-pad
-- first, then left stick) and turns trigger pulls into Dash/Bomb presses.
local function pollGamepads()
    if not love.joystick then return 0, 0 end
    local bx, by, best = 0, 0, 0
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local x = axis(js:isGamepadDown("dpleft"), js:isGamepadDown("dpright"))
            local y = axis(js:isGamepadDown("dpup"), js:isGamepadDown("dpdown"))
            if x == 0 and y == 0 then
                x, y = Controls.stick(js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty"))
            end
            local m = x * x + y * y
            if m > best then bx, by, best = x, y, m end
            if m > 0 then useGamepad(js) end

            local id = js:getID()
            local held = triggerHeld[id] or {}
            triggerHeld[id] = held
            local rt = js:getGamepadAxis("triggerright") > Controls.TRIGGER_PRESS
            local lt = js:getGamepadAxis("triggerleft") > Controls.TRIGGER_PRESS
            if rt and not held.rt then pending.dash = true; useGamepad(js) end
            if lt and not held.lt then pending.bomb = true; useGamepad(js) end
            held.rt, held.lt = rt, lt
        end
    end
    return bx, by
end

local function now() return love.timer.getTime() end

-- Deterministic RNG (keeps the marine snow stable and leaves love.math alone)
local function lcg(seed)
    return function()
        seed = (seed * 1664525 + 1013904223) % 2147483648
        return seed / 2147483648
    end
end

-- Depth backgrounds ----------------------------------------------------------
-- The water is drawn on the 320x240 art grid and scaled 3x, so it shares the
-- sprites' pixel size. Each depth has banded water in palette colours with
-- slowly rippling edges, light rays in the shallows, and marine snow that
-- drifts down and, in the abyss, glows. Waves 1-4 are the Shallows, 5-8
-- Twilight, 9+ the Abyss; the water blends between depths over a few seconds.
-- The lowest band (the player's zone) stays dark at every depth.
local ART_SCALE = 3
local ART_W, ART_H = VIEW_W / ART_SCALE, VIEW_H / ART_SCALE

local function hex(h)
    return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255 }
end

-- Bands run top to bottom: { colour, lower edge in art px }.
local DEPTHS = {
    { bands = { { hex("#1E6A71"), 40 }, { hex("#183A55"), 100 }, { hex("#101629"), ART_H } },
      rays = 0.08, snow = 0.30, glow = 0 },        -- Shallows
    { bands = { { hex("#183A55"), 30 }, { hex("#2C2466"), 92 }, { hex("#101629"), ART_H } },
      rays = 0.035, snow = 0.55, glow = 0.35 },    -- Twilight
    { bands = { { hex("#101629"), 70 }, { hex("#0E1324"), 150 }, { hex("#060910"), ART_H } },
      rays = 0, snow = 0.75, glow = 1 },           -- Abyss
}
local RAY = hex("#CFF5A6")
local SNOW = hex("#66719A")
local GLOW = { hex("#80E0A2"), hex("#9D7FF2") }

local bgCanvas
local flakes = {}
local depthShown = 1     -- glides toward the run's current depth

local function buildFlakes()
    local rnd = lcg(20261128)
    local list = {}
    for i = 1, 110 do
        list[i] = {
            x = rnd() * ART_W, y = rnd() * ART_H,
            speed = 2 + rnd() * 6, sway = 0.5 + rnd() * 2, phase = rnd() * 6.2831853,
            a = 0.4 + rnd() * 0.6, glow = rnd() < 0.3, hue = (rnd() < 0.6) and 1 or 2,
        }
    end
    return list
end

local function updateFlakes(dt)
    local t = now()
    for _, f in ipairs(flakes) do
        f.y = f.y + f.speed * dt
        f.x = f.x + math.sin(t * 0.5 + f.phase) * f.sway * dt
        if f.y >= ART_H then f.y = f.y - ART_H end
        if f.x < 0 then f.x = f.x + ART_W elseif f.x >= ART_W then f.x = f.x - ART_W end
    end
end

local function drawDepth(d, alpha, t)
    local D = DEPTHS[d]
    local bands = D.bands
    local last = bands[#bands][1]
    love.graphics.setColor(last[1], last[2], last[3], alpha)
    love.graphics.rectangle("fill", 0, 0, ART_W, ART_H)
    for i = #bands - 1, 1, -1 do
        local c, edge = bands[i][1], bands[i][2]
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        for x = 0, ART_W - 1, 2 do                 -- 2-px columns keep the ripple chunky
            local y = edge + math.floor(1.6 * math.sin(x * 0.045 + t * 0.5 + i * 1.7) + 0.5)
            love.graphics.rectangle("fill", x, 0, 2, y)
        end
    end
    if D.rays > 0 then
        for r = 1, 3 do
            local x0 = 50 + r * 85 + 14 * math.sin(t * 0.13 + r * 2.1)
            local w = 10 + 5 * r
            love.graphics.setColor(RAY[1], RAY[2], RAY[3], D.rays * alpha * (0.75 + 0.25 * math.sin(t * 0.4 + r)))
            love.graphics.polygon("fill", x0, 0, x0 + w, 0, x0 + w - 60, 150, x0 - 60 - w * 0.5, 150)
        end
    end
    for _, f in ipairs(flakes) do
        local x, y = math.floor(f.x), math.floor(f.y)
        if f.glow then
            if D.glow > 0 then
                local c = GLOW[f.hue]
                local twinkle = 0.45 + 0.55 * math.max(0, math.sin(t * 1.3 + f.phase * 3))
                love.graphics.setColor(c[1], c[2], c[3], D.glow * twinkle * f.a * alpha)
                love.graphics.rectangle("fill", x, y, 1, 1)
            end
        else
            love.graphics.setColor(SNOW[1], SNOW[2], SNOW[3], D.snow * f.a * alpha)
            love.graphics.rectangle("fill", x, y, 1, 1)
        end
    end
end

-- Draw the water into bgCanvas. Called before the view transform is applied.
local function renderBackground()
    if not bgCanvas then return end
    local previous = love.graphics.getCanvas()   -- restore it, not just the screen
    love.graphics.setCanvas(bgCanvas)
    love.graphics.clear(0, 0, 0, 1)
    local t = now()
    local lo = math.floor(depthShown)
    local frac = depthShown - lo
    drawDepth(lo, 1, t)
    if frac > 0.001 and DEPTHS[lo + 1] then drawDepth(lo + 1, frac, t) end
    love.graphics.setCanvas(previous)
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

-- Sprite effects and bomb rings -------------------------------------------
local function addEffect(name, anim, x, y, flip)
    if not (sprites and sprites:has(name, anim)) then return end
    effects[#effects + 1] = { name = name, anim = anim, x = x, y = y, t = 0, flip = flip }
end

local function updateEffects(dt)
    for i = #effects, 1, -1 do
        local e = effects[i]
        e.t = e.t + dt
        local _, done = sprites:frameAt(e.name, e.anim, e.t)
        if done then table.remove(effects, i) end
    end
    for i = #rings, 1, -1 do
        local r = rings[i]
        r.t = r.t + dt
        if r.t >= r.dur then table.remove(rings, i) end
    end
    flash = math.max(0, flash - dt * 2.0)
end

local function drawEffects()
    for i = 1, #effects do
        local e = effects[i]
        sprites:draw(e.name, e.anim, sprites:frameAt(e.name, e.anim, e.t), e.x, e.y, e.flip)
    end
    love.graphics.setLineWidth(3)
    for i = 1, #rings do
        local r = rings[i]
        local k = r.t / r.dur
        local ease = 1 - (1 - k) * (1 - k) * (1 - k)     -- fast out, slow settle
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9 * (1 - k))
        love.graphics.circle("line", r.x, r.y, r.radius * ease)
        love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 0.5 * (1 - k))
        love.graphics.circle("line", r.x, r.y, r.radius * ease * 0.82)
    end
    love.graphics.setLineWidth(1)
end

-- Audio: files from assets/, synthesised fallbacks, failure is not fatal -----
-- Every effect the game plays. Built from audio/sfx.lua into assets/sfx.
local SFX_NAMES = { "shoot", "enemyshoot", "kill", "hit", "shieldbreak", "dash",
    "bomb", "bombready", "rescue", "wave", "gameover",
    "dive", "warp", "snipercharge", "snipershot", "pickup", "shieldup" }
-- Copies per effect, so rapid repeats overlap instead of cutting each other off.
local SFX_VOICES = { shoot = 4, enemyshoot = 4, kill = 6, hit = 4, pickup = 6, dive = 3, warp = 4 }
-- Random pitch spread per play, so constant fire never sounds mechanical.
local SFX_PITCH_JITTER = { shoot = 0.06, enemyshoot = 0.06, kill = 0.1, hit = 0.08,
    pickup = 0.08, dive = 0.06, warp = 0.05 }
-- The mothership's rumble loops while one is crossing (see updateHum).
local HUM_PATH = "assets/sfx/mothership.wav"
local hum, motherActive = nil, false

local MUSIC_PATH = "assets/music/shallows.wav"
-- How the music sits in each game mode. Muffled = low-pass, as if heard from
-- further away; the rescue window also drops the pitch like a slowing tape.
local MUSIC_MIX = {
    title     = { vol = 0.32, pitch = 1.0,  muffled = true },
    playing   = { vol = 0.55, pitch = 1.0,  muffled = false },
    waveclear = { vol = 0.55, pitch = 1.0,  muffled = false },
    paused    = { vol = 0.30, pitch = 1.0,  muffled = true },
    rescue    = { vol = 0.45, pitch = 0.78, muffled = true },
    gameover  = { vol = 0.22, pitch = 1.0,  muffled = true },
}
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
        -- fire: short falling blip (quieter: guns now fire constantly)
        shoot = buildSound(0.09, function(t, p)
            return squareAt(t, 880 - 420 * p) * (1 - p) * (1 - p) * 0.20
        end),
        -- target destroyed: noise burst
        kill = buildSound(0.16, function(t, p)
            return (noise() * 0.6 + squareAt(t, 300 + 220 * p) * 0.4)
                * (1 - p) * (1 - p) * (1 - p) * 0.40
        end),
        -- shield broken: low fall
        shieldbreak = buildSound(0.50, function(t, p)
            return sawAt(t, 220 - 150 * p) * (1 - p) * (1 - p) * 0.42
        end),
        -- wave cleared: three ascending notes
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
        -- dash: airy rising whoosh
        dash = buildSound(0.14, function(t, p)
            return (noise() * 0.55 + squareAt(t, 600 + 900 * p) * 0.15) * (1 - p) * (1 - p) * 0.30
        end),
        -- bomb: deep boom with a noisy tail
        bomb = buildSound(0.75, function(t, p)
            return (noise() * 0.6 + sawAt(t, 95 - 55 * p) * 0.6) * (1 - p) ^ 1.6 * 0.55
        end),
        -- bomb charged: two quick rising notes
        bombready = buildSound(0.22, function(t, p)
            local f = (p < 0.5) and 987.77 or 1318.51
            local np = (p * 2) % 1
            return squareAt(t, f) * (1 - np) * 0.18
        end),
        -- rescue window opens: a long falling tone, like time slowing
        rescue = buildSound(0.40, function(t, p)
            return sawAt(t, 520 - 330 * p) * (1 - 0.5 * p) * 0.30
        end),
    }
end

local function initAudio()
    if not (love.sound and love.audio) then return nil end
    local okSynth, synth = pcall(buildSounds)
    if not okSynth or type(synth) ~= "table" then synth = {} end

    local pools = {}
    for _, name in ipairs(SFX_NAMES) do
        local base
        local path = "assets/sfx/" .. name .. ".wav"
        if love.filesystem.getInfo(path) then
            local ok, src = pcall(love.audio.newSource, path, "static")
            if ok then base = src end
        end
        if not base and synth[name] then
            local ok, src = pcall(love.audio.newSource, synth[name], "static")
            if ok then base = src; base:setVolume(0.7) end
        end
        if base then
            local voices = { base }
            for i = 2, SFX_VOICES[name] or 2 do voices[i] = base:clone() end
            pools[name] = { voices = voices, nextVoice = 1 }
        end
    end
    if next(pools) == nil then return nil end
    return pools
end

local function playSound(name)
    if muted or not audio then return end
    local pool = audio[name]
    if not pool then return end
    local src = pool.voices[pool.nextVoice]
    pool.nextVoice = pool.nextVoice % #pool.voices + 1
    local jitter = SFX_PITCH_JITTER[name] or 0
    src:stop()
    src:setPitch(1 + (love.math.random() * 2 - 1) * jitter)
    src:play()
end

local function initHum()
    if not (love.audio and love.filesystem.getInfo(HUM_PATH)) then return nil end
    local ok, src = pcall(love.audio.newSource, HUM_PATH, "static")
    if not ok then return nil end
    src:setLooping(true)
    return src
end

-- Play the rumble only while a mothership is crossing during live play.
local function updateHum()
    if not hum then return end
    local want = motherActive and not muted and game and game.mode == "playing"
    if want and not hum:isPlaying() then
        hum:play()
    elseif not want and hum:isPlaying() then
        hum:pause()
    end
end

local function initMusic()
    if not (love.audio and love.filesystem.getInfo(MUSIC_PATH)) then return nil end
    local ok, src = pcall(love.audio.newSource, MUSIC_PATH, "stream")
    if not ok then return nil end
    src:setLooping(true)
    src:setVolume(0)
    src:play()
    return src
end

-- Glide the music toward the current mode's mix.
local function updateMusic(dt)
    if not music then return end
    local mix = MUSIC_MIX[game and game.mode or "title"] or MUSIC_MIX.playing
    musicVol = musicVol + (mix.vol - musicVol) * math.min(1, dt * 4)
    musicPitch = musicPitch + (mix.pitch - musicPitch) * math.min(1, dt * 10)
    music:setVolume(musicVol)
    music:setPitch(musicPitch)
    if mix.muffled ~= musicMuffled then
        musicMuffled = mix.muffled
        -- Filters need OpenAL EFX; without it the music just stays unfiltered.
        if musicMuffled then
            pcall(music.setFilter, music, { type = "lowpass", volume = 1, highgain = 0.12 })
        else
            pcall(music.setFilter, music)
        end
    end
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
        if e.owner == "player" then
            playSound("shoot")
            addEffect("muzzle_flash", "flash", x, y)
        else
            playSound("enemyshoot")
        end
        spawnParticles(x, y, 2, IVORY, 60, 2)
    elseif kind == "kill" then
        playSound("kill")
        if e.type == "drone" or e.type == "diver" then
            addEffect("explosion_small", "burst", x, y)
        else
            addEffect("explosion_medium", "burst", x, y)
        end
        spawnParticles(x, y, 8, CORAL, 175, 3)
        spawnParticles(x, y, 4, AMBER, 120, 2)
        if e.type == "mothership" then
            motherActive = false
            if hum then hum:stop() end
            spawnParticles(x, y, 20, AMBER, 220, 3)
        end
    elseif kind == "mothership" then
        motherActive = true
    elseif kind == "mothergone" then
        motherActive = false
        if hum then hum:stop() end
    elseif kind == "dive" then
        playSound("dive")
    elseif kind == "warp" then
        playSound("warp")
    elseif kind == "snipercharge" then
        playSound("snipercharge")
    elseif kind == "snipershot" then
        playSound("snipershot")
        spawnParticles(x, y, 4, CORAL, 90, 2)
    elseif kind == "pickup" then
        playSound("pickup")
        addEffect("scrap_sparkle", "sparkle", x, y)
    elseif kind == "shieldup" then
        playSound("shieldup")
        addEffect("scrap_sparkle", "sparkle", x, y)
        spawnParticles(x, y, 14, MINT, 160, 3)
    elseif kind == "combo" then
        comboPop = 1
    elseif kind == "hit" then
        playSound("hit")
        addEffect("hit_spark", "spark", x, y)
    elseif kind == "shieldbreak" then
        playSound("shieldbreak")
        addEffect("deflector", "break", x, y)
        spawnParticles(x, y, 18, MINT, 215, 3)
        spawnParticles(x, y, 8, IVORY, 150, 2)
    elseif kind == "rescue" then
        playSound("rescue")
    elseif kind == "bomb" then
        playSound("bomb")
        addEffect("explosion_medium", "burst", x, y)
        rings[#rings + 1] = { x = x, y = y, radius = e.radius or 260, t = 0, dur = 0.45 }
        -- Kept gentle and brief: big full-screen flashes are harsh and can
        -- affect photosensitive players.
        flash = e.rescue and 0.28 or 0.18
        spawnParticles(x, y, 30, AMBER, 320, 3)
        spawnParticles(x, y, 16, IVORY, 260, 2)
    elseif kind == "bombready" then
        playSound("bombready")
    elseif kind == "dash" then
        playSound("dash")
        dashFx = { start = now(), dirX = e.dirX or 0 }
    elseif kind == "wave" then
        motherActive = false                         -- a crossing mothership leaves with the wave
        if hum then hum:stop() end
        playSound("wave")
        spawnParticles(x, y, 12, AMBER, 145, 3)
    elseif kind == "gameover" then
        motherActive = false
        if hum then hum:stop() end
        playSound("gameover")
        addEffect("hurt_burst", "burst", x, y)
        addEffect("explosion_medium", "burst", x, y)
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


-- Fallback shape for the ship, used only when the sprite art cannot load ----
local function drawShipShape(cx, cy, a)
    local w, h = 46, 20
    local x, y = cx - w / 2, cy - h / 2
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
end

-- Entities -----------------------------------------------------------------
local FLIGHT_STATES = { entering = true, diving = true, returning = true }
local PLATED_ANIM = { "idle_broken", "idle_cracked", "idle_intact" }   -- by HP 1..3

-- One enemy, by type and state. Flyers in the air turn to their heading.
local function drawEnemy(a, t)
    local s = a.state
    if s == "queued" then return end
    if s == "warping" then
        local progress = Game.WARP_TIME - (a.warp or 0)
        sprites:draw("warp_in", "warp", sprites:frameAt("warp_in", "warp", progress), a.cx, a.cy)
        return
    end
    local kind = a.type
    if kind == "mothership" then
        -- The art faces left; mirror it when crossing to the right.
        sprites:draw("mothership", "fly", sprites:frameAt("mothership", "fly", t), a.cx, a.cy, a.vx > 0)
    elseif kind == "plated" then
        local anim = PLATED_ANIM[math.max(1, math.min(3, a.hp))]
        sprites:draw("plated", anim, sprites:frameAt("plated", anim, t), a.cx, a.cy)
    elseif kind == "sniper" then
        if a.charge then
            local el = Game.SNIPER_CHARGE - a.charge
            sprites:draw("sniper", "charge", sprites:frameAt("sniper", "charge", el), a.cx, a.cy)
        elseif a.recoil then
            sprites:draw("sniper", "recoil", sprites:frameAt("sniper", "recoil", 0.24 - a.recoil), a.cx, a.cy)
        else
            sprites:draw("sniper", "idle", sprites:frameAt("sniper", "idle", t), a.cx, a.cy)
        end
    elseif FLIGHT_STATES[s] then
        local frame, rot = Sprites.heading(a.vx, a.vy)
        sprites:draw(kind, "flight", frame, a.cx, a.cy, false, 1, rot)
    elseif s == "windup" and kind == "diver" then
        local el = Game.ENEMY_TYPES.diver.windup - (a.windup or 0)
        sprites:draw("diver", "windup", sprites:frameAt("diver", "windup", el), a.cx, a.cy)
    else
        sprites:draw(kind, "idle", sprites:frameAt(kind, "idle", t), a.cx, a.cy)
    end
end

local SHAPE_COLOR = { drone = CORAL, diver = AMBER, plated = AMBER, sniper = CORAL, mothership = CORAL }

local function drawAliens(state)
    local aliens = state.aliens
    if not aliens then return end
    local t = now()
    for i = 1, #aliens do
        local a = aliens[i]
        if a.state ~= "queued" then
            if sprites then
                drawEnemy(a, t)
            else
                local c = SHAPE_COLOR[a.type] or CORAL
                love.graphics.setColor(c[1], c[2], c[3], a.state == "warping" and 0.4 or 1)
                love.graphics.rectangle("fill", a.x, a.y, a.w, a.h, 6, 6)
            end
        end
    end
end

-- A charging sniper paints its locked aim: a pulsing line that brightens as
-- the shot approaches.
local function drawTelegraphs(state)
    local t = now()
    for _, a in ipairs(state.aliens or {}) do
        if a.charge and a.aimX then
            local dx, dy = a.aimX - a.cx, a.aimY - a.cy
            local len = math.sqrt(dx * dx + dy * dy)
            if len > 1 then
                dx, dy = dx / len, dy / len
                local k = 1 - a.charge / Game.SNIPER_CHARGE
                local alpha = 0.3 + 0.6 * k
                if sprites then
                    local rot = math.atan2(-dx, dy)         -- the tile's long axis points south
                    local frame = sprites:frameAt("sniper_telegraph", "pulse", t)
                    for d = 30, 1150, 12 do
                        sprites:draw("sniper_telegraph", "pulse", frame, a.cx + dx * d, a.cy + dy * d, false, alpha, rot)
                    end
                else
                    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], alpha)
                    love.graphics.line(a.cx, a.cy, a.cx + dx * 1150, a.cy + dy * 1150)
                end
            end
        end
    end
end

-- Scrap spins as it sinks; shield cells pulse with a soft ring.
local function drawPickups(state)
    local t = now()
    for _, k in ipairs(state.pickups or {}) do
        if k.kind == "shield" then
            local pulse = 0.6 + 0.4 * math.sin(t * 6 + k.phase)
            love.graphics.setColor(MINT[1], MINT[2], MINT[3], 0.35 * pulse)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", k.cx, k.cy, 16 + 3 * pulse)
            love.graphics.setLineWidth(1)
            if sprites then
                sprites:draw("hud_icons", "icons", sprites:named("hud_icons", "icons", "deflector_charge"), k.cx, k.cy, false, 0.8 + 0.2 * pulse)
            end
        elseif sprites then
            sprites:draw("scrap", "spin", sprites:frameAt("scrap", "spin", t + k.phase), k.cx, k.cy)
        else
            love.graphics.setColor(AMBER[1], AMBER[2], AMBER[3], 1)
            love.graphics.rectangle("fill", k.cx - 6, k.cy - 6, 12, 12)
        end
    end
end

-- The simulation stores invulnerability as a countdown (0 = vulnerable), so a
-- bare truth test would keep the ship blinking forever: 0 is truthy in Lua.
local function isBlinking(p)
    local inv = p.invulnerable
    if type(inv) == "number" and inv > 0 then
        return math.floor(now() * 9) % 2 == 0
    end
    return false
end

local function drawPlayer(state)
    local p = state.player
    if not p or not p.w then return end
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local alpha = isBlinking(p) and 0.35 or 1
    local t = now()

    if not sprites then
        drawShipShape(cx, cy, alpha)
        return
    end

    local dashT = dashFx and (t - dashFx.start)
    local dashing = dashT and dashT < sprites:duration("interceptor", "dash_left")
        and math.abs(dashFx.dirX) >= 0.3
    if dashing then
        local flip = dashFx.dirX > 0          -- art banks left; mirror for right
        sprites:draw("interceptor", "flame", sprites:frameAt("interceptor", "flame", t), cx, cy, flip, alpha)
        sprites:draw("interceptor", "dash_left", sprites:frameAt("interceptor", "dash_left", dashT), cx, cy, flip, alpha)
    elseif bankDir ~= 0 then
        local flip = bankDir > 0
        sprites:draw("interceptor", "flame", sprites:frameAt("interceptor", "flame", t), cx, cy, flip, alpha)
        sprites:draw("interceptor", "bank_left", sprites:frameAt("interceptor", "bank_left", bankTime), cx, cy, flip, alpha)
    else
        sprites:draw("interceptor", "idle", sprites:frameAt("interceptor", "idle", t), cx, cy, false, alpha)
    end

    if (state.shields or 0) > 0 then
        sprites:draw("deflector", "pulse", sprites:frameAt("deflector", "pulse", t), cx, cy, false, 0.9)
    end
end

local function drawBullets(state)
    local bullets = state.bullets
    if not bullets then return end
    local pelletFrame = sprites and sprites:frameAt("enemy_pellet", "fly", now())
    for i = 1, #bullets do
        local b = bullets[i]
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        if sprites then
            if b.kind == "bolt" then
                local frame, rot = Sprites.heading(b.vx or 0, b.vy)
                sprites:draw("sniper_bolt", "fly", frame, cx, cy, false, 1, rot)
            elseif b.owner == "alien" then
                sprites:draw("enemy_pellet", "fly", pelletFrame, cx, cy)
            else
                sprites:draw("shot_basic", "fly", 1, cx, cy)
            end
        else
            local col = (b.owner == "alien") and CORAL or IVORY
            love.graphics.setColor(col[1], col[2], col[3], 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end
end

-- HUD ----------------------------------------------------------------------
local function drawHudIcon(name, cx, cy, alpha)
    if sprites then
        sprites:draw("hud_icons", "icons", sprites:named("hud_icons", "icons", name), cx, cy, false, alpha)
    else
        love.graphics.setColor(MINT[1], MINT[2], MINT[3], alpha)
        love.graphics.circle("fill", cx, cy, 9)
    end
end

local function drawHUD(state)
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, HUD_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, HUD_H - 2, VIEW_W, 2)

    local midY = math.floor(HUD_H / 2)
    local ty = math.floor((HUD_H - fonts.hud:getHeight()) / 2)
    local sy = math.floor((HUD_H - fonts.small:getHeight()) / 2)

    love.graphics.setFont(fonts.hud)
    love.graphics.setColor(tint(IVORY, 1))
    local scoreText = string.format("SCORE %06d", math.max(0, math.floor(state.score or 0)))
    love.graphics.print(scoreText, 22, ty)

    -- Left cluster continues: scrap, then the kill-chain multiplier.
    local lx = 22 + fonts.hud:getWidth(scoreText) + 26
    drawHudIcon("scrap", lx + 12, midY, 1)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.print(tostring(state.scrap or 0), lx + 30, ty)
    lx = lx + 30 + fonts.hud:getWidth("000") + 22
    local mult = state.comboMultiplier and state:comboMultiplier() or 1
    if (state.chain or 0) >= 2 then
        local pop = 1 + 0.35 * comboPop
        drawHudIcon("combo", lx + 12, midY, mult > 1 and 1 or 0.5)
        love.graphics.setColor(tint(mult > 1 and AMBER or IVORY, mult > 1 and 1 or 0.6))
        local text = (mult > 1) and string.format("x%g", mult) or ("CHAIN " .. state.chain)
        love.graphics.print(text, lx + 30, ty + fonts.hud:getHeight() / 2, 0, pop, pop, 0, fonts.hud:getHeight() / 2)
    end

    love.graphics.setColor(tint(IVORY, 0.85))
    love.graphics.printf("WAVE " .. math.max(1, math.floor(state.wave or 1)), 0, ty, VIEW_W, "center")

    -- Right cluster, laid out right to left: Dash, Bomb, Shields.
    love.graphics.setFont(fonts.small)
    local x = VIEW_W - 22

    local dashReady = (state.dashCooldown or 0) <= 0
    x = x - 24
    drawHudIcon("dash_ready", x + 12, midY, dashReady and 1 or 0.28)

    local barW, barH = 96, 12
    x = x - 18 - barW
    local charge = math.max(0, math.min(1, state.bombCharge or 0))
    love.graphics.setColor(tint(RULE, 1))
    love.graphics.rectangle("fill", x, midY - barH / 2, barW, barH)
    if charge >= 1 then
        local pulse = 0.75 + 0.25 * math.sin(now() * 8)
        love.graphics.setColor(tint(IVORY, pulse))
    else
        love.graphics.setColor(tint(AMBER, 0.9))
    end
    love.graphics.rectangle("fill", x, midY - barH / 2, math.floor(barW * charge), barH)
    local label = (charge >= 1) and "BOMB READY" or "BOMB"
    local lw = fonts.small:getWidth(label)
    x = x - 8 - lw
    love.graphics.setColor(tint(IVORY, charge >= 1 and 1 or 0.6))
    love.graphics.print(label, x, sy)

    local shields = state.shields or 0
    local slots = math.max(shields, (state.stats and state.stats.shieldMax) or 1, 1)
    x = x - 22
    for i = slots, 1, -1 do
        x = x - 28
        drawHudIcon("deflector_charge", x + 12, midY, (i <= shields) and 1 or 0.22)
    end
    local slabel = "SHIELD"
    x = x - 8 - fonts.small:getWidth(slabel)
    love.graphics.setColor(tint(shields > 0 and IVORY or CORAL, shields > 0 and 0.6 or 1))
    love.graphics.print(slabel, x, sy)
end

local function drawFooter()
    love.graphics.setColor(PANEL[1], PANEL[2], PANEL[3], 0.94)
    love.graphics.rectangle("fill", 0, VIEW_H - FOOT_H, VIEW_W, FOOT_H)
    love.graphics.setColor(RULE[1], RULE[2], RULE[3], 1)
    love.graphics.rectangle("fill", 0, VIEW_H - FOOT_H, VIEW_W, 2)

    local p = prompts()
    local text = string.format("%s   MOVE      %s   DASH      %s   BOMB      %s   PAUSE",
        p.move, p.dash, p.bomb, p.pause)
    if p.extras then text = text .. "      " .. p.extras end
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.66))
    love.graphics.printf(text, 0, VIEW_H - FOOT_H + 11, VIEW_W, "center")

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
    local w, h = 640, 470
    local x, y = (VIEW_W - w) / 2, 110
    drawPanel(x, y, w, h)

    love.graphics.setFont(fonts.big)
    love.graphics.setColor(tint(MINT, 1))
    love.graphics.printf("OCEAN ROGUELIKE", x, y + 32, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.78))
    love.graphics.printf("Dive from the sunlit shallows into the abyss.", x, y + 100, w, "center")

    local p = prompts()
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, 1))
    love.graphics.printf("PRESS " .. p.start .. " TO START", x, y + 148, w, "center")

    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, 0.82))
    local lines = {
        "MOVE      " .. p.move,
        "DASH      " .. p.dash,
        "BOMB      " .. p.bomb .. "  (charges from kills)",
        "GUNS      FIRE AUTOMATICALLY",
        (lastDevice == "keyboard") and "PAUSE  P      MUTE  M      QUIT  ESC"
            or ("PAUSE      " .. p.pause),
    }
    local top = y + 206
    for i = 1, #lines do
        love.graphics.printf(lines[i], x + 40, top + (i - 1) * 28, w - 80, "center")
    end

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(CORAL, 0.95))
    love.graphics.printf("One hit with no shield ends the run.\nA charged Bomb pressed as you're hit can still save you.",
        x + 40, top + 5 * 28 + 18, w - 80, "center")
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
    love.graphics.printf("PRESS " .. prompts().pause .. " TO RESUME", x, y + 116, w, "center")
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
    love.graphics.printf("PRESS " .. prompts().restart .. " TO RESTART", x, y + 216, w, "center")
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

-- The rescue window: coral tint, a shrinking timer ring and a key prompt.
local function drawRescue(state)
    local p = state.player
    local cx, cy = p.x + p.w / 2, p.y + p.h / 2
    local k = math.max(0, (state.rescueTimer or 0) / Game.RESCUE_WINDOW)

    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.12)
    love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    love.graphics.setColor(CORAL[1], CORAL[2], CORAL[3], 0.85)
    love.graphics.setLineWidth(6)
    love.graphics.rectangle("line", 3, 3, VIEW_W - 6, VIEW_H - 6)
    love.graphics.setLineWidth(3)
    love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], 0.9)
    love.graphics.circle("line", cx, cy, 24 + 56 * k)
    love.graphics.setLineWidth(1)

    if math.floor(now() * 14) % 2 == 0 then
        love.graphics.setFont(fonts.mid)
        love.graphics.setColor(tint(IVORY, 1))
        love.graphics.printf(prompts().bombShort .. "!", cx - 120, cy - 100, 240, "center")
    end
end

local function drawPlayfield(state)
    if bgCanvas then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(bgCanvas, 0, 0, 0, ART_SCALE, ART_SCALE)
    else
        love.graphics.setColor(BG[1], BG[2], BG[3], 1)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    drawTelegraphs(state)
    drawPickups(state)
    drawAliens(state)
    drawBullets(state)

    if state.mode ~= "title" and state.mode ~= "gameover" and state.player then
        drawPlayer(state)
    end

    if sprites then drawEffects() end
    drawParticles()

    if flash > 0 then
        love.graphics.setColor(IVORY[1], IVORY[2], IVORY[3], flash)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    if state.mode == "rescue" then drawRescue(state) end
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
    love.graphics.setDefaultFilter("nearest", "nearest")

    buildFonts()
    flakes = buildFlakes()
    bgCanvas = love.graphics.newCanvas(ART_W, ART_H)
    bgCanvas:setFilter("nearest", "nearest")
    particles, effects, rings = {}, {}, {}
    releaseAllKeys()
    audio = initAudio()
    hum = initHum()
    music = initMusic()
    muted = false

    local err
    sprites, err = Sprites.load()
    if not sprites then
        print("Sprites unavailable, drawing shapes instead: " .. tostring(err))
    end

    -- A controller already plugged in sets the prompts from the start.
    if love.joystick then
        for _, js in ipairs(love.joystick.getJoysticks()) do
            if js:isGamepad() then useGamepad(js) end
        end
    end

    game = Game.new()
    prevMode = game.mode
    acc = 0
end

local function updateBank(dt)
    local b = 0
    local v = game and game.player and game.player.bank or 0
    if v < -0.2 then b = -1 elseif v > 0.2 then b = 1 end
    if b ~= bankDir then
        bankDir, bankTime = b, 0
    else
        bankTime = bankTime + dt
    end
end

function love.update(dt)
    if dt > MAX_FRAME_DT then dt = MAX_FRAME_DT end

    local fxDt = (game and game.mode == "rescue") and dt * RESCUE_FX_SPEED or dt
    updateParticles(fxDt)
    if sprites then updateEffects(fxDt) end
    updateFlakes(fxDt)

    if not game then return end

    -- The water descends with the run (the title stays in the shallows).
    local depth = (game.mode == "title") and 1 or Waves.sector(game.wave)
    depthShown = depthShown + math.max(-dt * 0.35, math.min(dt * 0.35, depth - depthShown))

    -- A mode change (start, pause, wave clear, game over) invalidates any time
    -- carried over from the previous mode, so the new mode never inherits it.
    if game.mode ~= prevMode then
        acc = 0
        if game.mode == "playing" and (prevMode == "title" or prevMode == "gameover") then
            particles, effects, rings, flash, dashFx = {}, {}, {}, 0, nil
            if music then music:seek(0) end          -- every run starts the song fresh
        end
        prevMode = game.mode
    end
    updateMusic(dt)
    updateHum()
    comboPop = math.max(0, comboPop - dt * 3)

    if game.mode == "paused" then
        pending.dash, pending.bomb = false, false
        return
    end

    acc = acc + dt
    -- Keyboard wins when both are in use; otherwise the gamepad steers.
    local padX, padY = pollGamepads()
    local kx = axis(keys.leftArrow or keys.leftA, keys.rightArrow or keys.rightD)
    local ky = axis(keys.upArrow or keys.upW, keys.downArrow or keys.downS)
    if kx ~= 0 or ky ~= 0 then
        input.moveX, input.moveY = kx, ky
    else
        input.moveX, input.moveY = padX, padY
    end
    input.dash, input.bomb = pending.dash, pending.bomb
    local steps = 0
    while acc >= FIXED_DT and steps < MAX_STEPS do
        acc = acc - FIXED_DT
        steps = steps + 1

        Game.update(game, FIXED_DT, input)
        -- Presses are consumed by the first tick that sees them.
        input.dash, input.bomb = false, false
        pending.dash, pending.bomb = false, false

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

    -- Nothing to press Dash or Bomb on outside of play.
    local m = game.mode
    if m ~= "playing" and m ~= "rescue" then
        pending.dash, pending.bomb = false, false
    end

    updateBank(dt)
end

function love.draw()
    renderBackground()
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
    lastDevice = "keyboard"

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
    if key == "space" then pending.bomb = true end
    if key == "lshift" or key == "rshift" then pending.dash = true end

    if key == "kpenter" then key = "return" end
    if game and Game.keypressed then
        Game.keypressed(game, key)
    end
end

function love.keyreleased(key)
    local slot = KEY_SLOT[key]
    if slot then keys[slot] = false end
end

function love.gamepadpressed(joystick, button)
    useGamepad(joystick)
    if not game then return end
    local key, dash, bomb = Controls.button(button, game.mode)
    if dash then pending.dash = true end
    if bomb then pending.bomb = true end
    if key then Game.keypressed(game, key) end
end

function love.joystickadded(joystick)
    if joystick:isGamepad() then useGamepad(joystick) end
end

function love.joystickremoved(joystick)
    triggerHeld[joystick:getID()] = nil
end

function love.focus(focused)
    if not focused then
        releaseAllKeys()
        acc = 0
        if game and (game.mode == "playing" or game.mode == "waveclear" or game.mode == "rescue") then
            game:keypressed("p")
        end
    end
end
