# Reef Reaper: handover (2026-12-05)

This is the state at the end of the 2026-12-05 session, for whoever picks the work up next. PLAN.md is still the task record: its "The road to 1.0" entry has the owner's decisions, and every feature has a dated entry. This file is the shortcut into it.

## Where things stand

- **Repo:** branch `phase-3b-predator` at `b7d4028`. There are 145 local commits since `04855bd`, and none are pushed. Pushes and releases wait for the owner's go-ahead.
- **Tests:** 1179 pass at HEAD.
- **Screen walk:**
  - clean on `8fb2288` and `e1dd56a`, the Tiger and poison reworks;
  - **not run** on `100e4f1`, `ab5e39d` or `b7d4028` (stopped at the owner's request). Run one first.
- **Agents:** none running. Pixelorama is still open as PID 78024, started by an art agent.
- **Working tree:** clean, apart from untracked files that must never be committed: `art/pxo/Claude MCP connection test.pxo`, `art/pxo/Orbit Defender bridge test.pxo`, `art/pxo/*.from-pxo.lua`, and `.claude/`.

## The owner's road to 1.0 (their order)

1. **Pacing and balance measurement tools: done.** pacelog.lua records each wave; PaceReport.cmd writes `research/playtest-report.md`.
2. **Expected features: done.**
   - Settings in tabs, game speed, erasing progress.
   - Credits ("Ulysses Bloom") and the studio splash ("Ulysses Bloom Studios").
   - Full key and pad remapping.
   - Colour-blind family colours.
   - A RECORDS tab in the Collection.
   - Mid-run saves (`runsave.lua`).
   - F1 cheats gated off in release builds (`build.lua`).
3. **Audio: done by the sound agent.** Still waiting on the owner:
   - a listening pass on the 16 new effects and the synthesised drums;
   - a call on the boss layers' LMMS samples (`research/music-sample-licences.md`, local).
4. **Content.**
   - **Built:**
     - biomes, step A (each depth its own themes and a banner);
     - the Whale Fall, Sardine Run, Cold Seep and Ghost Net events.
   - **Buffed:** themed waves are now as big as plain ones (`Waves.PARITY`), and the Conga is buffed.
   - **Other ideas:** `research/event-brainstorm.md` (local).
5. **Release package.**
   - The exe icon is chosen: the neon R, art job 34.
   - Steam's store and library asset sizes are recorded, checked against Valve's pages: `research/steam-store-assets.md` (local).
   - No full builds until the owner calls the release.
   - The owner's decisions: Steam plus Epic; mid-run saves; no F1 in release; full remapping; the credits name "Ulysses Bloom", the studio "Ulysses Bloom Studios"; a pixel-art Joyce logo, already drawn (art job 32).

## Done this session (non-art commits, oldest first)

| Commit | What |
|---|---|
| 6ae82a3 | RECORDS in the Collection; runs saved at every wave and boss fight |
| e141813 | Biomes; the Whale Fall; the seabed things drawn above the control bar (`fx.floorY`) |
| cda759b | Saves keep a table used as a key. About 1 checkpoint in 6 had silently failed; a bot sweep showed 39 of 246 failing before, none after |
| ea683e5 | Level warning lines draw a dash as one rectangle. The worst frames' draws halve; no frame-time regression since 12-04 |
| 6a46357 | Themed waves as big as plain ones (the owner: "Conga comes in slow and easy to kill with few enemies") |
| a5f6fcd | The Sardine Run, Cold Seep and Ghost Net |
| 133622e | Art job 35: the creature's own spawn, lit for the dark depths |
| 8fb2288, 100e4f1 | The Tiger: grace 0.05 s, one charge, refunds halved, bite at the Spitfin's glob damage (2.4x, gorge x3, 25% execute kept), bite reach capped at 2x base, plain bite width capped at 120°, no dead picks at the caps, gorge echoes twice from Thrashing Jaw II, refund figures on the cards |
| e1dd56a, ab5e39d | Poison: Venomous only for the Glass Medusa. Each common VENOM card gives other creatures +10% chance a hit poisons; it gives the Medusa +10% poison damage instead |
| b7d4028 | Card pictures looked up on every drawn `card_hd` sheet (was a fixed 30) |

The art agents also landed 11 card pictures: job 5, sheets 29 and 30.

## Waiting on the owner

- **A playtest of:** the buffed themed waves, the Whale Fall, the Sardine Run, Cold Seep, Ghost Net, the Tiger rework and the poison rework.
- **The listening pass** and **the LMMS samples call**, both above.
- **The go-ahead** to push and release.
- **Whether to delete the gameplay agent's worktree** at `.claude/worktrees/agent-a9cc83cb209189b55` (branch `worktree-agent-a9cc83cb209189b55`). Its commits are already on the branch as cherry-picks. Its git-ignored `lab/out/` holds the measurement scripts `measure_tiger`, `measure_poison` and `shot`.

## Next steps

1. **Run a screen walk on HEAD** (how-to below). It must print `SCREEN WALK CLEAN`.
2. **Relaunch an art agent (Opus) at `bile_heart`**, using the brief below.
3. **The items the owner has not yet picked:**
   - Steam Deck readiness: 1280x800, controller-only through every screen, legibility on a 7" screen.
   - Store prep as proposals: page text, an achievements list built from the stats the game keeps, and the files Steam Cloud would sync.
4. **After the owner's playtest:**
   - biome step B (a standing feature per depth: PLAN, Phase 4);
   - more brainstormed events;
   - art for the seep's bubbles or the net if the code-drawn ones fall short.

## The art agent, where it stopped

**Job 5.** Sheet 29 is full. Sheet 30 (`card_hd_30`) has `plague_heart` on frame 1.

1. **`bile_heart`** (ACID, common):
   - Draw it on `card_hd_30` frame 2 (index 1); its gem is already drawn.
   - In icons_items, run `add_frame after=287`; the new icon is frame 289.
   - Round-trip both sheets with `lovec art/tool --from-pxo=<sheet> --flatten`.
   - Splice with `splice_sheet.py card_hd_30 216 84 bile_heart` and `splice_sheet.py icons_items 16 16 bile_heart`.
   - Add a header entry in `art/src/card_hd_30.lua`.
   - Remove `like = "hydrothermal_vent"` from cards.lua.
2. **The rest of sheet 30**, on frames 3-10: meltdown, thunderheart, lighthouse, bloom_heart, puppet_heart, ink_heart, tidal_heart, blood_pulse.
3. **`card_hd_31`:** killing_beat, pearl_heart, clam_heart. Start the sheet with `new_sheet.py`. No code change is needed: the game looks through sheets up to 99.

After job 5, the order is: job 33 (the six new fish's adult and elder forms), job 35, job 34, then job 4.

**Its helpers** are in the session scratchpad: `C:\Users\User\AppData\Local\Temp\claude\ec29f026d20d029c\7135ef0d-3ab6-4ea5-8cc6-78a7ebb4f5fd\scratchpad`. It is temporary and may be cleared.
- `k42/`: `rr.py` (runs to rows), `view.py` and `crop.py` (previews), `qins.py` (the QUEUE.md blob).
- `splice_sheet.py`, `new_sheet.py`.
- `fishmeasure.py`: keep every fish under 0.6.

**Its brief must say:**
- Hand-draw in Pixelorama through the MCP. Scripts only measure, check, preview, splice and build. Never `--pxo-only` or `--pxo-force`.
- `lovec art/tool --check`, the build, and the full tests on a scratch copy before every commit; delete the copy after.
- Commit each card. Stage only its own paths. Commit QUEUE.md as a blob built from HEAD plus its own note.
- The game-name scan and the "held" scan before each commit.
- Never touch processes it did not start.

## Known weak spots and loose ends

- **Readability:**
  - The Cold Seep's columns read only faintly at the Abyss's zoom.
  - The whale carcass reads small at depth 3.
  - At wave 6 the Conga's figure-eight brushes the formation's bottom row.
- **The Tiger's cards:**
  - The Heavy Pearls guard at the width cap never fires with today's cards: the widest without them is 50° a side, under the 60° cap.
  - Thrashing Jaw II now bites three times, like III; III only adds its chain bonus.
- **Mid-run saves:** `RunSave.snapshot` refuses functions and foreign metatables. Any new state must be plain data; tables as keys are fine. `tests/test_runsave.lua` catches a violation.
- **Bump `RunSave.VERSION`** when a run saved by the build before would not play on rightly in the new one: a state field renamed, removed, reshaped or given a new meaning; a card, creature, boss, theme, tide or mode id renamed or removed; a new field read with no default; or the file format changed. New numbers, new cards and new fields with defaults need no bump. In doubt, bump: a save the build can't read is moved to `run-unreadable-<stamp>.sav` (never deleted) and the title says so once. The full rule is at the top of `runsave.lua`.
- **A leftover folder:** `scratchpad/savesweep` (16 KB) could not be deleted (a safety check); it is harmless.

## Standing rules

- **Commits and pushes:**
  - Commit verified checkpoints without asking.
  - Never push or release without the owner's go-ahead.
  - End commit messages with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Public text:** no other video game named in files, commits or in-game text. Before each commit, scan your added lines with the banned-names pattern from the assistant's memory note "No game references in public". Never write the names themselves into the repo.
- **Credits:** "Ulysses Bloom" and "Ulysses Bloom Studios" only. Never the owner's real name or contact details.
- **Art:**
  - Every picture is hand-drawn in Pixelorama via the MCP, by Opus art agents.
  - The jellies (`drone`, `diver`) are the bar.
  - Bosses strobe to the music.
- **Design and wording:**
  - Bosses are built around the dash.
  - Player text says "grown", never "held".
  - Damage buffs come in 10% steps.
  - No effect freezes during the meat collection: add each new one to `tests/test_clear.lua`.
- **Balance:**
  - The bot is for bugs only, never balance batches for design.
  - Measure balance with each level's stat upgrades included.
- **Process:**
  - Put decisions to the owner with the question picker.
  - When blocked, start on what can be done.
  - Stage only your own hunks.
- **Processes on the machine:**
  - Never touch love or lovec processes you did not start.
  - Never use `taskkill /IM`.
  - Crash and harness tests use their own save identities; never copy conf.lua as-is.
- **Disk:** C: runs nearly full. Delete each scratch copy right after its run.
- **UI work:** consult the design library (read-only): `D:/Books/08 - Engineering and Technology/09 - Engineering and Technology/04 - Computing and Technology History/UI-UX References/design-library`.

## How to

- **Tests:** `git archive HEAD | tar -x -C $S`, copy your changed files over it, then `runtime/love-11.5-win64/lovec.exe $S/tests`. To test exactly what is staged, use `git archive $(git write-tree)` instead. Delete `$S` afterwards.
- **Screen walk:**
  1. `git archive HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets` into `$W`.
  2. In `$W`: `mv main.lua gamemain.lua`, `rm conf.lua`, and copy in `tools/walk/*.lua`.
  3. Add `t.modules.joystick = false` to that conf.lua.
  4. Run `WALK_SEEDS=1 lovec $W > $W.out` in the background. It takes 15-25 min.
  5. Check for `SCREEN WALK CLEAN`, then delete `$W`.
  - The walk opens every system. `WALK_FRESH=1` walks each run on a new profile, its systems still closed (milestones.lua).
- **Render harness:** `scratchpad/bossview_mine`, save identity `reef-reaper-harness`.
  - Build gamemain.lua as main.lua plus a trailing `return { game = function() return game end, ui = ui, SH = SH, sprites = function() return sprites end, fx = fx }`.
  - Copy in the other root .lua files.
  - Run `HARNESS_QUIET=offscreen lovec . . <scene>`.
  - Scenes written this session: saveview, whaleview, ventview, sardineview, seepview, netview, themesview.
  - A harness's empty profile is a new player's: set `require("milestones").ALL_OPEN = true` before `love.load` to reach every system.
- **Frame benchmark:** `Bench.cmd`, or a copy with tools/bench. Compare builds by alternating runs, more than once. Sprite counts are exact; frame times are noisy while other work runs.
- **Splitting hunks for a commit:** `git diff -U5`, filter the hunks by marker words in Python, then `git apply --cached`. For a mixed doc file, build the staged blob from HEAD plus the wanted lines and `git update-index --cacheinfo`. Python heredocs lose backslashes, so use `chr(92)`.
- **Bot crash check:** `bot sweep 2` from a scratch copy.
