-- Reef Reaper -- sound: effects, the mothership's hum and the music mix.
-- Effects load from assets/sfx (built from audio/sfx.lua) with synthesised
-- fallbacks; failure is never fatal: without audio every call does nothing.

local Sound = {
    muted = false,
    motherActive = false,   -- a mothership is crossing (its hum may play)
    -- The player's levels (settings.lua musicVol, sfxVol): 0..1, times the mix.
    volumes = { music = 1, sfx = 1 },
}

-- Every effect the game plays.
local SFX_NAMES = { "shoot", "enemyshoot", "kill", "hit", "shieldbreak", "dash",
    "bomb", "bombready", "rescue", "wave", "gameover",
    "dive", "warp", "snipercharge", "snipershot", "pickup", "shieldup", "levelup", "pounce", "feast",
    "bossdeath",
    -- The first batch from research/sound-design.md (2026-12-01): a tell of
    -- its own for each attack, the jellyfish's charge, overcharge and zap,
    -- the parry's and the close dodge's stingers.
    "tell_beam", "tell_pulse", "tell_mine", "tell_hook", "tell_ambush", "tell_brood",
    "jelly_charge", "overcharge", "zap", "parry", "closedodge",
    "eel_creak", "eel_coil", "eel_gulp", "squid_tick", "squid_whine", "squid_suck",
    -- the third: entries, dives, the families' voices
    "entry_whoosh", "enemy_dive", "acid_sizzle", "ink_whoosh", "spore_puff",
    -- the new fish's and the themed hazards' own (2026-12-05)
    "tell_ray", "ray_line", "tell_chain", "chain_live", "tell_coil", "coil_ring", "coil_break",
    "latch_on", "latch_off", "shell_glance", "shell_reflect", "shell_crack", "mend",
    "tell_vent", "vent_erupt", "convoy_horn" }
-- Sounds the game loops, their level set each frame (Sound.loop).
local LOOP_NAMES = { "crackle", "heartbeat" }
-- The least time between two plays of one effect (s): a pile-up of the same
-- tell or zap in a frame is one sound.
local SFX_GAP = { tell_beam = 0.15, tell_pulse = 0.15, tell_mine = 0.15, tell_hook = 0.15, tell_ambush = 0.15,
    tell_brood = 0.15, jelly_charge = 0.2, overcharge = 0.5, zap = 0.08, parry = 0.1, closedodge = 0.1,
    eel_creak = 0.2, eel_coil = 0.2, eel_gulp = 0.3, squid_tick = 0.04, squid_whine = 0.2, squid_suck = 0.3,
    entry_whoosh = 0.2, enemy_dive = 0.06, acid_sizzle = 0.12, ink_whoosh = 0.15, spore_puff = 0.08,
    tell_ray = 0.2, ray_line = 0.15, tell_chain = 0.2, chain_live = 0.8, tell_coil = 0.15, coil_ring = 0.2,
    coil_break = 0.1, latch_on = 0.1, latch_off = 0.1, shell_glance = 0.05, shell_reflect = 0.1,
    shell_crack = 0.1, mend = 0.2, tell_vent = 0.2, vent_erupt = 0.2, convoy_horn = 0.3 }
-- Copies per effect, so rapid repeats overlap instead of cutting each other off.
local SFX_VOICES = { shoot = 4, enemyshoot = 4, kill = 6, hit = 4, pickup = 6, dive = 3, warp = 4, zap = 3,
    enemy_dive = 3, entry_whoosh = 3, shell_glance = 3, chain_live = 1, latch_on = 3 }
-- Random pitch spread per play, so constant fire never sounds mechanical.
local SFX_PITCH_JITTER = { shoot = 0.06, enemyshoot = 0.06, kill = 0.1, hit = 0.08,
    pickup = 0.08, dive = 0.06, warp = 0.05, shell_glance = 0.06, latch_on = 0.05 }
