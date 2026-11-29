-- Reef Reaper -- sound: effects, the mothership's hum and the music mix.
-- Effects load from assets/sfx (built from audio/sfx.lua) with synthesised
-- fallbacks; failure is never fatal: without audio every call does nothing.

local Sound = {
    muted = false,
    motherActive = false,   -- a mothership is crossing (its hum may play)
}

-- Every effect the game plays.
local SFX_NAMES = { "shoot", "enemyshoot", "kill", "hit", "shieldbreak", "dash",
    "bomb", "bombready", "rescue", "wave", "gameover",
    "dive", "warp", "snipercharge", "snipershot", "pickup", "shieldup", "levelup", "pounce", "feast",
    "bossdeath" }
-- Copies per effect, so rapid repeats overlap instead of cutting each other off.
local SFX_VOICES = { shoot = 4, enemyshoot = 4, kill = 6, hit = 4, pickup = 6, dive = 3, warp = 4 }
-- Random pitch spread per play, so constant fire never sounds mechanical.
local SFX_PITCH_JITTER = { shoot = 0.06, enemyshoot = 0.06, kill = 0.1, hit = 0.08,
    pickup = 0.08, dive = 0.06, warp = 0.05 }
-- The mothership's rumble loops while one is crossing (see Sound.update).
local HUM_PATH = "assets/sfx/mothership.wav"
-- Two songs: the calm "Shallows" on the title, and the fight theme "Feeding
-- Frenzy" (audio/music/frenzy.chip.lua) everywhere else, crossfading. The
-- fight theme is mastered about 6 dB hotter, so it plays at 0.7 of the mix
-- (a little above where Shallows sat, under the effects).
local TRACKS = {
    title = { path = "assets/music/shallows.wav", gain = 1.0 },
    fight = { path = "assets/music/frenzy.wav", gain = 0.7 },
}
-- How the music sits in each game mode. Muffled = low-pass, as if heard from
-- further away; the rescue window also drops the pitch like a slowing tape.
local MUSIC_MIX = {
    title     = { vol = 0.32, pitch = 1.0,  muffled = true },
    playing   = { vol = 0.55, pitch = 1.0,  muffled = false },
    waveclear = { vol = 0.55, pitch = 1.0,  muffled = false },
    paused    = { vol = 0.30, pitch = 1.0,  muffled = true },
    rescue    = { vol = 0.45, pitch = 0.78, muffled = true },
    gameover  = { vol = 0.22, pitch = 1.0,  muffled = true },
    draft     = { vol = 0.40, pitch = 1.0,  muffled = true },
    victory   = { vol = 0.50, pitch = 1.0,  muffled = false },
}
local WAVE_NOTES = { 523.25, 659.25, 783.99 }

local pools          -- [name] = { voices = {Source...}, nextVoice }, or nil
local hum            -- the looping rumble, or nil
local music          -- { title = track, fight = track }; a track is
                     -- { src, gain, vol, muffled }, its src nil when unavailable
local musicPitch = 1

-- Synthesised fallbacks ------------------------------------------------------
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
            local idx = math.min(3, math.floor(p * 3) + 1)
            local np = p * 3 - (idx - 1)
            return squareAt(t, WAVE_NOTES[idx]) * (1 - np) * 0.28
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
        -- level up: a bright bell (the built one is richer)
        levelup = buildSound(0.8, function(t, p)
            return (math.sin(2 * math.pi * 1318.5 * t) + 0.4 * math.sin(2 * math.pi * 3637 * t))
                * math.exp(-t * 5) * 0.3
        end),
        -- feast: a quick bright bling
        feast = buildSound(0.25, function(t, p)
            local f = (t < 0.05) and 2637 or 3520
            return math.sin(2 * math.pi * f * t) * math.exp(-t * 14) * 0.25
        end),
        -- dash kill: a falling square growl, then a noise crunch
        pounce = buildSound(0.4, function(t, p)
            local growl = squareAt(t, 150 - 80 * p) * ((math.floor(t * 52) % 2 == 0) and 1 or 0.35)
            return ((p < 0.55) and growl * 0.3 or noise() * 0.45) * (1 - p)
        end),
        -- rescue window opens: a long falling tone, like time slowing
        -- boss breaks apart: a long falling boom torn by noise (the built one is richer)
        bossdeath = buildSound(1.4, function(t, p)
            return (noise() * 0.5 + sawAt(t, 80 - 50 * p) * 0.6) * (1 - p) ^ 1.3 * 0.6
        end),
        rescue = buildSound(0.40, function(t, p)
            return sawAt(t, 520 - 330 * p) * (1 - 0.5 * p) * 0.30
        end),
    }
