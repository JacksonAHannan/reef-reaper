# Ocean Roguelike (working title): roguelite rework plan

Task record for the multi-session rework. Update the checklists as work lands.

## Goal

Turn the fixed-grid shooter into a run-based **fragile power fantasy**:
- Reef-creature swarms fly in formation and swoop in curved dives (all designs are original).
- You draft upgrades that stack and evolve until your ship clears the screen, yet one unshielded hit ends the run.
- Permanent Workshop power carries the long climb to a first win.

## Decisions (2026-11-27)

| Topic | Decision | Notes |
|---|---|---|
| Run shape | 12 waves, plus a boss after waves 4, 8 and 12 | 15 fights, about 20 minutes for a full run. |
| Meta-progression | Substantial permanent power | A finite Workshop with prestige resets; Threat levels for challenge. |
| Between waves | Free pick of 1 of 3 cards; scrap pays for rerolls | The same screen sells shield layers. |
| Movement | Formation-flying enemies that swoop in curved dives; free 2D player movement in the lower part of the arena | |
| Enemy theme | "Reef creatures" seen from above | Approved after the art pass. |
| Setting | **Ocean descent** (2026-11-27) | Runs start in the sunlit shallows and dive deeper each sector: Shallows (waves 1-4, Bloom Matriarch), Twilight (5-8, Shellwarden), Abyss (9-12, Tidemother). Reef creatures fill the shallows; deeper sectors get deep-sea creatures (new art). |
| Name | **"Ocean Roguelike"** (working title, 2026-11-28) | Window title, title screen, code headers and save identity (`ocean-roguelike`) renamed. Folder and art file names (for example `orbit-defender.gpl`) are unchanged. |
| Player | **A creature, not a ship** (2026-11-28) | An original abyssal bio-weapon creature. The user gave a reference creature, used as an archetype only: no likeness. Same sprite contract (entity names, frame, pivot, hitbox, animations). The shot becomes a bio glob. |
| Mutations | **Ships and upgrades change the creature's look** (2026-11-28) | Each ship is a distinct creature form. Upgrades grow visible mutations at named sockets (maw, core, spines, gills, fins, tail; `_l`/`_r` mirrored), with three stages: 1-2 stacks, 3-4 stacks, evolved at 5. Sprites are `mut_<upgrade>` with `meta.sockets`, `meta.layer` and `meta.upgrade`; the engine draws them in Phase 3. |
| Backgrounds | **Depth backgrounds** (2026-11-28) | Banded water on the 320x240 art grid in palette colors, light rays in the shallows, and marine snow that glows in the abyss. Blends between sectors. |
| Repo | git, `runtime/` ignored | Branch chain: main → `phase-0-foundations` → `art-set` → phase work. |

## Design direction (design Q&A, 2026-11-27)

| Topic | Answer | What it implies |
|---|---|---|
| Core feel | **Power fantasy** | Builds are meant to clear the screen. Enemy count, HP and pressure scale up to match. |
| Threat | **Dives first; bosses bring patterns** | Regular waves kill by swooping and ramming plus a few aimed shots. Bosses are the bullet-pattern fights. |
| Getting hit | **One hit + shield layers** | No lives. A hit removes a shield layer; with no layers left, it is fatal. A new profile starts with 1 layer. |
| Shield recovery | **Pickups and scrap only** | Layers never refill on their own. |
| Shield source | **Shop + rare drops** | The draft screen sells a layer for scrap, at a price that rises per purchase in a run. Motherships and bosses drop a shield cell you must catch. |
| Swarm size | **Formations that swell** | About 30-40 enemies early, growing to about 80-120 by wave 12 through mid-wave reinforcement flights. |
| Controls | **Auto-fire; Dash + Bomb** | Guns always fire. Dash darts through danger. The Bomb, charged by kills, wipes bullets and nearby enemies. |
| Bomb save | **Rescue window** | A fatal hit slows time for about 0.3 s; pressing a charged Bomb in that window saves you. |
| Combo | **Pays scrap + Bomb charge** | Consecutive hits multiply scrap drops and charge the Bomb faster. Score is kept for records only. |
| Upgrade growth | **Evolve at max stacks** | Upgrades stack to about 5. Maxing one (sometimes with a partner) evolves it. |
| Ships | **Own weapon + exclusive upgrades** | Each ship has a starting gun and 3-4 upgrades/evolutions only it can draft. |
| Failed-run payout | **Cores by progress + scrap** | Cores come from waves, bosses and kills; unspent scrap converts at a low rate. |
| First win | **25+ runs** | The Workshop is the main progression. |
| Workshop | **Finite + prestige reset** | It maxes out, then can be reset for a permanent multiplier. |
| Long term | **Prestige + Threat; endless later** | Endless mode comes after launch. |
| Run length | **About 20 minutes** | Waves about 60-75 s, bosses about 2 min. Early deaths take 3-8 min, so a 25-run climb is roughly 4-6 hours. |