-- The mothership's rumble loops while one is crossing (see Sound.update).
local HUM_PATH = "assets/sfx/mothership.wav"
-- Songs (assets/music/<id>.wav, made from audio/music/<id>.strudel.js). Every
-- screen plays the song chosen in the settings (Settings.MUSIC; the owner,
-- 2026-12-04: "change the 'battle music' option to just music and have it
-- select the track that plays even in the start screen"; the title had
-- always played Shallows), each mode its own mix. Each gain brings its loudness (RMS above
-- 100 Hz) to Shallows', so comparing them is fair (re-measured 2026-12-05 with the
-- synthesised drums: audio/AUDIO.md).
local TRACKS = {
    shallows = 1.0,     -- -18.6 dBFS
    frenzy   = 1.0,     -- -18.6
    neon     = 1.11,    -- -19.6
    lumen    = 1.22,    -- -20.3
    tidal    = 1.14,    -- -19.8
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
    tide      = { vol = 0.40, pitch = 1.0,  muffled = true },
    descent   = { vol = 0.40, pitch = 1.0,  muffled = true },     -- (between depths: descent.lua)
    victory   = { vol = 0.50, pitch = 1.0,  muffled = false },
    -- The settings panel previews the combat song chosen there.
    preview   = { vol = 0.55, pitch = 1.0,  muffled = false },
}
local WAVE_NOTES = { 523.25, 659.25, 783.99 }