end

-- Loading --------------------------------------------------------------------
local function loadEffects()
    if not (love.sound and love.audio) then return nil end
    local okSynth, synth = pcall(buildSounds)
    if not okSynth or type(synth) ~= "table" then synth = {} end
    local out = {}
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
            out[name] = { voices = voices, nextVoice = 1 }
        end
    end
    if next(out) == nil then return nil end
    return out
end

local function loadHum()
    if not (love.audio and love.filesystem.getInfo(HUM_PATH)) then return nil end
    local ok, src = pcall(love.audio.newSource, HUM_PATH, "static")
    if not ok then return nil end
    src:setLooping(true)
    return src
end

local function loadMusic()
    local out = {}
    for name, def in pairs(TRACKS) do
        local src
        if love.audio and love.filesystem.getInfo(def.path) then
            local ok, s = pcall(love.audio.newSource, def.path, "stream")
            if ok then
                s:setLooping(true)
                s:setVolume(0)
                src = s
            end
        end
        out[name] = { src = src, gain = def.gain, vol = 0, muffled = nil }
    end
    return out
end

-- The song a mode plays.
local function trackFor(mode)
    return (mode == nil or mode == "title") and "title" or "fight"
end

-- API --------------------------------------------------------------------------
function Sound.init()
    pools, hum, music = loadEffects(), loadHum(), loadMusic()
    Sound.muted = false
end

-- Play an effect, optionally pitched (the slurp ladder, the chain climb).
function Sound.play(name, pitch)
    if Sound.muted or not pools then return end
    local pool = pools[name]
    if not pool then return end
    local src = pool.voices[pool.nextVoice]
    pool.nextVoice = pool.nextVoice % #pool.voices + 1
    local jitter = SFX_PITCH_JITTER[name] or 0
    src:stop()
    src:setPitch((pitch or 1) * (1 + (love.math.random() * 2 - 1) * jitter))
    src:play()
end

function Sound.stopHum()
    if hum then hum:stop() end
end

-- Every run starts the fight theme fresh.
function Sound.restartMusic()
    local fight = music and music.fight.src
    if fight then fight:seek(0) end
end

-- Per frame: the hum plays only while a mothership crosses during live play;
-- the music glides toward the current mode's mix.
function Sound.update(dt, mode)
    if hum then
        local want = Sound.motherActive and not Sound.muted and mode == "playing"
        if want and not hum:isPlaying() then
            hum:play()
        elseif not want and hum:isPlaying() then
            hum:pause()
        end
    end
    if music then
        local mix = MUSIC_MIX[mode or "title"] or MUSIC_MIX.playing
        local active = trackFor(mode)
        musicPitch = musicPitch + (mix.pitch - musicPitch) * math.min(1, dt * 10)
        for name, tr in pairs(music) do
            local src = tr.src
            if src then
                local on = name == active
                local want = on and mix.vol * tr.gain or 0
                tr.vol = tr.vol + (want - tr.vol) * math.min(1, dt * (on and 4 or 3))
                if on and not src:isPlaying() then
                    src:play()
                elseif not on and tr.vol < 0.002 and src:isPlaying() then
                    src:pause()
                end
                src:setVolume(tr.vol)
                src:setPitch(on and musicPitch or 1)
                local muffled = on and mix.muffled
                if muffled ~= tr.muffled then
                    tr.muffled = muffled
                    -- Filters need OpenAL EFX; without it the music just stays unfiltered.
                    if muffled then
                        pcall(src.setFilter, src, { type = "lowpass", volume = 1, highgain = 0.12 })
                    else
                        pcall(src.setFilter, src)
                    end
                end
            end
        end
    end
end

function Sound.toggleMute()
    Sound.muted = not Sound.muted
    if love.audio then
        pcall(love.audio.setVolume, Sound.muted and 0 or 1)
    end
end

return Sound
