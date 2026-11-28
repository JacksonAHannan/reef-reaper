# Orbit Defender: roguelite rework plan

Task record for the multi-session rework. Update the checklists as work lands.

## Goal

Turn the fixed-grid shooter into a run-based game. Enemies fly in formation
(movement only; all designs are original), you draft upgrades after every wave,
and permanent power carries over between runs.

## Decisions (2026-11-27)

| Topic | Decision | Interpretation / notes |
|---|---|---|
| Run shape | 12 waves, plus a boss every 4 waves | Confirmed: bosses are extra encounters after waves 4, 8 and 12 (15 fights). A win unlocks endless mode. |
| Meta-progression | Substantial permanent power | The Workshop is a deep power track with rising costs. Unlocks (ships, upgrades in the draft pool) and Threat levels still add breadth and challenge. |
| Between waves | Free pick of 1 of 3 upgrade cards; scrap pays for rerolls | Scrap drops from kills and must be caught. |
| Movement | Freer, swooping formations | Enemies fly in on curved paths, hold a breathing formation, and peel off to dive. Confirmed: the player moves freely in 2D inside the lower part of the arena. |
| Repo | git, `runtime/` ignored | Baseline commit `527663c`. |
| Art | Pixel art, dispatched to an art agent | Sources live in `art/`, built outputs in `assets/`. See the Art track below. |

## Design direction (from design Q&A, 2026-11-27)

| Topic | Answer | What it implies |
|---|---|---|
| Core feel | **Power fantasy** | Builds are meant to clear the screen. Enemy count, HP and pressure scale up to match. Uncapped-feeling growth is the reward. |
| Threat | **Dives first; bosses bring patterns** | Regular waves kill by swooping and ramming plus a few aimed shots. Bosses are the bullet-pattern fights. |
| Getting hit | **One hit + shield layers** | No lives: shields are all your health. Lives-based upgrades get remapped: Hull Plating → +1 max shield layer, Revive → one emergency rescue, Evasive → longer invulnerability after a shield breaks. |
| First win | **25+ runs** | A long climb in which the Workshop is the main progression. Early deaths must still pay something. |
| Shield recovery | **Pickups and scrap only** | Shields never refill on their own. A new profile starts with 1 layer (assumed, not contested); upgrades and the Workshop raise the max. Scrap now has three competing jobs: rerolls, shields, banking toward Cores. |
| Swarm size | **Formations that swell** | About 30-40 enemies early, growing to about 80-120 by wave 12 through mid-wave reinforcement flights. |
| Controls | **Auto-fire; Dash + Bomb** | Guns always fire. Dash darts through danger. Bomb (charged by kills) wipes bullets and nearby enemies. Overcharge's heat now builds from auto-fire. |
| Failed-run payout | **Cores by progress + scrap** | Cores come from waves, bosses and kills; unspent scrap converts at a low rate. |
| Bomb save | **Rescue window** | On a fatal (unshielded) hit, time slows for about 0.3 s; pressing a charged Bomb in that window saves you. |
| Upgrade growth | **Evolve at max stacks** | Upgrades stack to about 5. Maxing one (sometimes with a partner) evolves it into a stronger form. Needs evolution icons and effects (new art). |
| Workshop | **Finite + prestige reset** | The Workshop maxes out, then can be reset for a permanent multiplier and climbed again. |
| Run length | **About 20 minutes** | Waves about 60-75 s, bosses about 2 min, quick drafts. Early deaths 3-8 min, so a 25-run climb is roughly 4-6 hours. |

## Run loop

```
Hangar ─► waves 1-4 ─► Boss ─► waves 5-8 ─► Boss ─► waves 9-12 ─► Boss ─► Win
            after each fight: catch scrap → draft 1 of 3 (R = reroll for scrap)
            death or win → Cores (persistent) → Hangar
```

## Systems

- **Enemies:**
  - Drone: flies in and dives occasionally.
  - Diver: dives often, with a wind-up.
  - Plated: 3 HP anchor that warps in and never dives.
  - Sniper: anchor that warps in and fires a telegraphed aimed shot.
  - Splitter: splits into 2 minis on death.
  - Mothership: crosses the top and drops a scrap jackpot.
  - Bosses: built from parts that can be destroyed, one per sector.
- **Player:**
  - free movement in the lower zone
  - dash (Shift, brief invulnerability)
  - combo multiplier (consecutive hits; resets on a miss or hit)
  - scrap pickups
- **Draft:**
  - 3 cards, picked with `1/2/3` or arrows + Enter; `R` rerolls for scrap; skipping gives scrap.
  - Rarities: common, rare, epic, keystone. Rarity is shown by a label and frame ornament, not color alone.
  - Starter upgrades: Rapid Fire, Heavy Rounds, Pierce, Twin Cannons, Spread, Velocity, Ricochet, Hull Plating, Deflector, Evasive, Thrusters, Magnet, Salvager, Escort Drone.
  - Keystones: Overcharge, Glass Cannon, Chain Reaction.
- **Stats:** always recalculated from ship base + permanent perks + run upgrades (`stats.lua`), never edited in place.
- **Meta:**
  - Cores earned per run.
  - Hangar sections:
    - Workshop: deep permanent power. Hull, Cannons, Reactor, Engines, Salvage Bay, Reroll Stock, Extra Card, Revive.
    - Armory: unlocks upgrades into the draft pool.
    - Ships: Interceptor, Lancer, Hornet, Bulwark.
    - Threat 1-10.
  - Records.