-- Boss layers (2026-12-02; made in LMMS, audio/music/boss/*.mmp): each combat
-- song has a layer for each boss, written over that song's chords and
-- sections and exactly as long as its loop (assets/music/boss/<song>_<boss>
-- .ogg). While a boss is in the water its layer streams over the song in
-- step with it, fading in through the boss's entrance and out when it falls.
-- Every layer is built at the same loudness (-22 dBFS above 100 Hz, audio/tool
-- stem; the songs sit at -18.5), so BOSS_LAYER is each boss's level against
-- its song: the deeper the boss, the more of it.
local BOSS_LAYER = { jelly = 1.1, eel = 1.15, squid = 1.2 }
local LAYER_MODES = { playing = true, paused = true, rescue = true }   -- a fight in progress
local LAYER_FADE_IN, LAYER_FADE_OUT = 1.5, 1.0   -- per second: about 2 s in, 3 s out
local LAYER_DRIFT = 0.03                          -- s out of step before it is re-synced
-- A seek made before play() sometimes lands one mixer period (20 ms) behind the
-- song, under LAYER_DRIFT, so for its first frames, while still faint, a
-- started layer is held to 5 ms; a seek while playing lands within 2 ms.
local LAYER_SETTLE, LAYER_SETTLE_DRIFT = 6, 0.005 -- frames, s

-- Depth (2026-11-29): the deeper the run, the more the music sounds heard
-- through water, whatever song is playing. The highs fall away (a low-pass,
-- as Shallows' own depth setting scales its filters by 1, 0.62, 0.38) and a
-- reverb tail grows (its "space"). It glides in over a few seconds at each
-- molt. Indexed by depth: 0 shallows, 1 twilight, 2 abyss.
local DEPTH_MIX = {
    [0] = { highgain = 1,    wet = 0 },
    [1] = { highgain = 0.62, wet = 0.2 },
    [2] = { highgain = 0.38, wet = 0.35 },
}
local DEPTH_GLIDE = 0.6          -- per second toward the target (about 4 s to settle)
local DEPTH_EFFECT = "reef_depth"
local MUFFLED_HIGHGAIN = 0.12    -- the muffled modes (title, pause, picks...)
local depthHG, depthWet = 1, 0   -- the depth mix now, gliding
local depthWetSet = -1           -- the reverb volume last handed to OpenAL

local pools          -- [name] = { voices = {Source...}, nextVoice, base, last }, or nil
local loops          -- [name] = { src, vol, want }, or nil
local hum            -- the looping rumble, or nil
local music          -- [id] = { src, gain, vol, muffled, pulse }; src nil when
                     -- unavailable, pulse its light-sync map (or nil)
local musicPitch = 1
local combatSong = "frenzy"   -- the settings' choice (Sound.setCombatSong)
local activeSong             -- the id playing now
local layers = {}            -- ["<song>_<boss>"] = { src (false when missing), song, boss, vol, hg, wet, n }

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
            out[name] = { voices = voices, nextVoice = 1, base = base:getVolume() }
        end
    end
    if next(out) == nil then return nil end
    return out
end

local function loadLoops()
    if not love.audio then return nil end
    local out = {}
    for _, name in ipairs(LOOP_NAMES) do
        local path = "assets/sfx/" .. name .. ".wav"
        if love.filesystem.getInfo(path) then
            local ok, src = pcall(love.audio.newSource, path, "static")
            if ok then
                src:setLooping(true)
                out[name] = { src = src, vol = 0, want = 0 }
            end
        end
    end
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
    for id, gain in pairs(TRACKS) do
        local path = "assets/music/" .. id .. ".wav"
        local src
        if love.audio and love.filesystem.getInfo(path) then
            local ok, s = pcall(love.audio.newSource, path, "stream")
            if ok then
                s:setLooping(true)
                s:setVolume(0)
                src = s
            end
        end
        -- The light-sync map (audio/tool pulse): see Sound.pulse.
        local pulse
        local okMap, map = pcall(function() return love.filesystem.load("assets/music/" .. id .. ".pulse.lua")() end)
        if okMap and type(map) == "table" and map.rate then pulse = map end
        out[id] = { src = src, gain = gain, vol = 0, hg = 1, wet = false, pulse = pulse }
    end
    return out
end

-- The song a mode plays.
local function songFor(mode)
    return combatSong                              -- (the title's too)
end

-- A boss layer's stream, opened the first time its boss comes.
local function layerFor(song, boss)
    local id = song .. "_" .. boss
    local l = layers[id]
    if l == nil then
        local path, src = "assets/music/boss/" .. id .. ".ogg", false
        if love.audio and love.filesystem.getInfo(path) then
            local ok, s = pcall(love.audio.newSource, path, "stream")
            if ok then
                s:setLooping(true)
                s:setVolume(0)
                src = s
            end
        end
        l = { src = src, song = song, boss = boss, vol = 0, hg = 1, wet = false }
        layers[id] = l
    end
    return l
end

-- Keep a layer on its song's beat: seek it to the song's place when they
-- drift more than LAYER_DRIFT apart (or when it starts).
local function keepInStep(l, song, force)
    local okA, a = pcall(song.tell, song, "samples")
    local okB, b = pcall(l.src.tell, l.src, "samples")
    if not (okA and okB) then return end
    if not l.n then
        local okN, n = pcall(song.getDuration, song, "samples")
        l.n = (okN and n and n > 0) and n or false
    end
    local d = b - a
    if l.n then d = (d + l.n / 2) % l.n - l.n / 2 end
    local tolerance = LAYER_DRIFT
    if (l.settle or 0) > 0 then l.settle, tolerance = l.settle - 1, LAYER_SETTLE_DRIFT end
    if force or math.abs(d) > tolerance * 44100 then pcall(l.src.seek, l.src, a, "samples") end
end

-- API --------------------------------------------------------------------------
function Sound.init()
    pools, hum, music, loops = loadEffects(), loadHum(), loadMusic(), loadLoops()
    Sound.muted = false
end

-- The player's levels (each 0..1).
function Sound.setVolumes(musicVol, sfxVol)
    Sound.volumes.music = math.max(0, math.min(1, musicVol or 1))
    Sound.volumes.sfx = math.max(0, math.min(1, sfxVol or 1))
end

-- A looping sound's level this frame (0..1; 0 fades it out and stops it).
function Sound.loop(name, vol)
    local l = loops and loops[name]
    if l then l.want = math.max(0, math.min(1, vol or 0)) end
end

-- The music ducks under what must be heard (a boss's tell, a hit on you, a
-- parry: research/sound-design.md 3.3): Sound.duck(gain, s) holds it at
-- gain (0..1) for s, then it recovers.
local duckGain, duckT = 1, 0
function Sound.duck(gain, time)
    if gain < duckGain or duckT <= 0 then duckGain = gain end
    duckT = math.max(duckT, time or 0.2)
end

-- Play an effect, optionally pitched (the slurp ladder, the chain climb),
-- optionally panned (-1 left .. 1 right: a mono effect placed beside the
-- listener).
-- vol: a share of the effect's level (default whole; a graze's glint is a
-- quarter, a volley's tell a half).
function Sound.play(name, pitch, pan, vol)
    if Sound.muted or not pools then return end
    local pool = pools[name]
    if not pool then return end
    local gap = SFX_GAP[name]
    if gap then
        local at = love.timer and love.timer.getTime() or 0
        if pool.last and at - pool.last < gap then return end
        pool.last = at
    end
    local src = pool.voices[pool.nextVoice]
    pool.nextVoice = pool.nextVoice % #pool.voices + 1
    local jitter = SFX_PITCH_JITTER[name] or 0
    src:stop()
    src:setVolume((pool.base or 1) * Sound.volumes.sfx * (vol or 1))
    src:setPitch((pitch or 1) * (1 + (love.math.random() * 2 - 1) * jitter))
    pcall(src.setRelative, src, true)
    pcall(src.setPosition, src, math.max(-1, math.min(1, pan or 0)) * 0.85, 0, 0)
    src:play()
end

function Sound.stopHum()
    if hum then hum:stop() end
end

-- Every run starts its combat song fresh.
function Sound.restartMusic()
    local tr = music and music[combatSong]
    if tr and tr.src then tr.src:seek(0) end
end

-- The combat song (a Settings.MUSIC id); an unknown id is ignored.
function Sound.setCombatSong(id)
    if TRACKS[id] then combatSong = id end
end

-- The music's pulse right now, for the lights (each 0..1): beat (kicks, a
-- flash fading in 0.12 s), glow (the music's body, slow) and spark (hats).
-- From the playing song's map at its playback position; quiet without one.
local function digit(str, i)
    local b = str:byte(i) or 48
    return ((b >= 97) and (b - 87) or (b - 48)) / 35
end
function Sound.pulse()
    local tr = music and activeSong and music[activeSong]
    local map = tr and tr.pulse
    if not (map and tr.src and tr.src:isPlaying()) then return 0, 0.5, 0 end
    local okT, t = pcall(tr.src.tell, tr.src, "seconds")
    if not okT then return 0, 0.5, 0 end
    local n = #map.beat
    local i = math.floor(t * map.rate) % n + 1
    return digit(map.beat, i), digit(map.glow, i), digit(map.spark, i)
end

-- The depth reverb's wet level, set on OpenAL's effect slot (EFX); false
-- when effects are unavailable, so the music simply stays dry.
local function setDepthReverb(wet)
    if not love.audio then return false end         -- (the dev tools run the game without audio)
    if math.abs(wet - depthWetSet) < 0.01 then return true end
    local okSupported, supported = pcall(love.audio.isEffectsSupported)
    if not (okSupported and supported) then return false end
    local ok = pcall(love.audio.setEffect, DEPTH_EFFECT, { type = "reverb", volume = math.max(0.001, wet),
        decaytime = 2.8, density = 1, diffusion = 1, gain = 0.5, highgain = 0.35, decayhighratio = 0.5 })
    if ok then depthWetSet = wet end
    return ok
end

-- Per frame: the hum plays only while a mothership crosses during live play;
-- the music glides toward the current mode's mix and the run's depth (0-2);
-- boss (a Boss.ORDER kind, or nil) brings in that boss's layer.
function Sound.update(dt, mode, depth, boss)
    duckT = duckT - dt
    if duckT <= 0 then duckGain = duckGain + (1 - duckGain) * math.min(1, dt * 6) end
    if hum then
        local want = Sound.motherActive and not Sound.muted and mode == "playing"
        if want and not hum:isPlaying() then
            hum:play()
        elseif not want and hum:isPlaying() then
            hum:pause()
        end
        hum:setVolume(Sound.volumes.sfx)
    end
    -- The loops glide to their level (outside play, silent).
    for _, l in pairs(loops or {}) do
        local want = (Sound.muted or mode ~= "playing") and 0 or l.want
        l.vol = l.vol + (want - l.vol) * math.min(1, dt * 10)
        if l.vol > 0.003 then
            if not l.src:isPlaying() then l.src:play() end
            l.src:setVolume(l.vol * Sound.volumes.sfx)
        elseif l.src:isPlaying() then
            l.src:pause()
        end
    end
    if music then
        local mix = MUSIC_MIX[mode or "title"] or MUSIC_MIX.playing
        local active = songFor(mode)
        activeSong = active
        musicPitch = musicPitch + (mix.pitch - musicPitch) * math.min(1, dt * 10)
        local target = DEPTH_MIX[depth or 0] or DEPTH_MIX[0]
        local k = math.min(1, dt * DEPTH_GLIDE)
        depthHG = depthHG + (target.highgain - depthHG) * k
        depthWet = depthWet + (target.wet - depthWet) * k
        if math.abs(depthHG - target.highgain) < 0.002 then depthHG = target.highgain end
        if math.abs(depthWet - target.wet) < 0.002 then depthWet = target.wet end
        local reverb = depthWet > 0.005 and setDepthReverb(depthWet)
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
                src:setVolume(tr.vol * Sound.volumes.music * duckGain)
                src:setPitch(on and musicPitch or 1)
                -- The low-pass: the mode's muffle times the depth. Filters need
                -- OpenAL EFX; without it the music just stays unfiltered.
                local hg = ((on and mix.muffled) and MUFFLED_HIGHGAIN or 1) * (on and depthHG or 1)
                if math.abs(hg - tr.hg) > 0.004 then
                    tr.hg = hg
                    if hg >= 0.999 then
                        pcall(src.setFilter, src)
                    else
                        pcall(src.setFilter, src, { type = "lowpass", volume = 1, highgain = hg })
                    end
                end
                local wet = (on and reverb) and true or false
                if wet ~= tr.wet then
                    tr.wet = wet
                    pcall(src.setEffect, src, DEPTH_EFFECT, wet)
                end
            end
        end
        -- The boss layer rides on the playing song: its mix, pitch, filter
        -- and reverb, in step with it.
        local song = music[active] and music[active].src
        local fight = boss and BOSS_LAYER[boss] and LAYER_MODES[mode or ""] and song
        if fight then layerFor(active, boss) end
        local hg = (mix.muffled and MUFFLED_HIGHGAIN or 1) * depthHG
        for _, l in pairs(layers) do
            local src = l.src
            if src then
                local on = fight and l.song == active and l.boss == boss
                local want = on and mix.vol * BOSS_LAYER[l.boss] or 0
                l.vol = l.vol + (want - l.vol) * math.min(1, dt * (on and LAYER_FADE_IN or LAYER_FADE_OUT))
                local over = l.song == active and song and song:isPlaying()
                if on and not src:isPlaying() then
                    keepInStep(l, song, true)
                    src:play()
                    l.settle = LAYER_SETTLE
                elseif (not over or l.vol < 0.002) and not on and src:isPlaying() then
                    src:pause()
                    l.vol = 0
                elseif over and src:isPlaying() then
                    keepInStep(l, song)
                end
                src:setVolume(l.vol * Sound.volumes.music * duckGain)
                src:setPitch(musicPitch)
                if math.abs(hg - l.hg) > 0.004 then
                    l.hg = hg
                    if hg >= 0.999 then
                        pcall(src.setFilter, src)
                    else
                        pcall(src.setFilter, src, { type = "lowpass", volume = 1, highgain = hg })
                    end
                end
                local wet = reverb and true or false
                if wet ~= l.wet then
                    l.wet = wet
                    pcall(src.setEffect, src, DEPTH_EFFECT, wet)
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