**Scrap has three competing jobs:** rerolls, shield layers, and banking toward Cores. Balancing that tension is the heart of the economy.

## Run loop

```
Hangar ─► waves 1-4 ─► Boss ─► waves 5-8 ─► Boss ─► waves 9-12 ─► Boss ─► Win
            after each fight: catch scrap → draft 1 of 3 (R = reroll) + buy shield layers
            death or win → Cores (progress + leftover scrap) → Hangar
```

## Systems

- **Enemies:**
  - Drone: flies in and dives occasionally.
  - Diver: dives often, with a wind-up.
  - Plated: 3 HP anchor that warps in and never dives.
  - Sniper: anchor that warps in and fires a telegraphed aimed shot.
  - Splitter: splits into 2 minis on death.
  - Mothership: crosses the top and drops a scrap jackpot and sometimes a shield cell.
  - Bosses (Bloom Matriarch, Shellwarden, Tidemother): built from parts that can be destroyed; they bring bullet patterns.
- **Player:**
  - free 2D movement in the lower zone, auto-fire
  - shield layers instead of lives
  - Dash (Shift; brief invulnerability and a cooldown)
  - Bomb (charged by kills, plus the rescue window)
  - scrap pickups that must be caught
  - combo feeding scrap and Bomb charge
- **Draft and shop:**
  - 3 cards; `R` rerolls for scrap; skipping gives scrap. Shield layers are for sale at a rising price.
  - Rarities: common, rare, epic, keystone, shown by label and frame ornament, not color alone.
  - Upgrades stack to about 5 and evolve.
  - Starter upgrades: Rapid Fire, Heavy Rounds, Pierce, Twin Cannons, Spread, Velocity, Ricochet, Hull Plating (+1 max shield), Deflector, Evasive (longer invulnerability after a shield break), Thrusters, Magnet, Salvager, Escort Drone.
  - Keystones: Overcharge (heat builds from auto-fire), Glass Cannon, Chain Reaction.
- **Stats:** always recalculated from ship base + Workshop + run upgrades (`stats.lua`), never edited in place.
- **Meta:**
  - Cores.
  - Workshop: finite power track (Hull, Cannons, Reactor, Engines, Salvage Bay, Reroll Stock, Extra Card, Revive), plus a prestige reset for a permanent multiplier.
  - Ships: own weapon plus exclusive upgrades.
  - Armory: unlocks upgrades into the draft pool.
  - Threat 1-10.
  - Records.
- **Saving:** `save.lua` on the presentation side (uses `love.filesystem`). `game.lua` stays free of LÖVE calls: it takes a plain profile table and reports a run summary. Saves are versioned and keep a backup copy.

## Phases

Each phase ends with the game playable.

The order changed after the design Q&A. Movement, health and controls all changed, so the flight and survival feel comes first; building the draft on the old controls would mean doing it twice.

### Phase 0: Foundations (done)
- [x] git repo + baseline commit `527663c`
- [x] Seeded per-run randomness (`rng.lua`)
- [x] Player stats derived by `stats.lua`
- [x] Enemy `type`/`hp`, bullet `damage`, `hit` event
- [x] Headless test runner (`Test.cmd`): 21 tests
- [x] Committed `05eaa3f` on `phase-0-foundations`

