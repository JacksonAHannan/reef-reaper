-- Orbit Defender sound-effect recipes. Build: runtime\love-11.5-win64\lovec.exe audio\tool sfx
--
-- Each effect mixes one or more layers into a mono 44.1 kHz WAV in assets/sfx/.
-- Layer fields:
--   src       file under audio/src/ (all Kenney, CC0; see audio/AUDIO.md)
--   trim      {from, to} seconds, after leading silence is removed
--   pitch     playback-rate factor (0.8 = lower and longer)
--   lowpass   Hz, 24 dB/octave. Underwater sounds lose their highs first.
--   highpass  Hz
--   gain      dB relative to the other layers (each layer is peak-normalised first)
--   offset    seconds into the mix
-- Effect fields: reverb {mix, size 0..1, tail seconds}, maxLength, fadeIn,
-- fadeOut, and level (final peak in dBFS; this sets the game's mix).

local K = "kenney/"

return {
    -- Fires every 0.26 s, so it is the quietest sound in the game.
    shoot = {
        layers = { { src = K .. "interface-sounds/drop_003.ogg", lowpass = 4500, pitch = 1.05 } },
        fadeOut = 0.05, level = -21,
    },

    -- Enemy shots: a low, soft "blub" so incoming fire is audible but not alarming.
    enemyshoot = {
        layers = { { src = K .. "interface-sounds/bong_001.ogg", pitch = 0.72, lowpass = 1800 } },
        fadeOut = 0.05, level = -22,
    },

    -- A soft body thump plus a deep watery bloop, with a short wet tail.
    kill = {
        layers = {
            { src = K .. "impact-sounds/impactSoft_medium_002.ogg", lowpass = 2400 },
            { src = K .. "interface-sounds/drop_002.ogg", pitch = 0.55, lowpass = 2200, gain = -4, offset = 0.01 },
        },
        reverb = { mix = 0.22, size = 0.35, tail = 0.35 },
        level = -11,
    },

    -- A hit that doesn't kill: small and dull.
    hit = {
        layers = { { src = K .. "impact-sounds/impactSoft_medium_000.ogg", pitch = 1.3, lowpass = 3000 } },
        level = -17,
    },

    -- The shield shatters, then rings like glass through water.
    shieldbreak = {
        layers = {
            { src = K .. "impact-sounds/impactGlass_heavy_001.ogg", lowpass = 5000, pitch = 0.9 },
            { src = K .. "sci-fi-sounds/forceField_002.ogg", lowpass = 2600, pitch = 0.85, gain = -5, offset = 0.02 },
        },
        reverb = { mix = 0.35, size = 0.7, tail = 0.8 },
        level = -6,
    },

    -- A rush of water past the hull.
    dash = {
        layers = {
            { src = K .. "sci-fi-sounds/thrusterFire_003.ogg", trim = { 1.3, 1.62 }, lowpass = 2600 },
            { src = K .. "digital-audio/phaseJump1.ogg", lowpass = 3200, pitch = 1.15, gain = -7 },
        },
        fadeIn = 0.015, fadeOut = 0.12, maxLength = 0.45,
        level = -13,
    },

    -- A deep, rounded depth-charge boom with a long dark tail.
    bomb = {
        layers = {
            { src = K .. "sci-fi-sounds/lowFrequency_explosion_000.ogg", lowpass = 900 },
            { src = K .. "sci-fi-sounds/explosionCrunch_004.ogg", lowpass = 1400, pitch = 0.85, gain = -4 },
        },
        reverb = { mix = 0.3, size = 0.85, tail = 1.0 },
        fadeOut = 0.4, level = -3,
    },

    -- Bomb charged: a gentle three-note chime.
    bombready = {
        layers = { { src = K .. "digital-audio/threeTone1.ogg", lowpass = 5000 } },
        reverb = { mix = 0.3, size = 0.6, tail = 0.6 },
        level = -12,
    },

    -- Rescue window: a slowed, falling three-tone, like time stretching.
    rescue = {
        layers = { { src = K .. "digital-audio/zapThreeToneDown.ogg", pitch = 0.8, lowpass = 2800 } },
        reverb = { mix = 0.3, size = 0.7, tail = 0.6 },
        level = -8,
    },

    -- Wave cleared: a rising steel-drum phrase.
    wave = {
        layers = { { src = K .. "music-jingles/jingles_STEEL02.ogg", lowpass = 6000 } },
        reverb = { mix = 0.28, size = 0.65, tail = 0.8 },
        level = -8,
    },

    -- Game over: a falling steel-drum phrase.
    gameover = {
        layers = { { src = K .. "music-jingles/jingles_STEEL01.ogg", lowpass = 4200, pitch = 0.94 } },
        reverb = { mix = 0.32, size = 0.75, tail = 1.0 },
        level = -7,
    },
}