- **Saving:** `save.lua` on the presentation side (uses `love.filesystem`). `game.lua` stays free of LÖVE calls: it receives a plain profile table and reports a run summary. Saves are versioned and keep a backup copy.

## Phases

Each phase ends with the game playable.

### Phase 0: Foundations (game plays as before)
- [x] git repo + baseline commit
- [x] Seeded per-run randomness (`rng.lua`); the game logic no longer uses the global `math.random`
- [x] Player stats in a table built by `stats.lua`, replacing the fixed constants
- [x] Enemies carry `type` and `hp`; bullets carry `damage`; a non-lethal hit reports a `hit` event (`main.lua` ignores it for now)
- [x] Headless test runner (`Test.cmd`, i.e. `lovec.exe tests`): 21 tests, including a seeded replay check and a 3×90 s random-play run
- [x] Commit to `phase-0-foundations` (approved 2026-11-27)

### Phase 1: Upgrade loop
- [ ] `draft` mode after a wave clears, plus the card screen
- [ ] About 10 upgrades
- [ ] Scrap pickups and rerolls
- [ ] Plated enemy
- [ ] Run summary
- [ ] Sprite loader that reads `assets/sprites/manifest.lua` and draws at 3× with nearest filtering, falling back to today's shapes

### Phase 2: formation combat
- [ ] Path system: entry flights, breathing formation, dives and returns
- [ ] Player 2D movement in the lower zone
- [ ] Drone, Diver, Sniper, Mothership
- [ ] Dash and combo
- [ ] Three bosses
- [ ] Full run structure and win screen

### Phase 3: Meta-progression
- [ ] `save.lua`
- [ ] Cores
- [ ] Hangar: Workshop power track, Armory, ships
- [ ] Records

### Phase 4: Depth
- [ ] Keystones
- [ ] Threat levels
- [ ] Wave modifiers and elite-wave choice
- [ ] Splitter
- [ ] Milestones
- [ ] Autopilot bot that plays many runs to gather balance numbers

## Art track

- Assigned to a background art agent on 2026-11-27. It keeps its own checklist in `art/PROGRESS.md` and a style guide in `art/STYLE.md`, with sources in `art/RESEARCH.md`.
- Sprites are written as text grids with a palette in `art/src/*.lua`, and built to `assets/sprites/` by a Lua tool that runs on the bundled LÖVE. No new dependencies.
- The source format matches the Pixelorama bridge's `draw_pixels` input, so sprites can be loaded into Pixelorama for hand editing.
- [x] Pixelorama bridge extension installed, enabled and responding on 127.0.0.1:7651 (checked 2026-11-27)
- [x] Bridge tools loaded in Claude Code; tested draw, read-back, preview, frame timing and undo/redo (2026-11-27)
- [x] Art set done (2026-11-27): all three tiers, 42 entities. Rebuild with `runtime\love-11.5-win64\lovec.exe art\tool` (`--check`, `--no-previews`, `--pxo`, `--from-pxo=<entity>`).
  - Rebuilds produce byte-identical sheets (verified by hash).
  - Start with `art/previews/scene.png`, `lineup.png` and `lineup_tier2.png`.
- [x] `.pxo` projects in `art/pxo/` (42). The build writes them directly in Pixelorama's format instead of drawing them through the bridge.
  - The agent opened and re-saved 5 in Pixelorama.
  - The main session spot-checked `diver.pxo`: timings, tags and pixels match the manifest.
  - `--from-pxo=<entity>` brings hand edits back into `art/src/`.
- [x] **Enemy theme approved (2026-11-27):** "reef creatures" seen from above (jelly, ray-dart, shell, urchin, whale), replacing the old blocky 8×8 grids.
- [ ] Polish noted by the art agent (sent back to the agent 2026-11-27):
  - Mothership cargo pods read as spots.
  - Lancer and Hornet dash trails look comb-like.
  - Tidemother's tendrils read like legs.
- [ ] Engine work for Phase 1 integration:
  - mirror the right-bank frames
  - a separate flame layer
  - 4 drawn headings turned in 90° steps for 16 directions
  - per-part boss hitboxes from the manifest
  - an optional pixel-font swap (capitals only; snippet in `art/STYLE.md`)
- [x] Art committed on branch `art-set`, which branches from `phase-0-foundations`. The chain is main → phase-0-foundations → art-set → (Phase 1).
- [ ] Round trip: edits made in Pixelorama are read back into `art/src/` with `read_pixels` or `export_nestar_asset`, then rebuilt

## Testing

- `Test.cmd` (or `runtime\love-11.5-win64\lovec.exe tests`) runs the headless tests and exits non-zero if any fail.
- Feel and balance still need a human playtest after each phase.

## Next step

Phase 0 is committed on `phase-0-foundations` and the art on `art-set` (`ceffa06`). The session stopped at a usage limit on 2026-11-27. Next:
1. **Art polish** (Mothership pods, Lancer/Hornet dash trails, Tidemother silhouette): the agent was stopped partway. Check `git status` and `git diff` against `ceffa06` for partial edits, then resume the agent or revert, rebuild with `--check`, and regenerate only the affected `.pxo` files.
2. **More design questions:**
   - Bomb: auto-trigger on a lethal hit, or manual only?
   - Upgrade ceiling: caps, diminishing returns, or evolutions at max stacks?
   - Workshop: finite or infinite?
   - Target run length.
   - Where shield cells come from, and their scrap price.
   - What combo/score rewards.
   - Endless mode and Threat levels.
3. Re-sequence the phases around the design direction above (shields replace lives, plus auto-fire, dash and bomb), then start Phase 1.
