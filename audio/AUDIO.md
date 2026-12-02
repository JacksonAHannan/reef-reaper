# Reef Reaper audio

All music is composed in [Strudel](https://strudel.cc). Sound effects are processed from CC0 sources; a few (the level-up bell, the pounce growl, the boss's fall) have synthesised layers. Since 2026-12-01 the tool also synthesises sweeps (whines, rises, glints), electricity (crackle, sizzle, discharge), body thumps and noise (rumbles, whooshes), for the first batch from `research/sound-design.md` (local): a tell for each attack, the jellyfish's charge, overcharge, zap and looped crackle, and the parry and close-dodge stingers. Recipe fields: the top of `audio/sfx.lua` and the synth notes in `audio/tool/main.lua`. None of the new ones has had a listening pass yet. A small Lua tool turns all of it into game assets. It runs on the bundled LÖVE, with no other dependencies.

| What | Source of truth | Built asset |
|---|---|---|
| Title music, and a combat option: "Shallows" | `audio/music/shallows.strudel.js` | `assets/music/shallows.wav` (126 BPM, 60.95 s) |
| Combat: "Feeding Frenzy" | `audio/music/frenzy.strudel.js` | `assets/music/frenzy.wav` (140 BPM, 54.86 s) |
| Combat: "Neon Abyss" | `audio/music/neon.strudel.js` | `assets/music/neon.wav` (138 BPM, 55.65 s) |
| Combat: "Lumen Drift" | `audio/music/lumen.strudel.js` | `assets/music/lumen.wav` (172 BPM, 44.65 s) |
| Combat: "Tidal Rave" | `audio/music/tidal.strudel.js` | `assets/music/tidal.wav` (140 BPM, 54.86 s) |
| Light-sync maps | each song's WAV, via `audio\tool pulse` | `assets/music/<id>.pulse.lua` |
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
- TR-909 drums;
- filtered saw basses and pads;
- triangle bells and arpeggios through echo;
- warm low-passed leads with vibrato;
- Shallows' bubble blips and sonar pings.

| Song | Style | Shape (32 bars) |
|---|---|---|
| Feeding Frenzy | Triumphant synth anthem, D minor | fanfare intro 4, verse 8, chorus 8 (resolves to D major), half-time bridge 4 (bass climbing G-A-Bb-B), chorus a whole step up 8 |
| Neon Abyss | Darksynth, E minor | kick-and-bass intro 4, gated stabs and arpeggio 8, the lead 8, beatless "deep" 4, everything with the lead an octave up 8 |
| Lumen Drift | Liquid drum & bass, D minor / F major | beatless glow 4, breakbeat drop 8, the floating lead 8, still 4, drop with shimmer 8 |
| Tidal Rave | Euphoric trance, A minor | kick and offbeat bass 4, pumping chords build 8, breakdown 4, drop 8, peak with a doubled lead 8 |
| Shallows | The original dreamy techno, B minor | groove 8, full 8, hook 8, bridge 8 |

- **Feeding Frenzy keeps the 8-bit theme's composition.** `frenzy.strudel.js` was generated from its note data (the harmony lines and the transposed chorus come out exact). The file is the source of truth; edit it directly.
- **In-game loudness is matched:** each song's gain in `sound.lua` brings its loudness (RMS above 100 Hz) to Shallows' −18.5 dBFS:
  - Frenzy −18.9 dBFS, gain 1.05;
  - Neon −19.6, gain 1.14;
  - Lumen −20.6, gain 1.27;
  - Tidal −19.9, gain 1.17.
- **Loop checks:** no clipping, peaks −1.6 to −3.5 dBFS, and every seam jump smaller than a typical sample step.

### Light sync

The enemies' and bosses' bioluminescence follows whatever song is playing (the user's idea, 2026-11-29).

- **The map:** `audio\tool pulse <id>` analyses a loop into `<id>.pulse.lua`. It holds 60 frames a second, with a base-36 digit per frame for each channel:
  - **beat:** kick onsets below 150 Hz, a flash fading in 0.12 s;
  - **glow:** the music's body, 300-3000 Hz loudness, smoothed;
  - **spark:** hat onsets above 5 kHz, fading in 0.06 s.
- **Playback:** `Sound.pulse()` reads the map at the playing song's position.
- **In `main.lua`:**
  - `fx.updateLight` turns the pulse into halo and glow strengths;
  - each kick steps the hue one seventh round the rainbow, washing across the screen by position;
  - `fx.drawAura` adds a beat-swelling bloom behind each glowing fish and each boss.
- **Reduced motion:** a gentle glow and one hue.
- **Verified:** in the harness, beat flashes land on the kicks (4 in 3 s of the intro's half-time kick at 140 BPM). A frame drawn on a kick is visibly brighter than the same frame between kicks.

## Rebuilding

From the repo root (each song: export 64 cycles from Strudel as below, then cut and map it):

```
runtime\love-11.5-win64\lovec.exe audio\tool sfx
runtime\love-11.5-win64\lovec.exe audio\tool music audio\renders\shallows-x2.wav shallows 126
runtime\love-11.5-win64\lovec.exe audio\tool music audio\renders\frenzy-x2.wav frenzy 140
runtime\love-11.5-win64\lovec.exe audio\tool pulse frenzy
```

The `music` command keeps cycles 32-64 at the given tempo. A render can end a sample or two early (Strudel rounds its length), which the cutter allows.

`tests/test_assets.lua` checks:
- every effect the game plays has a recipe, a source file and a built WAV;
- every combat song has its `.strudel.js`, a WAV of exactly 32 cycles at the tempo in its `setcps`, and a pulse map as long as the loop.

### Exporting the music from Strudel

1. Open the song in https://strudel.cc: paste `shallows.strudel.js` into the editor.
2. Press Ctrl+Enter once so every sample loads, then Ctrl+. to stop.
3. Open the **export** tab and set:
   - File name: `shallows-x2`
   - Start cycle: 0
   - End cycle: 64
   - Sample rate: 44100
   - Multi Channel Orbits: off
4. Click **Export to WAV** and save the file as `audio/renders/shallows-x2.wav`. The folder is git-ignored; the render is about 21 MB.
5. Run the `music` command above.

**Why 64 cycles?** The song is 32 cycles long. The tool keeps cycles 32-64, the second pass, whose opening already carries the reverb and echo tails from the end of the first pass, exactly as when the game loops it. It then crossfades the last 60 ms with the audio just before cycle 32, so the end of the loop flows into its start.

**Verified for the current file:**
- the seam jump (0.006) is smaller than a typical sample step (0.007)
- the peak is −1.6 dBFS with no clipping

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

The music is original, written for this project. The drum samples are Strudel's built-in TR-909 bank.
