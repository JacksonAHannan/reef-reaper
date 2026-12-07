-- Reef Reaper sound-effect recipes. Build: runtime\love-11.5-win64\lovec.exe audio\tool sfx
--
-- Each effect mixes one or more layers into a mono 44.1 kHz WAV in assets/sfx/.
-- Layer fields:
--   src       file under audio/src/ (all Kenney, CC0; see audio/AUDIO.md)
--   synth     instead of src: a synthesised layer, for sounds no sample
--             covers (its kinds: the synth notes in audio/tool/main.lua)
--   trim      {from, to} seconds, after leading silence is removed
--   pitch     playback-rate factor (0.8 = lower and longer)
--   lowpass   Hz, 24 dB/octave. Underwater sounds lose their highs first.
--   highpass  Hz
--   gain      dB relative to the other layers (each layer is peak-normalised first)
--   offset    seconds into the mix
-- Effect fields: reverb {mix, size 0..1, tail seconds}, maxLength, fadeIn,
-- fadeOut, loop (crossfade seconds, for sounds the game loops; skips reverb
-- and fades), and level (final peak in dBFS; this sets the game's mix).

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

    -- Level up from eating: a quick rising jingle of bells (C6 E6 G6, then
    -- a ringing C7) with a glassy sparkle as it lands (the user asked for
    -- more of a reward: "a chaching or a little jingle"). Synthesised bells.
    levelup = {
        layers = {
            { synth = { kind = "bell", freq = 1046.5, length = 0.35, decay = 0.12 }, lowpass = 7000, gain = -3 },
            { synth = { kind = "bell", freq = 1318.5, length = 0.35, decay = 0.12 }, lowpass = 7000, gain = -3,
              offset = 0.06 },
            { synth = { kind = "bell", freq = 1568.0, length = 0.35, decay = 0.12 }, lowpass = 7000, gain = -3,
              offset = 0.12 },
            { synth = { kind = "bell", freq = 2093.0, length = 1.1, decay = 0.45 }, lowpass = 7500,
              offset = 0.18 },
            { src = K .. "interface-sounds/glass_006.ogg", pitch = 1.6, lowpass = 9000, gain = -10, offset = 0.18 },
        },
        reverb = { mix = 0.25, size = 0.5, tail = 0.6 },
        fadeOut = 0.2, level = -8,
    },

    -- A feast lands in the stream under the growth bar: a quick bright
    -- two-note bling (E7, then A7). Synthesised.
    feast = {
        layers = {
            { synth = { kind = "bell", freq = 2637.0, length = 0.25, decay = 0.07 }, lowpass = 8000 },
            { synth = { kind = "bell", freq = 3520.0, length = 0.45, decay = 0.15 }, lowpass = 8000,
              offset = 0.05 },
        },
        reverb = { mix = 0.2, size = 0.4, tail = 0.35 },
        fadeOut = 0.1, level = -13,
    },

    -- A dash kill: an 8-bit growl as the creature pounces, then its jaws close
    -- with a crunch and a snap (the user's request: it should feel like a
    -- predator biting into its prey).
    pounce = {
        layers = {
            { synth = { kind = "growl", from = 150, to = 70, length = 0.3, rasp = 26, bits = 4 }, lowpass = 3200 },
            { src = K .. "sci-fi-sounds/explosionCrunch_004.ogg", trim = { 0, 0.2 }, pitch = 1.5,
              highpass = 250, lowpass = 5000, gain = -1, offset = 0.17 },
            { src = K .. "impact-sounds/impactSoft_medium_000.ogg", pitch = 1.8, lowpass = 4000,
              gain = -4, offset = 0.165 },
        },
        reverb = { mix = 0.15, size = 0.3, tail = 0.25 },
        fadeOut = 0.08, level = -8,
    },

    -- A boss breaks apart (playtest 2026-11-29: "some kind of cool animation
    -- and sound effect"): a deep boom under a dying 8-bit roar, the shell
    -- cracking in three crunches and a heavy shatter, then a rising bell
    -- fanfare (C5 E5 G5, a ringing C6) as its meat bursts out.
    bossdeath = {
        layers = {
            { src = K .. "sci-fi-sounds/lowFrequency_explosion_000.ogg", pitch = 0.7, lowpass = 700 },
            { synth = { kind = "growl", from = 120, to = 38, length = 0.95, rasp = 22, bits = 4 }, lowpass = 2200,
              gain = -3 },
            { src = K .. "sci-fi-sounds/explosionCrunch_004.ogg", pitch = 0.8, lowpass = 2600, gain = -2, offset = 0.04 },
            { src = K .. "impact-sounds/impactGlass_heavy_001.ogg", pitch = 0.55, lowpass = 3200, gain = -5,
              offset = 0.12 },
            { src = K .. "sci-fi-sounds/explosionCrunch_004.ogg", pitch = 0.65, lowpass = 2200, gain = -4, offset = 0.26 },
            { src = K .. "sci-fi-sounds/explosionCrunch_004.ogg", pitch = 0.95, lowpass = 3000, gain = -6, offset = 0.42 },
            { synth = { kind = "bell", freq = 523.25, length = 0.5, decay = 0.2 }, lowpass = 6000, gain = -6,
              offset = 0.62 },
            { synth = { kind = "bell", freq = 659.25, length = 0.5, decay = 0.2 }, lowpass = 6000, gain = -6,
              offset = 0.72 },
            { synth = { kind = "bell", freq = 783.99, length = 0.5, decay = 0.2 }, lowpass = 6000, gain = -6,
              offset = 0.82 },
            { synth = { kind = "bell", freq = 1046.5, length = 1.4, decay = 0.6 }, lowpass = 6500, gain = -4,
              offset = 0.92 },
        },
        reverb = { mix = 0.35, size = 0.9, tail = 1.3 },
        fadeOut = 0.5, level = -2,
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

    -- A diver peels off the formation: a soft falling swoop.
    dive = {
        layers = { { src = K .. "digital-audio/phaserDown2.ogg", lowpass = 2600, pitch = 0.9 } },
        fadeOut = 0.08, level = -21,
    },

    -- Plated and snipers materialise at their slots.
    warp = {
        layers = { { src = K .. "interface-sounds/maximize_008.ogg", pitch = 0.8, lowpass = 4000 } },
        reverb = { mix = 0.25, size = 0.5, tail = 0.4 },
        level = -19,
    },

    -- Sniper telegraph: a rising charge that lasts about as long as the aim (0.85 s).
    snipercharge = {
        layers = { { src = K .. "digital-audio/phaserUp1.ogg", pitch = 0.58, lowpass = 3200 } },
        fadeOut = 0.05, level = -13,
    },

    snipershot = {
        layers = { { src = K .. "sci-fi-sounds/laserSmall_004.ogg", pitch = 0.9, lowpass = 3500 } },
        reverb = { mix = 0.2, size = 0.4, tail = 0.3 },
        level = -13,
    },

    -- Scrap collected: a small glassy tink (pitch varies per piece).
    pickup = {
        layers = { { src = K .. "interface-sounds/glass_006.ogg", pitch = 1.15, lowpass = 6000 } },
        level = -19,
    },

    -- A shield cell restores a layer.
    shieldup = {
        layers = {
            { src = K .. "interface-sounds/maximize_006.ogg", lowpass = 5000 },
            { src = K .. "impact-sounds/impactGlass_light_000.ogg", lowpass = 5000, pitch = 1.2, gain = -8 },
        },
        reverb = { mix = 0.3, size = 0.6, tail = 0.6 },
        level = -9,
    },

    -- Mothership: a deep whale-like rumble, looped while it crosses.
    mothership = {
        layers = { { src = K .. "sci-fi-sounds/spaceEngineLow_003.ogg", trim = { 1.5, 3.7 }, lowpass = 1200 } },
        loop = 0.2, level = -15,
    },

    -- Game over: a falling steel-drum phrase.
    gameover = {
        layers = { { src = K .. "music-jingles/jingles_STEEL01.ogg", lowpass = 4200, pitch = 0.94 } },
        reverb = { mix = 0.32, size = 0.75, tail = 1.0 },
        level = -7,
    },

    -- The first batch (2026-12-01; research/sound-design.md, Tier 1). Every
    -- attack's tell its own, each rising toward its strike, so a sound says
    -- which attack is coming before the eye finds it. Starting points: none
    -- of them has been listened to in the game yet.

    -- The beam: a glassy whine climbing, a glint on top.
    tell_beam = {
        layers = {
            { synth = { kind = "sweep", from = 700, to = 1900, length = 0.7, curve = 1.6, attack = 0.25, release = 0.05,
                vib = { 6, 0.01 } }, lowpass = 6000 },
            { synth = { kind = "bell", freq = 2400, length = 0.3, decay = 0.1 }, gain = -12, offset = 0.55 },
        },
        level = -14,
    },
    -- The pulse: a throbbing swell, throbbing faster as it fills.
    tell_pulse = {
        layers = { { synth = { kind = "sweep", from = 300, to = 440, length = 0.75, wave = "tri", attack = 0.1,
            release = 0.05, trem = { 9, 0.7 } }, lowpass = 3500 } },
        level = -14,
    },
    -- The mine's fuse: a sizzle, thickening.
    tell_mine = {
        layers = { { synth = { kind = "zap", length = 0.8, density = 70, rise = 1, seed = 11 }, highpass = 2500, lowpass = 9000 } },
        level = -16,
    },
    -- The hook: a creak tightening, rising.
    tell_hook = {
        layers = {
            { synth = { kind = "growl", from = 80, to = 150, length = 0.7, rasp = 14, bits = 5 }, lowpass = 2200 },
            { synth = { kind = "thump", from = 160, to = 70, length = 0.15 }, gain = -6, offset = 0.6 },
        },
        level = -14,
    },
    -- The ambush: a rumble rising from below, a knock as it comes.
    tell_ambush = {
        layers = {
            { synth = { kind = "noise", length = 0.8, attack = 0.65, seed = 21 }, lowpass = 380 },
            { synth = { kind = "thump", from = 120, to = 45, length = 0.25 }, gain = -3, offset = 0.62 },
        },
        level = -12,
    },
    -- The brood: a wet swell, then a bloop.
    tell_brood = {
        layers = {
            { synth = { kind = "sweep", from = 180, to = 340, length = 0.8, attack = 0.2, release = 0.1, trem = { 5, 0.5 } },
                lowpass = 1800 },
            { src = K .. "interface-sounds/drop_002.ogg", pitch = 0.5, lowpass = 2000, gain = -4, offset = 0.65 },
        },
        level = -14,
    },

    -- The jellyfish (reworked 2026-12-01: only what crackles hurts).
    -- A lash's or grab's charge gathering: a soft hum climbing, a fizz under it.
    -- The third batch (2026-12-01): the rest of the plan's first tier.
    -- Low chitin: a slow heartbeat under the mix, looped (two soft thuds a
    -- 1.2 s cycle).
    heartbeat = {
        layers = {
            { synth = { kind = "thump", from = 90, to = 48, length = 0.22 } },
            { synth = { kind = "thump", from = 80, to = 44, length = 0.2 }, gain = -4, offset = 0.3 },
            { synth = { kind = "noise", length = 1.2, attack = 0.0, seed = 61 }, lowpass = 120, gain = -40 },
        },
        maxLength = 1.2, loop = 0.02, level = -12,
    },
    -- A school or flight swimming in: a wide whoosh rising over the warning
    -- (played panned toward the side it comes from).
    entry_whoosh = {
        layers = {
            { synth = { kind = "noise", length = 0.8, attack = 0.7, seed = 67 }, lowpass = 1800, highpass = 200 },
            { synth = { kind = "sweep", from = 180, to = 420, length = 0.8, curve = 2, attack = 0.5, release = 0.05 },
                lowpass = 1200, gain = -10 },
        },
        level = -17,
    },
    -- A fish attacking you (a dive, a lob, an ambush rising, a pilferer):
    -- a falling dark sweep, the game's one sound for that.
    enemy_dive = {
        layers = {
            { synth = { kind = "sweep", from = 700, to = 180, length = 0.32, curve = 1, attack = 0.02, release = 0.08 },
                lowpass = 1600 },
            { synth = { kind = "noise", length = 0.3, attack = 0.05, seed = 71 }, lowpass = 900, gain = -10 },
        },
        level = -16,
    },
    -- The families' voices (research/sound-design.md 2.4): Acid fizzes, Ink
    -- whooshes low and smoky, Spore puffs.
    acid_sizzle = {
        layers = {
            { synth = { kind = "noise", length = 0.28, attack = 0.0, seed = 73 }, highpass = 2500, lowpass = 7000 },
            { synth = { kind = "zap", length = 0.25, density = 30, rise = 0, seed = 79 }, highpass = 4000, gain = -12 },
        },
        fadeOut = 0.1, level = -22,
    },
    ink_whoosh = {
        layers = {
            { synth = { kind = "noise", length = 0.45, attack = 0.15, seed = 83 }, lowpass = 800 },
            { synth = { kind = "sweep", from = 260, to = 120, length = 0.3, curve = 1, attack = 0.02, release = 0.1 },
                lowpass = 700, gain = -6, offset = 0.05 },
        },
        level = -18,
    },
    spore_puff = {
        layers = {
            { synth = { kind = "noise", length = 0.14, attack = 0.01, seed = 89 }, lowpass = 700 },
            { synth = { kind = "thump", from = 200, to = 120, length = 0.1 }, gain = -8 },
        },
        level = -20,
    },
    -- The eel and the squid (research/sound-design.md, local: the bosses'
    -- voices; the second batch, 2026-12-01). The eel is deep and throaty:
    -- a low growl and a breath.
    -- Its jaw's tell (sweep, slam, the triple slam, the second bite): a
    -- creaking hinge over a deep inhale.
    eel_creak = {
        layers = {
            { synth = { kind = "growl", from = 55, to = 85, length = 0.7, rasp = 9, bits = 6 }, lowpass = 900 },
            { synth = { kind = "noise", length = 0.7, attack = 0.55, seed = 41 }, lowpass = 700, gain = -6 },
        },
        level = -13,
    },
    -- The lunge's coil: a pressure whistle building.
    eel_coil = {
        layers = {
            { synth = { kind = "sweep", from = 260, to = 820, length = 0.8, curve = 2, attack = 0.3, release = 0.05 },
                lowpass = 2600 },
            { synth = { kind = "noise", length = 0.8, attack = 0.7, seed = 43 }, highpass = 1200, lowpass = 4000,
                gain = -12 },
        },
        level = -14,
    },
    -- The gulp, its channel: a suction pulling in, falling then rising.
    eel_gulp = {
        layers = {
            { synth = { kind = "sweep", from = 480, to = 140, length = 0.5, curve = 1, attack = 0.05, release = 0.02 },
                lowpass = 1300 },
            { synth = { kind = "sweep", from = 140, to = 420, length = 0.35, curve = 2, attack = 0.02, release = 0.08 },
                lowpass = 1300, offset = 0.48 },
            { synth = { kind = "noise", length = 0.8, attack = 0.4, seed = 47 }, lowpass = 900, gain = -8 },
        },
        level = -13,
    },
    -- The squid is rubbery, clicking, wet. Its mantle's clock: a tick on each
    -- flash, faster and faster through a tell (pitched up on the last).
    squid_tick = {
        layers = {
            { synth = { kind = "thump", from = 1400, to = 700, length = 0.035 } },
            { synth = { kind = "noise", length = 0.03, attack = 0.0, seed = 53 }, highpass = 2500, gain = -8 },
        },
        level = -16,
    },
    -- The spear's aim: a thin whine.
    squid_whine = {
        layers = {
            { synth = { kind = "sweep", from = 900, to = 1500, length = 0.6, curve = 2, attack = 0.2, release = 0.05 },
                lowpass = 5000 },
        },
        level = -19,
    },
    -- The ball closing and the ink's pump: a gathering suck.
    squid_suck = {
        layers = {
            { synth = { kind = "noise", length = 0.7, attack = 0.6, seed = 59 }, lowpass = 650 },
            { synth = { kind = "sweep", from = 320, to = 110, length = 0.7, curve = 1, attack = 0.3, release = 0.05 },
                lowpass = 900, gain = -4 },
        },
        level = -14,
    },
    jelly_charge = {
        layers = {
            { synth = { kind = "sweep", from = 220, to = 660, length = 0.65, curve = 2, attack = 0.15, release = 0.04 },
                lowpass = 3000 },
            { synth = { kind = "zap", length = 0.65, density = 25, rise = 1, seed = 31 }, highpass = 3000, gain = -10 },
        },
        level = -13,
    },
    -- The overcharge's tell: an electric whine climbing as the light runs
    -- down every tentacle, the crackle thickening under it.
    overcharge = {
        layers = {
            { synth = { kind = "sweep", from = 120, to = 900, length = 1.4, wave = "saw", curve = 2, attack = 0.2,
                release = 0.08 }, lowpass = 3000 },
            { synth = { kind = "zap", length = 1.4, density = 60, rise = 1, seed = 41 }, highpass = 2000, gain = -4 },
        },
        level = -10,
    },
    -- A discharge: a crack of electricity with a body under it (a lash's
    -- crack, the overcharge spent).
    zap = {
        layers = {
            { synth = { kind = "zap", length = 0.25, density = 160, buzz = 70, seed = 51 }, lowpass = 9000 },
            { src = K .. "digital-audio/zapThreeToneDown.ogg", pitch = 1.2, lowpass = 6000, gain = -6 },
            { synth = { kind = "thump", from = 130, to = 50, length = 0.2 }, gain = -4 },
        },
        maxLength = 0.6, fadeOut = 0.08,
        level = -9,
    },
    -- The tips' crackle, looped: the game sets its level by how near a
    -- live tip is (main.lua fx.crackleLevel).
    crackle = {
        layers = { { synth = { kind = "zap", length = 1.6, density = 45, seed = 61 }, highpass = 1800, lowpass = 7000 } },
        loop = 0.2, level = -18,
    },

    -- The skill stingers: the brightest, shortest sounds in the game, used
    -- for nothing else. The parry: a struck glass bar, high.
    parry = {
        layers = {
            { synth = { kind = "bell", freq = 2600, length = 0.6, decay = 0.25 } },
            { synth = { kind = "bell", freq = 3900, length = 0.4, decay = 0.15 }, gain = -6 },
            { src = K .. "impact-sounds/impactGlass_light_000.ogg", pitch = 1.3, lowpass = 9000, gain = -6 },
        },
        reverb = { mix = 0.2, size = 0.4, tail = 0.4 },
        level = -6,
    },
    -- The close dodge: a quick rising glint, a breath of air.
    closedodge = {
        layers = {
            { synth = { kind = "sweep", from = 900, to = 2600, length = 0.18, curve = 0.7, attack = 0.01, release = 0.08 } },
            { synth = { kind = "noise", length = 0.2, attack = 0.02, seed = 71 }, highpass = 3000, gain = -8 },
        },
        level = -9,
    },

    -- The new fish and the themed hazards (2026-12-05): a sound of their own
    -- for each, so every attack is known by ear. The tells (tell_*) rise
    -- toward the strike and end on it, like the first batch's. Starting
    -- points: none of them has been listened to in the game yet.

    -- The Electric Ray's charge (Attackers.RAY.CHARGE, 1.0 s): a deep
    -- electric thrum gathering, a buzzing saw climbing an octave and pulsing,
    -- the crackle thickening; it ends on the line's release.
    tell_ray = {
        layers = {
            { synth = { kind = "sweep", from = 55, to = 110, length = 1.0, wave = "saw", curve = 1.5, attack = 0.5,
                release = 0.04, trem = { 14, 0.5 } }, lowpass = 900 },
            { synth = { kind = "sweep", from = 110, to = 220, length = 1.0, curve = 1.5, attack = 0.6, release = 0.04 },
                lowpass = 1500, gain = -6 },
            { synth = { kind = "zap", length = 1.0, density = 40, rise = 0.9, seed = 101 }, highpass = 1800,
                lowpass = 6000, gain = -10 },
        },
        level = -13,
    },
    -- Its line of current sweeping down the whole water: a crack, then a
    -- flickering buzz falling away (180 to 60 Hz) as the line runs on.
    ray_line = {
        layers = {
            { synth = { kind = "zap", length = 0.12, density = 200, seed = 103 }, lowpass = 7000 },
            { synth = { kind = "thump", from = 150, to = 50, length = 0.3 }, gain = -3 },
            { synth = { kind = "sweep", from = 180, to = 60, length = 1.3, wave = "saw", curve = 0.6, attack = 0.01,
                release = 0.5, trem = { 22, 0.45 } }, lowpass = 1400, gain = -4 },
            { synth = { kind = "zap", length = 1.2, density = 35, seed = 109 }, highpass = 2500, lowpass = 6000,
                gain = -12 },
        },
        reverb = { mix = 0.15, size = 0.4, tail = 0.3 },
        fadeOut = 0.5, level = -10,
    },
    -- Chain Jellies leaving their slots, the current dim between them
    -- (Attackers.CHAIN.WARN, 0.9 s): two soft tones a few hertz apart beating
    -- against each other as they climb, a faint fizz; it ends as the current
    -- goes live.
    tell_chain = {
        layers = {
            { synth = { kind = "sweep", from = 300, to = 340, length = 0.9, curve = 2, attack = 0.5, release = 0.05 },
                lowpass = 2000 },
            { synth = { kind = "sweep", from = 306, to = 347, length = 0.9, curve = 2, attack = 0.5, release = 0.05 },
                lowpass = 2000 },
            { synth = { kind = "sweep", from = 150, to = 170, length = 0.9, wave = "tri", curve = 2, attack = 0.6,
                release = 0.05 }, lowpass = 1200, gain = -8 },
            { synth = { kind = "zap", length = 0.9, density = 20, rise = 0.8, seed = 113 }, highpass = 3000,
                lowpass = 7000, gain = -14 },
        },
        level = -14,
    },
    -- The current switching on between them (each live turn): a snap, then
    -- a buzzing hum (98 Hz) that holds a moment and dies. It comes back every
    -- 2.1 s for each Chain drifting, so it sits low in the mix: -13 until
    -- the owner (2026-12-07): "The chain electricity sound effect is super
    -- loud and annoying. It ends up overwhelming the music." Now -24, the
    -- saw's buzz rounded (lowpass 1600 -> 800) and shorter.
    chain_live = {
        layers = {
            { synth = { kind = "zap", length = 0.06, density = 250, seed = 127 }, lowpass = 6000, gain = -2 },
            { synth = { kind = "sweep", from = 92, to = 98, length = 0.45, wave = "saw", curve = 0.5, attack = 0.01,
                release = 0.3, trem = { 30, 0.35 } }, lowpass = 800 },
            { synth = { kind = "sweep", from = 196, to = 196, length = 0.6, attack = 0.01, release = 0.3 },
                lowpass = 2000, gain = -6 },
            { synth = { kind = "zap", length = 0.6, density = 40, seed = 131 }, highpass = 2500, lowpass = 6000,
                gain = -12 },
        },
        fadeOut = 0.25, level = -24,
    },
    -- The Coiler rearing in its slot (Attackers.COIL.REAR, 0.7 s): a dry
    -- hiss rattling and rising over a tightening rubbery tone, a knock as it
    -- springs.
    tell_coil = {
        layers = {
            { synth = { kind = "noise", length = 0.7, attack = 0.55, seed = 137, trem = { 18, 0.7 } },
                highpass = 1500, lowpass = 4500, gain = -5 },
            { synth = { kind = "sweep", from = 140, to = 280, length = 0.7, wave = "tri", curve = 1.5, attack = 0.3,
                release = 0.05, vib = { 7, 0.02 } }, lowpass = 1800 },
            { synth = { kind = "thump", from = 220, to = 110, length = 0.12 }, gain = -4, offset = 0.6 },
        },
        level = -12,
    },
    -- Its ring closing round the creature: water swirling (a whoosh swelling
    -- and ebbing three times a second) and a whistle curling round.
    coil_ring = {
        layers = {
            { synth = { kind = "noise", length = 1.0, attack = 0.25, seed = 139, trem = { 3.2, 0.6 } },
                highpass = 300, lowpass = 1800 },
            { synth = { kind = "sweep", from = 380, to = 520, length = 1.0, attack = 0.1, release = 0.3,
                vib = { 3.2, 0.12 } }, lowpass = 2500, gain = -8 },
        },
        level = -12,
    },
    -- The ring broken by a dash: a rubbery snap, water rushing out, the
    -- Coiler's dazed wobble.
    coil_break = {
        layers = {
            { synth = { kind = "thump", from = 380, to = 120, length = 0.1 } },
            { synth = { kind = "noise", length = 0.08, attack = 0.002, seed = 149 }, highpass = 1500, lowpass = 5000,
                gain = -6 },
            { synth = { kind = "noise", length = 0.35, attack = 0.02, seed = 151 }, highpass = 200, lowpass = 1500,
                gain = -6, offset = 0.02 },
            { synth = { kind = "sweep", from = 320, to = 220, length = 0.45, wave = "tri", attack = 0.03,
                release = 0.15, vib = { 8, 0.05 } }, lowpass = 1800, gain = -7, offset = 0.08 },
        },
        reverb = { mix = 0.15, size = 0.35, tail = 0.25 },
        level = -9,
    },
    -- A Latcher clinging like a remora: a wet suction thwop, then a rubbery
    -- wobble as it grips.
    latch_on = {
        layers = {
            { synth = { kind = "sweep", from = 520, to = 140, length = 0.1, curve = 0.6, attack = 0.004,
                release = 0.03 }, lowpass = 2000 },
            { synth = { kind = "noise", length = 0.12, attack = 0.005, seed = 157 }, lowpass = 900, gain = -6 },
            { synth = { kind = "sweep", from = 160, to = 130, length = 0.3, wave = "tri", attack = 0.02,
                release = 0.12, trem = { 25, 0.8 } }, lowpass = 1200, gain = -6, offset = 0.06 },
        },
        level = -13,
    },
    -- Flung off by a dash: the sucker popping free (a cork-like bloop rising),
    -- then water rushing past as it tumbles away.
    latch_off = {
        layers = {
            { synth = { kind = "sweep", from = 180, to = 900, length = 0.06, curve = 0.8, attack = 0.003,
                release = 0.02 }, lowpass = 3000 },
            { synth = { kind = "noise", length = 0.3, attack = 0.03, seed = 163 }, highpass = 250, lowpass = 1600,
                gain = -7, offset = 0.03 },
            { synth = { kind = "thump", from = 140, to = 70, length = 0.08 }, gain = -8 },
        },
        level = -12,
    },
    -- Spit glancing off a Shieldback's nacre shell (often: as quiet and short
    -- as a hit): a dull hard tock and a short skid off it, darker and far
    -- shorter than the parry.
    shell_glance = {
        layers = {
            { synth = { kind = "bell", freq = 950, length = 0.15, decay = 0.035 }, lowpass = 4000 },
            { synth = { kind = "thump", from = 600, to = 300, length = 0.04 }, gain = -4 },
            { synth = { kind = "noise", length = 0.06, attack = 0.002, seed = 167 }, highpass = 1200, lowpass = 3500,
                gain = -10 },
            { synth = { kind = "sweep", from = 1400, to = 700, length = 0.08, curve = 0.7, attack = 0.003,
                release = 0.04 }, lowpass = 3000, gain = -12, offset = 0.01 },
        },
        level = -17,
    },
    -- An elder's shell turning the glob back at the creature (over the
    -- glance): a springy whip rising and the glob launched with a wet blub.
    shell_reflect = {
        layers = {
            { synth = { kind = "sweep", from = 300, to = 1200, length = 0.14, wave = "tri", curve = 0.8,
                attack = 0.005, release = 0.04 }, lowpass = 3200 },
            { src = K .. "interface-sounds/bong_001.ogg", pitch = 0.8, lowpass = 1800, gain = -3, offset = 0.06 },
            { synth = { kind = "bell", freq = 1200, length = 0.2, decay = 0.05 }, gain = -10 },
        },
        reverb = { mix = 0.15, size = 0.35, tail = 0.2 },
        level = -14,
    },
    -- The shell cracked open: a ceramic crack (dense snaps), a hollow tock, a
    -- low thud, fragments ticking after. Not the creature's glass shield.
    shell_crack = {
        layers = {
            { synth = { kind = "zap", length = 0.12, density = 220, seed = 173 }, highpass = 300, lowpass = 3500 },
            { synth = { kind = "bell", freq = 520, length = 0.3, decay = 0.06 }, gain = -4 },
            { synth = { kind = "thump", from = 200, to = 80, length = 0.2 }, gain = -3 },
            { synth = { kind = "zap", length = 0.4, density = 25, seed = 179 }, highpass = 1500, lowpass = 4000,
                gain = -10, offset = 0.1 },
        },
        reverb = { mix = 0.2, size = 0.4, tail = 0.3 },
        level = -10,
    },
    -- A Cleaner Wrasse starting to mend a wounded fish: a soft warm purr and a
    -- gentle rising sigh, low and soft, unlike the creature's reward chimes.
    mend = {
        layers = {
            { synth = { kind = "sweep", from = 220, to = 247, length = 0.7, wave = "tri", attack = 0.15,
                release = 0.25, trem = { 11, 0.6 } }, lowpass = 1600, gain = -2 },
            { synth = { kind = "sweep", from = 392, to = 587, length = 0.5, curve = 0.6, attack = 0.08,
                release = 0.2 }, lowpass = 2400, gain = -4, offset = 0.1 },
            { synth = { kind = "bell", freq = 784, length = 0.4, decay = 0.12 }, lowpass = 3000, gain = -14,
                offset = 0.3 },
        },
        reverb = { mix = 0.25, size = 0.5, tail = 0.4 },
        level = -16,
    },
    -- A vent waking (Attackers.VENT.RUMBLE, 1.2 s): a deep rumble building
    -- from the seabed and bubbles rising up the column, sparse, then thick
    -- and climbing.
    tell_vent = {
        layers = {
            { synth = { kind = "noise", length = 1.2, attack = 1.05, seed = 181 }, lowpass = 220 },
            { synth = { kind = "sweep", from = 45, to = 60, length = 1.2, attack = 0.9, release = 0.1 }, lowpass = 300,
                gain = -4 },
            { synth = { kind = "bubble", length = 1.2, rate = 30, rise = 0.85, from = 300, to = 700, climb = 1,
                glide = 1.2, seed = 191 }, lowpass = 2500, gain = -5 },
        },
        level = -11,
    },
    -- The column erupting (Attackers.VENT.ERUPT, 1.1 s): a boom, then a
    -- roaring rush of scalding water boiling with bubbles, thinning out.
    vent_erupt = {
        layers = {
            { synth = { kind = "thump", from = 110, to = 40, length = 0.35 } },
            { synth = { kind = "noise", length = 1.1, attack = 0.03, seed = 193 }, highpass = 150, lowpass = 2500,
                gain = -1 },
            { synth = { kind = "noise", length = 1.1, attack = 0.05, seed = 197 }, lowpass = 300, gain = -4 },
            { synth = { kind = "bubble", length = 1.0, rate = 70, from = 250, to = 900, seed = 199 }, lowpass = 3000,
                gain = -8, offset = 0.05 },
        },
        reverb = { mix = 0.2, size = 0.6, tail = 0.5 },
        fadeOut = 0.3, level = -9,
    },
    -- A Convoy's laden carrier setting out: a deep horn swelling (a filtered
    -- saw with its fifth, a slow vibrato, like a whale's call) over a churn
    -- of water.
    convoy_horn = {
        layers = {
            { synth = { kind = "sweep", from = 69, to = 73, length = 1.6, wave = "saw", attack = 0.4, release = 0.5,
                vib = { 4.5, 0.012 } }, lowpass = 650 },
            { synth = { kind = "sweep", from = 103, to = 110, length = 1.6, wave = "saw", attack = 0.5, release = 0.5,
                vib = { 4.5, 0.012 } }, lowpass = 650, gain = -6 },
            { synth = { kind = "noise", length = 1.6, attack = 0.6, seed = 211, trem = { 2, 0.5 } }, lowpass = 400,
                gain = -8 },
        },
        reverb = { mix = 0.25, size = 0.7, tail = 0.6 },
        level = -11,
    },
}