### Phase 1: Flight and survival feel (branch `phase-1-flight`)
- [x] Sprite loader (`sprites.lua`):
  - reads the manifest and draws at 3× with nearest filtering
  - places each sprite by its hitbox center
  - flame layer under the bank and dash frames, mirrored for right
  - falls back to shapes if the art can't load
- [x] Interceptor (idle, bank, dash smear, shield bubble) and Drone sprites on today's fleet. Sprite effects: muzzle flash, hit spark, explosions, shield break.
- [x] Free 2D movement in the lower zone (y 400-656), normalized diagonals, auto-fire
- [x] Shield layers replace lives:
  - Start at 1 layer.
  - A break clears enemy shots within 180 px and gives 1.3 s of invulnerability.
  - Ramming kills the enemy and costs a layer.
  - A hit with no layers is fatal.
- [x] Dash: Shift, 130 px in 0.12 s, untouchable during it, 0.9 s cooldown
- [x] Bomb: Space, charged by 30 kills, clears all enemy shots and hits enemies within 260 px for 6 damage
- [x] Rescue window: 0.35 s after a fatal hit while charged. The simulation holds still and the renderer slows effects to sell it.
- [x] HUD: shield slots, Bomb meter ("BOMB READY"), Dash icon. Controls text updated. Space no longer restarts from game over.
- [x] Synthesized sounds: dash, bomb, bomb ready, rescue
- [x] Controller support (`controls.lua`, joystick module enabled in `conf.lua`):
  - Move: left stick (analog, radial deadzone 0.25) or D-pad.
  - Dash: A/Cross, RB/R1, RT/R2. Bomb: B/Circle, LB/L1, LT/L2. Pause: Start/Options or Back/Share.
  - Start: Start/Options or A/Cross. Restart: Start/Options only.
  - Prompts follow the last device used, with PlayStation names for PS pads. A pad already connected at launch sets them.
  - Checked with 6 headless tests and a fake-gamepad harness run against the real `main.lua` (17 checks).
  - Rumble not added yet.
- [x] Tests: 40 headless (dash, Bomb, rescue, ramming, zone limits, assets). A forced-state render check covered title, shield break, rescue, bomb, wave clear, pause and game over.
- [x] Fixed: the art tool wrote `break` as a bare key, so `manifest.lua` didn't load. Keys are now escaped, and the build fails if the generated manifest doesn't load.
- [ ] **Playtest:** done when flying, dodging and bombing feel good against today's fleet. Tuning numbers are in `stats.lua` and at the top of `game.lua`.
- [ ] Noted, not changed: on a 150%-scaled display the 960×720 window opens at 1440×1080, so the footer hides behind the taskbar and sprites scale by a non-integer 1.5× factor. Options: a smaller default window or a fit-to-screen start.

### Phase 2: the formation swarm (branch `phase-2-swarm`)
- [x] Flight (`flight.lua`): constant-speed, turn-limited steering through waypoints gives smooth arcs.
  - Entry paths "sweep" and "drop", mirrored per side.
  - Enemies home onto their slots.
  - The formation sways (28 px) and breathes (±6%).
- [x] Waves as data (`waves.lua`): letter grids (D/V/P/S) plus a budget and pacing per wave, defined for waves 1-12 and extrapolated beyond.
  - Budgets: 30 → 120.
  - Reinforcement flights refill empty slots, so waves swell.
- [x] Enemies:
  - Drone: dives sometimes.
  - Diver: wind-up, fast homing dives, one aimed shot.
  - Plated: 3 HP, warps in, fires straight down.
  - Sniper: warps in; a 0.85 s telegraph locks the aim, then a fast bolt.
  - Mothership: crosses from wave 3, 4 HP, scrap jackpot, 40% shield cell.
  - Dives exit the bottom and return from the top. The last few enemies of a wave get aggressive.
- [x] Scrap and shield-cell pickups sink like debris and are caught by flying through them (pickup radius stat). The ship can still collect between waves. A spare cell at full shields gives 5 scrap.
- [x] Kill chains: each kill within 1.6 s extends the chain. Multipliers: ×1.5 at 5 kills, ×2 at 15, ×3 at 30, applied to score, scrap and Bomb charge. Losing a shield ends the chain. Diving kills score double.
  - Changed from the plan's "consecutive hits, reset on a miss": with auto-fire, misses are constant, so that rule would never pay out.
