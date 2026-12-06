# Reef Reaper audio

The songs are composed in [Strudel](https://strudel.cc); the boss layers over them in LMMS (below). Sound effects are processed from CC0 sources; a few (the level-up bell, the pounce growl, the boss's fall) have synthesised layers. Since 2026-12-01 the tool also synthesises sweeps (whines, rises, glints), electricity (crackle, sizzle, discharge), body thumps and noise (rumbles, whooshes), for the first batch from `research/sound-design.md` (local): a tell for each attack, the jellyfish's charge, overcharge, zap and looped crackle, and the parry and close-dodge stingers. On 2026-12-05 the fish added on 2026-12-04/05 and the themed hazards got sounds of their own in place of borrowed ones (the Electric Ray's charge and line, the Chain Jellies' warning and live current, the Coiler's rearing, ring and break, the Latcher's clinging and release, the Shieldback's glance, reflected glob and cracked shell, the Cleaner Wrasse's mending, the vents' rumble and eruption, the Convoy's horn), with a `bubble` synth (streams of rising bubbles) and a tremolo on `noise`. Recipe fields: the top of `audio/sfx.lua` and the synth notes in `audio/tool/main.lua`. None of the new ones has had a listening pass yet. A small Lua tool turns all of it into game assets. It runs on the bundled LÖVE, with no other dependencies.

| What | Source of truth | Built asset |
|---|---|---|
| Title music, and a combat option: "Shallows" | `audio/music/shallows.strudel.js` | `assets/music/shallows.wav` (126 BPM, 60.95 s) |
| Combat: "Blood in the Water" | `audio/music/frenzy.strudel.js` | `assets/music/frenzy.wav` (140 BPM, 54.86 s) |
| Combat: "Neon Abyss" | `audio/music/neon.strudel.js` | `assets/music/neon.wav` (138 BPM, 55.65 s) |
| Combat: "Lumen Drift" | `audio/music/lumen.strudel.js` | `assets/music/lumen.wav` (172 BPM, 44.65 s) |
| Combat: "Tidal Rave" | `audio/music/tidal.strudel.js` | `assets/music/tidal.wav` (140 BPM, 54.86 s) |
| Light-sync maps | each song's WAV, via `audio\tool pulse` | `assets/music/<id>.pulse.lua` |
| Boss layers: one per combat song per boss (made in LMMS) | `audio/music/boss/<song>_<boss>.mmp` | `assets/music/boss/<song>_<boss>.ogg` (as long as the song's loop) |
| Sound effects | `audio/sfx.lua` recipes + `audio/src/` | `assets/sfx/*.wav` (44.1 kHz mono) |

Every song is a 32-cycle (32-bar) seamless loop, 44.1 kHz stereo.

## Aesthetic

The run descends from the sunlit shallows into the deep sea, so audio reads as heard through water:
- low-passed highs
- slightly lowered pitch
- soft attacks
- short, dark reverb tails

Shallows has a `depth` setting (0 shallows, 1 twilight, 2 abyss) that darkens its filters and deepens its reverb, so the same song can be rendered for each sector.

## Combat songs (2026-11-29)

The user asked for several fast-paced, vaguely futuristic combat themes to compare, picked in the settings. The aesthetic is bioluminescent rainbow light and a futuristic ocean. An 8-bit theme came first, but the user found it too harsh ("it sounds better in the mellower Strudel sound"), so every option uses Shallows' palette:
- 909-style drums (synthesised in Strudel since 2026-12-05: "Drums" below);
- filtered saw basses and pads;
- triangle bells and arpeggios through echo;
- warm low-passed leads with vibrato;
- Shallows' bubble blips and sonar pings.

| Song | Style | Shape (32 bars) |
|---|---|---|
| Blood in the Water | Triumphant synth anthem, D minor | fanfare intro 4, verse 8, chorus 8 (resolves to D major), half-time bridge 4 (bass climbing G-A-Bb-B), chorus a whole step up 8 |
| Neon Abyss | Darksynth, E minor | kick-and-bass intro 4, gated stabs and arpeggio 8, the lead 8, beatless "deep" 4, everything with the lead an octave up 8 |
| Lumen Drift | Liquid drum & bass, D minor / F major | beatless glow 4, breakbeat drop 8, the floating lead 8, still 4, drop with shimmer 8 |
| Tidal Rave | Euphoric trance, A minor | kick and offbeat bass 4, pumping chords build 8, breakdown 4, drop 8, peak with a doubled lead 8 |
| Shallows | The original dreamy techno, B minor | groove 8, full 8, hook 8, bridge 8 |

- **Blood in the Water keeps the 8-bit theme's composition.** `frenzy.strudel.js` was generated from its note data (the harmony lines and the transposed chorus come out exact). The file is the source of truth; edit it directly.
- **In-game loudness is matched:** each song's gain in `sound.lua` brings its loudness (RMS above 100 Hz: one 100 Hz high-pass on the mono mix) to Shallows' −18.6 dBFS. Re-measured with the synthesised drums (2026-12-05; each song came out 0.2 to 0.6 dB louder than with the 909's):
  - Frenzy −18.6 dBFS, gain 1.0;
  - Neon −19.6, gain 1.11;
  - Lumen −20.3, gain 1.22;
  - Tidal −19.8, gain 1.14.
- **Loop checks:** no clipping; peaks −0.5 (Neon) to −1.9 dBFS, higher than the 909 renders' −1.6 to −3.5 because the synthesised kick has less crest at the same loudness; seam jumps as small as the 909 renders' (0.004 to 0.018 of full scale).

### Drums (2026-12-05)

The drums were Strudel's TR-909 sample bank, from a library with no licence (research/music-sample-licences.md, local). They are now synthesised in each song's code: one block of voices, the same in every song, before its drum parts. Each voice takes a rhythm (`bd("x*4")`), and the song's own `.gain()`, `.room()` and `.orbit()` stay as they were. Only the drums changed; every other part, the tempos and the 32-cycle loops are as before.

Each voice was shaped and levelled after the 909 hit it replaces: both rendered alone on strudel.cc, then compared by loudness (the loudest 100 ms), the time to fall 20 and 40 dB, octave bands and, for the kick, its pitch every 10 ms.

| Voice | Replaces | Made of |
|---|---|---|
| `bd` | kick | A sine from G1 whose pitch starts 28.5 semitones up and falls exponentially (188, 151, 128, 109, 96 Hz over its first 40 ms; the 909's: 207, 166, 136, 114, 96), gone in 100 ms; a 6 ms noise click, 1-6 kHz |
| `sd` | snare, its rolls | Two triangles (A3, E4) dropping 7 semitones in 40 ms, a faint sine body (A2), white noise at 2-10 kHz in two decays (0.15 s and 0.26 s) |
| `cp` | clap | Four 12 ms bursts of noise band-passed at 1.2 kHz, 0.006 cycles apart (8-11 ms at these tempos: the 909's flam), and a 0.3 s tail |
| `hh` | closed hat | White noise at 3-9 kHz (40 ms, and a faint 120 ms tail), an 800 Hz tick, and six detuned square waves (205-800 Hz, the cymbal's metallic ring) above 7 kHz |
| `oh` | open hat | The same, longer: noise at 3-11 kHz (0.26 s and 0.55 s), the squares above 6 kHz (0.3 s) |
| `rd` | ride (Lumen Drift) | Noise at 6-14 kHz (0.5 s), a 700 Hz tick, the squares 2.3 times higher, above 4 kHz (0.9 s) |
| `cr` | crash | Noise at 2-9 kHz (0.85 s and 1.2 s), a 550 Hz body (0.3 s), the squares above 3 kHz (1 s) |

**Against the 909, each hit alone at gain 1:**
- loudest 100 ms within 0.5 dB (the crash within 1.1 dB);
- the −20 and −40 dB times within 15 ms (the crash within 50 ms);
- in the songs' rhythms at 172 BPM, each part's loudness within 0.5 dB.

**The five loops, against the 909 renders:**
- the same length to the sample, so the boss layers stay in step;
- octave bands from 125 Hz up within 2.7 dB (Lumen's 16 kHz band 5 dB up), the 63 Hz band 0.7 to 2.3 dB down;
- light-sync maps rebuilt: every kick flash on the same frame as before (Shallows 127, Frenzy 111, Neon 111, Lumen 52, Tidal 113), 79 to 99% of the hat sparks too.
- In Tidal the hue used to step on about a third of the off-beat bass notes as well, the ones crossing the 0.6 threshold only just; it now steps on the kicks alone.

**Two Strudel details:**
- A double-quoted string is a pattern, so the squares' six frequencies are written as a mini-notation chord.
- An envelope longer than its event is cut short (superdough ramps only as far as the event's end), so each voice sets `.dur()`, in cycles, long enough for its envelopes at 172 BPM. A sample used to play to its end anyway.

**Not yet heard by ear:** the owner's listening pass should judge them.

### Light sync

The enemies' and bosses' bioluminescence follows whatever song is playing (the user's idea, 2026-11-29).

- **The map:** `audio\tool pulse <id>` analyses a loop into `<id>.pulse.lua`. It holds 60 frames a second, with a base-36 digit per frame for each channel:
  - **beat:** kick onsets below 150 Hz, a flash fading in 0.12 s;
  - **glow:** the music's body, 300-3000 Hz loudness, smoothed;
  - **spark:** hat onsets above 5 kHz, fading in 0.06 s.
- **Playback:** `Sound.pulse()` reads the map at the playing song's position.
- **In `fx_enemies.lua`** (main.lua's before the 2026-12-05 split):
  - `fx.updateLight` turns the pulse into halo and glow strengths;
  - each kick steps the hue one seventh round the rainbow, washing across the screen by position;
  - `fx.drawAura` adds a beat-swelling bloom behind each glowing fish and each boss.
- **Reduced motion:** a gentle glow and one hue.
- **Verified:** in the harness, beat flashes land on the kicks (4 in 3 s of the intro's half-time kick at 140 BPM). A frame drawn on a kick is visibly brighter than the same frame between kicks.

## Boss layers (2026-12-02)

The user asked for epic boss music that builds on whichever combat song is playing, in its own way for each song. Each boss has a **layer** for each song: a loop exactly as long as the song's, written over that song's chords and sections. While a boss is in the water its layer streams on top of the song in step with it (vertical layering: the song never stops or restarts).

**In game (`sound.lua`):**
- The layer fades in through the boss's 2 s entrance and fades out over about 3 s once it falls.
- It plays during the fight's modes (playing, paused, rescue) and follows the song's mix, pitch (the rescue window's slow tape), depth low-pass and reverb, and ducking.
- It is kept on the song's sample position: `tell` both and re-seek if they drift more than 30 ms. A layer started with a seek then `play()` sometimes lands one mixer period (20 ms) behind, under that limit, so for its first 6 frames, while still faint, it is held to 5 ms. Measured in a silent harness: starts that land 882 samples behind are pulled back within 3 samples; through a fight, the rescue window and the loop's wrap it stays within 2 ms.
- `BOSS_LAYER` sets each boss's level against its song (Lantern Queen 1.1, Rift Gulper 1.15, Dread Squid 1.2). Every layer is built at the same loudness, so these are the mix.
- Keyed on the boss kind (`jelly`, `eel`, `squid`); the reworks (gulper, Dread Squid) keep those kinds.

**Each boss has its own sound and theme**, the same in every song, re-voiced to fit each song:

| Boss | Character | Instruments (LMMS) | Theme |
|---|---|---|---|
| Lantern Queen (jelly) | Regal, luminous, electric | AHH choir pads (Zyn), synth brass carrying the theme (Zyn Space SynthBrass), tubular bells (Mallets), bit-crushed spark arpeggios in dotted 8ths, three against the songs' 16ths, above the song's own arpeggio (TripleOscillator), a boom on the bar's root (Kicker), crash, electric zaps | "The Crown": the fifth leaps to the root and climbs in a long-short rhythm, then falls back; again over the next chords; then a Lydian raised 4th flashes, the fragments rise faster, and it lands on the root |
| Rift Gulper (eel) | Predatory, coiling, relentless | War toms (one tom sample pitched three ways: a tresillo groove, half time under the song's melody, a fill closing each 8 bars), a hard boom on the root on 1 and the lunge, fast strings coiling round the root in a 3+3+2 cell (Zyn Fast Attack), fat brass carrying the theme (Zyn), a growl doubling it in the peak (Monstro), a tape-stop "gulp" ending each 8 bars, crash | "The Coil": a chromatic zigzag round the root (a semitone up, back, a semitone down, back) in 3+3+2, then the lunge falls; the zigzag climbs to the third and fifth, coils tighter, and leaps up |
| Dread Squid (squid) | Ominous, ritual, closing in | Cathedral organ chords, with a pedal root where the song has no bass (Zyn), "Ohh" choir singing the theme (Zyn), brass doubling it an octave under, or holding the chord's third under the song's melody (Zyn), an "ink" ostinato in 8ths that leans a semitone up only over the home chord (Zyn Analogue Bass), timpani on the root and the fifth below with a roll into each phrase's last bar (Kicker), a woodblock clock ticking faster through each phrase (quarters, 8ths, 16ths), a gong at each phrase and section | "The Undertow": a sigh onto the fifth (an accented step above it, resolving down), then a slow stepwise fall; the sighs sink to the root and third, quicken, and the phrase sinks to the root |

**How each song gets its own version (second pass, 2026-12-02).** The user asked for music-theory research and another pass. The notes are written by these rules, measured against the first pass in `research/boss-music-theory.md` (local, not in the repo):
- **Against the song as it really plays.** Every note is fitted to the song's chord in that bar. The shipped loop is the second pass of the song's arrangement, so a 4-bar section over an 8-bar melody plays that melody's bars 5-8 (checked on the audio). Keys: Shallows in B minor, Neon in E minor, Lumen in D minor/F, Tidal in A minor, Frenzy in D minor turning to D major in the chorus and E major at the end.
- **Form.** Each theme is an 8-bar sentence: an idea, the idea again over the next chords, then a continuation that breaks it into shorter pieces and speeds up into a cadence. A 4-bar section plays bars 1, 2, 7 and 8. The peak opens with the idea at half speed.
- **Consonance.** Strong beats hold chord tones. Any dissonance passes by step, or is a sigh that resolves down by step within the beat.
- **Under the song's melody** the theme gives way to a countermelody: the theme's outline in long notes, one chord tone a bar, kept at least a major third below the melody, with short answers in its held notes. No parallel fifths or octaves with it; contrary motion is preferred.
- **Each section has an energy:**
  - calm (no beat): the theme's opening every other bar (the Queen's bells an octave up);
  - drive (beat, no melody): the theme in full;
  - lead (the song's melody sings): the countermelody;
  - breath (the song's melody alone over its pads): the theme rests;
  - peak: everything, the theme doubled an octave below.
- **Register.** Nothing pitched under C3 but the bar's root (booms, timpani, the organ's pedal), so the low end stays the song's. The pads move by the nearest notes, with no parallel fifths or octaves and no semitone between neighbouring voices, and stay at least a major third under the song's melody.
- **Measured against the first pass:**
  - strong-beat dissonances left hanging: from up to 39 a layer to none;
  - the share of the song's melody with a layer note within 3 semitones of it: from up to 47% to at most 6%;
  - distinct theme bars: from 4-8 to 15-24;
  - parallel fifths and octaves inside the pads: from up to 136 to at most 2;
  - untuned booms: none left.
- Section by section the layer follows the song's form: Neon's and Lumen's beatless breakdowns, Tidal's "breathe", and so on.

**Sources and building.** The LMMS projects in `audio/music/boss/` are the source of truth: open one in LMMS 1.2.2 to hear or change a layer. `<boss>.rack.mmp` is each boss's instrument rack with no notes, the starting point for a new song. To rebuild a layer:
1. Open its project and render 32 bars plus an 8 s tail to `audio/renders/boss/<song>_<boss>.wav` (24-bit WAV).
2. Run `runtime\love-11.5-win64\lovec.exe audio\tool stem audio\renders\boss\<song>_<boss>.wav <song>_<boss> <song> "<LMMS folder>\libsndfile-1.dll"`.

The `stem` command:
- cuts exactly the song's loop length (read from `assets/music/<song>.wav`);
- folds the tail back onto the start, which is what the loop's opening hears on every pass after the first;
- sets the loudness to −22 dBFS RMS above 100 Hz, peaks held under −1 dBFS;
- encodes Ogg Vorbis (quality 0.5, 0.8 to 1.5 MB a layer) with the libsndfile that ships with LMMS, since LÖVE has no encoder.

**LMMS gotchas:**
- Several Zyn presets sound an octave below the written note (Space SynthBrass, Fast Attack, Fat Brass, Cathedral Organ1, Brass Pad, Analogue Bass) and so does Monstro Growl: their tracks' base note is 57 instead of 69. Render a test note and check its pitch when adding a preset.
- The growl preset (Monstro Growl) ends in a hard limiter, so its track volume does nothing. Its level is the Amplifier at the end of its effect chain.
- A project loaded from a file can carry a global tempo automation point, which overrides the tempo you set and renders at the old tempo. The racks and song projects have it muted (Automation track > Tempo > Mute). Check that a render lasts 32 bars at the song's tempo plus the tail.
- The booms (Kicker) in the Lantern Queen's and Rift Gulper's racks have "End to note" on, so each boom's sweep lands on the written note; the Dread Squid's timpani already did. Without it every boom ends on the same pitch whatever the key.

**Verified (each layer):**
- frame count equal to its song's loop;
- low-band attacks aligned with the song's (0 lag);
- loop seam no bigger than the layer's own downbeats;
- every saved project matches its written score note for note.

`tests/test_assets.lua` checks every layer's length, format and LMMS source.

Known residual: in the Rift Gulper's Tidal and Frenzy layers the gulp sample is cut by its note-off at the loop's end (a 0.06 step), under the downbeat that follows.

**Not yet heard by ear:** the user's listening pass should judge the mix and the `BOSS_LAYER` levels. The rack track volumes were set for the first pass.

## Rebuilding

From the repo root (each song: export 64 cycles from Strudel as below, then cut and map it):

```
runtime\love-11.5-win64\lovec.exe audio\tool sfx
runtime\love-11.5-win64\lovec.exe audio\tool music audio\renders\shallows-x2.wav shallows 126
runtime\love-11.5-win64\lovec.exe audio\tool music audio\renders\frenzy-x2.wav frenzy 140
runtime\love-11.5-win64\lovec.exe audio\tool pulse frenzy
```

The `music` command keeps cycles 32-64 at the given tempo. A loop already built keeps its length (when within 64 samples of 32 cycles), because its boss layers were cut to it: Neon's and Lumen's are one sample short of the exact 32 cycles. A render can end a sample or two early (Strudel rounds its length); those last samples come from the crossfade's target alone.

`tests/test_assets.lua` checks:
- every effect the game plays has a recipe, a source file and a built WAV;
- every combat song has its `.strudel.js`, a WAV of exactly 32 cycles at the tempo in its `setcps`, and a pulse map as long as the loop.

### Exporting the music from Strudel

1. Open the song in https://strudel.cc: paste `shallows.strudel.js` into the editor.
2. Press Ctrl+Enter once so the code is evaluated, then Ctrl+. to stop.
3. Open the **export** tab and set:
   - File name: `shallows-x2`
   - Start cycle: 0
   - End cycle: 64
   - Sample rate: 44100
   - Multi Channel Orbits: off
4. Click **Export to WAV** and save the file as `audio/renders/shallows-x2.wav`. The folder is git-ignored; the render is about 21 MB.
5. Run the `music` command above.

**Why 64 cycles?** The song is 32 cycles long. The tool keeps cycles 32-64, the second pass, whose opening already carries the reverb and echo tails from the end of the first pass, exactly as when the game loops it. It then crossfades the last 60 ms with the audio just before cycle 32, so the end of the loop flows into its start.

**Verified for the current file (2026-12-05):**
- the seam jump (0.004) is smaller than a typical sample step (0.008)
- the peak is −1.9 dBFS with no clipping

When reloading the editor from a share link, force a full reload. A link that differs only after `#` does not reload the page, and the old code stays in the editor.

## Mix

Each effect's final peak (`level` in `audio/sfx.lua`) is the game's mix:

| Effect | Level (dBFS) | Notes |
|---|---|---|
| shoot | −21 | Fires every 0.26 s, so it is the quietest sound. Pitch varies ±6% per shot. |
| enemyshoot | −22 | Low "blub". |
| hit | −17 | |
| kill | −11 | Pitch varies ±10%. |
| dash | −13 | |
| bombready | −12 | |
| shieldbreak | −6 | |
| rescue | −8 | |
| wave | −8 | Steel-drum jingle. |
| gameover | −7 | Steel-drum jingle. |
| bomb | −3 | The loudest moment. |
| dive | −21 | A soft falling swoop as an enemy peels off. Pitch varies ±6%. |
| warp | −19 | Plated and Snipers materializing. |
| snipercharge | −13 | Rising tone, about as long as the 0.85 s aim telegraph. |
| snipershot | −13 | |
| pickup | −19 | A small glassy tink per scrap. Pitch varies ±8%. |
| shieldup | −9 | A shield cell restores a layer. |
| mothership | −15 | Deep rumble, looped while one crosses (recipe `loop`, seam crossfaded). |

In game (`sound.lua`):
- **Which song:** the title plays "Shallows"; every other mode plays the combat song chosen in the settings (COMBAT MUSIC), and they crossfade. Each run starts its song from the top. Changing the option previews the song, unmuffled, while the panel is open.
- **Volume:** 0.55 in combat, times each song's loudness-matching gain (above).
- **Muffled modes:** on the title, pause, draft (the upgrade picks) and game-over screens, the music is quieter and low-passed.
- **Rescue window:** its pitch drops to 0.78, like a slowing tape.
- **Depth (2026-11-29):** the deeper the run, the more any song sounds heard through water. Rendering Strudel variants would cover only Shallows (the one song with a `depth` setting), so this is done live.
  - The highs fall away: an OpenAL low-pass with highgain 1, 0.62 and 0.38 in the Shallows, Twilight and Abyss (Shallows' own `light` steps).
  - A reverb tail grows: wet 0, 0.2, 0.35 (decay 2.8 s).
  - It glides in over about 4 s at each molt, and stacks with the muffled modes.
  - Measured in the harness (the filter and effect on the playing source): wave 1 clean, wave 5 highgain 0.62 with reverb, wave 9 0.38 with reverb, the title muffled at 0.12 and dry.
  - Not yet heard by ear: the user's listening pass should judge it (`DEPTH_MIX` in `sound.lua`).

## Sources and licenses

All effect sources are by **Kenney** (www.kenney.nl), **CC0 1.0** (public domain; credit appreciated, not required). Each pack's `License.txt` is kept next to its files in `audio/src/kenney/<pack>/`. Only the files in use are stored.

| Pack (page) | Files used |
|---|---|
| [Interface Sounds](https://kenney.nl/assets/interface-sounds) | `drop_002`, `drop_003`, `bong_001`, `glass_006`, `maximize_006`, `maximize_008` |
| [Impact Sounds](https://kenney.nl/assets/impact-sounds) | `impactSoft_medium_000`, `impactSoft_medium_002`, `impactGlass_heavy_001`, `impactGlass_light_000` |
| [Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) | `forceField_002`, `thrusterFire_003`, `lowFrequency_explosion_000`, `explosionCrunch_004`, `laserSmall_004`, `spaceEngineLow_003` |
| [Digital Audio](https://kenney.nl/assets/digital-audio) | `phaseJump1`, `threeTone1`, `zapThreeToneDown`, `phaserDown2`, `phaserUp1` |
| [Music Jingles](https://kenney.nl/assets/music-jingles) | `jingles_STEEL01` (game over), `jingles_STEEL02` (wave clear) |

Downloaded 2026-11-27 through each page's download button ("Continue without donating").

**How these were chosen:** the picks were made without listening. Candidates were ranked by measured duration, attack, decay, brightness (energy above 2.5 kHz) and zero-crossing rate, favoring smooth, soft sounds. The two jingles were chosen by melodic direction: wave clear rises 8 semitones, game over falls 10. To swap a sound:
1. Copy the replacement from the pack into `audio/src/`.
2. Change its recipe.
3. Rebuild.

The music is original, written for this project. It uses no samples: every voice, the drums included, is Strudel's own synthesis (oscillators and noise). Until 2026-12-05 the drums were Strudel's TR-909 sample bank, from a library with no licence (research/music-sample-licences.md, local).
