# Reef Reaper audio

Music is composed in [Strudel](https://strudel.cc), and sound effects are processed from CC0 sources. Two (the level-up bell and the pounce growl) are synthesised by the tool itself. A small Lua tool turns both into game assets. It runs on the bundled LÖVE, with no other dependencies.

| What | Source of truth | Built asset |
|---|---|---|
| Combat music "Shallows" | `audio/music/shallows.strudel.js` | `assets/music/shallows.wav` (44.1 kHz stereo, 60.95 s seamless loop) |
| Sound effects | `audio/sfx.lua` recipes + `audio/src/` | `assets/sfx/*.wav` (44.1 kHz mono) |

## Aesthetic

The run descends from the sunlit shallows into the deep sea, so audio reads as heard through water:
- low-passed highs
- slightly lowered pitch
- soft attacks
- short, dark reverb tails

The music has a `depth` setting (0 shallows, 1 twilight, 2 abyss) that darkens its filters and deepens its reverb, so the same song can be rendered for each sector.

## Rebuilding

From the repo root:

```
runtime\love-11.5-win64\lovec.exe audio\tool sfx
runtime\love-11.5-win64\lovec.exe audio\tool music audio\renders\shallows-x2.wav
```

`tests/test_assets.lua` checks two things:
- every effect the game plays has a recipe, a source file and a built WAV
- the music file exists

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

In game (`main.lua`), the music plays at 0.55 volume during combat. On the title, pause and game-over screens it is quieter and low-passed. During the rescue window its pitch drops to 0.78, like a slowing tape.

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