- [x] The marching fleet and its invasion line are gone; pressure comes from dives and shots.
- [x] Presentation:
  - Heading frames turned in quarter steps for 16 directions (`Sprites.heading`).
  - Warp-in, Diver wind-up, Plated damage states, Sniper charge and recoil.
  - Telegraph line, rotating bolts, a mirrored Mothership, spinning scrap.
  - HUD scrap counter and combo readout.
- [x] 7 new sound effects (dive, warp, sniper charge and shot, pickup, shield up) plus a looping Mothership rumble.
- [x] Tests: 70 headless tests, plus a render check of entry, formation, dive, warp, telegraph, bolt, Mothership and jackpot.
- [x] Depth backgrounds replace the starfield.
  - Drawn into a 320x240 canvas and scaled 3x: rippling palette-color bands, faint light rays in the shallows, marine snow that glows in the abyss.
  - `Waves.sector` maps waves 1-4, 5-8 and 9+ to Shallows, Twilight and Abyss; the water glides between depths over about 3 s.
  - Verified by render at all three depths and mid-blend.
- [x] Renamed to "Ocean Roguelike" (working title).
- [x] **Playtest (2026-11-28):** the user approved it ("really, really good"); no tuning requested. Committed as `d67dffc`.
- [ ] Shield cells use the HUD shield icon as placeholder art (art backlog).
- [ ] Bosses arrive in Phase 4; until then wave 4 leads straight into wave 5.

### Phase 3: Run loop
- [ ] Draft screen (1 of 3, rarities, reroll, skip) with the shield shop
- [ ] About 10 starter upgrades that stack to 5; the first 2-3 evolutions
- [ ] 12-wave structure, run summary and win screen

### Phase 4: Bosses
- [ ] Part-based boss framework: parts, hitboxes, destroyed-part stubs
- [ ] Bloom Matriarch, Shellwarden and Tidemother, each with tells and bullet patterns
- [ ] The full 15-fight run

### Phase 5: Meta-progression
- [ ] `save.lua`
- [ ] Cores payout (progress + scrap conversion)
- [ ] Workshop (finite) + prestige reset
- [ ] Ships with their own weapons and exclusive upgrades
- [ ] Armory unlocks; records

### Phase 6: Depth and balance
- [ ] Keystones; the remaining evolutions
- [ ] Threat 1-10
- [ ] Wave modifiers and elite-wave choice
- [ ] Splitter
- [ ] Milestones
- [ ] Autopilot bot for balance numbers. Targets: first win after 25+ runs, about 20-minute full runs.

### After launch
- [ ] Endless mode

## Art track

- **Pipeline:**
  - Text-grid sources in `art/src/*.lua` are the master copy.
  - Build: `runtime\love-11.5-win64\lovec.exe art\tool` (`--check`, `--no-previews`, `--pxo`, `--pxo-only=<names>`, `--from-pxo=<entity>`). Rebuilds are byte-identical.
  - Style rules: `art/STYLE.md`. Sources: `art/RESEARCH.md`. Checklist: `art/PROGRESS.md`.
- **Pixelorama:**
  - Bridge verified on 2026-11-27.
  - `.pxo` projects for all 42 entities are in `art/pxo/`. `--from-pxo` brings hand edits back into the sources and rejects off-palette pixels.
- [x] Art set done: 42 entities across three tiers (`ceffa06`)
- [x] Polish done: Mothership pods, Lancer/Hornet dash streaks, Tidemother as a manta-like ray (`90ef4ff`). The Tidemother's part hitboxes changed in the manifest.
- [ ] Engine notes for Phase 1:
  - mirror the right-bank frames
  - a separate flame layer
  - 4 headings turned in 90° steps
  - per-part boss hitboxes
  - optional pixel font
  - Tidemother's tendril turrets now sit behind the body, so their shots start at the back
- [ ] Art backlog from the design Q&A (request it phase by phase):
  - shield HUD, shield-cell pickup, shield-break effect
  - Bomb blast, charge meter, rescue-window effect
  - evolution icons and effects
  - ship-exclusive upgrade icons (4 ships × 3-4)
  - shop elements
  - prestige emblem
- [x] **Creature player (2026-11-28):** the Interceptor is now the **Spitfin**.
  - An original abyssal larva grown into an acid cannon: gland maw with a glowing bead, violet eyes, a translucent body with a glowing core inside the 5x8 hitbox, membrane fins, and a bioluminescent tail-siphon pulse as the "flame".
  - The shot is an acid glob.
  - Same contract (frames, pivot, hitbox, animations), so no code changed.
  - Verified in game at all three depths, banking and dashing.
- [x] Other ships as distinct species (entity names unchanged): Lancer = Harpoon Eel, Hornet = Glass Medusa, Bulwark = Deepshell (armored isopod). The Escort Drone is the Lumen Remora. Icons that show the player are updated.
- [x] **Mutation art:**
  - Sockets: `meta.sockets` on all four ships (maw, crest, core, spine/gill/fin `_l`/`_r`, tail; per animation frame).
  - 17 `mut_<upgrade>` sprites (`meta.sockets`, `meta.layer`, `meta.upgrade`) at stage 1, plus stages 2-3 for pierce, spread and hull_plating.
  - The build validates sockets; preview in `art/previews/mutations.png`.
- [ ] Stages 2-3 for the other 14 mutations.
- [ ] Engine side (Phase 3): draw active mutations at sockets (under/over the body), mirroring `_l` to `_r` and the pivot x as `w-1-px`.
- [ ] Review note: some stage-1 mutations are very subtle at game scale (rapid_fire, velocity, salvager, escort_drone); revisit once they appear in play.
- [ ] Pixelorama: the older "interceptor" and "hornet" tabs hold the previous designs. Close them without saving.
- [ ] Minor: the `.pxo` writer stores files uncompressed (Tidemother is 1.4 MB versus 61 KB when Pixelorama saves it). Compress it with `love.data.compress("deflate")` to keep history small.

## Audio track

Pipeline and sources: `audio/AUDIO.md`.

- [x] Combat music "Shallows" composed in Strudel (`audio/music/shallows.strudel.js`):
  - Upbeat, dreamy, techno-underwater: 126 BPM, Bm9-Gmaj9-Dmaj9-A6/9.
  - Layers: TR-909 drums, rolling bass, breathing pad, bubbly arpeggio, hook, bubble blips, sonar ping.
  - A `depth` setting for darker sector variants.
- [x] Exported from strudel.cc (64 cycles) and cut into a seamless 61 s loop. Peak −1.6 dBFS; seam verified.
- [x] 11 sound effects from CC0 Kenney packs, processed for an underwater feel (low-pass, pitch, short dark reverb). They replace the synthesized blips, which stay as fallbacks.
- [x] In game:
  - Several copies per frequent sound, with random pitch variation.
  - New sounds for enemy shots and non-lethal hits.
  - Music follows the game mode: muffled on title, pause and game over; pitch dips in the rescue window. Every run restarts the song.
- [x] Checked in the real runtime: audio effects supported, low-pass accepted, music plus overlapping effects playing.
- [ ] **User listening pass:** the effects were picked by measurement, not by ear. Swap any that miss.
- [ ] Twilight and Abyss renders of the song (depth 1 and 2), crossfaded at sector changes (needs Phase 2's sectors)
- [ ] Note: `assets/music/shallows.wav` is 10.75 MB uncompressed. WAV loops seamlessly and needs no encoder; compressed OGG would need a new tool.

## Testing

- `Test.cmd` (or `runtime\love-11.5-win64\lovec.exe tests`) runs the headless tests and exits non-zero if any fail.
- Feel and balance still need a human playtest after each phase.

## Next step

Phase 2 is playtested and committed on `phase-2-swarm` (`d67dffc`). The ocean-descent questions are settled: the name (Ocean Roguelike, working title), the craft (Spitfin creature), and backgrounds per depth. Next:
1. Optional: a shareable build if the user wants one (Windows zip with a fused exe, a `.love` file, or a web build).
2. Phase 3 (run loop: draft, shop, evolutions, mutations drawn at sockets).
